extends RefCounted

const Layout=preload("res://expedition/layout.gd")
const BOUNDS:=Rect2(240,-260,1152,712)
const CLEAR_CORRIDOR:=44.
const TREE_RADII:=[7.,10.,7.,13.,10.,10.,12.,8.,9.,12.]
const STUMP:=10
const STUMP_RADIUS:=12.

static func generate(encounter:Dictionary)->Dictionary:
	var seed_value:int=int(encounter.get("seed",0))
	var terrain:String=encounter.get("terrain","plains")
	if terrain not in ["forest","plains","road"]: terrain="plains"
	var axis:Vector2=encounter.get("approach",Vector2.RIGHT)
	if axis.length_squared()<.01: axis=Vector2.RIGHT
	axis=axis.normalized()
	var center:=BOUNDS.get_center()
	var reach:=minf((BOUNDS.size.x*.5-95.)/maxf(.001,absf(axis.x)),(BOUNDS.size.y*.5-95.)/maxf(.001,absf(axis.y)))
	var entry:Vector2=(center-axis*minf(220.,reach)).snapped(Vector2(2,2))
	var foe_at:Vector2=(center+axis*110.).snapped(Vector2(2,2))
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var kind:String="bandit" if terrain=="road" else ("wild beast" if terrain=="forest" else "cultist")
	var sprite:String="bandit" if terrain=="road" and encounter.get("bandit_pool_v1",false) else ("cantor" if terrain=="plains" and rng.randf()<.6 else "penitent")
	var result:Dictionary={"seed":seed_value,"terrain":terrain,"axis":axis,"bounds":BOUNDS,
		"entry":entry,"exit":entry,"camp":Vector2(-9000,-9000),"rooms":[entry,center,foe_at],
		"walls":[],"arches":[],"gates":[],"fixtures":[],"containers":[],"light_openings":[],
		"doorways":[],"rocks":[],"breakables":[],"props":[],"trees":[],"environment":-1,
		"theme":"Wilderness","enemies":[{"id":"foe_wilderness_%d"%seed_value,"position":foe_at,
			"kind":kind,"sprite":sprite}]}
	if sprite=="bandit":
		result.enemies[0].bandit_seed=hash(Vector2i(seed_value,0x626e64))
		result.enemies[0].bandit_depth=0
	# Keep a navigable direct strip from the retreat point to the foe.
	# Every obstacle is still a real obstacle off that strip.
	var used:Array[Vector3]=[]
	var target:=18 if terrain=="forest" else (10 if terrain=="road" else 4)
	for attempt in 420:
		if result.trees.size()>=target: break
		var point:=_point(rng)
		var species:=rng.randi_range(0,TREE_RADII.size()-1)
		var radius:float=TREE_RADII[species]
		if not _safe(point,radius,entry,foe_at,used,64.,axis,terrain): continue
		result.trees.append({"position":point,"species":species,"radius":radius})
		used.append(Vector3(point.x,point.y,radius))
	# A cut trunk supplies a distinctly low woodland obstacle; its root
	# collision uses the same native physical registry as standing trees.
	if terrain in ["forest","road"]:
		for attempt in 180:
			var point:=_point(rng)
			if not _safe(point,STUMP_RADIUS,entry,foe_at,used,30.,axis,terrain): continue
			result.trees.append({"position":point,"species":STUMP,"radius":STUMP_RADIUS})
			used.append(Vector3(point.x,point.y,STUMP_RADIUS))
			break
	for attempt in 90:
		if result.rocks.size()>=5: break
		var point:=_point(rng)
		var radius:=float(rng.randi_range(14,24))
		if not _safe(point,radius,entry,foe_at,used,30.,axis,terrain): continue
		var index:int=result.rocks.size()
		result.rocks.append(Vector3(point.x,point.y,radius))
		used.append(Vector3(point.x,point.y,radius))
		if index<2:
			result.breakables.append({"id":"wild_rubble_%d"%index,"position":point,"index":index})
	# Scattered abandoned supplies are breakable, not an extra chest loot
	# roll. The encounter reward belongs to the single hostile actor.
	var supply_kind:="barrel" if terrain=="forest" else "crate"
	for attempt in 100:
		var point:=_point(rng)
		if not _safe(point,22.,entry,foe_at,used,30.,axis,terrain): continue
		var abandoned:=Layout._prop(supply_kind,rng.randi_range(0,7),point,"wild_"+supply_kind,{})
		abandoned.loot_v2=true
		result.props.append(abandoned)
		break
	return result

static func _point(rng:RandomNumberGenerator)->Vector2:
	return Vector2(rng.randf_range(BOUNDS.position.x+20.,BOUNDS.end.x-20.),
		rng.randf_range(BOUNDS.position.y+20.,BOUNDS.end.y-20.)).snapped(Vector2(2,2))

static func _safe(at:Vector2,radius:float,entry:Vector2,enemy:Vector2,used:Array[Vector3],
		spacing:float,axis:Vector2,terrain:String)->bool:
	if at.distance_to(entry)<radius+65. or at.distance_to(enemy)<radius+65.: return false
	if Geometry2D.get_closest_point_to_segment(at,entry,enemy).distance_to(at)<radius+CLEAR_CORRIDOR: return false
	if terrain=="road" and absf((at-BOUNDS.get_center()).cross(axis))<radius+58.: return false
	for obstacle:Vector3 in used:
		if at.distance_to(Vector2(obstacle.x,obstacle.y))<maxf(radius+obstacle.z+20.,spacing): return false
	return true

static func state()->Dictionary:
	return {"enemies":{},"opened":{},"broken":{},"corpses":{},"prop_hits":{},"loot_taken":{},
		"spawned_props":[],"spawned_enemies":[],"admin_spawn_serial":0,"enemy_spawn_serial":0,
		"discovered_exit":false,"anchor":false,"fire":false,"marks":[],"surveyed":{},"mapped":{},
		"lit_fixtures":{},"loot_rules_v2":true,"rare_chests_v2":false,"legacy_loot_ids":{"wild_crate":true,"wild_barrel":true}}