extends SceneTree

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://heraldry-bridge-test"
	demo._choose_knight(1)
	var creator=demo.stage
	creator.seed_override="42"
	creator._crest_roll.pressed.emit()
	await process_frame
	await RenderingServer.frame_post_draw
	if creator._custom.is_empty() or creator.studio!=null: quit(1);return
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-rolled.png"))
	creator._open_studio(true)
	await process_frame
	creator.studio.apply()
	if creator._custom.is_empty():
		push_error(creator._result.text)
		quit(1)
		return
	var crest: String=creator._crest
	print("PASS rolled ",creator._custom.project.charge)
	creator._confirm({})
	await process_frame
	await process_frame
	demo._resume_slot(1)
	await process_frame
	demo.teleport("creator")
	await process_frame
	creator=demo.stage
	if creator._crest!=crest or demo.inventory.appearance.crest!=crest:
		push_error("Lost crest during reload")
		quit(1)
		return
	creator._open_studio(false)
	await process_frame
	var editor=creator.studio
	if editor.tabs.get_tab_count()!=3 or editor.payload.png!=creator._custom.png:
		quit(1)
		return
	print("PASS native editor restored project")
	if editor.tabs.get_combined_minimum_size().x>editor.tabs.size.x or editor.size.x>1280: quit(1);return
	for i in editor.tabs.get_tab_count():
		editor.tabs.current_tab=i
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-editor%d.png"%i))
	editor.tabs.current_tab=1
	editor.searches.charge.text="latin cross"
	editor._populate_gallery("charge",editor.charge_rows)
	if editor.visible_rows.charge.size()!=1: quit(1);return
	editor.lists.charge.item_selected.emit(1)
	await process_frame
	await RenderingServer.frame_post_draw
	if editor.payload.project.charge!="latin-cross": quit(1);return
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-editor-latin.png"))
	editor.tabs.current_tab=0
	editor.searches.pattern.text="tierced per pall"
	editor._populate_gallery("pattern",editor.catalog.patterns)
	if editor.visible_rows.pattern.is_empty(): quit(1);return
	editor.lists.pattern.item_selected.emit(0)
	await process_frame
	await RenderingServer.frame_post_draw
	if editor.payload.project.pattern!="ih-pattern-tierced-pall": quit(1);return
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("knight-editor-tierced.png"))
	editor.searches.charge.text=""
	editor._populate_gallery("charge",editor.charge_rows)
	editor.lists.charge.item_selected.emit(4)
	await process_frame
	if editor.payload.project.charge!=editor.charge_rows[3].id: quit(1);return
	creator.dismiss_prompt()
	await process_frame
	quit(0 if creator._crest==crest else 1)
