extends SceneTree
## Validates the additive prop pass independently of scenes / rendering.
## godot --headless --path abbey4 --script res://tools/dungeon_prop_placement.gd
## Optional -- START COUNT shards the default 100-seed matrix.

const Layout = preload("res://expedition/layout.gd")
var failures := 0
var layouts := 0
var prop_total := 0
var relocated := 0
var admin_total := 0
var admin_rooms_total := 0
var min_admin_rooms := 5
var least := Layout.PROP_LIMIT
var facings := {}
var kinds_total := {}

func _fail(seed_value: int, depth: int, message: String) -> void:
	failures+=1
	print("FAIL seed=",seed_value," depth=",depth," ",message)

func _legacy(seed_value: int, depth:int) -> Dictionary:
	for attempt in 16:
		var plan := Layout._layout(Layout._roll(seed_value,depth,1,attempt))
		Layout._populate(plan,seed_value,depth,attempt)
		if Layout._valid(plan) and Layout._add_wall_features(plan,Layout._roll(seed_value,depth,7,attempt)):
			return plan
	return {}

func _audit(seed_value: int, depth: int) -> void:
	var plan := Layout.generate(seed_value,depth)
	if plan.is_empty():
		_fail(seed_value,depth,"floor unavailable")
		return
	layouts+=1
	var props: Array = plan.props
	prop_total+=props.size()
	least=mini(least,props.size())
	if props.size()<20 or props.size()>(Layout.DEMO_PROP_LIMIT if depth==0 else Layout.PROP_LIMIT):
		_fail(seed_value,depth,"insufficient props or shader capacity exceeded: "+str(props.size()))
	var copy := plan.duplicate(true)
	copy.erase("props")
	var legacy:=_legacy(seed_value,depth)
	# Only a genuinely wall-adjacent legacy object may move; its ID,
	# payload, geometry records and all other fixtures stay unchanged.
	for i in copy.containers.size():
		var old:Dictionary=legacy.containers[i]
		var current:Dictionary=copy.containers[i]
		if current.position==old.position: continue
		var can_remain:=false
		for heading in 8:
			var old_box:=Layout.prop_bounds(Layout._prop("chest",heading,old.position,"",{}))
			can_remain=can_remain or Layout._freestanding(legacy,old_box)
		if can_remain or current.id!=old.id or current.loot!=old.loot:
			_fail(seed_value,depth,"unnecessary legacy chest movement")
		current.position=old.position
		relocated+=1
	for i in copy.fixtures.size():
		var old:Dictionary=legacy.fixtures[i]
		var current:Dictionary=copy.fixtures[i]
		if current.sill==old.sill and current.position==old.position: continue
		var old_box:=Layout.prop_bounds(Layout._prop("brazier",0,old.sill,"",{}))
		if current.kind!="brazier" or old.kind!="brazier" or current.id!=old.id or Layout._freestanding(legacy,old_box) or current.position-old.position!=current.sill-old.sill:
			_fail(seed_value,depth,"unnecessary or inconsistent legacy fixture movement")
		current.position=old.position
		current.sill=old.sill
		relocated+=1
	if copy!=legacy:
		_fail(seed_value,depth,"existing room/enemy/cache/fixture geometry was re-rolled")
	if depth==0 and plan!=Layout.generate(seed_value,depth):
		_fail(seed_value,depth,"first-floor props not reproducible")
	var seen := {}
	var kinds := {}
	var cache_ids := {}
	var fixture_ids := {}
	for i in props.size():
		var prop: Dictionary=props[i]
		var box := Layout.prop_bounds(prop)
		var heading: int=prop.heading
		if heading<0 or heading>7 or prop.half_size!=Layout.prop_half_size(prop.kind,heading):
			_fail(seed_value,depth,"bad footprint/orientation: "+prop.id)
		if prop.position!=prop.position.snapped(Vector2(2,2)):
			_fail(seed_value,depth,"not aligned to native grid: "+prop.id)
		if seen.has(prop.id):
			_fail(seed_value,depth,"duplicate id "+prop.id)
		seen[prop.id]=true
		kinds[prop.kind]=true
		kinds_total[prop.kind]=int(kinds_total.get(prop.kind,0))+1
		facings[heading]=int(facings.get(heading,0))+1
		if not Layout.BOUNDS.encloses(box):
			_fail(seed_value,depth,"out of bounds: "+prop.id)
		if not Layout._freestanding(plan,box):
			_fail(seed_value,depth,"prop too close to wall: "+prop.id)
		if prop.max_hits!=Layout.prop_max_hits(prop.kind):
			_fail(seed_value,depth,"bad prop durability: "+prop.id)
		if prop.max_hits>1:
			var amount:=0
			for n in prop.loot.values(): amount+=int(n)
			if amount<prop.max_hits: _fail(seed_value,depth,"stack loot not scaled: "+prop.id)
		for rock: Vector3 in plan.rocks:
			if Layout._box_gap(box,Vector2(rock.x,rock.y))<rock.z:
				_fail(seed_value,depth,"prop overlaps rock: "+prop.id)
		for foe: Dictionary in plan.enemies:
			if Layout._box_gap(box,foe.position)<(26. if foe.sprite=="dragon" else 18.):
				_fail(seed_value,depth,"prop overlaps initial enemy: "+prop.id)
		for j in range(i):
			if box.intersects(Layout.prop_bounds(props[j])):
				_fail(seed_value,depth,"two prop footprints overlap: "+prop.id+" "+props[j].id)
		if prop.breakable and (prop.loot.is_empty() or prop.loot.values().any(func(amount): return amount<=0)):
			_fail(seed_value,depth,"empty destructible loot: "+prop.id)
		if prop.has("cache_id"):
			cache_ids[prop.cache_id]=true
			var found:=false
			for cache: Dictionary in plan.containers:
				if cache.id==prop.cache_id and cache.position==prop.position and cache.loot==prop.loot and cache.id==prop.id:
					found=true
			if not found or prop.kind!="chest":
				_fail(seed_value,depth,"legacy chest identity, center, loot not preserved")
		if prop.has("fixture_id"):
			fixture_ids[prop.fixture_id]=true
			var found:=false
			for fixture: Dictionary in plan.fixtures:
				if fixture.id==prop.fixture_id and fixture.sill==prop.position and fixture.kind=="brazier":
					found=true
			if not found or prop.breakable:
				_fail(seed_value,depth,"brazier lost its fixture identity or is breakable")
		if prop.wall_index>=0 or prop.wall_normal!=Vector2.ZERO:
			_fail(seed_value,depth,"wall-snapped prop not disabled: "+prop.id)
	if cache_ids.size()!=plan.containers.size() or fixture_ids.size()!=plan.fixtures.filter(func(f): return f.kind=="brazier").size():
		_fail(seed_value,depth,"missing original cache or brazier")
	var required: Array = Layout.PROP_KINDS if depth==0 else (["crate","barrel","chest","furniture","brazier","crate_stack_small","crate_stack_medium","crate_stack_large","barrel_side","barrel_stack","table_side","chair_broken","wardrobe_side","loom","bench_broken","stool_overturned","bookstand_damaged","crate_stack_four","barrel_stack_three","spindle"] if depth==1 else ["chest","urn","sarcophagus","upright_sarcophagus","brazier"])
	for kind in required:
		if not kinds.has(kind):
			_fail(seed_value,depth,"mandatory theme missing "+kind)
	var grid := Layout.route_grid(plan)
	var occupied_plan := plan.duplicate()
	occupied_plan.rocks = plan.rocks.duplicate()
	for spawn: Dictionary in plan.enemies:
		occupied_plan.rocks.append(Vector3(spawn.position.x,spawn.position.y,26. if spawn.sprite=="dragon" else 18.))
	var occupied := Layout.route_grid(occupied_plan)
	if not Layout._prop_routes_ok(plan,grid,occupied):
		_fail(seed_value,depth,"prop blocks route or interaction approach")
	var player := Layout.player_route_grid(plan)
	if not Layout._player_prop_routes_ok(plan,player):
		_fail(seed_value,depth,"prop blocks actual padded player route or interaction approach")
	# Admin batch uses the current player coordinate and active props.
	# Spawn at a reachable gate cell, not a fictional open map.
	var p:=player.get_point_position(Layout.nearest_cell(plan.entry,player))
	var before:=plan.duplicate(true)
	var added:=Layout.spawn_destructibles(plan,props,p,plan.enemies,seed_value,depth,100)
	admin_total+=added.size()
	if added.size()!=5:
		_fail(seed_value,depth,"admin spawn failed on a fresh floor")
	if plan!=before:
		_fail(seed_value,depth,"admin spawn mutated source floor")
	var merged:=props.duplicate()
	var admin_rooms:Dictionary={}
	for i in added.size():
		var prop:Dictionary=added[i]
		var box:=Layout.prop_bounds(prop)
		var room_index:=-1
		var distance:=INF
		for room in plan.rooms.size():
			var d:float=plan.rooms[room].distance_squared_to(prop.position)
			if d<distance:
				distance=d
				room_index=room
		admin_rooms[room_index]=true
		if prop.id!="admin_prop_%d"%[100+i] or not prop.breakable or prop.loot.is_empty() or prop.kind=="brazier" or prop.max_hits!=Layout.prop_max_hits(prop.kind):
			_fail(seed_value,depth,"invalid admin prop "+prop.id)
		if not Layout._freestanding(plan,box) or Layout._box_gap(box,p)<35.:
			_fail(seed_value,depth,"admin prop too close to wall or player")
		var active:=plan.duplicate()
		active.props=merged
		if not Layout._prop_clear(active,prop):
			_fail(seed_value,depth,"admin prop overlaps active obstacles")
		merged.append(prop)
	admin_rooms_total+=admin_rooms.size()
	min_admin_rooms=mini(min_admin_rooms,admin_rooms.size())
	var updated:=plan.duplicate()
	updated.props=merged
	if not Layout._player_prop_routes_ok(updated,Layout.player_route_grid(updated)):
		_fail(seed_value,depth,"admin batch invalidates padded routes")
	if not Layout.spawn_destructibles(updated,merged,p,plan.enemies,seed_value,depth,100).is_empty():
		_fail(seed_value,depth,"admin spawn reused an allocated serial")

func _initialize() -> void:
	var seeds: Array[int]=[]
	for i in 96: seeds.append(i)
	seeds.append_array([-2147483648,2147483647,-15,1337])
	var args:=OS.get_cmdline_user_args()
	var start:=args[0].to_int() if args.size()>0 else 0
	var count:=args[1].to_int() if args.size()>1 else seeds.size()
	for i in range(start,mini(start+count,seeds.size())):
		for depth in Layout.LEGACY_FLOOR_COUNT: _audit(seeds[i],depth)
		if (i-start+1)%10==0: print("Checked ",i-start+1," seeds, ",failures," failures")
	print("Checked ",layouts," layouts; ",prop_total," props; minimum ",least,"; ",relocated," legacy relocations, ",admin_total," admin props across ",admin_rooms_total," room batches (at least ",min_admin_rooms," rooms per batch). Facings: ",facings,"; kinds: ",kinds_total)
	print("Prop placement failures: ",failures)
	quit(failures)
