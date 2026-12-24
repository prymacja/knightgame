extends SceneTree

# Real click-through menu test, running either headlessly or on GL compatibility.
const NAMES=["penitent","cantor","dragon","drake","small_demon","skeleton","bandit"]
var checks:=0
var failures:=0
var screenshot:=OS.get_cmdline_user_args().find("--screenshot")

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func click(control:Control)->void:
	var where:=control.get_global_transform_with_canvas()*(control.size*.5)
	var motion:=InputEventMouseMotion.new()
	motion.position=where
	motion.global_position=where
	root.push_input(motion,true)
	for down in [true,false]:
		var button:=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT
		button.pressed=down
		button.position=where
		button.global_position=where
		root.push_input(button,true)

func open_panel(tuning)->void:
	tuning.show_settings()
	tuning.tabs.current_tab=tuning.teleport_tab
	check(tuning.enemy_spawner_button.get_parent().get_parent().get_parent()==tuning.tabs and tuning.enemy_spawner_button.get_parent().get_parent().name=="Navigation","Enemy spawner belongs to Navigation")
	check(not tuning.settings_actions.visible,"Navigation omits Back/Reset defaults/Save footer")
	if is_instance_valid(tuning.studio_host) and DisplayServer.get_name()!="headless" and "--navigation-captures" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knightgame-navigation-finished.png"))
	await process_frame
	await process_frame
	click(tuning.enemy_spawner_button)
	await process_frame
	await process_frame
	check(tuning.enemy_spawner_page.visible and not tuning.tabs.visible and not tuning.settings_actions.visible,"Click opens visual enemy spawner without settings footer")
	if is_instance_valid(tuning.studio_host) and DisplayServer.get_name()!="headless" and "--navigation-captures" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knightgame-enemy-spawner-finished.png"))

func preview_check(tuning)->void:
	check(tuning.enemy_spawn_cells.keys()==NAMES,"Every currently spawnable enemy is present exactly once")
	check(tuning.enemy_spawn_cells.penitent.tooltip_text=="Leaping Demon" and tuning.enemy_spawn_cells.cantor.tooltip_text=="Sorcerer Demon","Renamed demon tooltips preserve spawn IDs")
	var visual=true
	for cell in tuning.enemy_spawn_cells.values():
		visual=visual and cell.text.is_empty() and cell.preview.texture is AtlasTexture and cell.preview.mouse_filter==Control.MOUSE_FILTER_IGNORE and cell.preview.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST
		visual=visual and cell.preview.position+cell.pivots[cell.idle_frame*cell.sides+cell.heading]*cell.SPRITE_SCALE==Vector2(floorf(cell.size.x*.5),cell.ground_y)
	check(visual,"Click targets show registered native art at a consistent ground pivot")
	var old_headings:Dictionary={}
	for id in NAMES:
		var cell=tuning.enemy_spawn_cells[id]
		old_headings[id]=cell.heading
		cell._process(1.25)
	var rotated=true
	for id in NAMES: rotated=rotated and tuning.enemy_spawn_cells[id].heading!=old_headings[id]
	check(rotated,"All seven real idle thumbnails rotate on the native atlas")

func select(stage,tuning,id:String)->bool:
	var cell:Button=tuning.enemy_spawn_cells[id]
	var scroll:ScrollContainer=cell.get_parent().get_parent()
	scroll.ensure_control_visible(cell)
	await process_frame
	await process_frame
	var before:int=stage.enemies.size()
	click(cell)
	await process_frame
	var ok:bool=stage.enemies.size()==before+1
	if not ok:
		push_warning("Click on %s: %s"%[id,tuning.status.text])
		return false
	var d=stage.enemies[-1]
	return stage._enemy_sprite(d)==id and d.pos.distance_to(stage.player)>=d.radius+11. and d.pos.distance_to(stage.player)<=160. and stage._resolve(d.pos,d.radius).distance_to(d.pos)<.11 and stage._clear_path(stage.player,d.pos)

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	var tuning=flow.tuning
	check(not tuning.enemy_spawner_page.visible,"No enemy spawning on startup screen")
	flow.open_destination("dungeon")
	await process_frame
	var arena=flow.active
	arena.pause_game()
	arena.player=Vector2(820,340)
	arena.enemies.clear()
	await open_panel(tuning)
	preview_check(tuning)
	if screenshot>=0 and screenshot+1<OS.get_cmdline_user_args().size():
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[screenshot+1])
	for id in NAMES: check(await select(arena,tuning,id),"Dungeon Demo click spawns collision-safe "+id)
	while arena.enemies.size()<arena.MAX_ENEMIES:
		var count:int=arena.enemies.size()
		arena.spawn_random("penitent",true)
		if count==arena.enemies.size(): break
	check(arena.enemies.size()==arena.MAX_ENEMIES,"Nearby spawn search can fill all material slots in open arena")
	tuning._update_enemy_spawn_cells()
	var cap=true
	for cell in tuning.enemy_spawn_cells.values(): cap=cap and cell.disabled
	check(cap and arena.spawn_random("dragon",true).contains("limit") and arena.enemies.size()==arena.MAX_ENEMIES,"At capacity all thumbnails disable and no actor exceeds cap")
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://enemy-spawner-test"
	demo.seed_text="42"
	demo._start_run()
	demo.pause_stage()
	demo._open_settings(false)
	check(tuning.enemy_spawner_button.disabled and not tuning.enemy_spawner_page.visible,"Enemy spawner is unavailable on expedition surface")
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	demo.pause_stage()
	demo._open_settings(false)
	await open_panel(tuning)
	var old:Array=stage.floor_state.spawned_enemies.duplicate(true)
	for id in NAMES: check(await select(stage,tuning,id),"Game Demo click spawns collision-safe "+id)
	check(stage.floor_state.spawned_enemies.size()==old.size()+NAMES.size(),"Expedition clicks register one persistent record each")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	var saved_floor:Dictionary=saved.floors.get(0,saved.floors.get("0",{}))
	check(saved_floor.get("spawned_enemies",[]).size()==stage.floor_state.spawned_enemies.size(),"Actual expedition slot checkpoints each admin spawn")
	var records:Array=stage.floor_state.spawned_enemies.duplicate(true)
	demo._enter_floor(1)
	demo._enter_floor(0,"resume")
	stage=demo.stage
	stage.set_physics_process(false)
	var persists=true
	for record in records:
		persists=persists and stage.actor_by_id.has(record.id) and stage._enemy_sprite(stage.actor_by_id[record.id])==record.sprite
	check(persists,"Expedition spawned IDs and native species survive floor revisit")
	print("Enemy spawner audit: ",checks," checks; failures ",failures)
	quit(failures)
