extends RefCounted
## A bow is a stationary warning, not an attack windup. A dog can also
## play-bow with a wag. Only genuine movement selects a stalking gait.
const Kind=preload("res://enemy_kind.gd")
const WARNING_RANGE:=132.
const DOG_WARNING_RANGE:=98.
const WARNING_SECONDS:=.88
const PLAY_SECONDS:=1.14
const COWER_SECONDS:=.30
const STALK_SECONDS:=.72
const RESET_RANGE:=155.

static func is_canid(d)->bool:
	return Kind.family(d.creature) in ["wolf","dog"]

static func reset_distance(d,dist:float)->void:
	if dist>RESET_RANGE:
		d.canid_warn_left=-1.
		d.canid_warn_clip=""
		d.canid_circle_time=0.
		d.canid_hunt_time=0.
		d.canid_leap_ready=true
	elif dist>118.:
		# A withdrawn wolf can leap again on its next committed approach.
		d.canid_leap_ready=true

static func _bow(d,threat:Vector2,clip:String,phase:float)->Dictionary:
	d.canid_pose=clip
	d.canid_pose_phase=clampf(phase,0.,.999999)
	d.tactic_facing=d.pos.direction_to(threat)
	return {"movement":Vector2.ZERO}

static func intent(game,d,threat:Vector2,dt:float)->Dictionary:
	if not is_canid(d):return {}
	var dist:float=d.pos.distance_to(threat)
	reset_distance(d,dist)
	if d.tactic=="enraged":
		d.canid_warn_left=0.
		return {}
	if d.tactic=="flee":
		if d.canid_cower_left>0.:
			d.canid_cower_left=maxf(0.,d.canid_cower_left-dt)
			return _bow(d,threat,"Bow",1.-d.canid_cower_left/COWER_SECONDS)
		return {}
	# An actual hit removes uncertainty, but does not erase the leap attack.
	if d.hp<d.max_hp or d.hurt>0.:
		d.canid_warn_left=0.
		return {}
	var family:=Kind.family(d.creature)
	var range_limit:=WARNING_RANGE if family=="wolf" else DOG_WARNING_RANGE
	if d.canid_warn_left<0. and dist<=range_limit and game._clear_path(d.pos,threat):
		# Feral dogs are still hostile opponents, but an unwary, stationary
		# unguarded prey can elicit a momentary play-bow instead of a growl.
		# Stable individual behavior; no chance reroll every frame.
		var playful:bool=family=="dog" and d.ally_target==null and not game.guard and game.velocity.length_squared()<64. and posmod(d.tactic_seed,4)==0
		d.canid_warn_clip="Play" if playful else "Bow"
		d.canid_warn_left=PLAY_SECONDS if playful else WARNING_SECONDS
	if d.canid_warn_left>0.:
		# Brief loss of sight cannot let a frozen warning trigger a bite.
		if not game._clear_path(d.pos,threat):
			d.canid_warn_left=-1.
			return {}
		var total:=PLAY_SECONDS if d.canid_warn_clip=="Play" else WARNING_SECONDS
		d.canid_warn_left=maxf(0.,d.canid_warn_left-dt)
		return _bow(d,threat,d.canid_warn_clip,1.-d.canid_warn_left/total)
	return {}

static func stalking(d,walk:Vector2,threat:Vector2,dt:float)->void:
	if walk.length_squared()<1.:return
	var tangent:=walk.normalized()
	var prey:Vector2=d.pos.direction_to(threat)
	# Do not twist the head when approaching head-on or retreating.
	# In screen/world coordinates the body's anatomical left is -90°.
	if absf(tangent.dot(prey))>.76:return
	d.canid_pose="StalkRight" if tangent.cross(prey)>0. else "StalkLeft"
	d.canid_circle_time=minf(4.,d.canid_circle_time+dt)

static func commit_attack(d)->void:
	d.canid_pose=""
	d.canid_leap=Kind.family(d.creature)=="wolf" and d.canid_leap_ready
	d.canid_leap_ready=false
