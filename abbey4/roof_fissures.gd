extends RefCounted

const SolarCalendar=preload("res://expedition/run_calendar.gd")
# Roof apertures are strictly decorative: independent deterministic stream,
# no changed layout/version/collision or loot. Existing floor plans and saves
# acquire the same roof on every visit without serializing transient light.
const LIMIT := 3
const PUDDLE_LIMIT := 15
# Fixed physical height of the roof aperture, above the 112-unit walls
# and below the 224-unit perspective eye in the expedition.
const ROOF_HEIGHT := 176.

static func roof_offset(fissure:Dictionary)->Vector2:
	return Vector2(float(fissure.slant)*.55,-float(fissure.rise)*.40)

# Same camera geometry as project_wall(): a camera ray at elevation z
# projects through ground screen coordinate world toward eye.
static func project_shaft(fissure:Dictionary, eye:Vector2, eye_height:float, fraction:float)->Vector2:
	var t:=clampf(fraction,0.,1.)
	var at:=Vector2(fissure.position)+roof_offset(fissure)*t
	return eye+(at-eye)/(1.-ROOF_HEIGHT*t/eye_height)

# Independent testable 3D cylinder-ray segment. Returns the length within
# the visible shaft, clipping top and bottom against real world heights.
static func ray_chord(world:Vector2, eye:Vector2, eye_height:float, fissure:Dictionary, occluder_height:float=0.)->float:
	var origin:=world-Vector2(fissure.position)
	var travel:Vector2=(eye-world)*ROOF_HEIGHT/eye_height-roof_offset(fissure)
	var radius:float=float(fissure.radius)*.52
	var t_min:=clampf(occluder_height/ROOF_HEIGHT,0.,1.)
	var m:=travel.length_squared()
	var lo:=t_min
	var hi:=1.
	if m<.0001:
		if origin.length_squared()>=radius*radius: return 0.
	else:
		var nearest:=-origin.dot(travel)/m
		var gap:=(origin+travel*nearest).length_squared()
		if gap>=radius*radius: return 0.
		var half:=sqrt((radius*radius-gap)/m)
		lo=maxf(lo,nearest-half)
		hi=minf(hi,nearest+half)
	return maxf(0.,hi-lo)*Vector3((eye.x-world.x)*ROOF_HEIGHT/eye_height,(eye.y-world.y)*ROOF_HEIGHT/eye_height,ROOF_HEIGHT).length()


static func daylight(minutes:float)->float:
	var hour:=SolarCalendar.solar_minute(minutes)/60.
	return smoothstep(6.,7.75,hour)*(1.-smoothstep(16.,18.,hour))

static func puddles(fissures:Array)->Array:
	var all:Array=[]
	for fissure:Dictionary in fissures:
		all.append_array(fissure.get("puddles",[]))
	return all

static func local_wear(point:Vector2, fissures:Array, base:float)->float:
	var extra:=0.
	for pool:Dictionary in puddles(fissures):
		var radius:Vector2=Vector2(pool.extent)*Vector2(1.05,1.35)
		var ellipse:=(point-Vector2(pool.position))/radius
		extra=maxf(extra,1.25*(1.-smoothstep(.24,1.,ellipse.length())))
	return base+extra

static func _pools_for(fissures:Array, plan:Dictionary, bounds:Rect2)->void:
	# Repeated leak points make several smaller damp patches, never one
	# identical circular pool per shaft. Use the same accepted plan for old saves.
	var occupied:Array=[]
	for fissure:Dictionary in fissures:
		var rng:=RandomNumberGenerator.new()
		rng.seed=int(fissure.seed)^0x79B5
		var origin:Vector2=fissure.position
		var patches:Array=[]
		for k in range(5):
			for attempt in range(96):
				var distance:=rng.randf_range(12.,28.) if k==0 else rng.randf_range(37.,118.)
				var p:Vector2=(origin+Vector2.from_angle(rng.randf()*TAU)*distance).snapped(Vector2(2,2))
				var extent:=Vector2(float(rng.randi_range(17,24))*2.,float(rng.randi_range(10,17))*2.) if k==0 else Vector2(float(rng.randi_range(8,20))*2.,float(rng.randi_range(6,13))*2.)
				var clear_radius:=maxf(extent.x,extent.y)*.5+4.
				if not _clear(p,clear_radius,plan,bounds): continue
				var crowded:=false
				for pool:Dictionary in occupied:
					if Rect2(p-extent*.5,extent).grow(6.).intersects(Rect2(pool.position-Vector2(pool.extent)*.5,pool.extent)):
						crowded=true
						break
				if crowded: continue
				for point:Vector2 in [plan.camp,plan.entry,plan.exit]:
					if p.distance_to(point)<clear_radius+12.: crowded=true
				if crowded: continue
				var pool:Dictionary={"position":p,"extent":extent,"seed":rng.randi()}
				patches.append(pool)
				occupied.append(pool)
				break
		fissure["puddles"]=patches
static func _clear(p:Vector2, r:float, plan:Dictionary, bounds:Rect2)->bool:
	if not bounds.grow(-r).has_point(p): return false
	if plan.has("floor_regions") and not preload("res://expedition/layout.gd").inside_floor(plan,p,r):return false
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
	var limit:=LIMIT if depth==0 else (3-depth if depth<3 and plan.get("dungeon_lights_camps_v1",false) else 0)
	if limit<=0:return placed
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
		if placed.size()>=limit: break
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
	if placed.size()<limit:
		for attempt in 360:
			var p:Vector2=Vector2(rng.randf_range(bounds.position.x+54.,bounds.end.x-54.),rng.randf_range(bounds.position.y+100.,bounds.end.y-54.)).snapped(Vector2(2,2))
			var radius:=30.
			var rise:=76.
			var slant:float=24.*(1. if rng.randi()%2==0 else -1.)
			if not _candidate(p,radius,rise,slant,plan,bounds,placed): continue
			placed.append({"position":p,"radius":radius,"rise":rise,"slant":slant,"seed":rng.randi()})
			if placed.size()>=limit: break
	_pools_for(placed,plan,bounds)
	return placed
