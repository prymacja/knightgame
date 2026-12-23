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
	var image:=atlas.duplicate() as Image
	image.resize(image.get_width()*3,image.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(image.save_png(OS.get_temp_dir().path_join("elderly-studio-atlas.png"))==OK,"Real generated native contact sheet")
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
	check(studio.active_preview_model()==studio.elderly_model and studio.motion_values==["Walk","Idle"] and studio.elderly_clothes.visible and not studio.male_clothes.visible and not studio.female_clothes.visible,"Actual Body type selector exposes only walking/idle")
	await capture("elderly-studio-walk.png")
	studio.motion_picker.select(1)
	studio.motion_picker.item_selected.emit(1)
	studio.heading=0
	studio.direction.select(0)
	studio._process(0.)
	await capture("elderly-studio-idle.png")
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
	area.queue_free()
	await process_frame
	studio._set_body_type("female")
	check(studio.female_model.look==female_before and studio.motion_values==["Walk","Pray"],"Female wardrobe and supported clips unchanged")
	studio._set_body_type("male")
	check(studio.model.look==male_before and studio.motion_values.size()>2,"Male wardrobe and supported clips unchanged")
	studio.queue_free()
	await process_frame
	print("Elderly studio audit: ",checks," checks; failures ",failures)
	quit(failures)
