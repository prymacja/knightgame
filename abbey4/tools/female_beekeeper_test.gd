extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const TestArea=preload("res://sprite_test_area.gd")
const Basket=preload("res://beekeeper_art.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",what)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual graphical "+name)
func run()->void:
	var r:=Female.new()
	var coverage:=true
	var shape:=true
	var no_hair:=true
	var wicker:=true
	var frames:=0
	for hood:String in ["","hood_up","hood_down"]:
		for h:int in 8:
			for clip:String in ["Idle","Walk","Pray","Sit"]:
				for f:int in Female.MOTIONS[clip]:
					r.look.merge({"headwear":"","hood":hood,"veil":false,"hair":false},true)
					r.render(clip,f,h)
					var bare:=r.pixels.get_used_rect()
					r.look.merge({"headwear":"beekeeper_hat","hair":true,"hairstyle":"waist_braided","veil":true},true)
					r.render(clip,f,h)
					var box:=r.pixels.get_used_rect()
					var image:=r.pixels.duplicate()
					var relief:=r.relief.duplicate()
					shape=shape and box.end.y==bare.end.y and Rect2i(Vector2i.ONE,r.pixels.get_size()-Vector2i.ONE*2).encloses(box)
					var visible:=false
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							var c:Color=relief.get_pixel(x,y)
							coverage=coverage and image.get_pixel(x,y).a==c.a
							# Wicker pigment is an authored, opaque brown ramp. The
							# hood can conceal it fully in a genuine rear view.
							var p:Color=image.get_pixel(x,y)
							if p.a>.99 and Vector3(c.r,c.g,c.b).distance_to(Vector3(Basket.WICKER.r,Basket.WICKER.g,Basket.WICKER.b))<.009:
								for rgb:String in Basket.RAMP:
									if p.is_equal_approx(Color(rgb)):visible=true
					wicker=wicker and (visible or hood=="hood_up" and h in [5,6,7])
					r.look.merge({"hair":false,"veil":false},true)
					r.render(clip,f,h)
					no_hair=no_hair and image.get_data()==r.pixels.get_data()
					frames+=1
	check(frames==336 and coverage and shape,"All female cap/cowl pose frames keep native coverage, transparent padding and ground pivot")
	check(no_hair,"Basket hides all hairstyles and incompatible veil inputs")
	check(wicker,"Wicker visible in exposed headings while wrapped rear cowl can conceal it")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("female")
	studio.playing=false
	var head=studio.layer_selectors["female_head"]
	head.select_layer("hood","hood_up")
	head.select_layer("headwear","beekeeper_hat")
	check(studio.female_model.look.headwear=="beekeeper_hat" and studio.female_model.look.hood=="hood_up" and not studio.female_model.look.veil,"Basket preserves raised cowl")
	check(head.quick_dyers.hood_color.visible and not head.quick_dyers.headwear_color.visible,"Only cowl dye is offered in wicker mode")
	head.select_layer("hood","hood_down")
	check(studio.female_model.look.headwear=="beekeeper_hat" and studio.female_model.look.hood=="hood_down","Lowered cowl also compatible")
	head.select_layer("veil",true)
	check(studio.female_model.look.headwear=="" and studio.female_model.look.veil,"Ordinary veil incompatible with wicker hat")
	head.select_layer("headwear","hennin")
	head.select_layer("headwear","beekeeper_hat")
	check(studio.female_model.look.headwear=="beekeeper_hat" and not studio.female_model.look.veil,"Basket replaces other female headdress")
	head.select_layer("hood","hood_up")
	head.select_dye("hood_color",Color("d4c8ae"))
	for h:int in [0,1,2,4,6]:
		studio.heading=h
		studio.direction.select(h)
		studio._process(0.)
		await capture("female-beekeeper-cowl-%d.png"%h)
	var area:=TestArea.new()
	area.configure_preview(studio.female_model,"female",{})
	root.add_child(area)
	await process_frame
	area.set_physics_process(false)
	check(area.preview_model.look.headwear=="beekeeper_hat" and area.preview_model.look.hood=="hood_up","Detached Test preserves layered basket and cowl")
	area.advance_preview(.4,Vector2(1.,0.),false,false)
	check(area.pose_clip=="Walk","Detached female basket walk works")
	await capture("female-beekeeper-test.png")
	area.queue_free()
	await process_frame
	studio.queue_free()
	await process_frame
	print("Female beekeeper audit: ",checks," checks, ",failures," failures")
	quit(failures)
