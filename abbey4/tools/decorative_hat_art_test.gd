extends SceneTree
# Original native hat art, dyes, directional geometry, actual modular
# male/female/Elder/Skeleton rigs, and normal existing action entry points.
const Art=preload("res://decorative_hat_art.gd")
const Cloth=preload("res://natural_cloth.gd")
const Male=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("decorative-hat-art")
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24:push_error(what)
func connected(ink:Image)->bool:
	var points:Dictionary={}
	var rect:=ink.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if ink.get_pixel(x,y).a>.99:points[Vector2i(x,y)]=true
	if points.is_empty():return false
	var queue:Array=[points.keys()[0]]
	points.erase(queue[0])
	while not queue.is_empty():
		var p:Vector2i=queue.pop_back()
		for y in range(-1,2):
			for x in range(-1,2):
				var q:=p+Vector2i(x,y)
				if points.has(q):queue.append(q);points.erase(q)
	return points.is_empty()
func paired(ink:Image,mat:Image,require_connected:=true)->bool:
	var rect:=ink.get_used_rect()
	if rect!=mat.get_used_rect() or rect.position.x<1 or rect.position.y<1 or rect.end.x>=ink.get_width() or rect.end.y>=ink.get_height():return false
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var a:=ink.get_pixel(x,y).a
			var b:=mat.get_pixel(x,y).a
			if a!=b or (a!=0. and a!=1.):return false
	return not require_connected or connected(ink)

func attaches_to_baseline(ink:Image,baseline:Image)->bool:
	# A deep rear-diagonal feminine bow already has two separate body
	# components. Require each hatted component to touch the original
	# unhat art, not just the same component count.
	var points:Dictionary={}
	var rect:=ink.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if ink.get_pixel(x,y).a>.99:points[Vector2i(x,y)]=true
	while not points.is_empty():
		var queue:Array=[points.keys()[0]]
		points.erase(queue[0])
		var attached:=false
		while not queue.is_empty():
			var p:Vector2i=queue.pop_back()
			attached=attached or baseline.get_pixelv(p).a>.99
			for y in range(-1,2):
				for x in range(-1,2):
					var q:=p+Vector2i(x,y)
					if points.has(q):queue.append(q);points.erase(q)
		if not attached:return false
	return true

func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	var icons:=Image.create_empty(8*36,Art.IDS.size()*36,false,Image.FORMAT_RGBA8)
	icons.fill(Color("38362b"))
	var samples:=Image.create_empty(8*29,Art.IDS.size()*23,false,Image.FORMAT_RGBA8)
	samples.fill(Color("38362b"))
	for id:String in Art.IDS:
		var variant:=Art.IDS.find(id)
		for heading in range(8):
			var fore:=Vector2.from_angle(heading*TAU/8.)
			var colors:Dictionary={}
			var silhouette:PackedByteArray=[]
			for hue in range(Cloth.SWATCHES.size()):
				var ink:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
				var mat:=ink.duplicate()
				Art.paint(ink,mat,Vector2i(16,16),Vector2.ZERO,fore,id,Color(Cloth.SWATCHES[hue]))
				# The front tip ends one native pixel below the solved anchor;
				# the rear brim meets the hair one pixel above it.
				var fitted:=id!="bycocket" or ink.get_used_rect().end.y==(16 if fore.y<-.85 else 17 if fore.y<-.01 else 18)
				check(paired(ink,mat) and fitted,"Connected and fitted native headwear/material %s/%d/%d"%[id,heading,hue])
				if hue==0:silhouette=mat.get_data()
				check(mat.get_data()==silhouette,"Dye retains exact native silhouette/material "+id)
				colors[hash(ink.get_data())]=true
				if hue==5:samples.blit_rect_mask(ink,ink,Rect2i(2,2,29,23),Vector2i(heading*29,variant*23))
			check(colors.size()==(8 if id in Art.DYEABLE else 1),"Correct fixed/dyeable hue pool "+id)
			var direct:=Image.create_empty(33,33,false,Image.FORMAT_RGBA8)
			var reflected:=direct.duplicate()
			var direct_mat:=direct.duplicate()
			var reflected_mat:=direct.duplicate()
			Art.paint(direct,direct_mat,Vector2i(16,16),Vector2.ZERO,fore,id,Art.DEFAULT_DYE)
			Art.paint(reflected,reflected_mat,Vector2i(16,16),Vector2.ZERO,Vector2(-fore.x,fore.y),id,Art.DEFAULT_DYE,true)
			reflected.flip_x();reflected_mat.flip_x()
			check(direct.get_data()==reflected.get_data() and direct_mat.get_data()==reflected_mat.get_data(),"Exact screen-space pigment/feather orientation under anatomical rig reflection")
		var unique:Dictionary={}
		for hue in range(Cloth.SWATCHES.size()):
			var icon:=Art.icon_image(id,Color(Cloth.SWATCHES[hue]))
			check(icon.get_size()==Vector2i(32,32) and connected(icon) and icon.get_used_rect().position.x>=1 and icon.get_used_rect().position.y>=1 and icon.get_used_rect().end.x<=31 and icon.get_used_rect().end.y<=31,"Separate connected native inventory icon "+id)
			unique[hash(icon.get_data())]=true
			icons.blit_rect_mask(icon,icon,Rect2i(0,0,32,32),Vector2i(hue*36+2,variant*36+2))
		check(unique.size()==(8 if id in Art.DYEABLE else 1),"Inventory icons resolve correct dye pool "+id)
	icons.resize(icons.get_width()*4,icons.get_height()*4,Image.INTERPOLATE_NEAREST)
	icons.save_png(out.path_join("icons.png"))
	samples.resize(samples.get_width()*4,samples.get_height()*4,Image.INTERPOLATE_NEAREST)
	samples.save_png(out.path_join("native-hats.png"))
	var sheet:=Image.create_empty(8*44,4*Art.IDS.size()*58,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("38362b"))
	for shape in range(4):
		var rig=Female.new() if shape==1 else Elder.new() if shape==2 else Male.new()
		var key:="headwear" if shape==1 else "head"
		if shape in [0,3]:
			rig.look.merge({"tunic":true,"chest":"","hair":true,"beard":false,"right_arm":"","left_arm":"","skeleton":shape==3},true)
		if shape==1:rig.look.hairstyle="waist_braided"
		if shape==2:rig.look.hairstyle="waist_braided"
		rig.look.hood="hood_down"
		for h in range(8):
			rig.look[key]=""
			rig.look.hood="hood_down"
			rig.render("Idle",0,h)
			var before:Image=rig.pixels.duplicate()
			for id:String in Art.IDS:
				rig.look[key]=id
				rig.look.hood="" if id=="golden_crown" else "hood_down"
				rig.look.decorative_hat_color=Color(Cloth.SWATCHES[5])
				var variants:=[["Idle",0],["Walk",3],["Sit",0]] if shape in [1,2] else [["Idle",0],["Walk",3],["Guard",1],["Across",7],["Sit",0]]
				for pose in variants:
					rig.render(pose[0],pose[1],h)
					check(paired(rig.pixels,rig.relief),"Actual assembled native rig %d %s %d %s"%[shape,id,h,pose[0]])
					if pose==["Idle",0]:
						check(rig.pixels.get_data()!=before.get_data(),"Hat appears on actual supported native rig")
						var anchor:Vector2i=rig.ANCHOR
						var cell:=Rect2i(anchor-Vector2i(22,52),Vector2i(44,58))
						sheet.blit_rect_mask(rig.pixels,rig.pixels,cell,Vector2i(h*44,(shape*Art.IDS.size()+Art.IDS.find(id))*58))
	# The real Wardrobe part cache reflects handedness, but the hat's
	# anatomical left feather and fixed screen-lit pigment must remain
	# registered at the solved head center in both actual sword hands.
	var mirror_rig:=Male.new()
	mirror_rig.look.merge({"tunic":true,"chest":"","hood":"","coif_layer":"","beard":false},true)
	for heading in range(8):
		var fore:=Vector2.from_angle(heading*TAU/8.)
		for id:String in Art.IDS:
			mirror_rig.look.head=id
			var stamp:=Image.create_empty(33,33,false,Image.FORMAT_RGBA8)
			var mat:=stamp.duplicate()
			Art.paint(stamp,mat,Vector2i(16,16),Vector2.ZERO,fore,id,Art.DEFAULT_DYE)
			for left in [false,true]:
				mirror_rig.look.right_arm="" if left else "sword"
				mirror_rig.look.left_arm="sword" if left else ""
				mirror_rig.render("Idle",0,heading)
				var center:=Male.ANCHOR+Vector2i(Vector2(mirror_rig.j.neck).round())
				if mirror_rig.mirror:center.x=mirror_rig.pixels.get_width()-1-center.x
				var match_plate:=true
				for y in range(stamp.get_used_rect().position.y,stamp.get_used_rect().end.y):
					for x in range(stamp.get_used_rect().position.x,stamp.get_used_rect().end.x):
						var p:=Vector2i(x,y)
						if stamp.get_pixelv(p).a<=0.:continue
						var at:=center+p-Vector2i(16,16)
						match_plate=match_plate and mirror_rig.pixels.get_pixelv(at)==stamp.get_pixelv(p) and mirror_rig.relief.get_pixelv(at)==mat.get_pixelv(p)
				check(match_plate,"Actual handed Wardrobe cache paints exact directional herb/feather/headwear plate")
	# Skeleton reanimation intentionally disassembles the outfit, but
	# every decorative fragment must have matching material, stay on
	# canvas and reassemble without losing the headpiece.
	var skeleton:=Male.new()
	skeleton.look.merge({"skeleton":true,"tunic":true,"chest":"","right_arm":"","left_arm":"","head":""},true)
	for heading in range(8):
		for id:String in Art.IDS:
			skeleton.look.head=id
			for f in [0,6,13]:
				skeleton.render("Reanimate",f,heading)
				check(paired(skeleton.pixels,skeleton.relief,false),"Skeleton decorative clothing fragment material and bounds")
	# Deep bow samples transformed upper-body geometry, including the
	# decorative crown, rather than leaving a detached hat above the head.
	for shape in [0,1]:
		var rig=Female.new() if shape==1 else Male.new()
		if shape==0:rig.look.merge({"tunic":true,"chest":"","right_arm":"","left_arm":"","beard":false},true)
		var key:="headwear" if shape==1 else "head"
		for heading in range(8):
			for f in [0,4,8,12,16]:
				rig.look[key]=""
				rig.render("Prostration",f,heading)
				var baseline:Image=rig.pixels.duplicate()
				for id:String in Art.IDS:
					rig.look[key]=id
					rig.render("Prostration",f,heading)
					check(paired(rig.pixels,rig.relief,false) and attaches_to_baseline(rig.pixels,baseline),"Decorative hat remains attached to the unhat pose and depth-registered through prostration %d/%d/%s/%d"%[shape,heading,id,f])
	# Canine has its distinct anatomy and no human headwear; retain its
	# original pixels even if an old detached look supplies a hat ID.
	var cyno:=Male.new()
	cyno.look.merge({"cynocephalus":true,"head":"","hood":"","coif_layer":""},true)
	for heading in range(8):
		cyno.look.head=""
		cyno.render("Idle",0,heading)
		var before:=cyno.pixels.get_data()
		for id:String in Art.IDS:
			cyno.look.head=id
			cyno.render("Idle",0,heading)
			check(cyno.pixels.get_data()==before,"Incompatible human hat never occludes canine anatomy")
	sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
	sheet.save_png(out.path_join("all-native-rigs.png"))
	print("Decorative hat art: ",checks," checks, ",failures," failures")
	quit(failures)
