extends RefCounted

## Native directional hair plates shared by studio body types.
## The drape is painted after the clothed silhouette; the cap leaves the
## face opening alone. A strand is rasterized at native pitch, not scaled.
const STYLES := {
	"shoulder":"Short",
	"mid_torso":"Medium",
	"waist":"Long",
	"shoulder_braided":"Short Braided",
	"mid_torso_braided":"Medium Braided",
	"waist_braided":"Long Braided",
}
const GREY:="85878a"
const SWATCHES := ["211d1a","664332","a18255","aaa59a","db7034",GREY]
const MATERIAL := Color(.022,.36,0.,1.)
const CAP_FRONT := [
	"..hhh..",
	".hHHHh.",
	"hHHhHhh",
	"h.....h",
	"h.....h",
	"h.....h",
	"h.....h",
]
const CAP_SIDE := [
	"..hhh..",
	".hHHHh.",
	"hHHh..h",
	"hHHh....",
	"hHHh....",
	"hHh.....",
	"hHh.....",
]
const CAP_QUARTER := [
	"..hhh..",
	".hHHHh.",
	"hHHHh.h",
	"hHh....",
	"hHh....",
	"hHh....",
	"hh.....",
]
const CAP_BACK := [
	"..hhh..",
	".hHHHh.",
	"hHHHHhh",
	"hHhHHhh",
	"hHhHHhh",
	"hHhHhhh",
	"hHhHhhh",
]
static func length_for(style:String)->int:
	if style.begins_with("waist"): return 15
	if style.begins_with("mid_torso"): return 11
	return 7

static func tone(dye:Color,level:int)->Color:
	var rates:=[.43,.65,.87,1.08,1.25]
	var t:float=rates[clampi(level,0,4)]
	return Color(clampf(dye.r*t,0.,1.),clampf(dye.g*t,0.,1.),clampf(dye.b*t,0.,1.))

static func dot(ink:Image,mat:Image,o:Vector2i,p:Vector2,c:Color)->void:
	var q:=o+Vector2i(p.round())
	if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q): return
	ink.set_pixelv(q,c)
	if mat!=null: mat.set_pixelv(q,MATERIAL)

static func cap(ink:Image,mat:Image,o:Vector2i,n:Vector2,fore:Vector2,dye:Color)->void:
	var rows:Array=CAP_FRONT
	if fore.y<-.4: rows=CAP_BACK
	elif absf(fore.x)>.95: rows=CAP_SIDE
	elif absf(fore.x)>.35: rows=CAP_QUARTER
	var flip:=1 if fore.x>=0 else -1
	for y in rows.size():
		var row:String=rows[y]
		for x in row.length():
			var ch:=row[x]
			if ch==".": continue
			var level:=2 if ch=="H" else 0
			if ch=="H" and posmod(x*7+y*11,9)==0: level=3
			dot(ink,mat,o,n+Vector2((x-3)*flip,y-4),tone(dye,level))

static func loose_back(ink:Image,mat:Image,o:Vector2i,n:Vector2,fore:Vector2,finish:int,dye:Color,gait:float,back_top:=Vector2.INF,back_bottom:=Vector2.INF)->void:
	for y in range(2,finish+1):
		var t:=float(y-2)/maxf(1.,finish-2.)
		var width:=3.6+sin(t*PI)*.5-t*1.35
		var shift:=rear_center(n,y,back_top,back_bottom) if back_top.is_finite() else -fore.x*t*.9
		var sway:=roundi(shift+gait*t*.55)
		for x in range(-4,5):
			if absf(x)>width: continue
			if y==finish and (abs(x)>1 or x==0): continue
			if y==finish-1 and abs(x)>=2 and posmod(x,3)==1: continue
			var ridge:=posmod(x+int(floor(y*.35)),4)
			var level:=2 + int(ridge==1)-int(ridge==0)-int(x>=2)-int(absf(x)>width-.6)
			if posmod(x*7+y*11,23)==0: level-=1
			dot(ink,mat,o,n+Vector2(x+sway,y),tone(dye,level))

static func strand(ink:Image,mat:Image,o:Vector2i,n:Vector2,start_x:float,dir:float,start_y:int,finish:int,dye:Color,gait:float,braided:bool,wide:bool,far:bool,back_top:=Vector2.INF,back_bottom:=Vector2.INF)->void:
	for y in range(start_y,finish+1):
		var t:=float(y-start_y)/maxf(1.,finish-start_y)
		# A lock falls under gravity from its attachment; a small stepped
		# deflection at shoulder and gait-dependent ends avoid rigid ribbons.
		var shift:=rear_center(n,y,back_top,back_bottom) if back_top.is_finite() else 0.
		var cx:=roundi(start_x+shift+dir*(sin(t*PI)*.95-.4*t)+gait*t*.38)
		var taper:=int(y>=finish-1)
		var radius:=1 if wide and not taper else 0
		if not wide and not braided and y<finish-1: radius=1
		for x in range(-radius,radius+1):
			var level:=2-int(x>0)-int(far)
			if braided:
				# Alternating crossed links, dark central notch, ochre rim.
				var link:=posmod(y,4)
				if (link==0 and x<0) or (link==2 and x>0): level-=2
				elif (link==1 and x<=0) or (link==3 and x>=0): level+=1
				if y==finish-1: level=0 # tiny binding under final link
				elif y==finish: level=2-int(far)
			else:
				if x==-1 and posmod(y+int(start_x),4)!=0: level+=1
				if x==1 and posmod(y,3)==0: level-=1
				if y==finish and posmod(int(start_x),2)==0: level-=1
			dot(ink,mat,o,n+Vector2(cx+x,y),tone(dye,level))

# Rear-quarter hair follows the model's real back plane, not a vertical
# ribbon projected from the forward head. Blend from the nape into the
# shoulder/back line, including the elderly model's curved forward spine.
static func rear_center(n:Vector2,row:int,back_top:Vector2,back_bottom:Vector2)->float:
	if not back_top.is_finite(): return 0.
	var bottom:=back_bottom if back_bottom.is_finite() else back_top
	var t:=clampf((n.y+float(row)-back_top.y)/maxf(1.,bottom.y-back_top.y),0.,1.)
	var surface_x:=lerpf(back_top.x,bottom.x,t)
	var attached:=clampf((float(row)-1.)/6.,0.,1.)
	return (surface_x-n.x)*attached

static func rear_drape(ink:Image,mat:Image,o:Vector2i,n:Vector2,fore:Vector2,finish:int,dye:Color,gait:float,braided:bool,back_top:=Vector2.INF,back_bottom:=Vector2.INF)->void:
	if not braided:
		loose_back(ink,mat,o,n,fore,finish,dye,gait,back_top,back_bottom)
		return
	# Foreshortened separation on quarter views, but both plaits attach
	# to the nape. Paint the far plait first with a quieter pigment ramp.
	var diagonal:=absf(fore.x)>.35
	var far_side:=1 if fore.x>0. else -1
	for side in [far_side,-far_side]:
		var separation:=1.6 if diagonal else 2.
		strand(ink,mat,o,n,float(side)*separation,float(side)*(.65 if diagonal else 1.),2,finish,dye,gait,true,true,diagonal and side==far_side,back_top,back_bottom)
# Elderly hair is deliberately parted forward, unlike adult female hair.
# Callers choose depth: before shoulders for rear headings; after the coat
# but before the near arm for the front and profiles. The same style IDs,
# lengths, pigment ramp, and braid weave are retained.
static func front_drape(ink:Image,mat:Image,o:Vector2i,n:Vector2,fore:Vector2,style:String,dye:Color,gait:float,front_top:Vector2,front_bottom:Vector2)->void:
	if not STYLES.has(style): return
	var finish:=length_for(style)
	var braided:=style.ends_with("_braided")
	var diagonal:=absf(fore.x)>.35 and absf(fore.x)<.95
	var profile:=absf(fore.x)>.95
	var flip:=1. if fore.x>=0. else -1.
	if profile:
		# One near-side lock wraps forward over the visible shoulder/chest.
		# Its origin contacts the side hair cap behind the cheek.
		strand(ink,mat,o,n,-flip*1.6,flip*.25,1,finish,dye,gait,braided,true,false,front_top,front_bottom)
		return
	var far_side:=1 if fore.x>0. else -1
	for side in [far_side,-far_side]:
		var separation:=1.65 if diagonal else 2.45
		var is_far:bool=diagonal and side==far_side
		strand(ink,mat,o,n,float(side)*separation,float(side)*(.45 if diagonal else .55),1,finish,dye,gait,braided,not is_far,is_far,front_top,front_bottom)
static func paint(ink:Image,mat:Image,o:Vector2i,neck:Vector2,fore:Vector2,style:String,dye:Color,gait:float=0.,back_top:=Vector2.INF,back_bottom:=Vector2.INF)->void:
	if not STYLES.has(style): return
	var n:=neck.round()
	var finish:=length_for(style)
	var braided:=style.ends_with("_braided")
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)>.95
	var diagonal:=absf(fore.x)>.35 and not profile
	var flip:=1. if fore.x>=0 else -1.
	if rear:
		rear_drape(ink,mat,o,n,fore,finish,dye,gait,braided,back_top,back_bottom)
	elif profile:
		# Hair descends behind the cheek/jaw; the front-facing cheek and
		# lower sleeve remain readable rather than being painted over.
		strand(ink,mat,o,n,-flip*2.7,-flip,1,finish,dye,gait,braided,true,false)
		if not braided:
			strand(ink,mat,o,n,-flip*4.,-flip,3,finish-1,dye,gait,false,false,true)
	elif diagonal:
		strand(ink,mat,o,n,-flip*2.7,-flip,2,finish,dye,gait,braided,true,false)
		# The far lock remains pressed to the cheek/shoulder instead of
		# crossing empty space in front of the face. Only its narrow edge
		# is visible beyond the near lock in this oblique view.
		for y in range(-1,finish):
			var t:=float(y+1)/maxf(1.,finish)
			var cx:=roundi(flip*(3.-.65*smoothstep(0.,.52,t)+.25*sin(t*PI))+gait*t*.18)
			var level:=1+int(posmod(y,4)==1) if braided else 1+int(posmod(y,4)==2)
			if y==finish-2 and braided: level=0
			dot(ink,mat,o,n+Vector2(cx,y),tone(dye,level))
	else:
		for side in [-1,1]:
			strand(ink,mat,o,n,float(side)*3.,float(side),2,finish,dye,gait,braided,true,false)
	cap(ink,mat,o,n,fore,dye)
