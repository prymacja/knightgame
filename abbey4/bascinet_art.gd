extends RefCounted

## Closed late-medieval hounskull bascinet. Five native head plates and
## their actual opposite facings mount to the same solved neck joint as
## the existing helmet. All metal and plume cells carry paired relief.
const IDS:=["bascinet","plumed_bascinet"]
const Heraldry=preload("res://heraldry.gd")
const Dyes=preload("res://item_dyes.gd")
const DEFAULT_FINISH:=Color("969692")
const DEFAULT_PLUME:=Color("b3aa8c")
const STEEL:=[Color("414044"),Color("545354"),Color("68696a"),Color("83847e"),Color("a09c91"),Color("beb7a6"),Color("d6cbb5")]
const CAVITY:=Color("282729")
const METAL:=Color(.29,.83,.04,1.)
const CREASE:=Color(.025,.39,.04,1.)
const FEATHER:=Color(.022,.31,0.,1.)
# North and rear quarter plates have no phantom eye slit or front ridge.
# Row layout is [relative y, left edge, native material/plane values].
const HEAD:=[
	[[-7,-1,"565"],[-6,-2,"56543"],[-5,-3,"5654432"],[-4,-3,"6544432"],[-3,-4,"554444321"],[-2,-4,"445555432"],[-1,-4,"2kk454kk1"],[0,-4,"344565431"],[1,-3,"3456542"],[2,-3,"32k4k21"],[3,-2,"32321"],[4,-1,"111"]],
	[[-7,-2,"565"],[-6,-3,"56543"],[-5,-3,"5654432"],[-4,-4,"65444332"],[-3,-4,"544443332"],[-2,-4,"443455542"],[-1,-4,"3411kk4433"],[0,-4,"33444565432"],[1,-3,"34345654321"],[2,-3,"32k345432"],[3,-2,"223321"],[4,-2,"1111"]],
	[[-7,-2,"65"],[-6,-3,"5654"],[-5,-4,"565443"],[-4,-4,"6544443"],[-3,-4,"54444332"],[-2,-4,"443455543"],[-1,-4,"3411kk4433"],[0,-4,"33444565432"],[1,-3,"343456543321"],[2,-3,"32k3454321"],[3,-2,"223321"],[4,-2,"1111"]],
	[[-7,-2,"565"],[-6,-3,"56543"],[-5,-4,"6554432"],[-4,-4,"65444332"],[-3,-4,"544443322"],[-2,-4,"443443332"],[-1,-4,"443432233"],[0,-4,"334322344"],[1,-4,"332222221"],[2,-3,"3222211"],[3,-3,"222111"],[4,-2,"1111"]],
	[[-7,-1,"565"],[-6,-2,"56543"],[-5,-3,"5654432"],[-4,-4,"654444321"],[-3,-4,"544443321"],[-2,-4,"443433321"],[-1,-4,"443332221"],[0,-4,"334332221"],[1,-4,"332332211"],[2,-3,"3232211"],[3,-3,"2221111"],[4,-2,"11111"]],
]

static func plume_color(crest:String)->Color:
	if crest.is_empty() or Heraldry.resolve(crest)!=crest:return DEFAULT_PLUME
	return Heraldry.design(crest).get("base_field_dye",Heraldry.design(crest).simple_surcoat_dye)

# Use the same multiplicative pigment convention as the existing plate
# body armor. Keep all geometry, relief and plume pixels untouched.
static func finish_color(ink:Color,finish:Color)->Color:
	if finish==DEFAULT_FINISH:return ink
	var tinted:=ink*(finish/DEFAULT_FINISH)
	return Color(clampf(tinted.r,0.,1.),clampf(tinted.g,0.,1.),clampf(tinted.b,0.,1.),ink.a)

static func selected_finish(look:Dictionary)->Color:
	return Dyes.current("bascinet",look)

static func _feather_color(dye:Color,tone:int)->Color:
	var ramps:=[.47,.69,.88,1.08,1.27]
	# Even a black field retains a legible shaft; bright pale fields
	# remain cream rather than clipping to luminous white.
	var c:=dye.lerp(Color("645c50"),.09)*float(ramps[clampi(tone,0,4)])
	c.a=1.
	return c

static func _plot(ink:Image,mat:Image,o:Vector2i,p:Vector2i,c:Color,m:Color,mirror:bool)->void:
	var q:=o+Vector2i(-p.x,p.y) if mirror else o+p
	if Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q):
		ink.set_pixelv(q,c)
		if mat!=null:mat.set_pixelv(q,m)

static func _shape_index(fore:Vector2)->int:
	if fore.y>.85:return 0
	if fore.y<-.85:return 4
	if absf(fore.x)>.95:return 2
	return 1 if fore.y>0. else 3

static func paint(ink:Image,mat:Image,anchor:Vector2i,neck:Vector2,fore:Vector2,id:String,crest:="",mirror:=false,under_hood:=false,finish:=DEFAULT_FINISH)->void:
	if id not in IDS:return
	var o:=anchor+Vector2i(neck.round())
	# Reflect in actual screen space before composing into the rig's
	# canonical handedness. Highlights remain on the upper-left.
	if mirror:fore.x=-fore.x
	var sign_x:=1 if fore.x>=-.01 else -1
	var index:=_shape_index(fore)
	var plumed:=id=="plumed_bascinet" and not under_hood
	var root_x:=roundi(-fore.x*1.6)
	var dye:=plume_color(crest)
	if plumed:
		for i in range(10):
			var t:=float(i)/9.
			var cx:=root_x+roundi(-fore.x*t*t*4.+sin(t*PI)*.5)
			var spread:=[0,0,1,1,2,2,2,1,1,0]
			var w:int=spread[i]
			for dx in range(-w,w+1):
				if i in [3,6] and dx==w and w>0:continue
				var tone:=3 if dx<0 else 2 if dx==0 else 1
				if i==9 or (dx==-w and i in [4,5,7]):tone=4
				if i<2:tone=1
				_plot(ink,mat,o,Vector2i(cx+dx,-6-i),_feather_color(dye,tone),FEATHER,mirror)
	for row:Array in HEAD[index]:
		var y:int=row[0]
		var pattern:String=row[2]
		for i in pattern.length():
			var code:=pattern[i]
			if code==".":continue
			var x: int=(int(row[1])+i)*sign_x
			if code=="k":
				_plot(ink,mat,o,Vector2i(x,y),finish_color(CAVITY,finish),CREASE,mirror)
				continue
			# Asymmetric light in screen space, independent of visor side.
			var tone:=int(code)
			if tone>=2 and y<=0 and x<=-1:tone+=1
			if tone>=2 and x>=2:tone-=1
			_plot(ink,mat,o,Vector2i(x,y),finish_color(STEEL[clampi(tone,0,6)],finish),METAL,mirror)
	if plumed:
		# A narrow physical ferrule holds the stalk in the peak.
		_plot(ink,mat,o,Vector2i(root_x,-7),finish_color(STEEL[4],finish),METAL,mirror)

# Inventory artwork is independently painted at 32 native cells,
# not a blown-up actor frame. The visor is attached by a visible pivot.
static func _poly(image:Image,points:Array,tone:int,finish:Color)->void:
	var outline:=PackedVector2Array(points)
	for y in range(2,30):
		for x in range(2,30):
			if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),outline):
				var t:=tone+int(x+y<23)-int(x+y>42)
				if posmod(x*3+y*7,19)==0:t-=1
				image.set_pixel(x,y,finish_color(STEEL[clampi(t,0,6)],finish))

static func _icon_y(y:float,plumed:bool)->float:
	# Leave more space for the tall ornament without scaling the
	# finished pixel artwork. Both plates are independently rasterized.
	return 10.+(y-4.)*19./23. if plumed else y

static func icon_image(id:String,crest:="",finish:=DEFAULT_FINISH)->Image:
	var art:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var plumed:=id=="plumed_bascinet"
	var vertex:=func(p):return Vector2(p.x,_icon_y(p.y,plumed))
	# Paint the tall forged skull, the lower rim and the angular face.
	_poly(art,[Vector2(12,4),Vector2(17,8),Vector2(20,12),Vector2(20,19),Vector2(25,23),Vector2(18,27),Vector2(10,27),Vector2(6,23),Vector2(5,15),Vector2(7,9)].map(vertex),3,finish)
	_poly(art,[Vector2(12,4),Vector2(14,7),Vector2(12,13),Vector2(8,18),Vector2(6,23),Vector2(5,15),Vector2(7,9)].map(vertex),5,finish)
	_poly(art,[Vector2(8,23),Vector2(16,23),Vector2(21,19),Vector2(25,23),Vector2(18,27),Vector2(10,27)].map(vertex),1,finish)
	_poly(art,[Vector2(13,13),Vector2(21,15),Vector2(29,20),Vector2(26,23),Vector2(19,25),Vector2(13,22),Vector2(11,17)].map(vertex),3,finish)
	_poly(art,[Vector2(13,13),Vector2(21,15),Vector2(29,20),Vector2(22,20),Vector2(14,17)].map(vertex),5,finish)
	_poly(art,[Vector2(14,18),Vector2(22,20),Vector2(29,20),Vector2(26,23),Vector2(19,25),Vector2(13,22)].map(vertex),2,finish)
	for x in range(15,24):
		var y:=roundi(_icon_y(16+floori(float(x-15)*.27),plumed))
		art.set_pixel(x,y,finish_color(CAVITY,finish))
		if x in [15,16,18]:art.set_pixel(x,y-1,finish_color(STEEL[6],finish))
	for p in [Vector2i(16,21),Vector2i(19,22),Vector2i(23,21)]:
		art.set_pixel(p.x,roundi(_icon_y(p.y,plumed)),finish_color(CAVITY,finish))
	art.set_pixel(11,roundi(_icon_y(17,plumed)),finish_color(STEEL[1],finish));art.set_pixel(10,roundi(_icon_y(17,plumed)),finish_color(STEEL[5],finish))
	# A ceremonial feather follows the same primary field tincture at
	# inventory scale, physically connected to its steel ferrule.
	if plumed:
		var color:=plume_color(crest)
		for y in range(2,12):
			var t:=float(11-y)/9.
			var cx:=12-roundi(t*t*6.)
			var w:=0 if y==2 or y>=10 else 1 if y in [3,9] else 2 if y in [4,8] else 3
			for dx in range(-w,w+1):
				art.set_pixel(cx+dx,y,_feather_color(color,3 if dx<0 else 2 if dx==0 else 1))
		art.set_pixel(12,11,finish_color(STEEL[4],finish));art.set_pixel(12,10,finish_color(STEEL[5],finish))
	return art
