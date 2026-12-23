extends "res://iron_rig.gd"

## Studio-only female body/dress. Same native texel pitch and foot anchor as
## the male IronRig; intentionally no armor, combat, or inventory integration.
const MOTIONS := {"Walk":8,"Pray":1}
const LongHair = preload("res://long_hair_art.gd")
const DRESS_SWATCHES := ["793b46","575e41","445667","ad9160"]
# Outfit registry is distinct from the female skeleton/skin/hair body type.
# Future garments can supply their own bodice, hem and sleeve painter.
const GARMENTS := {"medieval_dress":"Medieval dress"}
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
var look := {"skin":0,"hair":true,"hairstyle":"shoulder","hair_color":Color("50392b"),"garment":"medieval_dress","cloth":Color("793b46")}
var pixels := Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var relief := Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var art: ImageTexture
var spec: ImageTexture
var last: Array = []
var j: Dictionary={}
var primary := ""
var sweep_pigments: Image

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
		clip="Walk"
		frame=0
	frame=posmod(frame,int(MOTIONS[clip]))
	heading=posmod(heading,8)
	var state: Array=[clip,frame,heading,look.hash()]
	if state==last:
		return false
	last=state
	pixels.fill(Color.TRANSPARENT)
	relief.fill(Color.TRANSPARENT)
	if clip=="Pray":
		dress(rest_joints(clip,frame,heading*2))
	else:
		pose(clip,frame,heading*2)
	art.update(pixels)
	spec.update(relief)
	return true

func dot(at:Vector2,c:Color,mat:=CLOTH_MAT)->void:
	var q:=ANCHOR+Vector2i(at.round())
	pixels.set_pixelv(q,c)
	relief.set_pixelv(q,mat)

func tinted(base:Color,level:int)->Color:
	var rates:=[.46,.65,.84,1.05,1.26]
	var t:float=rates[clampi(level,0,4)]
	return Color(clampf(base.r*t,0.,1.),clampf(base.g*t,0.,1.),clampf(base.b*t,0.,1.))

func cloth_at(level:int)->Color:
	return tinted(look.cloth,level)

func segment(a:Vector2,b:Vector2,width:float,ramp:Array,far:bool,mat:Color)->void:
	# Pixel-space capsule with broad cloth planes and a shaded, stepped edge;
	# all colors are native solid texels, not a resampled limb texture.
	var d:=b-a
	var minp:=Vector2i((a.min(b)-Vector2.ONE*width).floor())
	var maxp:=Vector2i((a.max(b)+Vector2.ONE*width).ceil())
	for y in range(minp.y,maxp.y+1):
		for x in range(minp.x,maxp.x+1):
			var p:=Vector2(x,y)
			var k:=clampf((p-a).dot(d)/maxf(d.length_squared(),.01),0.,1.)
			var off:=p-(a+d*k)
			var radius:=width*(1.-.15*k)
			if off.length()>radius: continue
			var light:=Vector2(-.8,-.4).dot(off)/maxf(radius,.1)
			var level:=clampi(2+roundi(light*1.4)-int(far)-int(off.length()>radius-.42),0,ramp.size()-1)
			if posmod(x*11+y*7,19)==0: level=maxi(0,level-1)
			dot(p,ramp[level],mat)

func skin_ramp()->Array:
	var base:Color=SKIN[clampi(int(look.skin),0,2)]
	return [tinted(base,0),tinted(base,1),tinted(base,2),tinted(base,3),tinted(base,4)]

func face_plate(n:Vector2,fore:Vector2)->void:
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
				if not look.hair and y<=6 and x>=1 and x<=5:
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

func bodice(torso:Vector2,fore:Vector2)->void:
	# Narrow waist, rounded bust and softly sloping shoulders. Profile
	# silhouette is asymmetrical toward chest, not a mirrored male tunic.
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)>.9

	var widths:=[2,3,4,4,4,4,3,3,3,2,2,3]
	var shift:=fore.x
	for row in widths.size():
		var y:=row-3
		var half_w:int=widths[row] - int(profile and row in [1,2,3,4,5,6])
		var projection:=0 if rear else roundi(absf(shift)*(1.55 if row==4 else 1. if row in [3,5,6] else 0.))
		var left:=-half_w-projection*int(shift<-.25)
		var right_edge:=half_w+projection*int(shift>.25)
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
			# White chemise inset follows the square/slightly curved neckline.
			if not rear and row<=3 and abs(x-roundi(shift*1.4))<=1+int(row==1):
				dot(torso+Vector2(x,y),LINEN[3-int(x>0)])
	# Narrow waist girdle, leather shaded plus a tiny restrained brass buckle.
	var belt_y:=torso.y+6
	var buckle_x:=torso.x+roundf(shift*2.2)
	for x in range(-2,3):
		dot(Vector2(torso.x+x,belt_y),BELT[1 if x<=0 else 0],LEATHER_MAT)
	if not rear:
		dot(Vector2(buckle_x,belt_y),BELT[2],BUCKLE_MAT)
		dot(Vector2(buckle_x,belt_y+1),BELT[0],LEATHER_MAT)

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
	var h:=maxi(15,roundi(base_y-waist.y))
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

func kneeling_skirt(torso:Vector2,fore:Vector2,right:Vector2)->void:
	var waist:=torso+Vector2(0,6)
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
	for y in range(roundi(waist.y),5):
		for x in range(-14,15):
			var p:=Vector2(x,y)
			if not Geometry2D.is_point_in_polygon(p,polygon): continue
			var width:=maxf(3.,7.8-absf(y)*.34)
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

func dress_arm(side:int,torso:Vector2,fore:Vector2,right:Vector2,resting:bool,far:bool)->void:
	var shoulder:Vector2
	var elbow:Vector2
	var wrist:Vector2
	var cardinal:=absf(fore.x)<.01
	if cardinal:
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
	segment(shoulder,elbow,1.55,LINEN,far,CLOTH_MAT)
	segment(elbow,wrist,1.36,LINEN,far,CLOTH_MAT)
	if not resting:
		segment(wrist,wrist+Vector2(0.,1.),.88,skin_ramp(),far,SKIN_MAT)

func palms(fore:Vector2)->void:
	var p:Vector2=j.palms
	var skin:=skin_ramp()
	# Two ungloved joined hands rise in front of her while praying.
	for side:int in [-1,1]:
		var wrist:Vector2=j.rest_arms[side].wrist
		segment(wrist,p+Vector2(0,1.0),.7,skin,side!=j.near,SKIN_MAT)
	segment(p+Vector2(0,1.),p+Vector2(fore.x*.65,-2.8),.9,skin,false,SKIN_MAT)
	dot(p+Vector2(-1.,-.8),skin[2],SKIN_MAT)

func dress(joints:Dictionary)->void:
	j=joints
	var fore:Vector2=j.fore
	var right:Vector2=j.right
	var resting:bool=j.get("rest",false)
	# One native texel shorter than armored counterpart; foot plane stable.
	var torso:Vector2=j.torso+Vector2.DOWN
	var neck:Vector2=j.neck+Vector2.DOWN*1.25
	var outfit:=str(look.get("garment","medieval_dress"))
	# Never render an unsupported or undressed silhouette. Each outfit gets
	# the same solved female anatomy and independently authored cloth planes.
	match outfit:
		"medieval_dress": paint_medieval_dress(torso,neck,fore,right,resting)
		_: paint_medieval_dress(torso,neck,fore,right,resting)

func paint_medieval_dress(torso:Vector2,neck:Vector2,fore:Vector2,right:Vector2,resting:bool)->void:
	var far:int=-int(j.near)
	var near_side:int=int(j.near)
	var cardinal:=absf(fore.x)<.01
	var rear:=fore.y<-.4
	draw_shoes(not resting,fore,right,float(j.gait))
	# Both N/S arms are the same depth and must not occlude one another or
	# be clipped under only one edge of the bodice.
	if not cardinal: dress_arm(far,torso,fore,right,resting,true)
	if resting and rear: palms(fore)
	if resting: kneeling_skirt(torso,fore,right)
	else: standing_skirt(torso,fore,float(j.gait))
	segment(torso+Vector2(0,-2),neck+Vector2(0,2),1.35,skin_ramp(),false,SKIN_MAT)
	# Reuse the north-facing back of the bodice for both rear diagonals.
	bodice(torso,Vector2.UP if rear else fore)
	if cardinal: dress_arm(far,torso,fore,right,resting,true)
	dress_arm(near_side,torso,fore,right,resting,false)
	face_plate(neck,fore)
	if look.hair:
		LongHair.paint(pixels,relief,ANCHOR,neck,fore,str(look.get("hairstyle","shoulder")),look.hair_color,float(j.gait))
	if resting and not rear: palms(fore)
