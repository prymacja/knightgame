extends SceneTree

var failures := 0

func check(condition: bool, words: String) -> void:
	print("PASS " if condition else "FAIL ", words)
	if not condition:
		failures += 1

func settle() -> void:
	for frame in 20:
		await process_frame
	await RenderingServer.frame_post_draw

func peak(game, world: Vector2, width: int = 4) -> float:
	var image: Image = game.lit.get_texture().get_image()
	var center := Vector2i((world + game.painting.position) * .5)
	var result := 0.
	for y in range(center.y - width, center.y + width):
		for x in range(center.x - width, center.x + width):
			result = maxf(result, image.get_pixel(x, y).get_luminance())
	return result

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow = current_scene
	flow.open_destination("expedition")
	var demo = flow.active
	demo.store.directory = "user://expedition-render-check"
	demo.seed_text = "42"
	demo._start_run()
	demo._enter_floor(0)
	var game = demo.stage
	game.set_physics_process(false)
	game.enemies.clear()
	game.settings.distance = 20.
	game.mouse_in_window = false
	var source := Vector2.ZERO
	var clear := Vector2.ZERO
	var blocked := Vector2.ZERO
	for wall: Rect2 in game.walls:
		if wall.size.x != 20. or wall.size.y < 115.:
			continue
		var middle := wall.get_center()
		var a := middle - Vector2(102, 0)
		var b := middle - Vector2(27, 0)
		var c := middle + Vector2(44, 0)
		if a.distance_to(game._resolve(a, 16.)) < .1 and c.distance_to(game._resolve(c, 16.)) < .1 and game._clear_path(a, b) and not game._clear_path(a, c):
			source = a
			clear = b
			blocked = c
			break
	check(source != Vector2.ZERO, "found a generated wall separating two walkable receivers")
	if source == Vector2.ZERO:
		quit(1)
		return
	game.player = source
	demo.run.burn = 100.
	await settle()
	var lit := peak(game, clear)
	check(lit > .10 and peak(game, blocked) < .02, "generated wall blocks the torch while adjacent paving reflects it")
	var png: Image = root.get_texture().get_image()
	png.save_png(OS.get_environment("TEMP").path_join("knight-generated-floor.png"))
	demo.run.burn = 0.
	await settle()
	check(peak(game, clear) < lit * .72, "running out of fuel visibly dims the actual light")
	demo.run.burn = 100.
	var foe = game.Devil.new()
	foe.pos = source + Vector2(55, 2)
	foe.facing = -1.
	game.enemies.append(foe)
	game.direction = Vector2.RIGHT
	game.cut = 0
	game.swing = .12
	game.swing_id += 1
	await settle()
	check(game.painting.enemy_poses.has(foe), "existing enemy sprite is drawn on the generated floor")
	check(game.light.get_shader_parameter("trail_alpha") > 0., "existing render-backed slash trail remains visible")
	game.player = source.lerp(blocked, .72)
	var pushed: Vector2 = game._resolve(game.player, 11.)
	check(pushed.distance_to(game.player) > 5., "the same rendered wall blocks the knight")
	game.player = source
	demo._survey_ground()
	demo._show_survey()
	await settle()
	check(game.paused and not game.floor_state.mapped.is_empty() and demo.dialog.visible,
		"survey draws seen ground and pauses the dungeon")
	demo.resume_stage()
	check(not game.paused, "closing the survey resumes combat")
	quit(failures)
