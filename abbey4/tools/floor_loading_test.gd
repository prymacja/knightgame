extends SceneTree
const Layout=preload("res://expedition/layout.gd")
const Art=preload("res://painting.gd")
var failures:=0
func check(ok:bool, words:String)->void:
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	var demo=flow.active
	demo.store.directory="user://floor-loading-test"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	check(demo.plan_cache.enabled and (demo.plan_cache.task_id!=-1 or demo.plan_cache.ready(0)),"New run prefetches floor one before entering the dungeon")
	# Exercise an actual cold interactive transition, including its modal.
	demo.plan_cache.clear()
	demo._request_floor(0)
	check(demo.loading_floor and demo.suspended and is_instance_valid(demo.dialog),"Cold entry displays loading modal without synchronously generating layout")
	var frame_count:=0
	var deadline:=Time.get_ticks_msec()+10000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:
		frame_count+=1
		await process_frame
	check(frame_count>0 and not demo.loading_floor and demo._in_floor(),"Interactive floor entry advances frames and completes")
	var stage=demo.stage
	stage.set_physics_process(false)
	check(demo.plan_cache.ready(0),"Visited layout retained in cache")
	check(stage.painting.tiles.get_viewport().size==Vector2i(Layout.BOUNDS.size*.5),"Generated floor pigment is cropped to its true native bounds")
	check(stage.painting.tiles.relief.get_viewport().size==Vector2i(Layout.BOUNDS.size*.5),"Generated relief uses the same cropped native extent")
	check(stage.light.get_shader_parameter("flagstone_bounds")==Vector4(Layout.BOUNDS.position.x,Layout.BOUNDS.position.y,Layout.BOUNDS.size.x,Layout.BOUNDS.size.y),"Shader sampling is registered to the cropped world rect")
	var oracle_ok:=true
	for radius:int in stage.grids:
		var grid:AStarGrid2D=stage.grids[radius]
		for y in grid.region.size.y:
			for x in grid.region.size.x:
				var cell:=Vector2i(x,y)
				var point:=grid.get_point_position(cell)
				if grid.is_point_solid(cell)!=(point.distance_to(stage._resolve(point,radius+.35))>.1): oracle_ok=false
	check(oracle_ok,"Fast navigation grids exactly equal full collision solver across all enemy grid cells")
	# Runtime enemy types can introduce a new radius after the first room
	# grids have already been created. Exercise the exact production setup
	# path, report its one-time cost, and prove that its grid remains the same
	# set of collision decisions as the full solver.
	for creature:String in ["small_demon","bandit","drake"]:
		var enemy=stage.Devil.new()
		var prior_radii:Array=stage.grids.keys()
		var started:=Time.get_ticks_usec()
		stage._configure_enemy(enemy,creature)
		var configured_ms:=float(Time.get_ticks_usec()-started)/1000.
		var radius:=int(enemy.radius)
		var kind:="Warm" if prior_radii.has(radius) else "Cold"
		print(kind," enemy setup / navigation prewarm ",creature," radius ",radius,": ",snappedf(configured_ms,.01)," ms")
		check(stage.grids.has(radius),creature+" navigation radius is prewarmed during setup")
		if not stage.grids.has(radius):continue
		var exact:=true
		var grid:AStarGrid2D=stage.grids[radius]
		for y in grid.region.size.y:
			for x in grid.region.size.x:
				var cell:=Vector2i(x,y)
				var point:=grid.get_point_position(cell)
				if grid.is_point_solid(cell)!=(point.distance_to(stage._resolve(point,float(radius)+.35))>.1):
					exact=false
		check(exact,creature+" prewarmed grid matches full collision solver")
		var grid_count:int=stage.grids.size()
		var warm=stage.Devil.new()
		started=Time.get_ticks_usec()
		stage._configure_enemy(warm,creature)
		print("Warm enemy setup ",creature,": ",snappedf(float(Time.get_ticks_usec()-started)/1000.,.01)," ms")
		check(stage.grids.size()==grid_count,creature+" repeated spawn reuses its prewarmed radius")
	# The worker cache owns raw accepted layouts; Floor.configure applies
	# the deterministic rare-chest/loot revision to its private copy.
	var original:=Layout.generate(42,0,true,false,true,true,true,true,true,true,true,true,true)
	var live_original:Dictionary=stage.plan.duplicate(true)
	var expected_live:Dictionary=original.duplicate(true)
	var expected_state:Dictionary=stage.floor_state.duplicate(true)
	if expected_state.get("diagonal_masonry_v1",false):Layout.add_diagonal_partition(expected_live,42,0)
	preload("res://expedition/dungeon_light_furniture.gd").apply(expected_live,expected_state,42,0)
	for source:Dictionary in expected_state.get("dungeon_fauna",[]):
		expected_live.enemies.append(source.duplicate(true))
	Layout.apply_loot_rules(expected_live,expected_state,42,0)
	preload("res://expedition/chest_keys.gd").prepare(expected_live,expected_state,42,0)
	check(live_original==expected_live,"Cold entry matches the exact deterministic post-layout geometry, fixtures, fauna and loot policy without modifying the worker plan")
	var route:=Layout.route_grid(original,original.doorways[0])
	var route_ok:=true
	var boxes:=Layout.prop_boxes(original.props)
	for y in route.region.size.y:
		for x in route.region.size.x:
			var cell:=Vector2i(x,y)
			var at:=route.get_point_position(cell)
			var blocked:=at.distance_to(original.doorways[0])<75. or not Layout._clear(at,Layout.ROUTE_RADIUS,original.walls,original.rocks,original)
			if not blocked:
				for box:Rect2 in boxes:
					if box.grow(Layout.ROUTE_RADIUS).has_point(at): blocked=true; break
			if route.is_point_solid(cell)!=blocked: route_ok=false
	check(route_ok,"Range-stamped generator grid exactly matches per-cell collision and blocked-door oracle")
	var clone:Dictionary=demo.plan_cache.obtain(0)
	clone.props.clear()
	check(demo.plan_cache.obtain(0)==original,"Cached plans are deep copies; runtime edits cannot pollute revisits")
	var mask_ok:=true
	for sheet:Texture2D in Art.BAKED_MASKS:
		var pixels:=sheet.get_image()
		if pixels.is_compressed(): pixels.decompress()
		var rebuilt:=BitMap.new()
		rebuilt.create_from_image_alpha(pixels,.13)
		if rebuilt.convert_to_image().get_data()!=Art.BAKED_MASKS[sheet].convert_to_image().get_data(): mask_ok=false
	check(mask_ok,"Baked contact masks exactly equal fresh imported-sprite alpha masks")
	deadline=Time.get_ticks_msec()+10000
	while not demo.plan_cache.ready(1) and Time.get_ticks_msec()<deadline:
		await process_frame
	check(demo.plan_cache.ready(1),"Next floor generation completes while current floor remains active")
	var old_weather=flow.shared_weather
	var tick:=Time.get_ticks_msec()
	demo._request_floor(1)
	check(not demo.loading_floor and demo.run.depth==1,"Warm next-floor transition uses cached data synchronously")
	print("Warm transition CPU milliseconds: ",Time.get_ticks_msec()-tick)
	check(old_weather==flow.shared_weather,"Invariant weather texture page survives floor transition")
	# Return to the original floor to verify no extra records appeared.
	demo._enter_floor(0,"resume")
	var ids:Dictionary={}
	for prop:Dictionary in demo.stage.plan.props: ids[prop.id]=true
	check(demo.stage.plan==live_original and ids.size()==demo.stage.plan.props.size(),
		"Revisited cached floor preserves exact initial live positions, headings, IDs, loot and lock state without duplicates")
	check(demo.plan_cache.obtain(0)==original,"Revisiting did not mutate the raw worker-cache layout")
	print("Floor loading audit failures ",failures)
	quit(failures)
