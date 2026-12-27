extends SceneTree
# Same actual ExpeditionFloor material buffer in authored Boss-1 vs a
# normal generated monastery floor; sample physical wall rays rather than
# merely checking that a shader boolean is set.
const Layout=preload("res://expedition/layout.gd")
var checks:=0
var failures:=0
var output:String
func _initialize()->void:run.call_deferred()
func check(ok:bool,words:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+words)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func settle(stage)->void:
	stage.paused=false
	stage._process(0.)
	await frames(5)
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	root.get_texture().get_image().save_png(output.path_join(name+".png"))
func wait_floor(demo)->bool:
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	return not demo.loading_floor and demo._in_floor()
func button_for(node:Node,words:String)->Button:
	if node is Button and node.text==words:return node
	for child in node.get_children():
		var found:=button_for(child,words)
		if found!=null:return found
	return null
func freeze(stage)->void:
	stage.set_process(false)
	stage.set_physics_process(false)
	stage.settings.global_light=.52
	stage.settings.distance=16.
	stage.zoom_distance=-1.
func pipeline(stage)->Array:
	var stone=stage.painting.masonry
	return [stage.get_script().resource_path,stage.painting.material.shader.resource_path,stage.painting.surfaces.material.shader.resource_path,stage.light.shader.resource_path,stage.light.get_shader_parameter("perspective"),stage.light.get_shader_parameter("eye_height"),stage.wall_face_height(),stone.environment_theme,stone.wall_pigment.resource_path,stone.strip_height,stage.painting.masonry.wall_height]
func walls_bound(stage)->bool:
	var boxes:PackedVector4Array=stage.light.get_shader_parameter("walls")
	var pigment:PackedVector4Array=stage.painting.material.get_shader_parameter("walls")
	var relief:PackedVector4Array=stage.painting.surfaces.material.get_shader_parameter("walls")
	if boxes.size()!=stage.walls.size() or pigment!=boxes or relief!=boxes:return false
	for i in stage.walls.size():
		var wall:Rect2=stage.walls[i]
		if boxes[i]!=Vector4(wall.position.x,wall.position.y,wall.end.x,wall.end.y):return false
	return true

# Find a comparable uninterrupted physical wall face for the generated
# floor. Both stages stand 60 world units from the visible face with the
# exact same zoom, and the knight points toward that wall.
func ordinary_face(stage,normal:Vector2)->Dictionary:
	for id in stage.walls.size():
		var wall:Rect2=stage.walls[id]
		var along:=normal.orthogonal()
		var length:float=wall.size.x if normal.y!=0. else wall.size.y
		var thick:float=wall.size.y if normal.y!=0. else wall.size.x
		if length<160. or thick>60.:continue
		for fraction in [.35,.5,.65,.25,.75]:
			var foot:=wall.get_center()
			if normal.y!=0.:
				foot.x=lerpf(wall.position.x,wall.end.x,fraction)
				foot.y=wall.end.y if normal.y>0. else wall.position.y
			else:
				foot.y=lerpf(wall.position.y,wall.end.y,fraction)
				foot.x=wall.end.x if normal.x>0. else wall.position.x
			var from:=foot+normal*60.
			if not Layout.inside_floor(stage.plan,from) or stage._resolve_player(from).distance_to(from)>.5 or not stage.in_sight(foot+normal):continue
			var occupied:=false
			for fixture:Dictionary in stage.plan.fixtures+stage.plan.gates:
				if fixture.position.distance_to(foot)<70.:occupied=true
			if occupied:continue
			# The new generation puts different solid props near doors.
			# Choose a genuinely unobstructed physical wall witness
			# without looking at or filtering the resulting material tags.
			var eye:Vector2=from.snapped(Vector2.ONE*stage.LIGHT_CELL)+stage.EYE_OFFSET
			for prop:Dictionary in stage.plan.props:
				if not stage.prop_active(prop):continue
				for offset in range(-32,33,4):
					for z in range(12,145,8):
						var base_point:=foot+along*offset
						var projected:Vector2=eye+(base_point-eye)/(1.-float(z)/stage.EYE_HEIGHT)
						var native_center:=Vector2((projected*.5).floor())*2.+Vector2.ONE
						if stage.DungeonProps.sample(prop,native_center).a>.5:
							occupied=true
							break
					if occupied:break
				if occupied:break
			if occupied:continue
			return {"id":id,"foot":foot,"normal":normal,"from":from,"along":along}
	return {}
func authored_face(stage,id:int,foot:Vector2,normal:Vector2)->Dictionary:
	return {"id":id,"foot":foot,"normal":normal,"from":foot+normal*60.,"along":normal.orthogonal()}
# Independent segment-box entry for the ordinary solid-prism receiver.
# Samples are well below the top cap and away from doors/join edges.
func expected_ray(stage,world:Vector2)->Dictionary:
	var eye:Vector2=stage.wall_eye()
	var delta:=world-eye
	var best:=2.
	var owner:=-1
	var ray:=Vector2(1./(delta.x if absf(delta.x)>1.e-5 else 1.e-5),1./(delta.y if absf(delta.y)>1.e-5 else 1.e-5))
	for i in stage.walls.size():
		var box:Rect2=stage.walls[i]
		var a:Vector2=(box.position-eye)*ray
		var b:Vector2=(box.end-eye)*ray
		var lo:=a.min(b)
		var hi:=a.max(b)
		var entry:=maxf(lo.x,lo.y)
		var t:=maxf(entry,1.-196./224.)
		if t<=minf(1.,minf(hi.x,hi.y)) and t<best:
			best=t
			owner=i
	return {"id":owner,"t":best}
func audit_face(stage,sample:Dictionary,name:String)->void:
	check(not sample.is_empty(),name+" has a physical wall approach")
	if sample.is_empty():return
	var base:Vector2=sample.foot
	var normal:Vector2=sample.normal
	var from:Vector2=sample.from
	stage.player=from
	stage.direction=-normal
	await settle(stage)
	var wall:Rect2=stage.walls[sample.id]
	check(stage._resolve(from,11.).distance_to(from)<1. and stage._resolve(base-normal*2.,11.).distance_to(base-normal*2.)>=10. and not wall.has_point(stage._resolve(base-normal*2.,11.)),name+" uses physical collision as well as a visible wall")
	var eye:Vector2=stage.wall_eye()
	var projected:Vector2=stage.project_wall(base,112.)
	check(projected.is_equal_approx(eye+(base-eye)*2.),name+" projects the half-eye-height course to twice its ground distance")
	if DisplayServer.get_name()=="headless":return
	var tags:Image=stage.surface_buffer.get_texture().get_image()
	var hero=stage.painting.knight
	var hero_top:Vector2=stage.player.snapped(Vector2(2,2))-Vector2(hero.ANCHOR)*2.
	var total:=0
	var matches:=0
	var min_height:=1.
	var max_height:=0.
	var max_error:=0.
	# Test masonry outside the actual opaque player silhouette, not
	# the actor material that legitimately draws over the wall.
	for along in range(-32,33,4):
		for z in range(12,145,8):
			var p:Vector2=stage.project_wall(base+Vector2(sample.along)*along,z)
			var cell:=Vector2i(((p+stage.painting.position)*.5).floor())
			if not Rect2i(Vector2i.ZERO,tags.get_size()).has_point(cell):continue
			var world:Vector2=Vector2(cell)*2.+Vector2.ONE-stage.painting.position
			var hero_texel:=Vector2i(((world-hero_top)*.5).floor())
			if Rect2i(Vector2i.ZERO,hero.pixels.get_size()).has_point(hero_texel) and hero.pixels.get_pixelv(hero_texel).a>=.5:continue
			var hit:=expected_ray(stage,world)
			if hit.id!=sample.id:continue
			var tag:=tags.get_pixelv(cell)
			total+=1
			var height:float=1.-float(hit.t)
			if roundi(tag.g*32.)==int(sample.id)+1 and tag.b>.93 and absf(tag.r-height)<.012:
				matches+=1
				min_height=minf(min_height,tag.r)
				max_height=maxf(max_height,tag.r)
				max_error=maxf(max_error,absf(tag.r-height))
			else:print("Unexpected material sample at ",along,",",z,": ",tag," expected id ",sample.id," depth ",height)
	check(total>=150 and matches==total and max_height-min_height>.4,"%s GPU wall ID/depth agrees with analytic collision rays (%d/%d, max normalized error %.4f, visible height span %.3f)"%[name,matches,total,max_error,max_height-min_height])
	await capture(name)
func audit_fade(stage,name:String)->void:
	var gap:Rect2=stage.plan.arches[0]
	stage.player=gap.get_center()
	stage._update_cover(0.)
	var near:PackedFloat32Array=stage.light.get_shader_parameter("passage_opacity")
	stage.player=gap.end+Vector2(200,200)
	stage._update_cover(0.)
	var far:PackedFloat32Array=stage.light.get_shader_parameter("passage_opacity")
	var wall_alpha:=true
	for i in stage.walls.size():wall_alpha=wall_alpha and is_equal_approx(float(stage.cover[i]),1.)
	check(near.size()>0 and far.size()>0 and is_equal_approx(near[0],.5) and is_equal_approx(far[0],1.) and wall_alpha,name+" only doorway lintels fade, physical walls remain opaque")
func run()->void:
	output=OS.get_temp_dir().path_join("knight-boss-projection")
	DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://boss-projection-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo._enter_floor(0)
	await frames()
	if not await wait_floor(demo):check(false,"Normal dungeon enters");quit(failures+1);return
	var stage=demo.stage
	freeze(stage)
	var standard:=pipeline(stage)
	check(standard[4]==true and standard[5]==224. and standard[6]==112. and standard[7]==0 and walls_bound(stage),"Actual monastery uses projected physical wall and matching material arrays")
	await audit_face(stage,ordinary_face(stage,Vector2.DOWN),"ordinary-facing-north")
	await audit_face(stage,ordinary_face(stage,Vector2.UP),"ordinary-facing-south")
	await audit_fade(stage,"ordinary monastery")
	# Enter from the actual in-game Navigation button, not an isolated
	# editor scene or an old standalone arena preview.
	demo.pause_stage()
	demo._open_settings(true)
	await frames()
	var boss:=button_for(flow.tuning.tabs.get_child(flow.tuning.teleport_tab),"Boss-1")
	check(is_instance_valid(boss),"Actual Boss-1 navigation button exists")
	if boss==null:quit(failures+1);return
	boss.pressed.emit()
	await frames()
	if not await wait_floor(demo):check(false,"Boss-1 loads");quit(failures+1);return
	stage=demo.stage
	freeze(stage)
	check(stage.plan.custom_floor=="Boss-1" and not stage.has_regent and stage.walls.size()==15 and walls_bound(stage),"Actual authored Boss-1's fifteen walls bind both material passes and light blocker arrays")
	check(pipeline(stage)==standard,"Boss-1 and ordinary floor use identical projection scripts, eye, face height, themed masonry source and strip")
	# The vast ossuary can fill a distant screenshot with no nearby wall.
	# Explicitly approach opposite perimeter walls at the same 60-unit
	# distance and zoom as the ordinary floor.
	await audit_face(stage,authored_face(stage,0,Vector2(450,-1904),Vector2.DOWN),"boss-facing-north")
	await audit_face(stage,authored_face(stage,11,Vector2(840,490),Vector2.UP),"boss-facing-south")
	await audit_face(stage,authored_face(stage,5,Vector2(750,-100),Vector2.RIGHT),"boss-corridor-facing-west")
	await audit_fade(stage,"Boss-1")
	stage.settings.distance=52.
	stage.zoom_distance=-1.
	stage.player=Vector2(560,-1330)
	stage.direction=Vector2.RIGHT
	await settle(stage)
	await capture("boss-regent-overview")
	print("Boss wall projection audit: ",checks," checks, failures ",failures)
	quit(failures)
