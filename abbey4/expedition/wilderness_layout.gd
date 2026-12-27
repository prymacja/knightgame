extends RefCounted

const Layout=preload("res://expedition/layout.gd")
const Wildlife=preload("res://expedition/wildlife_pool.gd")
const Scenery=preload("res://expedition/wilderness_props.gd")
const Hives=preload("res://expedition/wilderness_hives.gd")
const Geometry=preload("res://expedition/wilderness_bounds.gd")
const BOUNDS:=Geometry.LEGACY # persisted legacy footprint
const WIDE_BOUNDS:=Geometry.WIDE # approximately double ground area, same center
const CLEAR_MIDDLE_SIZE:=Geometry.CLEAR_MIDDLE_SIZE

static func bounds_for(encounter:Dictionary)->Rect2:
	return WIDE_BOUNDS if encounter.get("wide_arena_v7",false) else BOUNDS

static func clear_middle(bounds:Rect2)->Rect2:
	return Rect2(bounds.get_center()-CLEAR_MIDDLE_SIZE*.5,CLEAR_MIDDLE_SIZE) if bounds==WIDE_BOUNDS else Rect2()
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
	var bounds:=bounds_for(encounter)
	var center:=bounds.get_center()
	var reach:=minf((bounds.size.x*.5-95.)/maxf(.001,absf(axis.x)),(bounds.size.y*.5-95.)/maxf(.001,absf(axis.y)))
	var entry:Vector2=(center-axis*minf(300. if bounds==WIDE_BOUNDS else 220.,reach)).snapped(Vector2(2,2))
	var foe_at:Vector2=(center+axis*110.).snapped(Vector2(2,2))
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var kind:String="bandit" if terrain=="road" else ("wild beast" if terrain=="forest" else "cultist")
	var sprite:String="bandit" if terrain=="road" and encounter.get("bandit_pool_v1",false) else ("cantor" if terrain=="plains" and rng.randf()<.6 else "penitent")
	var result:Dictionary={"seed":seed_value,"terrain":terrain,"axis":axis,"bounds":bounds,
		"entry":entry,"exit":entry,"camp":Vector2(-9000,-9000),"rooms":[entry,center,foe_at],
		"walls":[],"arches":[],"gates":[],"fixtures":[],"containers":[],"light_openings":[],
		"doorways":[],"rocks":[],"breakables":[],"props":[],"trees":[],"environment":-1,
		"theme":"Wilderness","enemies":[{"id":"foe_wilderness_%d"%seed_value,"position":foe_at,
			"kind":kind,"sprite":sprite}]}
	if sprite=="bandit":
		result.enemies[0].bandit_seed=hash(Vector2i(seed_value,0x626e64))
		result.enemies[0].bandit_depth=0
	var reserved:Array=[]
	if encounter.get("wildlife_pool_v2",false) or encounter.get("regional_encounter_v5",false):
		var serpent_groups:bool=encounter.get("serpent_groups_v9",false)
		var roster:=Wildlife.generate_regional(seed_value,terrain,str(encounter.get("regional_theme","")),bool(encounter.get("wildlife_coats_v3",false)),serpent_groups,bool(encounter.get("tranes_v11",false))) if encounter.get("regional_encounter_v5",false) else Wildlife.generate(seed_value,terrain,str(encounter.get("difficulty","")),bool(encounter.get("wildlife_coats_v3",false)),"",Wildlife.SNAKES,serpent_groups)
		result.encounter_difficulty=roster.difficulty
		result.encounter_theme=roster.theme
		result.enemies=Wildlife.place(roster,foe_at,axis,seed_value)
		reserved=result.enemies.duplicate()
	if encounter.get("ambient_wildlife_v8",false):
		# New wide arenas have a known unobstructed center. Old narrow
		# plans without this opt-in never acquire incidental animals.
		var ambient:=Wildlife.place_incidental(seed_value,terrain,result.enemies,entry,clear_middle(bounds),bool(encounter.get("ambient_crows_v10",false)))
		if not ambient.is_empty():
			result.enemies.append_array(ambient)
			# The broad center was already excluded from obstacle placement.
			# Do not reserve additional approach corridors and thus reroll
			# the original regional scenery for otherwise identical seeds.
			var marks:=Wildlife.ambush_marks(seed_value,ambient)
			if not marks.is_empty():result.ambush_marks=marks
	if encounter.get("regional_props_v6",false):
		_regional_obstacles(result,seed_value,terrain,axis,entry,foe_at,reserved,bounds)
		if encounter.get("outdoor_hives_v1",false):result.hives=Hives.generate(result,seed_value)
		return result
	# Keep a navigable direct strip from the retreat point to each foe.
	# Every obstacle is still a real obstacle off that strip.
	var used:Array[Vector3]=[]
	var target:=18 if terrain=="forest" else (10 if terrain=="road" else 4)
	for attempt in 420:
		if result.trees.size()>=target: break
		var point:=_point(rng,bounds)
		var species:=rng.randi_range(0,TREE_RADII.size()-1)
		var radius:float=TREE_RADII[species]
		if not _safe(point,radius,entry,foe_at,used,64.,axis,terrain,reserved,bounds): continue
		result.trees.append({"position":point,"species":species,"radius":radius})
		used.append(Vector3(point.x,point.y,radius))
	# A cut trunk supplies a distinctly low woodland obstacle; its root
	# collision uses the same native physical registry as standing trees.
	if terrain in ["forest","road"]:
		for attempt in 180:
			var point:=_point(rng,bounds)
			if not _safe(point,STUMP_RADIUS,entry,foe_at,used,30.,axis,terrain,reserved,bounds): continue
			result.trees.append({"position":point,"species":STUMP,"radius":STUMP_RADIUS})
			used.append(Vector3(point.x,point.y,STUMP_RADIUS))
			break
	for attempt in 90:
		if result.rocks.size()>=5: break
		var point:=_point(rng,bounds)
		var radius:=float(rng.randi_range(14,24))
		if not _safe(point,radius,entry,foe_at,used,30.,axis,terrain,reserved,bounds): continue
		var index:int=result.rocks.size()
		result.rocks.append(Vector3(point.x,point.y,radius))
		used.append(Vector3(point.x,point.y,radius))
		if index<2:
			result.breakables.append({"id":"wild_rubble_%d"%index,"position":point,"index":index})
	# Scattered abandoned supplies are breakable, not an extra chest loot
	# roll. Each hostile actor retains their ordinary independent loot.
	var supply_kind:="barrel" if terrain=="forest" else "crate"
	for attempt in 100:
		var point:=_point(rng,bounds)
		if not _safe(point,22.,entry,foe_at,used,30.,axis,terrain,reserved,bounds): continue
		var abandoned:=Layout._prop(supply_kind,rng.randi_range(0,7),point,"wild_"+supply_kind,{})
		abandoned.loot_v2=true
		result.props.append(abandoned)
		if encounter.get("outdoor_props_v3",false):used.append(Vector3(point.x,point.y,22.))
		break
	if encounter.get("outdoor_props_v3",false):
		result.scenery=_scenery(seed_value,terrain,axis,entry,foe_at,used,reserved,encounter.get("outdoor_props_v4",false),null,bounds)
	if encounter.get("outdoor_hives_v1",false):result.hives=Hives.generate(result,seed_value)
	return result

# New scenes have a separate count stream from positions and variants.
# Furniture is not in this allowlist; only trade cargo and natural scenery.
static func regional_obstacle_roll(seed_value:int,terrain:String)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(seed_value,0x72656770))
	var families:Array=[]
	var trees:=0;var rocks:=0;var cut_stump:=false;var supply:=false
	match terrain:
		"road":
			trees=rng.randi_range(2,5);rocks=rng.randi_range(2,4)
			cut_stump=rng.randf()<.03;supply=rng.randf()<.65
			if rng.randf()<.74:
				families.append("wagon")
				if rng.randf()<.15:families.append("wagon")
			if rng.randf()<.50:families.append("grain")
			if rng.randf()<.05:families.append("fallen")
			if rng.randf()<.03:families.append("stump")
			if rng.randf()<.45:families.append("boulder")
		"forest":
			# Twenty owner slots are reserved for trees, including cut stump.
			trees=rng.randi_range(15,19);rocks=rng.randi_range(3,5)
			cut_stump=rng.randf()<.65
			for i in rng.randi_range(1,3):families.append("fallen")
			for i in rng.randi_range(1,2):families.append("stump")
			if rng.randf()<.45:families.append("boulder")
		_:
			trees=rng.randi_range(2,5);rocks=rng.randi_range(4,6)
			cut_stump=rng.randf()<.06;supply=rng.randf()<.08
			if rng.randf()<.03:families.append("wagon")
			if rng.randf()<.05:families.append("grain")
			if rng.randf()<.15:families.append("fallen")
			if rng.randf()<.12:families.append("stump")
			families.append("boulder")
			if rng.randf()<.65:families.append("boulder")
	return {"trees":trees,"rocks":rocks,"cut_stump":cut_stump,"supply":supply,"families":families}

static func _regional_obstacles(result:Dictionary,seed_value:int,terrain:String,axis:Vector2,entry:Vector2,foe_at:Vector2,reserved:Array,bounds:Rect2)->void:
	var roll:=regional_obstacle_roll(seed_value,terrain)
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(seed_value,0x72656771))
	var used:Array[Vector3]=[]
	for attempt in 420:
		if result.trees.size()>=int(roll.trees):break
		var point:=_point(rng,bounds)
		var species:=rng.randi_range(0,TREE_RADII.size()-1)
		var radius:float=TREE_RADII[species]
		if not _safe(point,radius,entry,foe_at,used,64.,axis,terrain,reserved,bounds):continue
		result.trees.append({"position":point,"species":species,"radius":radius})
		used.append(Vector3(point.x,point.y,radius))
	if roll.cut_stump:
		for attempt in 180:
			var point:=_point(rng,bounds)
			if not _safe(point,STUMP_RADIUS,entry,foe_at,used,30.,axis,terrain,reserved,bounds):continue
			result.trees.append({"position":point,"species":STUMP,"radius":STUMP_RADIUS})
			used.append(Vector3(point.x,point.y,STUMP_RADIUS))
			break
	# Place the substantial regional silhouettes before the small rocks and
	# cargo, so a rolled wagon is not crowded out by minor boulders.
	result.scenery=_scenery(seed_value,terrain,axis,entry,foe_at,used,reserved,true,roll.families,bounds)
	for attempt in 120:
		if result.rocks.size()>=int(roll.rocks):break
		var point:=_point(rng,bounds)
		var radius:=float(rng.randi_range(14,24))
		if not _safe(point,radius,entry,foe_at,used,30.,axis,terrain,reserved,bounds):continue
		var index:int=result.rocks.size()
		result.rocks.append(Vector3(point.x,point.y,radius))
		used.append(Vector3(point.x,point.y,radius))
		if index<2:result.breakables.append({"id":"wild_rubble_%d"%index,"position":point,"index":index})
	if roll.supply:
		var supply_kind:="crate" if rng.randf()<.65 else "barrel"
		for attempt in 100:
			var point:=_point(rng,bounds)
			if not _safe(point,22.,entry,foe_at,used,30.,axis,terrain,reserved,bounds):continue
			var cargo:=Layout._prop(supply_kind,rng.randi_range(0,7),point,"wild_"+supply_kind,{})
			cargo.loot_v2=true
			result.props.append(cargo)
			break

static func _wagon_variant(rng:RandomNumberGenerator,options:Array)->String:
	const WEIGHTS:={"wagon":35,"wagon_ruined":30,"wagon_hay":20,"wagon_grain":15}
	var total:=0
	for id:String in options:total+=int(WEIGHTS.get(id,1))
	var draw:=rng.randi_range(1,total)
	for id:String in options:
		draw-=int(WEIGHTS.get(id,1))
		if draw<=0:return id
	return options.back()

# Seed-independent of existing tree/rock/supply streams: only new
# encounter versions receive these extra static scenery records.
static func _scenery(seed_value:int,terrain:String,axis:Vector2,entry:Vector2,foe_at:Vector2,used:Array[Vector3],reserved:Array,loaded:bool=false,regional_families:Variant=null,bounds:Rect2=BOUNDS)->Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(seed_value,0x70726f70))
	var families:Array=[]
	match terrain:
		"forest":
			families=["fallen","stump","boulder"]
			if rng.randf()<.70:families.push_front("fallen")
			if rng.randf()<.45:families.append("stump")
			if rng.randf()<.11:families.push_front("wagon")
		"road":
			families=["wagon","fallen","boulder","stump"]
			if rng.randf()<.25:families.append("boulder")
		_: # Open grassland: rocks dominate, occasional fallen wood/cart.
			families=["boulder","boulder","stump"]
			if rng.randf()<.50:families.push_front("fallen")
			if rng.randf()<.35:families.push_front("wagon")
	# Version 4 adds trade cargo without rerolling old active arenas.
	if loaded:
		var grain_chance:=.85 if terrain=="road" else (.30 if terrain=="plains" else .10)
		if rng.randf()<grain_chance:
			# Grain piles fit even where a long cart cannot. Prioritize road cargo.
			families.insert(1,"grain")
	if regional_families!=null:families=regional_families
	var out:Array=[]
	var already:Dictionary={}
	for family:String in families:
		if out.size()>=Scenery.MAX_SCENERY:break
		var candidates:Array=Scenery.names(family)
		if family=="wagon" and not loaded:candidates=candidates.filter(func(id):return id in ["wagon","wagon_ruined"])
		var options:Array=candidates.filter(func(id):return not already.has(id))
		if options.is_empty():options=candidates
		if options.is_empty():continue
		var id:String=_wagon_variant(rng,options) if regional_families!=null and family=="wagon" else options[rng.randi_range(0,options.size()-1)]
		var asset:=Scenery.meta(id)
		var cover:float=asset.radius
		var heading:=rng.randi_range(0,int(asset.directions)-1)
		var best:=Vector2.INF
		var rank:=INF
		var count:=0
		# Favor visible peripheral scenery near the encounter center, but
		# leave every seeded foe and the horse-width path to retreat clear.
		for attempt in 420:
			var point:=_point(rng,bounds)
			if not bounds.grow(-cover-16.).has_point(point) or not _safe(point,cover,entry,foe_at,used,30.,axis,terrain,reserved,bounds):continue
			var focus:=bounds.get_center()
			if regional_families!=null and family=="grain":
				for candidate:Dictionary in out:
					if candidate.kind=="wagon_grain":focus=candidate.position;break
			var score:=point.distance_squared_to(focus)
			if score<rank:best=point;rank=score
			count+=1
			if count>=10:break
		if not best.is_finite():continue
		out.append({"kind":id,"heading":heading,"position":best,"id":"wild_scene_%d"%out.size()})
		already[id]=true
		used.append(Vector3(best.x,best.y,cover))
	return out

static func _point(rng:RandomNumberGenerator,bounds:Rect2=BOUNDS)->Vector2:
	return Vector2(rng.randf_range(bounds.position.x+20.,bounds.end.x-20.),
		rng.randf_range(bounds.position.y+20.,bounds.end.y-20.)).snapped(Vector2(2,2))

static func _safe(at:Vector2,radius:float,entry:Vector2,enemy:Vector2,used:Array[Vector3],
		spacing:float,axis:Vector2,terrain:String,reserved:Array=[],bounds:Rect2=BOUNDS)->bool:
	# Reserve a horse-width perimeter around a broad unobstructed center.
	if bounds==WIDE_BOUNDS and clear_middle(bounds).grow(radius+20.).has_point(at):return false
	if at.distance_to(entry)<radius+65. or at.distance_to(enemy)<radius+65.: return false
	if Geometry2D.get_closest_point_to_segment(at,entry,enemy).distance_to(at)<radius+CLEAR_CORRIDOR: return false
	for foe:Dictionary in reserved:
		var clearance:=Wildlife.radius(foe.sprite)
		if at.distance_to(foe.position)<radius+clearance+32.:return false
		if Geometry2D.get_closest_point_to_segment(at,entry,foe.position).distance_to(at)<radius+CLEAR_CORRIDOR:return false
	if terrain=="road" and absf((at-bounds.get_center()).cross(axis))<radius+58.: return false
	for obstacle:Vector3 in used:
		if at.distance_to(Vector2(obstacle.x,obstacle.y))<maxf(radius+obstacle.z+20.,spacing): return false
	return true

static func state()->Dictionary:
	return {"enemies":{},"opened":{},"broken":{},"corpses":{},"prop_hits":{},"loot_taken":{},"hive_smoke":{},
		"spawned_props":[],"spawned_enemies":[],"admin_spawn_serial":0,"enemy_spawn_serial":0,
		"discovered_exit":false,"anchor":false,"fire":false,"marks":[],"surveyed":{},"mapped":{},
		"lit_fixtures":{},"loot_rules_v2":true,"rare_chests_v2":false,"legacy_loot_ids":{"wild_crate":true,"wild_barrel":true}}