extends SceneTree
## Compare genuine authored entry populations against the original uncached
## clearance, with the original first-pose and saddle order.
const Pop=preload("res://settlement_population.gd")
const Travel=preload("res://travel_view.gd")
class ReferencePopulation extends "res://settlement_population.gd":
	func _spawn_clear(p:Vector2)->bool:return not _blocked(p) and ambient.clear_step(p,p,FOOT_RADIUS)
	func _spawn_gap(p:Vector2,player:Vector2)->float:
		var gap:=p.distance_squared_to(player)
		for actor:Dictionary in actors:gap=minf(gap,p.distance_squared_to(actor.position))
		return gap
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames()->void:
	await process_frame;await process_frame
func create_population(stage,seed:int,reference:bool,leper:bool):
	var pop=ReferencePopulation.new() if reference else Pop.new()
	pop.player_path_clear=stage._building_clear
	pop.mounted_path_clear=stage._scenery_clear
	pop.bind_parked_mount(stage.parked_mount,stage.parked_mount_heading)
	var bounds:Rect2=stage.native_layout.test_area if leper else stage._walking_bounds()
	if not leper:pop.resident_spawns.assign(stage.native_layout.resident_spawns)
	pop.populate(stage.mode=="town",bounds,stage._settlement_obstacles(),stage.player,seed,stage.settlement_offers,leper)
	pop.player_contact_radius=stage.HorseDrive.SETTLEMENT_BODY_RADIUS if stage.uses_horse() else Pop.PLAYER_RADIUS
	pop.player_contact_axis=stage.facing if stage.uses_horse() else Vector2.ZERO
	if not leper:pop.configure_ambient(stage.mode=="town",stage.native_layout,stage.player)
	return pop
func identity(actor:Dictionary)->Dictionary:
	var data:=actor.duplicate(true);data.erase("cache");data.erase("pose");return data
func pose_equal(a:Dictionary,b:Dictionary)->bool:
	if a.is_empty() or b.is_empty():return false
	if a.key!=b.key or a.offset!=b.offset or a.size!=b.size or a.pitch!=b.pitch:return false
	var ia:Image=a.texture.get_image();var ib:Image=b.texture.get_image()
	if ia.get_size()!=ib.get_size() or ia.get_data()!=ib.get_data():return false
	if a.hover_mask.get_size()!=b.hover_mask.get_size():return false
	for y in a.hover_mask.get_size().y:
		for x in a.hover_mask.get_size().x:
			if a.hover_mask.get_bit(x,y)!=b.hover_mask.get_bit(x,y):return false
	return true
func placement(stage,seed:int,reference:bool)->Dictionary:
	var pop:Pop=ReferencePopulation.new() if reference else Pop.new()
	pop.area=stage._walking_bounds();pop.resident_spawns.assign(stage.native_layout.resident_spawns)
	for obstacle:Rect2 in stage._settlement_obstacles():pop.obstacles.append(obstacle.grow(Pop.FOOT_RADIUS))
	pop.bind_parked_mount(stage.parked_mount,stage.parked_mount_heading)
	pop.rng.seed=seed;pop._cache_spawn_clearance=true
	var placed:Array[Vector2]=[];var start:=Time.get_ticks_usec()
	for i in (35 if stage.mode=="town" else 20):
		var p:=pop._spot(stage.player);placed.append(p);pop.actors.append({"position":p})
	return {"points":placed,"rng":pop.rng.state,"ms":float(Time.get_ticks_usec()-start)/1000.}
func capture(stage,pop)->Image:
	stage.inhabitants=pop;stage.queue_redraw();await frames();await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://settlement-first-frame-test-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	for place in ["town","village","leper"]:
		var leper:bool=place=="leper"
		if leper:demo.run.village_id="east"
		demo._open_surface("village" if leper else place);await frames()
		var stage=demo.stage;stage.set_process(false);demo.set_process(false)
		# Compare the actual scene before the unrelated time-dependent CRT jitter.
		current_scene.set_process(false);current_scene.screen_display.hide();root.get_node("GamePointer").hide()
		var before_times:Array[float]=[];var after_times:Array[float]=[]
		for seed in [11,23,42,44]:
			var original:Pop;var candidate:Pop
			# Alternating order avoids assigning all cold shared rig caches
			# to the reference and all warm work to the candidate.
			for is_reference:bool in ([true,false] if seed%2 else [false,true]):
				var start:=Time.get_ticks_usec();var result:Pop=create_population(stage,seed,is_reference,leper)
				if is_reference:original=result;before_times.append((Time.get_ticks_usec()-start)/1000.)
				else:candidate=result;after_times.append((Time.get_ticks_usec()-start)/1000.)
			var equal:bool=original.rng.state==candidate.rng.state and (leper or original.mount_rng.state==candidate.mount_rng.state) and original.actors.size()==candidate.actors.size()
			var art:bool=original.actors.size()==candidate.actors.size()
			var mounted:=0
			if art:
				for i in original.actors.size():
					var a:Dictionary=original.actors[i];var b:Dictionary=candidate.actors[i]
					equal=equal and identity(a)==identity(b)
					var pose_ok:=pose_equal(a.pose,b.pose)
					if not pose_ok:
						print("POSE DIFF ",place," seed ",seed," index ",i," role ",a.role," mounted ",a.get("mounted",false)," keys ",a.pose.key," / ",b.pose.key," sizes ",a.pose.size," / ",b.pose.size)
						a.pose.texture.get_image().save_png(OS.get_temp_dir().path_join("entry-pose-reference.png"));b.pose.texture.get_image().save_png(OS.get_temp_dir().path_join("entry-pose-candidate.png"))
					art=art and pose_ok
					if b.get("mounted",false):mounted+=1
			check(equal,place+" seed "+str(seed)+" exact identities, placements, gear and RNG state")
			check(art,place+" seed "+str(seed)+" every native first pose and hover mask byte-identical")
			check(candidate.total_builds==original.total_builds and original.total_builds==original.actors.size()+mounted,place+" seed "+str(seed)+" unchanged native pose build sequence")
			check(candidate._spawn_clearance.is_empty() and candidate._spawn_gaps.is_empty() and not candidate._cache_spawn_clearance,place+" seed "+str(seed)+" no stale clearance retained after entry")
			if DisplayServer.get_name()!="headless" and seed==42:
				# Use a genuinely occupied street rather than comparing a nearly
				# empty arrival-gate view. Both populations have already matched.
				var saved_player:Vector2=stage.player
				var best:=saved_player;var max_visible:=-1
				for actor:Dictionary in candidate.actors:
					var at:Vector2=stage._safe_position(Vector2(actor.position)+Vector2(36,24))
					if not at.is_finite():continue
					var view:=Rect2(at-Vector2(520,260),Vector2(1040,520))
					var count:int=candidate.actors.filter(func(v):return view.has_point(v.position)).size()
					if count>max_visible:best=at;max_visible=count
				stage.player=best;stage._update_camera()
				check(max_visible>=3,place+" camera covers real resident sprites")
				var a:Image=await capture(stage,original)
				var b:Image=await capture(stage,candidate)
				var again:Image=await capture(stage,original)
				print("VIEW ",place," A/B ",a.get_data()==b.get_data()," A/A ",a.get_data()==again.get_data())
				a.save_png(OS.get_temp_dir().path_join("entry-"+place+"-a.png"));b.save_png(OS.get_temp_dir().path_join("entry-"+place+"-b.png"));again.save_png(OS.get_temp_dir().path_join("entry-"+place+"-again.png"))
				check(a.get_data()==b.get_data() and a.get_data()==again.get_data(),place+" frozen actual viewport A/B/A byte-identical")
				b.save_png(OS.get_temp_dir().path_join("settlement-entry-"+place+".png"))
				stage.player=saved_player;stage._update_camera()
			stage.inhabitants=candidate;stage.queue_redraw();await frames()
			if place=="town":check(mounted>=3,"Town preserves mounted resident count")
		before_times.sort();after_times.sort()
		print("POPULATION ",place," original ms ",before_times," final ms ",after_times)
		if not leper:
			var old_ms:Array[float]=[];var new_ms:Array[float]=[];var exact:=true
			for seed in range(100,112):
				var a:Dictionary;var b:Dictionary
				if seed%2:a=placement(stage,seed,true);b=placement(stage,seed,false)
				else:b=placement(stage,seed,false);a=placement(stage,seed,true)
				exact=exact and a.points==b.points and a.rng==b.rng
				old_ms.append(a.ms);new_ms.append(b.ms)
			old_ms.sort();new_ms.sort()
			check(exact,place+" 12 additional placement-only seeds match exact positions and RNG")
			print("PLACEMENT ",place," old median ms ",(old_ms[5]+old_ms[6])*.5," new median ms ",(new_ms[5]+new_ms[6])*.5)
	print("Settlement entry audit: ",checks," checks, ",failures," failures");quit(failures)
