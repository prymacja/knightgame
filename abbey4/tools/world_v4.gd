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
			if region.walkable(foot) and region.solids.get_pixelv(foot).r>.5 and not region.can_place_decoration(foot):
				houses += 1
	check(houses == 37, "All 37 timber house footprints are freely traversable but remain unavailable to editor props")
	check(region.walkable(Vector2i(550,456)) and region.solids.get_pixel(550,456).r>.5 and region.move(Vector2(1100,880),Vector2(0,60)).is_equal_approx(Vector2(1100,940)),"World town wall is freely walkable through its full formerly solid footprint")
	var house:Vector2=Vector2.ZERO
	for prop in region.spec.props:
		if prop.kind=="house_two_story": house=Region.point(prop.position)*Region.PITCH;break
	check(house!=Vector2.ZERO and region.valid_arrival(house)==house,"Saved arrival inside a house keeps its exact position")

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
				if region.navigation.get_pixelv(cell).g > 0.5 and region.decks.get_pixelv(cell).r < 0.5 and region.walkable(cell):
					wet += 1
					break
	check(count == 39 and region.bridges.size() == 39, "Cross all 39 modules of the 38 bridges")
	check(wet > 0, "Off-deck rivers allow travel")
	# Walk bank to bank in both directions across varied, unbridged river
	# stretches. The navigation masks keep lakes/outside region separate.
	var ford_count := 0
	for crossing in [[Vector2i(580,131), Vector2i.RIGHT], [Vector2i(268,501), Vector2i.DOWN],
			[Vector2i(702,650), Vector2i.RIGHT], [Vector2i(340,850), Vector2i.RIGHT]]:
		var center: Vector2i = crossing[0]
		var axis: Vector2i = crossing[1]
		var bank_a := center - axis * 9
		var bank_b := center + axis * 9
		var center_nav := region.navigation.get_pixelv(center)
		var a := Vector2(bank_a) * Region.PITCH
		var b := Vector2(bank_b) * Region.PITCH
		if center_nav.r > .5 and center_nav.g > .5 and center_nav.b < .5 \
				and region.decks.get_pixelv(center).r < .5 \
				and region.navigation.get_pixelv(bank_a).g < .5 and region.navigation.get_pixelv(bank_b).g < .5 \
				and region.move(a, b - a).distance_to(b) < .1 and region.move(b, a - b).distance_to(a) < .1:
			ford_count += 1
	check(ford_count == 4, "Cross four unbridged rivers bank-to-bank in both directions")
	var river := Vector2i(580,131)
	check(region.valid_arrival(Vector2(river) * Region.PITCH) == Vector2(river) * Region.PITCH, "A player saved in a river keeps their position on arrival")
	check(not region.edit("oak", river), "River travel does not permit wet-land decorations")
	var lakes := [Vector2i(739,231), Vector2i(299,430), Vector2i(868,688)]
	var lake_count := 0
	for lake in lakes:
		if region.navigation.get_pixelv(lake).b > .5 and region.walkable(lake) and not region.can_place_decoration(lake) and region.valid_arrival(Vector2(lake)*Region.PITCH)==Vector2(lake)*Region.PITCH:
			lake_count += 1
	check(lake_count==lakes.size(),"All representative lakes are traversable, saved arrival is exact, and wet decoration remains forbidden")
	var edge:=Vector2i(-1,Region.SIZE.y/2)
	for x in Region.SIZE.x:
		if region.walkable(Vector2i(x,edge.y)): edge.x=x;break
	var edge_world:=Vector2(edge)*Region.PITCH
	var stopped:=region.move(edge_world,Vector2(-160,0))
	check(edge.x>0 and not region.walkable(edge-Vector2i(1,0)) and not region.walkable(Vector2i.ZERO) and region.walkable(Vector2i((stopped/Region.PITCH).round())) and stopped.x>=edge_world.x-Region.PITCH,"Only actual territory outline prevents walking into the outside")
	var output := OS.get_cmdline_user_args()
	if not output.is_empty():
		region.solids.save_png(output[0].path_join("solids.png"))
		region.decks.save_png(output[0].path_join("decks.png"))

func _speed_cases(region:Region)->Dictionary:
	var cases:Dictionary={}
	for y in range(20,Region.SIZE.y-20,3):
		if cases.size()==4: break
		for x in range(20,Region.SIZE.x-20,3):
			var cell:=Vector2i(x,y)
			if not region.walkable(cell) or not region.walkable(cell+Vector2i(3,0)): continue
			var nav:=region.navigation.get_pixelv(cell)
			if maxf(nav.g,nav.b)>.5: continue
			var road:=region.road_field.get_pixelv(cell)
			var town:=region.settlement_field.get_pixelv(cell)
			var world:=Vector2(cell)*Region.PITCH
			if cases.has("rough") and (cases.has("path") or road.r<=.8 or road.g>=.1 or town.r>=.1) and (cases.has("road") or road.g<=.8 or town.r>=.1) and (cases.has("town") or town.r<=.9): continue
			var speed:=region.travel_multiplier(world)
			if not cases.has("rough") and is_equal_approx(speed,Region.ROUGH_SPEED):
				cases.rough=world
			if not cases.has("path") and road.r>.8 and road.g<.1 and town.r<.1 and speed>1.07 and speed<1.20:
				cases.path=world
			if not cases.has("road") and road.g>.8 and town.r<.1 and speed>1.22:
				cases.road=world
			if not cases.has("town") and town.r>.9 and speed>1.22:
				cases.town=world
	check(cases.size()==4,"Actual native fields contain distinct rough, dirt path, cobble road and paved-town speed cases")
	if cases.has("path"):
		var center:=Vector2i(Vector2(cases.path)/Region.PITCH)
		var feather:=false
		var expanded:=false
		for dy in range(-14,15):
			for dx in range(-14,15):
				var cell:=center+Vector2i(dx,dy)
				if not region.walkable(cell): continue
				var native:=Vector2(cell)*Region.PITCH
				var adjusted:=region.travel_multiplier(native)
				feather=feather or (is_equal_approx(region._road_speed(cell),Region.ROUGH_SPEED) and adjusted>Region.ROUGH_SPEED+.015 and adjusted<Region.PATH_SPEED)
				expanded=expanded or (Vector2(dx,dy).length()>=8. and Vector2(dx,dy).length()<=14. and is_equal_approx(region._road_speed(cell),Region.ROUGH_SPEED) and adjusted>Region.ROUGH_SPEED+.015 and adjusted<Region.PATH_SPEED)
		check(feather,"Native road shoulder grants a feathered partial boost where road ink itself is absent")
		check(is_equal_approx(Region.ROAD_FEATHER_NATIVE,14.) and expanded,"Doubled road shoulder still gives a gradual speed boost beyond the old seven-cell range")
	return cases

func _advance_to(world,target:Vector2)->void:
	for i in 300:
		var remaining:float=world.player.distance_to(target)
		if remaining<.015: break
		var speed:float=world.WALK_SPEED*world.region.travel_multiplier(world.player)
		world._process(minf(1./60.,remaining/speed))

func _actual_speeds(world,cases:Dictionary)->void:
	var actual:Dictionary={}
	var old:Vector2=world.player
	for key:String in cases:
		world.player=cases[key]
		var press:=InputEventKey.new()
		press.physical_keycode=KEY_D
		press.pressed=true
		Input.parse_input_event(press)
		Input.flush_buffered_events()
		var before:Vector2=world.player
		var expected:float=world.WALK_SPEED*world.region.travel_multiplier(before)/60.
		world._process(1./60.)
		actual[key]=world.player.distance_to(before)
		var release:=press.duplicate() as InputEventKey
		release.pressed=false
		Input.parse_input_event(release)
		Input.flush_buffered_events()
		check(absf(actual[key]-expected)<.025,"Real keyboard step on "+key+" matches field-derived speed")
	if actual.size()==4:
		check(actual.rough<actual.path and actual.path<actual.road and actual.town>actual.path,"Actual world travel is slower in rough terrain, faster on paths, fastest on cobble/town: "+str(actual))
	world.player=old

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
	# Drive the actual World Map's movement from keyboard input across a
	# non-deck river. Test with one deterministic frame and restore the town.
	var old_player: Vector2 = world.player
	world.set_process(false)
	_actual_speeds(world,_speed_cases(region))
	var bank_a := Vector2(571, 131) * Region.PITCH
	var bank_b := Vector2(589, 131) * Region.PITCH
	world.player = bank_a
	var movement_key := InputEventKey.new()
	movement_key.physical_keycode = KEY_D
	movement_key.pressed = true
	Input.parse_input_event(movement_key.duplicate())
	Input.flush_buffered_events()
	await process_frame
	_advance_to(world,bank_b)
	var release_key: InputEventKey = movement_key.duplicate()
	release_key.pressed = false
	Input.parse_input_event(release_key.duplicate())
	Input.flush_buffered_events()
	check(world.player.distance_to(bank_b) < .1 and world.is_walking, "Actual World Map keyboard movement fords a river")
	# Reuse actual keyboard-driven motion, now crossing a wall and lake.
	world.player=Vector2(1100,880)
	movement_key.physical_keycode=KEY_S
	Input.parse_input_event(movement_key.duplicate())
	Input.flush_buffered_events()
	_advance_to(world,Vector2(1100,912))
	await _capture("wall-walk")
	_advance_to(world,Vector2(1100,940))
	release_key.physical_keycode=KEY_S
	Input.parse_input_event(release_key.duplicate())
	Input.flush_buffered_events()
	check(world.player.distance_to(Vector2(1100,940))<.1,"Actual World Map keyboard steps through the town perimeter")
	world.player=Vector2(850,688)*Region.PITCH
	movement_key.physical_keycode=KEY_D
	Input.parse_input_event(movement_key.duplicate())
	Input.flush_buffered_events()
	_advance_to(world,Vector2(868,688)*Region.PITCH)
	release_key.physical_keycode=KEY_D
	Input.parse_input_event(release_key.duplicate())
	Input.flush_buffered_events()
	check(world.player.distance_to(Vector2(868,688)*Region.PITCH)<.1,"Actual World Map keyboard steps into a lake interior")
	await _capture("lake-walk")
	world.player = old_player
	world._update_camera()
	world.set_process(true)
	await _capture("town-crt")
	flow.set_process(false)
	flow.screen_display.hide()
	var pointer:=root.get_node("GamePointer")
	pointer.set_process(false)
	pointer.reticle.hide()
	world.set_process(false)
	# The expedition owns the outdoor day/night tint clock independently
	# of the frozen World and Flow. Hold exactly the same light sample
	# in both zooms rather than allowing a 1-LSB grading drift per frame.
	var clock_running:bool=demo.is_processing()
	demo.set_process(false)
	var normal := await _capture("town")
	world.zoom = 2
	world._update_camera()
	var zoomed := await _capture("close")
	if normal and zoomed:
		var same := true
		for x in range(32, 1240, 16):
			for y in range(96, 590, 16):
				# The fixed HUD pointer and player are not ground art. Compare
				# only static world cells outside the actor and prompt areas.
				if Rect2i(430,80,420,500).has_point(Vector2i(x,y)): continue
				var color := zoomed.get_pixel(x, y)
				same = same and color == zoomed.get_pixel(x+3, y+3) and color == normal.get_pixel(320+(x>>1), 180+(y>>1))
		check(same,"Static world art nearest pitch doubles from two to four screen pixels; the root HUD remains independent")
	pointer.set_process(true)
	world.set_process(true)
	demo.set_process(clock_running)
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
	check(demo.stage.pending_destination=="dungeon" and not is_instance_valid(demo.stage.prompt_layer),"Monastery directly queues the outdoor approach")
	await process_frame
	await process_frame
	var monastery=demo.stage
	var surface_arrival:bool=demo.run.location=="monastery" and not demo._in_floor() and monastery.player==monastery.native_layout.entry
	if not surface_arrival:check(false,"World Gate enters distinct native monastery map");quit(failures+1);return
	monastery.player=monastery.landmarks[0].position
	monastery._unhandled_input(key)
	await process_frame
	await process_frame
	var load_deadline:=Time.get_ticks_msec()+60000
	while demo.loading_floor and Time.get_ticks_msec()<load_deadline:
		await process_frame
	check(surface_arrival and demo._in_floor(),"Interactive monastery entrance descends only after reaching the local gate")
	demo._interact()
	var at_monastery:bool=demo.run.location=="monastery" and demo.stage.player==demo.stage.landmarks[0].position
	if at_monastery:
		demo.stage.player=demo.stage.landmarks[1].position
		demo.stage._unhandled_input(key)
		await process_frame
		await process_frame
	check(at_monastery and demo.run.location=="world" and demo.stage.player==Vector2(1880,1660),"Floor one ascends to ruins and path returns to saved crossroads")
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
	check(demo.stage.pending_destination == "town" and not is_instance_valid(demo.stage.prompt_layer), "Click castle to enter directly")
	await process_frame
	await process_frame
	check(demo.run.location == "town", "Town Map return")
	demo.run.erase("world_version")
	demo.run.location = "world"
	demo.run.map_position = Vector2(1240, 340)
	demo._restore_location()
	check(demo.stage.player == Vector2(1880, 1660) and demo.run.world_version == 4, "Old strip save migrates to the monastery")
	print("World map audit failures ",failures)
	quit(failures)
