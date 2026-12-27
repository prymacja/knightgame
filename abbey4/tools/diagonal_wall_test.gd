extends SceneTree
const Layout=preload("res://expedition/layout.gd")
const D=preload("res://diagonal_masonry.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frames(n:=3)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func run()->void:
	var witness:Dictionary={}
	var decorated:=0
	var tested:=0
	var quick:bool="--quick" in OS.get_cmdline_user_args()
	for seed in ([42] if quick else [42,73,137,313,509,927,1057,1942,2026,4201,8191,8819]):
		for depth in range(9):
			var plan:=Layout.generate(seed,depth,true,false,true,true,true,true,depth<3,true,true)
			if plan.is_empty():continue
			tested+=1
			var copy:=plan.duplicate(true)
			var accepted:=Layout.add_diagonal_partition(plan,seed,depth)
			var second:=Layout.add_diagonal_partition(copy,seed,depth)
			check(accepted==second and plan==copy,"Deterministic partition stream: %d / %d"%[seed,depth+1])
			if not accepted:continue
			decorated+=1
			var index:int=plan.diagonal_walls.keys()[0]
			var box:Rect2=plan.walls[index]
			var form:Vector4=plan.diagonal_walls[index]
			var grid:=Layout.player_route_grid(plan)
			check(plan.walls.size()==15 and form.z>40. and absf(absf(form.x)-absf(form.y))<.001 and Layout._player_prop_routes_ok(plan,grid),"Real rotated partition keeps owner registry and padded routes")
			if witness.is_empty():witness={"seed":seed,"depth":depth,"slot":index}
	print("Generated ",decorated," real diagonal partitions across ",tested," plans")
	check(not witness.is_empty() and decorated>=3,"Multiple independently generated floors actually contain diagonal masonry")
	if witness.is_empty():quit(failures+1);return
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://diagonal-wall-test-"+str(Time.get_ticks_usec())
	demo.seed_text=str(witness.seed)
	demo._start_run()
	demo._enter_floor(witness.depth)
	var stage=demo.stage
	stage.set_physics_process(false);stage.set_process(false)
	var index:int=witness.slot
	check(stage.diagonal_walls.has(index),"Actual unvisited floor receives a native diagonal wall")
	if not stage.diagonal_walls.has(index):quit(failures+1);return
	var box:Rect2=stage.walls[index]
	var form:Vector4=stage.diagonal_walls[index]
	var center:=box.get_center()
	var across:=Vector2(-form.y,form.x)
	var along:=Vector2(form.x,form.y)
	var a:=center-across*50.;var b:=center+across*50.
	check(not stage._walls_clear(a,b) and not stage.incense_walkable(center),"Line of sight and smoke blocked by actual oriented footprint")
	check(stage._resolve(center,11.).distance_to(center)>19. and stage._resolve(center,11.).distance_to(center)<25.,"Circle solver pushes from local wall face, not giant diagonal AABB")
	var empty_corner:=center+Vector2(box.size.x*.37,box.size.y*-.37)*(1. if form.y>0. else -1.)
	if form.y<0.:empty_corner=center+Vector2(box.size.x*.37,box.size.y*.37)
	check(box.has_point(empty_corner) and D.distance(empty_corner,box,form)>11. and stage._resolve(empty_corner,11.).distance_to(empty_corner)<.2 and stage.incense_walkable(empty_corner),"AABB corner outside actual partition remains walkable")
	var hit:Vector2=stage.throwables.first_wall(a,b)
	check(hit.distance_to(center-across*form.w)<.25,"Projectile ray clips at actual diagonal wall face")
	var local_grid:AStarGrid2D=stage._navigation_grid(11)
	var oracle:=true
	for y in range(-4,5):
		for x in range(-4,5):
			var cell:=Vector2i(((center-local_grid.offset)/local_grid.cell_size).round())+Vector2i(x,y)
			var point:=local_grid.get_point_position(cell)
			if local_grid.is_point_solid(cell)!=(point.distance_to(stage._resolve(point,11.35))>.1):oracle=false
	check(oracle,"Enemy navigation matches the physics resolver across the oriented wall")
	check(int(stage.light.get_shader_parameter("diagonal_wall_mask"))==(1<<index) and int(stage.painting.material.get_shader_parameter("diagonal_wall_mask"))==(1<<index),"Same rotated slot bound to light and pigment projection")
	if DisplayServer.get_name()!="headless":
		stage.settings.global_light=.55
		stage.settings.distance=16.
		stage.zoom_distance=-1.
		stage.player=stage._resolve_player(center+across*80.)
		stage.direction=-across
		stage._process(0.)
		await frames(5)
		var material:Image=stage.surface_buffer.get_texture().get_image()
		var count:=0
		for offset in range(-30,31,6):
			for height in [16.,32.,48.,64.]:
				var foot:=center+across*form.w+along*offset
				var projected:Vector2=stage.project_wall(foot,height)
				var px:=Vector2i(((projected+stage.painting.position)*.5).floor())
				if not Rect2i(Vector2i.ZERO,material.get_size()).has_point(px):continue
				var tag:=material.get_pixelv(px)
				if tag.b>.93 and roundi(tag.g*32.)-1==index:count+=1
		check(count>=25,"Actual GPU wall material owns projected diagonal face: %d texels"%count)
		var folder:=OS.get_temp_dir().path_join("knightgame-diagonal-walls")
		DirAccess.make_dir_recursive_absolute(folder)
		root.get_texture().get_image().save_png(folder.path_join("diagonal-near.png"))
		stage.player=stage._resolve_player(center-across*80.)
		stage.direction=across
		stage._process(0.);await frames(5)
		root.get_texture().get_image().save_png(folder.path_join("diagonal-far.png"))
	check(demo.checkpoint(),"Diagonal variant checkpoint succeeds")
	demo._enter_floor(witness.depth,"resume")
	demo.stage.set_physics_process(false)
	check(demo.stage.diagonal_walls=={index:form} and demo.stage.walls[index]==box,"Saved floor re-entry retains exact diagonal geometry")
	print("Diagonal wall audit: ",checks," checks, ",failures," failures")
	quit(failures)
