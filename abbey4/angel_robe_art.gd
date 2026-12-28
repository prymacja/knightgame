extends RefCounted

## Native white linen under-robe, specific to the tall Angel rig. This
## is not a selectable inventory item: every Angel has the base garment,
## and the ordinary tunic, surcoat and armor still composite over it.
const Garment=preload("res://garment_art.gd")
const DYE:=Color("d9d4c6")
const RAMP:=[Color("86837a"),Color("a09e91"),Color("bdb9ac"),Color("d7d2c3"),Color("eae5d8")]
const BODICE:=[2,3,4,4,4,4,3,3,3,3,3,3,4,4,4]

static func body(ink:Image,mat:Image,o:Vector2i,j:Dictionary,mounted:bool)->void:
	var torso:Vector2=j.torso
	var hip:Vector2=j.hip
	var fore:Vector2=j.fore
	var profile:=absf(fore.x)>.95
	var fall:float=j.get("fallen",0.)
	var rest:float=j.get("rest_t",0.)
	var gait:float=j.get("gait",0.)
	# Follow the ribs and waist; keep the actual planted foot plane.
	# In rest poses the skirt pools beside the knees, and on a horse
	# the lower cloth follows the thigh rather than the stirrup.
	var hem:=Vector2(hip.x+fore.x*gait*1.25,-5.-absf(gait)*1.1)
	if j.get("jump",false):hem.y=-8.
	if j.get("rest",false):
		hem=hem.lerp(Vector2(hip.x+fore.x*3.,-2.),rest)
	if mounted:hem=Vector2(hip.x+fore.x*3.,hip.y+8.)
	if fall>0.:
		hem=hem.lerp(Vector2(hip.x-fore.x*4.,-2.5),fall)
	var top:=torso+Vector2(0,-4.)
	var waist:=torso+Vector2(0,7.)
	waist.y=minf(waist.y,hem.y-1.)
	var rows:=maxi(2,roundi(hem.y-top.y)+1)
	for y in rows:
		var ratio:=float(y)/maxf(1.,rows-1.)
		var cy:=lerpf(top.y,hem.y,ratio)
		var lower:=smoothstep(waist.y,hem.y,cy)
		var dy:=maxf(0.,cy-top.y)
		var center:=top.lerp(waist,clampf(dy/maxf(1.,waist.y-top.y),0.,1.)) if cy<waist.y else waist.lerp(hem,lower)
		center.y=cy
		var w:int=BODICE[mini(roundi(dy),14)] if cy<waist.y else roundi(lerpf(3.,6. if not profile else 5.,lower))
		if profile and cy<waist.y and w>2:w-=1
		# A gathered skirt widens on a long stride. One curved seam
		# follows the projected movement instead of repeating vertical bars.
		if cy>waist.y:
			var stride:Vector2=j.get("stance",Vector2.ZERO)+fore*gait*5.2
			w+=roundi(clampf(absf(stride.x)-w,0.,2.)*lower)
			w+=roundi(rest*lower*(1. if not profile else 2.))
		center=center.round()
		for x in range(-w,w+1):
			var u:=float(x)/maxf(1.,float(w))
			var fold:=u+fore.x*lower*.14
			var tone:=3-int(absf(u)>.77)-int(x>0)
			if cy>waist.y:
				if absf(fold+.50)<.13 or absf(fold-.28)<.13:tone=1
				elif absf(fold+.19)<.20 or absf(fold-.58)<.12:tone=4
				if y==rows-1:tone=maxi(1,tone-1)
				if absf(fold+.50)<.22 and posmod(x+y,4)==1:tone=2
			elif absf(u)>.9 or y==0:tone=2
			if posmod(x*11+y*7,29)==1:tone-=1
			Garment.dot(ink,mat,o,center+Vector2(x,0),RAMP[clampi(tone,0,4)])


# In death the long inner robe pools over the actual thighs and ankles,
# not the upright hem. This is separate from the bent upper linen and is
# drawn first, so a colored tunic or armor still overlays the right place.
static func fallen_skirt(ink:Image,mat:Image,o:Vector2i,j:Dictionary)->void:
	var tips:=PackedVector2Array()
	var axis:Vector2=j.bow.fall_axis if j.has("bow") else j.fore
	var side:=axis.orthogonal()*Vector2(1.,.51)
	var pivot:Vector2=j.bow.dst_hip if j.has("bow") else j.hip
	tips.append(pivot+side*3.4)
	tips.append(pivot-side*3.4)
	for k:int in [-1,1]:
		var leg:Dictionary=j.rest_legs[k]
		tips.append(Vector2(leg.knee)+side*k*3.5+Vector2.DOWN)
		tips.append(Vector2(leg.ankle)+side*k*2.4+Vector2.DOWN*.6)
	var poly:=Geometry2D.convex_hull(tips)
	var box:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:box=box.expand(p)
	for y in range(floori(box.position.y),ceili(box.end.y)+1):
		for x in range(floori(box.position.x),ceili(box.end.x)+1):
			var p:=Vector2(x,y)
			if not Geometry2D.is_point_in_polygon(p,poly):continue
			var across:=roundi((p-pivot).dot(side.normalized()))
			var tone:=clampi(2+int(across<0)-int(posmod(across,4)==1)-int(posmod(x*11+y*7,29)==1),0,4)
			if not Geometry2D.is_point_in_polygon(p+Vector2.DOWN,poly):tone=maxi(0,tone-1)
			Garment.dot(ink,mat,o,p,RAMP[tone])
