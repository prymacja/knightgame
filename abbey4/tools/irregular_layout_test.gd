extends SceneTree
const L=preload("res://expedition/layout.gd")
const Cache=preload("res://expedition/floor_plan_cache.gd")
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize()->void:
	run.call_deferred()

func _reachable(grid:AStarGrid2D,a:Vector2,b:Vector2)->bool:
	return L._player_reaches(grid,L.nearest_cell(a,grid),b)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var baseline_arg:=args.find("--baseline")
	if baseline_arg>=0 and baseline_arg+1<args.size():
		var old:=GDScript.new()
		old.source_code=FileAccess.get_file_as_string(args[baseline_arg+1])
		var loaded:=old.reload()==OK
		check(loaded,"Compile pre-open-cells generator")
		if loaded:
			for seed_value:int in [0,42,99]:
				for depth:int in range(9):
					var prior:Dictionary=old.call("generate",seed_value,depth,true,false,true,true,true)
					check(L.generate(seed_value,depth,true,false,true,true,true,false)==prior,"Exact previous irregular plan %d/%d"%[seed_value,depth])
		if "--baseline-only" in args:
			print("Pre-open-cell generator equality ",checks," checks, failures ",failures)
			quit(failures)
			return
	var signatures:Dictionary={}
	var max_ms:=0
	var sum_ms:=0
	var seeds:Array[int]=[0,1,7,17,42,99,12345,-15,2147483647,-2147483648]
	if "--runtime-only" in OS.get_cmdline_user_args():seeds.clear()
	for seed_value:int in seeds:
		for depth:int in range(9):
			var t:=Time.get_ticks_msec()
			var plan:=L.generate(seed_value,depth,true,false,true,true,true)
			var elapsed:=Time.get_ticks_msec()-t
			max_ms=maxi(max_ms,elapsed)
			sum_ms+=elapsed
			var label:="%s/%s"%[seed_value,depth+1]
			check(not plan.is_empty(),label+" generation")
			if plan.is_empty():continue
			signatures[str(plan.floor_regions)]=true
			var total_area:=0.
			for r:Rect2 in plan.floor_regions:total_area+=r.get_area()
			check(total_area<L.BOUNDS.get_area()*.81 and plan.floor_regions.size()==4 and plan.outside.size()>2,label+" genuine irregular footprint")
			check(plan.walls.size()==L.WALL_LIMIT and plan.arches.size()<=5 and plan.props.size()<=48 and plan.enemies.size()==3+depth,label+" fixed shader limits/population")
			check(plan.gates.size()==2 and plan.gates.all(func(g):return L.exterior_gate(plan,g.sill)) and plan.entry.distance_to(plan.exit)>=310.,label+" exterior-only doors")
			var grid:=L.route_grid(plan)
			var player_grid:=L.player_route_grid(plan)
			check(_reachable(player_grid,plan.entry,plan.exit) and _reachable(player_grid,plan.entry,plan.camp) and plan.rooms.all(func(room):return _reachable(player_grid,plan.entry,room)),label+" stairs, camp and every public room reachable")
			var outside_good:=true
			for r:Rect2 in plan.outside:
				var p:=r.get_center()
				if L.inside_floor(plan,p) or not grid.is_point_solid(L.cell_at(p)):outside_good=false
			check(outside_good,label+" exterior never enters nav")
			var inbounds:=true
			for enemy:Dictionary in plan.enemies:
				inbounds=inbounds and L.inside_floor(plan,enemy.position,36.) and _reachable(player_grid,plan.entry,enemy.position)
			for prop:Dictionary in plan.props:
				var box:=L.prop_bounds(prop)
				inbounds=inbounds and L.inside_floor(plan,box.get_center()) and L.prop_approach(player_grid,L.nearest_cell(plan.entry,player_grid),prop,plan)!=Vector2.INF
				if prop.kind!="cell_bars" and prop.id.begins_with("chapel_"):
					inbounds=inbounds and not plan.walls.any(func(w):return box.grow(5.).intersects(w))
			check(inbounds,label+" objects/enemy nav and special footprint")
			if depth<3:
				var rooms:Array=plan.special_rooms
				var block:Dictionary=rooms.filter(func(r):return r.kind=="cell_block")[0]
				var bar_count:=0
				for p:Dictionary in plan.props:
					if p.kind=="cell_bars":bar_count+=1
				var cells_ok:=true
				for cell:Rect2 in block.cells:
					cells_ok=cells_ok and _reachable(player_grid,plan.entry,cell.get_center())
				check(bar_count==0 and cells_ok and plan.props.filter(func(p):return p.kind=="chapel_pew").size()==6 and plan.props.filter(func(p):return p.kind=="chapel_altar").size()==1,label+" 3 openly accessible cells; coherent chapel")
			if seed_value in [0,42]:check(plan==L.generate(seed_value,depth,true,false,true,true,true),label+" exact regeneration")
	print("Irregular seed matrix ",seeds.size()*9," plans, ",signatures.size()," unique footprints, mean ms ",float(sum_ms)/maxi(1,seeds.size()*9)," max ",max_ms," failures ",failures)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://irregular-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.plan.irregular_v1 and stage.floor_state.irregular_v1 and stage.plan.open_cells_v1 and stage.floor_state.open_cells_v1,"Runtime new floor records independent immutable open-cell generator flag")
	var original:Dictionary=stage.plan.duplicate(true)
	var block:Dictionary=stage.plan.special_rooms.filter(func(r):return r.kind=="cell_block")[0]
	var chapel:Dictionary=stage.plan.special_rooms.filter(func(r):return r.kind=="chapel")[0]
	var live:AStarGrid2D=stage.player_grid()
	var start:=L.nearest_cell(stage.plan.entry,live)
	var outside_ok:=true
	for r:Rect2 in stage.plan.outside:
		var p:=r.get_center()
		outside_ok=outside_ok and not L.inside_floor(stage.plan,p) and live.is_point_solid(L.cell_at(p)) and L.inside_floor(stage.plan,stage._resolve(p,11.))
	check(outside_ok,"Actual player collision and grid reject all exterior masks")
	var enemy_ok:=true
	for radius:int in stage.grids:
		var grid:AStarGrid2D=stage.grids[radius]
		for r:Rect2 in stage.plan.outside:
			var cell:=Vector2i(((r.get_center()-grid.offset)/grid.cell_size).round())
			if grid.is_in_boundsv(cell):enemy_ok=enemy_ok and grid.is_point_solid(cell)
	check(enemy_ok,"Actual enemy navigation rejects exterior")
	var target:Vector2=block.cells[0].get_center()
	check(_reachable(live,stage.plan.entry,target) and stage.plan.props.all(func(p):return p.kind!="cell_bars"),"New cell block has no generated gate or obstructed cell")
	check(block.cells.all(func(c):return _reachable(live,stage.plan.entry,c.get_center())),"Every cell accessible in live player route grid")
	check(demo.checkpoint(),"Persisted new open layout flag")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.plan==original and stage.floor_state.open_cells_v1 and _reachable(stage.player_grid(),stage.plan.entry,target),"Resume preserves exact open layout and accessible cell")
	if DisplayServer.get_name()!="headless":
		var out:=OS.get_environment("TEMP").path_join("kg-irregular-preview")
		DirAccess.make_dir_recursive_absolute(out)
		stage.settings.global_light=.91
		stage.settings.distance=16.
		stage.zoom_distance=-1.
		stage._set_distance(1.)
		stage.mouse_in_window=false
		stage.player=chapel.bounds.get_center()
		stage._process(.01)
		stage.painting.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("chapel.png"))
		var floor_image:Image=stage.painting.tiles.get_viewport().get_texture().get_image()
		var outside_dark:=true
		for region:Rect2 in stage.plan.outside:
			var pixel:=Vector2i(((region.get_center()-L.BOUNDS.position)*.5).floor())
			if floor_image.get_pixelv(pixel).get_luminance()>.01:outside_dark=false
		check(outside_dark,"Native rendered pigment actually black outside the irregular footprint")
		stage.player=Vector2(block.corridor.get_center())
		stage._process(.01)
		stage.painting.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("cell-block.png"))
		# Capture the actual in-game survey UI with all floor cells visited;
		# the map's irregular outline is the same walkable footprint.
		stage.floor_state.mapped={}
		for y in range(int(L.BOUNDS.size.y/32.)):
			for x in range(int(L.BOUNDS.size.x/32.)):
				var p:=L.BOUNDS.position+(Vector2(x,y)+Vector2(.5,.5))*32.
				if L.inside_floor(stage.plan,p):stage.floor_state.mapped[Vector2i(x,y)]=true
		demo._panel("Floor 1")
		demo.content.add_child(demo._survey_map())
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("survey.png"))
	# Simulate a visited irregular_v1 floor saved before the open-cell switch.
	# Explicitly select the legacy gated variant, then destroy and reload it.
	var prior_state:Dictionary=demo._state(2)
	prior_state.erase("open_cells_v1")
	prior_state.erase("bandit_pool_v1")
	prior_state.erase("enemy_tiers_v2")
	prior_state.erase("exit_room_v1")
	demo._enter_floor(2)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	var prior_plan:Dictionary=stage.plan.duplicate(true)
	var prior_block:Dictionary=stage.plan.special_rooms.filter(func(r):return r.kind=="cell_block")[0]
	var prior_target:Vector2=prior_block.cells[0].get_center()
	var prior_bars:Array=stage.plan.props.filter(func(p):return p.kind=="cell_bars")
	check(prior_bars.size()==3 and not stage.floor_state.has("open_cells_v1") and not _reachable(stage.player_grid(),stage.plan.entry,prior_target),"Visited pre-version irregular state retains all old gates and no new flag")
	if prior_bars.size()!=3:quit(1);return
	check(stage.break_prop(prior_bars[0]) and _reachable(stage.player_grid(),stage.plan.entry,prior_target) and not _reachable(stage.player_grid(),stage.plan.entry,prior_block.cells[1].get_center()),"Legacy gate still breaks normally and only its cell opens")
	check(demo.checkpoint(),"Persisted destruction in old gated layout")
	demo._resume_slot(slot)
	await process_frame
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	check(stage.plan==prior_plan and stage.floor_state.broken.has(prior_bars[0].id) and not stage.prop_active(prior_bars[0]),"Old visited irregular save regenerates exact layout and destroyed gate ID")
	check(demo.plan_cache.obtain(2)==L.generate(42,2,true,false,true,true,true,false),"Cache selects pre-version gated layout explicitly")
	check(demo.plan_cache.obtain(0)==L.generate(42,0,true,false,true,true,true,true,true,true,true,true,true),"Cache keeps newer open floor separate from old gated floor")
	# Pre-version floor state must retain exact historic rooms and IDs.
	var legacy:=L.generate(42,1,true,false,true,true)
	var old_state:Dictionary=demo._state(1)
	old_state.erase("irregular_v1")
	old_state.erase("bandit_pool_v1")
	old_state.erase("enemy_tiers_v2")
	demo._enter_floor(1)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	var expected:Dictionary=legacy.duplicate(true)
	L.apply_loot_rules(expected,stage.floor_state.duplicate(true),42,1)
	check(stage.plan==expected and not stage.plan.has("floor_regions"),"Previously visited legacy floor keeps exact geometry and prop IDs")
	check(demo.plan_cache.obtain(1)==legacy,"Worker cache keys the old and new generation separately")
	print("Irregular dungeon audit ",checks," checks, failures ",failures)
	quit(failures)
