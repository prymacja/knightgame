extends RefCounted
## A single pinned mantle: its rear panel follows the cape's solved cloth
## surface while two enclosing front panels share the same native dye.
const Cape=preload("res://cape_art.gd")
const Cloth=preload("res://natural_cloth.gd")
const Beekeeper=preload("res://beekeeper_art.gd")
const ITEMS:=["cloak_down","cloak_up"]
const DEFAULT_DYE:=Color("625040")
const FABRIC:=Color(.019,.28,.009,1.)
const PIN:=Color(.16,.51,.08,1.)

static func active(look:Dictionary)->bool:return str(look.get("cape","")) in ITEMS
static func raised(look:Dictionary)->bool:return look.get("cape","")=="cloak_up"
static func dye(look:Dictionary)->Color:return look.get("cloak_color",DEFAULT_DYE)
static func _put(image:Image,mat:Image,p:Vector2i,color:Color,tag:=FABRIC)->void:
	if Rect2i(Vector2i.ZERO,image.get_size()).has_point(p):
		image.set_pixelv(p,color)
		if mat!=null:mat.set_pixelv(p,tag)

static func back(image:Image,mat:Image,o:Vector2i,j:Dictionary,look:Dictionary,female:=false,mounted:=false,mirror:=false,plane:=0)->void:
	if not active(look):return
	var proxy:=look.duplicate()
	proxy.cape="cape";proxy.cape_color=dye(look);proxy.cloak_drape=true
	Cape.drape(image,mat,o,j,proxy,female,mounted,mirror,plane)

# Wrap the upper cloth around the actual projected shoulders, not a
# generic symmetric waist plane. Far/near shoulders may be a row apart
# on diagonals, and the neckline's previous taper could expose a bright
# seam of the underlying alb, tunic or padded sleeve.
static func shoulders(j:Dictionary,female:bool)->Array:
	var torso:Vector2=j.torso
	var result:Array=[]
	if j.has("cloak_shoulders"):return j.cloak_shoulders
	if j.has("rest_arms"):
		for side in [-1,1]:result.append(Vector2(j.rest_arms[side].shoulder))
	elif j.has("hand") and j.has("off"):
		result=[Vector2(j.hand),Vector2(j.off)]
	else:
		var right:=Vector2(j.get("right",Vector2.RIGHT))
		for side in [-1,1]:result.append(torso+Vector2(right.x*4.,right.y*1.25)*side)
	var radius_limit:=6. if female else 8.
	for n in result.size():
		var p:Vector2=result[n]
		# A raised weapon moves its grip, not the physical clavicle.
		p.x=clampf(p.x,torso.x-radius_limit,torso.x+radius_limit)
		p.y=clampf(p.y,torso.y-2.5,torso.y+2.5)
		result[n]=p
	return result

static func front(image:Image,mat:Image,o:Vector2i,j:Dictionary,look:Dictionary,female:=false,mounted:=false,mirror:=false)->void:
	if not active(look):return
	var fore:Vector2=j.fore
	var torso:Vector2=j.torso
	var neck:Vector2=j.neck
	var profile:=absf(fore.x)
	var rear:=fore.y<-.3
	var plate:bool=not female and look.get("chest","") in ["chestplate","reinforced_cuirass"]
	var shoulder:=8. if plate else 5.7 if female else 6.9
	var rest:float=float(j.get("rest_t",1. if j.get("rest",false) else 0.))
	var wind:=Cape.wind_level(j,mounted)
	var shoulder_y:=roundi(torso.y)
	var start:=mini(roundi(neck.y+3.),shoulder_y-(3 if female else 4))
	var pin_y:=shoulder_y+1
	var finish:=roundi(maxf(shoulder_y+5.,lerpf(-3.5,-1.5,rest)-wind*.6))
	if rear:finish=shoulder_y+4
	if mounted:finish=mini(finish,shoulder_y+16)
	if j.has("bow") and float(j.bow.bend)>.001:finish=mini(finish,shoulder_y+3)
	if float(j.get("fallen",0.))>.4:finish=mini(finish,shoulder_y+13)
	var cloth:=dye(look)
	var shoulder_points:=shoulders(j,female)
	for y in range(start,finish+1):
		var shoulder_t:=smoothstep(float(start),float(shoulder_y),float(y))
		var low_t:=clampf(float(y-pin_y)/maxf(1.,finish-pin_y),0.,1.)
		var half:=lerpf(2.,shoulder*(1.-profile*.38),shoulder_t)
		if y>pin_y:half=lerpf(half,(shoulder+.8+wind*.30)*(1.-profile*.38),low_t)
		var cx:=lerpf(neck.x,torso.x,shoulder_t)-fore.x*(.45+wind*.62*low_t)
		# The clasp is on the breast, between two curved falling edges.
		# With depth and perspective the triangle narrows on profile;
		# rear headings show one solid mantle rather than a false gap.
		var opening_center:=torso.x+fore.x*(2.0+low_t*.8)
		var opening:=low_t*(4.7 if female else 5.0)*(1.-profile*.42)
		var width:=maxi(1,roundi(half))
		var left:=roundi(cx)-width
		var right:=roundi(cx)+width
		# The body collar itself starts above the projected shoulders.
		# Enclose its known authored upper-row envelope too, including
		# the extra padding/mail/surcoat column and the fitted dress.
		var collar_row:=y-shoulder_y+(3 if female else 4)
		if collar_row>=0 and y<=shoulder_y:
			var collar_width:=mini(4,2+collar_row)
			if not female and (plate or look.get("padding_layer","")!="" or look.get("mail_layer","")!="" or look.get("surcoat",false) or look.get("chest","") in ["gambeson","mail"]):collar_width+=1
			if profile>.95 and collar_width>2:collar_width-=1
			left=mini(left,roundi(torso.x)-collar_width)
			right=maxi(right,roundi(torso.x)+collar_width)
		# A tailored shoulder cap extends only the rows physically
		# intersecting the arm seam. Lower forearms emerge unchanged;
		# the pin, opening and wind-blown hem retain their design.
		for point:Vector2 in shoulder_points:
			var vertical:=absf(float(y)-point.y)
			var radius:=2.7 if plate else 2.45
			if vertical>radius:continue
			var span:=sqrt(maxf(0.,radius*radius-vertical*vertical))
			left=mini(left,roundi(point.x-span))
			right=maxi(right,roundi(point.x+span))
		for px in range(left,right+1):
			var x:=px-roundi(cx)
			var side_width:=maxi(1,roundi(cx)-left if x<0 else right-roundi(cx))
			var u:=float(x)/float(side_width)
			if not rear and y>pin_y and absf(float(px)-opening_center)<opening:continue
			if y==finish and absf(u)>.82:continue
			var v:float=-u if mirror else u
			var ridge:=sin((u*2.7+low_t*.5)*PI)
			var tone:=2+int(v<-.28)-int(v>.6)+int(ridge>.45)-int(ridge<-.55)
			if px==left or px==right or y==finish:tone-=1
			if not rear and y>pin_y and absf(absf(float(px)-opening_center)-opening)<1.1:tone+=1 if v<0. else 0
			_put(image,mat,o+Vector2i(px,y),Cloth.shade(cloth,tone))
	# Folded hood is a softly pointed fabric bundle laid on the nape.
	# In profile the point falls away from the face; rear view sees
	# the entire central fold, and south sees just a doubled collar.
	if not raised(look):
		for y in range(5):
			var cy:=roundi(neck.y)+4+y
			var center:=roundi(lerpf(neck.x,torso.x,float(y)/5.)-fore.x*(1.4+y*.24))
			var w:=maxi(1,2-int(y>=3))
			if fore.y>.3 and y>1:break
			for x in range(-w,w+1):
				_put(image,mat,o+Vector2i(center+x,cy),Cloth.shade(cloth,3-int(x>0)-int(y>=3)))
	if not rear:
		var pin:=o+Vector2i(roundi(torso.x+fore.x*2.),pin_y)
		_put(image,mat,pin,Color("b29a66"),PIN)
		if profile<.7:_put(image,mat,pin+Vector2i(1,0),Color("715638"),PIN)

static func hood(image:Image,mat:Image,o:Vector2i,neck:Vector2,fore:Vector2,look:Dictionary,female:=false,mirror:=false)->void:
	if not raised(look):return
	var kind:=str(look.get("head",""))
	var armoured:=kind in ["helmet","reinforced_helm","nasal","bascinet","plumed_bascinet"] or str(look.get("coif_layer",""))=="coif"
	var wicker:bool=kind=="beekeeper_hat" or look.get("headwear","")=="beekeeper_hat"
	var large:bool=armoured or wicker
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)
	var opening_x:=roundi(fore.x*(2.0 if large else 1.4))
	var cloth:=dye(look)
	# The hood's surface covers the complete head/closed helmet with
	# a face-directed aperture. The nape and helmet rim are never
	# visible through the hood on a rear view.
	var start:=-7 if wicker and not female else -6 if wicker else -8 if large else -6
	for y in range(start,7):
		var row:=float(y-start)/float(6-start)
		var w:=roundi(lerpf(2.,4. if wicker and female else 5. if large else 4.,smoothstep(0.,.32,row)))
		if y>=4:w=maxi(2,w-int(y-3))
		var point:=maxi(0,2-abs(y)) if profile>.2 and y in [-2,-1,0,1,2] else 0
		var left:=point if fore.x>0. else 0
		var right:=point if fore.x<0. else 0
		var aperture:=2 if y in [-2,-1,0,1,2] else 1
		if large and y in [-3,-2,-1,0,1,2,3]:aperture=2 if profile>.8 else 3
		var low:=-4 if large else -3
		for x in range(-w-left,w+right+1):
			if not wicker and not rear and y>=low and y<=3 and abs(x-opening_x)<=aperture:continue
			var world_x:=-x if mirror else x
			var tone:=2+int(world_x<0)-int(abs(x)>w-1)
			if not wicker and not rear and y>=low and y<=3 and abs(x-opening_x)==aperture+1:tone=1+int(world_x<0)
			if rear and y in [-2,-1,0,1,2] and x==0:tone=1
			_put(image,mat,o+Vector2i(neck.round())+Vector2i(x,y),Cloth.shade(cloth,tone))

	# Exactly the same wicker face used by a raised cowl, fitted to the
	# outside of the cloak shell. Never draw the whole cylinder under
	# the cloth: only the round frontal screen or profile rim is exposed.
	if wicker:Beekeeper.paint(image,mat,o,neck,fore,true,female)

static func icon_image(color:Color,up:bool)->Image:
	var image:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	# Opposed fabric leaves drape from the breast pin. A dark receding
	# back panel shows through their widening triangular opening, just
	# as in an unoccupied mantle hanging on a peg.
	var start:=11 if up else 7
	for y in range(start,29):
		var t:=float(y-start)/float(28-start)
		var half:=roundi(lerpf(4.,10.,smoothstep(0.,.20,t)))
		var gap:=roundi(smoothstep(.15,1.,t)*6.)
		for x in range(-half,half+1):
			if y==28 and abs(x)>half-2:continue
			var u:=float(x)/half
			var ridge:=sin((u*2.7+t*.42)*PI)
			var tone:=2+int(x<0)+int(ridge>.3)-int(ridge<-.4)-int(abs(x)==half or y>=27)
			if abs(x)<gap:tone=0+int(x<0)
			_put(image,null,Vector2i(16+x,y),Cloth.shade(color,tone))
	var pin:=Vector2i(16,start+3)
	_put(image,null,pin,Color("b29a66"),PIN)
	_put(image,null,pin+Vector2i(1,0),Color("715638"),PIN)
	if up:
		for y in range(2,13):
			var w:=2 if y==2 else 3 if y<5 else 4 if y<11 else 3
			for x in range(-w,w+1):
				var opening:bool=y>=6 and y<=10 and abs(x)<=2
				_put(image,null,Vector2i(16+x,y),Cloth.shade(color,0 if opening else 2+int(x<0)-int(abs(x)==w)))
	else:
		for y in range(5,11):
			var w:=2 if y<=5 or y>=9 else 4
			for x in range(-w,w+1):_put(image,null,Vector2i(16+x,y),Cloth.shade(color,3-int(x>0)-int(y>=9)))
	return image
