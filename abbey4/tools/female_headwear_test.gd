extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const TestArea=preload("res://sprite_test_area.gd")
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",what)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual graphical capture "+name)
func run()->void:
	var r:=Female.new()
	var sheet:=Image.create_empty(8*44,6*64,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("38352d"))
	var material_matches:=true
	var hair_hidden:=true
	var dye_fixed_linen:=true
	for item in ["hennin","embroidered_cap"]:
		for h in range(8):
			for clip in ["Idle","Walk","Pray","Sit"]:
				for f in Female.MOTIONS[clip]:
					r.look.merge({"headwear":"","hair":false,"hood":"","veil":false},true)
					r.render(clip,f,h)
					var bare:=r.pixels.get_used_rect()
					r.look.merge({"headwear":item,"hair":true,"hairstyle":"waist_braided","headwear_color":Color("793b46")},true)
					r.render(clip,f,h)
					var box:=r.pixels.get_used_rect()
					var image:=r.pixels.duplicate()
					var relief:=r.relief.duplicate()
					check(box.end.y==bare.end.y and box.position.y<=bare.position.y-2,"%s %s %d/%d adds crown without moving ground"%( [item,clip,h,f]))
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							material_matches=material_matches and image.get_pixel(x,y).a==relief.get_pixel(x,y).a and image.get_pixel(x,y).a in [0.,1.]
					r.look.merge({"hairstyle":"shoulder","hair_color":Color("ce8351"),"hood":"hood_up","veil":true},true)
					r.render(clip,f,h)
					hair_hidden=hair_hidden and image.get_data()==r.pixels.get_data()
					r.look.headwear_color=Color("445667")
					r.render(clip,f,h)
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							var m:Color=relief.get_pixel(x,y)
							if m.a>.99 and absf(m.g-Female.VEIL_LINING_MAT.g)<.004 and absf(m.b-Female.VEIL_LINING_MAT.b)<.004:
								dye_fixed_linen=dye_fixed_linen and image.get_pixel(x,y)==r.pixels.get_pixel(x,y)
					if (clip=="Idle" and f==0) or (clip=="Walk" and f==2) or clip=="Pray":
						var row:= (0 if item=="hennin" else 3)+(["Idle","Walk","Pray"].find(clip))
						sheet.blit_rect_mask(image,image,Rect2i(Female.ANCHOR-Vector2i(22,59),Vector2i(44,64)),Vector2i(h*44,row*64))
	check(material_matches,"Native opaque pixels and material masks agree across every pose")
	check(hair_hidden,"All hairstyles and incompatible hood/veil inputs are hidden")
	check(dye_fixed_linen,"White linen unaffected by natural cloth dye")
	check(sheet.save_png(OS.get_temp_dir().path_join("female-headwear-sheet.png"))==OK,"Saved directional native pose sheet")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("female")
	studio.playing=false
	var head=studio.layer_selectors["female_head"]
	head.select_layer("hood","hood_up")
	head.select_layer("veil",true)
	head.select_layer("headwear","hennin")
	check(studio.female_model.look.headwear=="hennin" and studio.female_model.look.hood=="" and not studio.female_model.look.veil,"Hennin clears incompatible layers")
	check(head.quick_dyers.headwear_color.visible and not head.quick_dyers.hood_color.visible,"Collapsed head dye targets crown")
	head.select_dye("headwear_color",Color("575e41"))
	check(studio.female_model.look.headwear_color==Color("575e41") and head.quick_dyers.headwear_color.color==Color("575e41"),"Quick dye uses natural cloth palette")
	head.select_dye("headwear_color",Color("793b46"))
	head.select_layer("headwear","embroidered_cap")
	check(studio.female_model.look.headwear=="embroidered_cap","Cap replaces hennin")
	head.select_layer("veil",true)
	check(studio.female_model.look.headwear=="" and studio.female_model.look.veil,"Veil replaces cap")
	check(not head.quick_dyers.headwear_color.visible and head.quick_dyers.hood_color.visible,"Ordinary cowl quick dye is restored")
	for item in ["hennin","embroidered_cap"]:
		head.select_layer("headwear",item)
		studio.heading=2
		studio.direction.select(2)
		studio._process(0.)
		await capture("female-"+item+"-studio.png")
		var area:=TestArea.new()
		area.configure_preview(studio.female_model,"female",{})
		root.add_child(area)
		await process_frame
		area.set_physics_process(false)
		check(area.preview_model.look==studio.female_model.look and area.preview_model!=studio.female_model,"Detached preview carries "+item)
		area.advance_preview(.4,Vector2(1.,0.),false,false)
		check(area.pose_clip=="Walk","Detached walk "+item)
		await capture("female-"+item+"-test.png")
		area._trigger_pose_button("Pray")
		area.advance_preview(0.,Vector2.ZERO,false,false)
		check(area.pose_clip=="Pray","Detached prayer "+item)
		await capture("female-"+item+"-pray.png")
		area.queue_free()
		await process_frame
	print("Female headwear ",checks," checks, ",failures," failures")
	quit(failures)
