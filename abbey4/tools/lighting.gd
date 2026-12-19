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

# Coordinate fixtures are in the 640 x 360 reference frame at distance 10.
func reference_frame() -> Image:
	var img:Image=game.frame.get_texture().get_image()
	img.resize(640,360,Image.INTERPOLATE_NEAREST)
	return img

func _initialize():
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.set_physics_process(false)
	game.phase = game.Phase.FIGHT
	game.player = Vector2(1260,290)
	game.settings.distance=10
	game.direction = Vector2.RIGHT
	if game.enemies.is_empty():
		game._spawn()
	game.enemies.resize(1)
	var d = game.enemies[0]
	d.pos = Vector2(1450,292)
	d.mode = "wind"
	d.timer = .18
	d.strike = Vector2.LEFT
	await settle()
	var frame = reference_frame()
	var region = Rect2i(489,153,42,45)
	check(peak(frame,region)==0.,"no enemy light through the wall")
	check(peak(root.get_texture().get_image(),Rect2i(985,313,64,70))==0.,"CRT preserves unlit black")
	var wall = Rect2i(386,108,32,89)
	check(peak(frame,wall)==0.,"ceiling cut has no highlights")
	check(peak(frame,Rect2i(386,230,32,46))==0.,"side light cannot wrap onto the south face")
	game.player=Vector2(1340,418)
	await settle()
	frame=reference_frame()
	check(peak(frame,Rect2i(308,98,36,47))>.20,"south-facing bricks catch light from below")
	game.player=Vector2(762,132)
	await settle()
	frame=reference_frame()
	check(peak(frame,Rect2i(276,188,28,40))==0.,"hall corner stays dark from behind")
	game.player = Vector2(1420,335)
	game.direction = Vector2(1,-.2).normalized()
	d.pos = Vector2(1540,335)
	await settle()
	frame = reference_frame()
	check(peak(frame,Rect2i(417,154,45,56))>.08,"light reveals the enemy on the same side")
	game.enemies.clear()
	game.player=Vector2(887,-266)
	game.guard=true
	await settle()
	frame=reference_frame()
	check(peak(frame,Rect2i(330,90,90,180))==0.,"right wall hides guard and far tip")
	game.guard=false
	game.direction=Vector2.UP
	var counts: Array[int]=[]
	for y in [-1030,-1150,-1460]:
		game.player=Vector2(824,y)
		await settle()
		var surface=game.surface_buffer.get_texture().get_image()
		var hero:=0
		for row in range(66,110):
			for x in range(142,178):
				var tag=surface.get_pixel(x+480,row+270).b
				if tag>.375 and tag<.475:
					hero+=1
		counts.append(hero)
	check(counts[0]>100 and counts[1]>5 and counts[1]<counts[0],"knight visible through gaps in ribs")
	check(counts[2]<counts[0]/4,"skull occludes the knight")
	# Compare the same frozen scene with and without the fading trail.
	# Dimming a reflective floor pixel here would leave a black afterimage.
	game.player=Vector2(1056,391)
	game.cut=0
	game.swing=.08
	await settle()
	game.set_process(false)
	var lit:Image=reference_frame()
	game.light.set_shader_parameter("trail_alpha",0.)
	await RenderingServer.frame_post_draw
	var base:Image=reference_frame()
	var brighter:=0
	var darker:=0
	for y in range(60,230):
		for x in range(210,430):
			var diff:=lit.get_pixel(x,y).get_luminance()-base.get_pixel(x,y).get_luminance()
			if diff>.02:
				brighter+=1
			if diff<-.02:
				darker+=1
	check(brighter>50 and darker==0,"fading slash adds light without darkening the background")
	var sample_wall: Rect2 = game.walls[0]
	game.player = Vector2(sample_wall.get_center().x,sample_wall.position.y-20.)
	game.cover.fill(1.)
	game._update_cover(1.)
	check(absf(game.cover[0]-.25)<.001,"arena wall cutaways retain 25% opacity")
	print("Failures ",failures)
	quit(failures)
