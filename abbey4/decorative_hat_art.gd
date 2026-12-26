extends RefCounted

## Native headwear plates (one texel per world-pixel cell). The six
## forms are deliberately distinguished by the shape, not by their dye.
const Cloth=preload("res://natural_cloth.gd")
const IDS:=["bycocket","straw_hat","calotte","pileus_cornutus","skullcap","golden_crown"]
const DYEABLE:=["bycocket","calotte","pileus_cornutus","skullcap"]
const DEFAULT_DYE:=Color("69503a")
const STRAW_DYE:=Color("ac8a50")
const CLOTH_MAT:=Color(.018,.28,0.,1.)
const STRAW_MAT:=Color(.025,.36,.0,1.)
const FEATHER_MAT:=Color(.022,.31,.0,1.)
const FEATHER:=[Color("615a45"),Color("968a66"),Color("c5b794"),Color("d9c9a0")]

# Each row is [local Y, local left X, authored plane/rank cells].
# Masters are front, front quarter, east profile, rear quarter, back.
# The beaked brim rises at the back, extends forward in profile and
# hides behind the crown from the rear; it never becomes a round cap.
const BYCOCKET:=[
	[[-8,-1,"333"],[-7,-2,"33332"],[-6,-3,"3333332"],[-5,-4,"233333322"],[-4,-5,"23333333322"],[-3,-5,"12221112221"],[-2,-3,"..222.."],[-1,0,"1"]],
	[[-8,-2,"333"],[-7,-3,"33332"],[-6,-4,"3333332"],[-5,-5,"233333322"],[-4,-5,"233333333221"],[-3,-4,"122211222211"],[-2,1,"22221"],[-1,4,"1"]],
	[[-8,-3,"333"],[-7,-4,"33332"],[-6,-5,"2333332"],[-5,-5,"233333332"],[-4,-5,"123333333321"],[-3,-4,"122222222221"],[-2,1,"222221"],[-1,6,"1"]],
	[[-8,-2,"333"],[-7,-3,"33332"],[-6,-4,"2333332"],[-5,-5,"233333332"],[-4,-5,"23333333322"],[-3,-4,"1222222221"],[-2,2,"221"]],
	[[-8,-1,"333"],[-7,-2,"33332"],[-6,-3,"2333332"],[-5,-4,"233333332"],[-4,-5,"23333333322"],[-3,-4,"122222221"]],
]
# Low soft round crown, not a helmet; the brimless calotte sits above
# the temples, while the separate close skullcap reaches over the ears.
const CALOTTE:=[
	[[-5,-1,"333"],[-4,-2,"33332"],[-3,-3,"3333332"],[-2,-3,"1222221"]],
	[[-5,-1,"333"],[-4,-2,"33332"],[-3,-3,"3333332"],[-2,-3,"1222221"]],
	[[-5,-1,"333"],[-4,-2,"33332"],[-3,-3,"3333332"],[-2,-3,"1222221"]],
	[[-5,-1,"333"],[-4,-2,"33332"],[-3,-3,"3333332"],[-2,-3,"1222221"]],
	[[-5,-1,"333"],[-4,-2,"33332"],[-3,-3,"3333332"],[-2,-3,"1222221"]],
]
const SKULLCAP:=[
	[[-5,-1,"333"],[-4,-2,"33332"],[-3,-3,"3333332"],[-2,-3,"3333332"],[-1,-3,"21...12"],[0,-3,"2.....1"],[1,-3,"1.....1"]],
	[[-5,-2,"333"],[-4,-3,"333332"],[-3,-3,"3333332"],[-2,-3,"3333321"],[-1,-3,"332...1"],[0,-3,"221...1"],[1,-3,"11....."]],
	[[-5,-2,"333"],[-4,-3,"333332"],[-3,-3,"3333332"],[-2,-3,"3333321"],[-1,-3,"3332..."],[0,-3,"3321..."],[1,-3,"221...."],[2,-2,"1"]],
	[[-5,-2,"333"],[-4,-3,"333332"],[-3,-3,"3333332"],[-2,-3,"3333332"],[-1,-3,"3333321"],[0,-3,"233321."],[1,-3,"12221.."]],
	[[-5,-1,"333"],[-4,-2,"33332"],[-3,-3,"3333332"],[-2,-3,"3333332"],[-1,-3,"3333332"],[0,-3,"2333332"],[1,-3,"1222221"]],
]
# The round-brimmed historical pointed cap has a compact single peak,
# not a caricature or a horn. Its curved base is a separate folded band.
const PILEUS:=[
	[[-10,0,"33"],[-9,0,"3"],[-8,-1,"332"],[-7,-1,"333"],[-6,-2,"33332"],[-5,-3,"3333332"],[-4,-4,"233333332"],[-3,-5,"23333333332"],[-2,-5,"12222222221"],[-1,-3,"1111111"]],
	[[-10,-1,"33"],[-9,-1,"3"],[-8,-2,"332"],[-7,-2,"333"],[-6,-2,"33332"],[-5,-3,"3333332"],[-4,-4,"233333332"],[-3,-5,"23333333332"],[-2,-5,"12222222221"],[-1,-3,"1111111"]],
	[[-10,-1,"33"],[-9,-1,"3"],[-8,-2,"332"],[-7,-2,"333"],[-6,-2,"33332"],[-5,-3,"3333332"],[-4,-4,"233333332"],[-3,-5,"23333333332"],[-2,-5,"12222222221"],[-1,-3,"1111111"]],
	[[-10,-1,"33"],[-9,0,"3"],[-8,-1,"332"],[-7,-1,"333"],[-6,-2,"33332"],[-5,-3,"3333332"],[-4,-4,"233333332"],[-3,-5,"23333333332"],[-2,-5,"12222222221"],[-1,-3,"1111111"]],
	[[-9,-1,"33"],[-8,0,"3"],[-7,-1,"333"],[-6,-2,"33332"],[-5,-3,"3333332"],[-4,-4,"233333332"],[-3,-5,"23333333332"],[-2,-5,"12222222221"],[-1,-3,"1111111"]],
]
# Round woven brim viewed from above; broad enough to shade the brow.
# Compress the horizontal plane rather than stretching the crown.
const STRAW:=[
	[[-7,-2,"33333"],[-6,-3,"3333332"],[-5,-3,"3333332"],[-4,-5,"33311111333"],[-3,-7,"233333333333332"],[-2,-6,"1222222222221"],[-1,-3,"1111111"]],
	[[-7,-2,"33333"],[-6,-3,"3333332"],[-5,-3,"3333332"],[-4,-5,"33311111333"],[-3,-7,"233333333333332"],[-2,-6,"1222222222221"],[-1,-3,"1111111"]],
	[[-7,-2,"33333"],[-6,-3,"3333332"],[-5,-3,"3333332"],[-4,-5,"33311111333"],[-3,-7,"233333333333332"],[-2,-6,"1222222222221"],[-1,-3,"1111111"]],
	[[-7,-2,"33333"],[-6,-3,"3333332"],[-5,-3,"3333332"],[-4,-5,"33311111333"],[-3,-7,"233333333333332"],[-2,-6,"1222222222221"],[-1,-3,"1111111"]],
	[[-7,-2,"33333"],[-6,-3,"3333332"],[-5,-3,"3333332"],[-4,-5,"33311111333"],[-3,-7,"233333333333332"],[-2,-6,"1222222222221"],[-1,-3,"1111111"]],
]

# An open coronet of hammered gold, with low raised fleur-like points.
# Front/back are nearly round; quarter/profile reveal the inner far rim.
# The band sits at the scalp rather than covering the face or hair.
const GOLD_MAT:=Color(.29,.83,.72,1.)
const GOLD_RAMP:=[Color("514025"),Color("836131"),Color("ac8442"),Color("d4ae64"),Color("e5c685")]
const CROWN:=[
	[[-8,-3,"3..4..2"],[-7,-4,"23.342.21"],[-6,-4,"223343221"],[-5,-4,"234434321"],[-4,-3,"1223221"]],
	[[-8,-2,"3....2"],[-7,-4,"34.32.21"],[-6,-4,"234333221"],[-5,-4,"234334321"],[-4,-3,"1223321"]],
	[[-8,-3,"3...2"],[-7,-4,"34.3.22"],[-6,-4,"23333221"],[-5,-4,"23434321"],[-4,-3,"122322"]],
	[[-8,-3,"3..2..2"],[-7,-4,"23.34.221"],[-6,-4,"234333221"],[-5,-4,"234334321"],[-4,-3,"1223221"]],
	[[-8,-3,"3..3..2"],[-7,-4,"23.342.21"],[-6,-4,"223343221"],[-5,-4,"233343321"],[-4,-3,"1223221"]],
]

static func _paint_crown(ink:Image,mat:Image,o:Vector2i,fore:Vector2,reflected:bool)->void:
	var rows:Array=CROWN[shape_index(fore)]
	var turn:=1 if fore.x>=-.01 else -1
	for row in rows:
		var y:int=row[0]
		var pattern:String=row[2]
		for i in pattern.length():
			if pattern[i]==".":continue
			var x:int=(int(row[1])+i)*turn
			var tone:=int(pattern[i])
			# The broad highlight is screen-left in either mirrored hand.
			if tone>=2:tone+=int(x<0)-int(x>1)
			_plot(ink,mat,o,Vector2i(x,y),GOLD_RAMP[clampi(tone,0,4)],GOLD_MAT,reflected)

# Independently drawn 32px item: first the inner rim, then the open
# front band and its raised, chased points. Dark gold stays metal,
# never a black fill across the open interior.
static func _gold_plane(image:Image,points:Array,rank:int)->void:
	var path:=PackedVector2Array(points)
	for y in range(2,30):
		for x in range(2,30):
			if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),path):
				var r:=rank+int(x<11 and y<19)-int(x>22)
				if rank==2 and posmod(x+2*y,9)==0:r-=1
				image.set_pixel(x,y,GOLD_RAMP[clampi(r,0,4)])

static func _crown_icon(image:Image)->void:
	# Rear wall visible through the opening, with three lower rear points.
	_gold_plane(image,[Vector2(4,14),Vector2(4,10),Vector2(8,13),Vector2(12,9),Vector2(12,5),Vector2(16,10),Vector2(21,8),Vector2(23,5),Vector2(25,11),Vector2(28,13),Vector2(27,18),Vector2(18,15),Vector2(10,16)],1)
	# Front wall slopes back gently; points and open valleys are distinct.
	_gold_plane(image,[Vector2(3,10),Vector2(7,15),Vector2(11,15),Vector2(15,9),Vector2(18,16),Vector2(22,16),Vector2(28,11),Vector2(26,23),Vector2(22,25),Vector2(12,26),Vector2(6,23)],2)
	_gold_plane(image,[Vector2(5,20),Vector2(12,23),Vector2(22,22),Vector2(27,19),Vector2(26,23),Vector2(22,25),Vector2(12,26),Vector2(6,23)],1)
	_gold_plane(image,[Vector2(5,18),Vector2(12,21),Vector2(22,20),Vector2(27,17),Vector2(26,19),Vector2(22,22),Vector2(12,23),Vector2(6,20)],3)
	# Three restrained chased bosses and the tiny bright edge of each tip.
	for p:Vector2i in [Vector2i(8,18),Vector2i(15,17),Vector2i(23,17)]:
		image.set_pixelv(p,GOLD_RAMP[0])
		image.set_pixelv(p+Vector2i(-1,-1),GOLD_RAMP[4])
	for p:Vector2i in [Vector2i(4,12),Vector2i(14,11),Vector2i(27,13)]:image.set_pixelv(p,GOLD_RAMP[4])

static func finish_dye(id:String,dye:Color)->Color:
	if id=="straw_hat":return STRAW_DYE
	if id=="skullcap":return Cloth.finish(dye)
	return Cloth.finish(dye,true) if id in ["bycocket","calotte"] else dye

static func shape_index(fore:Vector2)->int:
	if fore.y>.85:return 0
	if fore.y<-.85:return 4
	if absf(fore.x)>.95:return 2
	return 1 if fore.y>0. else 3

static func _dot(ink:Image,mat:Image,o:Vector2i,p:Vector2i,c:Color,m:Color)->void:
	var q:=o+p
	if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q):return
	ink.set_pixelv(q,c)
	if mat!=null:mat.set_pixelv(q,m)

static func _plot(ink:Image,mat:Image,o:Vector2i,p:Vector2i,c:Color,m:Color,reflected:bool)->void:
	_dot(ink,mat,o,Vector2i(-p.x,p.y) if reflected else p,c,m)

static func _feather(ink:Image,mat:Image,o:Vector2i,fore:Vector2,reflected:bool,left:Vector2)->void:
	# A feather mounted on the wearer's left, its quill tucked at the
	# brim. Curve back on the horizontal head plane, and rise upright.
	var root:=Vector2(left.x*3.-fore.x*.7,-4.+left.y*.6)
	var tip:=root+Vector2(-fore.x*2.+left.x*1.1,-7.)
	for i in range(7):
		var t:=float(i)/7.
		var p:=root.lerp(tip,t)+Vector2(left.x*sin(t*PI)*.65,0.)
		var at:=Vector2i(p.round())
		_plot(ink,mat,o,at,FEATHER[1 if i<2 else 2],FEATHER_MAT,reflected)
		if i in [3,4,5,6]:
			var offset:=Vector2i(-1,0)
			_plot(ink,mat,o,at+offset,FEATHER[3 if i in [4,5] else 2],FEATHER_MAT,reflected)
		if i in [3,5]:_plot(ink,mat,o,at+Vector2i(1,0),FEATHER[0 if i==3 else 1],FEATHER_MAT,reflected)

static func paint(ink:Image,mat:Image,anchor:Vector2i,neck:Vector2,fore:Vector2,id:String,dye:Color=DEFAULT_DYE,reflected:=false)->void:
	if id not in IDS:return
	var o:=anchor+Vector2i(neck.round())
	# Seat the beaked brim around the brow, rather than perching the
	# entire hat above the head. Move crown, brim and feather together.
	if id=="bycocket":o.y+=2
	# Solve the hat in actual screen space, then reflect only the
	# authored pixel coordinates into the canonical rig. Thus equipment
	# hand mirroring never swaps the anatomical feather or its lighting.
	if reflected:fore.x=-fore.x
	if id=="golden_crown":
		_paint_crown(ink,mat,o,fore,reflected)
		return
	var index:=shape_index(fore)
	var rows:Array=(BYCOCKET if id=="bycocket" else STRAW if id=="straw_hat" else CALOTTE if id=="calotte" else PILEUS if id=="pileus_cornutus" else SKULLCAP)[index]
	var turn:=1 if fore.x>=-.01 else -1
	var left:=Vector2(fore.y,-fore.x)
	if id=="bycocket" and left.y<-.1:_feather(ink,mat,o,fore,reflected,left)
	var material:=STRAW_MAT if id=="straw_hat" else CLOTH_MAT
	var color:=finish_dye(id,dye)
	for row in rows:
		var y:int=row[0]
		var pattern:String=row[2]
		for i in pattern.length():
			if pattern[i]==".":continue
			var x: int=(int(row[1])+i)*turn
			var screen:=x
			var tone:=int(pattern[i])+int(screen<=-1 and int(pattern[i])>=2)-int(screen>=2 and int(pattern[i])>=2)
			# One restrained fabric seam rotates with the anatomy; the
			# actual broad highlight always stays upper-left on screen.
			if id in ["calotte","skullcap"] and y in [-4,-3] and x==roundi(-fore.x*1.4) and screen>=0:tone-=1
			if id=="straw_hat" and y in [-6,-5,-3,-2] and posmod(x+roundi(fore.x*2.)+y,4)==0:tone-=1
			_plot(ink,mat,o,Vector2i(x,y),Cloth.shade(color,tone),material,reflected)
	if id=="bycocket" and left.y>=-.1:_feather(ink,mat,o,fore,reflected,left)

# Separate 32px item artwork, native and never an enlarged actor stamp.
static func _poly(image:Image,points:Array,dye:Color,tone:int,woven:=false)->void:
	var path:=PackedVector2Array(points)
	for y in range(2,30):
		for x in range(2,30):
			if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),path):
				var light:=float(x)*.065+float(y)*.032
				var t:=tone+int(light<1.17)-int(light>1.92)
				if light<.86 and tone>=2:t+=1
				if woven:
					if posmod(x+2*y,7)==0 and y%2==0:t-=1
					elif posmod(x+y*3,11)==0:t+=1
				elif tone>=2 and posmod(x*5+y*9,37)==0:t-=1
				image.set_pixel(x,y,Cloth.shade(dye,t))

static func icon_image(id:String,dye:Color=DEFAULT_DYE)->Image:
	var art:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var d:=finish_dye(id,dye)
	match id:
		"golden_crown":_crown_icon(art)
		"bycocket":
			_poly(art,[Vector2(4,17),Vector2(7,12),Vector2(20,14),Vector2(28,20),Vector2(25,24),Vector2(15,24),Vector2(5,21)],d,1)
			_poly(art,[Vector2(7,12),Vector2(10,8),Vector2(16,7),Vector2(21,10),Vector2(23,16),Vector2(27,20),Vector2(18,20),Vector2(9,17)],d,3)
			_poly(art,[Vector2(4,15),Vector2(10,18),Vector2(17,21),Vector2(27,20),Vector2(26,22),Vector2(17,23),Vector2(8,20)],d,2)
			# Worn feather, native connected quill and tapered vanes.
			for i in range(13):
				var at:=Vector2i(12-roundi(i*.60),16-i)
				art.set_pixelv(at,FEATHER[2])
				if i in range(4,11):
					art.set_pixelv(at+Vector2i(-1,0),FEATHER[3])
					if i%2==0:art.set_pixelv(at+Vector2i(1,0),FEATHER[1])
		"straw_hat":
			_poly(art,[Vector2(3,18),Vector2(8,13),Vector2(19,12),Vector2(28,16),Vector2(30,21),Vector2(24,25),Vector2(13,27),Vector2(5,24)],d,2,true)
			_poly(art,[Vector2(3,18),Vector2(8,14),Vector2(19,13),Vector2(28,17),Vector2(29,20),Vector2(24,23),Vector2(13,25),Vector2(5,22)],d,3,true)
			_poly(art,[Vector2(9,10),Vector2(13,7),Vector2(20,8),Vector2(24,12),Vector2(23,17),Vector2(17,20),Vector2(10,17),Vector2(8,14)],d,3,true)
			_poly(art,[Vector2(9,14),Vector2(16,17),Vector2(23,14),Vector2(23,17),Vector2(17,20),Vector2(10,17)],d,1,true)
		"calotte":
			_poly(art,[Vector2(4,18),Vector2(6,11),Vector2(11,7),Vector2(19,7),Vector2(25,11),Vector2(28,17),Vector2(25,23),Vector2(17,26),Vector2(8,23)],d,3)
			_poly(art,[Vector2(4,18),Vector2(9,21),Vector2(17,23),Vector2(26,19),Vector2(28,17),Vector2(25,23),Vector2(17,26),Vector2(8,23)],d,1)
			for i in range(7):art.set_pixel(15+i/3,8+i,Cloth.shade(d,2))
		"pileus_cornutus":
			_poly(art,[Vector2(3,22),Vector2(8,18),Vector2(20,17),Vector2(28,20),Vector2(29,24),Vector2(24,28),Vector2(12,28),Vector2(5,25)],d,1)
			_poly(art,[Vector2(7,20),Vector2(10,15),Vector2(13,11),Vector2(15,7),Vector2(15,4),Vector2(17,4),Vector2(18,7),Vector2(20,11),Vector2(22,16),Vector2(25,21),Vector2(19,24),Vector2(12,24)],d,3)
			_poly(art,[Vector2(4,21),Vector2(12,24),Vector2(20,24),Vector2(28,21),Vector2(27,24),Vector2(20,27),Vector2(12,26),Vector2(5,24)],d,2)
		"skullcap":
			_poly(art,[Vector2(5,19),Vector2(5,12),Vector2(9,6),Vector2(16,5),Vector2(24,9),Vector2(27,15),Vector2(27,23),Vector2(23,27),Vector2(20,24),Vector2(20,19),Vector2(13,17),Vector2(11,23),Vector2(8,25)],d,3)
			_poly(art,[Vector2(5,19),Vector2(9,17),Vector2(13,16),Vector2(20,18),Vector2(20,23),Vector2(18,21),Vector2(13,20),Vector2(11,24),Vector2(8,25)],d,1)
			for i in range(8):art.set_pixel(16+i/4,6+i,Cloth.shade(d,2))
	return art
