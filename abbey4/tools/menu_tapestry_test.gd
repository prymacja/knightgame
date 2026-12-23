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
	if DisplayServer.get_name() != "headless":
		var button: Button = tuning.main_page.get_child(1)
		var cursor := button.get_global_rect().get_center()+Vector2(120,0)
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
	tuning.close_settings()
	await process_frame
	check(hangings[0].visible and hangings[1].visible, "return to launcher restores both textiles")
	tuning.show_pause()
	await process_frame
	check(not hangings[0].visible and not hangings[1].visible, "title art never overlays pause menu")
	print("Menu tapestry audit: %d checks, failures %d" % [checks,failures])
	quit(failures)
