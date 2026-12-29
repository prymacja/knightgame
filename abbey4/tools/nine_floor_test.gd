extends SceneTree
const Layout=preload("res://expedition/layout.gd")
const Store=preload("res://expedition/run_store.gd")
const Cache=preload("res://expedition/floor_plan_cache.gd")
const EnemyKind=preload("res://enemy_kind.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize()->void:
	run.call_deferred()

func button_for(node:Node,label:String)->Button:
	if node is Button and node.text==label: return node
	for child in node.get_children():
		var found:=button_for(child,label)
		if is_instance_valid(found): return found
	return null

func run()->void:
	var seeds:Array[int]=[0,1,7,17,42,99,12345,-15,2147483647,-2147483648]
	if "--runtime-only" in OS.get_cmdline_user_args(): seeds.clear()
	for seed_value:int in seeds:
		for depth in Layout.PROCEDURAL_FLOOR_COUNT:
			var plan:=Layout.generate(seed_value,depth,true,false,true)
			var label:="%s/%s"%[seed_value,depth+1]
			check(not plan.is_empty(),label+" generated")
			if plan.is_empty(): continue
			check(plan==Layout.generate(seed_value,depth,true,false,true),label+" deterministic")
			check(plan.environment==depth/3 and plan.nine_floor_v1,label+" three floor groups")
			check(plan.enemies.size()==3+depth and plan.enemies.size()<Layout.ENEMY_LIMIT,label+" increasing counts within actor limit")
			check(plan.fixtures.size()+1<=8 and plan.walls.size()==Layout.WALL_LIMIT and plan.rocks.size()<=Layout.ROCK_LIMIT,label+" shader capacities")
			var occupied:=plan.duplicate()
			occupied.rocks=plan.rocks.duplicate()
			var ids:={}
			for e:Dictionary in plan.enemies:
				check(not ids.has(e.id),label+" unique foe")
				ids[e.id]=true
				check(e.hp_scale==1.+.09*depth and e.position.distance_to(plan.entry)>=215.,label+" strength and safe entrance")
				check(Layout._clear(e.position,36.,plan.walls,plan.rocks) and not plan.props.any(func(prop):return Layout._box_gap(Layout.prop_bounds(prop),e.position)<38.),label+" spawn clearance")
				occupied.rocks.append(Vector3(e.position.x,e.position.y,26. if e.sprite=="dragon" else 18.))
			var grid:=Layout.route_grid(plan)
			var crowd:=Layout.route_grid(occupied)
			check(Layout._prop_routes_ok(plan,grid,crowd),label+" reachable enemies, props, exits with enemy occupancy")
			check(Layout._player_prop_routes_ok(plan,Layout.player_route_grid(plan)),label+" padded player routes")
			for prop:Dictionary in plan.props:
				if depth<3: check(prop.kind not in ["urn","sarcophagus","upright_sarcophagus"]+Layout.DEPTH_KINDS,label+" upper props")
				elif depth<6: check(prop.kind in ["urn","sarcophagus","brazier"],label+" middle props")
				else: check(prop.kind in Layout.DEPTH_KINDS+["brazier"],label+" deep props")
			check((not plan.containers.is_empty())==(depth<3),label+" upper chests only")
			if depth==8: check(plan.enemies.any(func(e):return e.sprite=="dragon"),label+" guaranteed final dragon")
	print("Procedural matrix complete: ",checks," checks, ",failures," failures")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://nine-floor-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	var run_id:String=demo.run.id
	var original:Dictionary={}
	var corpse:Dictionary={}
	for depth in Layout.PROCEDURAL_FLOOR_COUNT:
		demo.pause_stage()
		demo._open_settings(true)
		await process_frame
		var button:=button_for(flow.tuning.tabs.get_child(flow.tuning.teleport_tab),"Floor %d"%(depth+1))
		check(is_instance_valid(button) and button.is_visible_in_tree(),"visible navigation option Floor %d"%(depth+1))
		if is_instance_valid(button):
			var scroll:ScrollContainer=button.get_parent().get_parent().get_parent()
			scroll.ensure_control_visible(button)
			await process_frame
			check(scroll.get_global_rect().encloses(button.get_global_rect()),"navigation row physically inside scroll viewport")
			button.pressed.emit()
		await process_frame
		await process_frame
		var until:=Time.get_ticks_msec()+12000
		while demo.loading_floor and Time.get_ticks_msec()<until: await process_frame
		if demo.loading_floor or not demo._in_floor():
			check(false,"navigation could not load floor")
			quit(failures)
			return
		var stage=demo.stage
		stage.set_physics_process(false)
		stage.set_process(false)
		check(demo.run.depth==depth and demo.run.id==run_id and stage.floor_state.nine_floor_v1 and stage.floor_title()=="Floor %d / %d"%[depth+1,Layout.FLOOR_COUNT],"real nav enters persistent floor")
		check(stage.enemies.size()==3+depth+stage.floor_state.get("dungeon_fauna",[]).size() and stage.painting.tiles.environment_theme==depth/3 and stage.painting.masonry.environment_theme==depth/3,"actual actors and native theme")
		for source:Dictionary in stage.plan.enemies:
			var actor=stage.actor_by_id[source.id]
			check(is_equal_approx(actor.max_hp,float(EnemyKind.profile(source.sprite).get("hp",7. if source.sprite=="dragon" else 3.))*source.hp_scale),"actual max health")
		if depth==0:
			original=stage.plan.duplicate(true)
			var source:Dictionary=stage.plan.enemies[0]
			stage.actor_by_id[source.id].hp=0.
			stage.snapshot()
			corpse=stage.floor_state.corpses["corpse_"+source.id].duplicate(true)
			stage.floor_state.opened[stage.plan.containers[0].id]=true
		check(demo.checkpoint(),"checkpoint on Floor %d"%(depth+1))
	# Existing admin cap is shared by the generated actors. The deepest
	# floor uses 11 slots, so one additional live actor remains possible.
	var deepest=demo.stage
	var before_admin:int=deepest.enemies.size()
	var admin_message:String=deepest.spawn_random()
	check(deepest.enemies.size()<=12 and deepest.actor_by_id.size()<=12,"admin spawn respects 12 registered live actors")
	if deepest.enemies.size()==12:
		check(deepest.spawn_random().contains("limit") and deepest.enemies.size()==12,"thirteenth actor refused")
	else:
		check(deepest.enemies.size()==before_admin and admin_message.contains("No room"),"admin refuses overcrowded spawn")
	stage_complete(demo)
	check(demo.run.depth==Layout.BOSS_FLOOR and not demo.run.finished,"procedural floor nine leads to authored Boss-1")
	stage_complete(demo)
	check(not demo.run.finished,"living Boss-1 blocks descent")
	var terminal=demo.stage.boss_actor()
	terminal.hp=0.
	demo.stage.snapshot()
	stage_complete(demo)
	check(not demo.run.finished and demo.run.depth==Layout.BOSS_TWO_FLOOR,"only the defeated Boss-1 unlocks Boss-2")
	stage_complete(demo)
	check(not demo.run.finished,"living Chieftain blocks final descent")
	demo.stage.boss_actor().hp=0.
	demo.stage.snapshot()
	stage_complete(demo)
	check(demo.run.finished and demo.run.max_depth==Layout.FLOOR_COUNT,"defeated Chieftain unlocks terminal completion")
	demo._enter_floor(0,"resume")
	demo.stage.set_physics_process(false)
	check(demo.stage.plan==original and demo.stage.floor_state.corpses[corpse.id]==corpse and demo.stage.floor_state.opened.has(original.containers[0].id),"nine-floor revisit preserves exact layout, corpse and chest")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await process_frame
	check(demo.run.floors.size()==Layout.FLOOR_COUNT and demo.run.finished and demo.stage.plan==original,"all eleven floors and completion survive actual resume")
	# Older completed save: recreate and revisit the exact existing legacy 4th
	# floor, keeping its completion, state and corpse IDs unchanged.
	demo.selected_slot=2
	demo._start_run()
	var old:=Layout.generate(42,3,true,true)
	var old_state:Dictionary=demo._state(3)
	old_state.erase("nine_floor_v1")
	old_state.erase("enemy_tiers_v2")
	old_state.erase("irregular_v1")
	old_state.erase("coffin_pool_v2")
	old_state.erase("plain_gear_pool_v1")
	old_state.erase("recovered_enemy_pool_v1")
	old_state.erase("loot_rules_v2")
	old_state.erase("rare_chests_v2")
	demo.run.finished=true
	demo.run.max_depth=4
	demo._enter_floor(3)
	demo.stage.set_physics_process(false)
	var expected_live:Dictionary=old.duplicate(true)
	Layout.apply_loot_rules(expected_live,demo.stage.floor_state.duplicate(true),42,3)
	check(demo.stage.plan==expected_live and demo.stage.floor_state.keys().has("progression"),"legacy visited fourth floor exact geometry, foes and revised unexposed loot")
	var old_source:Dictionary=old.enemies[0]
	demo.stage.actor_by_id[old_source.id].hp=0.
	demo.stage.snapshot()
	var old_body:Dictionary=demo.stage.floor_state.corpses.get("corpse_"+old_source.id,{})
	demo.checkpoint()
	demo._enter_floor(4)
	demo.stage.set_physics_process(false)
	check(demo.stage.plan.nine_floor_v1 and demo.run.finished and demo.run.max_depth==5,"legacy completed run can explore new fifth floor without losing completion")
	demo._enter_floor(3,"resume")
	check(demo.stage.plan==expected_live and not demo.stage.actor_by_id.has(old_source.id) and demo.stage.floor_state.corpses.get("corpse_"+old_source.id,{})==old_body,"legacy revisit preserves old kill and corpse record")
	var cache:Dictionary=demo.plan_cache.obtain(3)
	cache.enemies.clear()
	check(demo.plan_cache.obtain(3)==old,"cached plan immutable across caller changes")
	print("Nine floor audit: ",checks," checks, ",failures," failures")
	quit(failures)

func stage_complete(demo)->void:
	demo.stage.player=demo.stage.plan.exit
	demo._interact()
