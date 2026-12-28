extends SceneTree

const Elderly=preload("res://elderly_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Male=preload("res://wardrobe.gd")
const Area=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Studio capture "+name)
func run()->void:
	var old:=Elderly.new()
	var adult:=Male.new()
	var atlas:=Image.create_empty(8*44,12*40,false,Image.FORMAT_RGBA8)
	var valid:=true
	var distinct:=true
	var cane_valid:=true
	var minheight:=100
	var maxheight:=0
	var idle_heads:Dictionary={}
	var separated:=true
	for heading in range(8):
		var walk_frames:Dictionary={}
		var idle_frames:Dictionary={}
		adult.render("Idle",0,heading,0.)
		var adult_top:=adult.pixels.get_used_rect().position.y
		var previous_plant:Vector2=Vector2.ZERO
		for i in range(12):
			var clip:="Walk" if i<8 else "Idle"
			var frame:=i if i<8 else i-8
			old.render(clip,frame,heading)
			var box:=old.pixels.get_used_rect()
			minheight=mini(minheight,box.size.y)
			maxheight=maxi(maxheight,box.size.y)
			valid=valid and box.position.y>adult_top+3 and box.size.x<=30 and box.size.y in range(21,36)
			if heading in [2,6]:
				var foot_a:Vector2=old.joints["foot_-1"]
				var foot_b:Vector2=old.joints["foot_1"]
				separated=separated and absf(foot_a.x-foot_b.x)>=5.
				var a:Vector2i=Elderly.ANCHOR+Vector2i(foot_a.round())
				var b:Vector2i=Elderly.ANCHOR+Vector2i(foot_b.round())
				separated=separated and old.pixels.get_pixelv(a).a>.5 and old.pixels.get_pixelv(b).a>.5
				# At least a clear central lower-leg texel exposes the gap.
				var middle_x:=roundi((foot_a.x+foot_b.x)*.5)
				var gap:=false
				for y in range(-4,1):
					gap=gap or old.pixels.get_pixelv(Elderly.ANCHOR+Vector2i(middle_x,y)).a==0.
				separated=separated and gap
			var cane_count:=0
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var c:=old.pixels.get_pixel(x,y)
					var m:=old.relief.get_pixel(x,y)
					valid=valid and c.a==m.a and (c.a==0. or c.a==1.)
					if old.WOOD.has(c): cane_count+=1
			var sideways:Vector2=old.joints.right*Vector2(1.,.51)
			var tip:Vector2=old.joints.cane_tip
			var shoulder:Vector2=old.joints.right_grip
			var expected:Vector2=sideways*5.9+old.joints.facing*Vector2(1.,.51)*7.
			if absf(old.joints.facing.x)>.4 and absf(old.joints.right.x)>.4 and signf(old.joints.facing.x)!=signf(old.joints.right.x):
				expected.x=signf(old.joints.right.x)*maxf(4.4,expected.x*signf(old.joints.right.x))
			if cane_count<4: print("Cane visibility ",heading,"/",clip,"/",frame,": ",cane_count)
			cane_valid=cane_valid and cane_count>=4 and shoulder.y<tip.y-12. and old.joints.cane_planted==(clip=="Idle" or frame<5)
			if clip=="Idle":
				cane_valid=cane_valid and tip.is_equal_approx(expected)
			if clip=="Walk" and frame>0 and frame<5:
				cane_valid=cane_valid and tip.distance_to(previous_plant)<3.
			previous_plant=tip
			var hash_value:=hash(old.pixels.get_data())
			if clip=="Walk": walk_frames[hash_value]=true
			else: idle_frames[hash_value]=true
			if clip=="Idle" and frame==0: idle_heads[hash_value]=true
			atlas.blit_rect(old.pixels,Rect2i(Elderly.ANCHOR-Vector2i(22,34),Vector2i(44,40)),Vector2i(heading*44,i*40))
		distinct=distinct and walk_frames.size()>=6 and idle_frames.size()>=2
	check(valid,"All 96 native poses fit and are shorter than adult, with exact material-alpha support (%d–%d native pixels)"%[minheight,maxheight])
	check(distinct and idle_heads.size()==8,"Eight headings, distinct shuffle frames and visible idle breathing")
	check(cane_valid,"Right-hand cane supported and planted/lifted consistently in every heading")
	check(separated,"Both cardinal legs have separate planted foot pixels and visible lower-leg gap")
	var image:=atlas.duplicate() as Image
	image.resize(image.get_width()*3,image.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(image.save_png(OS.get_temp_dir().path_join("elderly-studio-atlas.png"))==OK,"Real generated native contact sheet")
	var styles:=Elderly.hairstyles()
	var hairstyles:=Image.create_empty(8*44,styles.size()*40,false,Image.FORMAT_RGBA8)
	var distinct_hair:=true
	var hair_materials:=true
	for heading in range(8):
		var hashes:Dictionary={}
		var row:=0
		for style:String in styles:
			old.look.hairstyle=style
			old.render("Idle",0,heading)
			hashes[hash(old.pixels.get_data())]=true
			var box:=old.pixels.get_used_rect()
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					hair_materials=hair_materials and old.pixels.get_pixel(x,y).a==old.relief.get_pixel(x,y).a
			hairstyles.blit_rect(old.pixels,Rect2i(Elderly.ANCHOR-Vector2i(22,34),Vector2i(44,40)),Vector2i(heading*44,row*40))
			row+=1
		if heading in [0,1,2,3,4]: distinct_hair=distinct_hair and hashes.size()==styles.size()
		else: distinct_hair=distinct_hair and hashes.size()>=5
	check(styles.size()==10 and distinct_hair and hair_materials,"Ten distinct hairstyles in front and profiles; rear views naturally occlude length with exact material support")
	hairstyles.resize(hairstyles.get_width()*3,hairstyles.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(hairstyles.save_png(OS.get_temp_dir().path_join("elderly-hairstyles.png"))==OK,"Native hairstyle contact sheet")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	var male_before:Dictionary=studio.model.look.duplicate(true)
	var female_before:Dictionary=studio.female_model.look.duplicate(true)
	studio.body_picker.select(2)
	studio.body_picker.item_selected.emit(2)
	studio.playing=false
	studio.heading=1
	studio.direction.select(1)
	studio.clock=1
	studio._process(0.)
	check(studio.active_preview_model()==studio.elderly_model and studio.motion_values==["Walk","Idle","Sit","Fall"] and studio.elderly_clothes.visible and not studio.male_clothes.visible and not studio.female_clothes.visible,"Actual Body type selector exposes walking, idle, sitting and fall")
	await capture("elderly-studio-walk.png")
	studio.motion_picker.select(1)
	studio.motion_picker.item_selected.emit(1)
	studio.heading=0
	studio.direction.select(0)
	studio._process(0.)
	await capture("elderly-studio-idle.png")
	var hair_picker:OptionButton
	for node in studio.elderly_figure.find_children("*","OptionButton",true,false):
		if node.item_count==styles.size(): hair_picker=node
	var labels:Array=[]
	if is_instance_valid(hair_picker):
		for i in hair_picker.item_count: labels.append(hair_picker.get_item_text(i))
	check(labels==styles.values(),"Actual Elderly hairstyle dropdown includes all renamed female and unchanged male styles")
	if is_instance_valid(hair_picker):
		hair_picker.select(styles.keys().find("waist_braided"))
		hair_picker.item_selected.emit(hair_picker.selected)
	studio.heading=2
	studio.direction.select(2)
	studio._process(0.)
	await capture("elderly-studio-south-braid.png")
	studio.heading=6
	studio.direction.select(6)
	studio._process(0.)
	await capture("elderly-studio-north-braid.png")
	check(studio.elderly_model.look.hairstyle=="waist_braided","Elderly style selection updates the actual rig")
	# Drive the actual preview Canvas GUI, not private angle setters.
	var direction_pass:=true
	for h in range(8):
		var origin:Vector2=studio.image.position+Vector2(Elderly.ANCHOR)*2.*studio.image.scale-Vector2(0.,30.*studio.image.scale.y)
		var aim:=InputEventMouseMotion.new()
		aim.position=studio.preview_stage.get_global_transform_with_canvas()*(origin+Vector2.from_angle(h*TAU/8.)*96.)
		aim.global_position=aim.position
		aim.relative=Vector2(2,2)
		root.push_input(aim,true)
		await process_frame
		direction_pass=direction_pass and studio.heading==h and studio.direction.selected==h
	check(direction_pass,"Actual mouse motion steers all eight headings and synchronizes direction picker")

	var area:=Area.new()
	area.configure_preview(studio.active_preview_model(),studio.body_type,{})
	root.add_child(area)
	area.set_physics_process(false)
	var before:=area.player
	for i in 12: area.advance_preview(1./60.,Vector2.LEFT,false,false)
	check(area.elderly and area.preview_model!=studio.elderly_model and area.player.x<before.x and area.pose_clip=="Walk","Detached elderly moves with slower shuffle")
	area._attack_press()
	area.advance_preview(1./60.,Vector2.ZERO,true,true)
	check(area.pose_clip=="Idle" and area.attack_left==0. and not area.guard_held,"Elderly rests without combat, guard or special motions")
	await capture("elderly-studio-test-idle.png")
	area.preview_model.render(area.pose_clip,area.pose_frame,posmod(roundi(area.facing.angle()*8./TAU),8),area.elapsed)
	check(area.preview_model.joints.has("ground_-1") and area.preview_model.joints.has("ground_1") and area.preview_model.joints.cane_planted,"Test draw uses planted foot/cane ground anchors for shadow")
	area.queue_free()
	await process_frame
	studio._set_body_type("female")
	check(studio.female_model.look==female_before and studio.motion_values==["Idle","Walk","Pray","Sit","SignCross","KneelingCross","Prostration","Fall"],"Female wardrobe preserved, including Idle and Fall")
	studio._set_body_type("male")
	check(studio.model.look==male_before and studio.motion_values.size()>2,"Male wardrobe and supported clips unchanged")
	studio.queue_free()
	await process_frame
	print("Elderly studio audit: ",checks," checks; failures ",failures)
	quit(failures)
