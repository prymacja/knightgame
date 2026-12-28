extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Male=preload("res://wardrobe.gd")
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,what:String)->void:
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Studio render: "+name)
func run()->void:
	var female:=Female.new()
	var male:=Male.new()
	male.look.merge({"tunic":true,"chest":"","head":"","right_arm":"","left_arm":"","beard":false},true)
	var comparison:=Image.create_empty(8*44,2*44,false,Image.FORMAT_RGBA8)
	comparison.fill(Color("282820"))
	var min_gap:=100
	var max_gap:=0
	var matching_ground:=true
	for heading in range(8):
		for clip in ["Idle","Walk"]:
			for frame in range(Female.MOTIONS[clip]):
				male.render(clip,frame,heading)
				female.render(clip,frame,heading)
				var male_top:=male.pixels.get_used_rect().position.y-Male.ANCHOR.y
				var female_box:=female.pixels.get_used_rect()
				var gap:=female_box.position.y-Female.ANCHOR.y-male_top
				min_gap=mini(min_gap,gap)
				max_gap=maxi(max_gap,gap)
				matching_ground=matching_ground and female_box.end.y>=Female.ANCHOR.y-1 and female_box.end.y<=Female.ANCHOR.y+4
		male.render("Idle",0,heading)
		female.render("Idle",0,heading)
		comparison.blit_rect_mask(male.pixels,male.pixels,Rect2i(Male.ANCHOR-Vector2i(22,39),Vector2i(44,44)),Vector2i(heading*44,0))
		comparison.blit_rect_mask(female.pixels,female.pixels,Rect2i(Female.ANCHOR-Vector2i(22,39),Vector2i(44,44)),Vector2i(heading*44,44))
	check(min_gap>=3 and max_gap<=7 and matching_ground,"All 96 standing/walking comparisons: female crown is %d–%d native pixels lower than unarmored male; ground pivot stays fixed"%[min_gap,max_gap])
	comparison.resize(comparison.get_width()*4,comparison.get_height()*4,Image.INTERPOLATE_NEAREST)
	check(comparison.save_png(OS.get_temp_dir().path_join("female-stature-comparison.png"))==OK,"Save native eight-heading male/female comparison")
	var valid:=true
	var atlas:=Image.create_empty(8*44,9*45,false,Image.FORMAT_RGBA8)
	var material_atlas:=atlas.duplicate()
	var all_walk:=true
	var all_pray:Dictionary={}
	for heading in range(8):
		var walk:Dictionary={}
		for i in range(9):
			var clip:="Walk" if i<8 else "Pray"
			female.render(clip,i if i<8 else 0,heading)
			var box:=female.pixels.get_used_rect()
			valid=valid and box.size.x<=30 and box.size.y<=40 and box.size.x>=7 and box.size.y>=14 and box.end.y<=Female.ANCHOR.y+7
			var linen_count:=0
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var c:=female.pixels.get_pixel(x,y)
					var m:=female.relief.get_pixel(x,y)
					valid=valid and (c.a==m.a) and (c.a==0. or c.a==1.)
					if Female.LINEN.has(c): linen_count+=1
			valid=valid and linen_count>=5
			var digest:=hash(female.pixels.get_data())
			if i==8: all_pray[digest]=true
			else: walk[digest]=true
			var area:=Rect2i(Female.ANCHOR-Vector2i(22,39),Vector2i(44,45))
			atlas.blit_rect(female.pixels,area,Vector2i(heading*44,i*45))
			material_atlas.blit_rect(female.relief,area,Vector2i(heading*44,i*45))
		all_walk=all_walk and walk.size()>=4
	check(valid,"All 72 native frames have valid size, white sleeve pigmentation, binary alpha and corresponding material pixels")
	check(all_walk and all_pray.size()==8,"Every facing has a substantially animated walk and all 8 prayer poses are distinct")
	var source:=atlas.duplicate() as Image
	source.resize(atlas.get_width()*3,atlas.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(source.save_png(OS.get_temp_dir().path_join("female-studio-atlas.png"))==OK,"Write real native rig frame sheet")
	check(material_atlas.save_png(OS.get_temp_dir().path_join("female-studio-material.png"))==OK,"Write matching native material sheet")
	female.render("Walk",2,1)
	var before:=female.pixels.duplicate() as Image
	female.look.cloth=Color("445667")
	female.render("Walk",2,1)
	var fixed_linen:=true
	var dye_changed:=false
	for x in range(144):
		for y in range(162):
			var c:=before.get_pixel(x,y)
			var next:=female.pixels.get_pixel(x,y)
			if Female.LINEN.has(c): fixed_linen=fixed_linen and c==next
			elif c.a>0. and c!=next: dye_changed=true
	check(fixed_linen and dye_changed,"Dye changes overdress only, white linen sleeves remain constant")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	var male_before:Dictionary=studio.model.look.duplicate()
	studio._set_body_type("female")
	studio.playing=false
	studio.heading=1
	studio.direction.select(studio.heading)
	studio.motion_picker.select(studio.motion_values.find("Walk"))
	studio.clock=2
	studio._process(0.)
	await capture("female-studio-walk.png")
	check(studio.active_preview_model()==studio.female_model and studio.motion_values==["Idle","Walk","Pray","Sit","SignCross","KneelingCross","Prostration","Fall"] and studio.female_clothes.visible and not studio.male_clothes.visible,"Studio female selector activates dress preview and restricts motion")
	studio.clip="Pray"
	studio.motion_picker.select(studio.motion_values.find("Pray"))
	studio.heading=0
	studio.direction.select(0)
	studio.clock=0
	studio._process(0.)
	await capture("female-studio-pray.png")
	studio._set_body_type("male")
	studio.direction.select(studio.heading)
	studio._process(0.)
	check(studio.active_preview_model()==studio.model and studio.model.look==male_before and studio.motion_values.size()>2,"Returning to male preserves original wardrobe and motions")
	await capture("female-studio-male-regression.png")
	print("Female studio audit failures ",failures)
	studio.queue_free()
	await process_frame
	quit(failures)
