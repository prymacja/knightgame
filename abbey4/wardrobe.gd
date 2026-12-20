extends "res://iron_rig.gd"

const SKIN := [Color("c19d81"),Color("986747"),Color("644334")]
const LIGHTS := ["torch","lantern"]
const SHIELDS := ["shield","wooden_shield","buckler"]
const WEAPONS := ["sword","mace"]
const DEFAULT := {
	"skin":0,"hair":true,"beard":true,"hair_color":Color("50392b"),"beard_color":Color("50392b"),
	"tunic":false,"cloth":Color("68735b"),"padding":Color("b8a37e"),"steel":Color("969692"),
	"banner":Color("81392e"),"chest":"chestplate","head":"helmet","surcoat":false,
	"right_arm":"sword","left_arm":"shield","raise":0
}
const FACE := ["..222..",".23332.",".23222.",".11011.",".21212.",".12221.","..111.."]
const HAIR := [".23321.","2322221","21...11","1.....1"]
const BEARD := ["1.....1","12.1.21",".22211.",".12111.","..111.."]
const CAP := ["..232..",".23321.","2322221","2111111","1.....1"]
const NAPE := ["..332..",".34332.","2433321","2322211","1222210","0111100","..010.."]
const NASAL := ["...m...","..lmt..",".lpmtss","lpmtsts","pmtssns","trrorrr"]
const MAIL_BACK := ["..pmt..",".plmts.","mtpmtst","ptmttsn","tmtstns","ststssn",".tstsn.","ststssn","nssnsnn"]
const MAIL_OPEN := ["..pmt..",".plmts.","mtpmtst","ptnnnss","t.....s","s.....n","t.....s","st...sn","ns...nn"]
const LAMP := ["..o..",".r.r.","ogogo","rhahr","rgwgr","rohgr","ororo"]
const FLAME := ["..g..",".go..",".og.g","ogwgo","gwhgo",".ogo.",".rrr."]
const MACE := [".mtm.","pmotp","tmomt",".tst."]
const BUCKLER := ["..lpm..",".ptttt.","lttmtts","ptmpmts","mttmtts",".tstts.","..sss.."]
var look := DEFAULT.duplicate()
var art: ImageTexture
var spec: ImageTexture
var pixels := Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var relief := pixels.duplicate()
var sheets := {}
var last := []
var key: Vector3i
var j: Dictionary
var dye := Color.WHITE
var fabric := false
var skin_layer := false
var wicks := PackedVector2Array()
var attack_light := false
var mirror := false
var cover_pose := false
var raised_mask := 0
var primary := ""
var secondary := ""
const REVERSED := {"Across":"Reverse","Reverse":"Across","Rise":"RiseReverse","RiseReverse":"Rise","FallCut":"FallReverse","FallReverse":"FallCut"}


# Each sheet grows on demand, packing only the occupied pixels of a part.
class Parts:
	var frames := {}
	var ink := Image.create_empty(256,256,false,Image.FORMAT_RGBA8)
	var map := ink.duplicate()
	var cursor := Vector2i.ZERO
	var bottom := 0
	func add(id: Vector3i,a: Image,b: Image) -> void:
		var box := a.get_used_rect()
		if cursor.x+box.size.x>256: cursor=Vector2i(0,bottom)
		bottom=maxi(bottom,cursor.y+box.size.y)
		if bottom>ink.get_height():
			for page in [ink,map]:
				var copy: Image=page.duplicate()
				page.crop(256,page.get_height()*2)
				page.blit_rect(copy,copy.get_used_rect(),copy.get_used_rect().position)
		frames[id]=[Rect2i(cursor,box.size),box.position]
		for pair in [[ink,a],[map,b]]:
			pair[0].blit_rect(pair[1],box,cursor)
		cursor.x+=box.size.x

func _init() -> void:
	super()
	modular=true
	origin=ANCHOR
	sheet=pixels.duplicate()
	surface=pixels.duplicate()
	art=ImageTexture.create_from_image(pixels)
	spec=ImageTexture.create_from_image(relief)

func equip(body: Dictionary) -> void:
	for slot in ["right_arm","left_arm","head","chest"]:
		look[slot]=body.get(slot,"")
	look.tunic=body.get("under","")=="tunic"
	look.surcoat=body.get("outer","")=="surcoat"

func render(clip: String,frame: int,heading: int) -> bool:
	var state := [clip,frame,heading,look.hash()]
	if state==last: return false
	last=state
	wicks.clear()
	# Solve handedness in one canonical pose space. Reflect the heading and
	# reverse swing azimuth together to retain the original world-space sweep.
	mirror=look.right_arm in SHIELDS or (look.left_arm in WEAPONS and look.right_arm not in WEAPONS) or (look.left_arm=="torch" and look.right_arm not in WEAPONS)
	primary=look.left_arm if mirror else look.right_arm
	secondary=look.right_arm if mirror else look.left_arm
	raised_mask=int(look.raise)
	if mirror:
		heading=posmod(4-heading,8)
		if raised_mask in [1,2]: raised_mask=3-raised_mask
		var base:=clip.trim_prefix("Air")
		if REVERSED.has(base): clip=clip.trim_suffix(base)+REVERSED[base]
	key=Vector3i(CLIPS.keys().find(clip),frame,heading)
	pixels.fill(Color.TRANSPARENT)
	relief.fill(Color.TRANSPARENT)
	pose(clip,frame,heading*2)
	if mirror:
		pixels.flip_x()
		relief.flip_x()
		for i in wicks.size(): wicks[i].x=-wicks[i].x
	art.update(pixels)
	spec.update(relief)
	return true

func pixel(p: Vector2,code: String) -> void:
	if not fabric:
		super(p,code)
		return
	var tone: float=float(code)*.21 if code.is_valid_int() else colors[code].v
	var pigment:=dye
	if skin_layer:
		# Dye only pixels already occupied by the pelvis and upper thighs.
		var local:=Vector2i(p.round())-Vector2i(j.hip.round())
		if local.y>=-1 and local.y<=2 and absi(local.x)<=4:
			pigment=Color("4c3021") if look.skin==0 else Color("fff7df")
	var color := pigment*(.24+tone*1.22)
	color.a=1.
	sheet.set_pixelv(origin+Vector2i(p.round()),color)
	surface.set_pixelv(origin+Vector2i(p.round()),Color(.018,.28,0.))

func part(name: String,draw: Callable,color := Color.WHITE,cloth := false) -> void:
	var id := name+"@"+color.to_html()
	if not sheets.has(id):
		if sheets.size()>=48: sheets.erase(sheets.keys()[0])
		sheets[id]=Parts.new()
	var page: Parts=sheets[id]
	if not page.frames.has(key):
		sheet.fill(Color.TRANSPARENT)
		surface.fill(Color.TRANSPARENT)
		dye=color
		fabric=cloth
		skin_layer=name in ["body","legs"]
		draw.call()
		skin_layer=false
		fabric=false
		if not cloth and color!=Color.WHITE:
			var box:=sheet.get_used_rect()
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var c:=sheet.get_pixel(x,y)
					if c.a>0.: sheet.set_pixel(x,y,c*color)
		page.add(key,sheet,surface)
	var cell: Array=page.frames[key]
	pixels.blit_rect_mask(page.ink,page.ink,cell[0],cell[1])
	relief.blit_rect_mask(page.map,page.ink,cell[0],cell[1])

func legs() -> void:
	if j.jump:
		air_legs(Vector2(0,-16.),j.fore,j.right)
		return
	var travel: Vector2=j.fore*j.gait*(5.2 if j.walk else 2.4)
	if j.side==12: travel*=.62
	for signum in [-j.near,j.near]:
		var toe: Vector2=Vector2(0,-2)+signum*(j.stance+travel)
		if j.walk or j.guard:
			toe+=Vector2.UP*maxf(0.,signum*cos(j.frame*TAU/8.))*(3. if j.walk else 1.5)
		var root: Vector2=j.hip+j.right*signum*2.2
		var foot: Vector2=toe+j.fore*j.fallen*6.
		if skin_layer:
			var thigh: Vector2=root.lerp(foot,.36)+Vector2(j.fore.x,j.fore.y*.6)
			stroke(root,thigh,"s",4)
			stroke(root+Vector2.LEFT,thigh+Vector2.LEFT,"t",2)
		leg(root,foot,j.fore,signum!=j.near,j.crouch)

# The torso narrows under the ribs. Outer layers replace hidden cloth
# rather than relying on independently rounded silhouettes to coincide.
const CHEST := [2,3,4,4,4,4,3,3,3,3,3,3,4,4,4,5,5,5,4]
func body() -> void:
	# Follow the ribcage down to the actual hip joint, including attack lean.
	var ribs: Vector2=j.torso
	var hip: Vector2=j.hip
	for side in [-1,1]:
		stroke(hip,hip+j.right*side*2.2,"s",4)
		stroke(ribs,ribs+j.right*side*4.,"t",3)
	var rise:=maxi(1,roundi(hip.y-ribs.y))
	for y in range(-4,rise+4):
		var t:=clampf(float(y)/rise,0.,1.)
		var center:=ribs.lerp(hip,t)
		var w:=4 if y<4 else 3
		if y< -2 or y>=rise+3: w=2
		if absf(j.fore.x)>.95: w=maxi(2,w-1)
		for x in range(-w,w+1):
			var tone:=5-absi(x+1)/2-int(x==w)-int(y< -2)
			if y==3 or y==rise-2: tone-=1
			if y>=rise: tone-=int(abs(x)>1)
			if j.fore.y<-.4 and x==0: tone-=1
			pixel(Vector2(center.x+x,ribs.y+y),"knstmpl"[clampi(tone,1,6)])

func coat(kind: String) -> void:
	var mail := kind=="mail"
	var quilt := kind=="gambeson"
	var height := 15 if mail or quilt else 19
	for y in range(15 if kind=="hem" else 0,height):
		var w: int=CHEST[y]
		if quilt or mail or kind=="surcoat": w+=1
		if absf(j.fore.x)>.95 and w>2: w-=1
		for x in range(-w,w+1):
			var p: Vector2=j.torso+Vector2(x,y-4)
			var tone:=clampi(5-absi(x+1)/2-int(y>7)-int(x==w)-int(y==0),1,6)
			if mail:
				# Alternating links follow the curved ribcage and drape.
				var course:=y+int(absi(x)>2)
				var link:=posmod(x+course/2,3)
				tone+=1 if link==0 and course%2==0 else -1 if link==1 else 0
				if y in [7,11,14]: tone-=1
			elif quilt:
				if posmod(x+y,4)==0 or posmod(x-y,4)==0: tone-=1
			else:
				if y>11 and (x+5)%4==1: tone-=1
				if y==17: tone+=1
			pixel(p,"knstmplh"[clampi(tone,0,6)])

func belt() -> void:
	var p: Vector2=j.torso+Vector2(0,6)
	var w:=3 if absf(j.fore.x)>.95 else 4
	stroke(p-Vector2(w,0),p+Vector2(w,0),"b",2)
	stroke(p-Vector2(w,0),p+Vector2(w,0),"r")
	if j.fore.y>-.4:
		pixel(p+Vector2(roundf(j.fore.x*w),0),"o")

func head() -> void:
	var n: Vector2=j.neck
	var flip: int=j.flip
	var rear: bool=j.fore.y<-.5
	var profile: bool=absf(j.fore.x)>.95
	var kind: String=look.head
	if kind in ["helmet","reinforced_helm"]:
		var helm:=BACK if rear else PROFILE if profile else QUARTER if absf(j.fore.x)>.2 else HELM
		part("bucket",func():stamp(n,helm,flip))
		return
	var face_pos: Vector2=n+Vector2(roundf(j.fore.x),0)
	part("face",func():
		stamp(n,NAPE if rear else FACE,flip)
		if profile:
			stroke(n+Vector2(-2*flip,-1),n+Vector2(-2*flip,1),"t",2)
			pixel(n+Vector2(3*flip,1),"p")
		,SKIN[look.skin],true)
	if kind in ["","cap","nasal"] and look.hair:
		part("hair",func():
			stamp(n+Vector2(0,-2),HAIR,flip)
			if rear: stamp(n+Vector2(0,1),["2322211","1222111",".21111.","..1.1.."],flip)
			elif profile: stroke(n+Vector2(-2*flip,-1),n+Vector2(-2*flip,1),"s",2)
			else:
				for x in [-3,3]:
					stroke(n+Vector2(x,-1),n+Vector2(x,1),"s")
			,look.hair_color,true)
	if look.beard and not rear:
		var diagonal: bool=absf(j.fore.x)>.2 and not profile
		var rows:=["1....","12121","12211",".211.",".11.."] if diagonal else BEARD
		part("beard",func():stamp(face_pos+Vector2(0,3),rows,flip,.65 if profile else 1.),look.beard_color,true)
	if kind=="cap": part(kind,func():stamp(n+Vector2(0,-2),CAP,flip),Color("855338"),true)
	if kind=="nasal":
		part(kind,func():
			stamp(n+Vector2(0,-3),NASAL,flip)
			if not rear:
				var bar:=n+Vector2(roundf(j.fore.x*3.),0)
				stroke(bar+Vector2.UP,bar+Vector2.DOWN*2,"m")
				pixel(bar,"p")
			)
	if kind=="coif":
		part(kind,func():
			stamp(n,MAIL_BACK if rear else MAIL_OPEN,flip)
			if profile:
				stamp(n+Vector2(-2*flip,1),["tmt","sts","tst","sns","nsn"],flip)
			)

func flame_center(item: String,p: Vector2,axis: Vector2) -> Vector2:
	if item=="lantern": return p+Vector2(0,7)
	return p+(axis.normalized()*14. if attack_light else Vector2(1,-12))

func held(item: String,p: Vector2,axis: Vector2,far: bool) -> void:
	var dir:=axis.normalized()
	match item:
		"torch","lantern":
			var center:=flame_center(item,p,axis)
			if item=="torch":
				var shaft:=p.direction_to(center)
				stroke(p-shaft*3.,center,"b",2)
				stroke(p,center,"o")
				stamp(center,FLAME)
			else:
				stroke(p,p+Vector2(0,4),"o")
				stamp(center,LAMP)
			# Reserved hero material channel for the luminous core.
			for offset in [Vector2.ZERO,Vector2.UP,Vector2.DOWN]:
				var at:=origin+Vector2i((center+offset).round())
				sheet.set_pixelv(at,Color("ffe5a0"))
				surface.set_pixelv(at,Color(.1,.3,1.))
		"shield","wooden_shield":
			var width: float=.76+.24*absf(j.fore.y)
			stamp(p,SHIELD,1,width,far)
			# Test the displayed direction after handedness reflection.
			var west: bool=(j.side==0 if mirror else j.side==8)
			if item=="wooden_shield" and j.fore.y<.3 and not west:
				for x in range(-3,4):
					stroke(p+Vector2(x,-5),p+Vector2(x,5-abs(x)),"r" if x%3 else "b")
				stroke(p+Vector2(-3,0),p+Vector2(3,0),"o")
		"buckler": stamp(p,BUCKLER)
		"mace":
			var end:=p+axis*.67
			stroke(p-dir*3.,end,"r",2)
			stamp(end,MACE)
		"sword":
			var normal:=Vector2(-dir.y,dir.x)
			var tip:=p+axis
			var crossbar:=p+dir*3.
			stroke(p-dir*3.,crossbar,"r")
			stroke(crossbar+normal,tip,"s")
			stroke(crossbar,tip,"m" if far else "p")
			stroke(crossbar,crossbar.lerp(tip,.38),"m" if far else "l")
			stroke(crossbar-normal*2.,crossbar+normal*2.,"o")
			pixel(p-dir*3.,"g")

func arm(side: int,front: bool,plate: bool,undercoat := false) -> void:
	var item:=primary if side==1 else secondary
	var start: Vector2=j.hand if side==1 else j.off
	var grip: Vector2=j.grip if side==1 else j.shield
	var blade: Vector2=j.blade
	var raised: bool=item in LIGHTS or (raised_mask&(1 if side==1 else 2))!=0
	var elbow: Vector2
	if cover_pose:
		# High guard. Fists at cheek height, elbows tucked over the ribs.
		grip=j.neck+j.fore*3.5+j.right*side*3.7+Vector2(0,2.5)
		elbow=j.torso+j.right*side*4.+j.fore*2.+Vector2(0,5)
		blade=-j.right*side*Vector2(16.,3.)+j.fore*4.+Vector2(0,-6.)
	else:
		if raised and not (side==1 and j.cut and (item in WEAPONS or attack_light)):
			var outward: Vector2=j.right*side
			grip=start+Vector2(outward.x*7.+j.fore.x*6.,-6.+outward.y*2.)
		elif item=="":
			grip=start+Vector2(0,10)+j.fore*(side*j.gait*2.)
		elbow=start.lerp(grip,.52)+Vector2(0,4 if raised or j.guard else 2)
	if not undercoat and item in LIGHTS:
		wicks.append(flame_center(item,grip,blade).round()+Vector2(.5,.5))
	var skin: Color=SKIN[look.skin]
	var sleeve: Color=look.cloth if look.tunic else skin
	var name:="arm%s%s%s%s%s" % [side,raised,cover_pose,item,front]
	var steel: Color=look.steel/Color("969692")
	# A sleeveless surcoat overlaps the sleeve seam. Only a lifted
	# forearm or an active strike crosses back over the fabric.
	var split: bool=front and look.surcoat and not plate
	var lifted: bool=raised or j.guard or j.cut
	if not split or undercoat:
		part("upper"+name+str(plate),func():
			limb(start,elbow,not front)
			if plate: stamp(start,PAULDRON,j.flip,1.,side!=j.near)
			,steel if plate else sleeve,not plate)
	if not split or undercoat!=lifted:
		part("lower"+name+str(plate),func():limb(elbow,grip,not front),steel if plate else sleeve,not plate)
	if undercoat: return
	if item!="":
		part("held"+name+str(mirror),func():held(item,grip,blade,not front))
	if item not in SHIELDS:
		part("fist"+name+str(plate),func():stamp(grip,FIST,1,1.,not front),steel if plate else skin,not plate)

func dress(joints: Dictionary) -> void:
	j=joints
	var plate: bool=look.chest in ["chestplate","reinforced_cuirass"]
	var steel: Color=look.steel/Color("969692")
	var skin: Color=SKIN[look.skin]
	cover_pose=j.guard and secondary not in SHIELDS
	attack_light=j.cut and primary=="torch"
	# Equipment behind the shoulder plane must not cover the head.
	var rear: bool=j.fore.y<-.3
	var front_r: bool=j.front if j.cut else not rear and (j.front or primary in LIGHTS or cover_pose)
	var front_l: bool=not rear and (j.shield_front or secondary in LIGHTS or j.guard)
	if not front_r: arm(1,false,plate)
	if not front_l: arm(-1,false,plate)
	if plate: part("greaves",legs,steel)
	elif look.tunic: part("boots",legs,Color("754e36"),true)
	else: part("legs",legs,skin,true)
	var bare: bool=not plate and not look.tunic and look.chest=="" and not look.surcoat
	if bare:
		part("body",body,skin,true)
	part("neck",func():stroke(j.torso,j.neck,"s",4),skin,true)
	if look.surcoat:
		if not plate:
			if front_r: arm(1,true,false,true)
			if front_l: arm(-1,true,false,true)
		part("surcoat",func():coat("surcoat"),look.banner,true)
	elif plate:
		part("plate",func():
			stamp(j.torso+Vector2(0,4),PLATE,j.flip)
			stroke(j.torso+Vector2(0,-2),j.neck,"n",4)
			,steel)
	elif not bare:
		if look.chest in ["gambeson","mail"]:
			if look.tunic: part("hem",func():coat("hem"),look.cloth,true)
			if look.chest=="gambeson": part("quilt",func():coat("gambeson"),look.padding,true)
			else: part("mail",func():coat("mail"))
		else: part("tunic",func():coat("tunic"),look.cloth,true)
	if not bare and (not plate or look.surcoat): part("belt",belt)
	if front_r: arm(1,true,plate)
	if front_l: arm(-1,true,plate)
	head()

static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var result:=DEFAULT.duplicate()
	var choices: Dictionary={
		"skin":[0,1,2],"hair":[true,false],"beard":[true,false],"tunic":[true,false],
		"head":["","cap","nasal","coif","helmet","reinforced_helm"],
		"chest":["","gambeson","mail","chestplate","reinforced_cuirass"],
		"right_arm":["sword","mace","torch"],"left_arm":["shield","wooden_shield","buckler","lantern",""]
	}
	for field in choices:
		var list: Array=choices[field]
		result[field]=list[rng.randi_range(0,list.size()-1)]
	result.surcoat=rng.randf()<.35
	if rng.randf()<.5:
		var hand: String=result.right_arm
		result.right_arm=result.left_arm
		result.left_arm=hand
	for field in ["cloth","banner","padding","hair_color","beard_color"]:
		var hair: bool=field in ["hair_color","beard_color"]
		result[field]=Color.from_hsv(rng.randf_range(.04,.12) if hair else rng.randf(),rng.randf_range(.16,.54),rng.randf_range(.21,.76))
	result.steel=Color("969692")*rng.randf_range(.47,1.3)
	result.steel.a=1.
	return result
