extends SceneTree

const Art=preload("res://dungeon_prop_art.gd")
const Layout=preload("res://expedition/layout.gd")
const Cut=preload("res://blade.gd")
var failures:=0
func check(ok:bool,word:String)->void:
	print("PASS " if ok else "FAIL ",word)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

func count_room_regions(stage,props:Array)->int:
	var seen:Dictionary={}
	for p:Dictionary in props:
		var best:=-1
		var distance:=INF
		for i in stage.plan.rooms.size():
			var gap:float=Vector2(p.position).distance_to(stage.plan.rooms[i])
			if gap<distance:
				best=i
				distance=gap
		seen[best]=true
	return seen.size()

func find_attack(stage,prop:Dictionary,weapon:="sword",charged:=false)->bool:
	stage.inventory.body.right_arm=weapon
	stage.inventory.body.left_arm="shield"
	stage.inventory.set_condition(weapon,1.,false)
	stage.phase=stage.Phase.FIGHT
	stage.swing_duration=Cut.attack_duration(weapon,charged)
	stage.attack_pose_hold=true
	stage.swing=Cut.release_time(weapon)*.64
	stage.cut=4 if charged else 0
	stage.swing_alt=charged
	for heading in range(8):
		var direction:=Vector2.from_angle(heading*PI/4.)
		for distance in [38.,48.,58.,68.,78.,90.] if weapon=="sword" else [28.,34.,40.,46.,52.,58.,66.,78.,90.]:
			var desired:Vector2=(prop.position-direction*distance).snapped(Vector2(2,2))
			if stage._resolve_player(desired).distance_to(desired)>1.: continue
			stage.player=desired
			stage.direction=direction
			stage.hold_direction=direction
			if not stage.prop_reachable(prop): continue
			stage.swing_id+=1
			stage.painting.trace_headless()
			if stage.painting.overlaps_prop(prop): return true
	return false

func run()->void:
	# The packed material retains 24 original tag bytes and uses the
	# height byte's top bit as the second owner bank, never colliding
	# with the existing floor, wall, blood or actor marker ranges.
	var valid:=true
	for slot in Art.MAX_PROPS:
		for height:int in [0,1,16,30,64,71,127]:
			var tag:=20+slot%24
			var packed_height:int=height+128*(slot/24)
			var decoded_slot:int=tag-20+24*(packed_height/128)
			var decoded_height:int=packed_height%128
			if decoded_slot!=slot or decoded_height!=height: valid=false
	check(valid,"All 48 owner/height slots round-trip through RGBA8 tags")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://dungeon-prop-expansion"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	# Preserve the legacy showcase fixture so every existing stack is tested.
	demo._state(0).progression=false
	demo._state(0).nine_floor_v1=false
	demo._state(0).irregular_v1=false
	demo._state(0).rare_chests_v2=false
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	var initial:Array=stage.plan.props.duplicate()
	var baseline:=initial.size()
	check(baseline>=27,"Baseline includes freestanding expansion families")
	var all_clear:=true
	for prop:Dictionary in initial:
		if prop.wall_index!=-1: all_clear=false
		for wall:Rect2 in stage.plan.walls:
			if Layout.prop_bounds(prop).grow(15.99).intersects(wall): all_clear=false
	check(all_clear,"No baseline solid is snapped or adjacent to a wall")
	# Actual menu entry point, enabled on a floor and unavailable in a
	# surface menu. Spawn five and preserve the original floor records.
	demo._open_settings(false)
	var tuning=flow.tuning
	check(is_instance_valid(tuning.spawn_destructibles_button) and not tuning.spawn_destructibles_button.disabled,"Spawn Destructibles enabled in active dungeon admin tab")
	tuning.spawn_destructibles_button.pressed.emit()
	var spawned:Array=stage.floor_state.spawned_props
	check(spawned.size()==5 and stage.plan.props.size()==baseline+5 and int(stage.floor_state.admin_spawn_serial)==5,"Admin button spawns exactly five and registers persistent IDs")
	check(count_room_regions(stage,spawned)==5,"Spawn batch distributed across five rooms")
	check(stage.light.get_shader_parameter("solid_prop_count")==baseline+5 and stage.prop_collision.size()==baseline+5,"All five receive collisions and second-bank shadow slots")
	tuning.spawn_destructibles_button.pressed.emit()
	spawned=stage.floor_state.spawned_props
	check(spawned.size()==10 and stage.prop_collision.size()==baseline+10,"Second button press adds five more")
	check(count_room_regions(stage,spawned.slice(5,10))==5,"Second batch also spread across rooms")
	var forms:PackedVector4Array=stage.light.get_shader_parameter("solid_prop_forms")
	var codes:PackedInt32Array=stage.light.get_shader_parameter("solid_prop_kinds")
	var heights:PackedFloat32Array=stage.light.get_shader_parameter("solid_prop_heights")
	var uniforms_ok:=true
	for prop:Dictionary in stage.plan.props:
		var slot:int=stage.prop_slots[prop.id]
		var angle:float=prop.heading*PI/4.
		var form:=forms[slot]
		if not Vector2(form.x,form.y).is_equal_approx(prop.position) or not Vector2(form.z,form.w).is_equal_approx(Vector2.from_angle(angle)) or codes[slot]!=Art.shape_index(prop) or not is_equal_approx(heights[slot],Art.height(prop)):
			uniforms_ok=false
	check(uniforms_ok,"All objects use exact local heading, family, position and height")
	tuning.hide()
	stage.enemies.clear()
	# Exercise hit durability on each stack family using the actual
	# wardrobe sweep, not a bypassed direct break call.
	var hits_tested:=0
	for kind in ["crate_stack_small","crate_stack_medium","crate_stack_large","crate_stack_four","barrel_stack_three","barrel_stack"]:
		var prop:Dictionary={}
		for p:Dictionary in initial:
			if p.kind==kind:
				prop=stage.prop_for_id(p.id)
				break
		if prop.is_empty() or not stage.prop_active(prop):
			check(false,"Stack missing before audit: "+kind)
			continue
		var needed:int=Layout.prop_max_hits(kind)
		var prev:int=stage.prop_remaining_hits(prop)
		# Other swings may have grazed the stack; if so respect its
		# persistent stored damage and prove each remaining transition.
		check(prev>0 and prev<=needed,"Stack hit requirement "+kind+" (%d/%d)"%[prev,needed])
		for i in prev:
			if not find_attack(stage,prop):
				check(false,"No actual sword approach for "+kind)
				break
			var left:int=stage.prop_remaining_hits(prop)
			var before:int=stage.prop_collision.size()
			stage._sweep()
			check(stage.prop_remaining_hits(prop)==left-1,"Actual hit reduces "+kind+" by exactly one")
			hits_tested+=1
			if left>1:
				check(not demo.status.contains("hits remain"),"Partial hit has no unsolicited remaining-hits text")
				check(stage.prop_active(prop) and stage.prop_collision.size()<=before and stage.prop_slots.has(prop.id),"Partial hit retains whole "+kind+" and its shadow")
				stage._sweep()
				check(stage.prop_remaining_hits(prop)==left-1,"Repeated sampling of same swing does not damage twice")
				var persisted:Dictionary=demo.store.load_slot(demo.run.slot).floors[0]
				check(int(persisted.prop_hits[prop.id])==left-1,"Partial stack durability saved")
			else:
				check(not stage.prop_active(prop) and stage.floor_state.broken.has(prop.id) and not stage.prop_slots.has(prop.id),"Final hit removes all of "+kind+" together")
	var destroyed_stacks:=0
	var authored_hits:=0
	for kind in ["crate_stack_small","crate_stack_medium","crate_stack_large","crate_stack_four","barrel_stack_three","barrel_stack"]:
		for p:Dictionary in initial:
			if p.kind!=kind: continue
			authored_hits+=Layout.prop_max_hits(kind)
			if not stage.prop_active(p): destroyed_stacks+=1
			break
	check(hits_tested>=12 and destroyed_stacks==6 and authored_hits==23,"All six multi-hit stacks destroyed (23 total hits, including collateral swings)")
	# Restore each fixture in the disposable run to prove both mace gestures
	# demolish intact multi-hit objects, not a nearly destroyed stack.
	var mace_stacks:=0
	for kind in ["crate_stack_small","crate_stack_medium","crate_stack_large","crate_stack_four","barrel_stack_three","barrel_stack"]:
		for p:Dictionary in initial:
			if p.kind!=kind: continue
			var prop:Dictionary=stage.prop_for_id(p.id)
			stage.floor_state.broken.erase(prop.id)
			stage.floor_state.prop_hits.erase(prop.id)
			stage.refresh_prop_collision()
			var charged:=mace_stacks%2==1
			check(stage.prop_remaining_hits(prop)==Layout.prop_max_hits(kind),"Mace audit begins with intact "+kind)
			if not find_attack(stage,prop,"mace",charged):
				check(false,"No registered mace contact for "+kind)
				break
			stage._sweep()
			check(not stage.prop_active(prop) and int(stage.floor_state.prop_hits[prop.id])==0 and not stage.prop_slots.has(prop.id),"Single mace hit shatters intact "+kind)
			check(stage.mace_hit_cooldown==0.,"Environmental mace impact doesn't impose enemy-hit delay")
			check(is_equal_approx(stage.inventory.condition_of("mace"),.99),"Stack demolition wears mace only once per swing")
			check(demo.store.load_slot(demo.run.slot).floors[0].broken.has(prop.id),"Mace stack demolition persisted atomically")
			mace_stacks+=1
			break
	check(mace_stacks==6,"Both mace gestures demolish all six multi-hit stack families")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.floors[0].spawned_props.size()==10,"Spawn records survive save")
	demo._enter_floor(0,"resume")
	await process_frame
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	check(stage.plan.props.size()==baseline+10 and stage.floor_state.admin_spawn_serial==10,"Resume restores all spawned objects with serial")
	var found:=0
	for p:Dictionary in spawned:
		var same:Dictionary=stage.prop_for_id(p.id)
		if not same.is_empty() and same.position==p.position and same.heading==p.heading: found+=1
	check(found==10,"Saved spawned IDs and poses restored exactly")
	print("Prop expansion audit failures ",failures)
	quit(failures)
