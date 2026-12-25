extends RefCounted

# A detached Studio-only native pixel rig. Anatomical sides never swap when
# changing camera heading; the right hand always supports the wooden cane.
const ANCHOR:=Vector2i(72,90)
const MOTIONS:={"Walk":8,"Idle":4,"Sit":1}
const LongHair=preload("res://long_hair_art.gd")
const StudioHairBeard=preload("res://studio_hair_beard_art.gd")
const Headwear=preload("res://elder_headwear_art.gd")
const CynocephalusArt=preload("res://cynocephalus_art.gd")
const MALE_HAIRSTYLES:={"thinning":"Thinning","bald":"Bald","short":"Bowl cut","tonsure":"Tonsure"}
const HAIR_SWATCHES=LongHair.SWATCHES
const NaturalCloth=preload("res://natural_cloth.gd")
const CLOTH_SWATCHES:=NaturalCloth.SWATCHES
const SKIN:=[Color("c19d81"),Color("986747"),Color("644334")]
const WOOD:=[Color("33271d"),Color("674731"),Color("94704a"),Color("b89a67")]
const HAIR:=[Color("4b4842"),Color("74716a"),Color("a7a196"),Color("c3b9a2")]
const BOOTS:=[Color("25231e"),Color("39332a"),Color("514638"),Color("77644e"),Color("8b795f")]
const FABRIC:=Color(.018,.28,0.,1.)
const CLOTH_MAT:=FABRIC
const VEIL_LINING_MAT:=Color(.018,.31,.038,1.)
const PENDANT_MAT:=Color(.16,.51,.08,1.)
const FLESH:=Color(.025,.43,0.,1.)
const LEATHER:=Color(.032,.4,0.,1.)
const CANE_MAT:=Color(.035,.38,0.,1.)
# Distinct hand-painted directional face plates. Narrow tired eyes and
# grey temples, sparse crown, nose and jaw; no beard or gendered clothing.
const FRONT:=["..hhh..",".h333h.","h33333h","h12121h","h23232h",".22222.","..111.."]
const SIDE:=["..hhh..",".h333h.","hh3333.","hh32133",".h2333.",".h2222.","..111.."]
const QUARTER:=["..hhh..",".h333h.","hh3333.","h31213h","h23322.",".h2222.","..111.."]
const BACK:=["..hhh..",".hh33h.","hHHHHhh","hHHHHhh","hHHhHhh",".hhhhh.","..111.."]
var look:={"skin":0,"cloth":Color("67684a"),"hairstyle":"thinning","hair_color":Color("aaa59a"),"beard_length":"none","hood":"","hood_color":Color("625040"),"head":"","coif_layer":"","headwear":"","headwear_color":Color("793b46"),"veil":false,"veil_color":Color("393735")}
var pixels:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var relief:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var front_braid_layer:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var art:=ImageTexture.create_from_image(pixels)
var spec:=ImageTexture.create_from_image(relief)
var last:Array=[]
var joints:Dictionary={}

func fine_pixels()->Image:
	var result:=pixels.duplicate() as Image
	result.resize(288,324,Image.INTERPOLATE_NEAREST)
	return result

func dot(at:Vector2,c:Color,mat:=FABRIC)->void:
	var q:=ANCHOR+Vector2i(at.round())
	pixels.set_pixelv(q,c)
	relief.set_pixelv(q,mat)

func tone(base:Color,level:int)->Color:
	return NaturalCloth.shade(base,level)

func ramp(base:Color)->Array:
	var result:Array=[]
	for i in 5: result.append(tone(base,i))
	return result

func segment(a:Vector2,b:Vector2,radius:float,colors:Array,mat:Color,dark:=false,taper:=0.85)->void:
	var diff:=b-a
	var lo:=Vector2i((a.min(b)-Vector2.ONE*radius).floor())
	var hi:=Vector2i((a.max(b)+Vector2.ONE*radius).ceil())
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var p:=Vector2(x,y)
			var k:=clampf((p-a).dot(diff)/maxf(diff.length_squared(),.001),0.,1.)
			var offset:=p-(a+diff*k)
			var rad:=radius*lerpf(1.,taper,k)
			if offset.length()>rad: continue
			var light:=Vector2(-.8,-.4).dot(offset)/maxf(rad,.1)
			var shade:=clampi(2+roundi(light*1.35)-int(dark)-int(offset.length()>rad-.3),0,colors.size()-1)
			if posmod(x*11+y*7,29)==0: shade=maxi(0,shade-1)
			dot(p,colors[shade],mat)

static func hairstyles()->Dictionary:
	var result:=MALE_HAIRSTYLES.duplicate()
	for key in LongHair.STYLES: result[key]=LongHair.STYLES[key]+" (F)"
	return result

func headwear_covers_hair()->bool:
	return Headwear.covers_hair(look)

func head_plate(at:Vector2,fore:Vector2,skin:Array)->void:
	if CynocephalusArt.active(look):
		CynocephalusArt.paint(pixels,relief,ANCHOR,at,fore)
		return
	var rows:Array=FRONT
	if fore.y<-.4: rows=BACK
	elif absf(fore.x)>.95: rows=SIDE
	elif absf(fore.x)>.35: rows=QUARTER
	var flip:=1 if fore.x>=0 else -1
	var style:String="bald" if headwear_covers_hair() else look.get("hairstyle","thinning")
	var dye:Color=look.get("hair_color",Color("aaa59a"))
	var hair:=ramp(dye)
	var long_style:=LongHair.STYLES.has(style)
	for y in rows.size():
		var row:String=rows[y]
		for x in row.length():
			var ch:=row[x]
			if ch==".": continue
			var p:=at+Vector2((x-3)*flip,y-3)
			var original_hair:=ch=="h" or ch=="H"
			var has_hair:=false
			match style:
				"thinning": has_hair=original_hair
				"short","tonsure":
					# Rounded cropped cap and straight medieval bowl fringe.
					has_hair=y<=2 or original_hair and y<=4
					# Bare upper crown, retaining a circular fringe.
					if style=="tonsure" and y<=1 and abs(x-3)<=1: has_hair=false
			if has_hair:
				var level:=2 if ch=="H" or y==1 else 1
				if posmod(x+y*3,5)==0: level=3
				dot(p,hair[level],FABRIC)
			elif original_hair:
				dot(p,skin[2 if x<4 else 1],FLESH)
			else:
				dot(p,skin[int(ch)],FLESH)
	# Deep-set eyes and the old age face shading remain independent of hair.
	if fore.y>=-.4:
		if absf(fore.x)>.35:
			dot(at+Vector2(2*flip,0),skin[0],FLESH)
			dot(at+Vector2(0,1),skin[1],FLESH)
		else:
			dot(at+Vector2(-1,0),skin[0],FLESH)
			dot(at+Vector2(1,0),skin[0],FLESH)
			dot(at+Vector2(0,2),skin[1],FLESH)
	if style=="thinning": dot(at+Vector2(-2*flip,-1),hair[3],FABRIC)
	if long_style:
		# Shared directional cap mounted on this shorter rig's
		# own head anchor rather than resized adult art.
		LongHair.cap(pixels,relief,ANCHOR,(at+Vector2.DOWN).round(),fore,dye)

func paint_beard(at:Vector2,fore:Vector2)->void:
	# A visible beard hangs in front of the neckcloth and shoulder mantle.
	if not Headwear.covers_face(look) and not CynocephalusArt.active(look):
		StudioHairBeard.elder_beard(self,at,fore,str(look.get("beard_length","none")),look.get("hair_color",Color("aaa59a")))

func cane(grip:Vector2,tip:Vector2,fore:Vector2)->void:
	# Pixel-wise Bresenham-style samples ensure a continuous slender shaft
	# even in the diagonals. The worn ash handle is slightly hooked.
	var a:=grip.round()
	var b:=tip.round()
	var count:=maxi(1,ceili(maxf(absf(b.x-a.x),absf(b.y-a.y))))
	for i in count+1:
		var p:=a.lerp(b,float(i)/count).round()
		dot(p,WOOD[1 if i%5==2 else 2],CANE_MAT)
	dot(b,WOOD[0],CANE_MAT)
	var hook_side:=Vector2(1 if fore.x>=0 else -1,0)
	dot(a+Vector2.UP,WOOD[3],CANE_MAT)
	dot(a+Vector2.UP+hook_side,WOOD[2],CANE_MAT)

func render(clip:String,frame:int,heading:int,_clock:float=0.,_aim:=Vector2.ZERO,_settle:=1.,_build_charge_wake:=true)->bool:
	if not MOTIONS.has(clip): clip="Idle"
	frame=posmod(frame,int(MOTIONS[clip]))
	heading=posmod(heading,8)
	var state:Array=[clip,frame,heading,look.hash()]
	if state==last: return false
	last=state
	pixels.fill(Color.TRANSPARENT)
	relief.fill(Color.TRANSPARENT)
	var fore:=Vector2.from_angle(heading*TAU/8.)
	var right:=Vector2(-fore.y,fore.x)
	var f:=fore*Vector2(1.,.51)
	var r:=right*Vector2(1.,.51)
	if clip=="Sit":
		paint_sitting(fore,right,f,r)
		art.update(pixels)
		spec.update(relief)
		return true
	var walk:=clip=="Walk"
	var phase:=float(frame)*TAU/8.
	var gait:=sin(phase) if walk else 0.
	var bob:=.6*cos(phase*2.) if walk else (.48 if frame in [1,2] else 0.)
	var hip:=Vector2(0,-12.+bob)
	# A bent back rises forward from the hips; the head is appreciably
	# forward of the waist and lower than the normal 38-native-pixel adult.
	var shoulder:=hip+Vector2.UP*9.+f*3.0
	var neck:=shoulder+Vector2.UP*2.+f*2.7
	var head:=neck+Vector2.UP*2.0+f*1.2
	var cloth:=ramp(look.cloth)
	var under:=ramp(Color("675344"))
	var skin:=ramp(SKIN[clampi(int(look.skin),0,2)])
	var near:=1 if right.y>=0. else -1
	var hair_style:=str(look.get("hairstyle","thinning"))
	var long_style:=not CynocephalusArt.active(look) and not headwear_covers_hair() and LongHair.STYLES.has(hair_style)
	var front_top:=shoulder+f*1.75
	var front_bottom:=hip+f*1.35
	var rear:=fore.y<-.4
	var front_braids:=long_style and hair_style.ends_with("_braided") and fore.y>.4
	var reach_steps:Array=[10.,8.75,7.5,6.25,5.,6.5,8.,10.]
	var tip:=r*5.9+f*(float(reach_steps[frame]) if walk else 7.)
	# Quarter views that project forward and right in opposite screen
	# directions need a slightly more lateral plant to remain readable
	# beyond the wool hem, without swapping the anatomical hand.
	if absf(fore.x)>.4 and absf(right.x)>.4 and signf(fore.x)!=signf(right.x):
		tip.x=signf(right.x)*maxf(4.4,tip.x*signf(right.x))
	var lifted:=walk and frame in [5,6,7]
	if lifted: tip.y-=1.5 if frame!=6 else 3.
	var grip:=tip+Vector2.UP*13.0-f*.75
	joints={"right_grip":grip,"cane_tip":tip,"cane_planted":not lifted,"hip":hip,"head":head,"facing":fore,"right":right,"gait":gait}
	# A restrained shuffle, with one foot lifted at a time. Bent knees
	# stay under a heavy knee-length patched wool tunic.
	for side:int in [-near,near]:
		var stride:=gait*float(side)*3.2
		var spread:=2.75 if absf(fore.y)>.95 else 2.2
		var ground_foot:=r*spread*side+f*stride
		var raised:=maxf(0.,cos(phase)*side)*1.3 if walk else 0.
		var foot:=ground_foot-Vector2(0,raised)
		joints["foot_%d"%side]=foot
		joints["ground_%d"%side]=ground_foot
		joints["planted_%d"%side]=raised<.55
		var knee:=hip+Vector2.DOWN*6.8+r*side*(2.15 if absf(fore.y)>.95 else 1.8)+f*(1.9+stride*.48)
		segment(hip+r*side*1.8,knee,1.8,under,FABRIC,side!=near)
		segment(knee,foot+Vector2.UP*1.1,1.38,under,FABRIC,side!=near)
		segment(foot+Vector2.UP*1.5,foot+f*1.35,1.3,BOOTS,LEATHER,side!=near)
	# Rearward cameras see the upper cap, not loose hair spread over the back.
	# The parted front locks sit behind the projected rear torso and arms.
	if long_style and rear:
		LongHair.front_drape(pixels,relief,ANCHOR,(head+Vector2.DOWN).round(),fore,hair_style,look.hair_color,gait,front_top,front_bottom)
	# Foreground depth is anatomical and independent of left/right screen.
	arm(-near,shoulder,hip,f,r,grip,tip,gait,cloth,skin,true)
	# Hem rows form a patched, tapered coat. No scaling of adult art.
	var hem:=hip+Vector2.DOWN*5.
	for y in range(-2,6):
		var mid:=hip+Vector2(0,y)+f*.34
		var w:=3.7+(float(y)+2.)*.10
		for x in range(-4,5):
			if absf(x)>w: continue
			var shade:=2-int(x>1)-int(abs(x)>3)+int(x==-2)
			if posmod(x*11+y*5,17)==0: shade-=1
			if y==5 and x==3: continue
			dot(mid+Vector2(x,0),cloth[clampi(shade,0,4)])
	# Broad shoulders, rounded upper spine and forward-projecting collar.
	segment(hip,shoulder,4.0,cloth,FABRIC,false,.90)
	segment(shoulder,neck,2.1,cloth,FABRIC,false,.66)
	segment(neck,head,1.7,skin,FLESH,false,.8)
	var belt_center:=hip+Vector2.UP*1.
	for x in range(-3,4):
		dot(belt_center+Vector2(x,0),BOOTS[2 if x<0 else 1],LEATHER)
	if fore.y>=-.4: dot(belt_center+f,WOOD[2],LEATHER)
	# Loose locks and profile views keep the natural arm occlusion. In
	# frontal views the two plaits sit over the front-facing sleeves.
	if long_style and not rear and not front_braids:
		LongHair.front_drape(pixels,relief,ANCHOR,(head+Vector2.DOWN).round(),fore,hair_style,look.hair_color,gait,front_top,front_bottom)
	arm(near,shoulder,hip,f,r,grip,tip,gait,cloth,skin,false)
	if front_braids:
		paint_braids_over_sleeves((head+Vector2.DOWN).round(),fore,hair_style,look.hair_color,gait,front_top,front_bottom)
	if not Headwear.covers_face(look):head_plate(head,fore,skin)
	Headwear.paint(self,head,shoulder,fore)
	paint_beard(head,fore)
	art.update(pixels)
	spec.update(relief)
	return true

# Composite the exact native plaits over upper sleeves, but never over skin
# (especially the gripping hand) or the visible cane. Treat its material
# mask as the occlusion boundary rather than changing the walking joints.
func protected_front_hair_material(m:Color)->bool:
	if m.a<.99: return false
	for keep in [FLESH,CANE_MAT]:
		if absf(m.r-keep.r)<.006 and absf(m.g-keep.g)<.006 and absf(m.b-keep.b)<.006: return true
	return false

func paint_braids_over_sleeves(n:Vector2,fore:Vector2,style:String,dye:Color,gait:float,front_top:Vector2,front_bottom:Vector2)->void:
	front_braid_layer.fill(Color.TRANSPARENT)
	LongHair.front_drape(front_braid_layer,null,ANCHOR,n,fore,style,dye,gait,front_top,front_bottom)
	var bounds:=front_braid_layer.get_used_rect()
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var p:=Vector2i(x,y)
			var ink:=front_braid_layer.get_pixelv(p)
			if ink.a<=0. or protected_front_hair_material(relief.get_pixelv(p)): continue
			pixels.set_pixelv(p,ink)
			relief.set_pixelv(p,LongHair.MATERIAL)
func arm(side:int,shoulder:Vector2,hip:Vector2,f:Vector2,r:Vector2,grip:Vector2,tip:Vector2,gait:float,cloth:Array,skin:Array,far:bool)->void:
	var start:=shoulder+r*side*3.15
	if side==1:
		cane(grip,tip,f)
		# Solve the projected elbow on the actual shoulder-to-grip chain.
		# Rearward bend is perpendicular to reach, so lifting the cane cannot
		# turn the upper/lower arm into an impossible backwards elbow.
		var reach:=grip-start
		var axis:=reach.normalized()
		var desired:Vector2=-f*.9+r*.45
		var bend:=desired-axis*desired.dot(axis)
		bend=bend.limit_length(minf(1.25,reach.length()*.32))
		if absf(bend.y)>absf(reach.y)*.37:
			bend*=absf(reach.y)*.37/maxf(.001,absf(bend.y))
		var elbow:=start+reach*.5+bend
		joints["right_shoulder"] = start
		joints["right_elbow"] = elbow
		segment(start,elbow,1.6,cloth,FABRIC,far)
		segment(elbow,grip,1.28,cloth,FABRIC,far)
		segment(grip+Vector2.LEFT*.6,grip+Vector2.RIGHT*.5,.92,skin,FLESH,far)
	else:
		var elbow:=start+Vector2.DOWN*5.+r*side*.75-f*gait*1.6
		var hand:=hip+r*side*4.15+f*(1.2-gait*1.6)+Vector2.DOWN*1.2
		segment(start,elbow,1.65,cloth,FABRIC,far)
		segment(elbow,hand,1.28,cloth,FABRIC,far)
		segment(hand,hand+Vector2.DOWN*.75,.87,skin,FLESH,far)

# Heel-sitting posture. Knees reach forward and both lower legs tuck under
# the coat. The cane is left aside, with both hands resting on this lowered
# lap; the upper spine retains the elderly body's distinctive forward stoop.
func paint_sitting(fore:Vector2,right:Vector2,f:Vector2,r:Vector2)->void:
	var hip:=Vector2(0,-3.3)-f*2.7
	var shoulder:=hip+Vector2.UP*8.6+f*3.0
	var neck:=shoulder+Vector2.UP*2.+f*2.7
	var head:=neck+Vector2.UP*2.+f*1.2
	var near:=1 if right.y>=0. else -1
	var cloth:=ramp(look.cloth)
	var under:=ramp(Color("675344"))
	var skin:=ramp(SKIN[clampi(int(look.skin),0,2)])
	var center:=hip+f*4.5
	center.y-=1.5
	var limbs:Dictionary={}
	joints={"clip":"Sit","hip":hip,"head":head,"facing":fore,"right":right,"gait":0.,"cane_planted":false,"lap":center}
	for side:int in [-near,near]:
		var knee:=f*4.4+r*side*4.2+Vector2(0,-.8)
		var ankle:=-f*5.2+r*side*2.6+Vector2.UP*.8
		var toe:=-f*7.8+r*side*2.6
		joints["foot_%d"%side]=toe
		joints["ground_%d"%side]=toe
		joints["planted_%d"%side]=true
		segment(hip+r*side*1.6,knee,1.8,under,FABRIC,side!=near)
		segment(knee,ankle,1.55,under,FABRIC,side!=near)
		segment(ankle,toe,1.35,BOOTS,LEATHER,side!=near)
		var start:=shoulder+r*side*3.0
		var elbow:=shoulder+r*side*4.1+f*.9+Vector2.DOWN*4.9
		var wrist:=center+r*side*1.1
		limbs[side]={"start":start,"elbow":elbow,"wrist":wrist}
	# The heavy lower coat settles over both thighs and the heel tuck. The
	# shape is painted directly from those ground anchors, not scaled art.
	var points:=PackedVector2Array([hip+Vector2(-3.5,-2.),hip+Vector2(3.5,-2.)])
	for side:int in [-1,1]:
		points.append(f*5.8+r*side*5.3+Vector2.DOWN*1.1)
		points.append(-f*5.4+r*side*3.2+Vector2.DOWN*.7)
	var polygon:=Geometry2D.convex_hull(points)
	for y in range(roundi(hip.y)-2,5):
		for x in range(-13,14):
			var q:=Vector2(x,y)
			if not Geometry2D.is_point_in_polygon(q,polygon): continue
			var tone_index:=2+int(x<0)-int(x>2)-int(y>0)
			if posmod(x+floori(y*.5),5)==0: tone_index-=1
			dot(q,cloth[clampi(tone_index,0,4)])
	var rear:=fore.y<-.4
	var hair_style:=str(look.get("hairstyle","thinning"))
	var long_style:=not CynocephalusArt.active(look) and not headwear_covers_hair() and LongHair.STYLES.has(hair_style)
	var front_top:=shoulder+f*1.75
	var front_bottom:=hip+f*1.35
	if long_style and rear:
		LongHair.front_drape(pixels,relief,ANCHOR,(head+Vector2.DOWN).round(),fore,hair_style,look.hair_color,0.,front_top,front_bottom)
	if not rear: seated_arm(limbs[-near],cloth,true)
	else:
		seated_arm(limbs[-near],cloth,true)
		seated_arm(limbs[near],cloth,false)
		seated_hands(limbs,center,r,near,skin)
	segment(hip,shoulder,4.,cloth,FABRIC,false,.90)
	segment(shoulder,neck,2.1,cloth,FABRIC,false,.66)
	segment(neck,head,1.7,skin,FLESH,false,.8)
	var belt_center:=hip+Vector2.UP*1.
	for x in range(-3,4):dot(belt_center+Vector2(x,0),BOOTS[2 if x<0 else 1],LEATHER)
	if not rear:
		dot(belt_center+f,WOOD[2],LEATHER)
		seated_arm(limbs[near],cloth,false)
		if long_style: paint_braids_over_sleeves((head+Vector2.DOWN).round(),fore,hair_style,look.hair_color,0.,front_top,front_bottom)
		seated_hands(limbs,center,r,near,skin)
	if not Headwear.covers_face(look):head_plate(head,fore,skin)
	Headwear.paint(self,head,shoulder,fore)
	paint_beard(head,fore)

func seated_arm(a:Dictionary,cloth:Array,far:bool)->void:
	segment(a.start,a.elbow,1.65,cloth,FABRIC,far)
	segment(a.elbow,a.wrist,1.28,cloth,FABRIC,far)

func seated_hands(limbs:Dictionary,center:Vector2,r:Vector2,near:int,skin:Array)->void:
	for side:int in [-near,near]:
		segment(Vector2(limbs[side].wrist),center-r*side*.8,.92,skin,FLESH,side!=near)
	dot(center+Vector2.LEFT*.55,skin[3],FLESH)