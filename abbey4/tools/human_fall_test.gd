extends SceneTree
# Native eight-heading mortality poses, actual body/wardrobe composition and
# matched materials. A stored appearance must remain identical after death.
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Iron=preload("res://iron_rig.gd")
const Leper=preload("res://leper_art.gd")
const Studio=preload("res://sprite_studio.gd")
const Motion=preload("res://human_fall_motion.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",msg)
func _initialize()->void:
	call_deferred("run")
func paired(a:Image,b:Image)->bool:
	var rect:=a.get_used_rect().merge(b.get_used_rect())
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if (a.get_pixel(x,y).a>0.)!=(b.get_pixel(x,y).a>0.):return false
	return true

func connected(ink:Image)->bool:
	var rect:=ink.get_used_rect()
	var remaining:Dictionary={}
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var p:=Vector2i(x,y)
			if ink.get_pixelv(p).a>0.:remaining[p]=true
	if remaining.is_empty():return false
	var queue:Array=[remaining.keys()[0]]
	remaining.erase(queue[0])
	while not queue.is_empty():
		var p:Vector2i=queue.pop_back()
		for dx in [-1,0,1]:
			for dy in [-1,0,1]:
				var q:=p+Vector2i(dx,dy)
				if remaining.has(q):
					queue.append(q)
					remaining.erase(q)
	return remaining.is_empty()

func run()->void:
	check(Iron.fall_frame(0.)==0 and Iron.fall_frame(Iron.FALL_DURATION)==15 and Iron.fall_frame(30.)==15,"One-shot fall holds final frame")
	var prev:=-1
	for tick in range(150):
		var f:=Iron.fall_frame(float(tick)/60.)
		check(f>=prev,"Monotonic real-time death clock")
		prev=f
	check(Motion.FRAMES==16 and Motion.BEATS.size()==16 and Motion.age_for_frame(15.)==Motion.DURATION,"Separate 16-cell modular timeline")
	var profiles:=["male","female","elderly","cynocephalus","angel"]
	var signatures_by_profile:Dictionary={}
	for profile:String in profiles:
		var physical6:=Motion.pose(6,profile)
		var physical7:=Motion.pose(7,profile)
		check(physical6.legs==physical7.legs or physical6.legs[1].ankle==physical7.legs[1].ankle,"Cough retains grounded feet "+profile)
		check(physical6.head.distance_to(physical7.head)>1.,"Independent head thrust and recoil "+profile)
		check(Motion.pose(4,profile).hip.z<Motion.pose(0,profile).hip.z-4.,"Actual pelvis descends to knees "+profile)
		check(Motion.pose(15,profile).head.z<5. and Motion.pose(15,profile).hip.z<4.,"Head and hips settle in ground space "+profile)
		signatures_by_profile[hash(physical6)]=true
		for heading:int in range(8):
			var particles:=Motion.blood_particles(.97,heading,profile)
			check(particles.size()>=12 and particles==Motion.blood_particles(.97,heading,profile),"Deterministic native mouth jet "+profile+str(heading))
			var bounded:=true
			for drop:Dictionary in particles:bounded=bounded and Vector2(drop.at).length()<60. and int(drop.size) in [1,2]
			check(bounded and Motion.blood_particles(.1,heading,profile).is_empty() and Motion.blood_particles(2.4,heading,profile).is_empty(),"Finite local mouth fluid "+profile+str(heading))
	check(signatures_by_profile.size()==profiles.size(),"Distinct body-specific physical performances")
	check(Motion.blood_particles(.97,0,"skeleton").is_empty() and Motion.blood_particles(.97,0,"penitent").is_empty(),"Never blood effect dry skeletons/demons")
	var names:=["Human tunic","Human full armour","Human cloak","Cynocephalus","Angel","Female","Female nun","Elder","Bishop"]
	var models:Array=[]
	for i in names.size():
		if i<5:
			var r:=Rig.new()
			r.look.merge({"head":"","chest":"","tunic":true,"right_arm":"sword","left_arm":"shield","cloth":Color("974941"),"cape":"","surcoat":false},true)
			if i==1:r.look.merge({"chest":"chestplate","head":"helmet","surcoat":true},true)
			if i==2:r.look.merge({"head":"nasal","cape":"cloak_up"},true)
			if i==3:r.look.cynocephalus=true
			if i==4:r.look.merge({"angel":true,"tunic":false,"hair_color":Color("d4c8ae")},true)
			models.append(r)
		elif i<7:
			var r:=Female.new()
			if i==6:r.look.merge({"garment":"nun_habit_white","veil":true},true)
			models.append(r)
		else:
			var r:=Elder.new()
			if i==8:r.look.merge({"garment":"bishop_vestments","head":"mitre","staff":"crozier","beard_length":"long"},true)
			models.append(r)
	for i in models.size():
		var model=models[i]
		var contact:=Image.create_empty(16*96,8*86,false,Image.FORMAT_RGBA8)
		contact.fill(Color("484338"))
		for h in range(8):
			var first:=Rect2i()
			var signatures:Dictionary={}
			# The final pose is held. When switching back to Idle, gear is
			# drawn from the original outfit without resetting appearance.
			model.render("Idle",0,h)
			var original:PackedByteArray=model.pixels.get_data()
			var old_look:Dictionary=model.look.duplicate(true)
			for f in range(16):
				model.render("Fall",f,h)
				var rect:Rect2i=model.pixels.get_used_rect()
				if f==0:first=rect
				signatures[hash(model.pixels.get_data())]=true
				check(rect.has_area() and paired(model.pixels,model.relief) and connected(model.pixels),"Paired connected native death %s/%d/%d"%[names[i],h,f])
				if f==15 and i!=4:
					check(rect.position.y>first.position.y+7,"Fully lowered corpse %s/%d, %s -> %s"%[names[i],h,first,rect])
				contact.blend_rect(model.pixels,Rect2i(Iron.ANCHOR-Vector2i(48,58),Vector2i(96,86)),Vector2i(f*96,h*86))
			check(signatures.size()>=13,"Recoil, kneeling spasm and collapse are distinct")
			model.render("Idle",0,h)
			check(model.pixels.get_data()==original and model.look==old_look,"Fall doesn't alter outfit or ordinary pose")
		contact.save_png(OS.get_temp_dir().path_join("human-fall-%d.png"%i))
	# Separate leper art retains the precise missing-limb side and the
	# crawler mobility family. Every native frame is losslessly imported.
	var leper:=Leper.new()
	for variant:int in range(9):
		for side:int in ([-1,1] if variant<6 else [1]):
			leper.look={"variant":variant,"missing_side":side}
			for h:int in range(8):
				var signatures:Dictionary={}
				var origin:=Leper.ANCHOR-Leper.FALL_PIVOT
				leper.render("Idle",0,h)
				var ordinary:=leper.pixels.get_data()
				for f:int in range(16):
					leper.render("Fall",f,h)
					var box:=leper.pixels.get_used_rect()
					check(Rect2i(origin+Vector2i.ONE,Leper.FALL_CELL-Vector2i.ONE*2).encloses(box) and paired(leper.pixels,leper.relief) and connected(leper.pixels),"Leper death %d/%d/%d/%d"%( [variant,side,h,f]))
					signatures[hash(leper.pixels.get_data())]=true
				check(signatures.size()>=13,"Distinct leper collapse per anatomy and direction")
				leper.render("Idle",0,h)
				check(leper.pixels.get_data()==ordinary,"Leper original idle untouched")
	# Check the actual Sprite Studio selector and post-material preview
	# at its ordinary canvas scale, with no synthetic replacement asset.
	if DisplayServer.get_name()!="headless":
		root.size=Vector2i(1280,720)
		var studio:=Studio.new()
		root.add_child(studio)
		await process_frame
		studio.turning=false
		studio.playing=false
		for type:String in ["male","female","elderly","cynocephalus","angel","leper"]:
			studio._set_body_type(type)
			check(studio.motion_values.has("Fall"),"Actual Sprite Studio Fall option "+type)
			var index:int=studio.motion_values.find("Fall")
			studio.motion_picker.select(index)
			studio.motion_picker.item_selected.emit(index)
			studio.heading=1
			studio.direction.select(1)
			for pose:int in [4,7,10,15]:
				studio.clock=float(pose)
				studio._process(0.)
				await process_frame
				await RenderingServer.frame_post_draw
				check(studio.active_preview_model().pixels.get_used_rect().has_area(),"Actual Sprite Studio rendered "+type)
				check(studio.scrub.max_value==15.,"Every corporeal humanoid exposes all sixteen frames")
				if pose==7:check(studio.death_blood_display!=null and studio.death_blood_display.visible and studio.death_blood_pixels.get_used_rect().has_area(),"Actual Studio separate mouth blood "+type)
				if pose==15:check(not studio.death_blood_display.visible,"Blood jet clears at final corpse "+type)
				check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("human-fall-studio-%s-%d.png"%[type,pose]))==OK,"Actual renderer screenshot "+type)
		studio.queue_free()
	print("Human fall: ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
