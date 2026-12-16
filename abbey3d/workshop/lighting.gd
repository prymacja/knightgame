extends SceneTree
# Run with the normal renderer at a fixed 60 fps. Inspect both the raw
# lantern output and the CRT result. The latter must not lift black levels.
var game
var failures := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func settle() -> void:
	for i in 12:
		await process_frame
		game.paused = false
		game.mouse_in_window = false
	await RenderingServer.frame_post_draw

func peak(frame: Image, region: Rect2i) -> float:
	var result := 0.
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			result = maxf(result,frame.get_pixel(x,y).get_luminance())
	return result

func _initialize():
	change_scene_to_file("res://vigil.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.set_physics_process(false)
	game.phase = game.Phase.FIGHT
	game.player = Vector2(1260,290)
	game.settings.distance=10
	game.direction = Vector2.RIGHT
	game.enemies.resize(1)
	var d = game.enemies[0]
	d.pos = Vector2(1450,292)
	d.mode = "wind"
	d.timer = .18
	d.strike = Vector2.LEFT
	await settle()
	var frame = game.get_child(2).get_texture().get_image()
	var region = Rect2i(489,153,42,45)
	check(peak(frame,region)==0.,"no enemy light through the wall")
	check(peak(root.get_texture().get_image(),Rect2i(985,313,64,70))==0.,"CRT preserves unlit black")
	var wall = Rect2i(386,108,32,89)
	check(peak(frame,wall)>.25,"lit masonry has highlights")
	game.player = Vector2(1420,335)
	game.direction = Vector2(1,-.2).normalized()
	d.pos = Vector2(1540,335)
	await settle()
	frame = game.get_child(2).get_texture().get_image()
	check(peak(frame,Rect2i(417,154,45,56))>.08,"light reveals the enemy on the same side")
	game.enemies.clear()
	game.player = game.REGENT+Vector2(0,-130)
	game.direction = Vector2.UP
	await settle()
	var surface = game.get_child(1).get_texture().get_image()
	var helmet := 0
	for y in range(72,94):
		for x in range(147,173):
			var tag = surface.get_pixel(x,y).b
			if tag>.375 and tag<.475:
				helmet += 1
	check(helmet>15,"knight remains above the ribs")
	print("Failures ",failures)
	quit(failures)
