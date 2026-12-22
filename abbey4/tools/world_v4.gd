extends SceneTree

const Region = preload("res://world_region.gd")
const DIRECTORY := "user://world-v4-regression"
var failures := 0

func check(ok: bool, message: String) -> void:
	print("PASS " if ok else "FAIL ", message)
	if not ok:
		failures += 1

func _initialize() -> void:
	call_deferred("_test")

func _capture(label: String) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if OS.get_cmdline_user_args().size() > 0:
		image.save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png"))
	return image

func _town(region: Region) -> void:
	var start := Vector2i(568, 539)
	var reached := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var here: Vector2i = queue.pop_back()
		for step in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
			var cell := here + Vector2i(step)
			if not reached.has(cell) and Rect2i(480, 430, 200, 190).has_point(cell) and region.walkable(cell):
				reached[cell] = true
				queue.append(cell)
	var gates := 0
	for gate in region.spec.town.gates:
		var at := Region.point(gate.position) * 2
		var across := Vector2.DOWN.rotated(deg_to_rad(gate.angle)) * 9
		if reached.has(Vector2i((at / 2).round())) and region.move(at - across, across * 2).distance_to(at + across) < 0.1:
			gates += 1
	check(gates == 5, "Walk through all five gates and reach the keep")
	var houses := 0
	for prop in region.spec.props:
		if prop.kind == "house_two_story" and prop.get("settlement") == "central":
			var foot := Vector2i(Region.point(prop.position).round())
			if not region.walkable(foot) and region.walkable(foot - Vector2i(0, 10)):
				houses += 1
	check(houses == 37, "All 37 timber houses block at ground level and leave their roof overhangs clear")
	check(not region.walkable(Vector2i(550, 456)) and region.move(Vector2(1100, 880), Vector2(0, 60)).y < 912, "Solid perimeter stops a long step")

func _water(region: Region) -> void:
	var count := 0
	var wet := 0
	for bridge in region.spec.bridges:
		var axis := Vector2.from_angle(deg_to_rad(bridge.heading_angle))
		for pair in bridge.parts:
			var center := Region.point(pair)
			var start := (center - axis * 5) * 2
			if region.move(start, axis * 20).distance_to(start + axis * 20) < 0.1:
				count += 1
			for i in range(-18, 19):
				var cell := Vector2i((center + axis.orthogonal() * i).round())
				if region.navigation.get_pixelv(cell).g > 0.5 and region.decks.get_pixelv(cell).r < 0.5 and not region.walkable(cell):
					wet += 1
					break
	check(count == 39 and region.bridges.size() == 39, "Cross all 39 modules of the 38 bridges")
	check(wet > 0 and not region.walkable(Vector2i.ZERO), "Off-deck water and outside territory are blocked")
	var output := OS.get_cmdline_user_args()
	if not output.is_empty():
		region.solids.save_png(output[0].path_join("solids.png"))
		region.decks.save_png(output[0].path_join("decks.png"))

func _click(pos: Vector2) -> void:
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = pos
		mouse.pressed = down
		root.push_input(mouse, true)

func _test() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow = current_scene
	flow.open_destination("expedition")
	var demo = flow.active
	demo.store.directory = DIRECTORY
	demo.seed_text = "42"
	demo._start_run()
	demo._travel("world")
	await process_frame
	var world = demo.stage
	var region: Region = world.region
	check(world.player == Vector2(1182, 1070) and world._nearest_landmark().destination == "town", "Castle gate on arrival")
	_town(region)
	_water(region)
	await _capture("town-crt")
	flow.set_process(false)
	flow.screen_display.hide()
	var normal := await _capture("town")
	world.zoom = 2
	world._update_camera()
	var zoomed := await _capture("close")
	if normal and zoomed:
		var same := true
		for x in range(32, 1240, 16):
			for y in range(32, 590, 16):
				var color := zoomed.get_pixel(x, y)
				same = same and color == zoomed.get_pixel(x+3, y+3) and color == normal.get_pixel(320+(x>>1), 180+(y>>1))
		check(same, "Whole-scene nearest pitch doubles from two to four screen pixels")
	var old_camera: Vector2 = world.camera_offset
	world.player = Vector2(1880, 1660)
	world._update_camera()
	check(world.camera_offset.x > old_camera.x and world.camera_offset.y > old_camera.y and world._nearest_landmark().destination == "dungeon", "Two-axis tracking to monastery")
	await _capture("ruin")
	demo.checkpoint()
	demo._resume_slot(1)
	check(demo.stage.player == Vector2(1880, 1660), "Saved V4 position resumes")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	demo.stage._unhandled_input(key)
	check(demo.stage.pending_destination == "dungeon", "Monastery confirmation")
	demo.stage._confirm()
	await process_frame
	await process_frame
	demo._interact()
	check(demo.run.location == "world" and demo.stage.player == Vector2(1880, 1660), "Floor one exit returns to crossroads")
	demo.teleport("world")
	demo._show_pause()
	demo._open_settings(true)
	await process_frame
	await _capture("navigation")
	flow.tuning.navigate.emit("map_editor")
	await process_frame
	await process_frame
	var editor = demo.map_editor
	await _capture("editor")
	editor.player = Vector2.ZERO
	editor._update_camera()
	var sea := await _capture("sea")
	if sea:
		check(sea.get_pixel(10, 10) == sea.get_pixel(202, 10) and sea.get_pixel(10, 10).b > 0.1, "World-anchored open water continues beyond the region")
	var path := DIRECTORY + "/decorations.json"
	DirAccess.remove_absolute(path)
	editor.region = Region.new(path)
	editor.player = Vector2(1136, 1078)
	editor._update_camera()
	_click(Vector2(640, 360))
	var added: bool = editor.region.extras.size() == 1
	var reopened := Region.new(path)
	check(added and reopened.extras.size() == 1 and reopened.edit("") and reopened.extras.is_empty(), "Editor placement persists and undo removes it")
	demo.escape()
	check(not demo.suspended and demo.run.location == "world", "Closing editor resumes the same stage")
	await process_frame
	await process_frame
	_click(Vector2(1136, 1030) - demo.stage.camera_offset)
	check(demo.stage.pending_destination == "town", "Click castle to confirm")
	demo.stage._confirm()
	await process_frame
	await process_frame
	check(demo.run.location == "town", "Town Map return")
	demo.run.erase("world_version")
	demo.run.location = "world"
	demo.run.map_position = Vector2(1240, 340)
	demo._restore_location()
	check(demo.stage.player == Vector2(1880, 1660) and demo.run.world_version == 4, "Old strip save migrates to the monastery")
	quit(failures)
