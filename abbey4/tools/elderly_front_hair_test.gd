extends SceneTree
const E=preload("res://elderly_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
var checks:=0
var fails:=0
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: fails+=1
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var e:=E.new()
	var sheet:=Image.create_empty(8*44,10*40,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("252626"))
	var gait:=Image.create_empty(8*44,8*40,false,Image.FORMAT_RGBA8)
	gait.fill(Color("252626"))
	var crop:=Rect2i(E.ANCHOR-Vector2i(22,34),Vector2i(44,40))
	var rig_ok:=true
	var min_arm:=100.
	var max_arm:=0.
	var grip_contact:=true
	for style in E.hairstyles().keys():
		var idx:int=E.hairstyles().keys().find(style)
		e.look.hair_color=Color(Hair.GREY)
		e.look.hairstyle=style
		for h in range(8):
			e.render("Idle",0,h)
			sheet.blit_rect_mask(e.pixels,e.pixels,crop,Vector2i(h*44,idx*40))
	e.look.hairstyle="waist_braided"
	for h in range(8):
		for f in range(8):
			e.render("Walk",f,h)
			gait.blit_rect_mask(e.pixels,e.pixels,crop,Vector2i(h*44,f*40))
			var a:Vector2=e.joints.right_shoulder
			var b:Vector2=e.joints.right_elbow
			var c:Vector2=e.joints.right_grip
			var axis:=c-a
			var upper:=b.distance_to(a)
			var lower:=b.distance_to(c)
			min_arm=minf(min_arm,minf(upper,lower))
			max_arm=maxf(max_arm,maxf(upper,lower))
			var bend_ok:bool=(b-a).dot(axis)>0. and (c-b).dot(axis)>0. and b.y>a.y and c.y>=b.y and upper/lower>.6 and upper/lower<1.6
			if not bend_ok: print("Bend ",h,"/",f," ",a," ",b," ",c," ratio ",upper/lower)
			rig_ok=rig_ok and bend_ok
			var pt:=E.ANCHOR+Vector2i(c.round())
			var m:Color=e.relief.get_pixelv(pt)
			# Near hands occupy grip; far hands may be naturally occluded.
			if e.joints.right.y>=0.:
				grip_contact=grip_contact and m.a>.99 and absf(m.r-E.FLESH.r)<.006 and absf(m.g-E.FLESH.g)<.006
	check(rig_ok,"All eight headings and eight gait frames have coherent right elbow/forearm bend (%.2f to %.2f texels)"%[min_arm,max_arm])
	check(grip_contact,"Right hand remains visibly wrapped around the cane grip in near-side headings")
	for pair in [[sheet,"elderly-front-hair-native.png"],[gait,"elderly-cane-gait-native.png"]]:
		var im:Image=pair[0]
		im.resize(im.get_width()*4,im.get_height()*4,Image.INTERPOLATE_NEAREST)
		check(im.save_png(OS.get_temp_dir().path_join(pair[1]))==OK,"Actual native renderer sheet "+pair[1])
	print("Elderly front hair native audit: ",checks," checks; ",fails," failures")
	quit(fails)
