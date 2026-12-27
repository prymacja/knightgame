extends RefCounted

# Surface actors use the leader's actually travelled polyline, rather than
# a time-delayed target that cuts across corners or changes spacing with speed.
const Male=preload("res://wardrobe.gd")
const HorseDrive=preload("res://horse_drive.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Dog=preload("res://expedition/dog_follower_rig.gd")
const MAX_PARTY:=8
const PITCH:=2.
const SPACING:=48.
const CACHE_LIMIT:=48
const HISTORY_LENGTH:=SPACING*(MAX_PARTY+2)
var actors:Array[Dictionary]=[]
var history:Array[Vector2]=[]
var renderers:Dictionary={}
var cursor:=0
var lead_gap:=0.
var last_build_count:=0
# Cache only the exact raw arc targets when the leader trail has not
# changed. Mounted clearance, border validity and poses still run every
# update. Moving frames continue using the original sampler directly.
var standing_targets:=PackedVector2Array()
var standing_gap:=-INF
var reforming:=false

static func heading(direction:Vector2)->int:
	return posmod(roundi(direction.angle()*8./TAU),8)

func _rig(body:String):
	if not renderers.has(body):
		match body:
			"female": renderers[body]=Female.new()
			"elder": renderers[body]=Elder.new()
			"dog": renderers[body]=Dog.new()
			_: renderers[body]=Male.new()
	return renderers[body]

# Same full Wardrobe output and native foot anchor as player. The doubled
# output remains for camp and menu compositor callers; walking caches retain
# only native art and use existing integer nearest pitch at draw time.
func pixels_for(record:Dictionary,clip:String,frame:int,angle:int,camp:=false,native:=false)->Dictionary:
	var rig=_rig(String(record.get("body","male")))
	rig.look=record.get("look",{}).duplicate(true)
	if camp and record.get("body","male")=="male":
		rig.look.right_arm=""
		rig.look.left_arm=""
		rig.look.raise=0
	rig.render(clip,frame,angle,0.)
	var image:Image=rig.pixels if native else rig.fine_pixels()
	var used:=image.get_used_rect()
	if not used.has_area(): return {}
	return {"image":image,"used":used,"anchor":Vector2i(rig.ANCHOR),"relief":rig.relief}

func _key(actor:Dictionary)->Vector3i:
	var moving:bool=actor.walking
	# Four walk silhouettes (every other actual gait frame) and two idle
	# poses are enough on the surface, matching the decorative population.
	return Vector3i(actor.heading,posmod(floori(actor.phase),6 if moving else 4)*2,int(moving)) if actor.record.get("body","")=="dog" else Vector3i(actor.heading,posmod(floori(actor.phase),4 if moving else 2)*2,int(moving))

func _prepare(actor:Dictionary,key:Vector3i)->void:
	var art:=pixels_for(actor.record,"Walk" if key.z else "Idle",key.y,key.x,false,true)
	if art.is_empty(): return
	var used:Rect2i=art.used
	var crop:Image=art.image.get_region(used)
	var pose:Dictionary={"texture":ImageTexture.create_from_image(crop),"offset":Vector2(used.position-art.anchor)*PITCH,"size":Vector2(used.size)*PITCH,"key":key}
	if actor.cache.size()>=CACHE_LIMIT: actor.cache.erase(actor.cache.keys()[0])
	actor.cache[key]=pose
	actor.pose=pose

# Initial history is behind the leader, choosing a valid heading if the
# arrival is near a world border. Subsequent points are actual leader feet.
func reset(leader:Vector2,facing:Vector2,valid:Callable,keep_feet:=false)->void:
	reforming=keep_feet and not actors.is_empty()
	history.clear()
	standing_targets.clear()
	history.append(leader)
	var back:Vector2=-facing.normalized() if facing!=Vector2.ZERO else Vector2.UP
	var best:=back
	var farthest:=-1.
	for angle in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.,3.*PI/4.,-3.*PI/4.,PI]:
		var direction:=back.rotated(angle)
		var tested:=0.
		while tested<HISTORY_LENGTH+lead_gap and valid.call(leader+direction*(tested+PITCH)):
			tested+=PITCH
		if tested>farthest:
			farthest=tested
			best=direction
		if farthest>=HISTORY_LENGTH+lead_gap: break
	for distance in range(2,int(farthest)+1,2):
		history.append(leader+best*distance)
	if keep_feet:return
	for i in actors.size():
		var actor:Dictionary=actors[i]
		actor.position=_sample(lead_gap+SPACING*(i+1))
		actor.heading=heading(-best)
		actor.walking=false

# Changing a live leader's mount only redefines the destination line.
# Arrival/scene resets still place actors immediately; toggles preserve
# their feet, phase, facing, and already-rendered pose until the next walk.
func reform(leader:Vector2,facing:Vector2,gap:float,valid:Callable)->void:
	if lead_gap==gap:return
	lead_gap=gap
	if not actors.is_empty():reset(leader,facing,valid,true)

func _sample(distance:float)->Vector2:
	for i in range(1,history.size()):
		var length:=history[i-1].distance_to(history[i])
		if length>=distance and length>.001: return history[i-1].lerp(history[i],distance/length)
		distance-=length
	return history.back() if not history.is_empty() else Vector2.ZERO

func _standing_targets()->PackedVector2Array:
	if standing_targets.size()!=actors.size() or standing_gap!=lead_gap:
		standing_targets.clear()
		standing_gap=lead_gap
		for i in actors.size():standing_targets.append(_sample(lead_gap+SPACING*(i+1)))
	return standing_targets

func set_party(records:Array,leader:Vector2,facing:Vector2,valid:Callable)->void:
	if history.is_empty() or (actors.is_empty() and not history[0].is_equal_approx(leader)): reset(leader,facing,valid)
	var prior:Dictionary={}
	for actor:Dictionary in actors: prior[actor.record.id]=actor
	actors.clear()
	for record:Dictionary in records:
		if actors.size()>=MAX_PARTY: break
		if String(record.get("id","")).is_empty() or float(record.get("hp",100.))<=0.: continue
		var existing:Dictionary=prior.get(record.id,{})
		if not existing.is_empty() and existing.record.get("look",{})==record.get("look",{}) and existing.record.get("body","male")==record.get("body","male"):
			existing.record=record.duplicate(true)
			actors.append(existing)
			continue
		var at:=_sample(lead_gap+SPACING*(actors.size()+1))
		var toward:=_sample(lead_gap+SPACING*actors.size())-at
		var actor:Dictionary={"record":record.duplicate(true),"position":at,"heading":heading(toward if toward!=Vector2.ZERO else facing),"walking":false,"phase":float(actors.size()%2),"cache":{},"pose":{}}
		if not existing.is_empty(): actor.position=existing.position
		actors.append(actor)
		_prepare(actor,_key(actor))
	cursor=0

func _mounted_clear_target(at:Vector2,leader:Vector2,facing:Vector2,valid:Callable)->Vector2:
	if lead_gap<=0. or HorseDrive.follower_clear(at,leader,facing):return at
	# The trail can loop back on itself during a tight turn. Never place a
	# following peasant into the mounted leader's visible forelegs or tail.
	var best:=at
	var cost:=INF
	for offset in range(16):
		var p:=leader+Vector2.from_angle(facing.angle()+PI+offset*TAU/16.)*(SPACING+lead_gap)
		if not valid.call(p):continue
		var distance:=at.distance_squared_to(p)
		if distance<cost:best=p;cost=distance
	return best

# Mounted turns can make the distance sampler choose a point on the
# opposite side of the horse in one tick. Treat it as a walking goal,
# never as a new actor position. Use an outward detour around the
# horse's complete muzzle-to-tail capsule when necessary.
func _mounted_step(from:Vector2,goal:Vector2,leader:Vector2,facing:Vector2,budget:float,valid:Callable,index:int)->Vector2:
	if budget<=0. or from.is_equal_approx(goal):return from
	var axis:=facing.normalized() if facing!=Vector2.ZERO else Vector2.DOWN
	var current:=from
	var count:=maxi(1,ceili(budget/4.))
	for i in count:
		var remaining:=budget/float(count)
		var candidate:=current.move_toward(goal,remaining)
		var nearest:=HorseDrive.nearest_body_point(current,leader,axis)
		var old_gap:=current.distance_to(nearest)
		var gap:=candidate.distance_to(HorseDrive.nearest_body_point(candidate,leader,axis))
		if gap < HorseDrive.FOLLOWER_GAP and gap<=old_gap+.001:
			# Steer to a side of the capsule rather than cutting through
			# its legs. A stable per-actor tie break handles a 180-degree
			# reversal exactly on the horse's centreline.
			var side:=signf((current-leader).dot(axis.orthogonal()))
			if side==0.:side=1. if index%2==0 else -1.
			var lateral:=axis.orthogonal()*side
			var detour:=nearest+lateral*(HorseDrive.FOLLOWER_GAP+5.)
			candidate=current.move_toward(detour,remaining)
			if candidate.distance_to(HorseDrive.nearest_body_point(candidate,leader,axis))<=old_gap+.001:break
		if not valid.call(candidate):break
		current=candidate
	return current

# The dismounted leader may be on the opposite flank from a follower.
# Plan a small visibility graph around the exact projected capsule only
# when the direct walking segment intersects it. Each exterior waypoint
# sits beyond the curved silhouette; chords between adjacent waypoints
# remain outside the contact radius. No path is allowed through the horse.
func _parked_segment_clear(a:Vector2,b:Vector2,fore:Vector2,clearance:float)->bool:
	var closest:=Geometry2D.get_closest_points_between_segments(a,b,-fore*HorseDrive.SETTLEMENT_HALF_LENGTH,fore*HorseDrive.SETTLEMENT_HALF_LENGTH)
	return closest[0].distance_squared_to(closest[1])>=clearance*clearance-.001

func _parked_waypoint(from:Vector2,goal:Vector2,center:Vector2,axis:Vector2,clearance:float,valid:Callable,index:int)->Vector2:
	if not center.is_finite():return goal
	var aspect:=HorseDrive.SETTLEMENT_ASPECT
	var fore:Vector2=(axis/aspect).normalized()
	if fore==Vector2.ZERO:fore=Vector2.DOWN
	var a:Vector2=(from-center)/aspect
	var b:Vector2=(goal-center)/aspect
	if _parked_segment_clear(a,b,fore,clearance):return goal
	var nodes:Array[Vector2]=[a,b]
	var radius:=clearance+8.
	# Reverse the enumeration for alternating followers to avoid a whole
	# party choosing one lateral side when both routes cost exactly the same.
	var sign_order:=1. if index%2==0 else -1.
	for end:float in [1.,-1.]:
		for i in range(-2,3):
			var p:=fore*end*HorseDrive.SETTLEMENT_HALF_LENGTH+(fore*end).rotated(sign_order*float(i)*PI/4.)*radius
			if valid.call(center+p*aspect):nodes.append(p)
	var distances:Array[float]=[]
	var first:Array[int]=[]
	var visited:Array[bool]=[]
	for i in nodes.size():distances.append(INF);first.append(-1);visited.append(false)
	distances[0]=0.
	# At most twelve nodes. Dijkstra uses ground-world distances so a
	# projected diagonal does not take a longer detour than necessary.
	for it in nodes.size():
		var at:=-1
		for i in nodes.size():
			if not visited[i] and is_finite(distances[i]) and (at<0 or distances[i]<distances[at]):at=i
		if at<0:break
		if at==1:return center+nodes[first[1]]*aspect
		visited[at]=true
		for j in range(1,nodes.size()):
			if visited[j] or not _parked_segment_clear(nodes[at],nodes[j],fore,clearance):continue
			var length:=distances[at]+((nodes[at]-nodes[j])*aspect).length()
			if length<distances[j]-.001:
				distances[j]=length
				first[j]=j if at==0 else first[at]
	return from

func _parked_step(from:Vector2,goal:Vector2,center:Vector2,axis:Vector2,clearance:float,budget:float,valid:Callable,index:int)->Vector2:
	if budget<=0. or from.is_equal_approx(goal):return from
	var waypoint:=_parked_waypoint(from,goal,center,axis,clearance,valid,index)
	var current:=from
	var count:=maxi(1,ceili(budget/3.))
	var step:=budget/float(count)
	for i in count:
		var candidate:=current.move_toward(waypoint,step)
		if not valid.call(candidate):break
		current=candidate
	return current

func advance(leader:Vector2,facing:Vector2,delta:float,valid:Callable,parked:=Vector2.INF,parked_axis:=Vector2.DOWN,parked_clearance:=0.)->void:
	if history.is_empty() or history[0].distance_to(leader)>SPACING*3.:
		reset(leader,facing,valid)
	var leader_step:=history[0].distance_to(leader)
	var trail_changes:=not history[0].is_equal_approx(leader)
	if trail_changes:
		if not standing_targets.is_empty():standing_targets.clear()
		history.push_front(leader)
		# Keep one point beyond the largest needed arc length. Small slow
		# steps merge on straight segments, bounding even long slow walks.
		if history.size()>=3:
			var before:=history[1]-history[2]
			var after:=leader-history[1]
			if before.normalized().dot(after.normalized())>.9999 and absf(before.cross(after))<.01:
				history.remove_at(1)
		var length:=0.
		for i in range(1,history.size()):
			length+=history[i-1].distance_to(history[i])
			if length>=HISTORY_LENGTH+lead_gap:
				history.resize(i+1)
				break
	if not trail_changes:_standing_targets()
	var arrived:=true
	for i in actors.size():
		var actor:Dictionary=actors[i]
		var raw_target:=_sample(lead_gap+SPACING*(i+1)) if trail_changes else standing_targets[i]
		var at:=_mounted_clear_target(raw_target,leader,facing,valid)
		# Interpolation is along real leader movement. At the irregular
		# outer border a rounded cell can be invalid; retain valid feet.
		if not valid.call(at):
			at=actor.position
			arrived=false
		if lead_gap>0. or reforming:
			# The mount toggle remains a walking transition even after
			# returning to the shorter foot spacing. Never assign a new
			# destination directly before every follower has reached it.
			var budget:=maxf(215.*delta,leader_step*1.15)
			var goal:=at
			if lead_gap>0.:at=_mounted_step(actor.position,goal,leader,facing,budget,valid,i)
			else:at=_parked_step(actor.position,goal,parked,parked_axis,parked_clearance,budget,valid,i)
			arrived=arrived and at.is_equal_approx(goal)
		var movement:=at-Vector2(actor.position)
		actor.position=at
		actor.walking=movement.length_squared()>.0001
		if actor.walking: actor.heading=heading(movement)
		var key:=_key(actor)
		if actor.cache.has(key):
			actor.pose=actor.cache[key]
			actor.phase+=delta*(6. if actor.walking else 1.5)
	if reforming and arrived:reforming=false
	last_build_count=0
	# Never rebuild eight Wardrobes on a display tick. Keep last pose
	# until its next requested frame is ready (no disappearing follower).
	for i in actors.size():
		var actor:Dictionary=actors[cursor]
		cursor=(cursor+1)%actors.size()
		var key:=_key(actor)
		if actor.cache.has(key): continue
		_prepare(actor,key)
		last_build_count=1
		break

func draw_actor(canvas:Control,actor:Dictionary)->void:
	if actor.pose.is_empty(): return
	var foot:Vector2=Vector2(actor.position).snapped(Vector2.ONE*PITCH)

	canvas.draw_texture_rect(actor.pose.texture,Rect2(foot+Vector2(actor.pose.offset),actor.pose.size),false)
