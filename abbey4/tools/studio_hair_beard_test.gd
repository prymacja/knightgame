extends SceneTree

const Elder=preload("res://elderly_studio_rig.gd")
const Male=preload("res://wardrobe.gd")
const Studio=preload("res://sprite_studio.gd")
const Stage=preload("res://sprite_test_area.gd")
const Hair=preload("res://studio_hair_beard_art.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",what)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual viewport "+name)
func run()->void:
	var elder:=Elder.new()
	var male:=Male.new()
	male.look.merge({"tunic":true,"chest":"","head":"","hood":"","coif_layer":"","right_arm":"","left_arm":"","beard":false},true)
	var proof:=Image.create_empty(8*46,7*48,false,Image.FORMAT_RGBA8)
	proof.fill(Color("38362d"))
	var material_alignment:=true
	var beard_lengths:=true
	var rear_peeks:=true
	for h in range(8):
		var fore:=Vector2.from_angle(h*TAU/8.)
		for clip in Elder.MOTIONS:
			for frame in Elder.MOTIONS[clip]:
				elder.look.beard_length="none"
				elder.render(clip,frame,h)
				var bare:=elder.pixels.duplicate()
				var previous:=0
				for length in ["short","medium","long"]:
					elder.look.beard_length=length
					elder.render(clip,frame,h)
					var count:=0
					var bottom:=-1000
					var rect:=elder.pixels.get_used_rect()
					for y in range(rect.position.y,rect.end.y):
						for x in range(rect.position.x,rect.end.x):
							var m:=elder.relief.get_pixel(x,y)
							material_alignment=material_alignment and m.a==elder.pixels.get_pixel(x,y).a
							if m.a>.99 and absf(m.r-Hair.BEARD_MAT.r)<.004 and absf(m.g-Hair.BEARD_MAT.g)<.004:
								count+=1;bottom=maxi(bottom,y-Elder.ANCHOR.y)
					if fore.y<-.4:
						var neck_y:=roundi(Vector2(elder.joints.head).y)
						rear_peeks=rear_peeks and count>0 and count>=previous and count<12 and bottom<=neck_y+7 and elder.pixels.get_data()!=bare.get_data()
					else:
						beard_lengths=beard_lengths and count>=previous and count>0
						if length=="long":beard_lengths=beard_lengths and bottom>=-3 and bottom<=-1
					previous=count
					if clip=="Idle" and frame==0 or clip=="Walk" and frame==3:
						var row: int=["short","medium","long"].find(length)+(0 if clip=="Idle" else 3)
						proof.blit_rect_mask(elder.pixels,elder.pixels,Rect2i(Elder.ANCHOR-Vector2i(23,43),Vector2i(46,48)),Vector2i(h*46,row*48))
		male.look.very_long_hair=false
		male.render("Idle",0,h)
		var short_hair:=male.pixels.duplicate()
		male.look.very_long_hair=true
		male.render("Idle",0,h)
		check(short_hair.get_data()!=male.pixels.get_data(),"Male very long hair differs heading "+str(h))
		proof.blit_rect_mask(male.pixels,male.pixels,Rect2i(male.origin-Vector2i(23,43),Vector2i(46,48)),Vector2i(h*46,6*48))
		for clip in ["Walk","Pray","Sit","Guard","Across"]:
			male.render(clip,0,h)
			var box:=male.pixels.get_used_rect()
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					material_alignment=material_alignment and male.pixels.get_pixel(x,y).a==male.relief.get_pixel(x,y).a
	for covering in ["helmet","reinforced_helm","beekeeper_hat"]:
		male.look.head=covering
		male.look.very_long_hair=false
		male.render("Idle",0,2)
		var masked:=male.pixels.duplicate()
		male.look.very_long_hair=true
		male.render("Idle",0,2)
		check(masked.get_data()==male.pixels.get_data(),"Long hair hides under "+covering)
	male.look.head=""
	male.look.hood="hood_up"
	male.look.very_long_hair=false
	male.render("Idle",0,2)
	var masked:=male.pixels.duplicate()
	male.look.very_long_hair=true
	male.render("Idle",0,2)
	check(masked.get_data()==male.pixels.get_data(),"Long hair hides under raised cloth hood")
	male.look.hood=""
	check(material_alignment,"Native color and material coverage agrees")
	check(rear_peeks,"All rear views show only foreshortened beard wisps at the neck")
	check(beard_lengths,"Visible beard length grows and longest reaches two pixels above ground")
	check(proof.save_png(OS.get_temp_dir().path_join("studio-hair-beard-sheet.png"))==OK,"Native turnaround")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("male")
	studio.options.hair.item_selected.emit(2)
	check(studio.model.look.hair==true and studio.model.look.very_long_hair,"Male very long visible in Studio without changing normal hair flag")
	studio.options.hair.item_selected.emit(0)
	check(studio.model.look.hair==false and studio.model.look.very_long_hair==false,"Shaved selection clears long hairstyle")
	studio.options.hair.item_selected.emit(1)
	check(studio.model.look.hair==true and studio.model.look.very_long_hair==false,"Short selection restores ordinary hair")
	studio.options.hair.item_selected.emit(2)
	studio.model.look.merge(male.look,true)
	studio._refresh_wardrobe_controls()
	studio._process(0.)
	await capture("studio-male-very-long.png")
	var area:=Stage.new()
	area.configure_preview(studio.model,"male",{})
	root.add_child(area)
	await process_frame
	area.set_physics_process(false)
	check(area.preview_model.look.very_long_hair==true,"Detached Test copies very long hair")
	area.advance_preview(.2,Vector2(1.,0.),false,false)
	await capture("test-male-very-long.png")
	area.queue_free()
	await process_frame
	studio._set_body_type("elderly")
	var picker:OptionButton
	for row in studio.elderly_figure.get_children():
		for child in row.get_children():
			if child is OptionButton and child.item_count==4 and child.get_item_text(0)=="None":picker=child
	check(is_instance_valid(picker),"Elder Beard picker has None, Short, Medium, Long")
	if is_instance_valid(picker):
		picker.select(3)
		picker.item_selected.emit(3)
	check(studio.elderly_model.look.beard_length=="long","Studio chooses long beard")
	studio._process(0.)
	await capture("studio-elder-long-beard.png")
	studio.playing=false
	studio.turning=false
	for h:int in [5,6,7]:
		studio.heading=h
		studio.direction.select(h)
		studio._process(0.)
		await capture("studio-elder-beard-rear-%d.png"%h)
	var elder_area:=Stage.new()
	elder_area.configure_preview(studio.elderly_model,"elderly",{})
	root.add_child(elder_area)
	await process_frame
	elder_area.set_physics_process(false)
	check(elder_area.preview_model.look.beard_length=="long","Detached Test copies elder beard")
	elder_area.advance_preview(.2,Vector2(1.,0.),false,false)
	await capture("test-elder-long-beard.png")
	elder_area.aim_valid=false
	elder_area.advance_preview(.2,Vector2.UP,false,false)
	await capture("test-elder-north-beard.png")
	# Cross-feature audit: an exposed beard falls over the cowl mantle;
	# any fully enclosed mask/helmet hides it in every heading and motion.
	var combined:=Elder.new()
	var preserves:=true
	for outfit in [{"hood":"hood_up"},{"hood":"hood_down"},{"head":"nasal"},{"head":"helmet"},{"hood":"hood_up","head":"beekeeper_hat"},{"head":"reinforced_helm"}]:
		for h in 8:
			for motion in Elder.MOTIONS:
				combined.look.merge({"hood":"","head":"","beard_length":"none"},true)
				combined.look.merge(outfit,true)
				combined.render(motion,0,h)
				var bare:=combined.pixels.get_data()
				combined.look.beard_length="long"
				combined.render(motion,0,h)
				var hidden:=Elder.Headwear.covers_face(combined.look)
				preserves=preserves and ((bare==combined.pixels.get_data())==hidden)
	check(preserves,"Open headwear exposes beard in every direction; closed headwear conceals it")
	elder_area.queue_free()
	await process_frame
	studio.elderly_model.look.merge({"hood":"hood_up","head":"","beard_length":"long"},true)
	studio.layer_selectors["elderly_head"].select_dye("hood_color",Color("70604c"))
	studio._process(0.)
	await capture("studio-elder-beard-cowl.png")
	print("Studio hair beard audit ",checks," checks, ",failures," failures")
	quit(failures)
