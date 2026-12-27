extends RefCounted
## Additive private-plan decoration for new expedition floors. Old layout
## geometry/IDs, previously visited saves, and the authored Boss-1 are
## deliberately unchanged. One multi-wick object occupies one fixed light
## slot, with explicitly proportional output and broad but finite reach.
const Layout=preload("res://expedition/layout.gd")
const Art=preload("res://dungeon_prop_art.gd")
const EnemyKind=preload("res://enemy_kind.gd")
const MAX_FIXTURES:=7 # eighth physical slot remains reserved for player camp
const KIND_RADII:={"campfire":360.,"fire_basket":360.,"brazier":200.,"candelabrum_1":110.,"candelabrum_2":154.,"candelabrum_3":200.,"candelabrum_4":234.,"candelabrum_5":268.,"broken_chandelier":252.}
const KIND_POWER:={"campfire":1.65,"fire_basket":1.65,"brazier":1.,"candelabrum_1":1.,"candelabrum_2":2.,"candelabrum_3":3.,"candelabrum_4":4.,"candelabrum_5":5.,"broken_chandelier":5.}
const BURNING_VESSELS:=["brazier","fire_basket"]
const WICKS:=[[Vector3(0.35000,0.00000,73.00000)],[Vector3(0.35000,0.00000,73.00000),Vector3(16.53967,5.18600,58.00000)],[Vector3(0.35000,0.00000,73.00000),Vector3(16.53967,5.18600,58.00000),Vector3(-15.83967,-5.18600,61.00000)],[Vector3(0.35000,0.00000,73.00000),Vector3(16.53967,5.18600,58.00000),Vector3(-12.23604,11.42767,61.00000),Vector3(-3.25363,-16.61366,60.00000)],[Vector3(0.35000,0.00000,73.00000),Vector3(16.53967,5.18600,58.00000),Vector3(-4.83600,16.18967,61.00000),Vector3(-15.83967,-5.18600,60.00000),Vector3(5.53600,-16.18967,60.00000)],[Vector3(0.35000,17.00000,18.00000),Vector3(-16.97051,8.50000,20.50000),Vector3(-16.97051,-8.50000,15.50000),Vector3(0.35000,-17.00000,12.00000),Vector3(17.67051,-8.50000,17.50000)],[Vector3(0.00000,0.00000,35.00000)]]
const CAMP_POSES:=["Sit","SitLute","Sit","Idle","Sit"]

static func has_prop(kind:String)->bool:
	return kind=="brazier" or kind in Art.LIGHT_KINDS

static func _rng(seed:int,depth:int)->RandomNumberGenerator:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(seed,depth,0x6c616d70))
	return rng

static func _sites(plan:Dictionary,rng:RandomNumberGenerator)->Array[Vector2]:
	var result:Array[Vector2]=[]
	var seen:Dictionary={}
	for p:Vector2 in plan.rooms:
		var centre:=p.snapped(Vector2(2,2));result.append(centre);seen[centre]=true
		for i in 48:
			var at:Vector2=(p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(24.,212.)).snapped(Vector2(2,2))
			if not seen.has(at):result.append(at);seen[at]=true
	return result

static func _space_score(at:Vector2,plan:Dictionary)->float:
	var score:=at.distance_to(plan.camp)
	for lamp:Dictionary in plan.fixtures:
		score=minf(score,at.distance_to(lamp.position))
	# Favor a broad distribution of light, not a row of near-identical spots.
	return score

static func _ordered_sites(plan:Dictionary,sites:Array[Vector2])->Array[Vector2]:
	var copy:=sites.duplicate()
	# Fixtures cannot change during this sort. Use the same exact score
	# and comparator (including ties), computed once for each site.
	var scores:Dictionary={}
	for at:Vector2 in copy:
		if not scores.has(at):scores[at]=_space_score(at,plan)
	copy.sort_custom(func(a,b):return scores[a]>scores[b])
	return copy

static func _camp_fit(plan:Dictionary,at:Vector2,grid:AStarGrid2D)->bool:
	if Layout.reserved_entry_room(plan,at,82.+EnemyKind.clearance("bandit")):return false
	if not Layout._clear(at,30.,plan.walls,plan.rocks,plan) or Layout._special_reserved(plan,at,40.):return false
	for p:Vector2 in [plan.camp,plan.entry,plan.exit]+plan.doorways:
		if at.distance_to(p)<105.:return false
	for f:Dictionary in plan.fixtures:
		if at.distance_to(f.position)<150.:return false
	for prop:Dictionary in plan.props:
		if Layout._box_gap(Layout.prop_bounds(prop),at)<42.:return false
	return Layout._route_reaches(grid,Vector2i(((Vector2(plan.entry)-grid.offset)/grid.cell_size).round()),at)

static func _add_camp(plan:Dictionary,sites:Array[Vector2],index:int)->bool:
	var grid:=Layout.route_grid(plan)
	for at:Vector2 in _ordered_sites(plan,sites):
		if not _camp_fit(plan,at,grid):continue
		plan.fixtures.append({"id":"bandit_camp_%d"%index,"kind":"campfire","wall":-1,"sill":at,"position":at,"radius":KIND_RADII.campfire,"power":KIND_POWER.campfire,"cooking":index==0,"prelit":true})
		return true
	return false

static func _add_lamp(plan:Dictionary,kind:String,sites:Array[Vector2],rng:RandomNumberGenerator)->bool:
	if plan.props.size()>=Art.MAX_PROPS:return false
	var id:="furnace_%02d_%s"%[plan.fixtures.size(),kind]
	var heading:=rng.randi_range(0,7)
	# Geometry stays fixed except for the tested lamp rectangle. Reuse
	# the exact three candidate-independent route grids; undo only newly
	# blocked cells when a lamp cannot preserve all required paths.
	var grid:AStarGrid2D;var occupied_grid:AStarGrid2D;var player_grid:AStarGrid2D
	for at:Vector2 in _ordered_sites(plan,sites):
		if _space_score(at,plan)<82.:continue
		var candidate:=Layout._prop(kind,heading,at,"prop_"+id,{},true)
		if kind=="brazier":candidate.max_hits=2
		if not Layout._prop_clear(plan,candidate):continue
		candidate.fixture_id=id
		candidate.interaction_position=at
		if grid==null:
			grid=Layout.route_grid(plan)
			var occupied:=plan.duplicate()
			occupied.rocks=plan.rocks.duplicate()
			for foe:Dictionary in plan.enemies:occupied.rocks.append(Vector3(foe.position.x,foe.position.y,EnemyKind.clearance(foe.sprite)))
			occupied_grid=Layout.route_grid(occupied)
			player_grid=Layout.player_route_grid(plan)
		plan.props.append(candidate)
		var box:=Layout.prop_bounds(candidate)
		var changed:=Layout._mark_prop(grid,box,Layout.ROUTE_RADIUS)
		var blocked:=Layout._mark_prop(occupied_grid,box,Layout.ROUTE_RADIUS)
		var player_changed:=Layout._mark_prop(player_grid,box,11.)
		if Layout._prop_routes_ok(plan,grid,occupied_grid) and Layout._player_prop_routes_ok(plan,player_grid):
			plan.fixtures.append({"id":id,"kind":kind,"wall":-1,"sill":at,"position":at,"heading":heading,"prop_id":candidate.id,"radius":KIND_RADII[kind],"power":KIND_POWER[kind]})
			return true
		plan.props.pop_back()
		Layout._undo_prop(grid,changed);Layout._undo_prop(occupied_grid,blocked);Layout._undo_prop(player_grid,player_changed)
	return false

static func _camp_actor_sites(plan:Dictionary,center:Vector2,used:Array[Vector2],grid:AStarGrid2D,rng:RandomNumberGenerator)->Vector2:
	for attempt in 96:
		var theta:=rng.randf()*TAU
		var at:Vector2=(center+Vector2.from_angle(theta)*rng.randf_range(47.,82.)).snapped(Vector2(2,2))
		if Layout.reserved_entry_room(plan,at,EnemyKind.clearance("bandit")):continue
		if used.any(func(other):return at.distance_to(other)<48.):continue
		if not Layout._clear(at,24.,plan.walls,plan.rocks,plan) or Layout._special_reserved(plan,at,24.):continue
		if plan.props.any(func(prop):return Layout._box_gap(Layout.prop_bounds(prop),at)<24.):continue
		if not Layout._route_reaches(grid,Vector2i(((Vector2(plan.entry)-grid.offset)/grid.cell_size).round()),at):continue
		return at
	return Vector2.INF

static func _group_bandits(plan:Dictionary,rng:RandomNumberGenerator)->void:
	var camps:Array=plan.fixtures.filter(func(lamp):return lamp.kind=="campfire")
	if camps.is_empty():return
	var foes:Array=plan.enemies.filter(func(e):return e.sprite=="bandit")
	if foes.is_empty():return
	var grid:=Layout.route_grid(plan)
	# Validate one relocation at a time: an awkward corner by one hearth
	# cannot undo the whole band's valid gathering. Preserve all IDs.
	var assigned:=0
	var tried:Dictionary={}
	for i in foes.size():
		var foe:Dictionary=foes[i]
		var old:Vector2=foe.position
		var used:Array[Vector2]=[]
		for other:Dictionary in plan.enemies:
			if other.id!=foe.id:used.append(other.position)
		for attempt in 12:
			var fire:Dictionary=camps[(i+floori(float(attempt)/6.))%camps.size()]
			var at:=_camp_actor_sites(plan,fire.position,used,grid,rng)
			if not at.is_finite():continue
			foe.position=at
			var occupied:=plan.duplicate()
			occupied.rocks=plan.rocks.duplicate()
			for e:Dictionary in plan.enemies:occupied.rocks.append(Vector3(e.position.x,e.position.y,EnemyKind.clearance(e.sprite)))
			if not Layout._prop_routes_ok(plan,grid,Layout.route_grid(occupied)):
				foe.position=old
				used.append(at)
				continue
			foe.camp_site=fire.position
			foe.camp_id=fire.id
			foe.camp_pose="SitLute" if assigned==0 else CAMP_POSES[(i+int(posmod(hash(foe.id),CAMP_POSES.size())))%CAMP_POSES.size()]
			foe.camp_torchbearer=not tried.has(fire.id)
			tried[fire.id]=true
			assigned+=1
			break

static func apply(plan:Dictionary,state:Dictionary,seed:int,depth:int)->void:
	if not state.get("dungeon_lights_camps_v1",false) or not plan.get("nine_floor_v1",false) or not plan.get("irregular_v1",false) or depth>=Layout.PROCEDURAL_FLOOR_COUNT:return
	if plan.get("dungeon_lights_camps_v1",false):return
	var rng:=_rng(seed,depth)
	# Existing legacy lights only influence the accepted layout, not this
	# new decoration's deterministic placements. Remove obsolete fixture
	# props before placement; keep all old nonfixture objects and enemies.
	var fallback:Array=plan.fixtures.duplicate(true)
	plan.fixtures=[]
	plan.props=plan.props.filter(func(p):return not p.has("fixture_id"))
	var sites:=_sites(plan,rng)
	var limit:=7 if depth<3 else (4 if depth<6 else 2)
	if depth<3:
		for i in 2:_add_camp(plan,sites,i)
		# Two architecturally different candle groups and broad warm cage;
		# counts cycle through one to five across seeds (stronger lamps
		# supplement rather than replace the lower-output candle variants).
		var high:=4+rng.randi_range(0,1)
		var low:=1+rng.randi_range(0,2)
		for kind:String in ["fire_basket","candelabrum_%d"%high,"broken_chandelier","candelabrum_%d"%low,"brazier"]:
			if plan.fixtures.size()<limit:_add_lamp(plan,kind,sites,rng)
	else:
		var kinds:=["brazier","broken_chandelier","candelabrum_%d"%rng.randi_range(1,3)] if depth<6 else ["candelabrum_1"]
		for kind:String in kinds:
			if plan.fixtures.size()<limit:_add_lamp(plan,kind,sites,rng)
	# Safe existing wall and rock lights make a dependable fallback. Never
	# silently overflow; skip positions overlapping the new furnishing.
	for lamp:Dictionary in fallback:
		if plan.fixtures.size()>=limit:break
		if lamp.kind=="brazier":continue
		if plan.fixtures.any(func(old):return lamp.position.distance_to(old.position)<80.):continue
		if plan.props.any(func(prop):return Layout._box_gap(Layout.prop_bounds(prop),lamp.position)<20.):continue
		plan.fixtures.append(lamp)
	if depth<3:_group_bandits(plan,rng)
	plan.dungeon_lights_camps_v1=true
	initialize_prelit(plan,state)

static func initialize_prelit(plan:Dictionary,state:Dictionary)->void:
	if not plan.get("dungeon_lights_camps_v1",false):return
	# Initialize prelit camp fixtures only when actually first encountered;
	# destroying a fixture cannot cause it to reappear on floor reload.
	var lit:Dictionary=state.get_or_add("lit_fixtures",{})
	if not state.get("bandit_fires_initialized",false):
		for lamp:Dictionary in plan.fixtures:
			if lamp.get("prelit",false):lit[lamp.id]=true
		state.bandit_fires_initialized=true

# Wicks and fixture lights use the same local coordinates, heading and .70
# ground projection as the baked meshes. Exposed pixels stay registered in
# all eight views; lighting uses the centroid as one aggregate emitter.
static func wicks(fixture:Dictionary)->Array[Vector3]:
	var id:=Art.LIGHT_KINDS.find(fixture.kind)
	var result:Array[Vector3]=[]
	if id<0:return result
	var angle:=float(fixture.get("heading",0))*PI/4.
	for local:Vector3 in WICKS[id]:
		var rot:=Vector2(local.x,local.y).rotated(angle)
		var at:Vector2=fixture.sill+Vector2(rot.x,rot.y*.70)
		result.append(Vector3(at.x,at.y,local.z))
	return result

static func centroid(fixture:Dictionary)->Vector3:
	var values:=wicks(fixture)
	if values.is_empty():return Vector3(fixture.sill.x,fixture.sill.y,0.)
	var result:=Vector3.ZERO
	for v:Vector3 in values:result+=v
	return result/float(values.size())
