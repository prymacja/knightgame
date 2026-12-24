extends SceneTree
const Layout=preload("res://expedition/layout.gd")
const Kind=preload("res://enemy_kind.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func button_for(node:Node,words:String)->Button:
	if node is Button and node.text==words:return node
	for child in node.get_children():
		var found:=button_for(child,words)
		if found!=null:return found
	return null

func wait_floor(demo)->bool:
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	return not demo.loading_floor and demo._in_floor()

func run_shot(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.paused=false
	stage._process(0.)
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var folder:=OS.get_temp_dir().path_join("knightgame-boss-one")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(name+".png"))

func _initialize()->void:
	var plan:=Layout.generate(42,Layout.BOSS_FLOOR,true,false,true,true,true)
	check(Layout.FLOOR_COUNT==10 and Layout.PROCEDURAL_FLOOR_COUNT==9 and plan.custom_floor=="Boss-1","authored tenth floor separate from nine procedural layers")
	check(plan==Layout.generate(-99,Layout.BOSS_FLOOR,false,true,false,false,false),"exact authored plan independent of seed and procedural flags")
	check(plan.walls.size()==Layout.WALL_LIMIT and plan.rocks.size()<=Layout.ROCK_LIMIT and plan.fixtures.size()<8,"shared renderer array capacities")
	for gate:Dictionary in plan.gates:
		check(Layout.exterior_gate(plan,gate.sill),"gate opens only onto exterior: "+gate.kind)
	var grid:=Layout.route_grid(plan)
	var occupied:=plan.duplicate()
	occupied.rocks=plan.rocks.duplicate()
	for spawn:Dictionary in plan.enemies:
		occupied.rocks.append(Vector3(spawn.position.x,spawn.position.y,Kind.clearance(spawn.sprite)))
	check(Layout._prop_routes_ok(plan,grid,Layout.route_grid(occupied)),"enemies, all prop approaches and exit remain reachable with initial foes occupied")
	check(Layout._player_prop_routes_ok(plan,Layout.player_route_grid(plan)),"padded player routes to exit, props and camp")
	check(not Layout.inside_floor(plan,Vector2(300,0)) and Layout.inside_floor(plan,Vector2(824,0)),"old corridor footprint has real exterior, not rectangular fill")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	var play:=button_for(flow.tuning.main_page,"Play")
	check(play!=null and button_for(flow.tuning.main_page,"Dungeon Demo")==null,"only Play accesses the campaign")
	play.pressed.emit()
	await process_frame
	await process_frame
	var demo=flow.active
	demo.store.directory="user://boss1-test-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.pause_stage()
	demo._open_settings(true)
	await process_frame
	var boss:=button_for(flow.tuning.tabs.get_child(flow.tuning.teleport_tab),"Boss-1")
	check(is_instance_valid(boss) and boss.is_visible_in_tree(),"visible Boss-1 Navigation button")
	if boss==null:quit(failures+1);return
	var scroll:ScrollContainer=boss.get_parent().get_parent()
	scroll.ensure_control_visible(boss)
	await process_frame
	check(scroll.get_global_rect().encloses(boss.get_global_rect()),"Boss-1 navigation scroll reachable")
	boss.pressed.emit()
	await process_frame
	await process_frame
	if not await wait_floor(demo):check(false,"Boss-1 load completed");quit(failures);return
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(demo.run.depth==9 and stage.floor_title()=="Boss-1" and stage.inventory==demo.inventory,"actual Navigation enters the shared persistent floor/inventory")
	check(stage.plan.custom_floor=="Boss-1" and stage.has_regent and stage.enemies.size()==plan.enemies.size() and stage.prop_collision.size()==plan.props.size(),"real original ossuary, actors, and prop colliders instantiated")
	check(stage.light.get_shader_parameter("perspective")==true and stage.painting.tiles.generated_bounds==plan.bounds and stage.painting.tiles.floor_regions==plan.floor_regions,"standard volume walls, floor texture and footprint pipeline")
	check(stage.exit_path.size()>2 and stage._resolve(Vector2(300,0),11.).distance_to(Vector2(300,0))>100.,"actual path and void exclusion")
	var bone=stage.REGENT+Vector2(0,-100)
	check(stage._resolve(bone,11.).distance_to(bone)>10.,"Regent bone collision preserved in authored floor")
	check(stage._resolve(Vector2(60,-1000),11.).x>72.,"north chamber perimeter collision active even around Regent")
	if DisplayServer.get_name()!="headless":
		flow.tuning._select_style("Default")
		stage.settings.global_light=.52
		stage.player=Vector2(375,330)
		stage.direction=Vector2.RIGHT
		await run_shot(stage,"boss1-south")
		stage.settings.distance=52.
		stage.zoom_distance=-1.
		stage.player=Vector2(560,-1330)
		stage.direction=Vector2.RIGHT
		await run_shot(stage,"boss1-regent")
		flow.tuning._select_style("Darkwood")
		stage._sync_style()
		check(stage.arena_style=="Darkwood" and stage.zoom.shader==flow.tuning.Styles.PRESETS.Darkwood[0],"actual shared Boss floor applies selected style")
		await run_shot(stage,"boss1-darkwood")
		flow.tuning._select_style("Default")
		stage.settings.global_light=0.
	stage.player=plan.entry
	var old_count:int=stage.plan.props.size()
	check(stage.spawn_destructibles().begins_with("Spawned 5") and stage.plan.props.size()==old_count+5 and stage.floor_state.spawned_props.size()==5,"actual Admin Spawn Destructibles adds five safe persisted props")
	var before_plan:Dictionary=stage.plan.duplicate(true)
	var dispersed:Dictionary=stage.plan.enemies[0]
	stage.actor_by_id[dispersed.id].hp=0.
	var source:Dictionary=stage.plan.enemies[-1]
	stage.actor_by_id[source.id].hp=0.
	var old_colliders:int=stage.prop_collision.size()
	check(stage.break_prop(stage.prop_for_id("boss1_crate")) and stage.prop_collision.size()==old_colliders-1 and not stage.prop_active(stage.prop_for_id("boss1_crate")),"shared destructible break removes actual collider")
	check(demo.open_cache(stage.plan.containers[0]) and stage.floor_state.opened.has("cache_boss1_west"),"shared chest looting grants actual rewards and opens chest")
	stage.light_fixture(stage.plan.fixtures[0])
	check(stage.floor_state.lit_fixtures.has("boss1_torch_west"),"shared torch fixture lights")
	var player_gold:int=demo.inventory.gold
	stage.player=plan.entry
	check(demo.checkpoint(),"Boss-1 checkpoint succeeds")
	demo._interact()
	await process_frame
	check(demo.run.depth==Layout.PROCEDURAL_FLOOR_COUNT-1 and not demo.run.finished,"normal ascent leads to floor nine")
	demo.stage.set_physics_process(false)
	demo.stage.player=demo.stage.plan.exit
	demo._interact()
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	check(demo.run.depth==Layout.BOSS_FLOOR and stage.plan==before_plan and demo.inventory.gold==player_gold,"normal descent returns to identical authored geometry and inventory")
	check(not stage.actor_by_id.has(source.id) and stage.floor_state.broken.has("boss1_crate") and stage.floor_state.opened.has("cache_boss1_west") and stage.floor_state.lit_fixtures.has("boss1_torch_west") and stage.floor_state.corpses.has("corpse_"+source.id) and not stage.floor_state.corpses.has("corpse_"+dispersed.id) and stage.floor_state.spawned_props.size()==5,"kills, loot record, broken/spawned props, opened chest and lit torches persist")
	stage.player=stage.plan.exit
	demo._interact()
	check(demo.run.finished and demo.run.max_depth==10 and demo.run.depth==9,"descent completion only at terminal Boss-1 gate")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await process_frame
	check(demo.run.finished and demo.stage.plan.custom_floor=="Boss-1" and demo.stage.floor_state.broken.has("boss1_crate") and not demo.stage.actor_by_id.has(source.id),"terminal chamber and changes survive save/reload")
	print("Boss-1: %d checks, %d failures"%[checks,failures])
	quit(failures)
