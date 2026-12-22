extends SceneTree
# Exercise the same pose masks in both modes.
const DT:=1./60.
var g
var failures:=0

func reset_enemy(kind):
	g.player=Vector2(824,-850)
	g.direction=Vector2.RIGHT
	g.impulse=Vector2.ZERO
	g.hp=100
	g.inventory.set_condition("sword",1.,false)
	g.invulnerable=0.
	g.guard=false
	g.swing=0.
	g.attack_held=false
	g.enemies.clear()
	var d=g.Devil.new()
	d.hp=50.
	d.pos=g.player+Vector2(67,0)
	d.cantor=kind=="chant"
	d.dragon=kind=="wind"
	g.enemies.append(d)
	return d

func _initialize():
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	g=current_scene
	g.set_physics_process(false)
	g.phase=g.Phase.FIGHT
	g.settings.godmode=true
	g.settings.enemy_attack=1.
	g.settings.slash_push=0.
	g.settings.slash_step=0.
	for kind in ["lunge","wind","chant"]:
		for speed in [.5,1.1,1.4,2.]:
			var d=reset_enemy(kind)
			g.settings.attack_speed=speed
			g.attack_held=true
			var ok:=true
			var hits:=0
			var previous_hp:float=d.hp
			for i in 600:
				g._knight(DT,Vector2.ZERO,false)
				if d.hp<previous_hp:
					var delta:=previous_hp-float(d.hp)
					ok=ok and (is_equal_approx(delta,g.strike_condition_factor) or is_equal_approx(delta,.5*g.strike_condition_factor))
					hits+=1
					previous_hp=d.hp
				if d.hp<50.:
					g._devil(d,DT)
					if d.mode in ["wind","lunge","chant"]:
						ok=false
						break
				if hits>=6:break
				if DisplayServer.get_name()!="headless":
					await process_frame
					await RenderingServer.frame_post_draw
			g.attack_held=false
			ok=ok and hits==6
			for i in 80:
				g._devil(d,DT)
				if d.mode==kind:break
			if not ok or d.mode!=kind:
				print("FAIL chain ",kind," ",speed," hp ",d.hp," mode ",d.mode)
				failures+=1
		var enemy=reset_enemy(kind)
		g.settings.godmode=false
		g._devil(enemy,DT)
		var remaining=enemy.timer
		var motion=enemy.velocity
		g.swing_id+=1
		g.cut=g.Cut.THRUST
		g.swing=.126
		g.painting.trace_headless()
		g._sweep()
		g.swing=0.
		var preserved=enemy.mode==kind and enemy.hp==48.5 and enemy.velocity==motion and enemy.timer==remaining
		for i in 90:
			g._devil(enemy,DT)
			if g.hp<100:break
		if not preserved or g.hp==100:
			print("FAIL committed ",kind)
			failures+=1
		g.settings.godmode=true
	print("12 sustained chains and 3 committed attacks, failures ",failures)
	quit(failures)
