extends SceneTree
# Render with --fixed-fps 60. Freeze only gameplay and the wick so that
# changes in armour, enemy and glint pixels are attributable to zoom.
func _initialize():
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_physics_process(false)
	g.set_process(false)
	g.mouse_in_window=false
	g.phase=g.Phase.FIGHT
	g.player=Vector2(640,354)
	g.direction=Vector2.RIGHT
	g.enemies.resize(1)
	g.enemies[0].pos=Vector2(700,356)
	g.enemies[0].mode="idle"
	g.cover.fill(1.)
	g._update_cover(5.) # Settle the nearby boulder's independent cutaway.
	var center=Rect2i(588,324,104,72)
	var reference:PackedByteArray
	var image_ref:Image
	var worst:=0.
	var changes:=0
	var blank:=0
	for tick in 78:
		g.paused=false
		g.clock=2.
		g.settings.distance=[10,100,0,40,8,90,10][mini(6,tick/11)]
		g._process(1./60.)
		await RenderingServer.frame_post_draw
		if tick<5:continue
		var art=g.world_buffer.get_texture().get_image().get_region(center).get_data()
		var lights=g.lit.get_texture().get_image().get_region(center)
		var present=g.frame.get_texture().get_image()
		if tick==5:
			reference=art
			image_ref=lights
		if art!=reference:changes+=1
		var energy:=0.
		var drift:=0.
		for y in range(0,72,3):
			for x in range(0,104,3):
				drift+=absf(lights.get_pixel(x,y).get_luminance()-image_ref.get_pixel(x,y).get_luminance())
				energy+=present.get_pixel(x+588,y+324).get_luminance()
		if energy<2.:blank+=1
		worst=maxf(worst,drift/840.)
	var ok=changes==0 and blank==0 and worst<.002
	print("PASS " if ok else "FAIL ","zoom. Sprite changes ",changes,", blank frames ",blank,", worst mean light drift ",worst)
	quit(0 if ok else 1)
