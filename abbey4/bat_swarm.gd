extends RefCounted
## A swarm pursues a target's center instead of occupying a single solid
## body. The caller still applies ordinary wall and prop collision.
const CONTACT:=32.
const SPEED:=94.
const TICK:=.48
const DAMAGE:=3.
const LOOP_SECONDS:=1.6

static func advance(game,d,dt:float,target:Vector2,shield_range:float)->Vector2:
	if d.hp<=0.:return Vector2.ZERO
	if d.mode=="stagger" and d.timer>0.:return Vector2.ZERO
	# All free flight uses one coherent flock loop irrespective of heading.
	d.mode="walk"
	d.stride+=dt*TAU/(1.5*LOOP_SECONDS)
	if d.hit_stun>0.:return Vector2.ZERO
	var distance:float=d.pos.distance_to(target)
	var clear:bool=game._clear_path(d.pos,target)
	var front_contact:=shield_range>0. and distance>=CONTACT*.6 and distance<=minf(shield_range+2.,CONTACT+18.)
	var touching:=distance<=CONTACT and clear
	if d.cooldown<=0. and clear and (touching or front_contact):
		if front_contact and game.invulnerable<=0.:
			# One discrete guard impact: existing guard/parry logic,
			# shield wear, spark and recovery. No repeat every frame.
			d.cooldown=TICK
			game._receive_enemy_target(d)
			return Vector2.ZERO
		elif touching:
			if d.ally_target!=null:
				d.cooldown=TICK
				game._receive_enemy_target(d)
			elif game.invulnerable<=0.:
				d.cooldown=TICK
				# Bites apply ordinary armor, mounted protection, injury,
				# God Mode and invulnerability, but not a body tackle.
				game._apply_hit_damage(DAMAGE,target.direction_to(d.pos),d)
	# A handful of world units of orbit lets the loose flock continue to
	# move around a stationary knight. Arrive gradually, never snap.
	var goal:=target+Vector2.from_angle(d.stride*.66)*5.
	if distance>34. or not clear:goal=target
	var ray:Vector2=game._approach(d,goal)
	var speed:=SPEED*float(game.settings.enemy_speed)
	if clear:
		speed=minf(speed,d.pos.distance_to(goal)*5.)
	if absf(ray.x)>.02:d.facing=signf(ray.x)
	return ray*speed
