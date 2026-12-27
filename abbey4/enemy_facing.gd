extends RefCounted
## Keep a single simulation-owned native heading for ordinary enemy motion.
## Steering, attack commitment and physical contact still use their full
## continuous vectors; pigment, material, hit masks and shadows share the
## same discrete presentation. Never mutate the heading from a draw call.
const Kind=preload("res://enemy_kind.gd")
const Idle=preload("res://ambient_idle.gd")
const STEP:=TAU/8.
const HYSTERESIS:=5.*PI/180.
const TURN_INTERVAL:=.20 # at most five ordinary heading changes per second

static func heading(axis:Vector2)->int:
	return posmod(roundi(axis.angle()/STEP),8)

static func ordinary(d)->bool:
	return d.mode in ["idle","walk","flee","beg","helpless"]

static func requested(d,fallback:Vector2)->Vector2:
	if d.creature=="bandit":return Vector2(d.bandit_data.get("face",Vector2.RIGHT))
	if Kind.wildlife(d.creature):return d.tactic_facing if d.tactic_facing.length_squared()>.01 else Vector2(d.facing,0.)
	if (d.mode=="walk" or (Kind.canid(d.creature) and not d.canid_pose.is_empty())) and d.tactic_facing.length_squared()>.01:return d.tactic_facing
	return fallback

static func presented(d,raw:Vector2)->Vector2:
	# Independent, detached pose fixtures and unadvanced new enemies retain
	# their authored initial facing until the first simulation update.
	if "turn_heading" in d and d.turn_heading>=0:
		var keep:bool=ordinary(d) or (d.mode=="stagger" and d.recoil_facing.length_squared()<=.01) or (d.mode in ["dormant","reanimate"] and d.strike.length_squared()<=.01)
		if keep:return Vector2.from_angle(float(d.turn_heading)*STEP)
	return raw

static func committed(d,fallback:Vector2)->Vector2:
	if d.mode=="stagger" and d.recoil_facing.length_squared()>.01:return d.recoil_facing
	if d.cantor and d.mode in ["chant","recover"]:return d.mark-d.pos
	if d.creature=="bandit" and d.mode=="guard":return requested(d,fallback)
	if d.mode in ["wind","lunge","recover","guard","reanimate","dormant"] and d.strike.length_squared()>.01:return d.strike
	if d.mode in ["stagger","dormant","reanimate"] and d.turn_heading<0:return fallback
	return Vector2.ZERO

static func adopt(d,axis:Vector2)->void:
	if axis.length_squared()<=.0001:return
	var h:=heading(axis)
	if h!=d.turn_heading:
		d.turn_heading=h
		d.turn_wait=TURN_INTERVAL

static func advance(d,dt:float,target:Vector2)->void:
	if Kind.loose_swarm(d.creature):return # fixed-view clouds
	d.turn_wait=maxf(0.,d.turn_wait-dt)
	if Idle.active(d):
		# A cosmetic one-shot owns its original heading until it clears.
		adopt(d,d.idle_action_heading)
		return
	if not ordinary(d):
		# Committed actions may snap immediately to the actual attack or
		# guard ray. The following ordinary stance starts from that heading.
		adopt(d,committed(d,target))
		return
	var raw:=requested(d,target)
	if raw.length_squared()<=.0001:return
	if d.turn_heading<0:
		adopt(d,raw)
		return
	var delta:=absf(wrapf(raw.angle()-float(d.turn_heading)*STEP,-PI,PI))
	if d.turn_wait<=.000001 and delta>STEP*.5+HYSTERESIS:adopt(d,raw)
