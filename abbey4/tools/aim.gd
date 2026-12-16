extends SceneTree
func mouse(btn,down,at=Vector2(1020,360)):
	var e=InputEventMouseButton.new()
	e.position=at
	e.button_index=btn
	e.pressed=down
	Input.parse_input_event(e)
func _initialize():
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	if not g or not "enemies" in g:
		quit(1)
		return
	g.enemies.resize(1)
	var d=g.enemies[0]
	g.settings.godmode=false
	g.settings.attack_speed=1.
	g.phase=g.Phase.FIGHT
	g.exploration=true
	g.player=Vector2(824,-850)
	var start=g.player
	var failed=0
	for kind in 3:
		g.swing=0.
		g.attack_queue=0.
		g.queued_stab=false
		g.tap_left=0.
		g.stamina=100.
		g.player=start
		g.impulse=Vector2.ZERO
		g.slash_index=0
		d.pos=start+ (Vector2(-23,-58) if kind==0 else Vector2(90,0))
		d.mode="stagger"
		d.timer=1.
		d.stagger_time=1.
		d.hp=3.
		d.velocity=Vector2.ZERO
		var lowest=100.
		for i in 28:
			g.mouse_in_window=true
			g.pointer=Vector2(1020,360) if kind!=0 or i<10 else Vector2(569,90)
			if i==0 or (kind==1 and i==5):mouse(1,true)
			if i==1 or (kind==1 and i==6):mouse(1,false)
			if kind==2 and i==0:
				mouse(1,false)
				mouse(1,true)
			await process_frame
			lowest=minf(lowest,g.stamina)
		print("case ",kind," hp ",d.hp," minimum stamina ",lowest," direction ",g.direction)
		if d.hp!=(2. if kind==0 else 1.5) or lowest!=(95. if kind==0 else 92.5):failed+=1
	print("failures ",failed)
	quit(failed)
