extends SceneTree

const Layout=preload("res://expedition/layout.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func frames(n:=3)->void:
	for i in n:await process_frame
func legacy(stage,mapped:Dictionary)->void:
	var bounds:Rect2=Layout.bounds_for(stage.plan)
	var center:=Vector2i(((stage.player-bounds.position)/32.).floor())
	for row in range(-4,5):
		for column in range(-4,5):
			var cell:=center+Vector2i(column,row)
			if mapped.has(cell):continue
			var point:=bounds.position+(Vector2(cell)+Vector2(.5,.5))*32.
			if stage.player.distance_to(point)>126. or not Layout.inside_floor(stage.plan,point):continue
			if stage._resolve(point,11.).distance_to(point)<.1 and stage._clear_path(stage.player,point):mapped[cell]=true
func compare(demo,positions:Array[Vector2],label:String)->void:
	var stage=demo.stage
	var baseline_us:Array[int]=[];var candidate_us:Array[int]=[]
	var identical:=true;var total:=0
	for trial in range(6):
		stage.survey_clearance.clear();stage.survey_rays.clear();stage.survey_origin=Vector2.INF
		stage.floor_state.mapped={}
		var original:Dictionary={}
		var old_us:=0;var new_us:=0
		for pos:Vector2 in positions:
			stage.player=pos
			if trial%2==0:
				var a:=Time.get_ticks_usec();legacy(stage,original);old_us+=Time.get_ticks_usec()-a
				a=Time.get_ticks_usec();demo._survey_ground();new_us+=Time.get_ticks_usec()-a
			else:
				var a:=Time.get_ticks_usec();demo._survey_ground();new_us+=Time.get_ticks_usec()-a
				a=Time.get_ticks_usec();legacy(stage,original);old_us+=Time.get_ticks_usec()-a
			identical=identical and stage.floor_state.mapped==original and stage.floor_state.mapped.keys()==original.keys()
		if trial>0:baseline_us.append(old_us);candidate_us.append(new_us)
		total=original.size()
	baseline_us.sort();candidate_us.sort()
	print("Survey ",label," ticks ",positions.size()," discovered ",total," median old/new milliseconds ",baseline_us[2]*.001,"/",candidate_us[2]*.001)
	check(identical and total>0,"Exact map ledger after each tick: "+label)
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene;flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://survey-cache-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	for depth:int in [0,4,9]:
		demo._enter_floor(depth,"entry");await frames();var stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		var positions:Array[Vector2]=[]
		for room:Vector2 in stage.plan.rooms:
			for i in 12:positions.append(stage._resolve_player(room+Vector2(12.*(i%4-2),12.*floori(i/4))))
		compare(demo,positions,"moving floor-%d"%(depth+1))
		var stationary:Array[Vector2]=[]
		for i in 120:stationary.append(stage._resolve_player(stage.plan.entry+Vector2(30.,10.)))
		compare(demo,stationary,"stationary floor-%d"%(depth+1))
		# Exercise the real destructible collision refresh, with a prewarmed
		# cache and an independent map cleared to expose newly accessible cells.
		var props:Array=stage.plan.props.filter(func(p):return p.breakable and not p.get("locked",false) and stage.prop_active(p))
		if not props.is_empty():
			var prop:Dictionary=props[0]
			stage.player=stage._resolve_player(prop.position+Vector2(46.,0.))
			stage.floor_state.mapped={};demo._survey_ground()
			check(not stage.survey_clearance.is_empty(),"Geometry cache populated")
			check(stage.break_prop(prop),"Actual destructible removed")
			check(stage.survey_clearance.is_empty() and stage.survey_rays.is_empty(),"Real obstacle refresh invalidates both caches")
			stage.floor_state.mapped={};var old:Dictionary={};legacy(stage,old);demo._survey_ground()
			check(old==stage.floor_state.mapped,"Post-destruction exact map witness")
			var saved:Dictionary=stage.floor_state.mapped.duplicate();demo.checkpoint();demo._enter_floor(depth,"resume");await frames();stage=demo.stage
			check(saved==stage.floor_state.mapped,"Persisted map after re-entry without cache serialization")
		var rubble:Array=stage.plan.breakables.filter(func(r):return not stage.floor_state.broken.has(r.id))
		if not rubble.is_empty():
			var item:Dictionary=rubble[0]
			stage.player=stage._resolve_player(item.position+Vector2(45.,0.))
			stage.floor_state.mapped={};demo._survey_ground()
			check(not stage.survey_clearance.is_empty(),"Geometry cache populated before rubble removal")
			stage.break_rubble(item)
			check(stage.survey_clearance.is_empty() and stage.survey_rays.is_empty(),"Rock removal clears cached proofs")
			stage.floor_state.mapped={};var old:Dictionary={};legacy(stage,old);demo._survey_ground()
			check(old==stage.floor_state.mapped,"Post-rubble exact map witness")
	print("Survey ground cache audit: ",checks," checks, ",failures," failures")
	quit(failures)
