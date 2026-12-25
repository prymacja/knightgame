extends SceneTree

const Art=preload("res://censer_swing_art.gd")
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func button(node:Node,caption:String)->Button:
	if node is Button and node.text==caption and node.is_visible_in_tree():return node
	for child in node.get_children():
		var found:=button(child,caption)
		if found!=null:return found
	return null
func click(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new();motion.position=at;motion.global_position=at;root.push_input(motion,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		root.push_input(e,true)
func click_button(node:Node,caption:String)->bool:
	var found:=button(node,caption)
	if found==null:return false
	click(found.get_global_rect().get_center());return true
func escape()->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=KEY_ESCAPE;e.keycode=KEY_ESCAPE;e.pressed=down;root.push_input(e,true)
func capture(stage,name:String)->Array:
	stage._process(0.)
	await frames(3);await RenderingServer.frame_post_draw
	var result:=[stage.lit.get_texture().get_image(),stage.world_buffer.get_texture().get_image(),stage.surface_buffer.get_texture().get_image()]
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("kg-incense-wall-"+name+".png"))
	return result
func find_wall(stage,normal:Vector2)->Dictionary:
	# Find an actual long unobstructed masonry face, with the player and
	# emitter on its walkable side. Choose by clearance, not a mock wall.
	for wall:Rect2 in stage.walls:
		if not wall.has_area():continue
		var tangent:=Vector2(-normal.y,normal.x)
		var along:=wall.size.dot(tangent.abs())
		if along<96.:continue
		var extent:float=wall.size.dot(normal.abs())*.5
		for shift:float in [0.,-24.,24.,-48.,48.]:
			var rim:=wall.get_center()+normal*extent+tangent*shift
			var source:=rim+normal*20.
			var player:=rim+normal*76.
			if not stage.incense_walkable(source) or not stage.incense_walkable(player):continue
			if stage._resolve_player(player).distance_to(player)>3.:continue
			if not stage.incense_walkable(rim+normal*2.-tangent*18.) or not stage.incense_walkable(rim+normal*2.+tangent*18.):continue
			return {"rim":rim,"source":source,"player":player,"normal":normal}
	return {}
func luma(c:Color)->float:return c.r+c.g+c.b
func world_pixel(stage,at:Vector2)->Vector2i:return Vector2i(((at+stage.painting.position)*.5).floor())
func lift_at(before:Image,after:Image,at:Vector2i)->float:
	if not Rect2i(Vector2i.ZERO,before.get_size()).has_point(at):return 0.
	return luma(after.get_pixelv(at))-luma(before.get_pixelv(at))
func edge_jump(stage,clear:Image,smoke:Image,site:Dictionary,height:=0.)->float:
	var total:=0.;var count:=0
	var n:Vector2=site.normal;var tangent:=Vector2(-n.y,n.x)
	for s in range(-18,20,2):
		var rim:Vector2=site.rim+tangent*float(s)
		var a:=world_pixel(stage,stage.project_wall(rim+n*1.,height))
		var b:=world_pixel(stage,stage.project_wall(rim-n*1.,height))
		total+=absf(lift_at(clear,smoke,a)-lift_at(clear,smoke,b));count+=1
	return total/float(count)

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://incense-wall-pause-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false)
	var gear=demo.inventory
	for slot:String in ["right_arm","left_arm"]:
		if not gear.body[slot].is_empty():gear.move(gear.body[slot],"backpack")
	if gear.lantern_mounted():gear.move("lantern","backpack")
	if not gear.owns("censer"):gear.add_to_backpack("censer")
	gear.add_to_backpack("incense",1);gear.move("censer","right_arm")
	check(gear.load_censer("censer","incense") and gear.toggle_censer(),"Actual held censer loaded and ignited")
	demo._enter_floor(0,"entry");await frames()
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false);stage.enemies.clear();stage.paused=false;stage.mouse_in_window=false
	stage.phase=stage.Phase.FIGHT
	var fog=stage.incense
	# Press the real attack binding. Reach the actual swing-release frame
	# but pause before recovery; this used to permanently eat menu LMB.
	click(Vector2(640,350))
	for i in 100:
		if stage.censer_swing.emitted:break
		stage.censer_swing.advance(1./60.)
	fog.tick(.25);fog.sync_view()
	check(stage.censer_swing.active() and stage.censer_swing.emitted and fog.visible,"Actual mouse swing is committed with dispersed smoke")
	var swing_time:float=stage.censer_swing.time
	escape();await frames()
	check(stage.paused and is_instance_valid(demo.dialog),"Real Escape opens the campaign pause menu during the committed swing")
	check(click_button(demo.dialog,"Settings"),"Visible Settings button receives real mouse press/release")
	await frames()
	check(flow.tuning.visible and stage.paused and stage.censer_swing.time==swing_time,"Settings opens; committed swing stays frozen and doesn't swallow UI presses")
	escape();await frames()
	check(is_instance_valid(demo.dialog) and stage.paused,"Escape returns from Settings to pause menu")
	if is_instance_valid(demo.dialog):check(click_button(demo.dialog,"Navigation"),"Real Navigation click on smoke-filled paused floor")
	await frames()
	check(flow.tuning.visible and flow.tuning.tabs.current_tab==flow.tuning.teleport_tab,"Navigation opens by mouse while swing remains committed")
	escape();await frames()
	if is_instance_valid(demo.dialog):check(click_button(demo.dialog,"Continue"),"Real Continue click on smoke-filled paused floor")
	await frames()
	check(not stage.paused and stage.censer_swing.active() and stage.censer_swing.time==swing_time,"Continue resumes the same committed swing without attack/menu state leakage")
	stage.censer_swing.clear();fog.field.clear();fog.sync_view()
	stage.settings.global_light=.65;stage.settings.brightness=1.;stage.settings.distance=16.;stage.clock=2.
	var sites:int=0
	var total_old_seam:=0.
	var total_new_seam:=0.
	for normal:Vector2 in [Vector2.DOWN,Vector2.RIGHT,Vector2.UP,Vector2.LEFT]:
		var site:=find_wall(stage,normal)
		if site.is_empty():continue
		sites+=1
		stage.player=site.player;stage.direction=-normal
		fog.field.clear();fog.sync_view()
		var clear:Array=[]
		if graphical:clear=await capture(stage,"clear-"+str(sites))
		for i in 15:
			stage.censer_swing_emitted.emit(site.source,"incense")
			for j in 4:fog.tick(.25)
		fog.sync_view()
		check(fog.field.sample(site.rim+normal*5.)>0. and fog.field.sample(site.rim-normal*3.)==0.,"Physical concentration remains blocked at wall direction "+str(normal))
		if not graphical:continue
		stage._process(0.);await frames()
		var mat:ShaderMaterial=fog.material
		var boundary_count:int=mat.get_shader_parameter("boundary_count")
		var bounds:Vector4=mat.get_shader_parameter("scene_bounds")
		mat.set_shader_parameter("projected_walls",false);mat.set_shader_parameter("boundary_count",0);mat.set_shader_parameter("scene_bounds",Vector4(-100000.,-100000.,100000.,100000.))
		var old:=await capture(stage,"old-"+str(sites))
		mat.set_shader_parameter("projected_walls",true);mat.set_shader_parameter("boundary_count",boundary_count);mat.set_shader_parameter("scene_bounds",bounds)
		var after:=await capture(stage,"fixed-"+str(sites))
		var before_jump:=edge_jump(stage,clear[0],old[0],site);var after_jump:=edge_jump(stage,clear[0],after[0],site)
		var projected_jump:=edge_jump(stage,clear[0],after[0],site,34.)
		total_old_seam+=before_jump
		total_new_seam+=after_jump
		check(projected_jump<.32,"Projected physical clipping edge feathers within native wall texels: "+str(normal))
		var high_wall_changes:=0;var low_wall_changes:=0;var black_changes:=0;var total_changes:=0
		var raw:Image=clear[0];var actual:Image=after[0];var tags:Image=clear[2]
		for y in raw.get_height():
			for x in raw.get_width():
				var a:=raw.get_pixel(x,y);var b:=actual.get_pixel(x,y)
				if a==b:continue
				total_changes+=1
				if a.r==0. and a.g==0. and a.b==0.:black_changes+=1
				var tag:=tags.get_pixel(x,y);var owner:=roundi(tag.g*32.)-1
				if (tag.b>.93 and (owner<15 or owner>=26)) or absf(tag.b-.18)<.004:
					if tag.r*224.>=47.:high_wall_changes+=1
					elif tag.r*224.<28.:low_wall_changes+=1
		print("Wall ",normal," old/new seam jump ",before_jump,"/",after_jump," projected seam ",projected_jump," changed ",total_changes," low wall ",low_wall_changes," high wall ",high_wall_changes," black ",black_changes)
		check(total_changes>100 and low_wall_changes>100 and high_wall_changes==0 and black_changes==0,"Depth-aware veil changes only visible low/foreground surfaces: "+str(normal))
		check(after[1].get_data()==clear[1].get_data() and after[2].get_data()==clear[2].get_data(),"Original world pigment and material byte exact: "+str(normal))
		fog.field.clear();fog.sync_view()
		var again:=await capture(stage,"cleared-"+str(sites))
		check(again[0].get_data()==clear[0].get_data(),"Empty field exactly restores the wall view: "+str(normal))
	if graphical:check(total_new_seam<total_old_seam,"Aggregate old collision-plane seam is reduced in the actual lit output")
	check(sites>=3,"Three or more actual authored/generated wall directions exercised")
	print("Incense wall/pause audit: ",checks," checks, failures ",failures)
	quit(failures)
