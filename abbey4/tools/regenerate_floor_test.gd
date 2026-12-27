extends SceneTree
const Layout=preload("res://expedition/layout.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frames(n:=2)->void:
	for i in n:await process_frame
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://regenerate-floor-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo._enter_floor(0)
	demo.stage.set_physics_process(false)
	var old_zero:Dictionary=demo.stage.plan.duplicate(true)
	demo.stage.floor_state.opened["sentinel_old"]=true
	check(demo.checkpoint(),"Original floor checkpoint")
	demo._enter_floor(1)
	demo.stage.set_physics_process(false)
	var before:Dictionary=demo.stage.plan.duplicate(true)
	var old_stage=demo.stage
	demo.stage.hp=73;demo.stage.stamina=67.
	demo.inventory.gold=123
	demo.stage.floor_state.opened["sentinel_open"]=true
	demo.stage.floor_state.broken["sentinel_crate"]=true
	demo.stage.floor_state.lit_fixtures["sentinel_light"]=true
	demo.stage.floor_state.anchor=true
	demo.stage.floor_state.player_drops={"sentinel_drop":{"position":demo.stage.player,"items":{"gold":1}}}
	demo.pause_stage()
	demo._open_settings(false)
	await frames()
	var button:Button=flow.tuning.regenerate_level_button
	check(button.text=="Regenerate level" and not button.disabled,"Actual Admin command available on procedural floor")
	button.pressed.emit()
	var stage=demo.stage
	stage.set_physics_process(false)
	check(stage!=old_stage and demo.run.depth==1 and demo.run.seed==42,"Only active procedural floor was replaced, run seed retained")
	var replacement_seed:int=stage.floor_seed()
	check(replacement_seed!=42 and stage.plan.walls!=before.walls and stage.plan.enemies!=before.enemies and stage.plan.props!=before.props,"Fresh private layout and population seed, enemies and props regenerated")
	check(stage.floor_state.get("layout_seed")==replacement_seed and stage.floor_state.opened.is_empty() and stage.floor_state.broken.is_empty() and not stage.floor_state.anchor and not stage.floor_state.get("player_drops",{}).has("sentinel_drop"),"New floor ledger retains no prior loot/prop state or camp anchor")
	check(stage.hp==73 and is_equal_approx(stage.stamina,67.) and demo.inventory.gold==123 and stage.player.distance_to(stage.plan.entry)<5.,"Health, stamina, inventory retained and new safe arrival")
	check(demo.run.floors[0].opened.has("sentinel_old"),"Other floor ledger untouched")
	var new_plan:Dictionary=stage.plan.duplicate(true)
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.floors[1].layout_seed==replacement_seed and saved.seed==42 and saved.floors[0].opened.has("sentinel_old"),"Exact new floor seed persisted on disk")
	demo._enter_floor(0,"resume")
	demo.stage.set_physics_process(false)
	check(demo.stage.plan.walls==old_zero.walls and demo.stage.floor_state.opened.has("sentinel_old"),"Other generated floor retains original geometry")
	demo._enter_floor(1,"resume")
	demo.stage.set_physics_process(false)
	check(demo.stage.plan.walls==new_plan.walls and demo.stage.plan.enemies==new_plan.enemies and demo.stage.floor_seed()==replacement_seed,"Re-entry restores new private plan")
	demo._resume_slot(demo.run.slot)
	await frames()
	while demo.loading_floor:await process_frame
	demo.stage.set_physics_process(false)
	check(demo.stage.floor_seed()==replacement_seed and demo.stage.plan.walls==new_plan.walls,"Save/resume restores regenerated geometry")
	# A second deliberate regeneration must generate another different
	# seed, not reuse the async cache's existing layout.
	check(demo.regenerate_floor() and demo.stage.floor_seed()!=replacement_seed,"Repeat regeneration replaces private seed again")
	demo.stage.set_physics_process(false)
	demo._enter_floor(Layout.BOSS_FLOOR)
	demo.stage.set_physics_process(false)
	demo.pause_stage();demo._open_settings(false)
	check(not demo.can_regenerate_floor() and flow.tuning.regenerate_level_button.disabled,"Authored Boss-1 cannot be replaced with a procedural layout")
	if DisplayServer.get_name()!="headless":
		demo._enter_floor(1)
		demo.stage.set_physics_process(false)
		demo.stage.settings.global_light=.38
		await frames(5);await RenderingServer.frame_post_draw
		var folder:=OS.get_temp_dir().path_join("knightgame-regeneration")
		DirAccess.make_dir_recursive_absolute(folder)
		root.get_texture().get_image().save_png(folder.path_join("regenerated-floor.png"))
	print("Floor regeneration audit: ",checks," checks, ",failures," failures")
	quit(failures)
