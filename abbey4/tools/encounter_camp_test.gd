extends SceneTree
# Real expedition encounter and native field-camp controls, including
# normal time, physical horse/party/loot preservation and failed saves.
const Bindings=preload("res://input_bindings.gd")
const PickerInput=preload("res://tools/encounter_picker_input.gd")
const Bees=preload("res://bee_swarm.gd")
const Calendar=preload("res://expedition/run_calendar.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,words:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",words)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func tap(code:Key)->void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.keycode=code
		event.pressed=down
		root.push_input(event,true)
func press(node:Node,words:String)->bool:
	for child in node.find_children("*","Button",true,false):
		if child.text!=words or not child.is_visible_in_tree() or child.disabled:continue
		var point:Vector2=child.get_global_rect().get_center()
		var motion:=InputEventMouseMotion.new()
		motion.position=point
		motion.global_position=point
		root.push_input(motion,true)
		for down in [true,false]:
			var event:=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
			event.position=point
			event.global_position=point
			event.pressed=down
			root.push_input(event,true)
		return true
	return false
func settle(camp)->bool:
	for i in 300:
		if not is_instance_valid(camp) or not camp.transitioning:return true
		await process_frame
	return false
func exit_settle(demo)->bool:
	for i in 300:
		if not is_instance_valid(demo.surface_camp):return true
		await process_frame
	return false
func shot(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("encounter-camp-"+name+".png"))
func layout_ok(demo,expected_top:float)->bool:
	var globe:Rect2=demo.day_night_dial.get_global_rect()
	var label:Rect2=demo.date_hud.get_global_rect()
	var visible:Rect2=root.get_visible_rect()
	return demo.day_night_dial.visible and demo.date_hud.visible and globe.size==Vector2(80,80) and label.end.x<globe.position.x and is_equal_approx(globe.position.y,expected_top) and visible.encloses(globe) and visible.encloses(label)
func party_state(stage)->Array:
	var result:Array=[]
	for actor in stage.follower_party.actors:
		result.append([actor.record.id,actor.pos,actor.hp])
	return result
func loot_state(stage)->Array:
	var result:Array=[]
	for marker in stage.loot_marker_records():
		result.append([marker.id,marker.position,marker.loot.duplicate(true)])
	return result
func run()->void:
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://encounter-camp-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.run.horse_owned=true
	demo.run.horse_coat="brown"
	var offers:=Roster.make_offers(73)
	Roster.recruit(demo.run,offers[0])
	Roster.recruit(demo.run,offers[1])
	demo._open_surface("world")
	await frames()
	var world=demo.stage
	var origin:Vector2=world.player
	world.facing=Vector2.RIGHT
	world.zoom=2
	world._update_camera()
	var depth:int=demo.run.depth
	var floors:Dictionary=demo.run.floors.duplicate(true)
	var old_dir:String=demo.store.directory
	demo.set_process(false)
	# Exercise the integrated actual V picker, then the ordinary camp path.
	tap(KEY_V)
	await frames()
	check(PickerInput.click(root,demo),"Actual V chooser accepts Random encounter")
	await PickerInput.wait_for_encounter(demo)
	await frames()
	check(demo._in_encounter() and demo.stage.player_mounted(),"Real outdoor expedition scene opens with owned horse")
	if not demo._in_encounter():quit(failures+1);return
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	demo.run.minutes=20.*60.
	demo._update_hud()
	stage._process(0.)
	check(layout_ok(demo,10.) and demo.date_hud.text==Calendar.surface_label(demo.run.minutes) and demo.day_night_dial.mouse_filter==Control.MOUSE_FILTER_IGNORE and stage.hud.location_title().is_empty(),"Existing date and native globe occupy top-right without a location title, non-interactive")
	var alternate_ok:=true
	for style:String in ["Your Debt Is Paid","Darkwood","Cyclopean: The Great Abyss"]:
		stage.settings.style=style
		stage._sync_style()
		demo._update_hud()
		await frames()
		alternate_ok=alternate_ok and layout_ok(demo,10.) and stage.hud.location_title().is_empty()
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			alternate_ok=alternate_ok and stage.hud.style_hud.level.is_empty()
		await shot("clock-"+style.replace(" ","-").replace(":",""))
	check(alternate_ok,"Clock occupies the same top-right across alternate combat styles")
	stage.settings.style="Default"
	stage._sync_style()
	demo._update_hud()
	if DisplayServer.get_name()!="headless":
		var old_size:=DisplayServer.window_get_size()
		DisplayServer.window_set_size(Vector2i(960,540))
		await frames()
		check(layout_ok(demo,10.),"Right-aligned native calendar fits common reduced viewport")
		DisplayServer.window_set_size(old_size)
		await frames()
	else:check(layout_ok(demo,10.),"Calendar returns to default combat HUD layout")
	await shot("night")
	var minute_before:float=demo.run.minutes
	demo._process(.25)
	check(is_equal_approx(float(demo.run.minutes)-minute_before,.25*1440./float(demo.run.cycle_seconds)),"Actual wilderness time remains ordinary, not accelerated")
	check(not stage.is_calm() and not demo.interaction_prompt().has("camp_hint"),"Living opposition has no Camp prompt")
	tap(KEY_C)
	await frames()
	demo._start_surface_camp()
	check(not is_instance_valid(demo.surface_camp) and not demo.suspended,"Both keyboard and direct Camp entry refuse a live hostile encounter")
	for foe in stage.enemies.duplicate():
		foe.hp=0.
		stage._finish_enemy_death(foe,Vector2.RIGHT)
	await frames()
	check(stage.is_calm() and not loot_state(stage).is_empty(),"Actual clear encounter retains corpse loot")
	# A live swarm cannot be camped through, even without any other foe.
	var bee=stage.Devil.new()
	stage._configure_enemy(bee,"bee_swarm")
	bee.pos=stage.player+Vector2(40,0)
	stage.enemies.append(bee)
	tap(KEY_C)
	await frames()
	check(bee.hp>0. and not stage.is_calm() and not is_instance_valid(demo.surface_camp) and not demo.interaction_prompt().has("camp_hint"),"Live bee swarm prevents camp after the rest of the encounter is clear")
	bee.bee_lifetime=.001
	stage._devil(bee,1./60.)
	tap(KEY_C)
	await frames()
	check(bee.mode==Bees.DISPERSE and bee.hp>0. and not stage.is_calm() and not is_instance_valid(demo.surface_camp),"Fading bee still prevents Camp")
	for tick in ceili(Bees.FADE_SECONDS*60.)+1:stage._devil(bee,1./60.)
	check(bee.mode=="dead" and bee.hp==0. and stage.is_calm(),"Actual completed bee dispersal permits Calm")
	stage.enemies.erase(bee)
	var loot:Array=loot_state(stage)
	var party:Array=party_state(stage)
	var at:Vector2=stage.player
	var stage_id:int=stage.get_instance_id()
	var heading:Vector2=stage.horse_drive.heading
	check(stage.is_calm() and demo.interaction_prompt().get("camp_hint","")==Bindings.hint("camp")+" to camp" and not demo.interaction_prompt().get("text","").is_empty(),"Calm offers separate remappable Camp alongside the normal Ctrl action")
	demo.pause_stage()
	tap(KEY_C)
	await frames()
	check(not is_instance_valid(demo.surface_camp),"Paused encounter cannot open a second Camp")
	demo.resume_stage()
	demo.store.directory=old_dir.path_join("run_1.cfg")
	tap(KEY_C)
	await frames()
	check(not is_instance_valid(demo.surface_camp) and not demo.suspended and stage.player==at and stage.player_mounted(),"Failed checkpoint denies Camp without changing encounter or mount")
	demo.store.directory=old_dir
	demo.status=""
	demo._update_hud()
	await shot("calm")
	tap(KEY_C)
	await frames()
	var camp=demo.surface_camp
	check(is_instance_valid(camp) and await settle(camp),"Actual C enters existing field camp after victory")
	if not is_instance_valid(camp):quit(failures+1);return
	check(demo._in_encounter() and demo.stage.get_instance_id()==stage_id and demo.suspended and stage.paused and camp.dungeon_stage==null and camp.dungeon_host==demo and not camp.player_actions_grid.get_children().any(func(n):return "Anchor" in n.text),"Field camp reuses same stage and existing actions without dungeon anchors")
	check(camp.date_hud.visible and camp.date_hud.text==Calendar.label(demo.run.minutes) and camp.party.size()==party.size() and loot_state(stage)==loot,"Camp renders same clock and full roster without touching encounter loot")
	await shot("menu")
	minute_before=float(demo.run.minutes)
	demo._process(1.)
	tap(KEY_Q)
	await frames()
	check(demo.run.minutes==minute_before and stage.player_mounted() and stage.player==at,"Open camp freezes campaign time and blocks mount input")
	check(press(camp,"Pray") and await settle(camp) and demo.run.minutes==minute_before+60. and camp.date_hud.text==Calendar.label(demo.run.minutes),"Existing Pray action advances exactly one hour and updates the camp date")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.location=="encounter" and saved.encounter.state.position==at and saved.minutes==demo.run.minutes and saved.floors==floors and saved.depth==depth,"Camp action checkpoints same encounter, clock and position, not dungeon progress")
	check(press(camp,"Leave") and await exit_settle(demo),"Existing Leave returns to encounter")
	check(demo.stage.get_instance_id()==stage_id and not demo.suspended and not stage.paused and stage.player==at and stage.player_mounted() and stage.horse_drive.heading==heading and party_state(stage)==party and loot_state(stage)==loot,"Mounted encounter, party position and uncollected loot survive same-instance Leave")
	# Second camp exercises the dismounted parked horse ledger and rest.
	tap(KEY_Q)
	await frames()
	check(stage.parked_horse and not stage.player_mounted(),"Actual remappable horse dismount leaves horse nearby")
	if not stage.parked_horse:quit(failures+1);return
	var parked:Vector2=stage.parked_position
	var park_heading:Vector2=stage.parked_heading
	var park_delay:float=stage.parked_graze_delay
	at=stage.player
	party=party_state(stage)
	stage.hp=74
	stage.stamina=68.
	demo.run.minutes=22.*60.
	demo.run.last_rest=360.
	check(demo.checkpoint(),"Wounded dismounted encounter checkpoints before sleep")
	check(Bindings.set_slot("camp",0,[KEY_G,0]).is_empty() and demo.interaction_prompt().get("camp_hint","")=="G to camp","Camp hint follows a legal remap in the active encounter")
	tap(KEY_C)
	await frames()
	check(not is_instance_valid(demo.surface_camp),"Old Camp key no longer opens after remapping")
	tap(KEY_G)
	await frames()
	camp=demo.surface_camp
	check(is_instance_valid(camp) and await settle(camp),"Dismounted Calm encounter can also camp")
	if not is_instance_valid(camp):quit(failures+1);return
	var expected_wake:float=demo.camp_sleep_plan().wake
	var before_sleep:Dictionary=Store.export_inventory(demo.inventory)
	demo.store.directory=old_dir.path_join("run_1.cfg")
	check(press(camp,"Sleep") and await settle(camp) and is_instance_valid(demo.surface_camp) and demo.run.minutes==22.*60. and stage.hp==74 and is_equal_approx(stage.stamina,68.) and Store.export_inventory(demo.inventory)==before_sleep and loot_state(stage)==loot,"Failed Sleep rolls back clock, HP, stamina, inventory and leaves same encounter camp active")
	demo.store.directory=old_dir
	check(press(camp,"Sleep") and await exit_settle(demo),"Actual Sleep completes with existing blackout and returns to encounter")
	check(demo.stage.get_instance_id()==stage_id and stage.player==at and stage.parked_horse and stage.parked_position==parked and stage.parked_heading==park_heading and is_equal_approx(stage.parked_graze_delay,park_delay) and party_state(stage)==party and loot_state(stage)==loot,"Sleep preserves live encounter, exact parked horse, party positions and loot")
	check(stage.hp==100 and is_equal_approx(stage.stamina,100.) and demo.run.minutes==expected_wake and demo.run.last_rest==expected_wake and demo.date_hud.text==Calendar.surface_label(expected_wake),"Existing recovery commits exact wake hour and restores physiological HUD")
	stage._process(0.)
	await shot("after-sleep")
	saved=demo.store.load_slot(demo.run.slot)
	check(saved.location=="encounter" and saved.encounter.state.position==at and saved.encounter.state.parked_horse.position==parked and saved.minutes==expected_wake and saved.floors==floors and saved.depth==depth,"Persisted rest retains active encounter and parked mount rather than moving to world")
	demo._resume_slot(demo.run.slot)
	await frames()
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(demo._in_encounter() and stage.get_instance_id()!=stage_id and stage.player==at and stage.parked_horse and stage.parked_position==parked and demo.run.minutes==expected_wake and loot_state(stage)==loot and stage.is_calm(),"Actual save resume restores rested Calm encounter without new enemies or duplicate loot")
	check(demo.run.followers.size()==party.size() and demo.date_hud.text==Calendar.surface_label(expected_wake),"Party roster and clock remain authoritative after resume")
	demo._leave_wilderness()
	await frames()
	check(demo.run.location=="world" and demo.stage.player==origin and demo.stage.zoom==2 and demo.stage.facing==Vector2.RIGHT and demo.stage.uses_horse() and not demo.run.has("encounter"),"Normal exit still restores exact overland location, facing, zoom and owned horse")
	Bindings.reset()
	print("Encounter camp audit: ",checks," checks, failures ",failures)
	quit(failures)
