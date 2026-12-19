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

func _test_wall_fade(game) -> void:
	for wall: Rect2 in game.walls:
		if wall.size.x < 440. or wall.size.y > 25. or wall.position.y <= game.dungeon_bounds.position.y:
			continue
		var start := Vector2.ZERO
		for x in range(int(wall.position.x)+30,int(wall.end.x)-200,20):
			var trial := Vector2(x,wall.position.y-60.)
			if game._clear_path(trial,Vector2(x,wall.position.y-12.),11.) and game._clear_path(trial,Vector2(x+48,wall.position.y-48.),8.) and game._clear_path(Vector2(x,wall.position.y-23.),Vector2(x+48,wall.position.y-48.),5.):
				start=trial
				break
		if start==Vector2.ZERO:
			continue
		var nearby := Vector2(start.x+48.,wall.position.y-48.)
		var far := nearby+Vector2(128.,0.)
		game.set_process(false)
		game.player = start
		for i in 32:
			game._update_cover(1./60.)
		game._process(0.)
		await settle()
		var index: int = game.walls.find(wall)
		var open := _wall_count(game,nearby,index)
		var torch_far := _wall_count(game,far,index)
		game.inventory.move("torch","backpack")
		for i in 32:
			game._update_cover(1./60.)
		game._process(0.)
		await settle()
		print("Wall samples (near, torch far, dim far): ",open," / ",torch_far," / ",_wall_count(game,far,index))
		check(open==0 and _wall_count(game,nearby,index)==0 and _wall_count(game,far,index)>60,
			"direct light fully clears the near section while distant masonry stays solid")
		# Approach diagonally with the dim lamp. The base is out of
		# range but its projection overlaps visible paving.
		game.player = Vector2(start.x,wall.position.y-112.)
		for offset in [-6.,0.,6.]:
			game.player.x = start.x+offset
			for i in 32:
				game._update_cover(1./60.)
			game._process(0.)
			await settle()
			check(_wall_count(game,nearby,index)==0,
				"no masonry strip obscures lit paving at lateral offset %d" % offset)
		root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knight-wall-strip.png"))
		game.player.x = start.x
		game.inventory.move("torch","left_arm")
		game.player.y = wall.end.y+24.
		for i in 15:
			game._update_cover(1./60.)
		game._process(0.)
		await settle()
		var midway := _wall_count(game,nearby,index)
		for i in 17:
			game._update_cover(1./60.)
		game._process(0.)
		await settle()
		var solid := _wall_count(game,nearby,index)
		print("Horizontal face coverage: ",open," / ",midway," / ",solid)
		check(midway>0 and midway<solid and solid>60,"southbound passage restores the wall gradually")
		game.set_process(true)
		game.player = start
		await settle()
		await settle()
		var shot: Image = root.get_texture().get_image()
		shot.save_png(OS.get_environment("TEMP").path_join("knight-local-wall-fade.png"))
		return
	check(false, "generated floor supplied a long wall for the cutaway test")

func _wall_count(game, at: Vector2, wall: int) -> int:
	var tags: Image = game.surface_buffer.get_texture().get_image()
	var center := Vector2i((at+game.painting.position)*.5)
	var count := 0
	for y in range(center.y-5,center.y+5):
		for x in range(center.x-5,center.x+5):
			var tag := tags.get_pixel(x,y)
			if tag.b>.93 and roundi(tag.g*32.)==wall+1:
				count+=1
	return count

func _test_joined_projection(game) -> void:
	for i in game.walls.size():
		var host: int = game.wall_join[i]
		if host<0:
			continue
		var wall: Rect2 = game.walls[i]
		var face: Rect2 = game.walls[host]
		var sample := Vector2(wall.get_center().x,face.position.y-36.)
		for dx in [-42.,42.]:
			var approach := sample+Vector2(dx,0.)
			if not game._clear_path(approach,sample,4.) or approach.distance_to(game._resolve(approach,11.))>.1:
				continue
			game.player=approach
			await settle()
			await settle()
			check(_wall_count(game,sample,i)==0 and _wall_count(game,sample,host)==0,
				"both the wall and its projecting vertical join clear together")
			root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knight-joined-fade.png"))
			return
	check(false,"a joined wall has a clear north approach")

func _test_mounted_fade(game, mount: Dictionary) -> void:
	var wall: Rect2 = game.walls[mount.wall]
	var foot: Vector2 = game._fixture_foot(mount)
	var wick: Vector2 = game._wall_fixture_wick(mount,foot)
	game.player = Vector2(foot.x,wall.position.y-18.)
	game.light_fixture(mount)
	await settle()
	await settle()
	var tags: Image = game.surface_buffer.get_texture().get_image()
	var center := Vector2i((wick+game.painting.position)*.5)
	var remaining := 0
	for y in range(center.y-16,center.y+18):
		for x in range(center.x-9,center.x+9):
			var tag := tags.get_pixel(x,y)
			if roundi(tag.g*32.)==mount.wall+1 and (absf(tag.b-.215)<.005 or absf(tag.b-.27)<.005):
				remaining+=1
	check(remaining==0 and _wall_count(game,wick,mount.wall)==0,
		"the mounted torch, flame and directly lit wall all clear together")
	game.floor_state.lit_fixtures.erase(mount.id)
	game._sync_fixtures()

func _test_short_sconce_wall(game) -> void:
	# Seed 42 has a short torch-bearing wall ending at a doorway.
	var mount: Dictionary = game.plan.fixtures[3]
	var wall: Rect2 = game.walls[mount.wall]
	var wick: Vector2 = game._fixture_emitter(mount)
	game.light_fixture(mount)
	game.inventory.move("torch","backpack")
	game.player = Vector2(wall.end.x+128.,wall.position.y-30.)
	await settle()
	await settle()
	var tags: Image = game.surface_buffer.get_texture().get_image()
	var center := Vector2i((wick+game.painting.position)*.5)
	var flame := 0
	for y in range(center.y-12,center.y+4):
		for x in range(center.x-6,center.x+6):
			var tag := tags.get_pixel(x,y)
			if absf(tag.b-.27)<.005 and roundi(tag.g*32.)==mount.wall+1:
				flame+=1
	check(flame>4 and _wall_count(game,wick+Vector2(24,0),mount.wall)>60,
		"a solid foreground wall cannot paint over its burning sconce")
	game.player = Vector2(wall.end.x+42.,wall.get_center().y)
	await settle()
	await settle()
	var clear := true
	for dx in range(12,int(wall.size.x)-10,20):
		clear = clear and _wall_count(game,Vector2(wall.position.x+dx,wick.y),mount.wall)==0
	check(clear,"side light at a jamb clears the entire short wall run")
	root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knight-short-wall.png"))
	game.floor_state.lit_fixtures.erase(mount.id)
	game._sync_fixtures()
	game.inventory.move("torch","left_arm")

func _test_slash_marker(game) -> void:
	game.set_process(false)
	game.direction=Vector2.RIGHT
	game._process(0.)
	await settle()
	var marker: Vector2 = game.hud._slash_marker()
	var origin: Vector2 = game.hud._screen(game.player-Vector2(0,36.+game.jump_height()))
	var expected: float = game.Cut.REACH*720./game.view_size.y
	var armed: Image = game.frame.get_texture().get_image()
	var hand: String = game.inventory.location("sword")
	game.inventory.move("sword","backpack")
	game.hud.queue_redraw()
	await settle()
	var unarmed: Image = game.frame.get_texture().get_image()
	var changed := 0
	for y in range(-6,7):
		for x in range(-6,7):
			var pixel := Vector2i(marker)+Vector2i(x,y)
			if armed.get_pixelv(pixel).get_luminance()>unarmed.get_pixelv(pixel).get_luminance()+.2:
				changed+=1
	check(absf(marker.distance_to(origin)-expected)<.01 and changed>8,
		"the slash range ring tracks sword reach and disappears on unequip")
	game.inventory.move("sword",hand)
	await settle()
	game.guard = true
	await process_frame
	await process_frame
	check(game.hud.guard_alpha>0. and game.hud.guard_alpha<1. and game.hud.sword_alpha<1.,
		"guard and sword reticles crossfade")
	await settle()
	check(game.hud.guard_alpha==1. and game.hud.sword_alpha==0.,"guard hides the sword range ring")
	game.guard = false
	game.swing = .2
	await settle()
	check(game.hud.guard_alpha==0. and game.hud.sword_alpha==0.,"both reticles clear during attacks")
	game.swing = 0.
	game.set_process(true)

func _test_gate(game) -> void:
	var gate: Dictionary = game.plan.gates[0]
	game.player = gate.sill+Vector2(62,48)
	await settle()
	await settle()
	var tags: Image = game.surface_buffer.get_texture().get_image()
	var center := Vector2i((gate.sill+game.painting.position)*.5)
	var uniform_surface := true
	for y in range(center.y-39,center.y-5):
		for x in range(center.x-8,center.x+8):
			var tag := tags.get_pixel(x,y)
			if absf(tag.b-.96)>.004 or roundi(tag.g*32.)!=gate.wall+1:
				uniform_surface=false
	check(uniform_surface,"the gate replaces every underlying brick and mortar relief sample")
	root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knight-solid-gate.png"))

func face_mean(game, world: Vector2) -> float:
	var image: Image = game.lit.get_texture().get_image()
	var center := Vector2i((world+game.painting.position)*.5)
	var total := 0.
	for y in range(center.y-7,center.y+7):
		for x in range(center.x-12,center.x+12):
			total += image.get_pixel(x,y).get_luminance()
	return total/336.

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
		for i in 45:
			game._update_cover(1./60.)
		game._process(0.)
		await settle()
		var sample := point + Vector2(38., -27.)
		var distant := face_mean(game,sample)
		game.player = close
		for i in 45:
			game._update_cover(1./60.)
		game._process(0.)
		await settle()
		var near := face_mean(game,sample)
		print("South wall light readings at 12 and 62 units: ", near, " / ", distant)
		check(near > distant and distant > .02, "a south-facing brick face gets brighter as the knight hugs the wall")
		game.set_process(true)
		return
	check(false, "found a wall to test close-range light")

func red_pixels(game, world: Vector2, width: int) -> int:
	var image: Image = game.lit.get_texture().get_image()
	var center := Vector2i((world+game.painting.position)*.5)
	var count := 0
	for y in range(maxi(0,center.y-width),mini(image.get_height(),center.y+width)):
		for x in range(maxi(0,center.x-width),mini(image.get_width(),center.x+width)):
			var rgb := image.get_pixel(x,y)
			if rgb.r>.88 and rgb.g<.12 and rgb.b<.12:
				count += 1
	return count

func hud_center(image: Image) -> Vector2:
	var pixels := 0
	var center := Vector2.ZERO
	for y in range(18, 68):
		for x in range(1050, 1230):
			if image.get_pixel(x, y).get_luminance() > .27:
				center += Vector2(x, y)
				pixels += 1
	return center / float(pixels) if pixels > 0 else Vector2.INF

func _overlap_tags(game, region: Rect2, exposed: Image, prop: Image, combined: Image) -> Vector2i:
	var result := Vector2i.ZERO
	var low := Vector2i((region.position+game.painting.position)*.5)
	var high := Vector2i((region.end+game.painting.position)*.5)
	for y in range(low.y,high.y):
		for x in range(low.x,high.x):
			var actor_tag := exposed.get_pixel(x,y).b
			var prop_tag := prop.get_pixel(x,y).b
			if actor_tag <= .375 or actor_tag >= .475 or prop_tag < .209 or prop_tag > .221:
				continue
			result.x += 1
			var visible := combined.get_pixel(x,y).b
			if visible > .375 and visible < .475:
				result.y += 1
	return result

func _test_chest_depth(game, cache: Dictionary) -> void:
	var foot: Vector2 = cache.position+Vector2(0,9)
	var box := Rect2(foot-Vector2(22,33),Vector2(44,30))
	game.set_process(false)
	var image: Image
	for behind: bool in [true,false]:
		game.player = foot+Vector2(0,-6. if behind else 16.)
		game.floor_state.opened[cache.id] = true
		game._process(0.)
		await settle()
		var exposed: Image = game.surface_buffer.get_texture().get_image()
		# Hide the knight from the prop-only crop without moving the camera.
		var actual: Vector2 = game.player
		game.floor_state.opened.erase(cache.id)
		game.player += Vector2(150,0)
		game.painting.queue_redraw()
		await settle()
		var prop: Image = game.surface_buffer.get_texture().get_image()
		game.player = actual
		game.painting.queue_redraw()
		await settle()
		image = game.surface_buffer.get_texture().get_image()
		var overlap := _overlap_tags(game,box,exposed,prop,image)
		check(overlap.x>8 and (overlap.y==0 if behind else overlap.y==overlap.x),
			"the chest is solid and covers the knight from behind" if behind
			else "the knight covers the chest from the front")
	game.set_process(true)

func _test_flame_depth(game, fixture: Dictionary, offset_y: float, flame_in_front: bool) -> void:
	var foot: Vector2 = game._fixture_foot(fixture)
	var box := Rect2(foot-Vector2(27,90),Vector2(54,85))
	game.light_fixture(fixture)
	game.set_process(false)
	var old_clock: float = game.clock
	game.clock = 1.
	game.direction = Vector2.DOWN
	game.player = foot+Vector2(0,offset_y)
	game._process(0.)
	await settle()
	var both: Image = game.surface_buffer.get_texture().get_image()
	if flame_in_front or fixture.kind == "torch":
		var file := "knight-standing-brazier.png" if flame_in_front else "knight-lit-wall-torch.png"
		var depth_shot: Image = root.get_texture().get_image()
		depth_shot.save_png(OS.get_environment("TEMP").path_join(file))
	var knight: Vector2 = game.player
	# Keep the sampled camera stationary while isolating the two silhouettes.
	game.player += Vector2(150,0)
	game.painting.queue_redraw()
	await settle()
	var flame_only: Image = game.surface_buffer.get_texture().get_image()
	game.player = knight
	game.floor_state.lit_fixtures.erase(fixture.id)
	game._sync_fixtures()
	game.painting.queue_redraw()
	await settle()
	var no_flame: Image = game.surface_buffer.get_texture().get_image()
	var overlaps := 0
	var correct := 0
	var low := Vector2i((box.position+game.painting.position)*.5)
	var high := Vector2i((box.end+game.painting.position)*.5)
	for y in range(low.y,high.y):
		for x in range(low.x,high.x):
			var flame := flame_only.get_pixel(x,y).b
			var actor := no_flame.get_pixel(x,y).b
			if flame<=.265 or flame>=.278 or actor<=.375 or actor>=.475:
				continue
			overlaps += 1
			var composed := both.get_pixel(x,y).b
			if flame_in_front and composed>.265 and composed<.278 or not flame_in_front and composed>.375 and composed<.475:
				correct += 1
	var position := "in front of" if flame_in_front else "behind"
	print("%s flame overlap: %d / %d" % [fixture.kind,correct,overlaps])
	check(overlaps>=4 and correct==overlaps,
		"%s flame sorts %s the knight at varying depth" % [fixture.kind.capitalize(),position])
	game.clock = old_clock
	game.set_process(true)

func _test_boulder_candle(game) -> void:
	var candidates: Array = game.plan.fixtures.filter(func(fixture): return fixture.get("rock",-1)>=0)
	if candidates.is_empty():
		check(false, "the rendered seed has a boulder-mounted candle")
		return
	var fixture: Dictionary = candidates[0]
	var flame: Vector2 = game._fixture_emitter(fixture)
	var foot: Vector2 = game._fixture_foot(fixture)
	game.set_process(false)
	game.player = foot+Vector2(180.,0.)
	game._process(0.)
	game.light.set_shader_parameter("carried_torch",0.)
	await settle()
	var material: Image = game.surface_buffer.get_texture().get_image()
	var scene: Image = game.lit.get_texture().get_image()
	var box := Rect2(foot-Vector2(39.,92.),Vector2(78.,92.))
	var low := Vector2i((box.position+game.painting.position)*.5)
	var high := Vector2i((box.end+game.painting.position)*.5)
	var visible_texels := 0
	var brightness := 0.
	for y in range(low.y,high.y):
		for x in range(low.x,high.x):
			var tag := material.get_pixel(x,y)
			if tag.b>.207 and tag.b<.224 and roundi(tag.g*32.)-1==game.walls.size()+fixture.rock:
				visible_texels += 1
				brightness = maxf(brightness,scene.get_pixel(x,y).get_luminance())
	check(visible_texels>12 and brightness<=.01, "unlit boulder candles stay dark outside the knight's light")
	game.light_fixture(fixture)
	var lamps: PackedVector4Array = game.light.get_shader_parameter("fixtures")
	var grounds: PackedVector3Array = game.light.get_shader_parameter("fixture_grounds")
	var candle: Vector2 = game._candle_wick(fixture,floori(float(fixture.count)*.5))
	check(Vector2(lamps[0].x,lamps[0].y).distance_to(candle-Vector2(0,4))<.01
		and grounds[0].z == game.walls.size()+fixture.rock and grounds[0].y-flame.y>35.,
		"boulder candle light begins at the painted flame with a separate ground projection")
	await settle()
	var shot: Image = root.get_texture().get_image()
	shot.save_png(OS.get_environment("TEMP").path_join("knight-boulder-candles.png"))
	game.floor_state.lit_fixtures.erase(fixture.id)
	game._sync_fixtures()
	game.set_process(true)

func _test_guard_shape(game) -> void:
	var mask: Image = game.WEAK_GUARD.get_image()
	var bounds := mask.get_used_rect()
	var tip := Vector2i(mask.get_width()/2,bounds.end.y-1)
	var origin: Vector2 = game.WEAK_ORIGIN
	var tip_reach: float = (bounds.end.y-origin.y)*game.SHIELD_SCALE*game.guard_scale()
	game.guard = true
	game.direction = Vector2.RIGHT
	var forward: float = game._contact_distance(Vector2.RIGHT,0.)
	var diagonal: float = game._contact_distance(Vector2.from_angle(PI*.25),0.)
	check(mask.get_pixelv(tip).a>.5 and is_equal_approx(forward,tip_reach) and forward>40. and diagonal==0.,
		"the outward guard tip and narrow arc match the extended collision mask")
	await settle()
	var shot: Image = root.get_texture().get_image()
	shot.save_png(OS.get_environment("TEMP").path_join("knight-weak-guard-arc.png"))
	var hides_north := true
	for direction: Vector2 in [Vector2(-1,-1).normalized(),Vector2.UP,Vector2(1,-1).normalized()]:
		game.direction = direction
		await settle()
		hides_north = hides_north and game.hud.reticle.material.get_shader_parameter("behind_knight")
	check(hides_north, "weak guard uses the knight's silhouette mask when aimed north or diagonally north")
	game.direction = Vector2.UP
	await settle()
	var north: Image = root.get_texture().get_image()
	north.save_png(OS.get_environment("TEMP").path_join("knight-north-guard.png"))
	game.guard = false

func _mouse_button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event)

func _mouse_motion(at: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event)

func _test_equipment_grid(flow) -> void:
	var gear = preload("res://equipment_data.gd").new()
	gear.gold = 20
	gear.buy("copper_ring")
	gear.buy("reinforced_helm")
	var panel = flow.equipment
	panel.open(gear)
	await settle()
	var ring = panel.grid_cells[5]
	var from: Vector2 = ring.get_global_rect().get_center()
	_mouse_motion(from)
	await process_frame
	await process_frame
	check(panel.tooltip.visible and panel.tooltip_label.text.begins_with("Copper Ring")
		and panel.tooltip.get_theme_stylebox("panel").bg_color.a == 1.
		and panel.layer < flow.screen_display.layer and flow.screen_display.visible,
		"item details appear immediately on an opaque panel before the shared CRT pass")
	var invalid: Vector2 = panel.window.get_global_rect().position + Vector2(365,24)
	_mouse_button(from,true)
	_mouse_motion(invalid,true)
	check(ring.drag_hidden and panel.preview != null
		and (panel.preview.position+panel.preview.size*.5).is_equal_approx(invalid)
		and not root.gui_is_dragging(),
		"drag hides the source and centers the icon without entering native cursor feedback")
	_mouse_button(invalid,false)
	check(not ring.drag_hidden and panel.preview == null and gear.item_at("backpack",0) == "copper_ring",
		"an invalid drop instantly restores the original cell")
	var target: Vector2 = panel.grid_cells[5+17].get_global_rect().get_center()
	_mouse_button(from,true)
	_mouse_motion(target,true)
	_mouse_button(target,false)
	await settle()
	check(gear.item_at("backpack",17) == "copper_ring" and gear.item_at("backpack",0) == ""
		and gear.item_at("backpack",1) == "reinforced_helm","dropping in the backpack preserves the selected gap")
	var accessory: Vector2 = panel.grid_cells[3].get_global_rect().get_center()
	_mouse_button(target,true)
	_mouse_motion(accessory,true)
	_mouse_button(accessory,false)
	await settle()
	var moved: Vector2 = panel.grid_cells[4].get_global_rect().get_center()
	_mouse_button(accessory,true)
	_mouse_motion(moved,true)
	_mouse_button(moved,false)
	await settle()
	var store = preload("res://expedition/run_store.gd")
	var restored = preload("res://equipment_data.gd").new()
	store.restore_inventory(restored,store.export_inventory(gear))
	check(restored.item_at("accessories",4) == "copper_ring" and restored.item_at("accessories",3) == ""
		and restored.item_at("backpack",1) == "reinforced_helm","accessory and backpack squares survive the run save format")
	panel.hide()

func _test_wall_candle(game, fixture: Dictionary) -> void:
	var foot: Vector2 = game._fixture_foot(fixture)
	var wick: Vector2 = game._wall_fixture_wick(fixture,foot)
	game.player = foot+Vector2(70.,34.)
	await settle()
	var front := _candle_pixels(game,wick,fixture.wall,false)
	game.player = foot+Vector2(70.,-100.)
	await settle()
	var behind := _candle_pixels(game,wick,fixture.wall,false)
	check(front.x > 8 and behind.x == front.x,
		"an attached candle keeps its full silhouette from both sides of the host wall")
	check(front.y>.02 and behind.y<.01,"the supporting wall casts a full shadow over the candle from behind")
	game.light_fixture(fixture)
	await settle()
	var hidden_body := _candle_pixels(game,wick,fixture.wall,false)
	var hidden_flame := _candle_pixels(game,wick,fixture.wall,true)
	game.player = foot+Vector2(70.,34.)
	await settle()
	var visible_flame := _candle_pixels(game,wick,fixture.wall,true)
	check(hidden_body.y>.02 and hidden_flame.x>0 and hidden_flame.y>.10 and visible_flame.y>.10,
		"a burning wall candle remains self-lit on both sides of the threshold")
	game.player = foot+Vector2(310.,50.)
	await settle()
	var distant := _candle_pixels(game,wick,fixture.wall,false)
	check(distant.x>0 and distant.y>.02,"a distant candle stays luminous beyond the carried lantern")
	game.floor_state.lit_fixtures.erase(fixture.id)
	game._sync_fixtures()

func _candle_pixels(game, wick: Vector2, owner: int, flame: bool) -> Vector2:
	var image: Image = game.surface_buffer.get_texture().get_image()
	var lit_image: Image = game.lit.get_texture().get_image()
	var center := Vector2i((wick+game.painting.position)*.5)
	var result := Vector2.ZERO
	for y in range(center.y-5,center.y+10):
		for x in range(center.x-8,center.x+8):
			var tag := image.get_pixel(x,y)
			var material := tag.b>.265 and tag.b<.278 if flame else tag.b>.207 and tag.b<.224
			if material and roundi(tag.g*32.)-1==owner:
				result.x += 1
				result.y = maxf(result.y,lit_image.get_pixel(x,y).get_luminance())
	return result

func _test_vertical_rim(game, wall: Rect2, source: Vector2) -> void:
	var approach := Vector2(wall.position.x-14.,source.y)
	game.player = approach
	await settle()
	var lit: Image = game.lit.get_texture().get_image()
	var pixel := Vector2i((Vector2(wall.position.x+1.,source.y)+game.painting.position)*.5)
	var rim := lit.get_pixelv(pixel).get_luminance()
	var inside := 0.
	for x in range(1,int(wall.size.x*.5)-1):
		inside = maxf(inside,lit.get_pixelv(pixel+Vector2i(x,0)).get_luminance())
	check(rim>.08 and inside<.01,"the vertical base stays dark across its width behind the lit rim")
	var shot: Image = root.get_texture().get_image()
	shot.save_png(OS.get_environment("TEMP").path_join("knight-wall-edge.png"))


func _test_corner_rim(game) -> void:
	for upright: Rect2 in game.walls:
		if upright.size.y<=upright.size.x:
			continue
		for across: Rect2 in game.walls:
			if across.size.x<=across.size.y or across.position.y!=upright.end.y:
				continue
			if across.position.x>=upright.end.x or across.end.x<=upright.position.x:
				continue
			for dx: float in [-16.,16.]:
				var side_x: float = upright.position.x if dx<0. else upright.end.x
				var approach := Vector2(side_x+dx,across.position.y-18.)
				if not across.has_point(Vector2(approach.x,across.position.y+2.)):
					continue
				if approach.distance_to(game._resolve(approach,11.))>.1:
					continue
				game.player = approach
				await settle()
				await settle()
				var lit: Image = game.lit.get_texture().get_image()
				var at := Vector2(side_x+signf(dx)*5.,across.position.y+1.)
				var pixel := Vector2i((at+game.painting.position)*.5)
				var tags: Image = game.surface_buffer.get_texture().get_image()
				var edge := tags.get_pixelv(pixel)
				var solid := true
				for y in range(1,int(across.size.y*.5)):
					var sample := pixel+Vector2i(0,y)
					solid = solid and tags.get_pixelv(sample).b>.93 and lit.get_pixelv(sample).get_luminance()<.01
				check(lit.get_pixelv(pixel).get_luminance()>.04 and edge.b>.93 and solid,
					"the horizontal base stays solid and dark behind its lit rim after the face fades")
				var shot: Image = root.get_texture().get_image()
				shot.save_png(OS.get_environment("TEMP").path_join("knight-wall-junction.png"))
				return
	check(false,"found a walkable approach to a joined wall rim")

func _test_closed_light_joint(game) -> void:
	var buffer := SubViewport.new()
	buffer.size = Vector2i(64,64)
	buffer.disable_3d = true
	buffer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(buffer)
	var layer := TextureRect.new()
	var canvas := Image.create_empty(64,64,false,Image.FORMAT_RGBA8)
	canvas.fill(Color("655f52"))
	layer.texture = ImageTexture.create_from_image(canvas)
	var lamp: ShaderMaterial = game.light.duplicate()
	layer.material = lamp
	buffer.add_child(layer)
	canvas.fill(Color.BLACK)
	lamp.set_shader_parameter("material_map",ImageTexture.create_from_image(canvas))
	lamp.set_shader_parameter("camera",Vector2.ZERO)
	lamp.set_shader_parameter("player",Vector2(45,45))
	lamp.set_shader_parameter("wick",Vector3(0,0,1))
	lamp.set_shader_parameter("carried_torch",1.)
	lamp.set_shader_parameter("fire",Vector2(-9000,-9000))
	lamp.set_shader_parameter("wear",0.)
	var boxes := PackedVector4Array()
	for i in 15:
		boxes.append(Vector4(-9010,-9010,-9000,-9000))
	boxes[0] = Vector4(5,63,63,79)
	boxes[1] = Vector4(63,5,79,63)
	lamp.set_shader_parameter("walls",boxes)
	var stones := PackedVector3Array()
	stones.resize(11)
	lamp.set_shader_parameter("rocks",stones)
	await settle()
	var rendered: Image = buffer.get_texture().get_image()
	var near := rendered.get_pixel(24,27).get_luminance()
	var seam := rendered.get_pixel(42,42).get_luminance()
	check(near>.10 and seam<.01,"grazing rays cannot brighten the seam where perpendicular walls meet")
	# Sample the same pigment just above and below a wall's foot.
	boxes[0] = Vector4(5,33,121,49)
	boxes[1] = Vector4(-9010,-9010,-9000,-9000)
	lamp.set_shader_parameter("walls",boxes)
	lamp.set_shader_parameter("player",Vector2(63,95))
	lamp.set_shader_parameter("carried_torch",0.)
	lamp.set_shader_parameter("specular_strength",0.)
	lamp.set_shader_parameter("dithering",0.)
	var exposures := PackedFloat32Array()
	exposures.resize(15)
	exposures.fill(1.)
	lamp.set_shader_parameter("face_exposure",exposures)
	var covers := PackedFloat32Array()
	covers.resize(26)
	covers.fill(1.)
	lamp.set_shader_parameter("cover",covers)
	canvas.fill_rect(Rect2i(3,0,58,25),Color(.01,1./32.,.98))
	lamp.set_shader_parameter("material_map",ImageTexture.create_from_image(canvas))
	await settle()
	rendered = buffer.get_texture().get_image()
	var face_light := rendered.get_pixel(31,23).get_luminance()
	var floor_light := rendered.get_pixel(31,25).get_luminance()
	print("Falloff at wall foot and adjacent floor: ",face_light," / ",floor_light)
	check(floor_light>.005 and absf(face_light-floor_light)<.025,
		"the lantern falloff stays continuous across the wall foot")
	# Probe the very last open texel at each face, including a long
	# wall whose near corner projects behind the source.
	lamp.set_shader_parameter("carried_torch",1.)
	lamp.set_shader_parameter("player",Vector2(65,65))
	lamp.set_shader_parameter("span",2.)
	canvas.fill(Color.BLACK)
	lamp.set_shader_parameter("material_map",ImageTexture.create_from_image(canvas))
	for box in [Vector4(-500,5,500,40),Vector4(-500,90,500,110),Vector4(90,-500,110,500)]:
		boxes[0]=box
		lamp.set_shader_parameter("walls",boxes)
		await settle()
		rendered=buffer.get_texture().get_image()
		var spot := Vector2i(44,32) if box.x>0 else Vector2i(32,20 if box.w<65 else 44)
		check(rendered.get_pixelv(spot).get_luminance()>.08,
			"open floor stays illuminated one world unit from wall %s" % box)
	var fades := Image.create_empty(768,15,false,Image.FORMAT_R8)
	fades.fill(Color.BLACK)
	fades.fill_rect(Rect2i(0,0,768,1),Color.RED)
	lamp.set_shader_parameter("fade_map",ImageTexture.create_from_image(fades))
	boxes[0]=Vector4(0,80,128,92)
	lamp.set_shader_parameter("walls",boxes)
	await settle()
	rendered=buffer.get_texture().get_image()
	var clear_side := rendered.get_pixel(32,12).get_luminance()
	var faded_side := rendered.get_pixel(32,52).get_luminance()
	check(clear_side>.05 and absf(clear_side-faded_side)<.025,
		"a faded wall releases its shadow on the exposed floor")
	# A fading horizontal face still has a solid base. Its adjoining
	# vertical rim must stop at that base and resume below the joint.
	boxes[0]=Vector4(0,80,90,100)
	boxes[1]=Vector4(90,0,110,128)
	lamp.set_shader_parameter("walls",boxes)
	canvas.fill_rect(Rect2i(45,0,10,64),Color(1.,2./32.,.98))
	lamp.set_shader_parameter("material_map",ImageTexture.create_from_image(canvas))
	await settle()
	rendered=buffer.get_texture().get_image()
	check(rendered.get_pixel(45,35).get_luminance()>.08 and rendered.get_pixel(45,45).get_luminance()<.01
		and rendered.get_pixel(45,55).get_luminance()>.08,
		"the side highlight stops inside a shared wall joint and resumes on open edges")
	canvas.fill(Color.BLACK)
	fades.fill(Color.BLACK)
	lamp.set_shader_parameter("fade_map",ImageTexture.create_from_image(fades))
	# A free jamb leaves paving visible across the entire opening.
	boxes[0]=Vector4(90,-40,110,44)
	boxes[1]=Vector4(90,84,110,170)
	lamp.set_shader_parameter("walls",boxes)
	var tops := PackedFloat32Array()
	for box in boxes:
		tops.append(box.y)
	lamp.set_shader_parameter("wall_tops",tops)
	canvas.fill_rect(Rect2i(45,0,10,22),Color(.5,1./32.,.98))
	canvas.fill_rect(Rect2i(45,42,10,22),Color(.5,2./32.,.98))
	lamp.set_shader_parameter("material_map",ImageTexture.create_from_image(canvas))
	exposures.fill(0.)
	lamp.set_shader_parameter("face_exposure",exposures)
	await settle()
	rendered=buffer.get_texture().get_image()
	check(rendered.get_pixel(45,18).get_luminance()>.1 and rendered.get_pixel(45,46).get_luminance()>.1
		and rendered.get_pixel(45,32).get_luminance()>.01
		and absf(rendered.get_pixel(45,32).get_luminance()-rendered.get_pixel(46,32).get_luminance())<.025,"the side highlight stops across a walkable door opening")
	# A side wall joined to a north wall continues up the visible face.
	boxes[0]=Vector4(5,98,90,118)
	boxes[1]=Vector4(90,118,110,220)
	tops[1]=6.
	lamp.set_shader_parameter("wall_tops",tops)
	lamp.set_shader_parameter("walls",boxes)
	lamp.set_shader_parameter("player",Vector2(65,145))
	lamp.set_shader_parameter("carried_torch",0.)
	canvas.fill_rect(Rect2i(45,3,10,61),Color(1.,2./32.,.98))
	lamp.set_shader_parameter("material_map",ImageTexture.create_from_image(canvas))
	await settle()
	rendered=buffer.get_texture().get_image()
	var crown := rendered.get_pixel(45,3).get_luminance()
	var lower := rendered.get_pixel(45,50).get_luminance()
	print("Dim rim, crown and lower face: ",crown," / ",lower)
	check(crown>.02 and lower>.02 and absf(crown-lower)<.025,
		"the dim lantern reaches the crown of the adjoining south face along the side rim")
	# A wall between the viewer and a distant burning fixture blocks
	# carried light. The fixture still illuminates its own sprite.
	boxes[0]=Vector4(0,90,128,110)
	boxes[1]=Vector4(-9010,-9010,-9000,-9000)
	lamp.set_shader_parameter("walls",boxes)
	lamp.set_shader_parameter("player",Vector2(65,400))
	canvas.fill(Color.BLACK)
	canvas.set_pixel(32,32,Color(.2,0.,.27))
	canvas.set_pixel(32,35,Color(.14,0.,.215))
	lamp.set_shader_parameter("material_map",ImageTexture.create_from_image(canvas))
	var lamps := PackedVector4Array()
	lamps.resize(8)
	lamps[0]=Vector4(65,65,82,20)
	var grounds := PackedVector3Array()
	grounds.resize(8)
	grounds[0]=Vector3(65,85,-1)
	lamp.set_shader_parameter("fixtures",lamps)
	lamp.set_shader_parameter("fixture_grounds",grounds)
	lamp.set_shader_parameter("fixture_count",1)
	await settle()
	rendered=buffer.get_texture().get_image()
	check(rendered.get_pixel(32,32).get_luminance()>.1 and rendered.get_pixel(32,35).get_luminance()>.05,
		"a distant burning fixture lights its flame and stand outside the player halo")
	check(rendered.get_pixel(27,32).get_luminance()>rendered.get_pixel(27,42).get_luminance(),
		"candle illumination peaks at the flame instead of its ground projection")
	buffer.queue_free()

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
	await _test_equipment_grid(flow)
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
	check(game.fires.is_empty() and game.light.get_shader_parameter("fixture_count")==0,
		"the expedition has no inherited arena fire or pre-lit fixtures")
	game.set_physics_process(false)
	game.enemies.clear()
	game.settings.distance = 20.
	game.mouse_in_window = false
	var source := Vector2.ZERO
	var clear := Vector2.ZERO
	var blocked := Vector2.ZERO
	var vertical_wall := Rect2()
	for wall: Rect2 in game.walls:
		if wall.size.x != 20. or wall.size.y < 115.:
			continue
		for offset in [0.,-48.,48.,-72.,72.]:
			var middle := wall.get_center()+Vector2(0,offset)
			if not wall.grow(-8.).has_point(middle):
				continue
			var a := middle - Vector2(102, 0)
			var b := middle - Vector2(27, 0)
			var c := middle + Vector2(44, 0)
			if a.distance_to(game._resolve(a, 16.)) >= .1 or c.distance_to(game._resolve(c, 16.)) >= .1:
				continue
			if not game._clear_path(a,b) or game._clear_path(a,c):
				continue
			var covered := false
			for footprint: Rect2 in game.walls:
				var silhouette := Rect2(footprint.position-Vector2(0,game.wall_face_height()),
					footprint.size+Vector2(0,game.wall_face_height())).grow(8.)
				if silhouette.has_point(b) or silhouette.has_point(c):
					covered = true
					break
			if not covered:
				source = a
				clear = b
				blocked = c
				vertical_wall = wall
				break
		if source != Vector2.ZERO:
			break
	check(source != Vector2.ZERO, "found a generated wall separating two walkable receivers")
	if source == Vector2.ZERO:
		quit(1)
		return
	game.player = source
	await settle()
	demo.resume_stage()
	await settle()
	var dim := peak(game, clear)
	demo.buy_supply("torch")
	demo.inventory.move("torch", "left_arm")
	await settle()
	var lit := peak(game, clear)
	check(lit > dim + .05, "equipping the torch raises the dim lantern to full brightness")
	var shadow := peak(game,blocked)
	print("Torch readings (dim, full, blocked) ",dim," / ",lit," / ",shadow, " at ", source, " / ", clear, " / ",blocked)
	check(lit > .10 and shadow < .02, "generated wall blocks the torch while adjacent paving reflects it")
	game.settings.global_light = .8
	await settle()
	check(peak(game,blocked)>shadow+.03, "Global light illuminates the dungeon beyond lantern shadows")
	game.settings.global_light = 0.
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
	print("Wall fixture floor gain: ",gain)
	check(gain > 4., "a lit wall fixture adds visible light to the floor")
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()
	demo.resume_stage()
	game.player = source
	await _test_slash_marker(game)
	await _test_gate(game)
	await _test_wall_fade(game)
	await _test_joined_projection(game)
	await _test_mounted_fade(game,fixtures[1])
	await _test_short_sconce_wall(game)
	await _test_close_wall(game)
	await _test_closed_light_joint(game)
	await _test_vertical_rim(game,vertical_wall,source)
	await _test_corner_rim(game)
	# Losing desktop focus during the renderer run can open the pause menu.
	demo.resume_stage()
	game.player = source
	var mount: Dictionary = game.plan.fixtures[1]
	game.player = mount.position + Vector2(32.,28.)
	await settle()
	check(demo.interaction_prompt().get("text") == "F - Light", "the fixture has one proximity prompt in the HUD")
	var fixture_shot: Image = root.get_texture().get_image()
	fixture_shot.save_png(OS.get_environment("TEMP").path_join("knight-unlit-wall-torch.png"))
	game.player = mount.position + Vector2(52.,32.)
	game.light_fixture(mount)
	await settle()
	var lit_torch: Image = root.get_texture().get_image()
	lit_torch.save_png(OS.get_environment("TEMP").path_join("knight-redesigned-torch.png"))
	game.floor_state.lit_fixtures.erase(mount.id)
	game._sync_fixtures()
	game.player = game.plan.containers[0].position+Vector2(0,30)
	await settle()
	check(demo.interaction_prompt().get("text") == "F - Loot", "the chest shows F - Loot without a room label")
	demo.escape()
	await settle()
	check(demo.interaction_prompt().is_empty(), "the HUD hides proximity prompts while paused")
	demo.resume_stage()
	await _test_chest_depth(game,game.plan.containers[0])
	await _test_flame_depth(game,mount,-1.,false)
	await _test_flame_depth(game,game.plan.fixtures[2],-1.,true)
	await _test_flame_depth(game,game.plan.fixtures[2],12.,false)
	await _test_boulder_candle(game)
	await _test_wall_candle(game,game.plan.fixtures[0])
	var mount_center: Vector2 = game._fixture_foot(mount)-game.TORCH_MOUNT_LIFT
	mount_center.y += 1.-game.WALL_TORCH.get_height()
	check(game.wall_face_height()>=70.*1.5 and absf(mount_center.y-(mount.sill.y+11.-42.))<=3.,
		"expedition walls clear the knight by at least 50 percent and the sconce sits at shoulder height")
	var torch_wall: Rect2 = game.walls[mount.wall]
	var inside := Vector2(mount.sill.x,torch_wall.end.y-6.)
	check(game._resolve(inside,11.).distance_to(inside)>11.,
		"the wall blocks movement through its torch mount")
	game.player = source
	await _test_guard_shape(game)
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
	foe.pos = blocked
	game.settings.highlight_enemies = true
	await settle()
	check(red_pixels(game,blocked-Vector2(0,25),25)>12, "Highlight enemies draws red silhouettes through darkness")
	game.settings.highlight_enemies = false
	game.settings.show_exit_path = true
	game.player = game.plan.entry
	await settle()
	check(game.exit_path.size()>2 and red_pixels(game,game.plan.entry,48)>16, "Show path to exit draws a bright route from the arrival gate")
	game.settings.show_exit_path = false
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
