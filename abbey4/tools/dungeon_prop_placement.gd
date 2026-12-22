extends SceneTree
## Validates the additive prop pass independently of scenes / rendering.
## godot --headless --path abbey4 --script res://tools/dungeon_prop_placement.gd
## Optional -- START COUNT shards the default 100-seed matrix.

const Layout = preload("res://expedition/layout.gd")
var failures := 0
var layouts := 0
var prop_total := 0
var snapped := 0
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
	if props.size()<20 or props.size()>Layout.PROP_LIMIT:
		_fail(seed_value,depth,"insufficient props or shader capacity exceeded: "+str(props.size()))
	var copy := plan.duplicate()
	copy.erase("props")
	if copy!=_legacy(seed_value,depth):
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
		for wall: Rect2 in plan.walls:
			if wall.intersects(box):
				_fail(seed_value,depth,"prop overlaps wall: "+prop.id)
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
		if prop.wall_index>=0:
			snapped+=1
			var wall: Rect2=plan.walls[prop.wall_index]
			var n: Vector2=prop.wall_normal
			var gap:=0.
			if n==Vector2.DOWN: gap=box.position.y-wall.end.y
			elif n==Vector2.UP: gap=wall.position.y-box.end.y
			elif n==Vector2.RIGHT: gap=box.position.x-wall.end.x
			elif n==Vector2.LEFT: gap=wall.position.x-box.end.x
			else: _fail(seed_value,depth,"invalid wall normal")
			if gap<1.99 or gap>4.01 or heading%2!=0:
				_fail(seed_value,depth,"snapped prop not flush/cardinal: "+prop.id+" gap="+str(gap))
		elif prop.kind=="upright_sarcophagus":
			_fail(seed_value,depth,"upright coffin not anchored to wall")
	if cache_ids.size()!=plan.containers.size() or fixture_ids.size()!=plan.fixtures.filter(func(f): return f.kind=="brazier").size():
		_fail(seed_value,depth,"missing original cache or brazier")
	var required: Array = Layout.PROP_KINDS if depth==0 else (["crate","barrel","chest","furniture","brazier"] if depth==1 else ["chest","urn","sarcophagus","upright_sarcophagus","brazier"])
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

func _initialize() -> void:
	var seeds: Array[int]=[]
	for i in 96: seeds.append(i)
	seeds.append_array([-2147483648,2147483647,-15,1337])
	var args:=OS.get_cmdline_user_args()
	var start:=args[0].to_int() if args.size()>0 else 0
	var count:=args[1].to_int() if args.size()>1 else seeds.size()
	for i in range(start,mini(start+count,seeds.size())):
		for depth in Layout.FLOOR_COUNT: _audit(seeds[i],depth)
		if (i-start+1)%10==0: print("Checked ",i-start+1," seeds, ",failures," failures")
	print("Checked ",layouts," layouts; ",prop_total," props; minimum ",least,"; ",snapped," snapped. Facings: ",facings,"; kinds: ",kinds_total)
	print("Prop placement failures: ",failures)
	quit(failures)
