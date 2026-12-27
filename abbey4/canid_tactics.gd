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
# Exact existing Leap atlas frame boundaries (12 poses): planted 0–3,
# spring/flight 4–8, contact 7, landing 9, settling 10–11.
const LAUNCH_PHASE:=4./12.
const CONTACT_PHASE:=7./12.
const LAND_PHASE:=9./12.
const BLOCK_LAND_SECONDS:=.20
const SWEEP_STEP:=3.

static func is_canid(d)->bool:
	return Kind.family(d.creature) in ["wolf","dog"]

static func reset_distance(d,dist:float)->void:
	if dist>RESET_RANGE:
		d.canid_warn_left=-1.
		d.canid_warn_clip=""
		d.canid_circle_time=0.
		d.canid_hunt_time=0.
		d.canid_leap_ready=true
	elif dist>float(Kind.profile(d.creature).contact)+16.:
		# Rearm once the prey is outside a grounded bite, not only after
		# leaving the entire hunting ring. A circling wolf and a retreating
		# dog can pounce again; consecutive close bites remain grounded.
		d.canid_leap_ready=true

static func _bow(d,threat:Vector2,clip:String,phase:float)->Dictionary:
	d.canid_pose=clip
	d.canid_pose_phase=clampf(phase,0.,.999999)
	d.tactic_facing=d.pos.direction_to(threat)
	return {"movement":Vector2.ZERO}

static func intent(game,d,threat:Vector2,dt:float)->Dictionary:
	if not is_canid(d):return {}
	var dist:float=d.pos.distance_to(threat)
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

static func wants_leap(d,dist:float)->bool:
	# No jump-in-place when already pressed against the target's body.
	return d.canid_leap_ready and dist>d.radius+11.+8.

static func leap_path_clear(game,d,target:Vector2,profile:Dictionary)->bool:
	var offset:Vector2=target-d.pos
	var travel:=minf(float(profile.leap_distance),maxf(0.,offset.length()-d.radius-11.))
	if travel<=0.:return false
	var landing:Vector2=d.pos+offset.normalized()*travel
	return game._actor_position_clear(landing,d.radius) and game._clear_path(d.pos,landing,maxf(0.,d.radius-.5))

static func commit_attack(d,leap:bool)->void:
	d.canid_pose=""
	d.canid_leap=leap
	d.canid_leap_ready=false

static func wind_phase(profile:Dictionary,timer:float)->float:
	return clampf((1.-timer/float(profile.wind))*CONTACT_PHASE,0.,CONTACT_PHASE)

static func recovery_phase(profile:Dictionary,timer:float)->float:
	return clampf(lerpf(CONTACT_PHASE,1.,1.-timer/float(profile.recover)),CONTACT_PHASE,1.)

static func flight_progress(phase:float)->float:
	# Integrate the same eased fraction over the visual airborne phase.
	# No displacement in the gathering crouch or subsequent planted pose.
	return smoothstep(LAUNCH_PHASE,LAND_PHASE,phase)

static func landing_remaining(profile:Dictionary,timer:float,pace:float)->float:
	var planted_timer:=float(profile.recover)*(1.-LAND_PHASE)/(1.-CONTACT_PHASE)
	return maxf(0.,timer-planted_timer)/maxf(pace,.0001)

static func blocked_landing_phase(d)->float:
	return lerpf(d.landing_phase,.999,clampf(1.-d.landing_time/BLOCK_LAND_SECONDS,0.,1.))

static func interrupted_phase(d)->float:
	if not is_canid(d) or not d.canid_leap:return -1.
	if d.mode=="stagger" and d.landing_time>0. and d.landing_phase>=0.:return blocked_landing_phase(d)
	if d.mode not in ["wind","recover"]:return -1.
	var profile:=Kind.combat_profile(d)
	var phase:=wind_phase(profile,d.timer) if d.mode=="wind" else recovery_phase(profile,d.timer)
	return phase if phase>=LAUNCH_PHASE and phase<LAND_PHASE else -1.

static func advance_leap(game,d,target:Vector2,profile:Dictionary,previous:float,next:float)->void:
	var bearing:Vector2=d.strike.normalized()
	if bearing.is_zero_approx():return
	# Commit to the bearing. The prey can evade laterally; its current
	# projection only prevents passing straight through its body. The
	# cumulative phase budget is never replenished by a moving target.
	var available:=maxf(0.,(target-d.pos).dot(bearing)-d.radius-11.)
	var travel:=minf(available,float(profile.leap_distance)*maxf(0.,flight_progress(next)-flight_progress(previous)))
	if travel<=.0001:return
	sweep_body(game,d,bearing*travel)

# Shared by airborne canids and bounded planted landing slip. Keep the
# original exact terrain and solid-body witnesses, without new contacts.
static func sweep_body(game,d,delta:Vector2)->void:
	var count:=maxi(1,ceili(delta.length()/SWEEP_STEP))
	var step:=delta/float(count)
	for i in count:
		var candidate:Vector2=d.pos+step
		if not game._actor_position_clear(candidate,d.radius) or not game._clear_path(d.pos,candidate,maxf(0.,d.radius-.5)):break
		# Physical flock/pack bodies and other possible targets also block
		# the animal; the committed attack never warps through an actor.
		if candidate.distance_to(game.player)<d.radius+11.-.01:break
		if d.ally_target!=null and d.ally_target.alive() and candidate.distance_to(d.ally_target.pos)<d.radius+11.-.01:break
		var blocked:=false
		for other in game.enemies:
			if other==d or other.hp<=0. or Kind.loose_swarm(other.creature):continue
			if candidate.distance_to(other.pos)<d.radius+other.radius-.01:blocked=true;break
		if blocked:break
		d.pos=candidate
