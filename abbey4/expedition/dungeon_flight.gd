extends RefCounted
## Indoor escape routes share the authoritative body-radius navigation grid.
## The temporary pursuer exclusion is restored before returning to the host;
## other AI/follower queries never see the modified cells.
const Kind=preload("res://enemy_kind.gd")
const Tactics=preload("res://enemy_tactics.gd")
const PLAN_SECONDS:=.42
const CORNER_PLANS:=3
const FEAR_DISTANCE:=230.
const MERCY_DISTANCE:=128.
const DISCOVER_LIGHT:=.075

static func wary(d)->bool:
	return Kind.family(d.creature) in ["wolf","giant_rat"]

static func human(d)->bool:
	return d.creature=="bandit" and not bool(d.bandit_data.get("look",{}).get("cynocephalus",false))

static func mercy_roll(d)->bool:
	return posmod(hash(Vector2i(int(d.bandit_data.get("seed",d.tactic_seed)),0x4d657263)),2)==0

static func can_beg(game,d)->bool:
	return human(d) and not d.flight_mercy_offered and d.pos.distance_to(game.player)<=MERCY_DISTANCE and game._clear_path(d.pos,game.player)

static func _grid(game,d)->AStarGrid2D:
	var radius:=ceili(d.radius)
	if not game.grids.has(radius):game.grids[radius]=game._navigation_grid(radius)
	return game.grids[radius]

# The nearest physically reachable centre to the entry may be farther in
# than the player's initial point (a large animal has a larger footprint).
# Keep one target for the actual stairs, never choose a nearby arbitrary
# retreat point and mistake it for a successful escape.
static func gate_cell(game,d,grid:AStarGrid2D)->Vector2i:
	return game._cell(game.plan.entry,grid)

static func _route(game,d,ignore_player:bool)->PackedVector2Array:
	var grid:=_grid(game,d)
	var goal:=gate_cell(game,d,grid)
	var start:Vector2i=game._cell(d.pos,grid)
	if not grid.is_in_boundsv(start) or not grid.is_in_boundsv(goal) or grid.is_point_solid(start) or grid.is_point_solid(goal):return PackedVector2Array()
	var blocked:Array[Vector2i]=[]
	if not ignore_player and game.player.distance_to(d.pos)<850.:
		var avoid:float=d.radius+32.
		var hero:Vector2=game.player
		var cell:=Vector2i(((hero-grid.offset)/grid.cell_size).round())
		var span:=ceili(avoid/8.)+1
		var radial:Vector2=d.pos-hero
		for y in range(cell.y-span,cell.y+span+1):
			for x in range(cell.x-span,cell.x+span+1):
				var i:=Vector2i(x,y)
				if i==start or not grid.is_in_boundsv(i) or grid.is_point_solid(i):continue
				var offset:Vector2=grid.get_point_position(i)-hero
				if offset.length_squared()>=avoid*avoid:continue
				# An actor already within the exclusion may move outwards, not
				# become imprisoned by the very obstacle it is trying to avoid.
				if radial.length()<avoid and offset.dot(radial.normalized())>=radial.length()-4.:continue
				grid.set_point_solid(i,true);blocked.append(i)
	var path:=PackedVector2Array()
	if not grid.is_point_solid(goal):
		# A complete path is essential. A partial route into a dead end
		# must never qualify as reaching the gate.
		path=grid.get_point_path(start,goal,false)
	for i:Vector2i in blocked:grid.set_point_solid(i,false)
	if path.is_empty() or path[-1].distance_to(grid.get_point_position(goal))>.1:return PackedVector2Array()
	if not game._clear_path(d.pos,path[0],maxf(0.,d.radius-1.)):return PackedVector2Array()
	return path

static func gate_reached(game,d)->bool:
	var grid:=_grid(game,d)
	var goal:=gate_cell(game,d,grid)
	if not grid.is_in_boundsv(goal) or grid.is_point_solid(goal):return false
	var at:=grid.get_point_position(goal)
	return d.pos.distance_to(at)<=12. and game._clear_path(d.pos,at,maxf(0.,d.radius-1.))

static func _safe_segment(game,d,goal:Vector2)->bool:
	if not game._clear_path(d.pos,goal,maxf(0.,d.radius-1.)):return false
	if d.flight_state=="spared":return true
	var local:Vector2=Geometry2D.get_closest_point_to_segment(game.player,d.pos,goal)
	var avoid:float=d.radius+29.
	# Let a close actor retreat outward immediately.
	if d.pos.distance_to(game.player)<avoid: return local.distance_to(game.player)+.2>=d.pos.distance_to(game.player) and goal.distance_to(game.player)>d.pos.distance_to(game.player)
	return local.distance_to(game.player)>=avoid-3.

static func plan(game,d)->bool:
	var path:=_route(game,d,d.flight_state=="spared")
	d.flight_path=path
	d.flight_index=0
	d.flight_wait=PLAN_SECONDS+.12*float(posmod(d.tactic_seed,101))/100.
	return not path.is_empty()

static func route_direction(game,d)->Vector2:
	while d.flight_index<d.flight_path.size() and d.pos.distance_to(d.flight_path[d.flight_index])<7.:
		d.flight_index+=1
	if d.flight_index>=d.flight_path.size():return Vector2.ZERO
	var goal:Vector2=d.flight_path[d.flight_index]
	if not _safe_segment(game,d,goal):return Vector2.ZERO
	# Avoid repeated nav probes over the whole floor: choose only a few
	# adjacent route cells ahead. Never cut across a corner or the pursuer.
	for i in range(d.flight_index+1,mini(d.flight_index+9,d.flight_path.size())):
		if not _safe_segment(game,d,d.flight_path[i]):break
		goal=d.flight_path[i]
	return d.pos.direction_to(goal)

static func clear_route(d)->void:
	d.flight_path=PackedVector2Array()
	d.flight_index=0
	d.flight_wait=0.
	d.flight_last=Vector2.INF
	d.flight_failures=0

static func movement_speed(game,d)->float:
	var bandit:bool=d.creature=="bandit"
	if d.flight_state=="spared":return 86.4*float(game.settings.enemy_speed)
	return (86.4*1.35 if bandit else 1.22*float(Kind.profile(d.creature).get("speed",52.)))*float(game.settings.enemy_speed)

static func world_light(game,d)->bool:
	# Player-light intensity matches the same stable physical visibility
	# estimate already used by the light-avoiding leaper.
	return Tactics.player_light_at(game,d.pos)>=DISCOVER_LIGHT

static func should_retire(d)->bool:
	return d.flight_cornered and d.flight_state in ["panic","dark","spared"] and d.mode not in ["beg","helpless"]

static var eye_points:Dictionary={}
static func eye_centres(game,d)->PackedVector2Array:
	var points:=PackedVector2Array()
	if not wary(d) or d.hp<=0. or d.pos.distance_to(game.player)>390. or not game._clear_path(d.pos,game.player):return points
	var pose:Dictionary=game.painting.enemy_shadow_pose(d)
	if pose.is_empty():return points
	var facing:=Vector2.from_angle(float(pose.heading)*TAU/8.)
	if facing.dot(d.pos.direction_to(game.player))<.70:return points
	if eye_points.is_empty():
		var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://art/dungeon_eye_points.json"))
		if parsed is Dictionary:eye_points=parsed
	var family:=Kind.family(d.creature)
	var index:=int(pose.frame)*8+int(pose.heading)
	var records:Array=eye_points.get(family,[])
	if index<0 or index>=records.size():return points
	var atlas:Resource=game.painting._creature_atlas(d.creature)
	if atlas==null:return points
	var pivot:Vector2=atlas.get_meta("anchors")[index]
	var origin:Vector2=d.pos.snapped(Vector2(2,2))-pivot*2.
	var row:Array=records[index]
	for i in range(0,row.size(),2):
		points.append(origin+Vector2(float(row[i])*2.+1.,float(row[i+1])*2.+1.))
	return points

# First-visit, additive wildlife stream. Persist the actual positions and
# species once; changing the underlying procedural plan cannot reroll an
# existing run. No RNG calls in the normal bandit/loot/layout streams.
static func populate(plan:Dictionary,seed_value:int,depth:int)->Array[Dictionary]:
	var sources:Array[Dictionary]=[]
	if depth<0 or depth>=3:return sources
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector4i(seed_value,depth,0x77696c64,0x6661756e))
	var roll:=rng.randf()
	if roll>=.20:return sources
	var family:="wolf" if roll<.025 else "giant_rat"
	var count:=1 if family=="wolf" else rng.randi_range(1,2)
	var rooms:Array=plan.rooms.filter(func(p):return Vector2(p).distance_to(plan.entry)>160.)
	if rooms.is_empty():return sources
	var Layout=load("res://expedition/layout.gd")
	var radius:float=Kind.clearance(family)
	var grid:AStarGrid2D=Layout.route_grid(plan,Vector2.INF,radius)
	var start:Vector2i=Layout.nearest_cell(plan.entry,grid)
	var player_grid:AStarGrid2D=Layout.player_route_grid(plan)
	var player_start:Vector2i=Layout.nearest_cell(plan.entry,player_grid)
	var occupied:Dictionary=plan.duplicate()
	occupied.rocks=plan.rocks.duplicate()
	for foe:Dictionary in plan.enemies:
		occupied.rocks.append(Vector3(foe.position.x,foe.position.y,Kind.clearance(foe.sprite)))
	for serial in count:
		for attempt in 96:
			var room:Vector2=rooms[rng.randi_range(0,rooms.size()-1)]
			var p:Vector2=(room+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(38.,210.)).snapped(Vector2(2,2))
			if Layout.reserved_entry_room(plan,p,radius):continue
			if p.distance_to(plan.entry)<215. or p.distance_to(plan.exit)<94. or p.distance_to(plan.camp)<110.:continue
			if plan.doorways.any(func(q):return p.distance_to(q)<82.):continue
			if not Layout._clear(p,radius+12.,plan.walls,occupied.rocks,plan) or Layout._special_reserved(plan,p,radius+12.):continue
			if plan.props.any(func(prop):return Layout._box_gap(Layout.prop_bounds(prop),p)<radius+15.):continue
			if plan.fixtures.any(func(fixture):return p.distance_to(fixture.position)<90. or p.distance_to(fixture.sill)<60.):continue
			if plan.enemies.any(func(foe):return p.distance_to(foe.position)<76.) or sources.any(func(foe):return p.distance_to(foe.position)<45.):continue
			if not Layout._player_reaches(grid,start,p) or not Layout._player_reaches(player_grid,player_start,p):continue
			occupied.rocks.append(Vector3(p.x,p.y,radius))
			var with_bodies:AStarGrid2D=Layout.player_route_grid(occupied)
			if not Layout._player_reaches(with_bodies,Layout.nearest_cell(plan.entry,with_bodies),plan.exit) or not Layout._player_reaches(with_bodies,Layout.nearest_cell(plan.entry,with_bodies),plan.camp):
				occupied.rocks.pop_back()
				continue
			var sprite:=family
			if family=="giant_rat":
				var coat:=rng.randf()
				sprite="giant_rat_white" if coat<.04 else "giant_rat_black" if coat<.17 else "giant_rat_grey" if coat<.40 else "giant_rat"
			sources.append({"id":"foe_dungeon_fauna_%02d"%serial,"position":p,"kind":"wild beast","sprite":sprite,"hp_scale":1.})
			break
	return sources
