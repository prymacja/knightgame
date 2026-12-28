extends RefCounted

# A detached Studio-only native pixel rig. Anatomical sides never swap when
# changing camera heading; the default wooden cane uses the right hand.
# The optional bishop’s crozier may replace it in either hand.
const ANCHOR:=Vector2i(72,90)
const MOTIONS:={"Walk":8,"Idle":4,"Sit":1,"Fall":16}
const FallRig=preload("res://iron_rig.gd")
const Devotion=preload("res://devotional_pose.gd")
var fall_source:FallRig
const LongHair=preload("res://long_hair_art.gd")
const StudioHairBeard=preload("res://studio_hair_beard_art.gd")
const Headwear=preload("res://elder_headwear_art.gd")
const CynocephalusArt=preload("res://cynocephalus_art.gd")
const GarmentArt=preload("res://garment_art.gd")
const ClericalArt=preload("res://clerical_hand_art.gd")
const STAFF_OPTIONS:={"cane":"Wooden cane","crozier":"Crozier (R)","crozier_left":"Crozier (L)"}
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
# grey temples, sparse crown, nose and jaw.
const FRONT:=["..hhh..",".h333h.","h33333h","h12121h","h23232h",".22222.","..111.."]
const SIDE:=["..hhh..",".h333h.","hh3333.","hh32133",".h2333.",".h2222.","..111.."]
const QUARTER:=["..hhh..",".h333h.","hh3333.","h31213h","h23322.",".h2222.","..111.."]
const BACK:=["..hhh..",".hh33h.","hHHHHhh","hHHHHhh","hHHhHhh",".hhhhh.","..111.."]
var look:={"garment":"coat","staff":"cane","skin":0,"cloth":Color("67684a"),"hairstyle":"thinning","hair_color":Color("aaa59a"),"beard_length":"none","hood":"","hood_color":Color("625040"),"head":"","coif_layer":"","headwear":"","headwear_color":Color("793b46"),"decorative_hat_color":preload("res://decorative_hat_art.gd").DEFAULT_DYE,"veil":false,"veil_color":Color("393735")}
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

func bishop()->bool:
	return look.get("garment","coat")=="bishop_vestments"

func crozier_selected()->bool:
	return look.get("staff","cane") in ["crozier","crozier_left"]

func staff_side()->int:
	return -1 if look.get("staff","cane")=="crozier_left" else 1

# Native white alb with a red chasuble and narrow gilt orphreys from the
# adult bishop's existing pigment family. Shoulder width follows this
# particular elder's stooped skeleton, never a resized adult silhouette.
# Standing hem covers the legs except for the actual toes; sitting pools
# over the existing bent knees rather than introducing a new body pose.
func bishop_body(hip:Vector2,shoulder:Vector2,neck:Vector2,f:Vector2,gait:float,seated:=false)->void:
	var top:=roundi(shoulder.y-2.)
	var waist:=roundi(hip.y)
	var bottom:=mini(-1,roundi(minf(Vector2(joints.get("foot_1",Vector2.ZERO)).y,Vector2(joints.get("foot_-1",Vector2.ZERO)).y)+.9)) if not seated else 2
	bottom=maxi(top+8,bottom)
	var profile:=absf(f.x)
	for y in range(top,bottom+1):
		var t:=clampf(float(y-top)/maxf(1.,bottom-top),0.,1.)
		var upper:=clampf(float(y-top)/maxf(1.,waist-top),0.,1.)
		var fall:=clampf(float(y-waist)/maxf(1.,bottom-waist),0.,1.)
		var center:=lerpf(neck.x,hip.x,upper)
		if y>waist:center=hip.x+f.x*gait*fall*.8+f.x*1.2*fall
		var half:=lerpf(2.,3.8,smoothstep(0.,.20,t))
		if y>=waist:half=lerpf(3.8,5.1,fall)
		if seated:half+=1.3*smoothstep(.55,1.,t)
		half-=profile*.65
		var w:=maxi(2,roundi(half))
		var row:=Vector2(roundf(center),y)
		var seam:=roundi(f.x*minf(2.4,w*.55)) if f.y>=-.2 else 0
		# One native cell of visible alb on each side at ribcage
		# height; omit the extension at the neck and widening hem.
		var alb_extra:=int(t>.20 and t<.69 and half<4.8)
		for x in range(-w-alb_extra,w+alb_extra+1):
			# The new alb fringe must not swallow a previously visible
			# edge of the far-side cane/crozier during the support step.
			if absi(x)>w:
				var previous:=relief.get_pixelv(ANCHOR+Vector2i((row+Vector2(x,0)).round()))
				if previous.to_html() in [CANE_MAT.to_html(),ClericalArt.WOOD_MAT.to_html()]:continue
			var edge:bool=absi(x)==w+alb_extra
			var hem:bool=y>=bottom-2 or (edge and t>.18)
			var tone:=clampi(2+int(x==-1)-int(x>1)-int(edge)-int(posmod(x*11+y*7,23)==0),0,4)
			var pigment:=GarmentArt.shade("bishop_vestments",tone)
			var gilt:=false
			if hem:
				pigment=GarmentArt.ALB if x<1 else GarmentArt.ALB_SHADOW
				if y==bottom-1:pigment=GarmentArt.GOLD_SHADOW
			elif t>.11 and (x==seam or abs(x)==w-1 and t<.69):
				pigment=GarmentArt.GOLD if (y%3==1 or y==top+3) else GarmentArt.GOLD_SHADOW
				gilt=true
			if y==top+5 and abs(x-seam)<=2 and not edge:
				pigment=GarmentArt.GOLD;gilt=true
			GarmentArt.dot(pixels,relief,ANCHOR,row+Vector2(x,0),pigment,gilt)

func clothing_arm(start:Vector2,elbow:Vector2,wrist:Vector2,cloth:Array,far:bool)->void:
	if bishop():
		# Slender unpadded shoulder and gently widened alb cuff, the
		# same colors/trim as the existing adult bishop; hand stays on top.
		var linen:Array=[GarmentArt.ALB_SHADOW.darkened(.16),GarmentArt.ALB_SHADOW,GarmentArt.ALB,GarmentArt.ALB.lightened(.07),GarmentArt.ALB.lightened(.13)]
		segment(start,elbow,1.5,linen,FABRIC,far)
		segment(elbow,wrist,1.45,linen,FABRIC,far,1.3)
		var normal:=elbow.direction_to(wrist).orthogonal()
		GarmentArt.line(pixels,relief,ANCHOR,wrist-normal,wrist+normal,GarmentArt.GOLD_SHADOW)
	else:
		segment(start,elbow,1.6,cloth,FABRIC,far)
		segment(elbow,wrist,1.28,cloth,FABRIC,far)

# A single staff replaces the cane when selected. The upper arm hangs
# almost vertically, while forearm reach is in the projected ground
# plane. Its shaft remains upright and anchored at the same local ground
# point throughout the support step, lifting together with the hand.
func crozier_pose(shoulder:Vector2,f:Vector2,r:Vector2,walk:bool,frame:int,side:int)->Dictionary:
	var start:=shoulder+r*side*3.15
	var rise:=1.5 if walk and frame in [5,7] else 3. if walk and frame==6 else 0.
	var reach:float=5.5 if not walk else [6.1,5.8,5.5,5.2,4.9,5.3,5.8,6.1][frame]
	var elbow:=start+Vector2.DOWN*5.1+r*side*.35+f*1.2+Vector2.UP*rise*.25
	# Keep the forearm approximately level in the body plane. The staff
	# translates with this joint, not through a locked shoulder socket.
	var grip:=elbow+f*reach+r*side*1.4+Vector2.UP*rise*.75
	# Clear the stooped head/mitre in projection by a narrow margin.
	# In quarter views whose forward/lateral vectors cancel, shift
	# outward instead of allowing a shaft to run through the face.
	var head_x:=shoulder.x+f.x*3.9
	var clearance:=3.7
	if absf(grip.x-head_x)<clearance:
		var lateral:=signf(r.x*side) if absf(r.x)>.2 else signf(f.x)
		if absf(grip.x-head_x)>.8:lateral=signf(grip.x-head_x)
		var shift:=head_x+lateral*clearance-grip.x
		grip.x+=shift
		elbow.x+=shift*.25
	var ground:=f*reach+r*side*4.9
	var tip:=Vector2(grip.x,ground.y-rise)
	return {"start":start,"elbow":elbow,"grip":grip,"tip":tip,"planted":rise==0.}

func render(clip:String,frame:int,heading:int,_clock:float=0.,_aim:=Vector2.ZERO,_settle:=1.,_build_charge_wake:=true)->bool:
	if not MOTIONS.has(clip): clip="Idle"
	frame=posmod(frame,int(MOTIONS[clip]))
	heading=posmod(heading,8)
	var state:Array=[clip,frame,heading,look.hash()]
	if look.head=="plumed_bascinet":state.append(Headwear.Bascinet.plume_color(str(look.get("crest",""))))
	if state==last: return false
	last=state
	pixels.fill(Color.TRANSPARENT)
	relief.fill(Color.TRANSPARENT)
	var fore:=Vector2.from_angle(heading*TAU/8.)
	var right:=Vector2(-fore.y,fore.x)
	var f:=fore*Vector2(1.,.51)
	var r:=right*Vector2(1.,.51)
	if clip=="Fall":
		paint_falling(frame,heading)
		Devotion.clean_death_fragments(pixels,relief)
		art.update(pixels)
		spec.update(relief)
		return true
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
	var cloth:=ramp(NaturalCloth.finish(look.cloth) if look.garment=="coat" else look.cloth)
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
	var staff:=staff_side()
	if crozier_selected():
		var carry:=crozier_pose(shoulder,f,r,walk,frame,staff)
		grip=carry.grip
		tip=carry.tip
		lifted=not carry.planted
	joints={"staff_grip":grip,"staff_side":staff,"staff_id":"crozier" if crozier_selected() else "cane","cane_tip":tip,"cane_planted":not lifted,"hip":hip,"head":head,"facing":fore,"right":right,"gait":gait}
	joints["right_grip" if staff==1 else "left_grip"]=grip
	if crozier_selected():joints.staff_elbow=crozier_pose(shoulder,f,r,walk,frame,staff).elbow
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
	if bishop():
		bishop_body(hip,shoulder,neck,f,gait)
		segment(neck,head,1.7,skin,FLESH,false,.8)
	else:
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
	for keep in [FLESH,CANE_MAT,ClericalArt.WOOD_MAT]:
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
	if side==staff_side():
		if crozier_selected():
			ClericalArt.crozier(pixels,relief,ANCHOR,grip,f,tip.y,far,false)
		else:cane(grip,tip,f)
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
		var elbow:Vector2=joints.staff_elbow if crozier_selected() else start+reach*.5+bend
		joints["staff_shoulder"] = start
		joints["staff_elbow"] = elbow
		if side==1:
			joints["right_shoulder"] = start
			joints["right_elbow"] = elbow
		clothing_arm(start,elbow,grip,cloth,far)
		segment(grip+Vector2.LEFT*.6,grip+Vector2.RIGHT*.5,.92,skin,FLESH,far)
	else:
		var elbow:=start+Vector2.DOWN*5.+r*side*.75-f*gait*1.6
		var hand:=hip+r*side*4.15+f*(1.2-gait*1.6)+Vector2.DOWN*1.2
		if bishop():clothing_arm(start,elbow,hand,cloth,far)
		else:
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
	var cloth:=ramp(NaturalCloth.finish(look.cloth) if look.garment=="coat" else look.cloth)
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
			var pigment:Color=cloth[clampi(tone_index,0,4)]
			if bishop():pigment=GarmentArt.ALB_SHADOW if x>1 else GarmentArt.ALB
			dot(q,pigment)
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
	if bishop():
		bishop_body(hip,shoulder,neck,f,0.,true)
		segment(neck,head,1.7,skin,FLESH,false,.8)
	else:
		segment(hip,shoulder,4.,cloth,FABRIC,false,.90)
		segment(shoulder,neck,2.1,cloth,FABRIC,false,.66)
		segment(neck,head,1.7,skin,FLESH,false,.8)
		var belt_center:=hip+Vector2.UP*1.
		for x in range(-3,4):dot(belt_center+Vector2(x,0),BOOTS[2 if x<0 else 1],LEATHER)
		if not rear:dot(belt_center+f,WOOD[2],LEATHER)
	if not rear:
		seated_arm(limbs[near],cloth,false)
		if long_style: paint_braids_over_sleeves((head+Vector2.DOWN).round(),fore,hair_style,look.hair_color,0.,front_top,front_bottom)
		seated_hands(limbs,center,r,near,skin)
	if not Headwear.covers_face(look):head_plate(head,fore,skin)
	Headwear.paint(self,head,shoulder,fore)
	paint_beard(head,fore)

func seated_arm(a:Dictionary,cloth:Array,far:bool)->void:
	if bishop():clothing_arm(a.start,a.elbow,a.wrist,cloth,far)
	else:
		segment(a.start,a.elbow,1.65,cloth,FABRIC,far)
		segment(a.elbow,a.wrist,1.28,cloth,FABRIC,far)

func seated_hands(limbs:Dictionary,center:Vector2,r:Vector2,near:int,skin:Array)->void:
	for side:int in [-near,near]:
		segment(Vector2(limbs[side].wrist),center-r*side*.8,.92,skin,FLESH,side!=near)
	dot(center+Vector2.LEFT*.55,skin[3],FLESH)

# Same grounded fall joints as the short adult, with the old man's
# forward spine, headwear, beard and fitted coat. The cane is released.
func paint_falling(frame:int,heading:int)->void:
	if fall_source==null:fall_source=FallRig.new()
	var death=fall_source.fall_joints(frame,heading*2,true,true)
	var fore:Vector2=death.fore
	var right:Vector2=death.right
	var f:=fore*Vector2(1.,.51)
	var r:=right*Vector2(1.,.51)
	var hip:Vector2=death.hip
	var shoulder:Vector2=death.torso
	var neck:Vector2=death.neck+Vector2.DOWN*2.
	var head:Vector2=death.neck
	var near:int=death.near
	var cloth:=ramp(NaturalCloth.finish(look.cloth) if look.garment=="coat" else look.cloth)
	var under:=ramp(Color("675344"))
	var skin:=ramp(SKIN[clampi(int(look.skin),0,2)])
	joints={"clip":"Fall","hip":hip,"head":head,"facing":fore,"right":right,"gait":0.,"cane_planted":false}
	for side:int in [-near,near]:
		var leg:Dictionary=death.rest_legs[side]
		segment(leg.hip,leg.knee,1.8,under,FABRIC,side!=near)
		segment(leg.knee,leg.ankle,1.38,under,FABRIC,side!=near)
		segment(leg.ankle,leg.toe,1.25,BOOTS,LEATHER,side!=near)
		joints["foot_%d"%side]=leg.toe
		joints["ground_%d"%side]=leg.toe
		joints["planted_%d"%side]=true
	# Upper pigment/material are solved independently of the direct
	# ankle/elbow geometry, allowing native cloth and head to follow
	# the same physical bend without moving either floor contact.
	var base_ink:=pixels
	var base_mat:=relief
	if death.has("bow"):
		pixels=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
		relief=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
	var front:Dictionary={}
	for side:int in [-near,near]:
		front[side]=death.death_arm_front[side]
		if not front[side]:
			var a:Dictionary=death.rest_arms[side]
			if death.has("bow"):
				var upper:=pixels
				var surface_map:=relief
				pixels=base_ink;relief=base_mat
				paint_death_arm(a,cloth,skin,true)
				pixels=upper;relief=surface_map
			else:paint_death_arm(a,cloth,skin,true)
	if bishop():bishop_body(hip,shoulder,neck,f,0.,death.rest_t>.5)
	else:
		var hem:=hip+Vector2.DOWN*5.
		for y in range(-2,6):
			var mid:=hip+Vector2(0,y)+f*.34
			for x in range(-4,5):
				if absf(x)>3.7+(float(y)+2.)*.10:continue
				var tone_index:=2-int(x>1)-int(abs(x)>3)+int(x==-2)-int(posmod(x*11+y*5,17)==0)
				dot(mid+Vector2(x,0),cloth[clampi(tone_index,0,4)])
		segment(hip,shoulder,4.,cloth,FABRIC,false,.90)
		segment(shoulder,neck,2.1,cloth,FABRIC,false,.66)
		for x in range(-3,4):dot(hip+Vector2(x,-1),BOOTS[2 if x<0 else 1],LEATHER)
		if fore.y>=-.4:dot(hip+Vector2.UP+f,WOOD[2],LEATHER)
	segment(neck,head,1.7,skin,FLESH,false,.8)
	var style:=str(look.get("hairstyle","thinning"))
	var face:Vector2=death.death_head_fore
	if LongHair.STYLES.has(style) and not headwear_covers_hair():
		LongHair.front_drape(pixels,relief,ANCHOR,(head+Vector2.DOWN).round(),face,style,look.hair_color,0.,shoulder+f*1.75,hip+f*1.35)
	if not Headwear.covers_face(look):head_plate(head,face,skin)
	Headwear.paint(self,head,shoulder,face)
	paint_beard(head,face)
	if death.has("bow"):
		Devotion.warp(pixels,relief,ANCHOR,death.bow,false,true)
		var box:=Rect2i(Vector2i.ZERO,pixels.get_size())
		var upper_ink:=pixels
		var upper_mat:=relief
		pixels=base_ink;relief=base_mat
		segment(Vector2(death.bow.dst_torso),Vector2(death.bow.dst_neck),1.55,skin,FLESH,false,.88)
		pixels=upper_ink;relief=upper_mat
		base_ink.blit_rect_mask(pixels,pixels,box,Vector2i.ZERO)
		base_mat.blit_rect_mask(relief,pixels,box,Vector2i.ZERO)
		pixels=base_ink;relief=base_mat
	for side:int in [-near,near]:
		if front[side]:paint_death_arm(death.rest_arms[side],cloth,skin,false)

func paint_death_arm(a:Dictionary,cloth:Array,skin:Array,far:bool)->void:
	clothing_arm(a.shoulder,a.elbow,a.wrist,cloth,far)
	var wrist:Vector2=a.wrist
	segment(wrist,wrist+Vector2.DOWN*.75,.90,skin,FLESH,far)
