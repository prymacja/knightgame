extends SceneTree
const E=preload("res://elderly_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()
func frame()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
func capture(name:String)->void:
	await frame()
	if DisplayServer.get_name()!="headless":
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))==OK,"Actual renderer "+name)
func material(a:Color,b:Color)->bool:
	return a.a>.99 and absf(a.r-b.r)<.006 and absf(a.g-b.g)<.006 and absf(a.b-b.b)<.006
func run()->void:
	var e:=E.new()
	var all_complete:=true
	var contacts:=true
	var cases:=0
	var sleeve_counts:Dictionary={}
	var styles:Array=["shoulder_braided","mid_torso_braided","waist_braided"]
	var sheet:=Image.create_empty(8*44,3*40,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("252626"))
	var crop:=Rect2i(E.ANCHOR-Vector2i(22,34),Vector2i(44,40))
	for style in styles:
		var covered:=0
		for h in [1,2,3]:
			for clip in ["Idle","Walk"]:
				for f in E.MOTIONS[clip]:
					e.look.hairstyle="bald"
					e.render(clip,f,h)
					var bare:=e.pixels.duplicate() as Image
					var bare_mat:=e.relief.duplicate() as Image
					e.look.hairstyle=style
					e.render(clip,f,h)
					var expected:=e.front_braid_layer
					var bounds:=expected.get_used_rect()
					var neck:=Vector2(e.joints.head)+Vector2.DOWN
					var a:Vector2=e.joints.right_shoulder
					var b:Vector2=e.joints.right_elbow
					var c:Vector2=e.joints.right_grip
					for y in range(bounds.position.y,bounds.end.y):
						for x in range(bounds.position.x,bounds.end.x):
							var p:=Vector2i(x,y)
							if expected.get_pixelv(p).a<.99 or y<E.ANCHOR.y+roundi(neck.y)+3: continue
							var before:=bare_mat.get_pixelv(p)
							var shown:=e.relief.get_pixelv(p)
							if material(before,E.FLESH) or material(before,E.CANE_MAT):
								contacts=contacts and e.pixels.get_pixelv(p)==bare.get_pixelv(p) and shown==before
							else:
								all_complete=all_complete and material(shown,Hair.MATERIAL) and e.pixels.get_pixelv(p)==expected.get_pixelv(p)
								var point:=Vector2(p-E.ANCHOR)
								var distance:=minf(point.distance_to(Geometry2D.get_closest_point_to_segment(point,a,b)),point.distance_to(Geometry2D.get_closest_point_to_segment(point,b,c)))
								if h==2 and material(before,E.FABRIC) and distance<=1.4 and material(shown,Hair.MATERIAL): covered+=1
					# Every visible cane texel, and all gripping-hand texels around
					# the actual joint, must be identical to the bald reference.
					var body_box:=bare.get_used_rect()
					for y in range(body_box.position.y,body_box.end.y):
						for x in range(body_box.position.x,body_box.end.x):
							var p:=Vector2i(x,y)
							var m:=bare_mat.get_pixelv(p)
							if material(m,E.CANE_MAT) or (material(m,E.FLESH) and Vector2(p-E.ANCHOR).distance_to(c)<2.):
								contacts=contacts and e.pixels.get_pixelv(p)==bare.get_pixelv(p) and e.relief.get_pixelv(p)==m
					cases+=1
					if h==2 and clip=="Walk": sheet.blit_rect_mask(e.pixels,e.pixels,crop,Vector2i(f*44,styles.find(style)*40))
		sleeve_counts[style]=covered
	check(cases==108 and all_complete,"All three frontal braid lengths, 3 headings, 12 idle/walk frames: no sleeve clipping")
	check(contacts,"All visible cane and right hand grip texels preserved exactly in all 108 poses")
	check(sleeve_counts.values().all(func(n):return n>0),"Every south-facing braided length actually overlaps the right sleeve: "+str(sleeve_counts))
	sheet.resize(sheet.get_width()*4,sheet.get_height()*4,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(OS.get_temp_dir().path_join("elderly-south-braids-gait-native.png"))==OK,"Actual native south braid gait proof")
	var studio:=Studio.new()
	root.add_child(studio)
	await frame()
	studio._set_body_type("elderly")
	studio.playing=false
	var picker:OptionButton
	for candidate in studio.elderly_figure.find_children("*","OptionButton",true,false):
		if candidate.item_count==E.hairstyles().size(): picker=candidate
	check(is_instance_valid(picker),"Actual Elderly hairstyle selector present")
	if is_instance_valid(picker):
		for style in styles:
			picker.select(E.hairstyles().keys().find(style))
			picker.item_selected.emit(picker.selected)
			studio.heading=2
			studio.direction.select(2)
			studio.clip="Walk"
			studio.clock=0.
			studio._process(0.)
			check(studio.elderly_model.look.hairstyle==style,"Actual Studio chosen braid "+style)
			await capture("elderly-south-"+style+"-studio-final")
			var area:=Area.new()
			area.configure_preview(studio.elderly_model,"elderly",{})
			root.add_child(area)
			area.set_physics_process(false)
			area.set_process(false)
			area.facing=Vector2.DOWN
			area.pose_clip="Walk"
			area.pose_frame=2
			area.queue_redraw()
			await frame()
			studio.elderly_model.render("Walk",2,2)
			area.preview_model.render("Walk",2,2)
			check(area.preview_model.pixels.get_data()==studio.elderly_model.pixels.get_data(),"Detached Test Area uses exact same braid pose "+style)
			await capture("elderly-south-"+style+"-test-final")
			area.queue_free()
			await frame()
	print("Elderly braid overlap audit: ",checks," checks; ",failures," failures")
	quit(failures)
