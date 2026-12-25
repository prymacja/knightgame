extends RefCounted

## Native clerical implements: a plain wooden shepherd's crook and
## a suspended dark steel thurible. No hitboxes, flame or illumination.
const ITEMS:=["crozier","censer"]
const WOOD_MAT:=Color(.025,.31,0.,1.)
const IRON_MAT:=Color(.085,.43,.04,1.)
const CHAIN_MAT:=Color(.065,.40,.04,1.)
const WOOD:=[Color("483528"),Color("654a32"),Color("86623c"),Color("a17c50")]
const IRON:=[Color("282b29"),Color("383e3c"),Color("4a5351"),Color("646e69"),Color("858b80")]

static func sway(clock:float)->int:
	# Five native positions, with a slow, smooth periodic oscillation.
	return roundi(sin(clock*TAU/2.6)*2.)

static func arm_pose(item:String,shoulder:Vector2,j:Dictionary,side:int)->Dictionary:
	# A true vertical upper arm and horizontal, forward bent forearm.
	# Orthographic depth projects horizontal fore-aft length by .51.
	var forward:Vector2=j.fore*Vector2(1.,.51)
	var outward:Vector2=j.right*Vector2(1.,.51)*side
	var elbow:=shoulder+Vector2.DOWN*7.+outward*.8
	var reach:=7.4 if float(j.right.y)*side<-.25 else 5.8
	var grip:=elbow+forward*reach+outward*1.8
	# Use the actual avatar's contact line: at-ease boot anchors are
	# centered at -2.5 texels, ordinary toes at -2. Project the plant
	# just ahead of the same anatomical foot, rather than at sheet zero.
	var planted_y:float=-2.5+float(j.right.y)*side*1.6 if j.clip=="AtEase" else -2.+float(j.stance.y)*side
	var ground:=Vector2(grip.x,planted_y+float(j.fore.y)*1.5)
	# Keep the suspended container a little farther out from the coat;
	# the hand and chain pivot are one exact anchor.
	if item=="censer":
		elbow+=Vector2.UP*.75
		grip+=outward*.75+forward*.45+Vector2.UP*3.75
		ground.x=grip.x
	return {"elbow":elbow,"grip":grip,"ground":ground}

static func _dot(ink:Image,mat:Image,o:Vector2i,p:Vector2,color:Color,material:Color)->void:
	var q:=o+Vector2i(p.round())
	if Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q):
		ink.set_pixelv(q,color)
		if mat!=null:mat.set_pixelv(q,material)

static func _stroke(ink:Image,mat:Image,o:Vector2i,a:Vector2,b:Vector2,ramp:Array,material:Color,level:int,grain:=false)->void:
	# Native 8-connected path, including every projected thin connector.
	var n:=maxi(1,ceili(maxf(absf(a.x-b.x),absf(a.y-b.y))*1.5))
	for i in range(n+1):
		var shade:=clampi(level-int(grain and (i%7==3 or i%11==8)),0,ramp.size()-1)
		_dot(ink,mat,o,a.lerp(b,float(i)/n),ramp[shade],material)

static func paint(ink:Image,mat:Image,o:Vector2i,item:String,grip:Vector2,fore:Vector2,ground_y:float,phase:int,far:bool,mirrored:=false)->void:
	if item=="crozier":crozier(ink,mat,o,grip,fore,ground_y,far,mirrored)
	elif item=="censer":censer(ink,mat,o,grip,ground_y,phase,far,mirrored)

static func crozier(ink:Image,mat:Image,o:Vector2i,grip:Vector2,fore:Vector2,ground_y:float,far:bool,mirrored:bool)->void:
	var bottom:=Vector2(grip.x,ground_y)
	# A straight 40-native-texel wooden staff, approximately a head taller
	# than the unhelmeted character. The crook curves forward in its own
	# vertical plane; it foreshortens on the north/south axis.
	var neck:=bottom+Vector2.UP*35.
	var hook_x:=fore.x
	if absf(hook_x)<.2:hook_x=.36 if fore.y>=0. else -.36
	var hook_axis:=Vector2(hook_x,fore.y*.14)
	var points:=[neck,neck+Vector2.UP*3.+hook_axis,neck+Vector2.UP*5.+hook_axis*2.5,neck+Vector2.UP*5.+hook_axis*4.5,neck+Vector2.UP*3.5+hook_axis*5.5,neck+Vector2.UP*1.5+hook_axis*5.,neck+Vector2.UP*.5+hook_axis*3.75]
	var light:=Vector2.RIGHT if mirrored else Vector2.LEFT
	# The shaft is only one native column, except its cut end and the
	# curved hook's selective highlight. Pale end grain, not gold trim.
	_stroke(ink,mat,o,bottom,neck,WOOD,WOOD_MAT,1 if far else 2,true)
	for y in range(roundi(neck.y)+3,roundi(bottom.y)-1,7):
		_dot(ink,mat,o,Vector2(bottom.x,y),WOOD[2 if far else 3],WOOD_MAT)
	for i in range(points.size()-1):
		_stroke(ink,mat,o,points[i],points[i+1],WOOD,WOOD_MAT,2 if far else 3)
	# Two joined underside/shadow pixels describe the round bent wood.
	_dot(ink,mat,o,Vector2(points[2])-light,WOOD[1],WOOD_MAT)
	_dot(ink,mat,o,Vector2(points[3])-light,WOOD[1],WOOD_MAT)
	_dot(ink,mat,o,bottom,WOOD[1],WOOD_MAT)

static func censer_center(grip:Vector2,ground_y:float,phase:int)->Vector2:
	return Vector2(grip.x+float(phase),ground_y-5.-float(abs(phase))*.5).round()

static func censer(ink:Image,mat:Image,o:Vector2i,grip:Vector2,ground_y:float,phase:int,far:bool,mirrored:bool)->void:
	# The longer, taut chains suspend the vessel just above the local
	# ground; the small pendulum arc raises it one texel at either extreme.
	var center:=censer_center(grip,ground_y,phase)
	paint_censer_at(ink,mat,o,grip,center,far,mirrored)

static func paint_censer_at(ink:Image,mat:Image,o:Vector2i,grip:Vector2,center:Vector2,far:bool,mirrored:bool)->void:
	# Exactly two opposed suspension chains, gathered at the hand and
	# attached at the widest rim. The central triangular gap is open.
	var light:=1 if mirrored else -1
	for side in [-1,1]:
		var a:=center+Vector2(side*2,0.)
		_stroke(ink,mat,o,grip,a,IRON,CHAIN_MAT,2 if far or side!=light else 3,true)
	# Slim five-texel domed steel lid and rounded bowl. Keep the same
	# upper lid anchor for smoke and the lower vessel close to the ground.
	var rows:=["..2..",".232.",".323.","23332",".323.","..1.."]
	for y in rows.size():
		var row:String=rows[y]
		for x in row.length():
			if row[x]==".":continue
			var sx:=x-2
			var col:=int(row[x])
			if y in [1,2,3,4]:
				# Shade relative to the upper-left world light rather than
				# the mirrored hand. No bright rim around the full vessel.
				col=clampi(col+int(sx==light)-int(sx==-light)-int(far),1,3)
			_dot(ink,mat,o,center+Vector2(sx,y-3),IRON[col],IRON_MAT)
	_dot(ink,mat,o,center+Vector2(0,-1),IRON[0],IRON_MAT)
	_dot(ink,mat,o,center+Vector2(light,0),IRON[2 if far else 3],IRON_MAT)

static func icon_image(item:String)->Image:
	var art:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var o:=Vector2i.ZERO
	if item=="crozier":
		# Lay the staff at the same 45-degree angle as other long gear.
		var base:=Vector2(4,27)
		var u:=Vector2(1,-1).normalized()
		var v:=Vector2(1,1).normalized()
		var top:=base+u*27.
		_stroke(art,null,o,base,top,WOOD,WOOD_MAT,2,true)
		_stroke(art,null,o,base+v,top+v,WOOD,WOOD_MAT,1,true)
		_stroke(art,null,o,base-v,top-v,WOOD,WOOD_MAT,3,true)
		var points:=[top,top+u*3.,top+u*4.+v*2.,top+u*3.+v*5.,top+v*6.,top-u*2.+v*4.5]
		for i in range(points.size()-1):
			_stroke(art,null,o,points[i],points[i+1],WOOD,WOOD_MAT,2)
			_stroke(art,null,o,points[i]-v,points[i+1]-v,WOOD,WOOD_MAT,3)
		_dot(art,null,o,base,WOOD[1],WOOD_MAT)
	else:
		# Two opposed suspension chains converge into an unobtrusive
		# hand ring. The compact steel bowl is narrower than its old
		# bulbous silhouette, keeping more of the native cell empty.
		var ring:=Vector2(23,5)
		for p in [Vector2(22,4),Vector2(22,5),Vector2(23,3),Vector2(24,4),Vector2(24,5),Vector2(23,6)]:
			_dot(art,null,o,p,IRON[3 if p.x<23 else 2],CHAIN_MAT)
		for anchor in [Vector2(7,22),Vector2(16,22)]:
			_stroke(art,null,o,ring+Vector2(0,1),anchor,IRON,CHAIN_MAT,2,true)
		var body:=["....22....","...2332...","..233322..",".23313221.","2333233221","2333333221",".33233221.","..322221..","...2221...","....11...."]
		for y in body.size():
			var row:String=body[y]
			for x in row.length():
				if row[x]==".":continue
				_dot(art,null,o,Vector2(7+x,17+y),IRON[int(row[x])],IRON_MAT)
	return art
