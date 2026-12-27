extends SceneTree

# Compare the actual seeded floor's original wall-major scan with the new
# fixture-major grouping, including live reorder and floor edits. Optional
# graphical captures are made from the ordinary game scene, not mock art.
var checks:=0
var failures:=0
var capture_dir:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func frames(n:=3)->void:
	for i in n:await process_frame
func legacy(stage)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for wall in stage.walls.size():
		for fixture:Dictionary in stage.plan.fixtures:
			if fixture.wall!=wall or fixture.kind!="torch" or stage.player.y<=stage.walls[wall].end.y:continue
			result.append(fixture)
	return result
func sample(stage,positions:Array[Vector2],caption:String)->void:
	var old_us:Array[int]=[];var new_us:Array[int]=[]
	var exact:=true
	for trial in 8:
		var elapsed_old:=0;var elapsed_new:=0
		for pos in positions:
			stage.player=pos
			var before:Array[Dictionary];var after:Array[Dictionary]
			if trial%2==0:
				var a:=Time.get_ticks_usec();before=legacy(stage);elapsed_old+=Time.get_ticks_usec()-a
				a=Time.get_ticks_usec();after=stage._wall_mount_fixtures();elapsed_new+=Time.get_ticks_usec()-a
			else:
				var a:=Time.get_ticks_usec();after=stage._wall_mount_fixtures();elapsed_new+=Time.get_ticks_usec()-a
				a=Time.get_ticks_usec();before=legacy(stage);elapsed_old+=Time.get_ticks_usec()-a
			exact=exact and before==after
		if trial>1:old_us.append(elapsed_old);new_us.append(elapsed_new)
	old_us.sort();new_us.sort()
	print("Mount batch ",caption," walls=",stage.walls.size()," fixtures=",stage.plan.fixtures.size()," positions=",positions.size()," median batch old/new us=",old_us[3],"/",new_us[3])
	check(exact,"Original wall/fixture order and exact membership: "+caption)
func capture(stage,name:String)->void:
	stage._process(0.);await frames(5);await RenderingServer.frame_post_draw
	var prefix:=capture_dir.path_join(name)
	for tuple:Array in [["-lit",stage.lit],["-pigment",stage.world_buffer],["-material",stage.surface_buffer]]:
		var image:Image=tuple[1].get_texture().get_image()
		check(image.get_width()>0,"Actual native "+name+tuple[0])
		image.save_png(prefix+tuple[0]+".png")
func run()->void:
	capture_dir=OS.get_environment("MOUNT_CAPTURE_DIR")
	if "--preview" in OS.get_cmdline_user_args() and capture_dir.is_empty():capture_dir=OS.get_temp_dir().path_join("wall-mount-audit-"+str(Time.get_ticks_usec()))
	var capture_only:=not capture_dir.is_empty() and DisplayServer.get_name()!="headless"
	if capture_only:DirAccess.make_dir_recursive_absolute(capture_dir)
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene;flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://mount-batch-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	for depth:int in ([9] if capture_only else [0,4,9]):
		demo._enter_floor(depth,"entry");await frames();var stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false);stage.enemies.clear();stage.paused=false;stage.mouse_in_window=false
		stage.inventory.appearance.cloth=Color("68735b")
		stage.inventory.appearance.surcoat_color=Color("68735b")
		stage.inventory.capture_worn_dyes()
		stage.hud.set_process(false)
		for cue:Node2D in [stage.hud.reticle,stage.hud.markers,stage.hud.loot_cues]:cue.hide()
		stage.settings.global_light=.6;stage.settings.brightness=1.;stage.settings.distance=16.;stage.clock=2.;stage.direction=Vector2.DOWN
		var ordered:Dictionary=stage.plan.duplicate(true)
		if capture_only:
			var count:=0
			for fixture:Dictionary in stage.plan.fixtures:
				if fixture.kind!="torch" or fixture.wall<0 or fixture.wall>=stage.walls.size():continue
				stage.player=Vector2(fixture.sill.x,stage.walls[fixture.wall].end.y+55.)
				stage.floor_state.lit_fixtures[fixture.id]=true
				stage._sync_fixtures()
				await capture(stage,"floor-%d-lit-wall-%d"%[depth+1,count])
				stage.floor_state.lit_fixtures.erase(fixture.id)
				stage._sync_fixtures()
				await capture(stage,"floor-%d-dark-wall-%d"%[depth+1,count])
				count+=1
				if count>=2:break
			check(count>0,"Visible wall torch witnesses floor "+str(depth+1))
		else:
			var positions:Array[Vector2]=[]
			for wall:Rect2 in stage.walls:
				for y in [-50.,-.01,0.,.01,50.,200.]:positions.append(Vector2(wall.get_center().x,wall.end.y+y))
			sample(stage,positions,"floor-%d"%(depth+1))
			stage.plan.fixtures.reverse()
			var torch:Array=stage.plan.fixtures.filter(func(f):return f.kind=="torch")
			if not torch.is_empty():
				var duplicate:Dictionary=torch[0].duplicate(true);duplicate.id="audit_duplicate_mount";stage.plan.fixtures.append(duplicate)
				var invalid:Dictionary=duplicate.duplicate(true);invalid.wall=-1;stage.plan.fixtures.append(invalid)
				sample(stage,positions,"edited/reversed-%d"%(depth+1))
			stage.plan=ordered
	print("Wall mount batch audit: ",checks," checks, ",failures," failures")
	quit(failures)
