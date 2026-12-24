extends RefCounted

## Native cloth surface shared by the dressed rigs and the inventory art.
## One cape is a single back panel, open over the sternum, never a sleeve.
const Natural=preload("res://natural_cloth.gd")
const Heraldry=preload("res://heraldry.gd")
const DEFAULT_DYE:=Color("7a3731")
const ITEMS:=["cape","heraldic_cape"]
const FABRIC:=Color(.018,.28,.008,1.)
const PIN:=Color(.16,.51,.08,1.)
const GOLD:=Color("bea068")
const GOLD_DARK:=Color("795839")

static func active(look:Dictionary)->bool:
	return str(look.get("cape","")) in ITEMS

static func _design(look:Dictionary)->Dictionary:
	var crest:=str(look.get("crest",""))
	if look.get("cape","")!="heraldic_cape" or crest.is_empty() or Heraldry.resolve(crest)!=crest:return {}
	return Heraldry.design(crest)

static func _ink(look:Dictionary,record:Dictionary)->Color:
	return record.get("dye",look.get("cape_color",DEFAULT_DYE))

static func _put(image:Image,material:Image,at:Vector2i,color:Color,tag:=FABRIC)->void:
	if not Rect2i(Vector2i.ZERO,image.get_size()).has_point(at):return
	image.set_pixelv(at,color)
	if material!=null:material.set_pixelv(at,tag)

static func _tone(x:int,y:int,u:float,t:float,reflect:bool)->int:
	# Alternating folds widen with the flare instead of static vertical
	# lines. Shade primarily screen-left, even in a reflected handed pose.
	var screen_u:float=-u if reflect else u
	var fold:=sin((u*2.7+t*.42)*PI)
	var level:=2+int(fold>.35)-int(fold<-.45)+int(screen_u<-.25)-int(screen_u>.65)
	if posmod(x*31+y*73+x*y*3,37)==0:level-=1
	return clampi(level,0,4)

# The back is the opposite anatomical panel to the front of the surcoat.
# Full-width UVs at the back, foreshortened towards the visible side as
# the body rotates; handedness never swaps the wearer's field colors.
static func _field(record:Dictionary,dye:Color,u:float,t:float)->Color:
	var field:Image=record.get("cape_field")
	if field==null:return dye
	return field.get_pixel(clampi(floori(u*field.get_width()),0,field.get_width()-1),clampi(floori(t*field.get_height()),0,field.get_height()-1))

static func wind_level(j:Dictionary,mounted:=false)->float:
	if j.get("rest",false) or float(j.get("fallen",0.))>.4:return 0.
	var gait:=absf(float(j.get("gait",0.)))
	var f:=float(j.get("frame",0))
	var sweep:=smoothstep(0.,3.,f)*(1.-smoothstep(8.,13.,f)) if j.get("cut",false) else 0.
	var wind:=.3+gait*1.35+sweep*2.7
	if j.get("walk",false):wind+=1.2
	if j.get("jump",false):wind=maxf(wind,4.2)
	var horse_frame:=int(j.get("mount_cape_frame",-1))
	if mounted and horse_frame>=4:wind=maxf(wind,4.8+.7*sin(float(horse_frame-4)*TAU/12.))
	return clampf(wind,0.,5.6)
static func drape(image:Image,material:Image,origin:Vector2i,j:Dictionary,look:Dictionary,female:=false,mounted:=false,reflect:=false)->void:
	if not active(look):return
	var fore:Vector2=j.fore
	var torso:Vector2=j.torso
	var neck:Vector2=j.neck
	var rest:float=float(j.get("rest_t",1. if j.get("rest",false) else 0.))
	var back:=-fore
	var profile:=absf(fore.x)
	var rear:=fore.y<-.3
	var start:=roundi(torso.y-3.)
	# A civilian heel-sit folds the skirt onto the ground. Keep the whole
	# cape draped over the seated back and pool its hem around the heels,
	# instead of shrinking the garment to a waist-length shoulder cowl.
	var heel_sit:=female and bool(j.get("seated",false))
	var rest_end:=1.5+back.y*1.6 if heel_sit else -2.5
	var end:=roundi(lerpf(-1.6+back.y*.9,rest_end,rest))
	if mounted:end=mini(end,roundi(torso.y+16.))
	var fallen:=float(j.get("fallen",0.))
	end=mini(end,roundi(torso.y+24.-fallen*10.))
	end=maxi(start+5,end)
	var wind:=wind_level(j,mounted)
	# Lift the hem as cloth streams backwards, rather than stretching its length.
	end=maxi(start+5,end-roundi(wind*.52*(1.-absf(back.y)*.32)*(1.-rest)))
	var height:=end-start
	var gait:=float(j.get("gait",0.))
	var f:=float(j.get("frame",0))
	var sweep:=smoothstep(0.,3.,f)*(1.-smoothstep(8.,13.,f)) if j.get("cut",false) else 0.
	var flow_back:Vector2=-Vector2(j.get("mount_axis",fore)) if mounted and int(j.get("mount_cape_frame",-1))>=4 else back
	var flutter:=gait*1.4+sin(f*TAU/13.)*sweep*2.4+sin(float(j.get("mount_cape_frame",0))*TAU/12.)*wind*.22 if mounted else gait*1.4+sin(f*TAU/13.)*sweep*2.4
	var armor:=not female and str(look.get("chest","")) in ["chestplate","reinforced_cuirass"]
	var shoulder:=5.8 if armor else 4.7 if female else 5.2
	var record:=_design(look)
	var dye:=_ink(look,record)
	var badge:Image=record.get("cape") if rear and not record.is_empty() else null
	for y in range(start,end+1):
		var t:=float(y-start)/float(height)
		# Above the shoulder taper toward the neck; below it lay over the
		# back as one continuous cloth, widening gently toward the feet.
		var full:=lerpf(shoulder,7. if female else 7.8,smoothstep(.22,1.,t))
		if t<.16:full=lerpf(2.4,shoulder,smoothstep(0.,.16,t))
		full+=wind*.43*smoothstep(.15,.80,t)
		if heel_sit:full+=1.2*rest*smoothstep(.45,1.,t)
		var half:=maxi(2,roundi(full*(1.-profile*.55)))
		var cx:=roundi(lerpf(neck.x,torso.x,minf(1.,t*5.))+back.x*(2.2+5.0*t)+flow_back.x*wind*t*1.45+flutter*t*t)
		if rear:cx=roundi(torso.x+back.x*(1.9+3.1*t)+flow_back.x*wind*t*1.45+flutter*t*t)
		for ox in range(-half,half+1):
			var u:=float(ox)/maxf(1.,half)
			# A crescent hem around the heels, higher at the outer edges,
			# avoids the horizontal square-panel look. Small fold scallops.
			var hem:=float(end)-u*u*(2.2 if profile<.8 else 1.6)-.48*sin((u+1.)*PI*2.)*absf(gait)
			if y>hem+.25:continue
			var tone:=_tone(cx+ox,y,u,t,reflect)
			if abs(ox)==half or y>=hem-.5:tone=maxi(0,tone-1)
			var physical_u:float=-u if reflect else u
			var physical_x:float=-fore.x if reflect else fore.x
			var field_u:=clampf(.5-physical_u*.5*(1.-profile*.72)-physical_x*.34,0.,1.)
			if not rear:field_u=clampf(.5+physical_u*.27-physical_x*.36,0.,1.)
			var pigment:=Natural.shade(_field(record,dye,field_u,t),tone)
			# Back shield: reserve clear fabric above and below. A crest
			# panel wraps with the cloth width, foreshortened with turn.
			var badge_top:=maxi(start+1,roundi(start+height*.20)-3)
			var badge_height:=maxi(1,roundi(height*.60))
			if badge!=null and y>=badge_top and y<badge_top+badge_height and absf(u)<.84:
				var pu:=.5+u*.595
				if reflect:pu=1.-pu
				var pv:=(float(y-badge_top)+.5)/badge_height
				var sample:=badge.get_pixel(clampi(floori(pu*badge.get_width()),0,badge.get_width()-1),clampi(floori(pv*badge.get_height()),0,badge.get_height()-1))
				if sample.a>0.:pigment=Natural.shade(sample,tone)
			_put(image,material,origin+Vector2i(cx+ox,y),pigment)

static func collar(image:Image,material:Image,origin:Vector2i,j:Dictionary,look:Dictionary,female:=false,reflect:=false)->void:
	if not active(look) or Vector2(j.fore).y<-.3:return
	var fore:Vector2=j.fore
	var torso:Vector2=j.torso
	var neck:Vector2=j.neck
	var record:=_design(look)
	var dye:=_ink(look,record)
	var armor:=not female and str(look.get("chest","")) in ["chestplate","reinforced_cuirass"]
	var profile:=absf(fore.x)
	var width:=6 if armor else 5
	var py:=roundi(torso.y-2.)
	var center:=roundi(torso.x+fore.x*1.6)
	var pin:=Vector2i(center,py+1)
	# From rear shoulder to front collar, the two separate draped fabric
	# edges meet under the throat. No cape paint over the head or hands.
	for side in [-1,1]:
		if profile>.9 and side==int(signf(fore.x)):continue
		var field_side:=clampf(.5+float(-side if reflect else side)*.40-(-fore.x if reflect else fore.x)*.18,0.,1.)
		var collar_dye:=_field(record,dye,field_side,.09)
		var shoulder:=Vector2i(roundi(torso.x)+side*roundi(width*(1.-profile*.4)),py)
		var collar_start:=Vector2i(roundi(neck.x)+side*2,roundi(neck.y+3.))
		for i in range(5):
			var t:=float(i)/4.
			var p:=Vector2i(Vector2(collar_start).lerp(shoulder,t).round())
			for dy in range(2 if i<2 else 3):
				var tone:=2+int((side<0)!=reflect)-int(dy==2)
				_put(image,material,origin+p+Vector2i(0,dy),Natural.shade(collar_dye,tone))
		for i in range(5):
			var point:=Vector2i(Vector2(shoulder).lerp(pin,float(i)/4.).round())
			_put(image,material,origin+point,Natural.shade(collar_dye,3 if (side<0)!=reflect else 2))
	_put(image,material,origin+pin,GOLD,PIN)
	if profile<.8:_put(image,material,origin+pin+Vector2i(1,0),GOLD_DARK,PIN)

static func icon_image(dye:Color,crest:String="")->Image:
	var image:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var record:=Heraldry.design(crest) if not crest.is_empty() and Heraldry.resolve(crest)==crest else {}
	var base:Color=record.get("dye",dye)
	var badge:Image=record.get("inventory_cape")
	for y in range(2,30):
		var t:=float(y-2)/27.
		var cx:=15+roundi(t*1.8)
		var half:=roundi(lerpf(5.,12.5,smoothstep(.05,1.,t)))
		if y<6:half=roundi(lerpf(4.,8.,float(y-2)/4.))
		for x in range(cx-half,cx+half+1):
			var u:=float(x-cx)/half
			if y<5 and abs(x-cx)<3:continue
			if y>29.-u*u*3.:continue
			var tone:=_tone(x,y,u,t,false)
			if abs(x-cx)==half or y>28.-u*u*3.:tone=maxi(0,tone-1)
			var color:=Natural.shade(_field(record,base,.5-u*.5,t),tone)
			if badge!=null and y>=6 and y<20 and absf(u)<.80:
				var c:=badge.get_pixel(clampi(floori((.5+u*.625)*badge.get_width()),0,badge.get_width()-1),clampi(floori((float(y-6)+.5)/14.*badge.get_height()),0,badge.get_height()-1))
				if c.a>0.:color=Natural.shade(c,tone)
			image.set_pixel(x,y,color)
	# The open front fastening identifies a cape instead of a folded rug.
	for x in range(11,21):
		var y:=5+roundi((1.-absf(float(x-15)/5.))*2.)
		image.set_pixel(x,y,Natural.shade(_field(record,base,1.-float(x-11)/9.,.1),3 if x<16 else 1))
	image.set_pixel(15,7,GOLD)
	image.set_pixel(16,7,GOLD_DARK)
	return image
