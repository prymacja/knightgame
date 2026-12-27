extends SceneTree

var failures := 0
var test_game
var test_demo

func check(condition: bool, words: String) -> void:
	print("PASS " if condition else "FAIL ", words)
	if not condition:
		failures += 1

func settle() -> void:
	for frame in 20:
		# Hidden renderer windows can lose focus during automated runs.
		if is_instance_valid(test_game) and test_game.paused and not test_demo.suspended:
			test_game.resume_game()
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

func _test_projection(game, wall: Rect2, source: Vector2) -> void:
	game.player = source
	await settle()
	var tags: Image = game.surface_buffer.get_texture().get_image()
	var id: int = game.walls.find(wall)
	var matches := 0
	var samples := 0
	for y in range(-48,49,4):
		for x in range(2,180,4):
			var cell := Vector2i((source+Vector2(x,y)+game.painting.position)*.5)
			var world: Vector2 = Vector2(cell)*2.+Vector2.ONE-game.painting.position
			var eye: Vector2 = game.wall_eye()
			var hit := eye+(world-eye)*(wall.position.x-eye.x)/(world.x-eye.x)
			if hit.x>world.x or hit.y<=wall.position.y or hit.y>=wall.end.y or not game.in_sight(hit.move_toward(source,.1)):
				continue
			var tag := tags.get_pixelv(cell)
			samples+=1
			var height: float = 1.-eye.distance_to(hit)/eye.distance_to(world)
			if roundi(tag.g*32.)==id+1 and tag.b>.93 and absf(tag.r-height)<.01:
				matches+=1
	check(samples>80 and matches>=samples*.98,"side wall depth agrees with collision rays (%d/%d)" % [matches,samples])
	root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knight-perspective.png"))
	game.set_process(false)
	var before: Image = game.lit.get_texture().get_image()
	game.light.set_shader_parameter("wick",Vector3(-5.,2.,game.flame_power))
	await settle()
	var after: Image = game.lit.get_texture().get_image()
	var changes := 0
	for y in range(-100,101,2):
		for x in range(-140,141,2):
			var cell := Vector2i((source+Vector2(x,y)+game.painting.position)*.5)
			if absf(before.get_pixelv(cell).get_luminance()-after.get_pixelv(cell).get_luminance())>.24:
				changes+=1
	check(changes<100,"wick motion preserves the wall shadow (%d large changes)" % changes)
	game.set_process(true)

func _test_wall_motion(game, wall: Rect2, source: Vector2) -> void:
	game.set_process(false)
	var near := Vector2(wall.position.x-18.,source.y)
	var last: Image
	var worst := 0.
	var sampled := 0
	# Compare the same ground columns during a slow pan parallel to the wall.
	for i in 13:
		game.player = near+Vector2(0,i*.5)
		game._process(0.)
		await process_frame
		await RenderingServer.frame_post_draw
		var cell := Vector2i((near+Vector2(18,-34)+game.painting.position)*.5)
		var strip: Image = game.world_buffer.get_texture().get_image().get_region(Rect2i(cell,Vector2i(5,34)))
		if last:
			var change := 0.
			for y in 34:
				for x in 5:
					change+=absf(strip.get_pixel(x,y).get_luminance()-last.get_pixel(x,y).get_luminance())
			worst=maxf(worst,change/170.)
			sampled+=1
		last=strip
	check(sampled==12 and worst<.045,"lower courses stay stable over a slow pan (peak mean change %.4f)" % worst)
	game.player = source
	game._process(0.)
	await settle()
	var full: Image = game.lit.get_texture().get_image()
	game.light.set_shader_parameter("specular_strength",0.)
	await settle()
	var matte: Image = game.lit.get_texture().get_image()
	game.light.set_shader_parameter("wear",0.)
	await settle()
	var bare: Image = game.lit.get_texture().get_image()
	var shine := 0.
	var wear := 0.
	var p := Vector2i((source+Vector2(104,0)+game.painting.position)*.5)
	for y in range(-48,49):
		for x in 50:
			var at := p+Vector2i(x,y)
			shine+=absf(full.get_pixelv(at).get_luminance()-matte.get_pixelv(at).get_luminance())
			wear+=absf(matte.get_pixelv(at).get_luminance()-bare.get_pixelv(at).get_luminance())
	check(shine>.1 and wear>.1,"direct gloss and surface wear contribute independently (%.2f, %.2f)" % [shine,wear])
	game.light.set_shader_parameter("specular_strength",1.)
	game.light.set_shader_parameter("wear",game.settings.wear)
	game.set_process(true)

# Freeze the camera/clock and isolate real mounted flame material pixels.
func _test_wall_flame_emission(game,fixture:Dictionary) -> void:
	game.set_process(false)
	var saved:float=game.settings.brightness
	var readings:Array[float]=[]
	for brightness in [1.,0.]:
		game.settings.brightness=brightness
		game._process(0.)
		await settle()
		var tags:Image=game.surface_buffer.get_texture().get_image()
		var lit:Image=game.lit.get_texture().get_image()
		var wick:Vector2=game.projected_wick(fixture)
		var center:=Vector2i((wick+game.painting.position)*.5)
		var value:=0.
		for y in range(center.y-18,center.y+4):
			for x in range(center.x-8,center.x+9):
				var tag:=tags.get_pixel(x,y)
				if tag.b>.265 and tag.b<.278 and roundi(tag.g*32.)==fixture.wall+1:
					value=maxf(value,lit.get_pixel(x,y).get_luminance())
		readings.append(value)
	check(readings[0]>.48 and absf(readings[0]-readings[1])<.04,
		"wall torch flame remains bright with physical lighting disabled: %s" % str(readings))
	game.settings.brightness=saved
	game.set_process(true)

func _test_mount_motion(game, fixture: Dictionary) -> void:
	game.set_process(false)
	var hits := 0
	var lights: PackedVector4Array = game.light.get_shader_parameter("fixtures")
	for offset in [Vector2(-58,56),Vector2(-32,80),Vector2(36,68),Vector2(64,40)]:
		game.player = fixture.sill+offset
		game._process(0.)
		await settle()
		var tags: Image = game.surface_buffer.get_texture().get_image()
		var eye: Vector2 = game.wall_eye()
		var z := 36.
		var anchor: Vector2 = eye+(fixture.sill-eye)*game.EYE_HEIGHT/(game.EYE_HEIGHT-z)
		var cell := Vector2i((anchor.snapped(Vector2(2,2))+game.painting.position)*.5)
		var tag := tags.get_pixelv(cell)
		var flame_cell := Vector2i((game.project_wall(fixture.sill,53.)+game.painting.position)*.5)
		var flame := tags.get_pixelv(flame_cell-Vector2i(0,3))
		if tag.b>.207 and tag.b<.224 and roundi(tag.g*32.)==fixture.wall+1 and flame.b>.265 and flame.b<.278:
			hits+=1
	check(hits==4 and lights==game.light.get_shader_parameter("fixtures"),
		"bracket and flame track the same brick while the physical light stays fixed (%d/4)" % hits)
	game.set_process(true)

func _test_slash_marker(game) -> void:
	game.set_process(false)
	game.direction=Vector2.RIGHT
	game._process(0.)
	await settle()
	var marker: Vector2 = game.hud._slash_marker()
	var origin: Vector2 = game.hud._native(game.player-Vector2(0,36.+game.jump_height()))
	var expected: float = game.Cut.REACH/game.LIGHT_CELL
	var armed: Image = game.lit.get_texture().get_image()
	var hand: String = game.inventory.location("sword")
	var saved_distance: float = game.settings.distance
	var stable := true
	for zoom in [0.,50.,100.]:
		game.settings.distance = zoom
		game._set_distance(1.)
		game._process(0.)
		await RenderingServer.frame_post_draw
		var view: Image = game.lit.get_texture().get_image()
		for y in range(-2,3):
			for x in range(-2,3):
				if x*x+y*y in [4,5]:
					var texel := Vector2i(marker)+Vector2i(x,y)
					stable = stable and view.get_pixelv(texel).is_equal_approx(armed.get_pixelv(texel))
	game.settings.distance = saved_distance
	game._set_distance(1.)
	game._process(0.)
	check(stable,"sword ring keeps the same native texels across zoom presets")
	game.inventory.move("sword","backpack")
	check(game.inventory.can_attack(),"the remaining torch can attack")
	var light_hand: String=game.inventory.location("torch")
	game.inventory.move("torch","backpack")
	game.hud.queue_redraw()
	await settle()
	var unarmed: Image = game.lit.get_texture().get_image()
	var changed := 0
	for y in range(-6,7):
		for x in range(-6,7):
			var pixel := Vector2i(marker)+Vector2i(x,y)
			if armed.get_pixelv(pixel).get_luminance()>unarmed.get_pixelv(pixel).get_luminance()+.2:
				changed+=1
	check(absf(marker.distance_to(origin)-expected)<.01 and changed>8,
		"the slash range ring tracks sword reach and disappears on unequip")
	game.inventory.move("sword",hand)
	game.inventory.move("torch",light_hand)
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
	var count := 0
	for z in range(10,76,3):
		for x in range(-12,13,3):
			var p: Vector2 = game.project_wall(gate.sill+Vector2(x,0),z)
			var tag := tags.get_pixelv(Vector2i((p+game.painting.position)*.5))
			if absf(tag.b-.96)<.004 and roundi(tag.g*32.)==gate.wall+1:
				count+=1
	check(count>150,"gate relief follows the projected face")
	root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knight-solid-gate.png"))

func face_mean(game, point: Vector2) -> float:
	var image: Image = game.lit.get_texture().get_image()
	var total := 0.
	# Compare the same bricks at both distances, accounting for foreshortening.
	for z in range(14,64,2):
		for x in range(28,66,2):
			var p: Vector2 = game.project_wall(point+Vector2(x,0),z)
			total += image.get_pixelv(Vector2i((p+game.painting.position)*.5)).get_luminance()
	return total/(25.*19.)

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
		var distant := face_mean(game,point)
		game.player = close
		for i in 45:
			game._update_cover(1./60.)
		game._process(0.)
		await settle()
		var near := face_mean(game,point)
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
	# Moving the knight also moves the projected torch. Sample the source
	# alpha at its actual projected position to isolate the flame instead.
	var flame_only: Image
	var flame_origin := Vector2i.ZERO
	if fixture.kind=="torch":
		var wick: Vector2 = game.projected_wick(fixture)
		flame_origin = Vector2i((wick-Vector2(11,30)+game.painting.position)*.5)
		var size := Vector2i(game.TORCH_FLAME_FRAME)
		var frame: int = game.TorchFlame.frame_at(game.clock)
		flame_only = game.TORCH_FLAME.get_image().get_region(Rect2i(Vector2i(frame*size.x,0),size))
	else:
		game.player += Vector2(150,0)
		game.painting.queue_redraw()
		await settle()
		flame_only = game.surface_buffer.get_texture().get_image()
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
			var cell := Vector2i(x,y)-flame_origin
			if not Rect2i(Vector2i.ZERO,flame_only.get_size()).has_point(cell):
				continue
			var flame := flame_only.get_pixelv(cell)
			var covered := flame.a>.5 if fixture.kind=="torch" else flame.b>.265 and flame.b<.278
			var actor := no_flame.get_pixel(x,y).b
			if not covered or actor<=.375 or actor>=.475:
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
		and grounds[0].z == game.walls.size()+fixture.rock and grounds[0].y-flame.y>15.,
		"boulder candle light begins at the painted flame with a separate ground projection")
	await settle()
	var shot: Image = root.get_texture().get_image()
	shot.save_png(OS.get_environment("TEMP").path_join("knight-boulder-candles.png"))
	game.floor_state.lit_fixtures.erase(fixture.id)
	game._sync_fixtures()
	game.set_process(true)

func _test_foreground(game) -> void:
	var original: Vector2 = game.player
	for id in game.walls.size():
		var wall: Rect2 = game.walls[id]
		if wall.size.x<150. or wall.size.x<wall.size.y:
			continue
		var point := Vector2(wall.get_center().x,wall.position.y-11.)
		if game._resolve_player(point).distance_to(point)>.1:
			continue
		game.player = point
		game.direction = Vector2.DOWN
		game.set_process(false)
		game.guard = false
		game._process(0.)
		await settle()
		check(not game._clear_path(point,point+game.direction*game.Cut.REACH) and game.hud.sword_alpha==1.,
			"range ring stays visible while aiming through the adjacent wall")
		game.guard = true
		game._process(0.)
		await settle()
		var start := Vector2i((point+game.painting.position+Vector2(-28.,12.))*.5)
		var rect := Rect2i(start,Vector2i(28,26))
		var guarded: Image = game.lit.get_texture().get_image().get_region(rect)
		game.guard = false
		game.swing = .12
		game.cut = game.Cut.THRUST
		game._process(0.)
		await settle()
		var tags: Image = game.surface_buffer.get_texture().get_image().get_region(rect)
		var sword: Image = game.lit.get_texture().get_image().get_region(rect)
		var leaks := 0
		var guard_pixels := 0
		for y in rect.size.y:
			for x in rect.size.x:
				var tag := tags.get_pixel(x,y)
				if guarded.get_pixel(x,y)!=sword.get_pixel(x,y): guard_pixels+=1
				if (tag.b<.93 and absf(tag.b-.18)>.004) or roundi(tag.g*32.)!=id+1:
					leaks+=1
		check(leaks==0 and guard_pixels>0,"foreground masonry hides the thrust and retains the guard (%d leaks, %d guard pixels)" % [leaks,guard_pixels])
		game.swing = 0.
		game.cut = 0
		game.player = original
		game.set_process(true)
		return
	check(false,"found a horizontal wall to check foreground clipping")

func _test_archways(game) -> void:
	var original: Vector2 = game.player
	for gap: Rect2 in game.plan.arches:
		game.player = gap.get_center()
		await settle()
		var tags: Image = game.surface_buffer.get_texture().get_image()
		var cell := Vector2i((game.player+game.painting.position)*.5)
		var top := tags.get_pixelv(cell)
		check(absf(top.b-.18)<.004 and absf(top.r*game.EYE_HEIGHT-196.)<1.
			and game._resolve_player(game.player)==game.player,
			"flat lintel obscures the knight over a walkable passage at %s" % game.player)
	# Freeze the scene and compare half opacity with both lit endpoints.
	game.set_process(false)
	game.hud.markers.hide()
	game.hud.reticle.hide()
	await settle()
	var gap_id: int = game.plan.arches.size()-1
	var opacity: PackedFloat32Array = game.light.get_shader_parameter("passage_opacity")
	var center := Vector2i((game.player+game.painting.position)*.5)
	var area := Rect2i(center-Vector2i(12,32),Vector2i(24,34))
	root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knight-half-passage.png"))
	var under: Image = game.painting.underpasses[1].get_texture().get_image().get_region(area)
	var hero_pixels := 0
	for y in area.size.y:
		for x in area.size.x:
			var tag := under.get_pixel(x,y).b
			if tag>.375 and tag<.475: hero_pixels+=1
	check(hero_pixels>100,"the view under the lintel aligns with the knight's silhouette")
	var half_lit: Image = game.lit.get_texture().get_image().get_region(area)
	var endpoints: Array[Image] = []
	for alpha in [0.,1.]:
		opacity[gap_id]=alpha
		game.light.set_shader_parameter("passage_opacity",opacity)
		await settle()
		endpoints.append(game.lit.get_texture().get_image().get_region(area))
	var visible := 0
	var error := 0.
	for y in area.size.y:
		for x in area.size.x:
			var a := endpoints[0].get_pixel(x,y).get_luminance()
			var b := endpoints[1].get_pixel(x,y).get_luminance()
			if absf(a-b)<.04: continue
			visible+=1
			error=maxf(error,absf(half_lit.get_pixel(x,y).get_luminance()-(a+b)*.5))
	check(visible>15 and error<.01,"lit scene shows through overhead stone at half opacity (%d pixels, %.4f error)" % [visible,error])
	game.hud.markers.show()
	game.hud.reticle.show()
	game.set_process(true)
	# Probe both orientations from both sides. Sample the opening below
	# the lintel and follow the same brick course across both jambs.
	for gap: Rect2 in [game.plan.arches[0],game.plan.arches[-1]]:
		var axis := Vector2.RIGHT if gap.size.x>gap.size.y else Vector2.DOWN
		var half := gap.size.dot(axis)*.5
		for sign_value in [-1.,1.]:
			var normal: Vector2 = axis.orthogonal()*sign_value
			var base := gap.get_center()+normal*10.
			game.player = base+normal*40.-game.EYE_OFFSET
			await settle()
			var tags: Image = game.surface_buffer.get_texture().get_image()
			var joined := true
			for u in [-half-5.,-half+5.,0.,half-5.,half+5.]:
				for z in [120.,144.,164.]:
					var at: Vector2 = game.project_wall(base+axis*u,z)
					var tag := tags.get_pixelv(Vector2i((at+game.painting.position)*.5))
					joined = joined and tag.b>.93 and absf(tag.r*game.EYE_HEIGHT-z)<3.
			var below: Vector2 = game.project_wall(base,100.)
			var lower := tags.get_pixelv(Vector2i((below+game.painting.position)*.5))
			check(joined and lower.b<.93,"continuous masonry above rectangular opening facing %s" % normal)
	# Close approaches used to lower a camera cut plane through the face.
	# Check actual projected heights at the sampled pixel, including near
	# the threshold where a pixel can cover a large range of heights.
	var samples := 0
	var correct := 0
	for gap: Rect2 in [game.plan.arches[0],game.plan.arches[-1]]:
		var axis := Vector2.RIGHT if gap.size.x>gap.size.y else Vector2.DOWN
		for sign_value in [-1.,1.]:
			var normal: Vector2 = axis.orthogonal()*sign_value
			var base := gap.get_center()+normal*10.
			for distance in [6.,16.,32.]:
				game.player = base+normal*distance-game.EYE_OFFSET
				await settle()
				var tags: Image = game.surface_buffer.get_texture().get_image()
				var eye: Vector2 = game.wall_eye()
				for z in [136.,168.]:
					var at: Vector2 = game.project_wall(base,z)
					var cell := Vector2i((at+game.painting.position)*.5)
					if not Rect2i(Vector2i.ZERO,tags.get_size()).has_point(cell):
						continue
					var pixel: Vector2 = Vector2(cell)*2.+Vector2.ONE-game.painting.position
					var t: float = (base-eye).dot(normal)/(pixel-eye).dot(normal)
					var expected: float = (1.-t)*game.EYE_HEIGHT
					var tag := tags.get_pixelv(cell)
					samples+=1
					if tag.b>.93 and roundi(tag.g*32.)>26 and absf(tag.r*game.EYE_HEIGHT-expected)<3.:
						correct+=1
	check(samples==24 and correct==samples,
		"passage faces retain projected wall height near the threshold (%d/%d)" % [correct,samples])
	game.player = original

func _test_guard_opacity() -> void:
	var buffer := SubViewport.new()
	buffer.size = Vector2i(16,16)
	buffer.transparent_bg = true
	buffer.disable_3d = true
	buffer.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(buffer)
	var surfaces := Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
	surfaces.fill(Color.BLACK)
	surfaces.fill_rect(Rect2i(8,0,8,16),Color(.3,1./32.,.98))
	var guard := ColorRect.new()
	guard.size = Vector2(16,16)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://guard_mask.gdshader")
	shader.set_shader_parameter("surfaces",ImageTexture.create_from_image(surfaces))
	shader.set_shader_parameter("foreground_walls",1)
	shader.set_shader_parameter("expedition",true)
	guard.material = shader
	buffer.add_child(guard)
	await RenderingServer.frame_post_draw
	var pixels := buffer.get_texture().get_image()
	check(pixels.get_pixel(7,8).a>.99 and absf(pixels.get_pixel(8,8).a-.5)<.01,
		"adjacent guard pixels are opaque over floor and half opaque over stone")
	buffer.queue_free()

func _test_guard_shape(game) -> void:
	var mask: Image = game.weak_guard_mask.get_image()
	var bounds := mask.get_used_rect()
	var tip := Vector2i(mask.get_width()/2,bounds.end.y-1)
	var origin: Vector2 = game.WEAK_ORIGIN
	var tip_reach: float = (bounds.end.y-origin.y)*game.LIGHT_CELL
	game.guard = true
	game.direction = Vector2.RIGHT
	var forward: float = game._contact_distance(Vector2.RIGHT,0.)
	var diagonal: float = game._contact_distance(Vector2.from_angle(PI*.25),0.)
	check(mask.get_pixelv(tip).a>.5 and is_equal_approx(forward,tip_reach) and forward==46. and diagonal==0.,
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
	gear.add_to_backpack("copper_ring") # legacy save fixture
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

func _test_floor_candle(game, fixture: Dictionary) -> void:
	var foot: Vector2 = game._fixture_foot(fixture)
	game.player = foot+Vector2(70.,34.)
	await settle()
	var front := _candle_pixels(game,fixture,false)
	game.player = foot+Vector2(70.,-100.)
	await settle()
	var behind := _candle_pixels(game,fixture,false)
	check(front.x > 8 and behind.x == 0,
		"a floor candle is visible from the room and hidden behind masonry")
	check(front.y>.02 and behind.y<.01,"the intervening wall casts a full shadow over the candle from behind")
	game.light_fixture(fixture)
	await settle()
	var hidden_body := _candle_pixels(game,fixture,false)
	var hidden_flame := _candle_pixels(game,fixture,true)
	game.player = foot+Vector2(70.,34.)
	await settle()
	var visible_flame := _candle_pixels(game,fixture,true)
	check(hidden_body.x==0 and hidden_flame.x==0 and visible_flame.y>.10,
		"the wall hides the burning candle from behind")
	game.player = foot+Vector2(310.,50.)
	await settle()
	var distant := _candle_pixels(game,fixture,false)
	check(distant.x>0 and distant.y>.02,"a distant candle stays luminous beyond the carried lantern")
	game.floor_state.lit_fixtures.erase(fixture.id)
	game._sync_fixtures()

func _candle_pixels(game, fixture: Dictionary, flame: bool) -> Vector2:
	var image: Image = game.surface_buffer.get_texture().get_image()
	var lit_image: Image = game.lit.get_texture().get_image()
	var owner: int = fixture.wall
	var wick: Vector2 = game._candle_wick(fixture,0)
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

func _hits(rect: Rect2, src: Vector2, target: Vector2) -> bool:
	var ray := target-src
	if ray.x==0. and (src.x<rect.position.x or src.x>rect.end.x): return false
	if ray.y==0. and (src.y<rect.position.y or src.y>rect.end.y): return false
	if ray.x==0.: ray.x=.00001
	if ray.y==0.: ray.y=.00001
	var a := (rect.position-src)/ray
	var b := (rect.end-src)/ray
	var near := a.min(b)
	var far := a.max(b)
	return maxf(0.,maxf(near.x,near.y))<=minf(1.,minf(far.x,far.y))

# Compare actual GPU output with independent CPU segment intersections.
# Include rotated corners, a staggered seam and a walkable opening.
func _compare_rays(buffer: SubViewport, lamp: ShaderMaterial, boxes: PackedVector4Array) -> void:
	var leaks := 0
	var dark := 0
	var blocked := 0
	var clear := 0
	var saved := boxes.duplicate()
	for flip: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var solids: Array[Rect2] = []
		var center := Vector2(64,64)
		var src := center+Vector2(-23,-21)*flip
		for rect: Rect2 in [Rect2(0,66,56,12),Rect2(56,58,14,20),Rect2(70,58,58,10),Rect2(56,0,14,30)]:
			var box := Rect2(center+(rect.position-center)*flip,rect.size*flip).abs()
			boxes[solids.size()]=Vector4(box.position.x,box.position.y,box.end.x,box.end.y)
			solids.append(box)
		lamp.set_shader_parameter("walls",boxes)
		lamp.set_shader_parameter("player",src)
		await RenderingServer.frame_post_draw
		var frame := buffer.get_texture().get_image()
		for y in 64:
			for x in 64:
				var p := Vector2(2*x+1,2*y+1)
				var hit := false
				var grazing := false
				for solid in solids:
					hit = hit or _hits(solid,src,p)
					grazing = grazing or _hits(solid.grow(6.),src,p)
				var value := frame.get_pixel(x,y).get_luminance()
				if hit:
					blocked+=1
					if value>.005: leaks+=1
				elif not grazing:
					clear+=1
					if value<.005: dark+=1
	check(leaks==0 and dark==0 and clear>500 and blocked>500,
		"mirrored bends and doors, %d leaks across %d blocked rays, %d dark across %d clear rays" % [leaks,blocked,dark,clear])
	for index in boxes.size():
		boxes[index]=saved[index]
	lamp.set_shader_parameter("walls",boxes)
	lamp.set_shader_parameter("player",Vector2(65,65))

func _test_area(buffer: SubViewport, lamp: ShaderMaterial, boxes: PackedVector4Array) -> void:
	# Sweep the disk past a threshold. A single source would switch the
	# receiver between black and full brightness when it crosses the edge.
	var saved := boxes[0]
	var old_span: float = lamp.get_shader_parameter("span")
	var other := boxes[1]
	boxes[0]=Vector4(48.,65.,68.,128.)
	boxes[1]=Vector4(-9010,-9010,-9000,-9000)
	lamp.set_shader_parameter("walls",boxes)
	lamp.set_shader_parameter("perspective",true)
	lamp.set_shader_parameter("span",2.)
	lamp.set_shader_parameter("specular_strength",0.)
	var levels := {}
	var first := 0.
	var last := 0.
	var largest := 0.
	for i in range(25):
		lamp.set_shader_parameter("player",Vector2(25,77-i))
		await RenderingServer.frame_post_draw
		var value := buffer.get_texture().get_image().get_pixel(52,32).get_luminance()
		if i==0: first=value
		else: largest=maxf(largest,absf(value-last))
		last=value
		levels[roundi(value*100.)]=true
	check(first<.01 and last>.08 and levels.size()>=4 and largest<last*.55,
		"threshold shadow clears progressively (%d levels, largest change %.3f of %.3f)" % [levels.size(),largest,last])
	# Long exposed faces, as in seed 1349064738. All rays end a quarter
	# unit outside the wall. Their extensions beyond the receiver must
	# contribute no shadow, including at the opposite ends of each face.
	boxes[0]=Vector4(-9010,-9010,-9000,-9000)
	lamp.set_shader_parameter("walls",boxes)
	await RenderingServer.frame_post_draw
	var stones: PackedVector3Array = lamp.get_shader_parameter("rocks")
	var clear := buffer.get_texture().get_image().get_pixel(52,26).get_luminance()
	stones[0]=Vector3(-6,53,20)
	lamp.set_shader_parameter("rocks",stones)
	await RenderingServer.frame_post_draw
	var beside := buffer.get_texture().get_image().get_pixel(52,26).get_luminance()
	check(clear>.08 and absf(clear-beside)<.005,"touching a boulder keeps outward lantern rays at full strength")
	stones[0]=Vector3.ZERO
	lamp.set_shader_parameter("rocks",stones)
	var loss := 0.
	for box: Vector4 in [Vector4(-600,12.,600,32.75),Vector4(-600,95.25,600,115.),
			Vector4(12.,-600,32.75,600),Vector4(95.25,-600,115.,600)]:
		var vertical := box.w-box.y>box.z-box.x
		var point := Vector2(65,53) if vertical else Vector2(25,53)
		lamp.set_shader_parameter("player",point)
		boxes[0]=Vector4(-9010,-9010,-9000,-9000)
		lamp.set_shader_parameter("walls",boxes)
		await RenderingServer.frame_post_draw
		var reference := buffer.get_texture().get_image()
		boxes[0]=box
		lamp.set_shader_parameter("walls",boxes)
		await RenderingServer.frame_post_draw
		var actual := buffer.get_texture().get_image()
		for i in range(2,62):
			var cell := Vector2i(16 if box.x<65 else 47,i) if vertical else Vector2i(i,16 if box.y<53 else 47)
			loss=maxf(loss,reference.get_pixelv(cell).get_luminance()-actual.get_pixelv(cell).get_luminance())
	check(loss<.005,"no false shadows on four exposed wall planes (maximum loss %.4f)" % loss)
	boxes[0]=Vector4(48.,65.,68.,128.)
	lamp.set_shader_parameter("walls",boxes)
	lamp.set_shader_parameter("player",Vector2(25,53))
	lamp.set_shader_parameter("perspective",false)
	await RenderingServer.frame_post_draw
	var single := buffer.get_texture().get_image().get_pixel(52,32).get_luminance()
	check(absf(single-last)<.01,"open-floor brightness matches the original lamp")
	boxes[0]=saved
	boxes[1]=other
	lamp.set_shader_parameter("walls",boxes)
	lamp.set_shader_parameter("player",Vector2(45,45))
	lamp.set_shader_parameter("span",old_span)
	lamp.set_shader_parameter("specular_strength",1.)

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
	# Synthetic receiver coordinates have no attached sprite or equipment.
	lamp.set_shader_parameter("hand_lamp",Vector4.ZERO)
	lamp.set_shader_parameter("extra_count",0)
	layer.material = lamp
	buffer.add_child(layer)
	canvas.fill(Color.BLACK)
	lamp.set_shader_parameter("material_map",ImageTexture.create_from_image(canvas))
	lamp.set_shader_parameter("perspective",false)
	lamp.set_shader_parameter("clock",0.)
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
	await _test_area(buffer,lamp,boxes)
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
	boxes[0]=Vector4(0,80,128,92)
	lamp.set_shader_parameter("walls",boxes)
	await settle()
	rendered=buffer.get_texture().get_image()
	var clear_side := rendered.get_pixel(32,12).get_luminance()
	var faded_side := rendered.get_pixel(32,52).get_luminance()
	check(clear_side>.05 and faded_side<.01,
		"solid wall shadows are independent of visual cover")
	# The same footprint can have a deliberate, height-limited aperture.
	var slots := PackedVector4Array()
	var properties := PackedVector2Array()
	slots.resize(8)
	properties.resize(8)
	slots[0]=Vector4(63,67,10,26)
	properties[0]=Vector2(0,1)
	lamp.set_shader_parameter("opening_count",1)
	lamp.set_shader_parameter("openings",slots)
	lamp.set_shader_parameter("opening_data",properties)
	await settle()
	rendered=buffer.get_texture().get_image()
	var narrow := rendered.get_pixel(32,52).get_luminance()
	check(narrow>.05 and rendered.get_pixel(34,52).get_luminance()<.01,
		"a thin opening passes a straight ray but rejects one clipping the far jamb")
	properties[0].y=.35
	lamp.set_shader_parameter("opening_data",properties)
	await settle()
	var attenuated := buffer.get_texture().get_image().get_pixel(32,52).get_luminance()
	check(attenuated>.01 and attenuated<narrow,"partial transmission attenuates the shaft")
	slots[0].z=15.
	lamp.set_shader_parameter("openings",slots)
	await settle()
	check(buffer.get_texture().get_image().get_pixel(32,52).get_luminance()<.01,
		"a raised sill blocks a descending ray at the far plane")
	# Rotate the aperture, reverse the light and place another wall behind it.
	boxes[0]=Vector4(36,0,48,128)
	slots[0]=Vector4(63,67,10,26)
	properties[0].y=1.
	lamp.set_shader_parameter("player",Vector2(63,65))
	lamp.set_shader_parameter("walls",boxes)
	lamp.set_shader_parameter("openings",slots)
	lamp.set_shader_parameter("opening_data",properties)
	await RenderingServer.frame_post_draw
	var across := buffer.get_texture().get_image().get_pixel(11,32).get_luminance()
	boxes[1]=Vector4(26,0,30,128)
	lamp.set_shader_parameter("walls",boxes)
	await RenderingServer.frame_post_draw
	check(across>.05 and buffer.get_texture().get_image().get_pixel(11,32).get_luminance()<.01,
		"a westbound ray through a vertical slit stops at the next solid wall")
	lamp.set_shader_parameter("opening_count",0)
	await _compare_rays(buffer,lamp,boxes)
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
		and rendered.get_pixel(45,55).get_luminance()<.01,
		"a solid joint blocks highlights inside and beyond the joint")
	canvas.fill(Color.BLACK)
	# A free jamb leaves paving visible across the entire opening.
	boxes[0]=Vector4(90,-40,110,44)
	boxes[1]=Vector4(90,84,110,170)
	lamp.set_shader_parameter("walls",boxes)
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
	check(rendered.get_pixel(32,56).get_luminance()<.01,"the candle cannot shine through its neighbouring wall")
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
	flow.tuning.codex_store.directory="user://expedition-render-check-"+str(Time.get_ticks_usec())
	var option: Button = flow.tuning.main_page.get_child(0)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = option.get_global_rect().get_center()
		click.global_position = click.position
		root.push_input(click)
	await process_frame
	await process_frame
	check(is_instance_valid(flow.play_slots) and flow.active==null,"clicking Game Demo still works through the CRT pass")
	if not is_instance_valid(flow.play_slots):quit(1);return
	flow.play_slots.choices[0].pressed.emit()
	var play_deadline:=Time.get_ticks_msec()+60000
	while not is_instance_valid(flow.active) and Time.get_ticks_msec()<play_deadline:await process_frame
	var demo=flow.active
	if not is_instance_valid(demo):quit(1);return
	demo.seed_text = "42"
	demo._start_run()
	# The original fixture/topology oracle intentionally exercises a visited legacy floor.
	demo._state(0).dungeon_lights_camps_v1=false
	demo._enter_floor(0)
	var game = demo.stage
	test_game = game
	test_demo = demo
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
	check(lit > .10 and shadow > .01 and not game.in_sight(blocked), "the first wall catches the light and hides the far floor")
	game.settings.global_light = .8
	await settle()
	check(peak(game,blocked)>shadow+.03, "Global light brightens the projected wall")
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
	await _test_projection(game,vertical_wall,source)
	await _test_wall_motion(game,vertical_wall,source)
	await _test_close_wall(game)
	await _test_closed_light_joint(game)
	# Losing desktop focus during the renderer run can open the pause menu.
	demo.resume_stage()
	game.player = source
	var mount: Dictionary = game.plan.fixtures[1]
	game.player = mount.position + Vector2(32.,28.)
	await settle()
	check(demo.interaction_prompt().get("text") == "Ctrl to light", "the fixture has one proximity prompt in the HUD")
	var fixture_shot: Image = root.get_texture().get_image()
	fixture_shot.save_png(OS.get_environment("TEMP").path_join("knight-unlit-wall-torch.png"))
	game.player = mount.position + Vector2(52.,32.)
	game.light_fixture(mount)
	await settle()
	var lit_torch: Image = root.get_texture().get_image()
	lit_torch.save_png(OS.get_environment("TEMP").path_join("knight-redesigned-torch.png"))
	await _test_wall_flame_emission(game,mount)
	await _test_mount_motion(game,mount)
	game.floor_state.lit_fixtures.erase(mount.id)
	game._sync_fixtures()
	game.player = game.plan.containers[0].position+Vector2(0,30)
	await settle()
	check(demo.interaction_prompt().get("text") == "Ctrl to loot", "the chest shows Ctrl to loot without a room label")
	demo.escape()
	await settle()
	check(demo.interaction_prompt().is_empty(), "the HUD hides proximity prompts while paused")
	demo.resume_stage()
	await _test_chest_depth(game,game.plan.containers[0])
	await _test_flame_depth(game,mount,-1.,false)
	await _test_flame_depth(game,game.plan.fixtures[2],-1.,true)
	await _test_flame_depth(game,game.plan.fixtures[2],12.,false)
	await _test_boulder_candle(game)
	await _test_floor_candle(game,game.plan.fixtures[0])
	var mount_center: float = game.TORCH_MOUNT_LIFT.y+game.WALL_TORCH.get_height()
	check(game.wall_face_height()>=70.*1.5 and absf(mount_center-42.)<=3.,
		"expedition walls clear the knight by at least 50 percent and the sconce sits at shoulder height")
	var torch_wall: Rect2 = game.walls[mount.wall]
	var inside := Vector2(mount.sill.x,torch_wall.end.y-6.)
	check(game._resolve(inside,11.).distance_to(inside)>11.,
		"the wall blocks movement through its torch mount")
	game.player = source
	await _test_archways(game)
	await _test_foreground(game)
	await _test_guard_opacity()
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
