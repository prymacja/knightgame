extends SceneTree

var failures := 0
var checks := 0

func check(condition: bool, words: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", words)
	else:
		print("PASS ", words)

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	for i in 4:
		await process_frame
	var flow = current_scene
	var tuning = flow.tuning
	var hangings: Array[TextureRect] = tuning.startup_tapestries
	check(hangings.size() == 2, "two distinct title tapestries")
	if hangings.size() != 2:
		quit(1)
		return
	var menu: Rect2 = tuning.panel.get_global_rect()
	var window := root.get_visible_rect()
	var art: Array[Image] = []
	for i in 2:
		var hanging: TextureRect = hangings[i]
		var rect := hanging.get_global_rect()
		check(hanging.texture != null and hanging.texture.get_size() == Vector2(104,252), "native 104x252 asset %d" % i)
		check(hanging.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and rect.size == Vector2(208,504), "exact 2x nearest texel scale %d" % i)
		check(window.encloses(rect) and not rect.intersects(menu), "tapestry inside screen and outside menu %d" % i)
		check(hanging.visible and hanging.mouse_filter == Control.MOUSE_FILTER_IGNORE, "visible non-interactive title art %d" % i)
		if hanging.texture != null:
			var img := hanging.texture.get_image()
			art.append(img)
			var solid:=0
			var missing:=0
			for x in range(12,92):
				for y in range(238,251):
					if img.get_pixel(x,y).a > .5:
						solid += 1
					else:
						missing += 1
			check(solid > 50 and missing > 50, "tattered lower edge %d" % i)
	check(art.size() == 2 and art[0].get_data() != art[1].get_data(), "independently authored textiles")
	check(tuning.startup_wall.visible and tuning.startup_wall.get_global_rect()==window,"stone wall covers launcher viewport")
	var default_play:StyleBoxTexture=tuning.main_button.get_theme_stylebox("normal")
	var default_other:StyleBoxTexture=tuning.main_page.get_child(1).get_theme_stylebox("normal")
	var play_fill:=default_play.texture.get_image().get_pixel(16,16)
	var other_fill:=default_other.texture.get_image().get_pixel(16,16)
	check(play_fill.r>other_fill.r+.04 and play_fill.r>play_fill.b+.05 and default_play.get_texture_margin(SIDE_LEFT)==default_other.get_texture_margin(SIDE_LEFT),"Play alone has a dim golden idle fill on the unchanged native pointed grid")
	check(tuning.startup_wall.material.shader==tuning.MenuLight and hangings.all(func(h):return h.material.shader==tuning.MenuLight),"shared warm lamp illuminates wall and moving textiles")
	var first_clock:float=tuning.startup_scene_clock
	for i in 8:await process_frame
	check(tuning.startup_scene_clock>first_clock and hangings[0].material.get_shader_parameter("clock")==tuning.startup_scene_clock,"breeze and flicker receive advancing common clock")
	if DisplayServer.get_name() != "headless":
		var button: Button = tuning.main_page.get_child(0)
		var cursor := button.get_global_rect().get_center()+Vector2(120,0)
		# Capture the resting highlight before the ordinary hover proof.
		var resting_pointer=root.get_node("GamePointer")
		resting_pointer.set_process(false)
		resting_pointer.mouse_inside=true
		var outside:=InputEventMouseMotion.new()
		outside.position=Vector2(24,24)
		outside.global_position=outside.position
		root.push_input(outside,true)
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		var proof_dir:=OS.get_temp_dir().path_join("knightgame-play-highlight")
		DirAccess.make_dir_recursive_absolute(proof_dir)
		root.get_texture().get_image().save_png(proof_dir.path_join("play-idle.png"))
		var pointer=root.get_node("GamePointer")
		pointer.set_process(false)
		pointer.mouse_inside=true
		pointer.set_sensitivity(1.)
		var motion := InputEventMouseMotion.new()
		motion.position = cursor
		motion.global_position = cursor
		root.push_input(motion,true)
		for i in 5:
			await process_frame

		check(button.is_hovered() and button.get_draw_mode()==BaseButton.DRAW_HOVER and not tuning.panel.has_meta("menu_hover_marker"),"actual hovered button receives normal highlight without gauntlet")
		check(pointer.pointer_position.distance_to(cursor)<1.,"root reticle shares the hovered button event")
		await RenderingServer.frame_post_draw
		var folder:=OS.get_temp_dir().path_join("knightgame-ui-overhaul")
		DirAccess.make_dir_recursive_absolute(folder)
		root.get_texture().get_image().save_png(folder.path_join("main-menu.png"))
		pointer.set_process(true)
	tuning.show_settings()
	await process_frame
	check(not hangings[0].visible and not hangings[1].visible, "hide textiles while in Settings")
	check(not tuning.startup_wall.visible,"wall is exclusive to title scene")
	if DisplayServer.get_name()!="headless":
		var style_control:Button=tuning.style_buttons["Darkwood"]
		var visual_scroll:ScrollContainer=tuning.tabs.get_child(tuning.style_tab).get_child(0).get_child(0)
		visual_scroll.ensure_control_visible(style_control)
		for i in 4:await process_frame
		check(visual_scroll.get_global_rect().encloses(style_control.get_global_rect()),"Styles reachable via Visuals scrolling")
		await RenderingServer.frame_post_draw
		var folder:=OS.get_temp_dir().path_join("knightgame-ui-overhaul")
		root.get_texture().get_image().save_png(folder.path_join("visual-styles.png"))
	tuning.close_settings()
	await process_frame
	check(hangings[0].visible and hangings[1].visible, "return to launcher restores both textiles")
	tuning.show_pause()
	await process_frame
	check(not hangings[0].visible and not hangings[1].visible, "title art never overlays pause menu")
	print("Menu tapestry audit: %d checks, failures %d" % [checks,failures])
	quit(failures)
