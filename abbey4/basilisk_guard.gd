extends RefCounted

# The long neck/bill descends and extends over the shield BEFORE the
# centre-of-body contact tick. Coordinates match bake.py (native pixels
# doubled into world units, projection x,y-z; exact eight-heading pose).
const REACH := [0.,0.,0.,0.,0.,0.,.14,.67,1.]
const BILL_RADIUS := 7.
# Evaluated Jaw mesh centroid, Drake Animated.blend Strike frames 0–16.
# Same native 16 texel/model-unit projection as drake_animated.py.
const DRAKE_JAW := [Vector3(0.0, 36.48, 48.48), Vector3(0.0, 36.48, 48.48), Vector3(0.0, 36.418, 48.38), Vector3(0.0, 36.024, 47.747), Vector3(0.0, 35.332, 46.673), Vector3(0.0, 34.378, 45.228), Vector3(0.0, 33.088, 43.331), Vector3(0.0, 31.529, 41.28), Vector3(0.0, 29.847, 39.388), Vector3(0.0, 28.275, 37.919), Vector3(0.0, 27.113, 37.06), Vector3(0.0, 27.014, 37.129), Vector3(0.0, 30.851, 40.338), Vector3(0.0, 36.859, 45.967), Vector3(0.0, 42.207, 51.946), Vector3(0.0, 45.62, 56.5), Vector3(0.0, 46.821, 58.831)]
const DRAKE_RADIUS := 5.
# Opposite (left) forepaw of the authored bear second swipe.
const BEAR_PAW := [Vector3(-12.2, 19.3, 2.3), Vector3(-12.4, 20.913, 10.659), Vector3(-12.8, 23.756, 27.604), Vector3(-15.2, 19.607, 48.83), Vector3(-14.2, 5.087, 59.324), Vector3(-18.0, 16.837, 60.268), Vector3(-18.8, 6.59, 68.174), Vector3(-23.2, 0.988, 79.11), Vector3(-18.4, 14.91, 73.158), Vector3(-8.52, 33.564, 49.812)]
const BEAR_PAW_RADIUS := 5.

static func paw_offset(strike:Vector2,frame:int)->Vector2:
	var p:Vector3=BEAR_PAW[clampi(frame,0,9)]
	var heading:=Vector2.from_angle(roundf(strike.angle()*8./TAU)*TAU/8.)
	return heading*p.y+heading.rotated(-PI*.5)*p.x-Vector2(0.,p.z)

static func jaw_offset(strike:Vector2,frame:int)->Vector2:
	var p:Vector3=DRAKE_JAW[clampi(frame,0,16)]
	var heading:=Vector2.from_angle(roundf(strike.angle()*8./TAU)*TAU/8.)
	return heading*p.y+heading.rotated(-PI*.5)*p.x-Vector2(0.,p.z)

static func bill_offset(strike:Vector2,frame:int)->Vector2:
	var i:=clampi(frame,0,8)
	var reach:float=REACH[i]
	var wind:=pow(sin(PI*i/8.),2.)
	var bend:float=-.39*reach+.12*wind
	# Centre of the hooked bill H(5,.35), rather than tail, wings or head comb.
	var y:float=10.+17.*reach-5.*wind+5.*cos(bend)-.35*sin(bend)
	var z:float=42.+3.*wind-22.*reach+.35*cos(bend)+5.*sin(bend)
	var heading:=Vector2.from_angle(roundf(strike.angle()*8./TAU)*TAU/8.)
	return heading*(2.*y)-Vector2(0.,2.*z)

static func frame_at(timer:float,wind:float)->int:
	return clampi(floori(8.*(1.-timer/wind)),0,8)

static func interception(stage,d,previous:float,wind:float)->Vector2:
	if not stage.guard or stage.barrier<=0. or stage.broken>0. or stage.shield_lock>0. or not stage.inventory.can_guard() or d.ally_target!=null:return Vector2.INF
	var drake:bool=d.creature=="drake"
	var bear:bool=d.creature=="bear" and d.mode=="recover" and d.bear_followup
	var profile:Dictionary=stage.EnemyKind.combat_profile(d)
	var scale_by:=3. if d.boss_one else 1.
	var from_body:Vector2=d.pos-stage.player
	if from_body.dot(stage.direction)<=0. or d.strike.dot(-from_body.normalized())<=float(profile.alignment):return Vector2.INF
	var frame:=clampi(floori(30.*float(profile.contact_phase)*(1.-d.timer/wind)),0,16) if drake else frame_at(d.timer,wind)
	if bear:frame=clampi(floori(stage.EnemyKind.strike_recovery_phase(profile,float(profile.recover)-d.timer)*12.),5,9)
	var launch:=7 if bear else 14 if drake else 6
	if frame<launch:return Vector2.INF
	# Only the committed attack within the established reach. A long neck
	# projecting over a partition cannot touch the shield through terrain.
	var distance:float=from_body.length()
	var shield_range:float=stage._contact_distance(from_body.normalized(),d.radius)
	if distance>maxf(float(profile.contact),shield_range+5.) or not stage._clear_path(d.pos,stage.player):return Vector2.INF
	var anchor:Vector2=stage.player_combat_foot()-stage.CHEST
	var rotation:float=PI*.5-stage.direction.angle()
	var first:=maxi(launch-1,clampi(floori(30.*float(profile.contact_phase)*(1.-previous/wind)),0,16) if drake else frame_at(previous,wind))
	if bear:first=maxi(launch-1,clampi(floori(stage.EnemyKind.strike_recovery_phase(profile,float(profile.recover)-previous)*12.),5,9))
	var last_point:Vector2=(d.pos+(paw_offset(d.strike,first) if bear else jaw_offset(d.strike,first) if drake else bill_offset(d.strike,first))*scale_by-anchor).rotated(rotation)
	var runs:Array[Rect2]=stage.guard_runs()
	for index in range(first,frame+1):
		var end:Vector2=(d.pos+(paw_offset(d.strike,index) if bear else jaw_offset(d.strike,index) if drake else bill_offset(d.strike,index))*scale_by-anchor).rotated(rotation)
		var samples:=maxi(1,ceili(last_point.distance_to(end)/1.5))
		for step in range(samples+1):
			var point:=last_point.lerp(end,float(step)/samples)
			if point.y<=0.:continue
			for run in runs:
				var contact:=point.clamp(run.position,run.end)
				if point.distance_squared_to(contact)<=pow((BEAR_PAW_RADIUS if bear else DRAKE_RADIUS if drake else BILL_RADIUS)*scale_by,2.):return contact
		last_point=end
	return Vector2.INF
