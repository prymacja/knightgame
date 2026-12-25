extends RefCounted

# The long neck/bill descends and extends over the shield BEFORE the
# centre-of-body contact tick. Coordinates match bake.py (native pixels
# doubled into world units, projection x,y-z; exact eight-heading pose).
const REACH := [0.,0.,0.,0.,0.,0.,.14,.67,1.]
const BILL_RADIUS := 7.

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
	var from_body:Vector2=d.pos-stage.player
	if from_body.dot(stage.direction)<=0. or d.strike.dot(-from_body.normalized())<=float(stage.EnemyKind.profile("basilisk").alignment):return Vector2.INF
	var frame:=frame_at(d.timer,wind)
	if frame<6:return Vector2.INF
	# Only the committed attack within the established reach. A long neck
	# projecting over a partition cannot touch the shield through terrain.
	var distance:float=from_body.length()
	var shield_range:float=stage._contact_distance(from_body.normalized(),d.radius)
	if distance>maxf(float(stage.EnemyKind.profile("basilisk").contact),shield_range+5.) or not stage._clear_path(d.pos,stage.player):return Vector2.INF
	var anchor:Vector2=stage.player_combat_foot()-stage.CHEST
	var rotation:float=PI*.5-stage.direction.angle()
	var first:=maxi(5,frame_at(previous,wind))
	var last_point:Vector2=(d.pos+bill_offset(d.strike,first)-anchor).rotated(rotation)
	var runs:Array[Rect2]=stage.guard_runs()
	for index in range(first,frame+1):
		var end:Vector2=(d.pos+bill_offset(d.strike,index)-anchor).rotated(rotation)
		var samples:=maxi(1,ceili(last_point.distance_to(end)/1.5))
		for step in range(samples+1):
			var point:=last_point.lerp(end,float(step)/samples)
			if point.y<=0.:continue
			for run in runs:
				var contact:=point.clamp(run.position,run.end)
				if point.distance_squared_to(contact)<=BILL_RADIUS*BILL_RADIUS:return contact
		last_point=end
	return Vector2.INF
