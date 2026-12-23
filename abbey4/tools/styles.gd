extends SceneTree

# Freeze a shared arena frame. Every preview must leave its light buffer intact.
func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow = current_scene
	var menu = flow.tuning
	menu.show_settings()
	menu.tabs.current_tab = menu.style_tab
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var temp := OS.get_environment("TEMP")
	root.get_texture().get_image().save_png(temp.path_join("knight-style-menu.png"))
	flow.open_destination("dungeon")
	await process_frame
	var game = flow.active
	game.set_physics_process(false)
	game.set_process(false)
	game.player = Vector2(646,358)
	game.direction = Vector2(1,.5).normalized()
	game.phase = game.Phase.FIGHT
	game.phase_time = 8.
	game.enemies.resize(1)
	game.enemies[0].pos = Vector2(736,346)
	game.enemies[0].mode = "idle"
	game.mouse_in_window = false
	game.settings.distance = 14.
	game.zoom_distance = -1.
	game.paused = false
	game._process(0.)
	game._update_cover(5.)
	for i in 12: await process_frame
	# Label only the comparison captures. Keep the actual game frame clean.
	var caption := CanvasLayer.new()
	caption.layer=120
	root.add_child(caption)
	var label := Label.new()
	label.position=Vector2(0,626)
	label.size=Vector2(1280,56)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",preload("res://art/menu_ui/alagard_ui.res"))
	label.add_theme_font_size_override("font_size",34)
	label.add_theme_constant_override("outline_size",6)
	caption.add_child(label)
	var reference: PackedByteArray
	var frames := {}
	var names: Array = menu.style_buttons.keys()
	var gallery := Image.create_empty(960,270*5,false,Image.FORMAT_RGB8)
	var fail := false
	for key in names+["Default"]:
		game.hud.markers.hide()
		label.position.y=528 if key in ["Fear & Hunger","Scorched Sun"] else 626
		label.text=key
		menu.style_buttons[key].pressed.emit()
		game._sync_style()
		for i in 5:
			await process_frame
			# Window focus changes can pause a hidden test window.
			menu.hide()
			game.paused=false
		await RenderingServer.frame_post_draw
		var art: Image = game.frame.get_texture().get_image()
		var raw: PackedByteArray = game.lit.get_texture().get_image().get_data()
		if reference.is_empty(): reference=raw
		var fingerprint := hash(art.get_region(Rect2i(430,220,420,280)).get_data())
		var ok: bool = raw==reference and game.arena_style==key
		if frames.has(key): ok = ok and frames[key]==fingerprint
		else: ok = ok and not frames.values().has(fingerprint)
		frames[key]=fingerprint
		print("PASS " if ok else "FAIL ",key)
		fail = fail or not ok
		game.hud.markers.show()
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		var index := names.find(key)-1
		if index>=0:
			var small := shot.duplicate() as Image
			small.resize(480,270,Image.INTERPOLATE_LANCZOS)
			small.convert(Image.FORMAT_RGB8)
			gallery.blit_rect(small,Rect2i(0,0,480,270),Vector2i(index%2*480,index/2*270))
		shot.save_png(temp.path_join("knight-style-%d.png" % names.find(key)))
	# Verify that the cue viewport receives the same shield as Default.
	menu.style_buttons["Darkwood"].pressed.emit()
	game._sync_style()
	label.hide()
	game.guard=true
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var arc: Image = game.hud.cues.get_texture().get_image()
	var visible := arc.get_used_rect().has_area()
	print("PASS " if visible else "FAIL ","styled shield coverage")
	fail = fail or not visible
	root.get_texture().get_image().save_png(temp.path_join("knight-style-guard.png"))
	# Exercise the instructional and end-state overlays without changing runs.
	game.guard=false
	for key in names:
		menu.style_buttons[key].pressed.emit()
		game._sync_style()
		for state in [game.Phase.READY,game.Phase.REST,game.Phase.DEAD,game.Phase.WON]:
			game.phase=state
			game.hp=0. if state==game.Phase.DEAD else 65.
			game.hud.queue_redraw()
			await RenderingServer.frame_post_draw
	gallery.save_png(temp.path_join("knight-styles.png"))
	quit(1 if fail else 0)
