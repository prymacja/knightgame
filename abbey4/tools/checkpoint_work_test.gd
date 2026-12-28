extends SceneTree
# Count production atomic writes rather than infer them from wall-clock
# thresholds. Disposable heavy run and real UI/strike paths; no save edits.
const Store=preload("res://expedition/run_store.gd")
const Picker=preload("res://tools/encounter_picker_input.gd")
const Lights=preload("res://expedition/dungeon_light_furniture.gd")
const Flask=preload("res://throwables.gd")
const Bindings=preload("res://input_bindings.gd")

class MeasuredStore extends Store:
	var writes:Array=[]
	var packing:int=0
	func _packed_marks(marks:Array)->Dictionary:
		packing+=1
		return super._packed_marks(marks)
	func save_run(data:Dictionary,cache_historical:=false)->Error:
		var start:=Time.get_ticks_usec()
		var result:=super.save_run(data,cache_historical)
		writes.append({"location":data.location,"result":result,"ms":float(Time.get_ticks_usec()-start)/1000.})
		return result
	func reset_counts()->void:
		writes.clear();packing=0

var checks:=0
var failures:=0
var demo
var store:MeasuredStore
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func tap(code:Key,location:=KEY_LOCATION_UNSPECIFIED)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code;e.keycode=code;e.location=location;e.pressed=true;e.ctrl_pressed=code==KEY_CTRL
	root.push_input(e,true)
	e=e.duplicate();e.pressed=false;e.ctrl_pressed=false
	root.push_input(e,true)
func click(label:String)->bool:
	return Picker.click(root,demo,label)
func framebuffer(stage)->Array:
	stage.painting.queue_redraw()
	await frames()
	await RenderingServer.frame_post_draw
	return [stage.world_buffer.get_texture().get_image().get_data(),stage.surface_buffer.get_texture().get_image().get_data(),stage.lit.get_texture().get_image().get_data()]
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("checkpoint-work-"+name+".png"))
func make_marks()->Array:
	var marks:Array=[]
	for i in 4300:
		marks.append({"rect":Rect2(620+posmod(i*13,420),180+posmod(i*19,280),4,4),"color":Color("64171b",.85)})
	return marks
func report(label:String,start:int)->void:
	print(label," writes: ",store.writes," packing calls: ",store.packing," action ms: ",float(Time.get_ticks_usec()-start)/1000.)

func run()->void:
	var old:=Bindings.bindings().duplicate(true)
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	demo=current_scene.active
	store=MeasuredStore.new()
	store.directory="user://checkpoint-work-"+str(Time.get_ticks_usec())
	demo.store=store
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo._open_surface("world")
	await frames()
	var origin:Vector2=demo.stage.player
	demo.stage.facing=Vector2.RIGHT;demo.stage.zoom=2;demo.stage._update_camera()
	# Valid, deliberately marked late-run floor ledgers, all historical
	# while travelling. Keep a live reference to the formerly active one.
	for d in range(8):
		var state:Dictionary=demo._state(d)
		state.marks=make_marks()
	demo.run.depth=7
	check(demo.checkpoint(),"Heavy historical floor ledgers persisted")
	demo.stage.set_process(false);demo.set_process(false)
	store.reset_counts()
	var start:=Time.get_ticks_usec()
	demo.save_elapsed=11.99
	demo._process(.02)
	report("World autosave",start)
	check(store.writes.size()==1 and store.packing==0,"Actual World autosave reuses every historical packed floor")
	check(store.load_slot(demo.run.slot).floors==demo.run.floors,"All historical ground marks remain exactly saved")
	# Let the production picker and stage setup execute normally again.
	demo.stage.set_process(true);demo.set_process(true)
	tap(KEY_V);await frames()
	check(click("Random encounter"),"Actual regional encounter picker")
	await Picker.wait_for_encounter(demo)
	await frames()
	if not demo._in_encounter():
		check(false,"Encounter entered");Bindings.load_saved(old);quit(failures);return
	var stage=demo.stage
	stage.set_physics_process(false);stage.set_process(false);demo.set_process(false)
	for foe in stage.enemies.duplicate():
		foe.hp=0.;stage._finish_enemy_death(foe,Vector2.RIGHT)
	check(stage.is_calm(),"Actual defeat hooks leave Calm encounter")
	# Ctrl prioritizes loot; select ordinary navigable ground clear of it.
	var at:=Vector2.INF
	var center:Vector2=stage.plan.bounds.get_center()
	for x in range(-150,151,30):
		for y in range(-150,151,30):
			var p:=center+Vector2(x,y)
			if stage._actor_position_clear(p,11.) and stage.dropped_loot().all(func(drop):return drop.position.distance_to(p)>64.):at=p;break
		if at.is_finite():break
	if not at.is_finite():
		check(false,"Remote encounter ground");Bindings.load_saved(old);quit(failures);return
	stage.player=at
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(is_instance_valid(demo.dialog) and demo.suspended,"Actual Ctrl opens frozen exit confirmation")
	var previous:Dictionary=store.load_slot(demo.run.slot)
	var save_directory:=store.directory
	store.directory=save_directory.path_join("run_%d.cfg"%demo.run.slot)
	store.reset_counts()
	check(click("Exit to Map"),"Actual exit click with blocked save path")
	await frames()
	store.directory=save_directory
	check(store.writes.size()==1 and store.writes[0].result!=OK and demo.stage==stage and demo.suspended and is_instance_valid(demo.dialog),"Failed pre-exit checkpoint retains exact frozen stage and choices")
	check(store.load_slot(demo.run.slot)==previous,"Failed pre-exit checkpoint retains prior slot")
	store.reset_counts();start=Time.get_ticks_usec()
	check(click("Exit to Map"),"Actual successful exit click")
	await frames()
	report("Encounter exit",start)
	check(store.writes.size()==2 and store.writes[0].location=="encounter" and store.writes[1].location=="world" and store.writes.all(func(w):return w.result==OK),"One encounter preflight and one destination atomic write")
	check(demo.run.location=="world" and not demo.run.has("encounter") and demo.stage.player==origin and demo.stage.zoom==2 and demo.stage.facing==Vector2.RIGHT,"Exact World return camera, facing and position")
	await capture("world-return")
	var saved:Dictionary=store.load_slot(demo.run.slot)
	check(saved.location=="world" and saved.map_position==origin and not saved.has("encounter") and saved.floors==demo.run.floors,"Final save matches exact World arrival and preserved floor graph")
	# Real floor through the retained visited-floor geometry; mark the
	# active record anew and ensure it is NOT reused from historical cache.
	demo._enter_floor(0)
	await frames()
	stage=demo.stage
	if not demo._in_floor():
		check(false,"Actual floor entry");Bindings.load_saved(old);quit(failures);return
	stage.set_physics_process(false);stage.set_process(false);demo.set_process(false)
	store.reset_counts()
	check(demo.checkpoint() and store.packing==1,"Actual dungeon checkpoint always repacks the active floor")
	check(store.load_slot(demo.run.slot).floors==demo.run.floors,"Active floor and historical marks roundtrip exactly")
	stage.enemies.clear()
	stage.throwables.restore({})
	stage.floor_state.lit_fixtures.clear();stage.floor_state.fire=false;stage._sync_fixtures()
	var vessels:Array=stage.plan.props.filter(func(p):return p.kind in Lights.BURNING_VESSELS and p.breakable)
	if vessels.is_empty():
		check(false,"Generated floor contains real destructible fire vessel");Bindings.load_saved(old);quit(failures);return
	var vessel:Dictionary=vessels[0]
	var lamp:Dictionary=stage.plan.fixtures.filter(func(f):return f.id==vessel.fixture_id)[0]
	var other:Dictionary={}
	for f:Dictionary in stage.plan.fixtures:
		if f.kind=="campfire" and f.id!=lamp.id:other=f;break
	if other.is_empty():
		check(false,"Generated floor contains a second actual fixture");Bindings.load_saved(old);quit(failures);return
	# Generation normally separates fixture centers beyond flame range.
	# Explicitly arrange an existing fixture nearby for the adversarial
	# chain reaction, retaining the real fixture ID and all actual geometry.
	# Select a physically reachable, covered floor texel (no wall cheats).
	var probe:Dictionary={"id":"flame_flask","position":vessel.position,"remaining":Flask.FIRE_TIME,"seed":hash([vessel.position,stage.clock,"flame_flask",0])}
	var neighbor:=Vector2.INF
	for h in 16:
		for distance in [24.,30.,36.]:
			var p:Vector2=vessel.position+Vector2.from_angle(h*TAU/16.)*distance
			if stage._resolve_player(p).distance_to(p)<1. and stage._flask_reaches(probe,p):neighbor=p;break
		if neighbor.is_finite():break
	if not neighbor.is_finite():
		check(false,"Real clipped spill covers nearby navigable ground");Bindings.load_saved(old);quit(failures);return
	other.position=neighbor;other.sill=neighbor
	stage.throwables.restore({})
	stage.light_fixture(lamp)
	stage.floor_state.prop_hits[vessel.id]=1
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm="wooden_shield"
	stage.inventory.set_condition("sword",1.)
	stage.phase=stage.Phase.FIGHT
	stage.swing_duration=.495;stage.attack_pose_hold=true;stage.swing=.1824;stage.cut=0
	var got:=false
	for heading in range(8):
		if got:break
		var axis:=Vector2.from_angle(heading*PI/4.)
		for distance in [38.,48.,58.,68.,78.]:
			var desired:Vector2=(vessel.position-axis*distance).snapped(Vector2(2,2))
			if stage._resolve_player(desired).distance_to(desired)>1.:continue
			stage.player=desired;stage.direction=axis;stage.hold_direction=axis
			if not stage.prop_reachable(vessel):continue
			stage.swing_id+=1;stage.painting.trace_headless()
			if not stage.painting.overlaps_prop(stage.prop_visual(vessel)):continue
			# Actual sweep, including real contact, condition, collision,
			# spill texture, ignition and checkpoint, not a mocked save.
			store.reset_counts();start=Time.get_ticks_usec()
			stage._sweep()
			report("Fire vessel hit",start)
			got=stage.floor_state.broken.has(vessel.id)
			if got:break
	check(got,"Actual weapon sweep destroys generated lit fire vessel")
	check(stage.floor_state.lit_fixtures.has(other.id) and not stage.floor_state.lit_fixtures.has(lamp.id) and stage.throwables.zones.size()==1,"Actual clipped spill ignites neighbor and removes old emitter")
	check(store.writes.size()==1 and store.writes[0].result==OK,"Compound strike commits only once, after weapon wear and collision")
	saved=store.load_slot(demo.run.slot)
	var sf:Dictionary=saved.floors[0]
	check(sf.broken.has(vessel.id) and sf.lit_fixtures.has(other.id) and not sf.lit_fixtures.has(lamp.id) and sf.throwables.zones.size()==1 and stage.inventory.condition_of("sword")<1. and saved.inventory.condition.sword==stage.inventory.condition_of("sword"),"One persisted transaction contains break, fire patch, neighbor ignition and weapon wear")
	# Publish the real lit spill and nearby fixture before screenshot.
	stage._process(0.);stage.painting.queue_redraw()
	await capture("fire-vessel")
	if DisplayServer.get_name()!="headless":
		# Independent HUD animation is not part of this fixture's clock.
		# Keep the real visible aim marker fixed; compare every native byte.
		stage.hud.set_process(false)
		stage.hud.sword_alpha=1.;stage.hud.guard_alpha=0.;stage.hud.reticle.modulate.a=0.
		stage.hud.markers.queue_redraw();stage.hud.reticle.queue_redraw()
		var reference:=await framebuffer(stage)
		check(demo.checkpoint() and await framebuffer(stage)==reference,"An extra identical checkpoint cannot change any native pigment/material/lit byte")
	# Independent thrown flask still needs an immediate transaction.
	var independent:Dictionary={}
	for f:Dictionary in stage.plan.fixtures:
		if stage.fixture_active(f) and not stage.floor_state.lit_fixtures.has(f.id):independent=f;break
	if not independent.is_empty():
		store.reset_counts()
		stage.throwables._shatter("flame_flask",stage._fixture_ground(independent))
		check(store.writes.size()==1 and store.writes[0].result==OK and store.load_slot(demo.run.slot).floors[0].lit_fixtures.has(independent.id),"Independent flask still commits newly lit fixture immediately")
	else:check(false,"Independent dark fixture exists")
	# Real slot restore uses original generated geometry and the same
	# fixture IDs (not the test-only crowded placement).
	demo._show_slots();await frames()
	check(store.packed_floor_marks.is_empty(),"Slot picker immediately releases old historical marks")
	demo._resume_slot(saved.slot,false);await frames()
	check(demo._in_floor() and demo.stage.floor_state.broken.has(vessel.id) and demo.stage.floor_state.lit_fixtures.has(other.id) and demo.stage.throwables.zones.size()==2,"Slot resume preserves exact broken/ignited IDs and both fire patches")
	# The store object persists across slot selection. Once a new run is
	# committed no old heavy marks should remain owned by its cache.
	var fresh:Dictionary=store.new_run(2,99,{"name":"Audit","cognomen":"The Brave"})
	check(store.save_run(fresh,true)==OK and store.packed_floor_marks.is_empty(),"New empty slot does not retain previous run's heavy cached arrays")
	# A last-visited floor remains historical on every supported
	# non-dungeon surface, including the monastery approach. Replacing
	# a historical array must repack it; deleting it drops the reference.
	fresh.floors[0]={"marks":make_marks()}
	fresh.depth=0
	var all_surface_modes:=true
	for mode in ["world","town","village","monastery","encounter"]:
		fresh.location=mode
		store.save_run(fresh,true);store.reset_counts()
		all_surface_modes=all_surface_modes and store.save_run(fresh,true)==OK and store.packing==0 and store.load_slot(2).floors==fresh.floors
	check(all_surface_modes,"Every non-dungeon mode uses identical historical mark data without repacking")
	var replacement:Array=make_marks()
	replacement[0].decorative=true
	fresh.floors[0].marks=replacement
	store.reset_counts()
	check(store.save_run(fresh,true)==OK and store.packing==1 and store.load_slot(2).floors==fresh.floors,"Replaced historical marks invalidate exactly their old packing")
	fresh.floors.clear()
	check(store.save_run(fresh,true)==OK and store.packed_floor_marks.is_empty(),"Removed same-run floor drops cache ownership")
	Bindings.load_saved(old)
	print("Checkpoint work audit: ",checks," checks, ",failures," failures")
	quit(failures)
