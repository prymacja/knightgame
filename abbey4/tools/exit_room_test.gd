extends SceneTree
const L=preload("res://expedition/layout.gd")
const C=preload("res://expedition/floor_plan_cache.gd")
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",label)
func _initialize()->void:_run.call_deferred()
func _run()->void:
	var args:=OS.get_cmdline_user_args()
	var seeds:Array[int]=[0,1,7,17,42,99,12345,-15,2147483647,-2147483648]
	if "--stress" in args:
		for seed_value in range(1000,1100):seeds.append(seed_value)
	if "--quick" in args:seeds=[0,42]
	if "--runtime-only" in args:seeds=[]
	var old_path:=args.find("--baseline")
	if old_path>=0 and old_path+1<args.size():
		var old:=GDScript.new()
		old.source_code=FileAccess.get_file_as_string(args[old_path+1])
		check(old.reload()==OK,"Original generator compiles for comparison")
		for seed_value:int in [0,42,-15]:
			for depth:int in range(10):
				var legacy:Dictionary=old.call("generate",seed_value,depth,true,false,true,true,true,true,true,true)
				check(legacy==L.generate(seed_value,depth,true,false,true,true,true,true,true,true),"%s/%s previously visited exact original plan"%[seed_value,depth])
		if "--baseline-only" in args:
			print("Historical layout equality ",checks," checks, ",failures," failures")
			quit(failures)
			return
	var begin:=Time.get_ticks_msec()
	for seed_value:int in seeds:
		for depth:int in range(9):
			var t:=Time.get_ticks_msec()
			var plan:=L.generate(seed_value,depth,true,false,true,true,true,true,true,true,true)
			var name:="%s/%s"%[seed_value,depth+1]
			check(not plan.is_empty(),name+" plan generated")
			if plan.is_empty():continue
			check(plan.exit_room_v1 and L.room_index(plan,plan.entry)>=0 and L.room_index(plan,plan.exit)>=0 and L.room_index(plan,plan.entry)!=L.room_index(plan,plan.exit),name+" two distinct actual room rectangles")
			check(L.room_index(plan,plan.camp)==L.room_index(plan,plan.exit) and plan.camp.distance_to(plan.exit)>=110. and plan.camp.distance_to(plan.exit)<=250.,name+" bonfire in descent room, not on gate")
			check(plan.gates.size()==2 and plan.gates.all(func(g):return L.exterior_gate(plan,g.sill)) and plan.entry.distance_to(plan.exit)>=310.,name+" exterior wall faces and gate separation")
			var grid:=L.player_route_grid(plan);var start:=L.nearest_cell(plan.entry,grid)
			check(L._player_reaches(grid,start,plan.exit) and L._player_reaches(grid,start,plan.camp),name+" final player routes to exit and bonfire")
			var fire:Vector2=plan.camp-Vector2(0,25)
			check(L.room_index(plan,fire)==L.room_index(plan,plan.exit) and L._clear(plan.camp,32.,plan.walls,plan.rocks,plan) and L._clear(fire,20.,plan.walls,plan.rocks,plan) and not plan.props.any(func(prop):return L._box_gap(L.prop_bounds(prop),plan.camp)<40. or L._box_gap(L.prop_bounds(prop),fire)<28.) and not plan.fixtures.any(func(f):return f.position.distance_to(plan.camp)<48.),name+" actual bonfire and camp footprint clear")
			check(plan.enemies.size()==3+depth and plan.enemies.all(func(e):return e.position.distance_to(plan.camp)>=100. and e.position.distance_to(plan.entry)>=215.),name+" roster and arrival/camp safety")
			if seed_value==0:check(plan==L.generate(seed_value,depth,true,false,true,true,true,true,true,true,true),name+" deterministic regeneration")
			print(name," ms ",Time.get_ticks_msec()-t, " rooms ",L.room_index(plan,plan.entry),"/",L.room_index(plan,plan.exit))
	print("Matrix: ",seeds.size()*9," plans, ",Time.get_ticks_msec()-begin,"ms, ",checks," checks, ",failures," failures")
	if "--matrix-only" in args:quit(failures);return
	var cache:=C.new()
	var mask:=(1<<9)-1
	cache.reset(42,mask,0,mask,mask,mask,mask,7,mask,0)
	cache.request(0)
	cache.reset(42,mask,0,mask,mask,mask,mask,7,mask,mask)
	check(cache.obtain(0).get("exit_room_v1",false),"In-flight older plan never published under new generation cache key")
	cache.reset(42,mask,0,mask,mask,mask,mask,7,mask,0)
	check(not cache.obtain(0).get("exit_room_v1",false),"Previously visited cache key restores old plan")
	cache.close()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://exit-room-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.plan.exit_room_v1 and stage.floor_state.exit_room_v1,"New game stores immutable layout flag")
	check(L.room_index(stage.plan,stage.plan.entry)!=L.room_index(stage.plan,stage.plan.exit) and L.room_index(stage.plan,stage.plan.camp)==L.room_index(stage.plan,stage.plan.exit),"Actual new Game Demo floor rooms")
	var original:Dictionary=stage.plan.duplicate(true)
	check(demo.checkpoint(),"New floor checkpoint")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.plan==original and stage.floor_state.exit_room_v1,"Resume exact new geometry")
	stage.player=stage.plan.camp
	check(L.room_index(stage.plan,stage._fire_position())==L.room_index(stage.plan,stage.plan.exit) and stage.camp_nearby() and stage.interaction_clear(stage._fire_position(),""),"Actual bonfire lies in exit room with usable interaction approach")
	stage.player=stage._resolve(stage.plan.exit,11.)
	check(demo._nearby().size()>1 and demo._nearby()[1]=="down","Actual exit wall gate selectable from resolved free actor position")
	demo._interact(false)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(demo.run.depth==1 and stage.plan.exit_room_v1 and stage.player.distance_to(stage.plan.entry)<50.,"Actual descent creates next floor and arrives at its entrance")
	stage.player=stage._resolve(stage.plan.entry,11.)
	check(demo._nearby().size()>1 and demo._nearby()[1]=="up","Actual ascent wall gate selectable")
	demo._interact(false)
	await process_frame
	stage=demo.stage
	check(demo.run.depth==0 and stage.plan==original and stage.player.distance_to(stage.plan.exit)<50.,"Actual ascent preserves prior floor and returns by exit")
	# Older saved floor missing the new bit still generates its old camp/gates.
	stage.floor_state.erase("exit_room_v1")
	demo._enter_floor(0)
	await process_frame
	stage=demo.stage
	check(not stage.plan.get("exit_room_v1",false),"Previously visited floor lacking flag uses old generation")
	print("Exit-room game runtime ",checks," checks, ",failures," failures")
	quit(failures)
