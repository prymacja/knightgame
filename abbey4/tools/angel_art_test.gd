extends SceneTree

const Art=preload("res://angel_art.gd")
const Rig=preload("res://wardrobe.gd")
# Isolate body height from the intentionally taller wing tips and halo.
class BodyOnly extends "res://wardrobe.gd":
	func draw_angel_wings(_front:bool)->void:pass
	func draw_angel_halo(_front:bool)->void:pass

var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("angel-native-art")
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24:push_error(what)
func paired(ink:Image,mat:Image)->bool:
	var rect:=ink.get_used_rect()
	if rect!=mat.get_used_rect() or rect.position.x<1 or rect.position.y<1 or rect.end.x>=ink.get_width() or rect.end.y>=ink.get_height():return false
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if ink.get_pixel(x,y).a!=mat.get_pixel(x,y).a:return false
	return true

func connected(img:Image)->bool:
	var points:Dictionary={}
	var bounds:=img.get_used_rect()
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if img.get_pixel(x,y).a>.99:points[Vector2i(x,y)]=true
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

func blank()->Image:return Image.create_empty(144,162,false,Image.FORMAT_RGBA8)

func body_height()->void:
	var human:=BodyOnly.new()
	human.look.merge({"head":"","chest":"","tunic":false,"hair":true,"very_long_hair":true,"beard":false,"right_arm":"","left_arm":"","hair_color":Color(Art.HAIR_SWATCHES[0])},true)
	var angel:=BodyOnly.new()
	angel.look=human.look.duplicate(true);angel.look.angel=true
	var dog:=BodyOnly.new()
	dog.look=human.look.duplicate(true);dog.look.cynocephalus=true
	var hsheet:=Image.create_empty(8*36,3*54,false,Image.FORMAT_RGBA8)
	hsheet.fill(Color("38362b"))
	for direction in range(8):
		for c:String in ["Idle","Walk"]:
			for frame in range(Rig.CLIPS[c]):
				human.render(c,frame,direction);angel.render(c,frame,direction);dog.render(c,frame,direction)
				var h:=human.pixels.get_used_rect()
				var a:=angel.pixels.get_used_rect()
				var d:=dog.pixels.get_used_rect()
				check(h.position.y-a.position.y==5 and a.end.y==h.end.y and a.position.y==d.position.y and d.end.y==h.end.y,"Exactly +5 body pixels, matches Cynocephalus, planted feet unchanged %d/%s/%d"%[direction,c,frame])
				check(is_equal_approx(angel.j.neck.y,human.j.neck.y-5.) and is_equal_approx(angel.j.hip.y,human.j.hip.y-5.),"Solved limbs lifted without sprite rescaling")
				if frame==0 and c=="Idle":
					for i in [0,1,2]:
						var rig=human if i==0 else angel if i==1 else dog
						hsheet.blit_rect_mask(rig.pixels,rig.pixels,Rect2i(Rig.ANCHOR-Vector2i(18,48),Vector2i(36,54)),Vector2i(direction*36,i*54))
	hsheet.resize(hsheet.get_width()*4,hsheet.get_height()*4,Image.INTERPOLATE_NEAREST)
	hsheet.save_png(out.path_join("body-height.png"))

func white_robe()->void:
	var r:=BodyOnly.new()
	r.look.merge({"angel":true,"tunic":false,"garment":"","head":"","chest":"","right_arm":"","left_arm":"","beard":false},true)
	var robe:=preload("res://angel_robe_art.gd")
	var ramp:Dictionary={}
	for tone:Color in robe.RAMP:ramp[tone.to_html()]=true
	var preview:=Image.create_empty(8*36,3*54,false,Image.FORMAT_RGBA8)
	preview.fill(Color("38362b"))
	for direction in range(8):
		for pose:Array in [["Idle",0],["Walk",2],["Guard",3],["Jab",6],["Jump",0],["Pray",0],["Prostration",8],["Fall",7]]:
			r.look.tunic=false
			r.render(pose[0],pose[1],direction)
			var plain:Image=r.pixels.duplicate()
			check(paired(plain,r.relief),"White robe pigment and relief align "+str([direction,pose]))
			var pixels:=0
			for y in range(Rig.ANCHOR.y-15,Rig.ANCHOR.y-2):
				for x in range(Rig.ANCHOR.x-8,Rig.ANCHOR.x+9):
					if ramp.has(plain.get_pixel(x,y).to_html()):pixels+=1
			if pose[0] in ["Idle","Walk","Guard"]:
				check(pixels>=40,"Long fixed-white linen covers lower legs "+str([direction,pose]))
			r.look.tunic=true;r.look.cloth=Color("90342e")
			r.render(pose[0],pose[1],direction)
			var visible:=0
			for y in range(Rig.ANCHOR.y-15,Rig.ANCHOR.y-2):
				for x in range(Rig.ANCHOR.x-8,Rig.ANCHOR.x+9):
					if ramp.has(plain.get_pixel(x,y).to_html()) and plain.get_pixel(x,y)==r.pixels.get_pixel(x,y):visible+=1
			if pose[0] in ["Idle","Walk","Guard"]:
				check(visible>=30,"Dyed tunic retains original white lower skirt "+str([direction,pose]))
			check(paired(r.pixels,r.relief) and r.pixels.get_data()!=plain.get_data(),"Dyed overlay remains paired and visibly distinct "+str([direction,pose]))
			if pose[0]=="Idle":
				var box:=Rect2i(Rig.ANCHOR-Vector2i(18,48),Vector2i(36,54))
				preview.blit_rect_mask(plain,plain,box,Vector2i(direction*36,0))
				preview.blit_rect_mask(r.pixels,r.pixels,box,Vector2i(direction*36,54))
			if pose[0]=="Walk":
				preview.blit_rect_mask(r.pixels,r.pixels,Rect2i(Rig.ANCHOR-Vector2i(18,48),Vector2i(36,54)),Vector2i(direction*36,108))
	preview.resize(preview.get_width()*4,preview.get_height()*4,Image.INTERPOLATE_NEAREST)
	preview.save_png(out.path_join("white-robe-turnaround.png"))

func native_wings()->void:
	var phase_frames:Array=[Vector2.ZERO,Vector2(1.,0.)]
	var folded_hash:=HashingContext.new()
	folded_hash.start(HashingContext.HASH_SHA256)
	for clip:String in Art.CLIPS:
		for frame in range(Art.CLIPS[clip]):
			var phase:=Art.motion(clip,frame)
			if not phase_frames.has(phase):phase_frames.append(phase)
	for heading in range(8):
		var fore:=Vector2.from_angle(heading*TAU/8.)
		var opened:=blank()
		var opened_mat:=opened.duplicate()
		for side in [-1,1]:
			for shoulder_y in [-32.,-30.,-24.,-16.]:
				var original_fold:=blank();var original_mat:=blank()
				Art.paint_wing(original_fold,original_mat,Rig.ANCHOR,Vector2(0,shoulder_y),fore,side,Vector2.ZERO)
				folded_hash.update(original_fold.get_data());folded_hash.update(original_mat.get_data())
			var folded:=blank()
			var finish:=folded.duplicate()
			Art.paint_wing(folded,finish,Rig.ANCHOR,Vector2(0,-32),fore,side,Vector2.ZERO)
			check(folded.get_used_rect().end.y in range(Rig.ANCHOR.y-5,Rig.ANCHOR.y-1),"Folded outer primary rests immediately above actual ground line")
			Art.paint_wing(opened,opened_mat,Rig.ANCHOR,Vector2(0,-32),fore,side,Vector2(1.,0.))
			for phase:Vector2 in phase_frames:
				var ink:=blank()
				var mat:=ink.duplicate()
				Art.paint_wing(ink,mat,Rig.ANCHOR,Vector2(0,-32),fore,side,phase)
				check(paired(ink,mat) and connected(ink),"Each projected feathered wing remains connected, native, registered and unclipped %d %d %s %s"%[heading,side,phase,ink.get_used_rect()])
				# Comparison against a larger destination proves there is no
				# hidden footprint cut off at the normal Wardrobe boundaries.
				var oversize:=Image.create_empty(224,242,false,Image.FORMAT_RGBA8)
				var oversize_mat:=oversize.duplicate()
				Art.paint_wing(oversize,oversize_mat,Rig.ANCHOR+Vector2i(40,40),Vector2(0,-32),fore,side,phase)
				var expected:=ink.get_used_rect();expected.position+=Vector2i(40,40)
				check(oversize.get_used_rect()==expected and oversize_mat.get_used_rect()==expected and oversize.get_region(Rect2i(40,40,144,162)).get_data()==ink.get_data(),"All extended geometry fits the unchanged Wardrobe canvas")
				# Handed rig reflection reproduces the same screen pigment
				# about the exact center of the canonical anchor.
				var a:=Image.create_empty(145,163,false,Image.FORMAT_RGBA8)
				var b:=a.duplicate()
				Art.paint_wing(a,b,Vector2i(72,90),Vector2(0,-32),fore,side,phase)
				var m:=Image.create_empty(145,163,false,Image.FORMAT_RGBA8)
				var mm:=m.duplicate()
				Art.paint_wing(m,mm,Vector2i(72,90),Vector2(0,-32),Vector2(-fore.x,fore.y),-side,phase,true)
				m.flip_x();mm.flip_x()
				check(a.get_data()==m.get_data() and b.get_data()==mm.get_data(),"Reflected wing retains anatomical direction and screen lighting")
		if heading in [2,6]:
			check(opened.get_used_rect().size.x in range(98,103),"Held-open frontal/rear wings have the refined 100-native-texel span")
			# Both wing wrists crest high, and the outer primaries hang
			# distinctly lower, making an actual enclosing arc at native scale.
			var crescent:=true
			for side in [-1,1]:
				var crest_y:=opened.get_height();var distal_y:=opened.get_height()
				for y in opened.get_height():
					if opened.get_pixel(Rig.ANCHOR.x+24*side,y).a>.99:crest_y=mini(crest_y,y)
					if opened.get_pixel(Rig.ANCHOR.x+47*side,y).a>.99:distal_y=mini(distal_y,y)
				crescent=crescent and crest_y<opened.get_height() and distal_y<opened.get_height() and distal_y-crest_y>=18
			check(crescent,"Held wings arch upward then descend around both sides, rather than a flat spread")
			check(opened.get_used_rect().position.y==(32 if heading==2 else 29),"Upper crest retains its approved exact frontal/rear height")
			var fuller:=true
			var distinct_tips:=true
			for side in [-1,1]:
				var fringe:Array[int]=[]
				for offset in range(10,48):
					var top:=opened.get_height();var bottom:=-1
					for y in opened.get_height():
						if opened.get_pixel(Rig.ANCHOR.x+offset*side,y).a>.99:top=mini(top,y);bottom=maxi(bottom,y)
					if offset==25:fuller=fuller and bottom-top+1>=40
					fringe.append(bottom)
				var teeth:=0
				for i in range(1,fringe.size()-1):
					if fringe[i]>=fringe[i-1]+1 and fringe[i]>=fringe[i+1]+1:teeth+=1
				distinct_tips=distinct_tips and teeth>=4
			check(fuller,"The central remiges fill the lower wing without raising the wrist")
			check(distinct_tips,"Frontal and rear lower fringes have individually visible pointed remiges")
		elif heading in [0,4]:
			var bounds:=opened.get_used_rect()
			check(bounds.size.x>=12,"True profile shows actual backward/forward crescent depth, not a single line")
			check((bounds.end.x-Rig.ANCHOR.x if heading==0 else Rig.ANCHOR.x-bounds.position.x)>=20,"Profile projection shows the outer flight feathers actually curving forward")

	check(Art.motion("WingSpread",0)==Vector2.ZERO and Art.motion("WingSpread",11)==Vector2(1.,0.) and Art.motion("WingFold",0)==Vector2(1.,0.) and Art.motion("WingFold",11)==Vector2.ZERO and Art.motion("WingFlap",0)==Vector2(1.,0.) and Art.motion("WingFlap",15)==Vector2(1.,0.),"Fold/spread and flap endpoints match exact open/folded holds")
	check(folded_hash.finish().hex_encode()=="485ebe4894ff20d0b8d6ec5da9e849d42770770ec81b157ec479bd9b7a52e4a9","All 64 prior folded pigment and material plates remain byte-identical")
	check(Art._wings.values().all(func(entry):return entry[3]),"Every cached native wing plate fits its local geometry canvas")
	check(Art._wings.size()<=Art.CACHE_LIMIT,"Native wing cache remains bounded")

func halo_audit()->void:
	for h in range(8):
		var fore:=Vector2.from_angle(h*TAU/8.)
		var ink:=blank();var mat:=blank()
		Art.paint_halo(ink,mat,Rig.ANCHOR,Vector2(0,-32.),fore)
		var rect:=ink.get_used_rect()
		var fully_opaque:=true
		for y in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				var alpha:=ink.get_pixel(x,y).a
				fully_opaque=fully_opaque and (alpha==0. or alpha==1.)
		check(paired(ink,mat) and fully_opaque and (rect.size.x<5 if h in [0,4] else rect.size.x>=7),"Opaque golden disc foreshortens in profile and matches material alpha")
	var baseline:=Color("484038")
	var ink:=blank();var mat:=blank()
	var center:=Rig.ANCHOR+Vector2i(0,-32)
	ink.set_pixelv(center,baseline);mat.set_pixelv(center,Color(.025,.43,0.,1.))
	Art.paint_halo(ink,mat,Rig.ANCHOR,Vector2(0,-32.),Vector2.UP)
	check(ink.get_pixelv(center).a==1. and ink.get_pixelv(center)==Art.HALO_FILL,"Opaque rear halo entirely covers the darker head with gold")

func assembled()->void:
	var rig:=Rig.new()
	rig.look.merge({"angel":true,"tunic":true,"cloth":Color("d4c8ae"),"head":"","chest":"","right_arm":"","left_arm":"","hair_color":Color(Art.HAIR_SWATCHES[1])},true)
	var sheet:=Image.create_empty(8*132,6*112,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("38362b"))
	for outfit in range(3):
		if outfit==1:rig.look.merge({"cape":"cloak_down","chest":"chestplate","head":"helmet","right_arm":"sword","left_arm":"shield"},true)
		if outfit==2:rig.look.merge({"cape":"heraldic_cape","chest":"mail","head":"","right_arm":"shield","left_arm":"spear"},true)
		for heading in range(8):
			for pose in [["Idle",0],["Walk",3],["Guard",1],["Across",7],["Jab",8],["AtEase",0],["Jump",3],["Fall",7],["Sit",0],["Prostration",8],["WingOpen",0],["WingSpread",6],["WingFlap",5],["WingFold",6]]:
				rig.render(pose[0],pose[1],heading)
				check(paired(rig.pixels,rig.relief),"Actual dress/arms/weapon/wing/halo native alpha registered %d/%d/%s"%[outfit,heading,pose[0]])
				if pose==["Idle",0] or pose==["WingOpen",0]:
					var row:=outfit*2+int(pose[0]=="WingOpen")
					sheet.blend_rect(rig.pixels,Rect2i(Rig.ANCHOR-Vector2i(66,94),Vector2i(132,112)),Vector2i(heading*132,row*112))
			rig.render("WingOpen",0,heading)
			var open:PackedByteArray=rig.pixels.get_data()
			rig.render("WingSpread",11,heading)
			check(rig.pixels.get_data()==open,"Spread endpoint matches open pose")
			rig.render("WingFlap",15,heading)
			check(rig.pixels.get_data()==open,"Flap endpoint matches open pose")
			rig.render("Idle",0,heading)
			var closed:PackedByteArray=rig.pixels.get_data()
			rig.render("WingFold",11,heading)
			check(rig.pixels.get_data()==closed,"Fold endpoint matches ordinary folded pose")
	sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
	sheet.save_png(out.path_join("equipped-native-poses.png"))
	var rest:=Image.create_empty(8*72,3*58,false,Image.FORMAT_RGBA8)
	rest.fill(Color("38362b"))
	rig.look.merge({"cape":"cloak_down","chest":"","head":"","right_arm":"","left_arm":"","hair_color":Color(Art.HAIR_SWATCHES[1])},true)
	for row in range(3):
		for h in range(8):
			rig.render(["Sit","Prostration","Fall"][row],8 if row==1 else 7 if row==2 else 0,h)
			rest.blend_rect(rig.pixels,Rect2i(Rig.ANCHOR-Vector2i(36,47),Vector2i(72,58)),Vector2i(h*72,row*58))
	rest.resize(rest.get_width()*4,rest.get_height()*4,Image.INTERPOLATE_NEAREST)
	rest.save_png(out.path_join("seated-prostrated-fallen.png"))


func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	body_height()
	white_robe()
	native_wings()
	halo_audit()
	assembled()
	print("Angel native art: ",checks," checks, ",failures," failures")
	quit(failures)
