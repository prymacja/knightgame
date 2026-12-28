extends SceneTree
const L=preload("res://expedition/layout.gd")
const Cache=preload("res://expedition/floor_plan_cache.gd")
const Furniture=preload("res://expedition/dungeon_light_furniture.gd")
const World=preload("res://world_view.gd")
const MASK:=(1<<9)-1
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frame()->void:
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func key(code:Key,pressed:bool)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true)
func hold_motion(pressed:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=KEY_D;event.pressed=pressed;Input.parse_input_event(event)
func uncached_nearest(p:Vector2,grid:AStarGrid2D)->Vector2i:
	var cell:=Vector2i(((p-grid.offset)/grid.cell_size).round())
	var nearest:=cell;var distance:=INF
	for y in range(cell.y-3,cell.y+4):
		for x in range(cell.x-3,cell.x+4):
			var k:=Vector2i(x,y)
			if grid.is_in_boundsv(k) and not grid.is_point_solid(k):
				var gap:=p.distance_squared_to(grid.get_point_position(k))
				if gap<distance:nearest=k;distance=gap
	return nearest
func equal_grid(a:AStarGrid2D,b:AStarGrid2D)->bool:
	if a.region!=b.region:return false
	for y in range(a.region.position.y,a.region.end.y):
		for x in range(a.region.position.x,a.region.end.x):
			var p:=Vector2i(x,y)
			if a.is_point_solid(p)!=b.is_point_solid(p):return false
	return true
func geometry()->void:
	var rng:=RandomNumberGenerator.new();rng.seed=612
	for depth in [0,4,8]:
		var plan:=L.generate(42,depth,true,false,true,true,true,true,depth<3,true,true,true)
		var grid:=L.player_route_grid(plan);var exact:=true
		for i in 2000:
			# Include fractional half-cell ties, outside cells and blocked cells.
			var p:=grid.offset+Vector2(rng.randi_range(-12,grid.region.size.x*4+12),rng.randi_range(-12,grid.region.size.y*4+12))*grid.cell_size*.25
			exact=exact and L.nearest_cell(p,grid)==uncached_nearest(p,grid)
		check(exact,"Floor %d nearest-cell scan exact for 2,000 sampled/tie points"%(depth+1))
		var occupied_plan:=plan.duplicate();occupied_plan.rocks=plan.rocks.duplicate()
		var occupied:=L.route_grid(occupied_plan);var same:=true
		for i in 24:
			var area:=L.bounds_for(plan);var p:=Vector2(rng.randf_range(area.position.x,area.end.x),rng.randf_range(area.position.y,area.end.y))
			if i%3==0:p=plan.entry+Vector2(i,0)
			var radius:=rng.randf_range(11.,45.)
			var delta:=L._mark_circle_delta(occupied,p,radius+L.ROUTE_RADIUS)
			occupied_plan.rocks.append(Vector3(p.x,p.y,radius))
			var rebuilt:=L.route_grid(occupied_plan)
			same=same and equal_grid(occupied,rebuilt)
			if i%2:
				L._undo_prop(occupied,delta);occupied_plan.rocks.pop_back()
				same=same and equal_grid(occupied,L.route_grid(occupied_plan))
		check(same,"Floor %d: 24 incremental body stamps and 12 rollbacks equal full native grid"%(depth+1))
func reset_cache(cache:Cache,cardinals:int=MASK,overrides:Dictionary={})->void:
	cache.reset(42,MASK,0,MASK,MASK,MASK,MASK,7,MASK,MASK,overrides,cardinals)
func cache_isolation()->void:
	var cache:=Cache.new();reset_cache(cache)
	for index in [0,1,2]:cache.obtain(index)
	var zero:Dictionary=cache.plans[0];var one:Dictionary=cache.plans[1];var two:Dictionary=cache.plans[2]
	reset_cache(cache,MASK^(1<<1))
	check(cache.ready(0) and is_same(cache.plans[0],zero) and cache.ready(2) and is_same(cache.plans[2],two) and not cache.ready(1),"Historical geometry flag invalidates only its own floor")
	var historical:=cache.obtain(1)
	check(historical==L.generate(42,1,true,false,true,true,true,true,true,true,true,false) and cache.plans[1]!=one,"Changed floor regenerates exact historical recipe")
	reset_cache(cache,MASK^(1<<1),{2:777})
	check(cache.ready(0) and is_same(cache.plans[0],zero) and cache.ready(1) and not cache.ready(2),"Per-floor reseed preserves untouched prefetched dictionary identities")
	cache.request(2);reset_cache(cache,MASK^(1<<1),{2:888})
	while cache.task_id!=-1:cache.collect();await process_frame
	check(not cache.ready(2) and cache.ready(0),"Old in-flight recipe never publishes after a reseed")
	check(cache.obtain(2)==L.generate(888,2,true,false,true,true,true,true,true,true,true,true),"Replacement seed returns exact plan")
	var flags:=Cache.GEOMETRY_DIAGONAL|Cache.GEOMETRY_LIGHTS
	cache.request_geometry(0,flags)
	while cache.task_id!=-1:cache.collect();await process_frame
	var fixed:Dictionary=cache.prepared_geometry[0].plan
	check(cache.geometry_ready(0,flags) and not cache.geometry_ready(0,Cache.GEOMETRY_LIGHTS),"Prepared geometry additionally keys both decoration flags")
	cache.request_geometry(2,flags)
	reset_cache(cache,MASK^(1<<1),{2:999})
	while cache.task_id!=-1:cache.collect();await process_frame
	check(not cache.geometry_ready(2,flags) and cache.geometry_ready(0,flags) and is_same(cache.prepared_geometry[0].plan,fixed),"Stale in-flight decorated geometry rejected; other prepared floor remains exact")
	cache.close()
func wait_floor(demo,index:int)->bool:
	var started:=Time.get_ticks_msec()
	while not demo._in_floor() or demo.stage.depth!=index or demo.loading_floor:
		if Time.get_ticks_msec()-started>60000:return false
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await frame()
	return true
func run()->void:
	geometry();await cache_isolation()
	change_scene_to_file("res://game_flow.tscn");await frame();await frame();var flow=current_scene
	flow.open_destination("expedition");await frame();var demo=flow.active
	demo.store.directory="user://floor-prefetch-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frame();demo._open_surface("world");await frame();var world=demo.stage
	var start:Vector2=world.player;var samples:Array[float]=[];var before:=Time.get_ticks_usec()
	hold_motion(true)
	for i in 90:
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await frame();var now:=Time.get_ticks_usec();samples.append(float(now-before)/1000.);before=now
	hold_motion(false)
	var deadline:=Time.get_ticks_msec()+10000
	while not demo.plan_cache.ready(0) and Time.get_ticks_msec()<deadline:await frame()
	check(demo.stage==world and world.player.distance_to(start)>1.,"Actual keyboard travel remains active while predictive entrance preparation runs")
	check(demo.plan_cache.ready(0) and demo.plan_cache.plans.size()==1 and (demo.plan_cache.task_id==-1 or demo.plan_cache.job.floor_index==0),"World Map prepares exact entrance but no wasteful distant floors")
	samples.sort();print("Moving world frame intervals ms median/p95/max ",samples[45]," / ",samples[85]," / ",samples[-1])
	var raw:Dictionary=demo.plan_cache.obtain(0)
	check(raw==L.generate(42,0,true,false,true,true,true,true,true,true,true,true,true),"Prefetched entrance is the unchanged seeded raw layout")
	var flags:=Cache.GEOMETRY_DIAGONAL|Cache.GEOMETRY_LIGHTS
	var before_geometry:Dictionary=demo.run.floors.duplicate(true)
	deadline=Time.get_ticks_msec()+10000
	while not demo.plan_cache.geometry_ready(0,flags) and Time.get_ticks_msec()<deadline:
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await frame()
	var expected:=raw.duplicate(true)
	L.add_diagonal_partition(expected,42,0)
	Furniture.apply(expected,{"dungeon_lights_camps_v1":true,"bandit_fires_initialized":true},42,0)
	var geometry:Dictionary=demo.plan_cache.obtain_geometry(0,flags)
	check(geometry==expected and demo.run.floors==before_geometry,"World idle worker prepares exact real masonry and fixtures without creating saved visit/prelit state")
	geometry.clear()
	check(demo.plan_cache.obtain_geometry(0,flags)==expected and demo.plan_cache.obtain(0)==raw,"Prepared geometry copy and raw immutable cache are independent")
	var hits:int=demo.plan_cache.geometry_hits
	var gate:Dictionary=world.landmarks.filter(func(v):return v.destination=="dungeon")[0]
	world.player=world.region.valid_arrival(gate.position);world._update_camera()
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await frame();await frame()
	var approach_ok:bool=demo.run.location=="monastery" and not demo._in_floor() and demo.run.floors==before_geometry
	if approach_ok:
		demo.stage.player=demo.stage.landmarks[0].position
		demo.stage._update_camera()
		key(KEY_SPACE,true);key(KEY_SPACE,false)
	var entered:=await wait_floor(demo,0) if approach_ok else false
	check(entered,"Actual World Map and monastery entrance gates consume the precomputed dungeon without premature floor visits")
	if not entered:quit(failures+1);return
	check(demo.plan_cache.obtain(0)==raw and demo.run.depth==0 and demo.plan_cache.geometry_hits==hits+1,"Real entry consumes prepared geometry and cannot mutate cached raw layout")
	check(demo.stage.floor_state.get("bandit_fires_initialized",false),"First real entry alone initializes actual prelit camp ledger")
	var extinguished:=""
	for fixture:Dictionary in demo.stage.plan.fixtures:
		if fixture.get("prelit",false):extinguished=fixture.id;break
	check(not extinguished.is_empty(),"Seed has a genuine camp fixture for persistent extinguishing witness")
	if not extinguished.is_empty():demo.stage.floor_state.lit_fixtures.erase(extinguished)
	deadline=Time.get_ticks_msec()+10000
	while not demo.plan_cache.ready(1) and Time.get_ticks_msec()<deadline:await frame()
	check(demo.plan_cache.ready(1) and not demo.plan_cache.ready(8),"While Floor 1 is active only the next actionable floor is prepared")
	demo._request_floor(1);check(await wait_floor(demo,1),"Actual next-floor request uses prepared adjacent plan")
	var checkpoint:bool=demo.checkpoint();demo._show_slots();await frame();demo._resume_slot(1,true)
	check(checkpoint and await wait_floor(demo,1),"Real save/resume preserves generated floor identity and progress")
	demo._request_floor(0,"exit")
	check(await wait_floor(demo,0),"Actual ascent revisits the originally prepared floor")
	check(not demo.stage.floor_state.lit_fixtures.has(extinguished) and demo.stage.floor_state.get("bandit_fires_initialized",false),"Cached geometry cannot relight an extinguished saved camp")
	print("Floor prefetch audit: ",checks," checks, ",failures," failures");quit(failures)
