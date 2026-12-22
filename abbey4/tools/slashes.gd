extends SceneTree
# Run with a GPU and --fixed-fps 60. Exercise the live sprite masks.
func _initialize():
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	# Count physics steps, even if Windows presents the same frame twice.
	g.set_physics_process(false)
	g.phase=g.Phase.FIGHT
	g.exploration=true
	g.settings.attack_speed=1.4
	# Isolate impact stalls. attack_hold.gd tests the deliberate pause.
	g.settings.attack_linger_frames=0.
	g.settings.enemy_speed=1.
	g.settings.godmode=true
	g.settings.distance=16
	var failures=0
	for i in 6:
		g.enemies.clear()
		g.player=Vector2(824,-850)
		g.velocity=Vector2.ZERO
		g.direction=Vector2.from_angle([0.,PI,-PI*.25,-PI*.75,PI*.25,PI*.75][i])
		var target=g.Devil.new()
		var far_target=g.Devil.new()
		var start=g.player+g.direction*128.
		target.pos=start
		far_target.pos=g.player+g.direction*225.
		g.enemies.append(target)
		g.enemies.append(far_target)
		g.slash_index=i
		# Start the cut at takeoff so the sweep intercepts a moving leap.
		for wait_tick in 90:
			g.mouse_in_window=false
			g.paused=false
			g._physics_process(1./60.)
			await process_frame
			if target.mode=="lunge":break
		g.attack_queue=.21
		var walked=false
		var stalled=false
		var previous=0.
		var contact=-1
		for tick in 44:
			g.mouse_in_window=false
			g.paused=false
			g._physics_process(1./60.)
			await process_frame
			if previous>0. and g.swing>=previous:
				stalled=true
			previous=g.swing
			if target.hp==3 and target.pos.distance_to(start)>2.:
				walked=true
			if target.hp<3 and contact<0:
				contact=tick
			await RenderingServer.frame_post_draw
			if OS.has_environment("ABBEY_CAPTURE"):
				root.get_texture().get_image().save_png(OS.get_environment("ABBEY_CAPTURE")+"/swing%03d.png"%(i*44+tick))
		var ok=not stalled and walked and target.hp in [2.,2.5] and far_target.hp==3 and g.cut==i and g.swing==0.
		print("PASS " if ok else "FAIL ",g.Cut.CLIPS[i]," contact tick ",contact," HP ",target.hp," distant HP ",far_target.hp)
		if not ok:
			failures+=1
	# Place a fresh target into the visible trail after the release has passed.
	g.player = Vector2(824, -850)
	g.direction = Vector2.RIGHT
	g.cut = 0
	g.swing = .06
	g.swing_duration = .495
	g.swing_id += 1
	# The late entrant did not exist during the moving blade interval.
	# Only the lingering visible claw may hit this target.
	g.painting.sword_motion_id=g.swing_id
	g.painting.sword_motion_frame=9
	g.painting.sword_motion=null
	var late_target = g.Devil.new()
	late_target.pos = g.player + Vector2(55, 0)
	g.enemies.clear()
	g.enemies.append(late_target)
	await process_frame
	await RenderingServer.frame_post_draw
	g._knight(1. / 60., Vector2.ZERO, false)
	var late_hit: bool = late_target.hp in [2.,2.5]
	print("PASS " if late_hit else "FAIL ", "Target entering the fading rendered slash")
	if not late_hit:
		failures += 1
	quit(failures)
