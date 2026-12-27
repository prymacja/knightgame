extends SceneTree
# New, enemy-free entrance and real room-prioritized resource preparation.
# No delayed gameplay entities, geometry, save records, or lighting owners.
const Layout=preload("res://expedition/layout.gd")
const Furniture=preload("res://expedition/dungeon_light_furniture.gd")
const Flight=preload("res://expedition/dungeon_flight.gd")
const Kind=preload("res://enemy_kind.gd")
const Cache=preload("res://expedition/floor_plan_cache.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frame()->void:
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func recipe(seed:int,depth:int,safe:bool)->Dictionary:
	return Layout.generate(seed,depth,true,false,true,true,true,true,depth<3,true,true,true,safe)
func matrix()->void:
	var samples:Array=[0,1,7,42,99,421,777,2026,-1,-2147483648,2147483647]
	if "--stress" in OS.get_cmdline_user_args():samples.append_array(range(100,160))
	var empty:=0;var wild:=0;var failures_matrix:=0
	var count:=0;var camps:=0
	for seed:int in samples:
		for depth in range(Layout.PROCEDURAL_FLOOR_COUNT):
			var plan:=recipe(seed,depth,true)
			count+=1
			if plan.is_empty():failures_matrix+=1;continue
			var raw:Dictionary=plan.duplicate(true)
			Layout.add_diagonal_partition(plan,seed,depth)
			Furniture.apply(plan,{"dungeon_lights_camps_v1":true,"bandit_fires_initialized":true},seed,depth)
			var fauna:=Flight.populate(plan,seed,depth)
			wild+=fauna.size()
			camps+=plan.fixtures.filter(func(f):return f.kind=="campfire").size()
			var good:bool=plan.enemies.size()==3+depth and raw.get("safe_entry_v1",false) and Layout.room_index(plan,plan.entry)>=0
			for source:Dictionary in plan.enemies+fauna:
				good=good and not Layout.reserved_entry_room(plan,source.position,Kind.clearance(source.sprite))
			if good:empty+=1
			else:
				print("Entry room violation ",seed," depth ",depth)
				failures_matrix+=1
			if seed==42:
				check(raw==recipe(seed,depth,true),"Exact seeded safe-entry generation floor %d"%(depth+1))
	check(failures_matrix==0 and empty==count,"All %d new floors have an entirely empty entrance room, full intended roster, including %d additive wildlife and %d campfires"%[count,wild,camps])
	check(recipe(42,0,false).get("safe_entry_v1",false)==false and recipe(42,9,true)==recipe(42,9,false),"Historical recipe and authored Boss-1 remain distinct and unchanged")
	var cache:=Cache.new();cache.reset(42,511,0,511,511,511,511,7,511,511,{},511,511)
	cache.request(0);cache.reset(42,511,0,511,511,511,511,7,511,511,{},511,510)
	check(cache.obtain(0)==recipe(42,0,false),"In-flight safe-room recipe cannot publish into legacy version")
	cache.reset(42,511,0,511,511,511,511,7,511,511,{},511,511)
	check(cache.obtain(0)==recipe(42,0,true),"Safe-room version independently keys cached recipe")
	cache.close()
func key(code:Key,held:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=held
	Input.parse_input_event(event);Input.flush_buffered_events()
func wait_for_floor(demo,index:int)->bool:
	var deadline:=Time.get_ticks_msec()+60000
	while demo.loading_floor or not demo._in_floor() or demo.stage.depth!=index:
		if Time.get_ticks_msec()>deadline:return false
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await frame()
	return true
func runtime()->void:
	change_scene_to_file("res://game_flow.tscn");await frame();await frame()
	var flow=current_scene
	flow.open_destination("expedition");await frame()
	var demo=flow.active;demo.store.directory="user://room-stream-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frame()
	demo._open_surface("world");await frame()
	var started:=Time.get_ticks_usec();demo._request_floor(0)
	var entered:=await wait_for_floor(demo,0)
	check(entered,"Actual new dungeon route reaches a controllable floor")
	if not entered:return
	var stage=demo.stage
	var elapsed:float=(Time.get_ticks_usec()-started)/1000.
	check(stage.stream_rooms and not stage.paused and not demo.suspended,"Fresh interactive entry exposes real gameplay, no artificial loading barrier")
	check(stage.enemies.size()==stage.plan.enemies.size() and stage.actor_by_id.size()==stage.enemies.size() and not stage.is_calm(),"All authoritative actor identities, health, collision and Calm state already exist")
	check(stage.enemies.all(func(d):return not Layout.reserved_entry_room(stage.plan,d.pos,d.radius)),"Actual first visible frame has no enemy in the entrance chamber")
	var saved_ids:Array=stage.actor_by_id.keys()
	check(demo.checkpoint() and stage.floor_state.enemies.size()==saved_ids.size(),"Checkpoint includes every remote actor even before its optional art preparation")
	# Prove a true nonzero movement input, not a mere Node creation. Choose
	# an inward direction with a clear 12-unit waypoint in the entry room.
	var motion_key:=KEY_D
	var candidates:Array=[[KEY_D,Vector2.RIGHT],[KEY_A,Vector2.LEFT],[KEY_S,Vector2.DOWN],[KEY_W,Vector2.UP]]
	for option:Array in candidates:
		var goal:Vector2=stage.player+Vector2(option[1])*20.
		if stage._resolve_player(goal).distance_to(goal)<.1:
			motion_key=option[0];break
	var before:Vector2=stage.player
	var first_act:=Time.get_ticks_usec()
	key(motion_key,true)
	for j in 12:
		await frame()
		if stage.player.distance_to(before)>1.:break
	key(motion_key,false)
	check(stage.player.distance_to(before)>1.,"Real movement works while nearby-room preparation finishes")
	print("Playable entry milliseconds ",elapsed,"; first movement observation ms ",(Time.get_ticks_usec()-first_act)/1000.)
	var deadline:=Time.get_ticks_msec()+10000
	while not stage.pending_room_actors.is_empty() and Time.get_ticks_msec()<deadline:await frame()
	check(stage.pending_room_actors.is_empty() and stage.room_stream_steps.size()==saved_ids.size(),"Room-priority resources finish without another loading panel")
	print("Entrance modular pose warm count ",stage.room_pose_warms," max ms ",stage.room_pose_peak_usec/1000.)
	check(stage.actor_by_id.keys()==saved_ids,"Preparation never inserts, replaces or reorders simulation actors")
	var grid_exact:=true;var witnessed:=0
	for radius:int in stage.grids:
		var grid:AStarGrid2D=stage.grids[radius]
		for y in range(grid.region.size.y):
			for x in range(grid.region.size.x):
				var cell:=Vector2i(x,y);var p:=grid.get_point_position(cell)
				witnessed+=1
				grid_exact=grid_exact and grid.is_point_solid(cell)==(p.distance_to(stage._resolve(p,float(radius)+.35))>.1)
	check(grid_exact and witnessed>0,"Streamed exact navigation agrees with full resolver at %d cells"%witnessed)
	var expected:Dictionary=stage.plan.duplicate(true)
	var checkpointed:bool=demo.checkpoint();demo._show_slots();await frame();demo._resume_slot(1,true)
	check(checkpointed and await wait_for_floor(demo,0),"Real save/slot resume succeeds")
	check(demo.stage.plan==expected and demo.stage.actor_by_id.keys()==saved_ids and not demo.stage.stream_rooms,"Resume reconstructs complete original plan and roster immediately")
func capture(stage)->Array:
	stage.painting.queue_redraw()
	await frame()
	await frame()
	return [stage.world_buffer.get_texture().get_image(),stage.surface_buffer.get_texture().get_image(),stage.lit.get_texture().get_image()]

func deeper(demo)->void:
	demo._request_floor(4)
	var entered:=await wait_for_floor(demo,4)
	check(entered,"Actual deeper-floor entry uses same interactive room preparation")
	if not entered:return
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	demo.set_process(false)
	stage.hud.set_process(false)
	stage.inventory.set_condition("torch",1.)
	stage.inventory.body.left_arm="torch"
	var original_sources:Array=stage.actor_by_id.keys()
	# Fix a real live starting-room pose, then compare exactly the same
	# world before and after the background preparation. The shader must
	# not lose remote actor casters or fixture sources in either branch.
	stage._process(0.)
	var before:Array=[]
	var entry_capture:Array=[]
	var original_player:Vector2=stage.player
	if DisplayServer.get_name()!="headless":
		entry_capture=await capture(stage)
		var illuminated:=0
		for y in range(0,entry_capture[2].get_height(),8):
			for x in range(0,entry_capture[2].get_width(),8):
				if entry_capture[2].get_pixel(x,y).get_luminance()>.04:illuminated+=1
		check(illuminated>100,"Positive illuminated entrance witness, not an all-black parity control")
		if "--preview" in OS.get_cmdline_user_args():root.get_texture().get_image().save_png("user://room-stream-entry-in-game.png")
		# Simulate immediately reaching a remote room before the optional
		# preparation queue empties. The real combat actor and its exact
		# registered sprite/caster must already exist, not pop in later.
		var witness=null
		for foe in stage.enemies:
			for h in range(8):
				var at:Vector2=foe.pos+Vector2.from_angle(h*TAU/8.)*65.
				if stage._resolve_player(at).distance_to(at)>.1 or not stage._clear_path(at,foe.pos):continue
				witness=foe;stage.player=at;break
			if witness!=null:break
		check(witness!=null and not stage.pending_room_actors.is_empty(),"Rapid remote-room demand while deferred preparation is still pending")
		stage.room_stream_first_frame=false;stage._process(0.)
		before=await capture(stage)
		stage.room_stream_first_frame=true
		check(witness!=null and stage.painting.enemy_poses.has(witness),"Real remote enemy is already visible through exact native demand rendering")
	var old_steps:int=stage.room_stream_steps.size()
	var started:=Time.get_ticks_msec()
	while not stage.pending_room_actors.is_empty() and Time.get_ticks_msec()-started<12000:
		stage._advance_room_preparation()
		await frame()
	var complete:bool=stage.pending_room_actors.is_empty()
	var order_ok:=true
	var previous:=-1
	for i in range(old_steps,stage.room_stream_steps.size()):
		var step:Vector2i=stage.room_stream_steps[i]
		order_ok=order_ok and step.y>=previous
		previous=step.y
	check(complete and order_ok and stage.actor_by_id.keys()==original_sources,"Stationary deeper-floor stream completes in nondecreasing room-distance order without changing live roster")
	check(stage.enemies.all(func(d):return stage.grids.has(int(d.radius))),"Every deeper-floor creature's physical navigation grid becomes ready")
	check(stage.enemies.all(func(d):return d.creature!="bandit" or d.bandit_rig!=null) and stage.enemies.all(func(d):return not stage.Skeletons.modular(d) or d.skeleton_rig!=null),"Remote modular body rigs are prepared, not just imported sprite sheets")
	print("Room modular pose warm count ",stage.room_pose_warms," max ms ",stage.room_pose_peak_usec/1000.)
	if DisplayServer.get_name()!="headless":
		stage._process(0.)
		var after:Array=await capture(stage)
		var exact:=before.size()==after.size()
		for i in before.size():
			exact=exact and before[i].get_size()==after[i].get_size() and before[i].get_data()==after[i].get_data()
		check(exact,"Full native pigment, material and lit buffers remain byte-identical at the remote actor across room preparation")
		stage.player=original_player
		stage._process(0.)
		var entrance_after:=await capture(stage)
		var entry_exact:=true
		for i in entry_capture.size():entry_exact=entry_exact and entry_capture[i].get_data()==entrance_after[i].get_data()
		check(entry_exact,"Full illuminated entrance buffers remain identical after all later room assets are ready")
		if "--preview" in OS.get_cmdline_user_args():
			entrance_after[2].save_png("user://room-stream-entry-floor5.png")

func run()->void:
	if not "--runtime-only" in OS.get_cmdline_user_args():matrix()
	if not "--matrix-only" in OS.get_cmdline_user_args():await runtime();await deeper(current_scene.active)
	print("Room streaming audit: ",checks," checks, ",failures," failures");quit(failures)
