extends "res://iron_rig.gd"

## Studio-only female body/dress. Same native texel pitch and foot anchor as
## the male IronRig; intentionally no armor, combat, or inventory integration.
const MOTIONS := {"Idle":4,"Walk":8,"Pray":1,"Sit":1,"SignCross":20,"KneelingCross":20,"Prostration":17,"Fall":16}
const Devotion=preload("res://devotional_pose.gd")
const LongHair = preload("res://long_hair_art.gd")
const GarmentArt = preload("res://garment_art.gd")
const FineArt=preload("res://fine_cloth_art.gd")
const NaturalCloth = preload("res://natural_cloth.gd")
const DRESS_SWATCHES := NaturalCloth.SWATCHES
# Outfit registry is distinct from the female skeleton/skin/hair body type.
# Future garments can supply their own bodice, hem and sleeve painter.
const GARMENTS := {"medieval_dress":"Medieval dress","fine_dress":"Fine dress","nun_habit_brown":"Nun habit: brown","nun_habit_white":"Nun habit: white","nun_habit_black":"Nun habit: black"}
const VEIL_SWATCHES := NaturalCloth.SWATCHES
const HeadwearArt = preload("res://female_headwear_art.gd")
const DecorativeHat=preload("res://decorative_hat_art.gd")
const BeekeeperArt = preload("res://beekeeper_art.gd")
const APRON_MAT := Color(.019,.31,.015,1.)
const VEIL_MAT := Color(.021,.34,.018,1.)
const COWL_MAT := Color(.024,.32,.008,1.)
const VEIL_LINING_MAT := Color(.018,.31,.038,1.)
const PENDANT_MAT := Color(.16,.51,.08,1.)
const SKIN := [Color("c19d81"),Color("986747"),Color("644334")]
const LINEN := [Color("665d50"),Color("877c69"),Color("a99d84"),Color("c9bca1"),Color("e1d3b6")]
const SHOE := [Color("302a24"),Color("514335"),Color("725c46")]
const BELT := [Color("3c2923"),Color("78523a"),Color("ad8452")]
const CLOTH_MAT := Color(.018,.28,0.,1.)
const SKIN_MAT := Color(.025,.43,0.,1.)
const LEATHER_MAT := Color(.032,.4,0.,1.)
const BUCKLE_MAT := Color(.15,.55,.09,1.)
# Distinct directional native head plates, using same skin/hair palette and
# familiar seven-texel head scale. Loose, dark shoulder-length hair.
const FACE_FRONT := [
	"..hhh..",
	".hHHHh.",
	"hHHhHhh",
	"h33232h",
	"h21312h",
	"h22222h",
	"h.121.h",
	"h..1..h",
	"H.....h",
]
const FACE_SIDE := [
	"..hhh..",
	".hHHHh.",
	"hHHh33h",
	"hHHh333.",
	"hHHh2133",
	"hHh2222.",
	"hHh.121.",
	"hh..11..",
	"Hh......",
]
const FACE_QUARTER := [
	"..hhh..",
	".hHHHh.",
	"hHHHh3h",
	"hHh3323",
	"hHh2123",
	"hHh2222",
	"hh.121.",
	"hh..1..",
	"Hh.....",
]
const FACE_BACK := [
	"..hhh..",
	".hHHHh.",
	"hHHHHhh",
	"hHhHHhh",
	"hHhHHhh",
	"hHhHhhh",
	"hHhHhhh",
	"hHhhHhh",
	".hh.hhh",
	".h...h.",
]
const CynocephalusArt=preload("res://cynocephalus_art.gd")
const CapeArt=preload("res://cape_art.gd")
const CloakArt=preload("res://cloak_art.gd")
var look := {"skin":0,"hair":true,"hairstyle":"shoulder","hair_color":Color("50392b"),"garment":"medieval_dress","cloth":Color("793b46"),
	"apron":false,"cape":"","cape_color":CapeArt.DEFAULT_DYE,"cloak_color":CloakArt.DEFAULT_DYE,"hood":"","hood_color":Color("625040"),"veil":false,"veil_color":Color("393735"),"headwear":"","headwear_color":Color("793b46"),"decorative_hat_color":DecorativeHat.DEFAULT_DYE}
var pixels := Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var relief := Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var art: ImageTexture
var spec: ImageTexture
var last: Array = []
var j: Dictionary={}
var primary := ""
var sweep_pigments: Image
var apron_overlay:Dictionary={}
var dress_pigment:=Color.WHITE

func _init() -> void:
	super()
	modular=true
	origin=ANCHOR
	sheet=pixels
	surface=relief
	sweep_pigments=pixels.duplicate()
	art=ImageTexture.create_from_image(pixels)
	spec=ImageTexture.create_from_image(relief)

func fine_pixels() -> Image:
	var result := pixels.duplicate() as Image
	result.resize(288,324,Image.INTERPOLATE_NEAREST)
	return result

func render(clip:String,frame:int,heading:int,_clock:float=0.,_aim:=Vector2.ZERO,_settle:=1.,_build_charge_wake:=true) -> bool:
	if not MOTIONS.has(clip):
		clip="Idle"
		frame=0
	frame=posmod(frame,int(MOTIONS[clip]))
	heading=posmod(heading,8)
	var state: Array=[clip,frame,heading,look.hash()]
	if state==last:
		return false
	last=state
	pixels.fill(Color.TRANSPARENT)
	relief.fill(Color.TRANSPARENT)
	if clip=="Fall":
		dress(fall_joints(frame,heading*2,true))
	elif clip in [Devotion.KNEEL_SIGN,Devotion.PROSTRATION]:
		var joints:=rest_joints("Pray",0,heading*2)
		joints.clip=clip
		joints.frame=frame
		dress(joints)
	elif clip=="Pray":
		dress(rest_joints(clip,frame,heading*2))
	elif clip=="Sit":
		dress(lap_joints(frame,heading*2))
	else:
		pose(clip,frame,heading*2)
	if clip=="Fall":Devotion.clean_death_fragments(pixels,relief)
	art.update(pixels)
	spec.update(relief)
	return true

# Relaxed heel-sit uses two folded legs, rather than the male's planted
# support hand and extended leg. Retain the native kneeling ground points
# while lowering the weight and resting both hands together on the lap.
func lap_joints(frame:int,heading:int)->Dictionary:
	var pose:=rest_joints("Pray",frame,heading)
	pose.clip="Sit"
	pose.seated=true
	for key in ["hip","torso","neck"]: pose[key]=Vector2(pose[key])+Vector2.DOWN*1.5
	var t:=Vector2(pose.torso)+Vector2.DOWN
	var fore:=Vector2(pose.fore)
	var r:=Vector2(pose.right)
	var gf:=fore*Vector2(1.,.51)
	var gr:=r*Vector2(1.,.51)
	pose.palms=t+Vector2.DOWN*8.6+gf*3.1
	for side:int in [-1,1]:
		var shoulder:=t+Vector2(r.x*3.65-fore.x*1.35,r.y*1.16)*side
		var elbow:=t+gr*side*4.4+gf*.8+Vector2.DOWN*5.2
		var wrist:=Vector2(pose.palms)+gr*side*1.15
		pose.rest_arms[side]={"shoulder":shoulder,"elbow":elbow,"wrist":wrist}
	return pose

func dot(at:Vector2,c:Color,mat:=CLOTH_MAT)->void:
	var q:=ANCHOR+Vector2i(at.round())
	pixels.set_pixelv(q,c)
	relief.set_pixelv(q,mat)

func tinted(base:Color,level:int)->Color:
	return NaturalCloth.shade(base,level,NaturalCloth.DRESS_RATES)

func is_nun()->bool:
	return str(look.get("garment","")).begins_with("nun_habit")


func is_fine()->bool:
	return look.garment==FineArt.DRESS

func cloth_at(level:int)->Color:
	if is_nun():
		return GarmentArt.shade(GarmentArt.resolved_habit(str(look.garment).trim_prefix("nun_"),look.get("habit_color","brown")),level)
	return tinted(dress_pigment,level)

func segment(a:Vector2,b:Vector2,width:float,ramp:Array,far:bool,mat:Color,end_width:float=-1.)->void:
	# Pixel-space capsule with broad cloth planes and a shaded, stepped edge;
	# all colors are native solid texels, not a resampled limb texture.
	var d:=b-a
	var max_width:=maxf(width,end_width)
	var minp:=Vector2i((a.min(b)-Vector2.ONE*max_width).floor())
	var maxp:=Vector2i((a.max(b)+Vector2.ONE*max_width).ceil())
	for y in range(minp.y,maxp.y+1):
		for x in range(minp.x,maxp.x+1):
			var p:=Vector2(x,y)
			var k:=clampf((p-a).dot(d)/maxf(d.length_squared(),.01),0.,1.)
			var off:=p-(a+d*k)
			var radius:=lerpf(width,end_width,k) if end_width>0. else width*(1.-.15*k)
			if off.length()>radius: continue
			var light:=Vector2(-.8,-.4).dot(off)/maxf(radius,.1)
			var level:=clampi(2+roundi(light*1.4)-int(far)-int(off.length()>radius-.42),0,ramp.size()-1)
			if posmod(x*11+y*7,19)==0: level=maxi(0,level-1)
			dot(p,ramp[level],mat)

func skin_ramp()->Array:
	var base:Color=SKIN[clampi(int(look.skin),0,2)]
	return [tinted(base,0),tinted(base,1),tinted(base,2),tinted(base,3),tinted(base,4)]

func face_plate(n:Vector2,fore:Vector2,covered:bool=false)->void:
	var rows:Array=FACE_FRONT
	if fore.y<-.4: rows=FACE_BACK if absf(fore.x)<.4 else FACE_BACK
	elif absf(fore.x)>.95: rows=FACE_SIDE
	elif absf(fore.x)>.35: rows=FACE_QUARTER
	var flip:=1 if fore.x>=0 else -1
	var skin:=skin_ramp()
	for y in rows.size():
		var row:String=rows[y]
		for x in row.length():
			var ch:=row[x]
			if ch==".": continue
			var p:=n+Vector2(float((x-3)*flip),y-4)
			if ch in ["h","H"]:
				if (not look.hair or covered) and y<=6 and x>=1 and x<=5:
					dot(p,skin[2 if ch=="h" else 3],SKIN_MAT)
			else:
				dot(p,skin[int(ch)],SKIN_MAT)
	# Brow/nose/chin shape on profile/diagonal plates, painted one pixel at
	# the same scale as the base face; no lipstick or exaggerated makeup.
	if fore.y>=-.4:
		if absf(fore.x)>.35:
			dot(n+Vector2(2*flip,0),skin[0],SKIN_MAT)
		else:
			dot(n+Vector2(-1,0),skin[0],SKIN_MAT)
			dot(n+Vector2(1,0),skin[0],SKIN_MAT)

func draw_shoes(standing:bool,fore:Vector2,right:Vector2,gait:float)->void:
	for side:int in [-int(j.near),int(j.near)]:
		var p:Vector2
		if standing:
			var stride:=fore*Vector2(1.,.51)*gait*3.1*side
			p=Vector2(0,-.8)+right*Vector2(1.,.51)*2.65*side+stride
			if j.get("walk",false):
				p.y-=maxf(0.,float(side)*cos(float(j.frame)*TAU/8.))*1.6
		else:
			p=Vector2(j.rest_legs[side].toe)
		if standing:
			p.y=clampf(p.y,-2.5,.4)
		var toe:=p+fore*Vector2(1.,.51)*1.25
		# The native ankle attaches to the garment so no detached shoe pixels
		# can appear below the stride; only the foremost toe escapes the hem.
		segment(p+Vector2.UP*1.4,p,.78,[SHOE[0],SHOE[1],SHOE[2]],side!=j.near,LEATHER_MAT)
		segment(p,toe,.9,[SHOE[0],SHOE[1],SHOE[2]],side!=j.near,LEATHER_MAT)

func bodice_span(fore:Vector2,y:int)->Vector2i:
	var row:=y+3
	var widths:=[2,3,4,4,4,4,3,3,3,2,2,3]
	var profile:=absf(fore.x)>.9
	var rear:=fore.y<-.4
	var half_w:int=widths[clampi(row,0,widths.size()-1)]-int(profile and row in [1,2,3,4,5,6])
	var projection:=0 if rear else roundi(absf(fore.x)*(1.55 if row==4 else 1. if row in [3,5,6] else 0.))
	return Vector2i(-half_w-projection*int(fore.x<-.25),half_w+projection*int(fore.x>.25))


func bodice(torso:Vector2,fore:Vector2)->void:
	# Narrow waist, rounded bust and softly sloping shoulders. Profile
	# silhouette is asymmetrical toward chest, not a mirrored male tunic.
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)>.9

	var widths:=[2,3,4,4,4,4,3,3,3,2,2,3]
	var shift:=fore.x
	var neckline_mid:=roundi(shift*(2. if profile else 1.4))
	var flesh:=skin_ramp()
	for row in widths.size():
		var y:=row-3
		var span:=bodice_span(fore,y)
		var left:=span.x
		var right_edge:=span.y
		# Rear quarter views project a shallower thorax than the straight back.
		# Remove one native dress column on the far back edge, not the
		# head, hair, sleeve or hem. Keep the frontal and north plates intact.
		var actual_facing:=Vector2(j.get("fore",fore))
		if rear and absf(actual_facing.x)>.35 and y>=-2 and y<=5:
			if actual_facing.x>0.: left+=1
			else:right_edge-=1
		for x in range(left,right_edge+1):
			var side_edge:=x==left or x==right_edge
			var level:=2-int(side_edge)+int(x==-1 and row>1)-int(x>=2)
			if row in [3,4] and not rear:
				# Two broad curved highlights in frontal pose, a single forward
				# volume in profile, meeting in a subdued fabric fold.
				var cx:=roundi(shift*2.)
				if absf(shift)<.55:
					if abs(x-cx)==1 or abs(x-cx)==2: level+=1
					if x==cx: level-=1
				elif (x*signf(shift))>=.5: level+=1
			if row in [6,7] and not rear and x*shift>=0: level-=1
			if posmod(x*13+row*7,23)==0: level-=1
			dot(torso+Vector2(x,y),cloth_at(level))
			# Ordinary dress has an open, slightly lowered square neckline.
			# Real skin continues from throat into the upper chest; a single
			# dress-pigment row closes the neckline beneath it. The monastic
			# habit keeps its established covered bodice unchanged.
			if not is_nun():
				var aperture:=1 if rear or profile or y<=-2 else 2
				var exposed:=y<=(-2 if rear else -1 if profile else 0)
				if exposed and absi(x-neckline_mid)<=aperture:
					var light:=clampi(2+int(x<neckline_mid)-int(x>neckline_mid and y==0),1,3)
					dot(torso+Vector2(x,y),flesh[light],SKIN_MAT)
				elif not rear and y==(0 if profile else 1) and absi(x-neckline_mid)<=(1 if profile else 2):
					dot(torso+Vector2(x,y),cloth_at(2+int(x<neckline_mid)-int(x>neckline_mid)))
				if is_fine():
					var end_row:=(-1 if rear else 0 if profile else 1)
					var opening:=1 if rear or profile or y<=-2 else 2
					var rim:=((y==end_row and absi(x-neckline_mid)<=opening) or (y<end_row and absi(x-neckline_mid)==opening+1))
					if rim:FineArt.dot(pixels,relief,ANCHOR,torso+Vector2(x,y),2+int(x<neckline_mid)-int(x>neckline_mid))
	# At true side-on angles the fabric lies over the actual shoulder,
	# not low behind the throat. Two native shoulder cells raise the rear
	# collar by one texel while preserving the forward exposed neck.
	if profile and not is_nun():
		var flip:=signf(shift)
		dot(torso+Vector2(-flip,-4),cloth_at(2))
		dot(torso+Vector2(-flip*2.,-3),cloth_at(3))
	# The leather belt belongs to the ordinary dress. A monastic habit
	# uses a visibly knotted rope in the same position instead.
	if is_nun():
		paint_rope(torso,fore)
	else:
		var belt_y:=torso.y+6
		var buckle_x:=torso.x+roundf(shift*2.2)
		for x in range(-2,3):
			dot(Vector2(torso.x+x,belt_y),BELT[1 if x<=0 else 0],LEATHER_MAT)
		if is_fine():
			for x in range(-2,3):FineArt.dot(pixels,relief,ANCHOR,Vector2(torso.x+x,belt_y),2-int(x>0))
		if not rear:
			dot(Vector2(buckle_x,belt_y),FineArt.gold(3) if is_fine() else BELT[2],BUCKLE_MAT)
			dot(Vector2(buckle_x,belt_y+1),FineArt.gold(0) if is_fine() else BELT[0],LEATHER_MAT)

func skirt_fold(x:int,y:int,width:float,phase:float,fore:Vector2)->Color:
	# Broad draped pleats taper toward the waist. Texture noise tracks the
	# cloth instead of flickering independently at every animation frame.
	var u:=float(x)/maxf(width,1.)
	var k:=x+roundi(fore.x*1.3)+roundi(phase*smoothstep(8.,20.,float(y))*.65)
	var val:=2-int(u>.3)+int(u<-.55)
	var ridge:=posmod(k+int(floor(y*.18)),5)
	if ridge==0: val-=1
	if ridge==1 and y%5!=4: val+=1
	if absf(u)>.87: val-=1
	if posmod(k*13+y*7,29)==0: val-=1
	return cloth_at(val)

func standing_skirt(torso:Vector2,fore:Vector2,gait:float)->void:
	var waist:=torso+Vector2(0,6)
	# Floor length follows bob/stride without stretching the image; both
	# native shoes are painted first and at most their tips show.
	var base_y:=-1.2+fore.y*.4
	var h:=maxi(10,roundi(base_y-waist.y))
	var edge:Dictionary={}
	for y in range(1,h+1):
		var t:=float(y)/h
		var width:=lerpf(2.4,6.6 if absf(fore.x)<.95 else 5.2,smoothstep(0.,1.,t))
		var sway:=fore.x*gait*1.15*t + .45*sin(t*PI)*gait
		var cx:=waist.x+roundf(sway)
		for x in range(-ceili(width),ceili(width)+1):
			if absf(x)>width+.1: continue
			# Asymmetric tiny notches in the hem, no floating cloth fragments.
			if y==h and (absf(x)>width-1. or (posmod(x+2,7)==0 and gait>.2)): continue
			var p:=Vector2(cx+x,waist.y+y)
			dot(p,skirt_fold(x,y,width,gait,fore))
			if y==h-1 and posmod(x,5)==1: dot(p,cloth_at(1))
			if is_fine() and y>=h-2:edge[roundi(p.x)]=p
	# Trace the actual outer hem after rasterizing gait notches; the
	# ribbon follows the stair-stepped cloth rather than a detached line.
	if is_fine():
		for px:int in edge:
			var delta:=px-roundi(waist.x)
			FineArt.dot(pixels,relief,ANCHOR,edge[px],2+int(delta<0)-int(delta>2)-int(posmod(delta,5)==1))

func death_shoes()->void:
	for side:int in [-int(j.near),int(j.near)]:
		var leg:Dictionary=j.rest_legs[side]
		var heel:=Vector2(leg.ankle)
		var toe:=Vector2(leg.toe)
		segment(heel,toe,1.25,SHOE,side!=j.near,LEATHER_MAT,.85)

func kneeling_skirt(torso:Vector2,fore:Vector2,right:Vector2)->void:
	var waist:=torso+Vector2(0,6)
	var death:bool=j.get("death",false)
	if death and j.has("bow"):waist=Vector2(j.bow.dst_hip)
	var gf:=fore*Vector2(1.,.51)
	var gr:=right*Vector2(1.,.51)
	# Draped weight flows across bent thighs, both knees and tucked heels.
	# Construct a native silhouette around the actual resting skeleton.
	var points:=PackedVector2Array([waist+Vector2(-3,0),waist+Vector2(3,0)])
	for s:int in [-1,1]:
		var leg_data:Dictionary=j.rest_legs[s]
		var knee:=Vector2(leg_data.knee)
		var ankle:=Vector2(leg_data.ankle)
		var toe:=Vector2(leg_data.toe)
		points.append(knee+gr*s*1.8+Vector2(0.,1.5))
		points.append(knee+gf*2.+Vector2(0.,1.))
		points.append(ankle+gr*s*2.2+Vector2(0.,1.6))
		points.append(toe-gf*-.5+gr*s*1.2+Vector2(0.,.4))
	var polygon:=Geometry2D.convex_hull(points)
	var bounds:=Rect2(Vector2(-14,roundi(waist.y)),Vector2(28,4-roundi(waist.y)))
	if death:
		bounds=Rect2(polygon[0],Vector2.ZERO)
		for point:Vector2 in polygon:bounds=bounds.expand(point)
	for y in range(floori(bounds.position.y),ceili(bounds.end.y)+1):
		for x in range(floori(bounds.position.x),ceili(bounds.end.x)+1):
			var p:=Vector2(x,y)
			if not Geometry2D.is_point_in_polygon(p,polygon): continue
			var width:=maxf(3.,7.8-absf(y)*.34) if not death else 7.
			var val:=skirt_fold(x-roundi(waist.x),y-roundi(waist.y),width,0.,fore)
			if y>0 and posmod(x+2,4)!=0: val=val.darkened(.16)
			dot(p,val)
	# Sloping pleat over the knee to ground, tied to the front of the pose.
	for s:int in [-1,1]:
		var k:Vector2=j.rest_legs[s].knee
		var p:=waist.lerp(k,.64)
		for i in 3:
			var v:=p.lerp(k,float(i)/3.)
			if Geometry2D.is_point_in_polygon(v,polygon): dot(v,cloth_at(3 if s==j.near else 1))
	if is_fine():
		# Trace the visible ground-facing edge of the draped skirt after
		# the pleats. No floating edging beyond the existing convex hull.
		for y in range(floori(bounds.position.y)+1,ceili(bounds.end.y)+1):
			for x in range(floori(bounds.position.x),ceili(bounds.end.x)+1):
				var p:=Vector2(x,y)
				if Geometry2D.is_point_in_polygon(p,polygon) and (y==4 or not Geometry2D.is_point_in_polygon(p+Vector2.DOWN,polygon)):
					FineArt.dot(pixels,relief,ANCHOR,p,2+int(x<roundi(waist.x))-int(x>roundi(waist.x)+2))

func dress_arm(side:int,torso:Vector2,fore:Vector2,right:Vector2,resting:bool,far:bool,distal_only:=false)->void:
	var shoulder:Vector2
	var elbow:Vector2
	var wrist:Vector2
	var cardinal:=absf(fore.x)<.01
	if j.has("gesture") or (resting and j.seated):
		var arm_data:Dictionary=j.rest_arms[side]
		shoulder=Vector2(arm_data.shoulder)
		elbow=Vector2(arm_data.elbow)
		wrist=Vector2(arm_data.wrist)
	elif cardinal:
		# N/S directly face a plane: solve both limbs in an exactly paired
		# local coordinate system, independent of the near/far draw order.
		var screen_side:=signf(right.x)*float(side)
		var gf:=Vector2(0.,signf(fore.y)*.51)
		var pivot:=torso.round()
		shoulder=pivot+Vector2(screen_side*3.9,0.)
		if resting:
			elbow=pivot+Vector2(screen_side*4.5,4.8)+gf*1.6
			wrist=Vector2(j.palms)+Vector2(screen_side*.75,1.3)
		else:
			var swing:float=-float(j.gait)*side
			elbow=shoulder+Vector2(screen_side*.6,5.)+gf*swing*1.6
			wrist=elbow+Vector2(screen_side*.4,4.)+gf*swing*2.1
	elif resting:
		var arm_data:Dictionary=j.rest_arms[side]
		shoulder=torso+Vector2(right.x*3.65-fore.x*1.35,right.y*1.16)*side
		elbow=Vector2(arm_data.elbow).lerp(shoulder,.14)
		wrist=Vector2(arm_data.wrist)
	else:
		var offset:=Vector2(right.x*3.9-fore.x*1.45,right.y*1.15)
		var swing:float=-float(j.gait)*side
		var gf:=fore*Vector2(1.,.51)
		shoulder=torso+offset*side
		elbow=shoulder+Vector2(right.x*.6*side,5.)+gf*swing*1.6
		wrist=elbow+Vector2(right.x*.4*side,4.)+gf*swing*2.1
	if is_nun():
		var ramp: Array=[]
		for level in range(5): ramp.append(cloth_at(level))
		# Slim upper sleeve, bell-shaped cuff. Same solved elbow and wrist
		# as the dress; no loose disconnected sleeve cells.
		if not distal_only:segment(shoulder,elbow,1.7,ramp,far,CLOTH_MAT,1.55)
		segment(elbow,wrist,1.55,ramp,far,CLOTH_MAT,2.48)
		var cuff_axis:=elbow.direction_to(wrist).orthogonal()
		dot(wrist+cuff_axis*1.6,cloth_at(3 if not far else 2))
		dot(wrist-cuff_axis*1.6,cloth_at(1))
	else:
		# Fine dress sleeves use the same shaded wool as the bodice and skirt.
		# The ordinary dress retains its fixed white linen sleeves.
		var sleeve_ramp:Array=NaturalCloth.ramp(dress_pigment,NaturalCloth.DRESS_RATES) if is_fine() else LINEN
		if not distal_only:segment(shoulder,elbow,1.55,sleeve_ramp,far,CLOTH_MAT)
		segment(elbow,wrist,1.36,sleeve_ramp,far,CLOTH_MAT)
		if is_fine():FineArt.cuff(pixels,relief,ANCHOR,elbow,wrist,far,false,1.35,true)
	if j.has("gesture"):
		var tip:=wrist+Vector2(j.fore)*Vector2(1.,.51)*1.25
		if j.clip in [Devotion.SIGN,Devotion.KNEEL_SIGN] and side==1:tip=wrist+Vector2.UP*1.6
		segment(wrist,tip,.88,skin_ramp(),far,SKIN_MAT)
	elif not resting:
		segment(wrist,wrist+Vector2(0.,1.),.88,skin_ramp(),far,SKIN_MAT)

func palms(fore:Vector2)->void:
	var p:Vector2=j.palms
	var skin:=skin_ramp()
	if j.seated:
		var gr:=Vector2(j.right)*Vector2(1.,.51)
		for side:int in [-int(j.near),int(j.near)]:
			var wrist:=Vector2(j.rest_arms[side].wrist)
			segment(wrist,p-gr*side*.8,.82,skin,side!=j.near,SKIN_MAT)
		dot(p+Vector2.LEFT*.55,skin[3],SKIN_MAT)
		return
	# Two ungloved joined hands rise in front of her while praying.
	for side:int in [-1,1]:
		var wrist:Vector2=j.rest_arms[side].wrist
		segment(wrist,p+Vector2(0,1.0),.7,skin,side!=j.near,SKIN_MAT)
	segment(p+Vector2(0,1.),p+Vector2(fore.x*.65,-2.8),.9,skin,false,SKIN_MAT)
	dot(p+Vector2(-1.,-.8),skin[2],SKIN_MAT)

func dress(joints:Dictionary)->void:
	dress_pigment=NaturalCloth.finish(look.cloth,is_fine())
	j=joints
	var fore:Vector2=j.fore
	var right:Vector2=j.right
	var resting:bool=j.get("rest",false)
	# Shorter adult stature is authored in the rig, never by scaling the image.
	# Shorten the legs under the floor-length dress and keep the original
	# head, shoulder, and limb texel pitch. Kneeling already folds the legs.
	if not resting:
		for key in ["hip","torso","neck"]: j[key]=Vector2(j[key])+Vector2.DOWN*4.
	var torso:Vector2=j.torso+Vector2.DOWN
	var neck:Vector2=j.neck+Vector2.DOWN*1.25
	if j.clip=="Idle":
		# Four deliberately distinct stationary breathing poses: head
		# rises first, shoulders follow, and head settles before the
		# shoulders. Each displacement is at most one native pixel;
		# the two shoe anchors and skirt ground line never move.
		var frame:int=j.frame
		torso.y-=1. if frame in [2,3] else 0.
		neck.y-=(1. if frame in [1,2] else 0.)+(1. if frame==2 else 0.)
	if Devotion.FEMALE_CLIPS.has(j.clip) and not (j.clip==Devotion.PROSTRATION and j.frame in [0,16] or j.clip==Devotion.KNEEL_SIGN and j.frame in [0,19]):
		j.gesture=true
		j.rest_t=1. if resting else 0.
		if j.clip==Devotion.PROSTRATION:
			j.bow=Devotion.bow_geometry(j,torso,neck,true)
			j.rest_arms=j.bow.arms
		else:j.rest_arms=Devotion.sign_arm(j,torso,neck,true)
	# Both wool habits and the everyday dress share the solved feminine
	# body. The habit changes its native fabric planes, sleeves and rope.
	paint_medieval_dress(torso,neck,fore,right,resting)

func paint_medieval_dress(torso:Vector2,neck:Vector2,fore:Vector2,right:Vector2,resting:bool)->void:
	var far:int=-int(j.near)
	var near_side:int=int(j.near)
	var cardinal:=absf(fore.x)<.01
	var rear:=fore.y<-.4
	var canine:=CynocephalusArt.active(look)
	var cloak:=CloakArt.active(look)
	var cloak_raised:=CloakArt.raised(look)
	var headwear:="" if canine else str(look.get("headwear",""))
	if headwear.is_empty() and not canine and str(look.get("head","")) in DecorativeHat.IDS:headwear=look.head
	var decorative:bool=headwear in DecorativeHat.IDS and not cloak_raised
	var crowned:=headwear in ["hennin","embroidered_cap"] and not cloak_raised
	var beekeeper:=headwear=="beekeeper_hat"
	var hood:="" if canine or crowned or cloak else str(look.get("hood",""))
	if decorative and (headwear=="golden_crown" or hood!="hood_down"):hood=""
	var raised:=hood=="hood_up"
	var veiled:=not canine and not crowned and not decorative and not beekeeper and not cloak_raised and bool(look.get("veil",false))
	var free_hair:bool=look.hair and not canine and not raised and not cloak_raised and not veiled and not crowned and not beekeeper
	# The CapeArt skeleton follows shortened or resting female joints.
	var cape_j:=j.duplicate()
	cape_j.torso=torso
	cape_j.neck=neck
	if cloak:cape_j.cloak_shoulders=female_shoulders(torso,fore,right,resting)
	var gesture:=j.has("gesture")
	var bow:=j.has("bow")
	var death:bool=j.get("death",false)
	var head_fore:Vector2=j.death_head_fore if death else Vector2.UP if bow and j.bow.bend>.65 and fore.y>.3 else fore
	var down_face:=head_fore!=fore
	var front_r:=Devotion.sign_arm_front(j,1) if gesture else right.y>.25 or fore.y>.3
	var front_l:=Devotion.sign_arm_front(j,-1) if gesture else right.y<-.25 or fore.y>.3
	var lower_color:Image
	var lower_material:Image
	if gesture:
		# Grounded far arms and skirt first; the flexed torso is sampled
		# separately so its lower hem never drags either planted foot.
		if not front_r:dress_arm(1,torso,fore,right,resting,true)
		if not front_l:dress_arm(-1,torso,fore,right,resting,true)
		if bow:
			if death:death_shoes()
			else:draw_shoes(false,fore,right,0.)
			kneeling_skirt(torso,fore,right)
			lower_color=pixels
			lower_material=relief
			pixels=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
			relief=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
	if not bow and fore.y>.3:
		if cloak:CloakArt.back(pixels,relief,ANCHOR,cape_j,look,true)
		else:CapeArt.drape(pixels,relief,ANCHOR,cape_j,look,true)
	# Hair descends away from the face. In front and profile views it is
	# solved behind the shoulder/torso; the cap is applied at head depth.
	if free_hair and not rear: paint_female_hair_back(neck,fore)
	if not bow:
		if death:death_shoes()
		else:draw_shoes(not resting,fore,right,float(j.gait))
	# Both N/S arms are the same depth and must not occlude one another or
	# be clipped under only one edge of the bodice.
	var seated_rear:bool=resting and bool(j.seated) and rear
	if not gesture and (not cardinal or seated_rear): dress_arm(far,torso,fore,right,resting,true)
	if not gesture and seated_rear: dress_arm(near_side,torso,fore,right,resting,false)
	if resting and rear and not gesture: palms(fore)
	if not bow:
		if resting and (not death or float(j.rest_t)>.4): kneeling_skirt(torso,fore,right)
		else: standing_skirt(torso,fore,float(j.gait))
	segment(torso+Vector2(0,-2),neck+Vector2(0,2),1.35,skin_ramp(),false,SKIN_MAT)
	# Reuse the north-facing back of the bodice for both rear diagonals.
	bodice(torso,Vector2.UP if rear or down_face else fore)
	if look.get("apron",false) and not down_face:
		paint_apron(torso,fore,resting)
	if not gesture and cardinal and not seated_rear: dress_arm(far,torso,fore,right,resting,true)
	if not gesture and not seated_rear: dress_arm(near_side,torso,fore,right,resting,false)
	# Her walking arms swing beside/behind the frontal apron plane. Keep
	# the exact garment-solved pixels over the projected walking sleeve;
	# only joined praying hands and foreground drape occlude the bib.
	if look.get("apron",false) and not resting:
		for p:Vector2i in apron_overlay:
			pixels.set_pixelv(p,apron_overlay[p])
			relief.set_pixelv(p,APRON_MAT)
	if cloak:
		if not bow and fore.y<=.3:CloakArt.back(pixels,relief,ANCHOR,cape_j,look,true)
		if gesture and not bow:
			if front_l:dress_arm(-1,torso,fore,right,resting,false)
			if front_r:dress_arm(1,torso,fore,right,resting,false)
		CloakArt.front(pixels,relief,ANCHOR,cape_j,look,true)
		# The sleeves emerge from under the pinned shoulder drape, not
		# over it. Only the solved forearms and hands can cross the cloth.
		if not gesture and not rear:
			if cardinal or front_l:dress_arm(-1,torso,fore,right,resting,false,true)
			if cardinal or front_r:dress_arm(1,torso,fore,right,resting,false,true)
	else:
		if not bow and fore.y<=.3:CapeArt.drape(pixels,relief,ANCHOR,cape_j,look,true)
		CapeArt.collar(pixels,relief,ANCHOR,cape_j,look,true)
	if not hood.is_empty():
		paint_cowl_cape(torso,neck,fore,right,resting,hood=="hood_down",look.hood_color)
	if canine:CynocephalusArt.paint(pixels,relief,ANCHOR,neck,head_fore)
	elif not beekeeper:face_plate(neck,head_fore,raised or cloak_raised or veiled or crowned)
	if crowned: HeadwearArt.paint(self,headwear,neck,torso,head_fore,look.get("headwear_color",Color("793b46")))
	if raised: paint_cowl_head(neck,head_fore,look.hood_color,beekeeper)
	if beekeeper and not cloak_raised:BeekeeperArt.paint(pixels,relief,ANCHOR,neck,head_fore,raised,true)
	# Rear views see the drape on the back of the dress. Front/side
	# drapes were painted behind the body, never as two chest strands.
	if free_hair:
		if rear and not cloak: paint_female_hair_back(neck,fore,torso+Vector2(-fore.x*1.35,-2.),Vector2(j.hip)+Vector2(-fore.x*.8,0.))
		LongHair.cap(pixels,relief,ANCHOR,neck.round(),head_fore,look.hair_color)
	if decorative:
		DecorativeHat.paint(pixels,relief,ANCHOR,neck,head_fore,headwear,look.get("decorative_hat_color",DecorativeHat.DEFAULT_DYE))
	if veiled:
		paint_veil(torso,neck,head_fore,right,resting,raised,look.veil_color)
	if cloak_raised:CloakArt.hood(pixels,relief,ANCHOR,neck,head_fore,look,true)
	if is_nun() and not rear and not down_face and not cloak:
		paint_pendant(torso,fore)
	if resting and not rear and not gesture: palms(fore)
	if bow:
		Devotion.warp(pixels,relief,ANCHOR,j.bow,false,true)
		var upper_rect:=Rect2i(Vector2i.ZERO,pixels.get_size())
		if death:
			# The head pitches independently of the spine. Build the short
			# physical neck under the warped bodice/head plates, rather than
			# stretch the face or leave it hanging in the air.
			var upper_ink:=pixels
			var upper_mat:=relief
			pixels=lower_color;relief=lower_material
			var bodice_ramp:Array=[]
			for tone_index:int in range(5):bodice_ramp.append(cloth_at(tone_index))
			# The waist joins the bent ribs to the separately grounded
			# skirt, including frames where the hips twist onto one side.
			segment(Vector2(j.bow.dst_hip),Vector2(j.bow.dst_torso),2.15,bodice_ramp,false,CLOTH_MAT,1.20)
			var bridge:Array=skin_ramp()
			var bridge_material:=SKIN_MAT
			if raised or cloak_raised or veiled or crowned:
				bridge=NaturalCloth.ramp(look.hood_color if raised else look.cloak_color if cloak_raised else look.veil_color)
				bridge_material=CLOTH_MAT
			segment(Vector2(j.bow.dst_torso),Vector2(j.bow.dst_neck),1.45,bridge,false,bridge_material)
			pixels=upper_ink;relief=upper_mat
		if fore.y>.3:
			if cloak:CloakArt.back(lower_color,lower_material,ANCHOR,cape_j,look,true,false,false,-1)
			else:CapeArt.drape(lower_color,lower_material,ANCHOR,cape_j,look,true,false,false,-1)
		lower_color.blit_rect_mask(pixels,pixels,upper_rect,Vector2i.ZERO)
		lower_material.blit_rect_mask(relief,pixels,upper_rect,Vector2i.ZERO)
		if fore.y<=.3 or j.bow.bend>.15:
			if cloak:CloakArt.back(lower_color,lower_material,ANCHOR,cape_j,look,true,false,false,1)
			else:CapeArt.drape(lower_color,lower_material,ANCHOR,cape_j,look,true,false,false,1)
		pixels=lower_color
		relief=lower_material
	if gesture:
		if front_l:dress_arm(-1,torso,fore,right,resting,false,cloak and not bow)
		if front_r:dress_arm(1,torso,fore,right,resting,false,cloak and not bow)



func paint_rope(torso:Vector2,fore:Vector2)->void:
	var waist:=torso+Vector2(0,6)
	for x in range(-2,3):
		dot(waist+Vector2(x,0),GarmentArt.ROPE if posmod(x,3)!=1 else GarmentArt.ROPE_DARK)
	if fore.y<-.4: return
	var knot:=waist+Vector2(roundi(fore.x*1.6),0.)
	dot(knot,GarmentArt.ROPE)
	for y in range(1,5):
		dot(knot+Vector2(-1,y),GarmentArt.ROPE_DARK if y%2==0 else GarmentArt.ROPE)
		dot(knot+Vector2(1,y),GarmentArt.ROPE if y%2==0 else GarmentArt.ROPE_DARK)
	dot(knot+Vector2(-1,5),GarmentArt.ROPE)


func apron_dot(at:Vector2,level:int,strap:bool=false)->void:
	# Apron follows opaque body cloth and exact native row bounds. Thin
	# shoulder straps can legitimately cross the edge of bare skin.
	var p:=ANCHOR+Vector2i(at.round())
	if pixels.get_pixelv(p).a<=.0: return
	var existing:=relief.get_pixelv(p)
	if not strap and absf(existing.g-SKIN_MAT.g)<.012: return
	var pigment:Color=LINEN[clampi(level,0,4)]
	dot(at,pigment,APRON_MAT)
	apron_overlay[p]=pigment


func apron_skirt_span(waist:Vector2,fore:Vector2,resting:bool,y:int,mid:int,panel_width:int)->Vector2i:
	# Solve the same width and drift as the underlying standing skirt,
	# rather than painting a rectangle at a separately rounded origin.
	# During prayer use the contiguous native pixels of its folded skirt.
	var py:=roundi(waist.y+y)
	var left:=roundi(waist.x)-10
	var right:=roundi(waist.x)+10
	if not resting:
		var h:=maxi(10,roundi(-1.2+fore.y*.4-waist.y))
		var t:=float(y)/h
		var real_w:=floori(lerpf(2.4,6.6 if absf(fore.x)<.95 else 5.2,smoothstep(0.,1.,t))+.1)
		var sway:=fore.x*float(j.gait)*1.15*t + .45*sin(t*PI)*float(j.gait)
		var real_mid:=roundi(waist.x+roundf(sway))
		left=real_mid-real_w
		right=real_mid+real_w
	var best:=Vector2i(1,0)
	var best_score:=1e9
	for center in range(left,right+1):
		var l:=center-panel_width
		var rr:=center+panel_width
		if l<left or rr>right: continue
		var complete:=true
		for x in range(l,rr+1):
			var p:=ANCHOR+Vector2i(x,py)
			var mat:=relief.get_pixelv(p)
			complete=complete and pixels.get_pixelv(p).a>.0 and absf(mat.g-SKIN_MAT.g)>=.012
		if complete and absf(center-mid)<best_score:
			best_score=absf(center-mid)
			best=Vector2i(l,rr)
	if best.x>best.y and panel_width>0:
		return apron_skirt_span(waist,fore,resting,y,mid,panel_width-1)
	return best


func paint_apron(torso:Vector2,fore:Vector2,resting:bool)->void:
	apron_overlay.clear()
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)>.95
	var waist:=torso+Vector2(0,6)
	# A waist tape encircles the figure and meets in a small rear bow. No
	# white front panel mysteriously appears through the back of her gown.
	for x in range(-2,3):
		apron_dot(waist+Vector2(x,0),3 if x<1 else 2)
	if rear:
		for side in [-1,1]:
			for y in range(-2,6):
				var x:=roundi(float(side)*lerpf(2.,1.5,smoothstep(0.,5.,float(y))))
				apron_dot(torso+Vector2(x,y),2 if side>0 else 3,true)
		var knot:=waist+Vector2(roundi(-fore.x),0)
		for p in [Vector2(-1,0),Vector2(0,0),Vector2(1,0),Vector2(-1,1),Vector2(1,1),Vector2(-1,2),Vector2(1,2)]:
			apron_dot(knot+p,3 if p.x<1 else 2)
		return
	var flip:=signf(fore.x)
	var upper_mid:=roundi(fore.x*1.2)
	var chest_mid:=roundi(fore.x*2.7)
	# Upper apron expands over the actual bust plane (most noticeably
	# edge-on), then pulls back into a slim three-texel waist bib. It is
	# not allowed to extend outside the solved body silhouette.
	for y in range(1,6):
		var body:=bodice_span(fore,y)
		var width:=2 if y in [1,2] else 1
		var center:=chest_mid if y in [1,2] else upper_mid
		var row_l:=0
		var row_r:=0
		if profile:
			var end:=body.y if flip>0 else body.x
			var start:=end-int(flip)*(3 if y==1 else 2)
			row_l=mini(start,end)
			row_r=maxi(start,end)
		else:
			center=clampi(center,body.x+width,body.y-width)
			row_l=center-width
			row_r=center+width
		for x in range(row_l,row_r+1):
			var level:=3-int(x==row_r)-int(y==5)
			if y in [1,2] and x==row_l+1: level=4
			apron_dot(torso+Vector2(x,y),level)
	# Two one-pixel shoulder straps connect to the widened bust bib without
	# becoming an opaque cloth panel on the upper exposed neckline.
	for y in range(-2,1):
		for side in [-1,1]:
			if profile and side==int(flip): continue
			var x:=roundi(lerpf(float(upper_mid+side*2),float(chest_mid+side*2),float(y+2)/2.))
			if profile: x=int(flip)*(0 if y<0 else 1)
			apron_dot(torso+Vector2(x,y),3 if side<0 else 2,true)
	# Front rectangular fall from the waist to just above the knee; on
	# bent legs the same apron drapes over the front of the folded skirt.
	var length:=10 if not resting else 6
	var width:=1 if profile else 2
	for y in range(1,length+1):
		var t:=float(y)/float(length)
		var drift:=fore.x*(1.8 if profile else 1.15)
		if resting: drift+=fore.x*t*2.0
		else: drift+=fore.x*float(j.gait)*t*.55
		var span:=apron_skirt_span(waist,fore,resting,y,roundi(waist.x+drift),width)
		if span.x>span.y: continue
		for x in range(span.x,span.y+1):
			var level:=3-int(x==span.y)-int(y==length)
			if x==span.x+1 and y%4!=3: level=4
			if y==length and posmod(x,3)==0: level-=1
			apron_dot(Vector2(x,waist.y+y),level)
	# Tight waist seam joins the upper bib and lower panel.
	for x in range(-2,3):
		apron_dot(waist+Vector2(x,0),2 if x>0 else 3)


func paint_pendant(torso:Vector2,fore:Vector2)->void:
	# Profile sees the same pendant edge-on against the forward bust,
	# never a wide frontal cross glued to the center of the side view.
	if absf(fore.x)>.95:
		var flip:=signf(fore.x)
		for y in range(-2,1):
			dot(torso+Vector2(flip*(2. if y<0 else 3.),y),GarmentArt.GOLD_SHADOW,PENDANT_MAT)
		for y in range(1,5):
			dot(torso+Vector2(flip*(4. if y<=2 else 3.),y),GarmentArt.GOLD if y in [1,2,4] else GarmentArt.GOLD_SHADOW,PENDANT_MAT)
		return
	var cx:=roundi(fore.x*1.6)
	var anchor:=torso+Vector2(cx,0)
	for side in [-1,1]:
		var shoulder:=torso+Vector2(float(side)*2.,-3.)
		for i in range(3):
			dot(shoulder.lerp(anchor,float(i+1)/3.),GarmentArt.GOLD_SHADOW,PENDANT_MAT)
	for y in range(1,5):
		dot(anchor+Vector2(0,y),GarmentArt.GOLD,PENDANT_MAT)
	dot(anchor+Vector2(-1,2),GarmentArt.GOLD,PENDANT_MAT)
	dot(anchor+Vector2(1,2),GarmentArt.GOLD_SHADOW,PENDANT_MAT)


func paint_female_hair_back(neck:Vector2,fore:Vector2,back_top:=Vector2.INF,back_bottom:=Vector2.INF)->void:
	var n:=neck.round()
	var style:=str(look.get("hairstyle","shoulder"))
	if not LongHair.STYLES.has(style): return
	var length:=LongHair.length_for(style)
	var braided:=style.ends_with("_braided")
	var dye:Color=look.hair_color
	var gait:float=j.gait
	if fore.y<-.4:
		LongHair.rear_drape(pixels,relief,ANCHOR,n,fore,length,dye,gait,braided,back_top,back_bottom)
	elif absf(fore.x)<.35:
		# South hair remains behind the body plane, not chest strands.
		LongHair.rear_drape(pixels,relief,ANCHOR,n,fore,length,dye,gait,braided)
	else:
		# Oblique and side silhouettes show only the hair flowing away
		# from the face. Both braids, if visible, project behind the head.
		var back:=-signf(fore.x)
		LongHair.strand(pixels,relief,ANCHOR,n,back*3.,back,1,length,dye,gait,braided,true,false)
		if braided:
			LongHair.strand(pixels,relief,ANCHOR,n,back*2.,back,2,length-1,dye,gait,true,false,true)
		else:
			LongHair.strand(pixels,relief,ANCHOR,n,back*4.,back,2,length-1,dye,gait,false,false,true)


func female_shoulders(torso:Vector2,fore:Vector2,right:Vector2,resting:bool)->Array:
	var offset:Vector2
	if absf(fore.x)<.01:
		torso=torso.round()
		offset=Vector2(signf(right.x)*3.9,0.)
	elif resting:
		offset=Vector2(right.x*3.65-fore.x*1.35,right.y*1.16)
	else:
		offset=Vector2(right.x*3.9-fore.x*1.45,right.y*1.15)
	return [torso-offset,torso+offset]


func shoulder_half_width(torso:Vector2,fore:Vector2,right:Vector2,resting:bool)->int:
	var reach:=0.
	for point:Vector2 in female_shoulders(torso,fore,right,resting):
		reach=maxf(reach,absf(point.x-torso.x))
	# Cover the one-texel shoulder cap while staying slimmer than the
	# six-texel male cape and broad former veil.
	return clampi(ceili(reach+.9),3,5)


func paint_cowl_cape(torso:Vector2,neck:Vector2,fore:Vector2,right:Vector2,resting:bool,folded:bool,dye:Color)->void:
	var peak:=shoulder_half_width(torso,fore,right,resting)
	# Folded-lap shoulders relax inward. Preserve the established slim
	# cowl width even when projected crown and shoulder centers round
	# to adjacent native columns in the rear/near quarters.
	if resting and j.seated:peak=mini(peak,4)
	var start:=roundi(neck.y+3.)
	var shoulder_y:=roundi(torso.y)
	var finish:=shoulder_y+3
	for py in range(start,finish+1):
		var w:int
		if py<shoulder_y-1:
			w=roundi(lerpf(2.,float(peak),smoothstep(float(start),float(shoulder_y-1),float(py))))
		elif py<=shoulder_y+1: w=peak
		else: w=maxi(2,peak-(py-shoulder_y-1))
		var mix_t:=clampf(float(py-start)/maxf(1.,shoulder_y-start),0.,1.)
		var cx:=roundi(lerpf(neck.x,torso.x,mix_t))
		for x in range(-w,w+1):
			var tone:=2+int(x<0)-int(abs(x)==w)
			if folded and fore.y<-.4 and abs(x)<=2: tone=3 if py<shoulder_y else 2
			elif folded and py<=start+1: tone=3 if x<1 else 2
			if py==finish: tone=1
			dot(Vector2(cx+x,py),GarmentArt.hood_shade(dye,tone),COWL_MAT)


func paint_cowl_head(neck:Vector2,fore:Vector2,dye:Color,closed:=false)->void:
	var n:=neck.round()
	var rear:=fore.y<-.4
	var cx:=roundi(fore.x*1.35)
	var widths:=[1,2,3,4,4,4,4,4,3,2]
	for row in widths.size():
		var y:=row-5
		var w:int=widths[row]
		# A veil conceals the underlying cloth point, retaining its
		# established slim overlay silhouette without a protruding tip.
		var tip:=GarmentArt.hood_point_extension(fore,y,true) if not look.get("veil",false) or look.get("headwear", "")=="beekeeper_hat" else 0
		var left:=tip if fore.x>0. else 0
		var right:=tip if fore.x<0. else 0
		for x in range(-w-left,w+right+1):
			var aperture:=2 if y>=-2 and y<=2 else 1
			if not closed and not rear and y>=-3 and y<=3 and abs(x-cx)<=aperture: continue
			var tone:=2+int(x<0)-int(abs(x)==w)
			tone=GarmentArt.hood_point_tone(fore,x,y,w,tone)
			dot(n+Vector2(x,y),GarmentArt.hood_shade(dye,tone),COWL_MAT)


func paint_veil(torso:Vector2,neck:Vector2,fore:Vector2,right:Vector2,resting:bool,raised:bool,dye:Color)->void:
	# Separate slimmer veil sits over the cowl, moving with the solved
	# neck at the crown and actual shoulder silhouette at the drape.
	# The lining remains white regardless of outer fabric dye.
	var n:=neck.round()
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)>.95
	var flip:=1 if fore.x>=0 else -1
	var center:=roundi(fore.x*1.6)
	var peak:=mini(5,shoulder_half_width(torso,fore,right,resting)+1)
	var shoulder_y:=roundi(torso.y)
	var finish:=shoulder_y+4
	var start:=roundi(n.y)-6
	for py in range(start,finish+1):
		var y:=py-roundi(n.y)
		var w:int
		if y<-3:
			w=2+int(y>-6)+int(y>-5)
		elif py<shoulder_y-1:
			w=4+int(raised)
		elif py<=shoulder_y+1:
			w=peak
		else:
			w=maxi(3,peak-maxi(0,py-shoulder_y-1)/2)
		if profile and y>2: w=maxi(3,w-1)
		var mix_t:=clampf(float(py-(roundi(n.y)+3))/maxf(1.,shoulder_y-(n.y+3.)),0.,1.)
		var cx:=roundi(lerpf(n.x,torso.x,mix_t))
		var aperture:=0
		if y in [-3,3]: aperture=1
		elif y>=-2 and y<=2: aperture=2
		elif y>=4: aperture=2 if profile else 3
		for x in range(-w,w+1):
			var local:=x-center
			var opening:bool=not rear and y>=-3 and abs(local)<=aperture
			if opening: continue
			if profile and y>=4 and float(x)*float(flip)>=3.: continue
			if py==finish and not rear and abs(x)<w-1: continue
			var tone:=2-int(x>1)-int(abs(x)==w)
			if posmod(x+int(y*.35),5)==1: tone+=1
			if posmod(x*11+y*7,23)==0: tone-=1
			var lining:bool=not rear and ((y>=-3 and abs(local)==aperture+1) or (y==-4 and abs(local)<=2))
			if rear and py>=finish-1 and (abs(x)==w-1 or (py==finish and abs(x)<=w-1)):
				lining=posmod(x+y,3)!=0
			if lining:
				dot(Vector2(cx+x,py),LINEN[3-int(x>0) if not rear else 2],VEIL_LINING_MAT)
			else:
				dot(Vector2(cx+x,py),GarmentArt.hood_shade(dye,tone,false),VEIL_MAT)
