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

func pigment(game, at: Vector2) -> float:
	var image: Image = game.world_buffer.get_texture().get_image()
	var center := Vector2i((at + game.painting.position) * .5)
	var total := 0.
	for y in range(center.y - 3, center.y + 3):
		for x in range(center.x - 4, center.x + 4):
			total += image.get_pixel(x, y).get_luminance()
	return total / 48.

func _test_wall_fade(game) -> void:
	for wall: Rect2 in game.walls:
		if wall.size.x < 440. or wall.size.y > 25. or wall.position.y <= game.dungeon_bounds.position.y:
			continue
		var middle := wall.get_center()
		var base := Vector2(middle.x, wall.end.y - 20.)
		var nearby := base + Vector2(70, 0)
		var far := base + Vector2(174, 0)
		game.player = Vector2(middle.x, wall.position.y - 110.)
		await settle()
		var near_base := pigment(game, nearby)
		var far_base := pigment(game, far)
		game.player.y = wall.position.y - 23.
		await settle()
		var near_delta := absf(pigment(game, nearby) - near_base)
		var far_delta := absf(pigment(game, far) - far_base)
		check(near_delta > .008 and far_delta < .004, "camera-facing wall fades locally while the far end stays opaque")
		check(peak(game, far) < .02, "a wall approached from behind stays dark outside the local cutaway")
		var shot: Image = root.get_texture().get_image()
		shot.save_png(OS.get_environment("TEMP").path_join("knight-local-wall-fade.png"))
		return
	check(false, "generated floor supplied a long wall for the cutaway test")

func _test_close_wall(game) -> void:
	for wall: Rect2 in game.walls:
		if wall.size.x < 160. or wall.size.y > 24.:
			continue
		var point := Vector2(wall.get_center().x, wall.end.y)
		var close := point + Vector2(0, 12.)
		var farther := point + Vector2(0, 62.)
		if close.distance_to(game._resolve(close, 11.)) > .1 or farther.distance_to(game._resolve(farther, 11.)) > .1:
			continue
		game.set_process(false)
		game.player = farther
		game._process(0.)
		await settle()
		var sample := point + Vector2(38., -27.)
		var distant := peak(game, sample)
		game.player = close
		game._process(0.)
		await settle()
		var near := peak(game, sample)
		print("South wall light readings at 12 and 62 units: ", near, " / ", distant)
		check(near > distant and distant > .02, "a south-facing brick face gets brighter as the knight hugs the wall")
		game.set_process(true)
		return
	check(false, "found a wall to test close-range light")

func hud_center(image: Image) -> Vector2:
	var pixels := 0
	var center := Vector2.ZERO
	for y in range(18, 68):
		for x in range(1050, 1230):
			if image.get_pixel(x, y).get_luminance() > .27:
				center += Vector2(x, y)
				pixels += 1
	return center / float(pixels) if pixels > 0 else Vector2.INF

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow = current_scene
	await settle()
	check(flow.screen_display.visible,
		"the launcher uses the shared CRT pass with aligned controls")
	var launcher: Image = root.get_texture().get_image()
	launcher.save_png(OS.get_environment("TEMP").path_join("knight-main-menu.png"))
	var option: Button = flow.tuning.main_page.get_child(1)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = option.get_global_rect().get_center()
		click.global_position = click.position
		root.push_input(click)
	await process_frame
	await process_frame
	check(flow.destination == "expedition", "clicking Game Demo still works through the CRT pass")
	if flow.destination != "expedition":
		quit(1)
		return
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
	await settle()
	var dim := peak(game, clear)
	demo.buy_supply("torch")
	demo.inventory.move("torch", "left_arm")
	await settle()
	var lit := peak(game, clear)
	check(lit > dim + .05, "equipping the torch raises the dim lantern to full brightness")
	check(lit > .10 and peak(game, blocked) < .02, "generated wall blocks the torch while adjacent paving reflects it")
	var png: Image = root.get_texture().get_image()
	png.save_png(OS.get_environment("TEMP").path_join("knight-generated-floor.png"))
	check(game.light.get_shader_parameter("wick").z > .8, "equipped torch uses the original full-strength lantern")
	var fixtures: Array = game.plan.fixtures
	game.light_fixture(fixtures[0])
	game.light_fixture(fixtures[1])
	game.light_fixture(fixtures[2])
	game.light_camp()
	var lamps: PackedVector4Array = game.light.get_shader_parameter("fixtures")
	check(lamps[0].z < lamps[1].z and lamps[1].z < lamps[2].z and lamps[2].z < lamps[3].z,
		"candle, torch, brazier and campfire have increasing radii")
	var lamp: Dictionary = fixtures[1]
	var test_point: Vector2 = lamp.position + Vector2(0, 29)
	game.player = game._resolve(test_point + Vector2(110, 75), 11.)
	game.floor_state.lit_fixtures.clear()
	game.floor_state.fire = false
	game._sync_fixtures()
	await settle()
	var baseline: Image = game.lit.get_texture().get_image()
	game.light_fixture(lamp)
	await settle()
	var lit_image: Image = game.lit.get_texture().get_image()
	var center := Vector2i((test_point + game.painting.position) * .5)
	var gain := 0.
	for y in range(center.y - 7, center.y + 12):
		for x in range(center.x - 24, center.x + 25):
			gain += maxf(0., lit_image.get_pixel(x,y).get_luminance() - baseline.get_pixel(x,y).get_luminance())
	check(gain > 4., "a lit wall fixture adds visible light to the floor")
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()
	await _test_wall_fade(game)
	await _test_close_wall(game)
	game.player = source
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
	await settle()
	var live_hud := hud_center(root.get_texture().get_image())
	demo.escape()
	await settle()
	var paused: Image = root.get_texture().get_image()
	check(live_hud.distance_to(hud_center(paused)) < 2., "the floor HUD stays in place when pause opens")
	paused.save_png(OS.get_environment("TEMP").path_join("knight-pause-shared-crt.png"))
	check(demo.dialog.visible and flow.screen_display.visible and game.external_display,
		"the pause menu and floor HUD are composited together before CRT")
	demo.resume_stage()
	demo._survey_ground()
	demo._show_survey()
	await settle()
	check(game.paused and not game.floor_state.mapped.is_empty() and demo.dialog.visible,
		"survey draws seen ground and pauses the dungeon")
	check(flow.screen_display.visible, "pause and HUD share the unwarped screen CRT pass")
	var menu: Image = root.get_texture().get_image()
	menu.save_png(OS.get_environment("TEMP").path_join("knight-filtered-menu.png"))
	demo.resume_stage()
	check(not game.paused, "closing the survey resumes combat")
	quit(failures)
