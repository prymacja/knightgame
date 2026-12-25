extends SceneTree
const Pop=preload("res://settlement_population.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func old_path(pop:Pop,a:Vector2,b:Vector2)->bool:
	var samples:=maxi(1,ceili(a.distance_to(b)/9.))
	for i in range(1,samples+1):
		if pop._blocked_step(a,a.lerp(b,float(i)/float(samples))):return false
	return true
func audit(pop:Pop,label:String)->void:
	var rng:=RandomNumberGenerator.new();rng.seed=726283
	var queries:Array=[]
	var bounds:=pop.area
	for i in 4096:
		var a:=bounds.position+Vector2(rng.randf_range(-20.,bounds.size.x+20),rng.randf_range(-20.,bounds.size.y+20))
		var d:=Vector2(rng.randf_range(-700,700),rng.randf_range(-400,400))
		if i%3==0:d*=.15
		if i%9==0:d.x=0.
		if i%13==0:d.y=0.
		queries.append([a,a+d])
	for box:Rect2 in pop.obstacles:
		for edge:float in [-.02,-.00001,0.,.00001,.02]:
			queries.append([Vector2(box.position.x+edge,box.position.y-80),Vector2(box.position.x+edge,box.end.y+80)])
			queries.append([Vector2(box.end.x+edge,box.position.y-80),Vector2(box.end.x+edge,box.end.y+80)])
			queries.append([Vector2(box.position.x-80,box.position.y+edge),Vector2(box.end.x+80,box.position.y+edge)])
			queries.append([Vector2(box.position.x-80,box.end.y+edge),Vector2(box.end.x+80,box.end.y+edge)])
	for edge:float in [-.02,-.00001,0.,.00001,.02]:
		queries.append([Vector2(bounds.position.x+edge,bounds.position.y+100),Vector2(bounds.position.x+edge,bounds.end.y-100)])
		queries.append([Vector2(bounds.end.x+edge,bounds.position.y+100),Vector2(bounds.end.x+edge,bounds.end.y-100)])
		queries.append([Vector2(bounds.position.x+100,bounds.position.y+edge),Vector2(bounds.end.x-100,bounds.position.y+edge)])
		queries.append([Vector2(bounds.position.x+100,bounds.end.y+edge),Vector2(bounds.end.x-100,bounds.end.y+edge)])
	var old:=PackedByteArray();old.resize(queries.size())
	var newer:=PackedByteArray();newer.resize(queries.size())
	var old_ms:Array[float]=[];var new_ms:Array[float]=[]
	for repetition in 5:
		for mode in [repetition%2,1-repetition%2]:
			var start:=Time.get_ticks_usec()
			for i in queries.size():
				if mode==0:old[i]=int(old_path(pop,queries[i][0],queries[i][1]))
				else:newer[i]=int(pop._clear_segment(queries[i][0],queries[i][1]))
			var elapsed:float=(Time.get_ticks_usec()-start)/1000.
			if mode==0:old_ms.append(elapsed)
			else:new_ms.append(elapsed)
		check(old==newer,label+" exact segment vector round "+str(repetition))
	old_ms.sort();new_ms.sort()
	print(label," rays ",queries.size()," clear ",old.count(1)," legacy/optimized paired median ms ",old_ms[2]," / ",new_ms[2])
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
	current_scene.open_destination("expedition");await process_frame
	var demo=current_scene.active
	demo.store.directory="user://settlement-segment-audit-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await process_frame
	demo.set_process(false)
	for mode:String in ["town","village"]:
		demo._open_surface(mode);await process_frame;await process_frame
		var stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		var pop:Pop=stage.inhabitants
		check(pop!=null and not pop.obstacles.is_empty(),"Actual settlement obstacles available")
		if pop==null:quit(failures+1);return
		pop.bind_parked_mount(Vector2.INF,Vector2.RIGHT)
		audit(pop,mode)
		pop.bind_parked_mount(pop.area.get_center(),Vector2.RIGHT)
		audit(pop,mode+" parked horse")
	print("Settlement segment audit: ",checks," checks, ",failures," failures")
	quit(failures)
