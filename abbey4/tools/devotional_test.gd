extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const D=preload("res://devotional_pose.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("kg-devotional")
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func frames()->void:
	await process_frame
	await process_frame
func native(r)->bool:
	var rect:Rect2i=r.pixels.get_used_rect()
	if not rect.has_area() or rect.position.x<1 or rect.position.y<1 or rect.end.x>=144 or rect.end.y>=162:return false
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if (r.pixels.get_pixel(x,y).a>0.)!=(r.relief.get_pixel(x,y).a>0.):return false
	return true
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func press(node:Node,caption:String)->bool:
	if node is Button and node.text==caption:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if press(child,caption):return true
	return false
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	var male:=Rig.new()
	male.look=male.DEFAULT.duplicate(true)
	male.look.tunic=true
	male.look.garment="fine_tunic"
	male.look.chest=""
	male.look.head=""
	male.look.beard=false
	male.look.right_arm="sword"
	male.look.left_arm="wooden_shield"
	var female:=Female.new()
	female.look.garment="fine_dress"
	female.look.hair=true
	for is_female in [false,true]:
		var r= female if is_female else male
		var motions:Dictionary=D.FEMALE_CLIPS if is_female else D.CLIPS
		for clip in motions:
			var sample:Array=[0,3,7,11,15,19] if clip in [D.SIGN,D.KNEEL_SIGN] else [0,3,6,9,13,16]
			var sheet:=Image.create_empty(8*72,sample.size()*68,false,Image.FORMAT_RGBA8)
			sheet.fill(Color("242620"))
			for heading in range(8):
				for frame in range(motions[clip]):
					r.render(clip,frame,heading)
					check(native(r),"Native registered "+str(is_female)+clip+str(heading)+":"+str(frame))
					if not is_female and clip!=D.TAUNT:check(r.primary=="" and r.secondary=="","Devotional hands visually empty")
					if frame in sample:
						var crop:=Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(36,52),Vector2i(72,68))
						sheet.blit_rect_mask(r.pixels,r.pixels,crop,Vector2i(heading*72,sample.find(frame)*68))
			sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
			sheet.save_png(out.path_join(("female-" if is_female else "male-")+clip+".png"))
	# Check the actual solved four contacts, anatomical handedness,
	# stationary foot anchors and native layering under diverse kits.
	for heading in range(8):
		for pair in [[male,D.SIGN],[male,D.KNEEL_SIGN],[female,D.SIGN],[female,D.KNEEL_SIGN]]:
			var r=pair[0]
			for f in D.TOUCH_FRAMES:
				r.render(pair[1],f,heading)
				var hand:Vector2=r.j.rest_arms[1].wrist
				var torso:Vector2=r.j.torso+Vector2.DOWN*int(r==female)
				var neck:Vector2=r.j.neck+Vector2.DOWN*(1.25 if r==female else 0.)
				var gf:=Vector2(r.j.fore)*Vector2(1.,.51)
				var right:Vector2=r.j.right
				var spread:=Vector2(right.x*(3.9 if r==female else 5.25)-Vector2(r.j.fore).x*(1.45 if r==female else 1.95),right.y*(1.15 if r==female else 1.55))
				var targets:=[neck+gf*2.7+Vector2.UP*1.3,torso+gf*3.1+Vector2.DOWN*6.6,torso-spread+gf*1.5+Vector2.DOWN*.8,torso+spread+gf*1.5+Vector2.DOWN*.5]
				check(hand.distance_to(targets[D.TOUCH_FRAMES.find(f)])<.05,"Exact right-hand contact in "+str(pair[1])+str(heading)+":"+str(f))
		for r in [male,female]:
			r.render("Pray",0,heading)
			var prayer:Image=r.pixels.duplicate()
			for action in [D.KNEEL_SIGN,D.PROSTRATION]:
				for f in [0,D.CLIPS[action]-1]:
					r.render(action,f,heading)
					check(r.pixels.get_data()==prayer.get_data(),"Kneeling action returns identically to prayer "+str(heading)+action)
		male.render(D.PROSTRATION,0,heading)
		var feet:Dictionary=male.j.rest_legs.duplicate(true)
		male.render(D.PROSTRATION,7,heading)
		check(male.j.rest_legs[1].knee==feet[1].knee and male.j.rest_legs[-1].toe==feet[-1].toe and male.j.bow.bend==1.,"Prostration knees and toes planted")
	var old_male:Dictionary=male.look.duplicate(true)
	var old_female:Dictionary=female.look.duplicate(true)
	for outfit in [{"garment":"cassock","chest":"","head":"mitre","hood":""},{"garment":"fine_tunic","chest":"reinforced_cuirass","head":"reinforced_helm","hood":"hood_down","surcoat":true},{"garment":"habit","head":"beekeeper_hat","hood":"hood_up","chest":"","surcoat":false},{"garment":"fine_tunic","head":"nasal","hood":"hood_up","cape":"cape","chest":"mail"}]:
		male.look.merge(outfit,true)
		for heading in range(8):
			for clip in D.CLIPS:
				male.render(clip,7,heading)
				check(native(male),"Layered male "+str(outfit)+clip+str(heading))
	for outfit in [{"garment":"nun_habit","apron":true,"hood":"hood_up","veil":true,"headwear":""},{"garment":"fine_dress","apron":true,"hood":"","veil":false,"headwear":"hennin"},{"garment":"medieval_dress","apron":false,"hood":"","headwear":"embroidered_cap"},{"garment":"fine_dress","headwear":"beekeeper_hat","hood":"hood_up","veil":false}]:
		female.look.merge(outfit,true)
		for heading in range(8):
			for clip in D.FEMALE_CLIPS:
				female.render(clip,7,heading)
				check(native(female),"Layered female "+str(outfit)+clip+str(heading))
	male.look=old_male
	female.look=old_female
	# Actual Studio and detached Test in a temporary game.
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://devotional-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await frames()
	demo.stage.crt=false
	demo.pause_stage()
	var old:Dictionary=Store.export_inventory(demo.inventory).duplicate(true)
	demo._open_settings(true)
	var menu=flow.tuning
	menu.open_studio()
	await frames()
	var studio=menu.studio
	studio._set_body_type("male")
	studio.model.look=male.look.duplicate(true)
	for body in ["male","female"]:
		studio._set_body_type(body)
		studio.playing=false
		studio.heading=0
		studio.direction.select(0)
		var clip_names:Array=D.CLIPS.keys() if body=="male" else D.FEMALE_CLIPS.keys()
		for clip in clip_names:
			check(clip in studio.motion_values,"Actual Studio lists "+body+clip)
			studio.motion_picker.select(studio.motion_values.find(clip))
			studio.motion_picker.item_selected.emit(studio.motion_values.find(clip))
			studio.clock=7.
			studio._process(0.)
			await capture("studio-"+body+"-"+clip)
		check(press(studio,"Test"),"Test button for "+body)
		await frames()
		var area=menu.studio_test
		area.set_physics_process(false)
		for clip in clip_names:
			check(press(area,D.label(clip)),"Actual Test action "+body+clip)
			area.advance_preview(.7,Vector2.ZERO,false,false)
			check(area.pose_clip==clip and area.pose_frame>=6,"Test motion plays "+body+clip)
			await capture("test-"+body+"-"+clip)
			area.advance_preview(3.,Vector2.ZERO,false,false)
			check(area.posed_rest.is_empty(),"Test action finishes "+body+clip)
		check(press(area,"Return to Studio"),"Return from Test")
		await frames()
	check(Store.export_inventory(demo.inventory)==old,"Live equipment untouched by Test")
	print("Devotional audit: ",checks," checks, ",failures," failures")
	quit(failures)
