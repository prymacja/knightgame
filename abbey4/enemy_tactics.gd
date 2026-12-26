extends RefCounted
## Non-human combat intents. The authored windups, committed attacks,
## recovery, stun, contact and knockback stay in Abbey's existing machine.
const Burn=preload("res://burn_status.gd")
const Kind=preload("res://enemy_kind.gd")
const Canid=preload("res://canid_tactics.gd")
const SHADOW_THRESHOLD:=.075
const SHADOW_SETTLED:=.035
const LEAPER_REACH:=148.
const LEAPER_FLIGHT_SCALE:=1.35
const LEAPER_SHELTER_SPEED:=96.
const DRAGON_FLEE_FRACTION:=.28
const ENRAGE_CHANCE_DENOMINATOR:=10
const CANTOR_SAFE_DISTANCE:=134.
const CANTOR_REACH:=208.

static func penitent(d)->bool:
	return d.creature.is_empty() and not d.dragon and not d.cantor

static func dragon(d)->bool:
	return d.dragon or d.creature=="drake"

static func player_has_light(game)->bool:
	return (not game.is_wilderness() and (game.inventory.has_torch_equipped() or game.censer_light_active()) and game.settings.brightness>.01) or (Burn.active(game) and game.settings.brightness>.01)

static func light_range(game)->float:
	var radius:=267.*1.23 if not game.is_wilderness() and game.inventory.has_torch_equipped() else 94.*1.23 if not game.is_wilderness() and game.censer_light_active() else 0.
	return maxf(radius,Burn.BRAZIER_RADIUS if Burn.active(game) else 0.)

static func _halo(distance:float,radius:float)->float:
	return lerpf(1.-smoothstep(0.,radius,distance),1.-smoothstep(0.,radius*1.23,distance),.42)

# Finite emitter samples share the combat navigation's real wall, rock,
# and prop footprint rays. Dark occluded corners therefore score zero
# rather than merely looking far away from the character. The few weighted
# offsets are a conservative CPU estimate of the shader's penumbra; no
# frame texture readbacks or screen-space luminance guesses.
static func _seen(game,source:Vector2,point:Vector2)->float:
	var ray:=point-source
	if ray.length_squared()<.01:return 1.
	var side:=ray.normalized().orthogonal()*6.
	var along:=ray.normalized()*5.
	var visible:=.40*float(game._clear_path(source,point))
	for offset:Vector2 in [side,-side,along,-along]:
		visible+=.15*float(game._clear_path(source+offset,point))
	return visible

# Compare the real body-centred, shared-radius carried torch/lantern and
# the burning player. Environmental fixtures do not make a demon fear
# the player from another room. Deliberately use the mean output (not
# flicker) so a stable shadow doesn't switch tactics on every ember.
static func player_light_at(game,point:Vector2)->float:
	if not player_has_light(game):return 0.
	var distance:float=game.player.distance_to(point)
	if distance>=light_range(game):return 0.
	var sight:=_seen(game,game.player,point)
	if sight<=.001:return 0.
	var energy:=0.
	if not game.is_wilderness() and game.inventory.has_torch_equipped():
		var radius:=Vector2(267.,39.).length()
		var near:=_halo(Vector2(distance,17.).length(),radius)
		energy+=.65*near*near+.67*near
	elif not game.is_wilderness() and game.censer_light_active():
		var radius:=Vector2(94.,39.).length()
		var near:=_halo(Vector2(distance,17.).length(),radius)
		energy+=.38*(.65*near*near+.67*near)
	if Burn.active(game):
		energy+=.88*pow(1.-smoothstep(0.,Burn.BRAZIER_RADIUS,distance),1.6)
	return energy*sight*float(game.settings.brightness)

static func initialize(d,game)->void:
	if d.tactic_seed!=0:return
	# Stable once chosen; snapshots keep the original roll. No global RNG
	# is consumed every time a fleeing animal crosses its wounded threshold.
	d.tactic_seed=hash([Vector2i(d.pos.round()),game._enemy_sprite(d),game.wave])+1
	if d.tactic_seed==0:d.tactic_seed=1

# Reptiles and amphibians commit to ordinary attack/movement even at low HP.
# Include the original two-headed dragon and Drake (reptilian monsters),
# not just the naturally classified snake and toad families.
static func reptilian(d)->bool:
	return dragon(d) or d.creature in ["basilisk","giant_snake","king_cobra","two_legged_snake","winged_snake","giant_toad"]

static func can_flee(d)->bool:
	return not reptilian(d) and Kind.natural_animal(d.creature) and d.creature!="bee_swarm"

static func wounded_toad_in_air(d)->bool:
	return d.creature=="giant_toad" and d.mode=="walk" and d.hp>0. and d.hp/d.max_hp<=DRAGON_FLEE_FRACTION and Kind.hop_landing_pending(d.stride*1.5/TAU)

# Also invoked during floor creation, so a saved legacy flee/rage
# never appears for a frame before the first active physics tick.
static func normalize_reptilian(d)->void:
	if reptilian(d) and d.tactic in ["flee","enraged"]:
		d.tactic=""
		d.tactic_goal=Vector2.INF
		d.tactic_rethink=0.
		d.repath=0.
		d.flee_failures=0
		d.flee_last=Vector2.INF
		d.flee_last_hp=-1.

static func update_wounded(d,game)->void:
	# Leave the current attack animation, velocity and in-flight heading
	# alone when clearing an obsolete panic or rage intent.
	normalize_reptilian(d)
	if not can_flee(d):return
	initialize(d,game)
	if d.tactic=="enraged":return
	if d.tactic=="flee":
		if Kind.natural_animal(d.creature):
			# A second physical hit by a close visible pursuer is also a
			# genuine chase-down. Ambient damage from afar is not rage.
			if d.hp>0. and d.flee_last_hp>=0. and d.hp<d.flee_last_hp-.001 and d.hurt>0.:
				var threat:Vector2=game._enemy_target_point(d)
				if d.pos.distance_to(threat)<128. and game._clear_path(d.pos,threat):
					d.tactic="enraged";d.tactic_goal=Vector2.INF;d.tactic_rethink=0.;d.repath=0.
					if Canid.is_canid(d):d.canid_cower_left=0.
			d.flee_last_hp=d.hp
		return
	if d.hp>0. and d.hp/d.max_hp<=DRAGON_FLEE_FRACTION:
		d.tactic="enraged" if posmod(d.tactic_seed,ENRAGE_CHANCE_DENOMINATOR)==0 else "flee"
		d.tactic_goal=Vector2.INF
		d.tactic_rethink=0.
		d.repath=0.
		if Kind.natural_animal(d.creature) and d.tactic=="flee":d.flee_last_hp=d.hp
		if Canid.is_canid(d) and d.tactic=="flee":d.canid_cower_left=Canid.COWER_SECONDS

static func attack_rate(d)->float:
	return 1.42 if can_flee(d) and d.tactic=="enraged" else 1.

static func cooldown_rate(d)->float:
	return 1.52 if can_flee(d) and d.tactic=="enraged" else 1.

static func recovery_rate(d)->float:
	return 1.30 if can_flee(d) and d.tactic=="enraged" else 1.

static func ordinary_speed(d,speed:float)->float:
	return minf(38.,speed*.62) if d.cantor else speed

static func movement_facing(d,fallback:Vector2)->Vector2:
	return d.tactic_facing if d.mode=="walk" and d.tactic_facing.length_squared()>.01 else fallback

static func _legal_point(game,d,desired:Vector2)->bool:
	# Never accept a resolution that jumps through the side of a wall or
	# hugs the arena clamp. Route endpoints must contain the entire body.
	return game.dungeon_bounds.grow(-d.radius).has_point(desired) and game._resolve(desired,d.radius+.25).distance_to(desired)<.4

static func _route_length(game,d,goal:Vector2)->float:
	if game._clear_path(d.pos,goal,d.radius):return d.pos.distance_to(goal)
	var radius:=int(d.radius)
	if not game.grids.has(radius):game.grids[radius]=game._navigation_grid(radius)
	var grid:AStarGrid2D=game.grids[radius]
	var start:Vector2i=game._cell(d.pos,grid)
	var end:Vector2i=game._cell(goal,grid)
	if not grid.is_in_boundsv(start) or not grid.is_in_boundsv(end) or grid.is_point_solid(start) or grid.is_point_solid(end):return INF
	var path:=grid.get_point_path(start,end,false)
	if path.size()<2 or path[-1].distance_to(goal)>15. or not game._clear_path(path[-1],goal,maxf(0.,d.radius-.5)):return INF
	var length:float=d.pos.distance_to(path[0])+path[-1].distance_to(goal)
	for i in range(1,path.size()):length+=path[i-1].distance_to(path[i])
	return length

# Candidate routes are scored in world space; prefer a side-step into
# a corner shadow first, and only retreat straight back if it is safer.
# Expensive A* is evaluated for the best scored candidates only, with a
# time/distance budget. The main locomotion still follows Abbey's routes.
static func _choose_goal(game,d,threat:Vector2,shadow:bool,current_light:=0.)->Vector2:
	var away:Vector2=threat.direction_to(d.pos)
	if away.length_squared()<.01:away=Vector2.RIGHT
	var side:=away.orthogonal()
	var vectors:Array[Vector2]=[]
	if shadow:
		vectors.assign([side,-side,(side+away*.45).normalized(),(-side+away*.45).normalized(),(side-away*.25).normalized(),(-side-away*.25).normalized(),away])
	else:
		vectors.assign([away,(away+side*.65).normalized(),(away-side*.65).normalized(),side,-side,(side+away*.25).normalized(),(-side+away*.25).normalized()])
	var before:float=d.pos.distance_to(threat)
	var candidates:Array[Dictionary]=[]
	for distance:float in [52.,102.,148.]:
		for vector:Vector2 in vectors:
			var goal:Vector2=(d.pos+vector*distance).snapped(Vector2(2,2))
			if not _legal_point(game,d,goal):continue
			var after:float=goal.distance_to(threat)
			var gain:=after-before
			var lateral:=absf(vector.dot(side))
			var score:float
			if shadow:
				# Consider sideways shelter even if a marginally more
				# distant location behind the demon is equally dark.
				if after<=LEAPER_REACH and game._clear_path(goal,threat,d.radius):continue
				var light:=player_light_at(game,goal)
				if light>current_light+.015:continue
				var improvement:=current_light-light
				# Do not keep retreating in a well-lit open room merely to
				# trade a tiny amount of falloff for more distance. A real
				# occluded corner or already dark refuge remains valuable.
				if game._clear_path(threat,goal) and (gain>36. or light>SHADOW_SETTLED):continue
				if improvement<.012 and lateral<.65:continue
				score=improvement*3.4+lateral*.47+clampf(gain/100.,-.24,.16)-distance*.0018
			else:
				if gain<9.:continue
				score=minf(gain,116.)/100.+vector.dot(away)*.26-distance*.0012
			candidates.append({"goal":goal,"score":score,"distance":distance})
	candidates.sort_custom(func(a,b):return float(a.score)>float(b.score))
	var best:=Vector2.INF
	var best_score:=-INF
	for candidate:Dictionary in candidates.slice(0,mini(6,candidates.size())):
		var path_length:=_route_length(game,d,candidate.goal)
		if path_length>float(candidate.distance)*2.1 or path_length>245.:continue
		var value:=float(candidate.score)-maxf(0.,path_length-float(candidate.distance))*.005
		if value>best_score:
			best_score=value
			best=candidate.goal
	return best

static func _reconsider(d,game,threat:Vector2,shadow:bool,illumination:=0.)->bool:
	if not game.claim_tactical_plan():
		d.tactic_rethink=0.
		return false
	# Spread simultaneous planners over different physics ticks. As soon
	# as a route is chosen the same goal stays authoritative until expiry.
	d.tactic_rethink=.34+.18*float(posmod(d.tactic_seed,101))/100.
	var goal:=_choose_goal(game,d,threat,shadow,illumination)
	if goal!=d.tactic_goal:d.repath=0.
	d.tactic_goal=goal
	return true

static func _move_goal(game,d,speed:float)->Dictionary:
	var move:=Vector2.ZERO
	if d.tactic_goal.is_finite() and d.pos.distance_to(d.tactic_goal)>8.:
		move=game._approach(d,d.tactic_goal)*speed
	if move.length_squared()>.001:d.tactic_facing=move.normalized()
	return {"movement":move}

# Empty dictionary: keep the original attack and movement logic. A
# nonempty dictionary is an exclusive tactical movement/hold decision;
# only called in ordinary idle/walk when hit-stun has already expired.
static func intent(game,d,threat:Vector2,reach:float)->Dictionary:
	d.tactic_facing=Vector2.ZERO
	initialize(d,game)
	var distance:float=d.pos.distance_to(threat)
	if penitent(d):
		# Clean leap range is a one-way anger transition. This is checked
		# every tick even during the lower-frequency route planning cache.
		if d.tactic=="angry":return {}
		if distance<=reach and game._clear_path(d.pos,threat,d.radius):
			d.tactic="angry"
			d.tactic_goal=Vector2.INF
			d.repath=0.
			return {}
		if not player_has_light(game):
			d.tactic=""
			d.tactic_goal=Vector2.INF
			return {}
		if d.tactic_rethink<=0.:
			var light:=player_light_at(game,d.pos)
			d.tactic_rethink=.30+.18*float(posmod(d.tactic_seed,101))/100.
			if light>SHADOW_THRESHOLD:
				d.tactic="shadow"
				# If no useful reachable refuge exists, approach instead
				# of holding in bright light indefinitely. The next bounded
				# plan may still find refuge; only a clean leap latches anger.
				if _reconsider(d,game,game.player,true,light) and not d.tactic_goal.is_finite():
					d.tactic=""
					return {}
			elif d.tactic=="shadow" and light<SHADOW_SETTLED:
				# Reached real shelter; hold the corner until the player
				# moves into clean pouncing range or shines in again.
				d.tactic_goal=Vector2.INF
		if d.tactic=="shadow":return _move_goal(game,d,LEAPER_SHELTER_SPEED*float(game.settings.enemy_speed))
	elif d.cantor:
		if distance<CANTOR_SAFE_DISTANCE:
			if d.tactic!="kite" or d.tactic_rethink<=0.:
				d.tactic="kite"
				if not _reconsider(d,game,threat,false):return _move_goal(game,d,32.*float(game.settings.enemy_speed))
			if d.tactic_goal.is_finite():return _move_goal(game,d,32.*float(game.settings.enemy_speed))
			# Cornered: finish a normal cast rather than freezing forever.
		elif d.tactic=="kite":
			d.tactic=""
			d.tactic_goal=Vector2.INF
	elif can_flee(d) and Kind.natural_animal(d.creature) and d.tactic=="flee":
		return _wildlife_flee(game,d,threat)
	return {}

# Wildlife stays in the scene (no despawn/reward exploitation) and seeks
# genuine accessible separation from the pursuer. Repeated failed or
# stalled escape plans are evidence of being cornered, not a random
# reroll. One route plan per physics tick remains the shared upper bound.
static func _wildlife_flee(game,d,threat:Vector2)->Dictionary:
	var distance:float=d.pos.distance_to(threat)
	if distance>245.:
		# Successfully got away. Stop spending path work until pursued.
		d.tactic_goal=Vector2.INF
		d.tactic_rethink=0.
		d.flee_failures=0
		return {"movement":Vector2.ZERO}
	if d.tactic_rethink<=0.:
		if not game.claim_tactical_plan():
			return _move_goal(game,d,1.22*float(Kind.profile(d.creature).speed)*float(game.settings.enemy_speed))
		var goal:=_choose_goal(game,d,threat,false)
		var stalled:bool=d.flee_last.is_finite() and d.flee_last.distance_to(d.pos)<6.
		var trapped:bool=not goal.is_finite()
		# A visible nearby pursuer is required: hiding behind a wall or
		# successfully fleeing to the edge does not create rage.
		if distance<128. and game._clear_path(d.pos,threat) and (trapped or stalled):
			d.flee_failures+=1
		else:
			d.flee_failures=0
		d.flee_last=d.pos
		if d.flee_failures>=2:
			d.tactic="enraged"
			d.tactic_goal=Vector2.INF
			d.tactic_rethink=0.
			d.repath=0.
			return {}
		if goal!=d.tactic_goal:d.repath=0.
		d.tactic_goal=goal
		d.tactic_rethink=.34+.18*float(posmod(d.tactic_seed,101))/100.
	return _move_goal(game,d,1.22*float(Kind.profile(d.creature).speed)*float(game.settings.enemy_speed))
