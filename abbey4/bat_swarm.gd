extends RefCounted
## A swarm pursues a target's center instead of occupying a single solid
## body. The caller still applies ordinary wall and prop collision.
const Tactics=preload("res://enemy_tactics.gd")
const Bees=preload("res://bee_swarm.gd")
const CONTACT:=32.
const SPEED:=94.
const TICK:=.48
const DAMAGE:=3.
const LOOP_SECONDS:=1.6

static func advance(game,d,dt:float,target:Vector2,shield_range:float)->Vector2:
	var profile:Dictionary=game.EnemyKind.profile(d.creature)
	var contact:=float(profile.get("contact",CONTACT))
	var speed_limit:=float(profile.get("speed",SPEED))
	var tick:=float(profile.get("cooldown",TICK))
	var damage:=float(profile.get("damage",DAMAGE))
	if d.hp<=0. or Bees.dispersing(d):return Vector2.ZERO
	if d.mode=="stagger" and d.timer>0.:return Vector2.ZERO
	# All free flight uses one coherent flock loop irrespective of heading.
	d.mode="walk"
	d.stride+=dt*TAU/(1.5*LOOP_SECONDS)
	if d.hit_stun>0.:return Vector2.ZERO
	if d.tactic=="flee":
		var retreat:=Tactics.intent(game,d,target,contact)
		if not retreat.is_empty():return Vector2(retreat.movement)
	var distance:float=d.pos.distance_to(target)
	var clear:bool=game._clear_path(d.pos,target)
	var front_contact:=shield_range>0. and distance>=contact*.6 and distance<=shield_range+2.
	var touching:=distance<=contact and clear
	var immune:bool=d.creature=="bee_swarm" and (game.inventory.body.head=="beekeeper_hat" if d.ally_target==null else d.ally_target.rig.look.get("head","")=="beekeeper_hat")
	if not immune and d.cooldown<=0. and clear and (touching or front_contact):
		if front_contact and game.invulnerable<=0.:
			# One discrete guard impact: existing guard/parry logic,
			# shield wear, spark and recovery. No repeat every frame.
			d.cooldown=tick
			game._receive_enemy_target(d)
			Bees.spend_sting(d,target)
			return Vector2.ZERO
		elif touching:
			if d.ally_target!=null:
				# Bat timing is unchanged. For bees, do not consume a sting
				# on the ally's existing invulnerability window.
				if not Bees.untouchable(d) or d.ally_target.invulnerable<=0.:
					d.cooldown=tick
					game._receive_enemy_target(d)
					Bees.spend_sting(d,target)
			elif game.invulnerable<=0.:
				d.cooldown=tick
				# Bites apply ordinary armor, mounted protection, injury,
				# God Mode and invulnerability, but not a body tackle.
				game._apply_hit_damage(damage,target.direction_to(d.pos),d)
				Bees.spend_sting(d,target)
	if Bees.dispersing(d):return Vector2.ZERO
	# A handful of world units of orbit lets the loose flock continue to
	# move around a stationary knight. Arrive gradually, never snap.
	var goal:=target+Vector2.from_angle(d.stride*.66)*5.
	if distance>contact+2. or not clear:goal=target
	var ray:Vector2=game._approach(d,goal)
	var speed:=speed_limit*float(game.settings.enemy_speed)
	if clear:
		speed=minf(speed,d.pos.distance_to(goal)*5.)
	if absf(ray.x)>.02:d.facing=signf(ray.x)
	return ray*speed
