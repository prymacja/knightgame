extends RefCounted
## Medieval four-course lute: pear-shaped soundboard, ribbed bowl, bent
## pegbox, short plucked gut courses and a small recessed rosette.
const CLIPS:={"Lute":8,"SitLute":8}
const FPS:=8.
const WOOD_MAT:=Color(.033,.30,.015,1.)
const STRING_MAT:=Color(.08,.38,.015,1.)
const SPRUCE:=[Color("513e27"),Color("705432"),Color("967343"),Color("b38e54"),Color("c5a36d")]
const BOWL:=[Color("3c3024"),Color("5a432e"),Color("795d3b"),Color("997848")]
const NECK:=[Color("493526"),Color("765637"),Color("a18050")]
const STRING:=Color("d4ba84")
const ROSE:=Color("4b3825")

static func label(clip:String)->String:return "Play lute seated" if clip=="SitLute" else "Play lute"

static func pose(j:Dictionary)->Dictionary:
	var fore:Vector2=j.fore
	var right:Vector2=j.right
	var gr:=right*Vector2(1.,.51)
	var gf:=fore*Vector2(1.,.51)
	var torso:Vector2=j.torso
	var center:=torso+gr*2.6+gf*5.25+Vector2.DOWN*(4.8 if j.clip=="SitLute" else 5.4)
	# Body-local left/up axis, not a screen-fixed diagonal. Orthographic
	# foreshortening follows the same ground pitch as the avatar's limbs.
	var u:=-gr*.94+Vector2.UP*.34+gf*.12
	var v:=gr*.34+Vector2.UP*.94-gf*.26
	var outward:=gf
	var phase:=float(posmod(int(j.frame),8))*TAU/8.
	# The instrument is stable against the ribs or lap. The right
	# plectrum sweeps over the strings, the left fingers shift fret.
	var right_hand:=center+u*(-1.05)+v*(sin(phase)*1.8)
	var left_hand:=center+u*(7.4+.55*cos(phase)) + v*.15
	var arms:Dictionary={}
	for side in [-1,1]:
		var shoulder:Vector2=j.rest_arms[side].shoulder
		var wrist:=right_hand if side==1 else left_hand
		var elbow:Vector2=shoulder.lerp(wrist,.49)+gr*side*(2.0 if side==1 else 2.4)+Vector2.DOWN*(2.1 if side==1 else 3.2)
		arms[side]={"shoulder":shoulder,"elbow":elbow,"wrist":wrist}
	return {"center":center,"u":u,"v":v,"depth":outward,"fore":fore,"right_hand":right_hand,"left_hand":left_hand,"arms":arms}

static func _dot(ink:Image,mat:Image,o:Vector2i,p:Vector2,color:Color,tag:=WOOD_MAT)->void:
	var at:=o+Vector2i(p.round())
	if Rect2i(Vector2i.ZERO,ink.get_size()).has_point(at):
		ink.set_pixelv(at,color)
		if mat!=null:mat.set_pixelv(at,tag)

static func _at(p:Dictionary,u:float,v:float,d:float=0.)->Vector2:
	return Vector2(p.center)+Vector2(p.u)*u+Vector2(p.v)*v+Vector2(p.depth)*d

static func _stroke(ink:Image,mat:Image,o:Vector2i,a:Vector2,b:Vector2,color:Color,tag:=WOOD_MAT)->void:
	var steps:=maxi(1,ceili(a.distance_to(b)*3.))
	for k in range(steps+1):_dot(ink,mat,o,a.lerp(b,float(k)/steps),color,tag)

# Pear silhouette: rounded base, belly broadest below the rose, gently
# sloping shoulders narrowing into the neck (no guitar waist).
static func _span(u:float)->float:
	var rows:=[.3,1.8,2.7,3.35,3.55,3.5,3.12,2.45,1.65,.85]
	var f:=clampf(u+5.5,0.,9.)
	return lerpf(rows[floori(f)],rows[mini(9,ceili(f))],f-floorf(f))

static func _bowl(ink:Image,mat:Image,o:Vector2i,p:Dictionary)->void:
	# Several native ribbed, curved depth slices. The soundboard is
	# broader than the convex back; closer slices cover farther ones.
	for z in range(7):
		var d:=-3.3+float(z)*.55
		var shrink:=sqrt(maxf(.12,1.-pow(d/3.65,2.)))
		for i in range(37):
			var u:=-5.5+float(i)*.25
			var w:=_span(u)*shrink
			for n in range(-ceili(w*4.),ceili(w*4.)+1):
				var v:=float(n)*.25
				if absf(v)>w:continue
				var shade:=clampi(2+int(v>0.)-int(z<2)-int(posmod(roundi(v*1.4)+2,3)==0),0,3)
				_dot(ink,mat,o,_at(p,u,v,d),BOWL[shade])

static func _face(ink:Image,mat:Image,o:Vector2i,p:Dictionary)->void:
	for i in range(37):
		var u:=-5.5+float(i)*.25
		var w:=_span(u)
		for n in range(-ceili(w*4.),ceili(w*4.)+1):
			var v:=float(n)*.25
			if absf(v)>w:continue
			var margin:=w-absf(v)
			var screen:=_at(p,u,v)
			var level:=clampi(3+int(v>1.)-int(v<-.7)-int(margin<.48)-int(posmod(roundi(u)*7+roundi(v)*13,17)==0),1,4)
			var color:Color=SPRUCE[level]
			if u>-.7 and u<1.6 and absf(v)<1.15 and pow((u-.35)/1.20,2.)+pow(v/1.12,2.)<1.:color=ROSE if posmod(roundi(u*2.)+roundi(v*2.),3)!=0 else SPRUCE[0]
			if u< -3.2 and u> -4.1 and absf(v)<1.7:color=NECK[0]
			_dot(ink,mat,o,screen,color)
	# The two-dimensional soundhole is an inset wood rosette, not a
	# black painted outline. It stays at the same physical point.
	for uv in [Vector2(.35,-.65),Vector2(.35,.65),Vector2(-.35,0.),Vector2(1.05,0.)]:
		_dot(ink,mat,o,_at(p,uv.x,uv.y),ROSE)
	# Single pixel gut courses converge on the neck; their real number
	# is intentionally reduced only at the established sprite pitch.
	_stroke(ink,mat,o,_at(p,-3.6,.15),_at(p,10.6,.15),STRING,STRING_MAT)

static func _neck(ink:Image,mat:Image,o:Vector2i,p:Dictionary,visible_face:bool)->void:
	for i in range(29):
		var u:=3.4+float(i)*.25
		for n in range(-3,4):
			var v:=float(n)*.25
			if absf(v)>.83:continue
			var tone:=1+int(v>0.)-int(v<-.35)
			var color:Color=NECK[tone]
			if visible_face and i%6<2:color=NECK[2]
			_dot(ink,mat,o,_at(p,u,v),color)
	# Distinct bent-back, nearly right-angle pegbox. The pegs belong to
	# the two sides of the actual box, not disconnected floating dots.
	for k in range(10):
		var t:=float(k)/9.
		var u:=10.3+t*.65
		var d:=-t*2.8
		for v in [-.85,-.35,0.,.35,.85]:
			_dot(ink,mat,o,_at(p,u,v,d),NECK[1 if v<0. else 2])
		if k in [3,7]:
			for side in [-1,1]:
				_stroke(ink,mat,o,_at(p,u,side*.5,d),_at(p,u,side*1.45,d),NECK[0])
	if visible_face:_stroke(ink,mat,o,_at(p,3.4,0.),_at(p,10.5,0.),STRING,STRING_MAT)

static func paint(ink:Image,mat:Image,o:Vector2i,p:Dictionary)->void:
	var face_visible:bool=Vector2(p.fore).y>-.25
	# A front strike is not a musical source. Only pigment and material.
	if face_visible:
		_bowl(ink,mat,o,p)
		_neck(ink,mat,o,p,true)
		_face(ink,mat,o,p)
	else:
		_face(ink,mat,o,p)
		_neck(ink,mat,o,p,false)
		_bowl(ink,mat,o,p)

static func icon_image()->Image:
	# Author the inventory icon in its own 32-native-texel cell. This
	# is a fresh rasterization of the same original projected geometry,
	# not an enlarged bitmap from the character sprite.
	var im:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var u:=Vector2(.68,-.73)*1.65
	var v:=Vector2(-.73,-.68)*1.65
	var p:={"center":Vector2(10.5,20.8),"u":u,"v":v,"depth":Vector2(-.76,-.28),"fore":Vector2(.2,1.)}
	paint(im,null,Vector2i.ZERO,p)
	# Dark fretboard, light gut courses and a visibly folded pegbox.
	# Fine EQ glyphs remain separately authored native pixels.
	for i in range(27):
		var along:=3.6+float(i)*.25
		for across in [-.58,0.,.58]:
			_dot(im,null,Vector2i.ZERO,_at(p,along,across),NECK[1] if across>0. else NECK[0])
		if i%6==1:
			_stroke(im,null,Vector2i.ZERO,_at(p,along,-.55),_at(p,along,.55),NECK[2])
	var rose:=_at(p,.35,0.).round()
	for y in range(-2,3):
		for x in range(-2,3):
			if x*x+y*y>4:continue
			_dot(im,null,Vector2i.ZERO,rose+Vector2(x,y),SPRUCE[0] if x==0 or y==0 else ROSE)
	_dot(im,null,Vector2i.ZERO,rose,SPRUCE[2])
	_stroke(im,null,Vector2i.ZERO,_at(p,-3.55,.2),_at(p,10.45,.2),STRING,STRING_MAT)
	return im
