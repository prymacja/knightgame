extends RefCounted

const Diagonal=preload("res://diagonal_masonry.gd")
const EnemyKind = preload("res://enemy_kind.gd")
const Skeletons=preload("res://skeleton_enemy.gd")
const Rules=preload("res://expedition/layout_rules.gd")
const VERSION := Rules.VERSION
const PROCEDURAL_FLOOR_COUNT := Rules.PROCEDURAL_FLOOR_COUNT
const BOSS_FLOOR := Rules.BOSS_FLOOR
const BOSS_TWO_FLOOR := Rules.BOSS_TWO_FLOOR
const FLOOR_COUNT := Rules.FLOOR_COUNT
const BossOne=preload("res://expedition/boss_one_layout.gd")
const BossTwo=preload("res://expedition/boss_two_layout.gd")
const North=preload("res://north.gd")
const LEGACY_FLOOR_COUNT := 4
const ENEMY_LIMIT := 12
const WALL_LIMIT := 15
const ROCK_LIMIT := 11
const PROP_LIMIT := 24
const DEMO_PROP_LIMIT := 28
const PROP_WALL_CLEARANCE := 16.
const PROP_KINDS := ["crate", "barrel", "chest", "furniture", "urn", "sarcophagus", "upright_sarcophagus", "brazier",
	"crate_stack_small", "crate_stack_medium", "crate_stack_large", "barrel_side", "barrel_stack",
	"table_side", "chair_broken", "wardrobe_side", "loom", "bench_broken", "stool_overturned", "bookstand_damaged",
	"crate_stack_four", "barrel_stack_three", "spindle"]
const PROP_MAX_HITS := {"fire_basket":2,"candelabrum_1":1,"candelabrum_2":1,"candelabrum_3":1,"candelabrum_4":2,"candelabrum_5":2,"broken_chandelier":2,"cell_bars":3,"chapel_pew":2,"mineral_deposit":2,"crate_stack_small": 2, "crate_stack_medium": 3, "crate_stack_large": 5, "barrel_side": 1, "barrel_stack": 6, "crate_stack_four": 4, "barrel_stack_three": 3}
const DEPTH_KINDS := ["mineral_deposit", "spider_cocoon", "explorer_remains"]
const DEPTH_DESTRUCTIBLES := ["mineral_deposit", "spider_cocoon"]
const DESTRUCTIBLES := ["crate","barrel","chest","furniture","urn","sarcophagus",
	"crate_stack_small","crate_stack_medium","crate_stack_large","barrel_side","barrel_stack",
	"table_side","chair_broken","wardrobe_side","loom","bench_broken","stool_overturned","bookstand_damaged",
	"crate_stack_four","barrel_stack_three","spindle"]
# Shared with the authored native sprite/material atlases. These are maximum
# local half-extents in world units before rotation and .70 ground projection.
const PROP_HALF := {
	"candelabrum_1":Vector2(14,14),"candelabrum_2":Vector2(22,22),"candelabrum_3":Vector2(22,22),"candelabrum_4":Vector2(22,22),"candelabrum_5":Vector2(22,22),"broken_chandelier":Vector2(24,22),"fire_basket":Vector2(17,17),
	"cell_bars":Vector2(45,3.5),"chapel_pew":Vector2(34,12),"chapel_altar":Vector2(37,18),
	"crate": Vector2(13,13), "barrel": Vector2(12,12), "chest": Vector2(11,17),
	"furniture": Vector2(17,15), "urn": Vector2(11,11),
	"sarcophagus": Vector2(28,15), "upright_sarcophagus": Vector2(10,12),
	"brazier": Vector2(13,13),
	"crate_stack_small": Vector2(14,15), "crate_stack_medium": Vector2(14,26.4),
	"crate_stack_large": Vector2(14,39.8), "barrel_side": Vector2(18,14),
	"barrel_stack": Vector2(18,39),
	"table_side": Vector2(20,20), "chair_broken": Vector2(10,10),
	"wardrobe_side": Vector2(35,14), "loom": Vector2(19,13),
	"bench_broken": Vector2(24,9), "stool_overturned": Vector2(14,9),
	"bookstand_damaged": Vector2(13,11),
	"crate_stack_four": Vector2(26,26), "barrel_stack_three": Vector2(18,26.5),
	"spindle": Vector2(19,10), "mineral_deposit": Vector2(17,15), "spider_cocoon": Vector2(15,15), "explorer_remains": Vector2(29,15)
}
const ROUND_PROPS := ["barrel", "urn", "brazier","candelabrum_1","candelabrum_2","candelabrum_3","candelabrum_4","candelabrum_5","broken_chandelier","fire_basket"]
const BOUNDS := Rect2(96, -400, 1440, 928)
const CELL := 16
const ROUTE_RADIUS := 20.
const THEMES := [
	{"name": "Cultist monastery", "pool": ["cultist", "cultist", "cultist", "possessed"]},
	{"name": "Wild monastery", "pool": ["wild beast", "wild beast", "wild beast", "cultist"]},
	{"name": "Bandit monastery", "pool": ["bandit", "bandit", "bandit", "cultist"]},
	{"name": "Pagan temple", "pool": ["reanimated", "reanimated", "possessed", "possessed", "dragon"]},
	{"name": "Demonic cavern", "pool": ["demon", "demon", "demon", "possessed", "dragon"]},
]
const PURPOSES := ["Scriptorium", "Apothecary", "Dormitory", "Storage", "Passage"]

static func _roll(seed_value: int, floor_index: int, stream: int, attempt: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector4i(seed_value, floor_index, stream + VERSION * 97, attempt))
	return rng

static func generate(seed_value: int, floor_index: int, progression := false, legacy_coffins := false, nine_floor := false, recovered_enemies := false, irregular := false, open_cells := true, bandits:=false, enemy_tiers:=false,exit_room:=false,cardinal_gates:=false,safe_entry:=false,boss2_chieftain:=true) -> Dictionary:
	if floor_index<0 or floor_index>=FLOOR_COUNT: return {}
	if floor_index==BOSS_FLOOR:return _boss_one()
	if floor_index==BOSS_TWO_FLOOR:return _boss_two_chieftain() if boss2_chieftain else _boss_two()
	# Beyond the original four floors there is no legacy interpretation.
	nine_floor=nine_floor or floor_index>=LEGACY_FLOOR_COUNT
	if nine_floor: progression=true
	for attempt in (32 if nine_floor else 16):
		var plan := _irregular_layout(_roll(seed_value,floor_index,81,attempt),floor_index,open_cells) if irregular else _layout(_roll(seed_value, floor_index, 1, attempt))
		if plan.is_empty():continue
		if irregular and exit_room:
			if cardinal_gates:
				if not _select_exit_room(plan,_roll(seed_value,floor_index,89,attempt)):continue
			elif not _select_exit_room(plan):continue
		_populate(plan, seed_value, floor_index, attempt,nine_floor)
		if _valid(plan) and _add_wall_features(plan, _roll(seed_value, floor_index, 7, attempt)):
			# A completely separate stream decorates the already accepted
			# layout. Props never re-roll saved rooms, foes, loot or fixtures.
			if progression:
				plan.progression=true
				if not legacy_coffins: plan.coffin_pool_v2=true
				if nine_floor: plan.nine_floor_v1=true
				if nine_floor and recovered_enemies: plan.recovered_enemy_pool_v1=true
				plan.environment=environment_for(floor_index) if nine_floor else maxi(0, floor_index-1)
				# Deeper chambers have no implausible wooden storage chests.
				if plan.environment>=1: plan.containers.clear()
			_add_dungeon_props(plan, seed_value, floor_index, attempt)
			if safe_entry and irregular and nine_floor and exit_room:plan.safe_entry_v1=true
			if nine_floor and not _add_nine_enemies(plan,seed_value,floor_index,attempt,recovered_enemies,bandits,enemy_tiers): continue
			if irregular and open_cells: plan.open_cells_v1=true
			return plan
	return {}

# Authored floor never consumes the procedural streams: its layout, fixtures,
# breakables, containers and initial foes are the same in every run.
static func _boss_one()->Dictionary:
	var plan:Dictionary={
		"custom_floor":"Boss-1","has_regent":false,"bounds":BossOne.BOUNDS,
		"walls":BossOne.WALLS.duplicate(),"rocks":[],
		"floor_regions":BossOne.REGIONS.duplicate(),"outside":_outside_regions(BossOne.REGIONS,BossOne.BOUNDS),
		"arches":[Rect2(548,292,40,116)],"rooms":BossOne.ROOMS.duplicate(),
		"doorways":BossOne.DOORWAYS.duplicate(),"route_alternates":[],
		"entry":BossOne.ENTRY,"exit":BossOne.EXIT,"camp":BossOne.CAMP,
		"gates":BossOne.GATES.duplicate(true),"fixtures":BossOne.FIXTURES.duplicate(true),
		"enemies":BossOne.ENEMIES.duplicate(true),"props":[],"containers":[],"breakables":[],
		"theme":"Boss-1","environment":0,"progression":true,"nine_floor_v1":true,
		"coffin_pool_v2":true,"recovered_enemy_pool_v1":true,"irregular_v1":true,"open_cells_v1":true
	}
	plan.rocks.append_array(BossOne.ROCKS)
	for item:Dictionary in BossOne.PROPS:
		var prop:=_prop(item.kind,item.heading,item.position,item.id,{},item.kind!="brazier")
		if item.get("cache",false):
			prop.cache_id=item.id
			plan.containers.append({"id":item.id,"position":item.position,"purpose":"Storage","loot":{}})
		if item.has("fixture"):
			prop.fixture_id=item.fixture
			prop.interaction_position=item.position
		plan.props.append(prop)
	return plan

# New visits use the same authored physical layout and native materials as
# Boss-1, but new stable local IDs isolate every loot/fixture ledger. The
# three southern sentries are retained; the ossuary is a dedicated duel.
const CHIEFTAIN_ID:="foe_boss2_chieftain"
const CHIEFTAIN_POSITION:=BossOne.BOSS_POSITION
static func _boss_two_chieftain()->Dictionary:
	var plan:=_boss_one()
	plan.custom_floor="Boss-2"
	plan.theme="Boss-2"
	plan.boss2_chieftain_v1=true
	for fixture:Dictionary in plan.fixtures:fixture.id=str(fixture.id).replace("boss1","boss2")
	for prop:Dictionary in plan.props:
		prop.id=str(prop.id).replace("boss1","boss2")
		if prop.has("cache_id"):prop.cache_id=str(prop.cache_id).replace("boss1","boss2")
		if prop.has("fixture_id"):prop.fixture_id=str(prop.fixture_id).replace("boss1","boss2")
	for container:Dictionary in plan.containers:container.id=str(container.id).replace("boss1","boss2")
	plan.enemies=plan.enemies.filter(func(e):return not BossOne.OSSUARY.has_point(e.position))
	for source:Dictionary in plan.enemies:source.id=str(source.id).replace("boss1","boss2")
	plan.enemies.append({"id":CHIEFTAIN_ID,"position":CHIEFTAIN_POSITION,"kind":"bandit","sprite":"dog_chieftain","hp_scale":1.,"boss_chieftain":true})
	return plan

# Retain the original developer Idol and cultists verbatim for historical
# Boss-2 records created before the Chieftain recipe was introduced.
static func _boss_two()->Dictionary:
	var plan:Dictionary={
		"custom_floor":"Boss-2","has_regent":false,"bounds":BossTwo.BOUNDS,
		"walls":BossTwo.WALLS.duplicate(),"rocks":[],"floor_regions":BossTwo.REGIONS.duplicate(),
		"outside":_outside_regions(BossTwo.REGIONS,BossTwo.BOUNDS),"arches":[],
		"rooms":[BossTwo.SANCTUM.get_center()],"doorways":[],"route_alternates":[],
		"entry":BossTwo.ENTRY,"exit":BossTwo.EXIT,"camp":BossTwo.CAMP,
		"gates":BossTwo.GATES.duplicate(true),"fixtures":BossTwo.FIXTURES.duplicate(true),
		"enemies":BossTwo.enemies(),"props":[],"containers":[],"breakables":[],
		"theme":"Boss-2","environment":1,"progression":true,"nine_floor_v1":true,
		"coffin_pool_v2":true,"recovered_enemy_pool_v1":true,"irregular_v1":true,"open_cells_v1":true
	}
	for fixture:Dictionary in plan.fixtures:
		var prop:=_prop("brazier",0,fixture.position,fixture.id+"_prop",{},false)
		prop.fixture_id=fixture.id
		prop.interaction_position=fixture.position
		plan.props.append(prop)
	return plan

static func bounds_for(plan:Dictionary)->Rect2:
	return plan.get("bounds",BOUNDS)

static func floor_label(index:int)->String:
	return "Boss-1" if index==BOSS_FLOOR else ("Boss-2" if index==BOSS_TWO_FLOOR else "Floor %d"%(index+1))

static func _horizontal(walls: Array[Rect2], arches: Array[Rect2], y: float, left: float, right: float, doors: Array, half: float) -> void:
	for center in doors:
		arches.append(Rect2(center-half,y-10,2.*half,20))
		walls.append(Rect2(left, y - 10, center - half - left, 20))
		left = center + half
	walls.append(Rect2(left, y - 10, right - left, 20))

static func _layout(rng: RandomNumberGenerator) -> Dictionary:
	var transpose := rng.randf() < .38
	var flip := Vector2(-1 if rng.randi() % 2 else 1, -1 if rng.randi() % 2 else 1)
	var span := BOUNDS.size if not transpose else Vector2(BOUNDS.size.y, BOUNDS.size.x)
	var width := span.x
	var height := span.y
	var project := func(p: Vector2) -> Vector2:
		var point := Vector2(p.y, p.x) if transpose else p
		return (BOUNDS.get_center() + (point - BOUNDS.size * .5) * flip).snapped(Vector2(2, 2))
	var walls: Array[Rect2] = [
		Rect2(0, 0, width, 20), Rect2(0, height - 20, width, 20),
		Rect2(0, 20, 20, height - 40), Rect2(width - 20, 20, 20, height - 40),
	]
	var hall_top := floorf(height * rng.randf_range(.33, .45) / 2.) * 2.
	var hall_bottom := hall_top + rng.randi_range(56, 83) * 2.
	var north_split := floorf(width * rng.randf_range(.40, .59) / 2.) * 2.
	var south_split := floorf(width * rng.randf_range(.38, .62) / 2.) * 2.
	var north_doors := [width * rng.randf_range(.17, .27), width * rng.randf_range(.73, .83)]
	var south_doors := [width * rng.randf_range(.17, .27), width * rng.randf_range(.73, .83)]
	var double_north := rng.randf() < .5
	if double_north:
		south_doors.remove_at(rng.randi_range(0, 1))
	else:
		north_doors.remove_at(rng.randi_range(0, 1))
	var arches: Array[Rect2] = []
	_horizontal(walls, arches, hall_top, 20, width - 20, north_doors, rng.randi_range(24, 31) * 2.)
	_horizontal(walls, arches, hall_bottom, 20, width - 20, south_doors, rng.randi_range(24, 31) * 2.)
	var bend := floorf(hall_top * rng.randf_range(.30, .42) / 2.) * 2.
	var offset := rng.randi_range(24, 49) * 2. * flip.x
	var jog := north_split + offset
	var upper_door := floorf(lerpf(bend, hall_top, rng.randf_range(.53, .58)) / 2.) * 2.
	walls.append(Rect2(north_split - 10, 20, 20, bend - 10))
	walls.append(Rect2(minf(north_split, jog) - 10, bend - 10, absf(offset) + 20, 20))
	walls.append(Rect2(jog - 10, bend + 10, 20, upper_door - 46 - bend - 10))
	walls.append(Rect2(jog - 10, upper_door + 46, 20, hall_top - upper_door - 46))
	var lower_door := floorf(lerpf(hall_bottom, height - 20, rng.randf_range(.44, .57)) / 2.) * 2.
	walls.append(Rect2(south_split - 10, hall_bottom, 20, lower_door - 47 - hall_bottom))
	walls.append(Rect2(south_split - 10, lower_door + 47, 20, height - 20 - lower_door - 47))
	arches.append(Rect2(jog-10,upper_door-46,20,92))
	arches.append(Rect2(south_split-10,lower_door-47,20,94))
	for index in arches.size():
		var opening := arches[index]
		arches[index] = Rect2(project.call(opening.position),project.call(opening.end)-project.call(opening.position)).abs()
	for index in walls.size():
		var box := walls[index]
		walls[index] = Rect2(project.call(box.position), project.call(box.end) - project.call(box.position)).abs()
	var rooms := [
		project.call(Vector2(north_split * .43, hall_top * .48)),
		project.call(Vector2(lerpf(north_split, width, .59), hall_top * .48)),
		project.call(Vector2(width * .50, (hall_top + hall_bottom) * .5)),
		project.call(Vector2(south_split * .45, lerpf(hall_bottom, height, .57))),
		project.call(Vector2(lerpf(south_split, width, .6), lerpf(hall_bottom, height, .57))),
	]
	var arrival := rng.randi_range(0, 1)
	var stairs := rng.randi_range(3, 4)
	if rng.randf() < .5:
		var exchange := arrival
		arrival = stairs
		stairs = exchange
	var top_openings := north_doors.map(func(x): return project.call(Vector2(x, hall_top)))
	var bottom_openings := south_doors.map(func(x): return project.call(Vector2(x, hall_bottom)))
	return {
		"walls": walls, "arches": arches, "rooms": rooms, "entry": rooms[arrival], "exit": rooms[stairs],
		"doorways": top_openings + bottom_openings + [project.call(Vector2(jog, upper_door)),
			project.call(Vector2(south_split, lower_door))],
		"route_alternates": top_openings if double_north else bottom_openings,
	}

# Orthogonal room union: contiguous footprint, real exterior boundaries,
# and explicit short branches rather than partitions inside one rectangle.
# Coordinate changes and north/south branch lengths are seeded separately
# from legacy generation so every visited legacy plan stays reproducible.
static func _irregular_layout(rng:RandomNumberGenerator,depth:int,open_cells:bool)->Dictionary:
	var left:=BOUNDS.position.x+20.
	var right:=BOUNDS.end.x-20.
	var top:=BOUNDS.position.y+26.+float(rng.randi_range(0,20))*2.
	var hall_y:=BOUNDS.position.y+330.+float(rng.randi_range(0,30))*2.
	var hall_end:=hall_y+220.+float(rng.randi_range(0,25))*2.
	var bottom:=BOUNDS.end.y-22.-float(rng.randi_range(0,20))*2.
	var special:=depth<3
	var mirror:=rng.randf()<.5
	var side_branch:=not special and rng.randf()<.32
	var flip_vertical:=not special and rng.randf()<.5
	var original_right:=right
	if not special:
		left+=float(rng.randi_range(0,40))*2.
		right-=float(rng.randi_range(0,40))*2.
		if side_branch:right-=276.
	var chapel_w:=float(rng.randi_range(210,260))*2.
	var cell_w:=330.
	var nw_w:=chapel_w if not mirror else cell_w
	var ne_w:=cell_w if not mirror else chapel_w
	if not special:
		nw_w=float(rng.randi_range(180,265))*2.
		ne_w=float(rng.randi_range(180,265))*2.
	var nw_top:=minf(hall_y-280.,top+float(rng.randi_range(0,15))*2.)
	var ne_top:=minf(hall_y-280.,top+float(rng.randi_range(0,22))*2.)
	var core:=Rect2(left,hall_y,right-left,hall_end-hall_y)
	var nw_x:=left
	if not special and not side_branch and rng.randf()<.4:nw_x+=float(rng.randi_range(40,66))*2.
	var nw:=Rect2(nw_x,nw_top,nw_w,hall_y-nw_top)
	var ne:=Rect2(right-ne_w,ne_top,ne_w,hall_y-ne_top)
	if side_branch:
		# A true side arm beyond a shorter core, not another cell in a
		# rectangle: the eastern chamber attaches to the end of the hall.
		var side_y:=hall_y+28.
		ne=Rect2(right,side_y,original_right-right,hall_end-side_y)
	var south_w:=minf(right-left-80.,float(rng.randi_range(300,430))*2.)
	var south_x:=left if rng.randf()<.5 else right-south_w
	if not special and rng.randf()<.55: south_x=clampf(left+float(rng.randi_range(80,140))*2.,left,right-south_w)
	var south:=Rect2(south_x,hall_end,south_w,bottom-hall_end)
	var regions:Array[Rect2]=[core,nw,ne,south]
	var walls:=_perimeter_walls(regions)
	var arches:Array[Rect2]=[]
	var centers:Array[Vector2]=[nw.get_center(),ne.get_center(),core.get_center(),south.get_center(),Vector2(core.end.x-130. if south_x==left else core.position.x+130.,core.get_center().y)]
	var special_rooms:Array[Dictionary]=[]
	var special_props:Array[Dictionary]=[]
	if special:
		var chapel:=ne if mirror else nw
		var cell:=nw if mirror else ne
		var door:=chapel.get_center().x
		_horizontal(walls,arches,hall_y,chapel.position.x,chapel.end.x,[door],57.)
		special_rooms.append({"kind":"chapel","bounds":chapel,"entry":Vector2(door,hall_y)})
		# Two banks of three pews face a raised sanctuary altar; preserve
		# a generous middle aisle and wide perimeter approaches.
		var altar_at:=Vector2(door,chapel.position.y+58.)
		special_props.append(_prop("chapel_altar",0,altar_at,"chapel_altar",{},false))
		for row in 3:
			var y:=chapel.position.y+116.+float(row)*48.
			for side in [-1,1]:
				special_props.append(_prop("chapel_pew",4,Vector2(door+float(side)*91.,y),"chapel_pew_%d_%d"%[row,side],{},true))
		# Three equal cells share an open corridor along their south faces.
		# Cells remain open on newly generated layouts; older visited floors
		# explicitly retain their former independent destructible bar gates.
		var bar_y:=cell.end.y-115.
		for index in [1,2]:
			var x:=cell.position.x+float(index)*110.
			walls.append(Rect2(x-10.,cell.position.y,20.,bar_y-cell.position.y+10.))
		var cells:Array[Rect2]=[]
		for index in 3:
			var x:=cell.position.x+55.+float(index)*110.
			var region:=Rect2(x-45.,cell.position.y+10.,90.,bar_y-cell.position.y-10.)
			cells.append(region)
			if not open_cells:
				var bars:=_prop("cell_bars",0,Vector2(x,bar_y),"cell_gate_%d"%index,{},true)
				bars.special=true
				special_props.append(bars)
		special_rooms.append({"kind":"cell_block","bounds":cell,"cells":cells,"corridor":Rect2(cell.position.x+10.,bar_y+4.,cell.size.x-20.,cell.end.y-bar_y-4.)})
		centers[0 if mirror else 1]=Vector2(cell.get_center().x,cell.end.y-62.)
	else:
		# Catacomb and cavern branches vary which throat narrows to a
		# real arched corridor. Keep the remaining wings open and distinct.
		var branch:=nw if side_branch or rng.randf()<.5 else ne
		if walls.size()+2<=WALL_LIMIT:_horizontal(walls,arches,hall_y,branch.position.x,branch.end.x,[branch.get_center().x],60.)
		if walls.size()+2<=WALL_LIMIT and rng.randf()<.7:
			_horizontal(walls,arches,hall_end,south.position.x,south.end.x,[south.get_center().x],64.)
	# Reflect lower-level layouts across the horizontal centre line:
	# one northern stem and two southern arms is a distinct topology;
	# gate selection still evaluates actual north-facing exterior faces.
	if flip_vertical:
		var axis:=BOUNDS.get_center().y*2.
		for index in regions.size():
			var r:Rect2=regions[index]
			regions[index]=Rect2(r.position.x,axis-r.end.y,r.size.x,r.size.y)
		for index in walls.size():
			var r:Rect2=walls[index]
			walls[index]=Rect2(r.position.x,axis-r.end.y,r.size.x,r.size.y)
		for index in arches.size():
			var r:Rect2=arches[index]
			arches[index]=Rect2(r.position.x,axis-r.end.y,r.size.x,r.size.y)
		for index in centers.size():centers[index].y=axis-centers[index].y
		nw=regions[1]
		ne=regions[2]
		core=regions[0]
		south=regions[3]
	# Preserve the strict 15-wall registry. Compact and unused slots
	# remain off-map sentinels, never geometry or navigable surfaces.
	if walls.size()>WALL_LIMIT:return {}
	while walls.size()<WALL_LIMIT:
		walls.append(Rect2(-9000.-float(walls.size())*40.,-9000.,20.,20.))
	var doors:Array=arches.map(func(a):return a.get_center())
	# Distinct far ends of the public corridor, never inside a gated cell.
	var entry:=Vector2(left+190.,core.get_center().y)
	var exit:=Vector2(right-190.,core.get_center().y)
	if not special:
		entry=Vector2(nw.get_center().x,nw.get_center().y)
		exit=Vector2(ne.get_center().x,ne.get_center().y)
		if flip_vertical:
			entry=Vector2(south.get_center().x,south.get_center().y)
			exit=centers[4]
	if rng.randf()<.5:
		var a:=entry
		entry=exit
		exit=a
	return {"irregular_v1":true,"floor_regions":regions,"outside":_outside_regions(regions),
		"walls":walls,"arches":arches,"rooms":centers,"entry":entry,"exit":exit,
		"doorways":doors,"route_alternates":[],"special_rooms":special_rooms,"special_props":special_props,
		"camp_seed":south.get_center()}

# Grid-coordinate subdivision of rectangle boundaries, then merge collinear
# exposed runs. This works for either flush or inset branches with no internal
# phantom walls or cracks at the point where a branch joins its parent.
static func _perimeter_walls(regions:Array[Rect2])->Array[Rect2]:
	var xs:Array[float]=[]
	var ys:Array[float]=[]
	for r:Rect2 in regions:
		for x in [r.position.x,r.end.x]:
			if not xs.has(x):xs.append(x)
		for y in [r.position.y,r.end.y]:
			if not ys.has(y):ys.append(y)
	xs.sort()
	ys.sort()
	var result:Array[Rect2]=[]
	for y:float in ys:
		var opened:=false
		var start:=0.
		for i in range(xs.size()-1):
			var x:float=(xs[i]+xs[i+1])*.5
			var edge:=_in_regions(Vector2(x,y-1.),regions)!=_in_regions(Vector2(x,y+1.),regions)
			if edge and not opened: start=xs[i]; opened=true
			if opened and (not edge or i==xs.size()-2):
				var end:float=xs[i+1] if edge else xs[i]
				result.append(Rect2(start-10.,y-10.,end-start+20.,20.))
				opened=false
	for x:float in xs:
		var opened:=false
		var start:=0.
		for i in range(ys.size()-1):
			var y:float=(ys[i]+ys[i+1])*.5
			var edge:=_in_regions(Vector2(x-1.,y),regions)!=_in_regions(Vector2(x+1.,y),regions)
			if edge and not opened: start=ys[i]; opened=true
			if opened and (not edge or i==ys.size()-2):
				var end:float=ys[i+1] if edge else ys[i]
				result.append(Rect2(x-10.,start-10.,20.,end-start+20.))
				opened=false
	return result

static func _outside_regions(regions:Array[Rect2],bounds:Rect2=BOUNDS)->Array[Rect2]:
	var xs:Array[float]=[bounds.position.x,bounds.end.x]
	var ys:Array[float]=[bounds.position.y,bounds.end.y]
	for r:Rect2 in regions:
		for x in [r.position.x,r.end.x]:
			if not xs.has(x):xs.append(x)
		for y in [r.position.y,r.end.y]:
			if not ys.has(y):ys.append(y)
	xs.sort()
	ys.sort()
	var out:Array[Rect2]=[]
	for y in range(ys.size()-1):
		var start:=-1.
		for x in range(xs.size()-1):
			var box:=Rect2(xs[x],ys[y],xs[x+1]-xs[x],ys[y+1]-ys[y])
			var outside:=not _in_regions(box.get_center(),regions)
			if outside and start<0.:start=xs[x]
			if start>=0. and (not outside or x==xs.size()-2):
				var end:float=xs[x+1] if outside else xs[x]
				out.append(Rect2(start,ys[y],end-start,ys[y+1]-ys[y]))
				start=-1.
	return out

static func _in_regions(p:Vector2,regions:Array)->bool:
	for r:Rect2 in regions:
		if r.has_point(p):return true
	return false

static func inside_floor(plan:Dictionary,p:Vector2,radius:=0.)->bool:
	var regions:Array=plan.get("floor_regions",[])
	if regions.is_empty(): return bounds_for(plan).grow(-radius).has_point(p)
	if radius<=0.:return _in_regions(p,regions)
	for offset:Vector2 in [Vector2.ZERO,Vector2(-radius,-radius),Vector2(radius,-radius),Vector2(-radius,radius),Vector2(radius,radius)]:
		if not _in_regions(p+offset,regions):return false
	return true

static func _special_reserved(plan:Dictionary,p:Vector2,radius:=0.)->bool:
	for room:Dictionary in plan.get("special_rooms",[]):
		var rect:Rect2=room.bounds
		if rect.grow(radius).has_point(p):return true
	return false

# Normal points from the real wall face into the walkable room.
# Older generated and authored stair records implicitly face south.
static func gate_normal(gate:Dictionary)->Vector2:
	return gate.get("normal",Vector2.DOWN)

static func gate_tangent(normal:Vector2)->Vector2:
	return Vector2.RIGHT if normal.x==0. else Vector2.DOWN

static func exterior_gate(plan:Dictionary,sill:Vector2,normal:=Vector2.DOWN)->bool:
	# Every sampled point across the full door opening must lead to the
	# void beyond the masonry, and into real dungeon on the inner side.
	if not plan.get("irregular_v1",false):return true
	var tangent:=gate_tangent(normal)
	for dx in [-26.,0.,26.]:
		for distance in [26.,60.,120.,200.,300.]:
			if inside_floor(plan,sill+tangent*dx-normal*distance):return false
		if not inside_floor(plan,sill+tangent*dx+normal*15.):return false
	return true

const GATE_HALF_WIDTH:=36.
const GATE_CORNER_MARGIN:=32.
const GATE_CENTER_CLEARANCE:=GATE_HALF_WIDTH+GATE_CORNER_MARGIN

static func cardinal_gate_clear(plan:Dictionary,wall_index:int,sill:Vector2,normal:Vector2)->bool:
	if normal not in [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT]:return false
	if wall_index<0 or wall_index>=plan.walls.size():return false
	var wall:Rect2=plan.walls[wall_index]
	var horizontal:=normal.x==0.
	var long_axis:=wall.size.x if horizontal else wall.size.y
	var thickness:=wall.size.y if horizontal else wall.size.x
	if thickness<20. or long_axis<2.*GATE_CENTER_CLEARANCE or long_axis<thickness*2.:return false
	var tangent:=gate_tangent(normal)
	var coordinate:=sill.dot(tangent)
	var begin:=wall.position.dot(tangent)
	var end:=wall.end.dot(tangent)
	if coordinate-begin<GATE_CENTER_CLEARANCE or end-coordinate<GATE_CENTER_CLEARANCE:return false
	if horizontal:
		if sill.y!=(wall.end.y if normal.y>0. else wall.position.y):return false
	elif sill.x!=(wall.end.x if normal.x>0. else wall.position.x):return false
	# Reject a perpendicular junction even if it is in the middle of
	# this merged wall span, not merely one of its rectangle end caps.
	var extent:=tangent*GATE_CENTER_CLEARANCE+normal.abs()*12.
	var foot_box:=Rect2(sill-extent,extent*2.)
	for i in plan.walls.size():
		if i!=wall_index and Rect2(plan.walls[i]).intersects(foot_box):return false
	return exterior_gate(plan,sill,normal)

static func _clear(p: Vector2, radius: float, walls: Array, rocks: Array, plan:Dictionary={}) -> bool:
	if not inside_floor(plan,p,radius):
		return false
	for wall: Rect2 in walls:
		if wall.grow(radius).has_point(p):
			return false
	for rock: Vector3 in rocks:
		if p.distance_to(Vector2(rock.x, rock.y)) < radius + rock.z:
			return false
	return true

static func _site(center: Vector2, plan: Dictionary, used: Array, rng: RandomNumberGenerator, offset: float = 112.) -> Vector2:
	for attempt in 32:
		var p := (center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(42., offset)).snapped(Vector2(2, 2))
		if not _clear(p, 31., plan.walls, plan.rocks,plan) or _special_reserved(plan,p,32.):
			continue
		var free := true
		for point: Vector2 in used:
			if p.distance_to(point) < 68.:
				free = false
				break
		if free:
			used.append(p)
			return p
	return Vector2.INF

static func _loot(purpose: String, depth: int, rng: RandomNumberGenerator) -> Dictionary:
	if depth < 2:
		match purpose:
			"Apothecary": return {"fuel": 1 + rng.randi_range(0, 1)}
			"Dormitory": return {"food": 1 + rng.randi_range(0, 1)}
			"Storage": return {"food": 1, "fuel": 1, "gold": 2}
	return {"gold": rng.randi_range(3 + depth, 6 + depth * 2)}

static func environment_for(depth:int) -> int:
	return clampi(depth/3,0,2)

static func _populate(plan: Dictionary, seed_value: int, depth: int, attempt: int, nine_floor:=false) -> void:
	var population := _roll(seed_value, depth, 2, attempt)
	var loot := _roll(seed_value, depth, 3, attempt)
	var theme_index:=_roll(seed_value, 0, 6).randi_range(0, 2) if (depth < 3 if nine_floor else depth < 2) else (environment_for(depth)+2 if nine_floor else depth+1)
	var theme: Dictionary = THEMES[theme_index]
	plan.theme = theme.name
	plan.enemies = []
	plan.containers = []
	plan.rocks = []
	plan.breakables = []
	if not plan.get("exit_room_v1",false):
		plan.camp = plan.camp_seed if plan.get("irregular_v1",false) else (plan.rooms[0] if plan.entry != plan.rooms[0] and plan.exit != plan.rooms[0] else plan.rooms[1])
	var used: Array = [plan.entry, plan.exit, plan.camp]
	if plan.get("exit_room_v1",false):used.append(plan.camp-Vector2(0,25))
	used.append_array(plan.doorways)
	for index in plan.rooms.size():
		var center: Vector2 = plan.rooms[index]
		var purpose: String = PURPOSES[(loot.randi_range(0, 3) + index) % 4] if index != 2 else "Passage"
		if depth == 1 and index == 0:
			purpose = "Storage"
		var chest := _site(center, plan, used, loot)
		if chest != Vector2.INF:
			var id := "cache_%d" % index
			plan.containers.append({"id": id, "position": chest, "purpose": purpose, "loot": _loot(purpose, mini(depth,1) if nine_floor and depth<3 else depth, loot)})
		if index == 2:
			continue
		var rock_at := _site(center, plan, used, population, 150.)
		if rock_at != Vector2.INF:
			var rock_index: int = plan.rocks.size()
			plan.rocks.append(Vector3(rock_at.x, rock_at.y, population.randi_range(13, 22)))
			if index == (seed_value + depth) % 4 or (index == 4 and plan.breakables.is_empty()):
				plan.breakables.append({"id": "rubble_%d" % index, "position": rock_at, "index": rock_index})
		if nine_floor or depth == 1 or center == plan.entry:
			continue
		for count in (2 if depth == 3 and index != 0 else 1):
			var spawn := _site(center, plan, used, population, 154.)
			if spawn == Vector2.INF or spawn.distance_to(plan.entry) < 196.:
				continue
			var kind: String = theme.pool[population.randi_range(0, theme.pool.size() - 1)]
			var sprite := "penitent"
			if kind == "possessed" or (kind == "cultist" and population.randf() < .3):
				sprite = "cantor"
			elif kind == "dragon":
				sprite = "dragon"
			plan.enemies.append({"id": "foe_%d_%d" % [index, count], "position": spawn, "kind": kind, "sprite": sprite})

# Stable roster is independent of placement retries. Middle-tier demons
# are a strict majority on every floor; a solitary dragon may replace one
# skeleton, never the guaranteed ordinary middle-tier warriors.
static func tier_roster(seed_value:int,depth:int)->Array[String]:
	var roster:Array[String]=[]
	if depth<0 or depth>=PROCEDURAL_FLOOR_COUNT:return roster
	var count:=3+depth
	var rng:=_roll(seed_value,depth,63)
	if depth<3:
		for i in count:roster.append("bandit")
	elif depth<6:
		var small_count:=count/2+1
		for i in small_count:roster.append("small_demon")
		for i in count-small_count:roster.append("skeleton")
		if rng.randf()<.12+.04*(depth-3):roster[-1]="dragon"
	else:
		# Every deep floor is a genuinely mixed encounter. Escalate from
		# small demons toward leapers and more double-headed dragons.
		var small_count:=4 if depth<8 else 3
		var jumping_count:=2 if depth<8 else 3
		for i in small_count:roster.append("small_demon")
		for i in jumping_count:roster.append("penitent")
		for i in 2:roster.append("cantor")
		for i in count-roster.size():roster.append("dragon")
		# A Drake is an occasional distinct addition, never the only dragon.
		if rng.randf()<.12+.03*(depth-6):
			roster[roster.size()-1 if roster.count("dragon")>1 else 0]="drake"
	for i in range(roster.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var chosen:String=roster[j]
		roster[j]=roster[i]
		roster[i]=chosen
	return roster

static func tier_cynocephalus(seed_value:int,depth:int,serial:int)->bool:
	return depth>=0 and depth<3 and _roll(seed_value,depth,64,serial).randf()<.06

# Nine-floor progression never changes legacy population or decoration streams.
# Initial bodies are added after the physical map is complete so the larger
# later groups cannot relocate a chest, fixture, or gate.
static func _add_nine_enemies(plan:Dictionary,seed_value:int,depth:int,attempt:int,recovered_enemies:=false,bandits:=false,enemy_tiers:=false) -> bool:
	var rng:=_roll(seed_value,depth,19,attempt)
	var monastery:Array=THEMES[_roll(seed_value,0,6).randi_range(0,2)].pool
	var pools:Array=[
		monastery,
		monastery+["cultist","bandit"],
		monastery+["possessed","possessed"],
		["reanimated","reanimated","possessed","possessed"],
		["reanimated","possessed","possessed","dragon"],
		["reanimated","possessed","dragon","dragon","demon"],
		["possessed","demon","demon","dragon"],
		["demon","demon","dragon","dragon","possessed"],
		["demon","demon","demon","dragon","dragon"],
	]
	var human_layer:=(bandits or enemy_tiers) and depth<3
	var pool:Array=["bandit"] if human_layer else pools[depth]
	if human_layer:
		plan.bandit_pool_v1=true
		plan.theme="Bandit monastery"
	if recovered_enemies:
		if depth in [3,4,5]: pool=pool+["drake","drake","small_demon"]
		elif depth>=6: pool=pool+["small_demon","small_demon","drake"]
	var target:=mini(3+depth,ENEMY_LIMIT-1)
	var roster:Array[String]=[]
	if enemy_tiers:roster=tier_roster(seed_value,depth)
	if enemy_tiers:plan.enemy_tiers_v2=true
	var routes:=route_grid(plan)
	var player_routes:=player_route_grid(plan)
	var start:=cell_at(plan.entry)
	var player_start:=nearest_cell(plan.entry,player_routes)
	if not _player_reaches(player_routes,player_start,plan.exit) or not _player_reaches(player_routes,player_start,plan.camp): return false
	# The accepted body ledger only adds circles to a fixed geometry.
	# Reuse one occupied grid, stamping exactly the same new circle and
	# restoring only newly blocked cells on a rejected candidate.
	var occupied:=route_grid(plan)
	var clusters:Array=plan.rooms.filter(func(p):return p.distance_to(plan.entry)>160.)
	if clusters.is_empty(): return false
	# Round-robin room preference avoids concentrating every enemy in the
	# first wide chamber; fallback spreads safely to other reachable sites.
	var serial:=0
	for tries in 1200:
		if serial>=target: return true
		var room:Vector2=clusters[((serial/3 if human_layer else serial)+tries/80)%clusters.size()]
		var p:Vector2=(room+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(42.,230.)).snapped(Vector2(2,2))
		if reserved_entry_room(plan,p,EnemyKind.clearance(roster[serial]) if enemy_tiers else 36.):continue
		if p.distance_to(plan.entry)<215. or p.distance_to(plan.exit)<92. or p.distance_to(plan.camp)<100.: continue
		if plan.doorways.any(func(q):return p.distance_to(q)<82.): continue
		if not _clear(p,36.,plan.walls,plan.rocks,plan) or _special_reserved(plan,p,30.): continue
		if plan.props.any(func(prop):return _box_gap(prop_bounds(prop),p)<38.): continue
		if plan.fixtures.any(func(fixture):return p.distance_to(fixture.position)<70. or p.distance_to(fixture.sill)<55.): continue
		if plan.enemies.any(func(foe):return p.distance_to(foe.position)<76.): continue
		if not _route_reaches(routes,start,p) or not _player_reaches(player_routes,player_start,p): continue
		var kind:String
		var sprite:String
		if enemy_tiers:
			sprite=roster[serial]
			match sprite:
				"bandit":kind="bandit"
				"skeleton":kind="reanimated"
				"dragon","drake":kind=sprite
				"cantor":kind="possessed"
				_:kind="demon"
		else:
			kind=pool[rng.randi_range(0,pool.size()-1)]
			sprite="dragon" if kind=="dragon" else ("cantor" if kind=="possessed" or (kind=="cultist" and depth>=1 and rng.randf()<.35) else "penitent")
			if human_layer:sprite="bandit"
			if recovered_enemies:
				if depth==3 and serial==0: kind="drake"
				elif depth==6 and serial==0: kind="small_demon"
				if kind=="drake": sprite="drake"
				elif kind=="small_demon":
					sprite="small_demon"
					kind="demon"
			# A final-floor dragon is guaranteed, but only one is required;
			# all other draws retain a mix of existing enemy behaviors.
			if depth==PROCEDURAL_FLOOR_COUNT-1 and serial==0:
				kind="dragon"
				sprite="dragon"
		var changed:=_mark_circle_delta(occupied,p,EnemyKind.clearance(sprite)+ROUTE_RADIUS)
		if not _route_reaches(occupied,start,plan.exit) or not _route_reaches(occupied,start,plan.camp):
			_undo_prop(occupied,changed)
			continue
		var source:Dictionary={"id":"foe_nine_%02d"%serial,"position":p,"kind":kind,"sprite":sprite,"hp_scale":1.+.09*depth}
		if human_layer:
			source.hp_scale=1.
			source.bandit_seed=hash(Vector4i(seed_value,depth,serial,0x626e64))
			source.bandit_depth=depth
			if enemy_tiers:source.bandit_cynocephalus=tier_cynocephalus(seed_value,depth,serial)
		if enemy_tiers and sprite=="skeleton":
			source.skeleton_seed=hash(Vector4i(seed_value,depth,serial,0x736b65))
			source.skeleton_depth=depth
		plan.enemies.append(source)
		serial+=1
	return serial==target

# Region identity, not merely Euclidean distance. Every authored irregular
# branch/corridor is a disjoint interior rectangle; gate approaches lie inside
# exactly one region. The camp must occupy the same actual region as descent.
static func room_index(plan:Dictionary,point:Vector2)->int:
	for i in plan.get("floor_regions",[]).size():
		if Rect2(plan.floor_regions[i]).has_point(point):return i
	return -1

# Reserve the entire actual entrance chamber, not a circle around the
# stair. A body just outside the room is also excluded if its footprint
# overlaps the protected chamber. Existing saved plans lack the version.
static func reserved_entry_room(plan:Dictionary,point:Vector2,radius:=0.)->bool:
	if not plan.get("safe_entry_v1",false):return false
	var index:=room_index(plan,plan.entry)
	if index<0:return false
	var room:Rect2=plan.floor_regions[index]
	return point.distance_to(point.clamp(room.position,room.end))<=radius

static func room_ranks(plan:Dictionary,origin:Vector2)->Dictionary:
	var result:Dictionary={}
	var start:=room_index(plan,origin)
	if start<0:return result
	var regions:Array=plan.floor_regions
	var queue:Array[int]=[start]
	result[start]=0
	var cursor:=0
	while cursor<queue.size():
		var index:=queue[cursor];cursor+=1
		var room:Rect2=regions[index]
		for other in regions.size():
			if result.has(other):continue
			var adjacent:Rect2=regions[other]
			# Regions share an open edge (a gap is supplied by the actual
			# topology). Corner-only contact does not connect chambers.
			var overlap_x:=minf(room.end.x,adjacent.end.x)-maxf(room.position.x,adjacent.position.x)
			var overlap_y:=minf(room.end.y,adjacent.end.y)-maxf(room.position.y,adjacent.position.y)
			if overlap_x<-.01 or overlap_y<-.01 or maxf(overlap_x,overlap_y)<=.01:continue
			result[other]=int(result[index])+1
			queue.append(other)
	return result

static func _select_exit_room(plan:Dictionary,cardinal_rng:RandomNumberGenerator=null)->bool:
	# Select the entrance, descent and bonfire BEFORE placing loot, rocks or
	# foes. Population then reserves the real interaction points, not former
	# provisional room centres. Upper floors have two dedicated wings: a
	# chapel can host an entrance but never put the exit/fire among pews or
	# within individual cells.
	plan.rocks=[]
	plan.props=plan.get("special_props",[]).duplicate(true)
	var routes:=route_grid(plan)
	var player_routes:=player_route_grid(plan)
	var candidates:Array[Dictionary]=[]
	var camp_sites:Dictionary={}
	var faces:Array=[Vector2.DOWN] if cardinal_rng==null else [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT]
	for i in plan.walls.size():
		var wall:Rect2=plan.walls[i]
		for normal:Vector2 in faces:
			var tangent:=gate_tangent(normal)
			var horizontal:=normal.x==0.
			var span:=wall.size.x if horizontal else wall.size.y
			var thickness:=wall.size.y if horizontal else wall.size.x
			if span<130. or span<thickness*2.:continue
			var start_margin:=38 if cardinal_rng==null else int(GATE_CENTER_CLEARANCE)
			var end_margin:=30 if cardinal_rng==null else int(GATE_CENTER_CLEARANCE)-1
			for along in range(int(wall.position.dot(tangent))+start_margin,int(wall.end.dot(tangent))-end_margin,52):
				var side:=wall.end if normal.x+normal.y>0. else wall.position
				var sill:=tangent*along+side*normal.abs()
				var approach:=sill+normal*29.
				var region:=room_index(plan,approach)
				if region<0:continue
				if cardinal_rng==null:
					if not exterior_gate(plan,sill):continue
				elif not cardinal_gate_clear(plan,i,sill,normal):continue
				if not _clear(approach,22.,plan.walls,plan.rocks,plan) or not _clear(sill+normal*12.,9.,plan.walls,plan.rocks,plan):continue
				if plan.props.any(func(prop):return _box_gap(prop_bounds(prop),approach)<60.):continue
				if plan.get("special_rooms",[]).any(func(room):return room.kind=="cell_block" and Rect2(room.bounds).has_point(approach)):continue
				var cell:=cell_at(approach)
				if not routes.is_in_boundsv(cell) or routes.is_point_solid(cell):continue
				var player_cell:=nearest_cell(approach,player_routes)
				if not player_routes.is_in_boundsv(player_cell) or player_routes.is_point_solid(player_cell):continue
				var candidate:Dictionary={"wall":i,"sill":sill,"position":approach,"room":region}
				if cardinal_rng!=null:candidate.normal=normal
				candidates.append(candidate)
				if _special_reserved(plan,approach):continue
				# Safe camp in this exit room, near rather than on the stairs,
				# clear of walls, door throats, and reserved special fixtures.
				var bounds:Rect2=plan.floor_regions[region]
				var safe:Vector2=Vector2.INF
				var score:=INF
				for dx in [0.,-48.,48.,-96.,96.,-144.,144.,-192.,192.]:
					for dy in [112.,144.,176.,208.,240.]:
						var p:Vector2=(approach+tangent*dx+normal*dy).snapped(Vector2(2,2))
						var gap:=p.distance_to(approach)
						if not bounds.grow(-42.).has_point(p) or gap<110. or gap>250.:continue
						# A non-improving rank can never replace the accepted camp.
						# Reject it before pure physical/route checks; same strict tie
						# behavior and candidate/RNG order for old and cardinal floors.
						var rank:=absf(gap-156.)+.22*p.distance_to(bounds.get_center())
						if rank>=score:continue
						if not _clear(p,42.,plan.walls,plan.rocks,plan) or _special_reserved(plan,p,42.):continue
						var fire:=p-Vector2(0,25)
						if not bounds.grow(-22.).has_point(fire) or not _clear(fire,22.,plan.walls,plan.rocks,plan):continue
						if plan.doorways.any(func(door):return p.distance_to(door)<94.):continue
						if plan.props.any(func(prop):return _box_gap(prop_bounds(prop),p)<70.):continue
						if not _route_reaches(routes,cell,p) or not _player_reaches(player_routes,player_cell,p):continue
						safe=p;score=rank
				if safe!=Vector2.INF:camp_sites[candidates.size()-1]=safe
	var chosen_entry:Dictionary={}
	var chosen_exit:Dictionary={}
	var chosen_camp:=Vector2.INF
	var best:=INF
	var preferred_entry:Vector2=Vector2.DOWN if cardinal_rng==null else faces[cardinal_rng.randi_range(0,3)]
	var preferred_exit:Vector2=Vector2.DOWN if cardinal_rng==null else faces[cardinal_rng.randi_range(0,3)]
	# Preserve the seeded preference for far corners, but only accept two
	# different rooms. Distinct connected branches are more important than
	# the provisional distance ranking.
	for exit_index:int in camp_sites:
		var departure:Dictionary=candidates[exit_index]
		var exit_at:Vector2=departure.position
		var camp:Vector2=camp_sites[exit_index]
		for arrival:Dictionary in candidates:
			var entry_at:Vector2=arrival.position
			if arrival.room==departure.room or entry_at.distance_to(exit_at)<310. or entry_at.distance_to(camp)<250.:continue
			var rank:float=entry_at.distance_to(plan.entry)+exit_at.distance_to(plan.exit)
			if cardinal_rng!=null:
				rank+=260.*float(gate_normal(arrival)!=preferred_entry)+260.*float(gate_normal(departure)!=preferred_exit)
			if rank>=best:continue
			var start:=cell_at(entry_at)
			var player_start:=nearest_cell(entry_at,player_routes)
			if not _route_reaches(routes,start,exit_at) or not _route_reaches(routes,start,camp) or not _player_reaches(player_routes,player_start,exit_at) or not _player_reaches(player_routes,player_start,camp):continue
			chosen_entry=arrival.duplicate()
			chosen_exit=departure.duplicate()
			chosen_camp=camp
			best=rank
	if chosen_entry.is_empty():return false
	chosen_entry.kind="entry"
	chosen_exit.kind="exit"
	plan.entry=chosen_entry.position
	plan.exit=chosen_exit.position
	plan.camp=chosen_camp
	plan.gates=[chosen_entry,chosen_exit]
	plan.exit_room_v1=true
	if cardinal_rng!=null:plan.cardinal_gates_v1=true
	return true

static func _add_wall_features(plan: Dictionary, rng: RandomNumberGenerator) -> bool:
	var candidates: Array[Dictionary] = []
	var routes := route_grid(plan)
	var main_cell := cell_at(plan.entry)
	for index in plan.walls.size():
		var wall: Rect2 = plan.walls[index]
		if wall.size.x < 130. or wall.size.x < wall.size.y * 2.:
			continue
		for x in range(int(wall.position.x) + 38, int(wall.end.x) - 30, 52):
			var sill := Vector2(x, wall.end.y)
			var approach := sill + Vector2(0, 29)
			if not _clear(approach, 22., plan.walls, plan.rocks,plan):
				continue
			if not _clear(sill + Vector2(0, 12), 9., plan.walls, plan.rocks,plan):
				continue
			var occupied := _special_reserved(plan,approach,10.)
			for point: Vector2 in [plan.camp] + plan.containers.map(func(cache): return cache.position):
				if point.distance_to(approach) < 70.:
					occupied = true
					break
			if not occupied and not routes.get_id_path(main_cell, cell_at(approach)).is_empty():
				candidates.append({"wall": index, "sill": sill, "position": approach})
	if not plan.get("exit_room_v1",false):
		plan.gates = []
		for kind: String in ["entry", "exit"]:
			var goal: Vector2 = plan[kind]
			var best := {}
			var distance := INF
			var separation := 310. if kind == "exit" else 0.
			for candidate: Dictionary in candidates:
				if not exterior_gate(plan,candidate.sill):continue
				var p: Vector2 = candidate.position
				if separation > 0. and p.distance_to(plan.entry) < separation:
					continue
				if plan.enemies.any(func(foe): return p.distance_to(foe.position) < (145. if kind == "entry" else 70.)):
					continue
				var score := p.distance_squared_to(goal)
				if score < distance:
					best = candidate.duplicate()
					distance = score
			if best.is_empty():
				return false
			best.kind = kind
			plan[kind] = best.position
			plan.gates.append(best)
	plan.fixtures = []
	var occupied_plan := plan.duplicate()
	occupied_plan.rocks = plan.rocks.duplicate()
	for spawn: Dictionary in plan.enemies:
		occupied_plan.rocks.append(Vector3(spawn.position.x, spawn.position.y, EnemyKind.clearance(spawn.sprite)))
	var occupied_routes := route_grid(occupied_plan)
	if occupied_routes.get_id_path(cell_at(plan.entry), cell_at(plan.exit)).is_empty():
		return false
	for i in range(candidates.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var point := candidates[i]
		candidates[i] = candidates[other]
		candidates[other] = point
	var kinds := ["candle", "torch", "brazier", "torch", "candle"]
	for candidate: Dictionary in candidates:
		var positions: Array = plan.gates + plan.fixtures
		if positions.any(func(feature): return feature.position.distance_to(candidate.position) < 155.):
			continue
		var fixture := candidate.duplicate()
		var index: int = plan.fixtures.size()
		fixture.id = "wall_light_%d" % index
		fixture.kind = kinds[index]
		# Keep the original seed, interaction point and save ID. Only torches
		# attach to masonry. The others stand on the clear approach tile.
		if fixture.kind!="torch":
			fixture.wall = -1
			fixture.sill += Vector2.DOWN*(36. if fixture.kind=="brazier" else 28.)
			if fixture.kind=="candle":
				fixture.count = 1
				fixture.lift = 0.
		plan.fixtures.append(fixture)
		if plan.fixtures.size() == kinds.size():
			break
	if plan.fixtures.size() < 3:
		return false
	# Keep existing wall-fixture IDs and add separate floor and stone candles.
	for room: Vector2 in plan.rooms:
		if room.distance_to(plan.camp) < 92. or not _clear(room, ROUTE_RADIUS, plan.walls, plan.rocks,plan) or _special_reserved(plan,room):
			continue
		if (plan.gates + plan.fixtures + plan.containers).any(func(feature): return room.distance_to(feature.position) < 88.):
			continue
		plan.fixtures.append({"id": "floor_candles", "kind": "candle", "wall": -1,
			"sill": room, "position": room, "count": rng.randi_range(1, 4), "lift": 0.})
		break
	for index in plan.rocks.size():
		if plan.breakables.any(func(rubble): return rubble.index == index):
			continue
		var boulder: Vector3 = plan.rocks[index]
		var at := Vector2(boulder.x,boulder.y) + Vector2(0.,boulder.z+30.)
		if plan.get("exit_room_v1",false) and at.distance_to(plan.camp)<92.:continue
		if not _clear(at, ROUTE_RADIUS, plan.walls, plan.rocks,plan) or _special_reserved(plan,at):
			continue
		if (plan.gates + plan.fixtures + plan.containers).any(func(feature): return at.distance_to(feature.position) < 72.):
			continue
		plan.fixtures.append({"id": "boulder_candles", "kind": "candle", "wall": -1,
			"sill": at-Vector2(0,18), "position": at, "count": rng.randi_range(1, 3), "lift": boulder.z*2.+13., "rock": index})
		break
	return true

# Physical footprints correspond to the projected ground silhouette of the
# 8-direction albedo/height/normal sprite, not the tall screen-space rectangle.
static func prop_half_size(kind: String, heading: int) -> Vector2:
	var half: Vector2 = PROP_HALF[kind]
	if kind in ROUND_PROPS:
		return Vector2(half.x, half.y * .70)
	var theta := float(posmod(heading,8))*PI/4.
	var c := absf(cos(theta))
	var sn := absf(sin(theta))
	return Vector2(c*half.x+sn*half.y,.70*(sn*half.x+c*half.y))

static func prop_bounds(prop: Dictionary) -> Rect2:
	var half: Vector2 = prop.half_size
	var p: Vector2 = prop.position
	return Rect2(p-half, half*2.)

static func prop_boxes(props: Array) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for prop: Dictionary in props:
		result.append(prop_bounds(prop))
	return result

static func prop_max_hits(kind: String) -> int:
	return PROP_MAX_HITS.get(kind,1)

static func _prop(kind: String, heading: int, p: Vector2, id: String, loot: Dictionary, breakable := true) -> Dictionary:
	return {
		"id": id, "kind": kind, "position": p, "heading": heading,
		"half_size": prop_half_size(kind, heading), "loot": loot,
		"max_hits": prop_max_hits(kind),
		"breakable": breakable, "wall_index": -1, "wall_normal": Vector2.ZERO
	}

# The raw layout stream retains historical rewards for already-exposed
# pre-v2 loot. All current dungeon reward rolls pass through apply_loot_rules.
static func _prop_loot(kind: String, depth: int, rng: RandomNumberGenerator) -> Dictionary:
	# A stack contains that many actual containers, so each container
	# rolls its own normal reward rather than multiplying a single roll.
	if kind.begins_with("crate_stack") or kind in ["barrel_side","barrel_stack","barrel_stack_three"]:
		var bundle:Dictionary={}
		var unit: String="crate" if kind.begins_with("crate_stack") else "barrel"
		for i in prop_max_hits(kind):
			var reward:=_prop_loot(unit,depth,rng)
			for item in reward:
				bundle[item]=int(bundle.get(item,0))+int(reward[item])
		return bundle
	match kind:
		"mineral_deposit":
			if rng.randf()<.60:
				var gem:String=["amber","amethyst","ruby","emerald","diamond"][rng.randi_range(0,4)]
				return {gem:1}
			return {"gold":rng.randi_range(3,8)} if rng.randf()<.55 else {}
		"spider_cocoon":
			return {"bandage":1} if rng.randf()<.22 else ({"gold":rng.randi_range(2,5)} if rng.randf()<.32 else {})
		"explorer_remains":
			return {"gold":rng.randi_range(4,8),"fuel":1}
		"crate", "barrel":
			if rng.randf() < .35: return {"fuel": 1}
			return {"food": 1} if rng.randf() < .65 else {"gold": 1+depth}
		"furniture", "table_side", "chair_broken", "wardrobe_side", "loom", "bench_broken", "stool_overturned", "bookstand_damaged", "spindle":
			return {"gold": rng.randi_range(1,2)+depth}
		"urn":
			return {"potion": 1} if rng.randf()<.18 else ({"fuel": 1} if rng.randf()<.45 else {"gold": 1+depth})
		"sarcophagus", "upright_sarcophagus":
			return {"gold": rng.randi_range(2,4)+depth}
	return {"gold": 1+depth}

# New environmental loot is rolled once per breakable object (a pile counts
# as one object), independently of placement, cache purpose and enemy drops.
const LEGACY_CHEST_GEAR := ["sword","mace","spear","mail","chestplate","reinforced_cuirass","reinforced_helm","nasal","plain_shield","plain_wooden_shield","lantern"]
const CHEST_GEAR := LEGACY_CHEST_GEAR+["round_wooden_shield"]
const CHEST_PREMIUM := ["reinforced_cuirass","reinforced_helm","mail","chestplate","nasal"]
const WARDROBE_CLOTHING := ["tunic","plain_surcoat","cassock","habit","hood_up","cap"]
const GEMS := ["amber","amethyst","ruby","emerald","diamond"]

static func revised_prop_loot(kind:String,depth:int,rng:RandomNumberGenerator,locked:=false,round_shield_pool:=false,polearm_pool:=false,legacy_potion_pool:=false)->Dictionary:
	if kind=="chest":
		var gear:Array=CHEST_PREMIUM if locked else (CHEST_GEAR if round_shield_pool else LEGACY_CHEST_GEAR)
		var reward:Dictionary={"gold":rng.randi_range(5,9)+depth}
		var pick:String=gear[rng.randi_range(0,gear.size()-1)]
		# Separate rare rolls affect only newly created floors, and old
		# save/cached reward streams remain exactly as previously generated.
		if polearm_pool:
			var chance:=rng.randf()
			if chance<(.08 if locked else .025+float(depth)*.005): pick="halberd"
			elif chance<(.20 if locked else .12+float(depth)*.005): pick="battle_axe"
		reward[pick]=1
		# Keep the old three-way roll and subsequent RNG draws identical.
		var supplies:=["fuel","potion" if legacy_potion_pool else "food","torch"]
		reward[supplies[rng.randi_range(0,2)]]=2 if locked else 1
		if locked: reward[GEMS[rng.randi_range(1,GEMS.size()-1)]]=1
		return reward
	if kind=="explorer_remains":
		return _prop_loot(kind,depth,rng)
	if kind in ["brazier","spider_cocoon","fire_basket","broken_chandelier"] or kind.begins_with("candelabrum_"): return {}
	if kind=="wardrobe_side":
		if rng.randf()>=.25: return {}
		return {"gold":rng.randi_range(2,5)} if rng.randf()<.35 else {WARDROBE_CLOTHING[rng.randi_range(0,WARDROBE_CLOTHING.size()-1)]:1}
	if kind=="mineral_deposit":
		if rng.randf()>=.25: return {}
		return {GEMS[rng.randi_range(0,GEMS.size()-1)]:1} if rng.randf()<.65 else {"gold":rng.randi_range(3,8)}
	if kind in ["crate","barrel","barrel_side","barrel_stack","barrel_stack_three","urn","sarcophagus","upright_sarcophagus"] or kind.begins_with("crate_stack"):
		if rng.randf()>=.25: return {}
		if kind in ["sarcophagus","upright_sarcophagus"]:
			return {GEMS[rng.randi_range(0,GEMS.size()-1)]:1} if rng.randf()<.2 else {"gold":rng.randi_range(2,4)+depth}
		var choices:=["fuel","potion" if legacy_potion_pool and kind=="urn" else "food","gold"]
		var item:String=choices[rng.randi_range(0,choices.size()-1)]
		return {item:(1+depth if item=="gold" else rng.randi_range(1,mini(2,prop_max_hits(kind))))}
	# Damaged benches, tables, chairs, stools and looms are just furniture.
	return {}

static func assign_revised_loot(prop:Dictionary,seed_value:int,depth:int,round_shield_pool:=false,polearm_pool:=false,legacy_potion_pool:=false)->void:
	var rng:=_roll(seed_value,depth,74,hash(String(prop.id)))
	prop.loot=revised_prop_loot(prop.kind,depth,rng,prop.get("locked",false),round_shield_pool,polearm_pool,legacy_potion_pool)
	prop.loot_v2=true

# This post-layout pass runs on the private, duplicated plan before collision
# or rendering is built. Removing surplus unused chests cannot invalidate the
# already validated walk/attack routes. Prior visited layouts stay identical.
static func apply_loot_rules(plan:Dictionary,state:Dictionary,seed_value:int,depth:int,exclude_potion:=true)->void:
	var legacy:Dictionary=state.get_or_add("legacy_loot_ids",{})
	var potion_legacy:Dictionary=state.get_or_add("potion_legacy_ids",{})
	if exclude_potion and not state.get("potion_loot_v1",false):
		# Already exposed/claimed rewards reconstruct their pre-update roll.
		# An untouched object uses the new supply substitution on entry.
		for key in ["broken","opened","loot_taken"]:
			for id in state.get(key,{}):potion_legacy[id]=true
		state.potion_loot_v1=true
	# Admin-spawned revised records already store their final reward in the
	# save (unlike ordinary generated props); never reroll those records.
	var saved_spawned:Dictionary={}
	for prop:Dictionary in state.get("spawned_props",[]):
		if prop.get("loot_v2",false):saved_spawned[prop.id]=true
	if not state.get("loot_rules_v2",false):
		# Preserve loot that an existing save had already exposed or partially
		# claimed. Never replace or regenerate those saved rewards.
		for key in ["broken","opened","loot_taken"]:
			for id in state.get(key,{}): legacy[id]=true
		state.loot_rules_v2=true
		state.rare_chests_v2=false
	var locked_ids:Dictionary={}
	if state.get("rare_chests_v2",false) and not plan.containers.is_empty():
		var candidates:Array=plan.containers.filter(func(c):return plan.props.any(func(p):return p.get("cache_id","")==c.id))
		if candidates.is_empty(): candidates=plan.containers.duplicate()
		var rng:=_roll(seed_value,depth,73)
		var primary:Dictionary=candidates.pop_at(rng.randi_range(0,candidates.size()-1))
		var keep:Dictionary={primary.id:true}
		# Leave one guaranteed accessible chest and occasionally one extra,
		# explicitly locked iron chest, opened with a reusable-type key stack.
		if not candidates.is_empty() and rng.randf()<.33:
			var extra:Dictionary=candidates[rng.randi_range(0,candidates.size()-1)]
			keep[extra.id]=true
			locked_ids[extra.id]=true
		plan.containers=plan.containers.filter(func(c):return keep.has(c.id))
		plan.props=plan.props.filter(func(p):return not p.has("cache_id") or keep.has(p.cache_id))
	var caches:Dictionary={}
	for cache:Dictionary in plan.containers:
		caches[cache.id]=cache
		if legacy.has(cache.id): continue
		var cache_rng:=_roll(seed_value,depth,74,hash(String(cache.id)))
		cache.locked=locked_ids.has(cache.id)
		cache.loot=revised_prop_loot("chest",depth,cache_rng,cache.locked,state.get("round_shield_loot_v1",false),state.get("polearm_loot_v1",false),not exclude_potion or potion_legacy.has(cache.id))
		cache.loot_v2=true
	for prop:Dictionary in plan.props:
		if depth>=6 and depth<PROCEDURAL_FLOOR_COUNT and plan.get("enemy_tiers_v2",false) and prop.kind=="explorer_remains":
			# Retain the validated rare explorer spot and its existing one-shot
			# loot path; only new-tier layouts receive the fallen warrior.
			prop.fallen_warrior=Skeletons.fallen(hash(Vector4i(seed_value,depth,hash(prop.id),0x66616c)),depth)
			prop.loot=prop.fallen_warrior.loot.duplicate()
			prop.loot_v2=true
		if legacy.has(prop.id) or saved_spawned.has(prop.id): continue
		if prop.has("cache_id") and caches.has(prop.cache_id):
			var cache:Dictionary=caches[prop.cache_id]
			prop.locked=cache.get("locked",false)
			if prop.locked: prop.breakable=false
			prop.loot=cache.loot.duplicate()
			prop.loot_v2=cache.get("loot_v2",false)
		elif prop.kind!="brazier" and prop.kind!="explorer_remains":
			assign_revised_loot(prop,seed_value,depth,state.get("round_shield_loot_v1",false),state.get("polearm_loot_v1",false),not exclude_potion or potion_legacy.has(prop.id))


static func _box_gap(box: Rect2, point: Vector2) -> float:
	return point.distance_to(point.clamp(box.position,box.end))

static func _freestanding(plan: Dictionary, box: Rect2) -> bool:
	if not bounds_for(plan).grow(-1.).encloses(box): return false
	if plan.get("has_regent",false) and Rect2(North.REGENT+Vector2(-360,-160),Vector2(720,312)).intersects(box): return false
	if not inside_floor(plan,box.get_center(),0.) or _special_reserved(plan,box.get_center(),box.size.length()*.5):return false
	for corner:Vector2 in [box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
		if not inside_floor(plan,corner):return false
	for wall: Rect2 in plan.walls:
		if box.grow(PROP_WALL_CLEARANCE).intersects(wall): return false
	return true

static func _prop_clear(plan: Dictionary, candidate: Dictionary) -> bool:
	var box := prop_bounds(candidate)
	if not _freestanding(plan,box): return false
	for rock: Vector3 in plan.rocks:
		if _box_gap(box, Vector2(rock.x, rock.y)) < rock.z+4.: return false
	for prop: Dictionary in plan.props:
		if box.grow(6.).intersects(prop_bounds(prop)): return false
	for foe: Dictionary in plan.enemies:
		var radius: float=foe.get("radius",EnemyKind.clearance(foe.get("sprite","")))
		if _box_gap(box,foe.position)<radius+12.: return false
	# Keep passages, interactions, and campfire approach clear, not just
	# the two stair cells. A wall-adjacent prop cannot choke an arch.
	for p: Vector2 in [plan.entry,plan.exit,plan.camp]:
		if _box_gap(box,p)<66.: return false
	for p: Vector2 in plan.doorways:
		if _box_gap(box,p)<69.: return false
	for feature: Dictionary in plan.gates + plan.fixtures:
		if _box_gap(box,feature.position)<40. or _box_gap(box,feature.sill)<20.: return false
	return true

# Legacy chests and braziers keep their original interaction point, provided
# the whole footprint can stand free of the wall. Try all 8 orientations
# before moving a chest. Rare legacy braziers near a perpendicular wall are
# shifted the minimum possible distance, with their fixture anchor following.
static func _legacy_prop_site(plan: Dictionary, kind: String, heading: int, center: Vector2, id: String) -> Dictionary:
	for k in 8:
		var candidate := _prop(kind,posmod(heading+k,8),center,id,{},true)
		if _freestanding(plan,prop_bounds(candidate)): return candidate
	var offsets: Array[Vector2] = []
	for y in range(-48,49,2):
		for x in range(-48,49,2):
			if x!=0 or y!=0: offsets.append(Vector2(x,y))
	offsets.sort_custom(func(a: Vector2,b: Vector2):
		if a.length_squared()!=b.length_squared(): return a.length_squared()<b.length_squared()
		if a.y!=b.y: return a.y<b.y
		return a.x<b.x)
	for offset: Vector2 in offsets:
		for k in (1 if kind in ROUND_PROPS else 8):
			var candidate := _prop(kind,posmod(heading+k,8),center+offset,id,{},true)
			var box:=prop_bounds(candidate)
			if not _freestanding(plan,box): continue
			var safe:=true
			for rock:Vector3 in plan.rocks:
				if _box_gap(box,Vector2(rock.x,rock.y))<rock.z+4.: safe=false
			for prop:Dictionary in plan.props:
				if box.grow(6.).intersects(prop_bounds(prop)): safe=false
			for cache:Dictionary in plan.containers:
				if cache.id!=id and _box_gap(box,cache.position)<26.: safe=false
			for fixture:Dictionary in plan.gates+plan.fixtures:
				if fixture.get("id","")!=id and (_box_gap(box,fixture.position)<22. or _box_gap(box,fixture.sill)<22.): safe=false
			for foe:Dictionary in plan.enemies:
				if _box_gap(box,foe.position)<(EnemyKind.clearance(foe.sprite)+12.): safe=false
			for p:Vector2 in [plan.entry,plan.exit,plan.camp]+plan.doorways:
				if _box_gap(box,p)<40.: safe=false
			if safe: return candidate
	return {}

# A single candidate modifies only the grid cells covered by its footprint
# plus player radius. Undo those changes if it closes any essential route.
static func _mark_prop(grid: AStarGrid2D, box: Rect2, radius: float) -> Array[Vector2i]:
	var changed: Array[Vector2i] = []
	var blocked := box.grow(radius)
	var first := Vector2i(((blocked.position-grid.offset)/CELL).floor())
	var last := Vector2i(((blocked.end-grid.offset)/CELL).ceil())
	for y in range(maxi(0,first.y),mini(grid.region.size.y-1,last.y)+1):
		for x in range(maxi(0,first.x),mini(grid.region.size.x-1,last.x)+1):
			var cell := Vector2i(x,y)
			if not grid.is_point_solid(cell) and blocked.has_point(grid.get_point_position(cell)):
				grid.set_point_solid(cell,true)
				changed.append(cell)
	return changed

static func _undo_prop(grid: AStarGrid2D, changed: Array[Vector2i]) -> void:
	for cell: Vector2i in changed:
		grid.set_point_solid(cell,false)

# Slab intersection with the finite approaching segment. Ignore the target
# prop itself, but never count an accessible cell on the far side of a wall
# as a usable interaction/strike approach.
static func _segment_box(a: Vector2, b: Vector2, box: Rect2) -> bool:
	var ray := b-a
	if absf(ray.x)<.00001: ray.x=.00001
	if absf(ray.y)<.00001: ray.y=.00001
	var u := (box.position-a)/ray
	var v := (box.end-a)/ray
	var lo := u.min(v)
	var hi := u.max(v)
	return maxf(maxf(lo.x,lo.y),0.) < minf(minf(hi.x,hi.y),1.)

static func _clear_prop_approach(plan: Dictionary, point: Vector2, prop: Dictionary) -> bool:
	var at: Vector2 = prop.get("interaction_position",prop.position)
	for wall: Rect2 in plan.walls:
		if _segment_box(point,at,wall): return false
	for rock: Vector3 in plan.rocks:
		if Geometry2D.get_closest_point_to_segment(Vector2(rock.x,rock.y),point,at).distance_to(Vector2(rock.x,rock.y))<rock.z:
			return false
	for other: Dictionary in plan.props:
		if other.id!=prop.id and _segment_box(point,at,prop_bounds(other)): return false
	return true

# A solid chest is not itself a walkable grid goal. Require at least one
# reachable cell on its perimeter inside the same interaction radius.
static func prop_approach(grid: AStarGrid2D, start: Vector2i, prop: Dictionary, plan: Dictionary = {}) -> Vector2:
	var box := prop_bounds(prop)
	var area := box.grow(ROUTE_RADIUS+CELL*2.)
	var first := Vector2i(((area.position-grid.offset)/CELL).floor())
	var last := Vector2i(((area.end-grid.offset)/CELL).ceil())
	var distance := 62. if prop.has("cache_id") or prop.has("fixture_id") else 82.
	var at: Vector2 = prop.get("interaction_position",prop.position)
	# Check the best approach first. The previous scan performed several
	# whole A* searches per prop before reaching the same nearest cell.
	# Sorting by distance, then row-major order, preserves the exact tie
	# choice and acceptance of all existing seeded layouts.
	var candidates: Array[Vector3] = []
	for y in range(maxi(0,first.y),mini(grid.region.size.y-1,last.y)+1):
		for x in range(maxi(0,first.x),mini(grid.region.size.x-1,last.x)+1):
			var cell := Vector2i(x,y)
			if grid.is_point_solid(cell): continue
			var point := grid.get_point_position(cell)
			var gap := point.distance_to(at)
			if gap < distance: candidates.append(Vector3(x,y,gap))
	candidates.sort_custom(func(a: Vector3,b: Vector3): return a.z<b.z or (a.z==b.z and (a.y<b.y or (a.y==b.y and a.x<b.x))))
	for candidate: Vector3 in candidates:
		var cell := Vector2i(candidate.x,candidate.y)
		var point := grid.get_point_position(cell)
		if not plan.is_empty() and not _clear_prop_approach(plan,point,prop): continue
		if not grid.get_id_path(start,cell).is_empty(): return point
	return Vector2.INF

static func _route_reaches(grid: AStarGrid2D, from: Vector2i, p: Vector2) -> bool:
	var to:=Vector2i(((p-grid.offset)/grid.cell_size).round())
	return grid.is_in_boundsv(to) and not grid.is_point_solid(to) and not grid.get_id_path(from,to).is_empty()

static func _prop_routes_ok(plan: Dictionary, grid: AStarGrid2D, occupied: AStarGrid2D) -> bool:
	var start := Vector2i(((Vector2(plan.entry)-grid.offset)/grid.cell_size).round())
	if grid.is_point_solid(start) or occupied.is_point_solid(start): return false
	if not _route_reaches(grid,start,plan.exit) or not _route_reaches(occupied,start,plan.exit): return false
	if not _route_reaches(grid,start,plan.camp): return false
	for foe: Dictionary in plan.enemies:
		if not _route_reaches(grid,start,foe.position): return false
	for prop: Dictionary in plan.props:
		if prop_approach(grid,start,prop,plan)==Vector2.INF: return false
	return true

# Match Floor.player_grid exactly without importing the runtime scene: the
# player's extra masonry buffer is deliberately not part of legacy layout
# acceptance or enemy routes. Prop footprints only receive the 11-unit
# player radius, never the asymmetric wall padding.
static func player_route_grid(plan: Dictionary) -> AStarGrid2D:
	var padded := plan.duplicate()
	var walls: Array[Rect2]=[]
	for i in plan.walls.size():
		var wall:Rect2=plan.walls[i]
		walls.append(wall if plan.get("diagonal_walls",{}).has(i) else wall.grow_individual(10.,0. if wall.size.x>=wall.size.y else 10.,10.,20.))
	padded.walls=walls
	return route_grid(padded,Vector2.INF,11.)

# Same nearest-free-cell projection used by Abbey._cell. Gate interaction
# points can sit on the padding, so direct cell_at is not always legal.
static func nearest_cell(p: Vector2, routes: AStarGrid2D) -> Vector2i:
	var cell := Vector2i(((p-routes.offset)/routes.cell_size).round())
	# A clear, uniquely nearest square-grid centre is already the
	# winner of the complete row-major search. At exact half-cell ties,
	# blocked cells and other grid shapes keep the historical oracle.
	if routes.cell_shape==AStarGrid2D.CELL_SHAPE_SQUARE and routes.is_in_boundsv(cell) and not routes.is_point_solid(cell):
		var gap:Vector2=(p-routes.get_point_position(cell)).abs()
		if gap.x<routes.cell_size.x*.5 and gap.y<routes.cell_size.y*.5:return cell
	var nearest := cell
	var distance := INF
	for y in range(cell.y-3,cell.y+4):
		for x in range(cell.x-3,cell.x+4):
			var k := Vector2i(x,y)
			if routes.is_in_boundsv(k) and not routes.is_point_solid(k):
				var gap := p.distance_squared_to(routes.get_point_position(k))
				if gap<distance:
					nearest=k
					distance=gap
	return nearest

static func _player_reaches(grid: AStarGrid2D, start: Vector2i, p: Vector2) -> bool:
	var to:=nearest_cell(p,grid)
	return grid.is_in_boundsv(start) and grid.is_in_boundsv(to) and not grid.is_point_solid(start) and not grid.is_point_solid(to) and not grid.get_id_path(start,to).is_empty()

static func _player_prop_routes_ok(plan: Dictionary, grid: AStarGrid2D) -> bool:
	var start := nearest_cell(plan.entry,grid)
	if not _player_reaches(grid,start,plan.exit) or not _player_reaches(grid,start,plan.camp): return false
	for prop: Dictionary in plan.props:
		if prop_approach(grid,start,prop,plan)==Vector2.INF: return false
	return true

static func _add_dungeon_props(plan: Dictionary, seed_value: int, depth: int, attempt: int) -> void:
	var rng := _roll(seed_value,depth,11,attempt)
	var loot_rng := _roll(seed_value,depth,12,attempt)
	plan.props=plan.get("special_props",[]).duplicate(true)
	# IDs and loot are strictly preserved. Only the rare old object whose
	# entire footprint cannot clear the masonry is relocated.
	for cache: Dictionary in plan.containers:
		var chest := _legacy_prop_site(plan,"chest",rng.randi_range(0,7),cache.position,cache.id)
		if chest.is_empty(): continue
		cache.position=chest.position
		chest.cache_id=cache.id
		chest.loot=cache.loot.duplicate()
		plan.props.append(chest)
	for fixture: Dictionary in plan.fixtures:
		if fixture.kind!="brazier": continue
		var brazier := _legacy_prop_site(plan,"brazier",rng.randi_range(0,7),fixture.sill,fixture.id)
		if brazier.is_empty(): continue
		var delta:Vector2=brazier.position-fixture.sill
		fixture.sill=brazier.position
		fixture.position+=delta
		brazier.id="prop_"+String(fixture.id)
		brazier.breakable=false
		brazier.fixture_id=fixture.id
		brazier.interaction_position=fixture.position
		plan.props.append(brazier)
	# Validate against a second grid with initial enemy bodies occupied.
	var grid := route_grid(plan)
	var occupied_plan := plan.duplicate()
	occupied_plan.rocks = plan.rocks.duplicate()
	for spawn: Dictionary in plan.enemies:
		occupied_plan.rocks.append(Vector3(spawn.position.x,spawn.position.y,EnemyKind.clearance(spawn.sprite)))
	var occupied := route_grid(occupied_plan)
	var player_grid := player_route_grid(plan)
	# A handful of dense groupings instead of uniform scatter. Floor one is
	# deliberately a gallery of every asset; others keep their depth theme.
	var kinds: Array[String] = []
	var upper:bool=depth<2 if not plan.get("nine_floor_v1",false) else plan.environment==0
	var middle:bool=depth==2 if not plan.get("nine_floor_v1",false) else plan.environment==1
	var pool: Array = ["crate","barrel","crate","furniture","barrel","crate_stack_small","crate_stack_medium","barrel_side","barrel_stack","crate_stack_large","table_side","chair_broken","wardrobe_side","loom","bench_broken","stool_overturned","bookstand_damaged","crate_stack_four","barrel_stack_three","spindle"] if upper else ["urn","urn","sarcophagus","upright_sarcophagus","urn"]
	# Place larger stacks and long furniture first, then the smaller
	# silhouettes. The demo first floor includes all 21 additional
	# families alongside the five original chests and brazier.
	var limit:=DEMO_PROP_LIMIT if depth==0 else PROP_LIMIT
	if depth==0:
		kinds.assign(["crate_stack_large","barrel_stack","crate_stack_four","wardrobe_side","crate_stack_medium","barrel_stack_three","sarcophagus","table_side","loom","bench_broken","crate_stack_small","barrel_side","furniture","upright_sarcophagus","crate","barrel","urn","chair_broken","stool_overturned","bookstand_damaged","spindle"])
	elif depth==1:
		kinds.assign(["crate_stack_large","barrel_stack","crate_stack_four","wardrobe_side","crate_stack_medium","barrel_stack_three","table_side","loom","bench_broken","crate_stack_small","barrel_side","furniture","crate","barrel","chair_broken","stool_overturned","bookstand_damaged","spindle"])
	else:
		kinds.assign(["urn","sarcophagus","upright_sarcophagus","urn","sarcophagus","upright_sarcophagus"])
	if plan.get("progression",false):
		# Two monastery floors retain the wood/utility families. Catacombs
		# hold urns and coffins only; the deep cavern has sparse natural finds.
		if upper:
			kinds.assign(["crate_stack_large","barrel_stack","crate_stack_four","wardrobe_side","crate_stack_medium","barrel_stack_three","table_side","loom","bench_broken","crate_stack_small","barrel_side","furniture","crate","barrel","chair_broken","stool_overturned","bookstand_damaged","spindle"])
		elif middle:
			kinds.assign(["sarcophagus","upright_sarcophagus","sarcophagus","urn","urn","upright_sarcophagus","urn","sarcophagus","urn"])
			limit=20
		else:
			kinds.assign(["mineral_deposit","spider_cocoon","mineral_deposit","spider_cocoon"])
			if rng.randf()<.38: kinds.append("explorer_remains")
			pool=DEPTH_DESTRUCTIBLES
			limit=10
	# Already-visited plans must regenerate exactly, including their old
	# upright coffins and IDs. Only new themed floors use the revised pool.
	if plan.get("coffin_pool_v2",false):
		for i in kinds.size():
			if kinds[i]=="upright_sarcophagus": kinds[i]="sarcophagus"
		for i in pool.size():
			if pool[i]=="upright_sarcophagus": pool[i]="sarcophagus"
	while kinds.size()+plan.props.size()<limit:
		kinds.append(pool[rng.randi_range(0,pool.size()-1)])
	var clusters: Array[Vector2] = []
	for room: Vector2 in plan.rooms:
		clusters.append((room+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(100.,162.)).snapped(Vector2(2,2)))
	for i in kinds.size():
		if plan.props.size()>=limit: break
		var kind: String=kinds[i]
		var cluster: Vector2=clusters[(i/4+depth)%clusters.size()]
		# Each group occupies a small area around one room; when a cramped
		# cluster cannot fit a required item, spread to the next room.
		for tries in 180:
			var center: Vector2=cluster if tries<44 else clusters[(i/4+depth+tries/22)%clusters.size()]
			var p: Vector2=(center+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(10.,125. if tries<44 else 230.)).snapped(Vector2(2,2))
			var candidate:=_prop(kind,rng.randi_range(0,7),p,"",{},kind!="explorer_remains")
			if not _prop_clear(plan,candidate): continue
			candidate.id="decor_%02d_%s" % [i,kind]
			# Only consume the loot stream on an accepted position.
			plan.props.append(candidate)
			var changed := _mark_prop(grid,prop_bounds(candidate),ROUTE_RADIUS)
			var changed_occupied := _mark_prop(occupied,prop_bounds(candidate),ROUTE_RADIUS)
			var changed_player := _mark_prop(player_grid,prop_bounds(candidate),11.)
			if _prop_routes_ok(plan,grid,occupied) and _player_prop_routes_ok(plan,player_grid):
				candidate.loot=_prop_loot(kind,depth,loot_rng)
				break
			_undo_prop(grid,changed)
			_undo_prop(occupied,changed_occupied)
			_undo_prop(player_grid,changed_player)
			plan.props.pop_back()

# Admin-only placement uses the same physical footprints and freestanding
# rules, but protects the actual player's location and current enemy bodies.
# Supply the active (unbroken) object records; count is all-or-nothing and
# the caller persists the returned records and advances serial by count.
# Enemies may be live Devil objects or {"position":Vector2,"radius":float}.
static func spawn_destructibles(plan: Dictionary, existing_active: Array, player: Vector2, enemies: Array, seed_value: int, depth: int, serial: int, count := 5) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	if count<1 or count>20 or serial<0 or plan.is_empty() or plan.get("rooms",[]).is_empty(): return result
	var occupied_ids: Dictionary={}
	for prop:Dictionary in plan.get("props",[]):
		occupied_ids[prop.id]=true
	for prop:Dictionary in existing_active:
		occupied_ids[prop.id]=true
	for i in count:
		if occupied_ids.has("admin_prop_%d"%[serial+i]): return result
	var work:=plan.duplicate()
	work.erase("prop_boxes")
	work.props=existing_active.duplicate()
	work.enemies=[]
	for foe in enemies:
		var point:=Vector2.INF
		var radius:=18.
		if foe is Dictionary:
			if float(foe.get("hp",1.))<=0.: continue
			point=foe.get("position",foe.get("pos",Vector2.INF))
			radius=float(foe.get("radius",EnemyKind.clearance(foe.get("sprite",""))))
		elif foe is Object and is_instance_valid(foe):
			if float(foe.get("hp"))<=0.: continue
			point=foe.get("pos")
			radius=float(foe.get("radius"))
		elif foe is Vector2:
			point=foe
		elif foe is Vector3:
			point=Vector2(foe.x,foe.y)
			radius=foe.z
		if point.is_finite(): work.enemies.append({"position":point,"radius":radius})
	var grid:=player_route_grid(work)
	var start:=nearest_cell(player,grid)
	if not grid.is_in_boundsv(start) or grid.is_point_solid(start): return result
	var needed: Array[Vector2]=[]
	for p:Vector2 in [plan.entry,plan.exit,plan.camp]:
		if _player_reaches(grid,start,p): needed.append(p)
	# If combat/existing objects already divide the map, don't impose a
	# route that never existed. Only preserve connectivity already present.
	var entry_start:=nearest_cell(plan.entry,grid)
	var protect_exit:=_player_reaches(grid,entry_start,plan.exit)
	var protect_camp:=_player_reaches(grid,entry_start,plan.camp)
	var required_ids: Dictionary={}
	for prop:Dictionary in work.props:
		if prop_approach(grid,start,prop,work)!=Vector2.INF: required_ids[prop.id]=true
	var rng:=_roll(seed_value,depth,31,serial)
	var loot_rng:=_roll(seed_value,depth,32,serial)
	# Shuffle room order once per batch so the five objects normally go
	# to five different parts of the whole floor, not around the player.
	# In cramped/occupied rooms only, widen the search to other rooms.
	var rooms:Array=plan.rooms.duplicate()
	for j in range(rooms.size()-1,0,-1):
		var other:=rng.randi_range(0,j)
		var room:Vector2=rooms[j]
		rooms[j]=rooms[other]
		rooms[other]=room
	for i in count:
		var accepted:=false
		for tries in 180:
			var center:Vector2=rooms[i%rooms.size()] if tries<70 else rooms[rng.randi_range(0,rooms.size()-1)]
			var p:Vector2=(center+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(35.,160. if tries<40 else 270.)).snapped(Vector2(2,2))
			if tries<44 and rooms.any(func(room:Vector2):return room.distance_squared_to(p)<center.distance_squared_to(p)): continue
			var spawn_pool: Array=DESTRUCTIBLES+DEPTH_DESTRUCTIBLES if plan.get("progression",false) else DESTRUCTIBLES
			var kind:String=spawn_pool[rng.randi_range(0,spawn_pool.size()-1)]
			var candidate:=_prop(kind,rng.randi_range(0,7),p,"admin_prop_%d"%[serial+i],{},true)
			var box:=prop_bounds(candidate)
			if _box_gap(box,player)<35. or not _prop_clear(work,candidate): continue
			work.props.append(candidate)
			var changed:=_mark_prop(grid,box,11.)
			var safe:=true
			if protect_exit and not _player_reaches(grid,nearest_cell(plan.entry,grid),plan.exit): safe=false
			if protect_camp and not _player_reaches(grid,nearest_cell(plan.entry,grid),plan.camp): safe=false
			for target:Vector2 in needed:
				if not _player_reaches(grid,start,target): safe=false
			if safe:
				for prop:Dictionary in work.props:
					if prop.id!=candidate.id and not required_ids.has(prop.id): continue
					if prop_approach(grid,start,prop,work)==Vector2.INF:
						safe=false
						break
			if safe:
				candidate.loot=_prop_loot(kind,depth,loot_rng)
				required_ids[candidate.id]=true
				result.append(candidate)
				accepted=true
				break
			_undo_prop(grid,changed)
			work.props.pop_back()
		if not accepted: return []
	return result

# A conservative decorrelation stream adds a real diagonal masonry
# partition to sufficiently spacious chambers, never to gate walls or
# authored Boss-1. Use only a free wall slot, leaving all owner IDs stable.
static func add_diagonal_partition(plan:Dictionary,seed_value:int,depth:int)->bool:
	if plan.has("custom_floor") or not plan.has("floor_regions") or plan.has("diagonal_walls"):return false
	var slot:=-1
	for i in plan.walls.size():
		if plan.walls[i].position.x<-8000.:slot=i;break
	if slot<0:return false
	var rng:=_roll(seed_value,depth,0x6469)
	if rng.randf()>.72:return false
	var old:Rect2=plan.walls[slot]
	for attempt in 72:
		var region:Rect2=plan.floor_regions[rng.randi_range(0,plan.floor_regions.size()-1)]
		var safe:=region.grow(-104.)
		if not safe.has_area():continue
		var center:=Vector2(rng.randf_range(safe.position.x,safe.end.x),rng.randf_range(safe.position.y,safe.end.y)).snapped(Vector2(2,2))
		var angle:=PI*.25 if rng.randf()<.5 else -PI*.25
		var form:=Vector4(cos(angle),sin(angle),float(rng.randi_range(48,72)),10.)
		var box:=Diagonal.aabb(center,form)
		if not region.encloses(box.grow(34.)):continue
		if plan.walls.any(func(w:Rect2):return box.grow(30.).intersects(w)):continue
		if plan.get("special_rooms",[]).any(func(room:Dictionary):return room.bounds.intersects(box.grow(30.))):continue
		if plan.props.any(func(prop:Dictionary):return prop_bounds(prop).grow(26.).intersects(box)):continue
		if plan.rocks.any(func(rock:Vector3):return box.grow(rock.z+26.).has_point(Vector2(rock.x,rock.y))):continue
		if plan.enemies.any(func(foe:Dictionary):return box.grow(EnemyKind.clearance(foe.sprite)+40.).has_point(foe.position)):continue
		if (plan.get("gates",[])+plan.get("fixtures",[])).any(func(feature:Dictionary):return box.grow(50.).has_point(feature.position)):continue
		if box.grow(60.).has_point(plan.camp) or box.grow(50.).has_point(plan.entry) or box.grow(50.).has_point(plan.exit):continue
		plan.walls[slot]=box
		plan.diagonal_walls={slot:form}
		var route:=route_grid(plan)
		var occupied:=plan.duplicate()
		occupied.rocks=plan.rocks.duplicate()
		for spawn:Dictionary in plan.enemies:occupied.rocks.append(Vector3(spawn.position.x,spawn.position.y,EnemyKind.clearance(spawn.sprite)))
		if _prop_routes_ok(plan,route,route_grid(occupied)) and _player_prop_routes_ok(plan,player_route_grid(plan)):return true
		plan.walls[slot]=old
		plan.erase("diagonal_walls")
	return false

static func route_grid(plan: Dictionary, blocked_door := Vector2.INF, radius := ROUTE_RADIUS) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	var bounds:=bounds_for(plan)
	grid.region = Rect2i(Vector2i.ZERO, Vector2i(bounds.size / CELL))
	grid.cell_size = Vector2.ONE * CELL
	grid.offset = bounds.position
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	# Mark only the affected grid ranges instead of testing every cell
	# against every wall, rock and prop. Rect2's upper edge is exclusive.
	var inner := _grid_region(grid,bounds.grow(-radius))
	grid.fill_solid_region(grid.region,true)
	if plan.has("floor_regions"):
		for region:Rect2 in plan.floor_regions:
			grid.fill_solid_region(_grid_region(grid,region),false)
		# Footprint corners are already bounded by the authentic perimeter
		# walls; its exterior remains entirely unavailable to pathfinding.
	else:
		grid.fill_solid_region(inner,false)
	for i in plan.walls.size():
		var wall:Rect2=plan.walls[i]
		var form:Vector4=plan.get("diagonal_walls",{}).get(i,Vector4.ZERO)
		var area:=_grid_region(grid,wall.grow(radius))
		if form.z<=0.:
			grid.fill_solid_region(area,true)
		else:
			var local_box:=Diagonal.local_box(form).grow(radius)
			for y in range(area.position.y,area.end.y):
				for x in range(area.position.x,area.end.x):
					var cell:=Vector2i(x,y)
					if local_box.has_point(Diagonal.local(grid.get_point_position(cell),wall,form)):grid.set_point_solid(cell,true)
	for rock: Vector3 in plan.rocks:
		_mark_circle(grid,Vector2(rock.x,rock.y),rock.z+radius)
	if plan.get("has_regent",false):
		var area:=_grid_region(grid,Rect2(North.REGENT+Vector2(-360,-160),Vector2(720,312)).grow(radius))
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var cell:=Vector2i(x,y)
				var point:=grid.get_point_position(cell)
				if North.resolve(point,radius).distance_squared_to(point)>.01:grid.set_point_solid(cell,true)
	if blocked_door != Vector2.INF:
		_mark_circle(grid,blocked_door,75.)
	var boxes: Array = plan.get("prop_boxes",prop_boxes(plan.get("props",[])))
	for box: Rect2 in boxes:
		grid.fill_solid_region(_grid_region(grid,box.grow(radius)),true)
	return grid

static func _grid_region(grid: AStarGrid2D, box: Rect2) -> Rect2i:
	var first := Vector2i(((box.position-grid.offset)/grid.cell_size).ceil())
	var end := Vector2i(((box.end-grid.offset)/grid.cell_size).ceil())
	return Rect2i(first,end-first).intersection(grid.region)

static func _mark_circle(grid: AStarGrid2D, center: Vector2, radius: float) -> void:
	if radius<=0.: return
	var area := _grid_region(grid,Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.))
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var cell := Vector2i(x,y)
			if grid.get_point_position(cell).distance_to(center)<radius:
				grid.set_point_solid(cell,true)

# Independent reversible stamp uses the same range and strict distance
# predicate as route_grid's full occupancy construction.
static func _mark_circle_delta(grid:AStarGrid2D,center:Vector2,radius:float)->Array[Vector2i]:
	var changed:Array[Vector2i]=[]
	if radius<=0.:return changed
	var area:=_grid_region(grid,Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.))
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var cell:=Vector2i(x,y)
			if not grid.is_point_solid(cell) and grid.get_point_position(cell).distance_to(center)<radius:
				grid.set_point_solid(cell,true);changed.append(cell)
	return changed

static func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(((p - BOUNDS.position) / CELL).round())

static func _valid(plan: Dictionary) -> bool:
	if plan.walls.size() != WALL_LIMIT or plan.rocks.size() > ROCK_LIMIT or plan.containers.is_empty():
		return false
	for wall: Rect2 in plan.walls:
		if not wall.has_area():
			return false
	for prop:Dictionary in plan.get("special_props",[]):
		var box:=prop_bounds(prop)
		for point:Vector2 in [box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
			if not inside_floor(plan,point):return false
		if prop.kind!="cell_bars" and plan.walls.any(func(w):return box.grow(5.).intersects(w)):return false
	var routes := route_grid(plan)
	var start := cell_at(plan.entry)
	var destinations := [plan.exit, plan.camp]
	if plan.get("irregular_v1",false):
		for room:Vector2 in plan.rooms:
			var nearest:=nearest_cell(room,routes)
			if not _route_reaches(routes,start,routes.get_point_position(nearest)):return false
	for site: Dictionary in plan.enemies + plan.containers:
		destinations.append(site.position)
	for destination: Vector2 in destinations:
		if routes.get_id_path(start, cell_at(destination)).is_empty():
			return false
	# Stairs remain reachable when enemy bodies occupy their initial positions.
	var occupied := plan.duplicate()
	occupied.rocks = plan.rocks.duplicate()
	for spawn: Dictionary in plan.enemies:
		occupied.rocks.append(Vector3(spawn.position.x, spawn.position.y, EnemyKind.clearance(spawn.sprite)))
	return not route_grid(occupied).get_id_path(start, cell_at(plan.exit)).is_empty()
