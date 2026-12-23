extends RefCounted
# Roof apertures are strictly decorative: independent deterministic stream,
# no changed layout/version/collision or loot. Existing floor plans and saves
# acquire the same roof on every visit without serializing transient light.
const LIMIT := 3

static func daylight(minutes:float)->float:
	var hour:=fposmod(minutes,1440.)/60.
	return smoothstep(6.,7.75,hour)*(1.-smoothstep(16.,18.,hour))

static func local_wear(point:Vector2, fissures:Array, base:float)->float:
	var extra:=0.
	for fissure:Dictionary in fissures:
		var r:float=fissure.radius
		var ellipse:=(point-Vector2(fissure.position))/Vector2(r*2.2,r*1.6)
		extra=maxf(extra,1.25*(1.-smoothstep(.35,1.,ellipse.length())))
	return base+extra

static func _clear(p:Vector2, r:float, plan:Dictionary, bounds:Rect2)->bool:
	if not bounds.grow(-r).has_point(p): return false
	for wall:Rect2 in plan.walls:
		if wall.grow(r).has_point(p): return false
	for rock:Vector3 in plan.rocks:
		if p.distance_to(Vector2(rock.x,rock.y))<r+rock.z: return false
	return true

static func _candidate(p:Vector2, radius:float, rise:float, slant:float, plan:Dictionary, bounds:Rect2, placed:Array)->bool:
	# Leave enough room for both the floor pool and visibly projecting
	# shafts. These placements do not reserve any walking/collision space.
	if not _clear(p,radius+8.,plan,bounds): return false
	for t:float in [.28,.58,1.]:
		if not _clear(p+Vector2(slant,-rise)*t,16.,plan,bounds): return false
	for point:Vector2 in [plan.camp,plan.entry,plan.exit]:
		if p.distance_to(point)<radius+25.: return false
	for item:Dictionary in plan.get("props",[]):
		var at:Vector2=item.position
		if p.distance_to(at)<radius+28.: return false
	for item:Dictionary in plan.get("fixtures",[])+plan.get("containers",[])+plan.get("gates",[]):
		if p.distance_to(item.position)<radius+22.: return false
	for old:Dictionary in placed:
		if p.distance_to(old.position)<old.radius+radius+76.: return false
	return true

static func places(plan:Dictionary, seed_value:int, depth:int, bounds:Rect2)->Array:
	var placed:Array=[]
	if depth!=0: return placed
	if not plan.has("rooms") or plan.rooms.is_empty(): return placed
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(seed_value,depth,11827))
	# Try the arrival chamber first, then independent chambers. Exclude
	# the central through-hall so fissures do not become corridor lights.
	var rooms:Array=plan.rooms.duplicate()
	rooms.erase(plan.rooms[2])
	rooms.erase(plan.entry)
	rooms.sort_custom(func(a,b):return Vector2(a).distance_squared_to(plan.entry)<Vector2(b).distance_squared_to(plan.entry))
	rooms.push_front(plan.entry)
	for room:Vector2 in rooms:
		if placed.size()>=LIMIT: break
		for attempt in 96:
			var p:Vector2=(room+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(70.,190.)).snapped(Vector2(2,2))
			var radius:float=float(rng.randi_range(16,21))*2.
			var rise:float=float(rng.randi_range(48,64))*2.
			var slant:float=float(rng.randi_range(14,24))*2.*(1. if rng.randi()%2==0 else -1.)
			if not _candidate(p,radius,rise,slant,plan,bounds,placed): continue
			placed.append({"position":p,"radius":radius,"rise":rise,"slant":slant,"seed":rng.randi()})
			break
	# Rare cramped seeds: a deterministic, shorter beam on a clear tile.
	# This fallback may select a hall-side alcove, without changing its route.
	if placed.size()<LIMIT:
		for attempt in 360:
			var p:Vector2=Vector2(rng.randf_range(bounds.position.x+54.,bounds.end.x-54.),rng.randf_range(bounds.position.y+100.,bounds.end.y-54.)).snapped(Vector2(2,2))
			var radius:=30.
			var rise:=76.
			var slant:float=24.*(1. if rng.randi()%2==0 else -1.)
			if not _candidate(p,radius,rise,slant,plan,bounds,placed): continue
			placed.append({"position":p,"radius":radius,"rise":rise,"slant":slant,"seed":rng.randi()})
			if placed.size()>=LIMIT: break
	return placed
