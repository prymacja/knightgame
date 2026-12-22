extends SceneTree

func _initialize():
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_physics_process(false)
	g.settings.godmode=false
	var failures:=0
	for speed in [.4,1.,2.]:
		for shield in [true,false]:
			for angle in [0.,.6,1.3,2.1,3.8,5.5]:
				g.player=Vector2(824,-850)
				g.direction=Vector2.from_angle(angle)
				g.guard=shield
				g.guard_age=1.
				g.barrier=100.
				g.barrier_shown=100.
				# Each independent experiment starts with intact gear.
				# Otherwise earlier blocks/wounds wear armor and shields out.
				for item: String in g.inventory.body.values():
					g.inventory.set_condition(item,1.,false)
				g.hp=100
				g.invulnerable=0.
				g.impulse=Vector2.ZERO
				g.settings.enemy_attack=speed
				g.enemies.clear()
				var d=g.Devil.new()
				d.pos=g.player+g.direction*115.
				g.enemies.append(d)
				var first=-1
				var valid=true
				for tick in 60:
					g._devil(d,1./60.)
					if tick==0:valid=valid and d.mode=="lunge" and d.pos.distance_to(g.player)<115.
					if g.hp<100 or g.barrier<100.:
						first=tick
						break
				valid=valid and first>=0 and first<.30*60/speed and g.impulse.dot(g.direction)<0.
				if shield:
					valid=valid and g.hp==100 and g.barrier==66. and g.barrier_shown==100. and d.landing_time>0.
					g._knight(1./60.,Vector2.ZERO,true)
					valid=valid and g.barrier_shown>66. and g.barrier_shown<100.
					for j in 6:g._knight(1./60.,Vector2.ZERO,true)
					valid=valid and g.barrier_shown==66.
				else:
					var contact=d.pos
					g._devil(d,1./60.)
					valid=valid and g.hp==84 and d.pos.distance_to(contact)>0.
				if not valid:
					print("FAIL ",speed," guard ",shield," angle ",angle," tick ",first)
					failures+=1
	# Check continuity from every possible 60 Hz contact into the landing.
	for tick in 19:
		var d=g.Devil.new()
		d.timer=.30-tick/60.
		d.landing_phase=d.leap_pose()
		var previous=d.landing_phase
		for i in 21:
			d.landing_time=maxf(0.,g.LANDING_TIME-i/60.)
			var pose=d.landing_pose()
			if (i==0 and not is_equal_approx(pose,d.landing_phase)) or absf(pose-previous)>.09 or (d.landing_phase<.40 and pose>.40):
				print("FAIL landing ",tick," frame ",i)
				failures+=1
				break
			previous=pose
	print("36 leap cases and 19 landing sequences, failures ",failures)
	quit(failures)
