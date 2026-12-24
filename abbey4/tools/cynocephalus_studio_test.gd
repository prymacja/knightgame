extends SceneTree

const Dog=preload("res://cynocephalus_art.gd")
const Male=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0

func _initialize()->void:run.call_deferred()
func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",description)

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual rendered "+name)

func select_pose(studio,heading:int,clip:String)->void:
	var motion_id:int=studio.motion_values.find(clip)
	studio.motion_picker.select(motion_id)
	studio.motion_picker.item_selected.emit(motion_id)
	studio.direction.select(heading)
	studio.direction.item_selected.emit(heading)
	studio._process(0.)

func coverage(art:Image,mat:Image)->bool:
	var bounds:=art.get_used_rect().merge(mat.get_used_rect())
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if art.get_pixel(x,y).a!=mat.get_pixel(x,y).a:return false
	return bounds.has_area()

func connected(img:Image)->bool:
	var bounds:=img.get_used_rect()
	var cells:Dictionary={}
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if img.get_pixel(x,y).a>.5:cells[Vector2i(x,y)]=true
	if cells.is_empty():return false
	var queue:Array=[cells.keys()[0]]
	var seen:Dictionary={queue[0]:true}
	for i in range(cells.size()):
		if i>=queue.size():break
		var p:Vector2i=queue[i]
		for dx in range(-1,2):
			for dy in range(-1,2):
				var q:=p+Vector2i(dx,dy)
				if cells.has(q) and not seen.has(q):
					seen[q]=true
					queue.append(q)
	return seen.size()==cells.size()

func run()->void:
	var native_ok:=true
	var poses:Dictionary={}
	var eye_ok:=true
	for heading in range(8):
		var a:=Image.create_empty(30,26,false,Image.FORMAT_RGBA8)
		var m:=a.duplicate() as Image
		Dog.paint(a,m,Vector2i(15,13),Vector2.ZERO,Vector2.from_angle(heading*TAU/8.))
		var bounds:=a.get_used_rect()
		poses[hash(a.get_data())]=true
		native_ok=native_ok and coverage(a,m) and connected(a) and bounds.size.y<=12 and bounds.size.x<=12
		var eyes:=0
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				var pixel:=a.get_pixel(x,y)
				if pixel.a>.5 and pixel.r>pixel.g*2.5 and pixel.r>pixel.b*2.5:
					eyes+=1
					var mat:=m.get_pixel(x,y)
					eye_ok=eye_ok and absf(mat.r-Dog.EYE_MAT.r)<=1./255. and absf(mat.g-Dog.EYE_MAT.g)<=1./255. and absf(mat.b-Dog.EYE_MAT.b)<=1./255.
		# All visible eyes retain the exact master-plate locations. Profile
		# and quarter views include a shaded eye texel, not extra red fur.
		eye_ok=eye_ok and eyes==[2,3,2,3,2,1,0,1][heading]
		if heading==2:
			# The eyes are each one native texel farther from the south-facing bridge.
			eye_ok=eye_ok and a.get_pixel(13,10).is_equal_approx(Dog.EYE) and a.get_pixel(17,10).is_equal_approx(Dog.EYE)
		elif heading in [0,4]:
			var near_x:=16 if heading==0 else 14
			eye_ok=eye_ok and a.get_pixel(15,11).is_equal_approx(Dog.EYE_NEAR) and a.get_pixel(near_x,11).is_equal_approx(Dog.EYE)
	check(native_ok and poses.size()==8,"All eight native dog heads are connected, bounded, material-registered and directionally distinct")
	check(eye_ok,"South eyes widen by one native texel each, both profile eyes read red, and back remains occluded")
	var male:=Male.new()
	male.look.cynocephalus=true
	male.look.head=""
	male.look.tunic=true
	male.look.chest=""
	male.look.right_arm=""
	male.look.left_arm=""
	var female:=Female.new()
	female.look.cynocephalus=true
	var elder:=Elder.new()
	elder.look.cynocephalus=true
	var atlas:=Image.create_empty(8*48,6*48,false,Image.FORMAT_RGBA8)
	var valid:=true
	for body in [male,female,elder]:
		var row:=0 if body==male else 2 if body==female else 4
		for heading in range(8):
			for clip in ["Idle","Walk"]:
				var frames:=4 if clip=="Idle" else 8
				for frame in frames:
					body.render(clip,frame,heading)
					valid=valid and coverage(body.pixels,body.relief)
					var eye_pixels:=0
					var used:Rect2i=body.pixels.get_used_rect()
					for y in range(used.position.y,used.end.y):
						for x in range(used.position.x,used.end.x):
							if body.pixels.get_pixel(x,y).is_equal_approx(Dog.EYE):eye_pixels+=1
					valid=valid and eye_pixels==[1,1,2,1,1,1,0,1][heading]
					if frame==0 or (clip=="Walk" and frame==4):
						var index:=row+int(clip=="Walk")
						atlas.blit_rect(body.pixels,Rect2i(Vector2i(body.ANCHOR)-Vector2i(24,43),Vector2i(48,48)),Vector2i(heading*48,index*48))
	check(valid,"All 288 stationary/walking assembled frames preserve red eye visibility and native pigment/material coverage")
	var a:=atlas.duplicate() as Image
	a.resize(a.get_width()*3,a.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(a.save_png(OS.get_temp_dir().path_join("cynocephalus-contact.png"))==OK,"Actual directional rig contact sheet")
	# Even malformed preview snapshots cannot layer a helmet, cowl, veil,
	# or hair over the anatomical hound head.
	var clear:=true
	for heading in range(8):
		male.look.head="";male.look.hood="";male.look.coif_layer=""
		male.render("Idle",1,heading)
		var before:=male.pixels.get_data()
		male.look.head="helmet";male.look.hood="hood_up";male.look.coif_layer="coif"
		male.render("Idle",1,heading)
		clear=clear and before==male.pixels.get_data() and not male.has_coif() and not male.has_hood_cape() and male.top_head()==""
		female.look.hood="";female.look.veil=false;female.look.hairstyle="shoulder"
		female.render("Idle",1,heading)
		before=female.pixels.get_data()
		female.look.hood="hood_up";female.look.veil=true;female.look.hairstyle="waist_braided"
		female.render("Idle",1,heading)
		clear=clear and before==female.pixels.get_data()
		elder.look.hairstyle="bald";elder.render("Idle",1,heading)
		before=elder.pixels.get_data()
		elder.look.hairstyle="waist_braided";elder.render("Idle",1,heading)
		clear=clear and before==elder.pixels.get_data()
	check(clear,"All headwear and human hair are ignored even with malformed doghead preview state")
	# Production Wardrobe also serves the armed knight in the detached
	# preview. Opposite hands must not make the head disappear or split
	# its material mask in poses that use different layer ordering.
	var armed_ok:=true
	var armed:=Male.new()
	armed.look.cynocephalus=true
	armed.look.head=""
	for mirrored in [false,true]:
		armed.look.right_arm="wooden_shield" if mirrored else "sword"
		armed.look.left_arm="sword" if mirrored else "wooden_shield"
		for heading in range(8):
			for clip in ["Guard","Pray","Sit","AtEase"]:
				armed.render(clip,0,heading)
				armed_ok=armed_ok and coverage(armed.pixels,armed.relief)
	check(armed_ok,"Both hand layouts in all eight headings retain paired pigment/material in guard and resting poses")
	# Actual Studio controls and detached Test rendering, with each body
	# retaining a separate ordinary Human/Cynocephalus choice.
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	for control in studio.find_children("*","Button",true,false):
		if control.text=="Pause":
			control.pressed.emit()
			break
	var human_before:Dictionary=studio.model.look.duplicate(true)
	var head=studio.layer_selectors["male_head"]
	head.select_layer("hood","hood_up")
	head.select_layer("coif_layer","coif")
	head.select_layer("cynocephalus",true)
	check(studio.model.look.cynocephalus and studio.model.look.head=="" and studio.model.look.hood=="" and studio.model.look.coif_layer=="","Selecting hound clears every incompatible headwear field")
	check(head.controls.head.helmet.disabled and head.controls.hood.cap.disabled and head.controls.coif_layer.coif.disabled,"Incompatible headwear controls become disabled")
	head.select_layer("head","helmet")
	check(studio.model.look.head=="","Programmatic layer selection also cannot sneak on headwear")
	check(studio.human_head_controls[studio.model].all(func(control):return control.disabled),"Human hair and beard selectors/dyes are disabled while the dog head is active")
	select_pose(studio,0,"Idle")
	await capture("cynocephalus-male-studio.png")
	select_pose(studio,2,"Idle")
	await capture("cynocephalus-male-front.png")
	head.open()
	await capture("cynocephalus-head-selector.png")
	head.popup.hide()
	head.select_layer("cynocephalus",false)
	check(not head.controls.head.helmet.disabled and not head.controls.hood.cap.disabled,"Human selection enables normal headwear")
	check(studio.human_head_controls[studio.model].all(func(control):return not control.disabled),"Normal hair and beard editing returns when Human is reselected")
	head.select_layer("head",human_before.head)
	studio.model.look=human_before.duplicate(true)
	studio._refresh_layer_selectors()
	studio._set_body_type("female")
	var fhead=studio.layer_selectors["female_head"]
	fhead.select_layer("veil",true)
	fhead.select_layer("hood","hood_up")
	fhead.select_layer("cynocephalus",true)
	check(studio.female_model.look.cynocephalus and not studio.female_model.look.veil and studio.female_model.look.hood=="" and fhead.controls.veil[true].disabled,"Female doghead clears and disables veil and cowl")
	select_pose(studio,1,"Idle")
	await capture("cynocephalus-female-studio.png")
	var area:=Area.new()
	area.configure_preview(studio.active_preview_model(),studio.body_type,{})
	root.add_child(area)
	await process_frame
	area.set_physics_process(false)
	area.advance_preview(.2,Vector2(1.,1.),false,false)
	area.queue_redraw()
	await capture("cynocephalus-female-test.png")
	check(area.preview_model!=studio.female_model and area.preview_model.look.cynocephalus and area.pose_clip=="Walk","Detached actual Test copies and walks with the dog head")
	area.queue_free()
	await process_frame
	studio._set_body_type("elderly")
	var ehead=studio.layer_selectors["elderly_head"]
	ehead.select_layer("cynocephalus",true)
	select_pose(studio,4,"Idle")
	await capture("cynocephalus-elder-studio.png")
	check(studio.elderly_model.look.cynocephalus and studio.model.look==human_before,"Body switches preserve independent assembled looks")
	studio.queue_free()
	await process_frame
	print("Cynocephalus Studio audit ",checks," checks, ",failures," failures")
	quit(failures)
