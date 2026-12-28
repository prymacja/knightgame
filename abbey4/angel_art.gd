extends RefCounted

## Native orthographic wing rig. All coordinates are model-local texels:
## X across the back, Y forward, Z up. Flight feathers are rooted on
## the jointed scapular shelf; nothing is scaled from a prepainted sprite.
const CLIPS:={"WingSpread":12,"WingFold":12,"WingFlap":16,"WingOpen":1,"Protect":1}
# Distinct held forward-wrap pose, never an interpolation of the
# ordinary spread/fold/flap bank.
const PROTECT_PHASE:=Vector2(1.,2.)
const HAIR_SWATCHES:=["d4c8ae","c8aa61","b36b36"]
const HAIR_NAMES:=["White","Yellow","Orange"]
const FEATHER_MAT:=Color(.028,.39,.0,1.)
const HALO_MAT:=Color(.035,.30,.015,1.)
const FEATHER:=[Color("807b6b"),Color("a09a86"),Color("bfb8a4"),Color("d4cdb9"),Color("eee5ce"),Color("f7eed7")]
const HALO_FILL:=Color("d9a83b")
const HALO_RIM:=Color("f1ce6b")
const HALO_LIGHT:=Color("f9e3a4")
const CELL:=Vector2i(144,150)
# Enlarged working canvas for extended flight feathers. The folded
# geometry keeps its original canvas and pivot for exact prior pigment.
const PIVOT:=Vector2i(72,67)
# Small local texture bank: 8 directions, 2 sides, a bounded set of wing
# keyframes. This geometry is independent of every equipped outfit.
static var _wings:Dictionary={}
static var _protected:Dictionary={}
static var _used:Dictionary={}
static var _tick:=0
const CACHE_LIMIT:=192

static func active(look:Dictionary)->bool:return bool(look.get("angel",false))
static func label(clip:String)->String:
	match clip:
		"WingSpread":return "Spread wings"
		"WingFold":return "Fold wings"
		"WingFlap":return "Flap wings"
		"WingOpen":return "Wings open"
	return clip
static func fps(_clip:String)->float:return 12.

static func motion(clip:String,frame:int,open:=false)->Vector2:
	if clip=="Protect":return PROTECT_PHASE
	if clip=="WingSpread":return Vector2(smoothstep(0.,11.,float(clampi(frame,0,11))),0.)
	if clip=="WingFold":return Vector2(1.-smoothstep(0.,11.,float(clampi(frame,0,11))),0.)
	if clip=="WingFlap":
		# Anchored endpoint, then lift, powerful downstroke, recovery.
		var t:=float(clampi(frame,0,15))/15.
		var stroke:=sin(t*TAU) if frame not in [0,15] else 0.
		return Vector2(1.,stroke*(.48 if stroke>=0. else .52))
	if clip=="WingOpen" or open:return Vector2(1.,0.)
	return Vector2.ZERO

static func front_side(fore:Vector2,right:Vector2,side:int)->bool:
	# Rear views see the two wing roots above the worn cape. In profile
	# and front quarters, the camera-side wing crosses the equipment
	# plane while its opposite remains behind the body. Frontal wings
	# both remain behind the figure.
	if fore.y<-.35:return true
	return right.y*side>.35

static func _project(p:Vector3,fore:Vector2,side:int)->Vector2:
	var across:=Vector2(-fore.y,fore.x)
	return Vector2(across.x*p.x*side+fore.x*p.y,(across.y*p.x*side+fore.y*p.y)*.52-p.z)

static func _bend(p:Vector3,stroke:float,down_scale:float)->Vector3:
	# Rotate outboard mass around the shoulder on the vertical plane.
	# Each distal flight feather follows its growing moment arm; root
	# stays at the same anatomical shoulder through every flap frame.
	var a:=stroke*clampf((p.x-2.)/48.,0.,1.)
	var x:=p.x-2.
	var z:=p.z
	return Vector3(2.+x*cos(a)-z*sin(a),p.y,(x*sin(a)+z*cos(a))*(down_scale if z<0. else 1.))

static func _poly(ink:Image,mat:Image,poly:PackedVector2Array,tone:int,texture:=false)->void:
	var rect:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:rect=rect.expand(p)
	var minp:=Vector2i(rect.position.floor())-Vector2i.ONE
	var maxp:=Vector2i(rect.end.ceil())+Vector2i.ONE
	var center:=rect.get_center()
	for y in range(maxi(0,minp.y),mini(ink.get_height(),maxp.y+1)):
		for x in range(maxi(0,minp.x),mini(ink.get_width(),maxp.x+1)):
			var q:=Vector2(x+.5,y+.5)
			if not Geometry2D.is_point_in_polygon(q,poly):continue
			var light:=1 if q.x<center.x-.5 and q.y<center.y else 0
			var level:=tone+light-int(q.x>center.x+rect.size.x*.25 and q.y>center.y)
			# Sparse tonal clusters inside a real feather, never an outline
			# or stray pixels beyond the actual feather vane silhouette.
			if texture and posmod(x*5+y*3,29)==0:level-=1
			ink.set_pixel(x,y,FEATHER[clampi(level,0,FEATHER.size()-1)])
			mat.set_pixel(x,y,FEATHER_MAT)

static func _wing_project(p:Vector3,fore:Vector2,side:int,projector:Callable)->Vector2:
	if projector.is_valid():return projector.call(p,side)
	return _project(p,fore,side)

static func _feather(ink:Image,mat:Image,base:Vector3,tip:Vector3,width:float,fore:Vector2,side:int,stroke:float,down:float,tone:int,cover:=false,spread:=0.,pivot:=PIVOT,projector:=Callable())->void:
	var b:=Vector2(pivot)+_wing_project(_bend(base,stroke,down),fore,side,projector)
	var t:=Vector2(pivot)+_wing_project(_bend(tip,stroke,down),fore,side,projector)
	if b.distance_to(t)<1.:return
	# Broad vane is projected from the local wing plane. The center
	# shaft curves slightly outwards; outer remiges taper to a clear
	# pointed end, while the smaller coverts remain softly rounded.
	var d:Vector3=(tip-base).normalized()
	var folded_normal:=d.cross(Vector3(0.,1.,.34)).normalized()
	var open_normal:=d.cross(Vector3(0.,1.,.25)).normalized()
	var normal:=folded_normal.lerp(open_normal,spread).normalized()
	var mid_3:=base.lerp(tip,.52)+normal*.40
	var mid:=Vector2(pivot)+_wing_project(_bend(mid_3,stroke,down),fore,side,projector)
	var w3:=normal*width*.5
	var w:=_wing_project(_bend(mid_3+w3,stroke,down),fore,side,projector)-_wing_project(_bend(mid_3,stroke,down),fore,side,projector)
	# Keep real folded feather thickness, but the broad opened
	# remiges twist independently along their shafts. Even from a
	# foreshortened side view they retain a readable curved vane.
	var minimum_vane:=lerpf(.40,maxf(1.05,width*.24),spread)
	if spread==0.:
		if w.length()<.40:w=(t-b).normalized().orthogonal()*.40
	else:
		var cross:=(t-b).normalized().orthogonal()
		var lateral:=w.dot(cross)
		if absf(lateral)<minimum_vane:
			w+=cross*((-minimum_vane if lateral<0. else minimum_vane)-lateral)
	var tip_w:=w*lerpf(.23,.13 if not cover else .28,spread)
	var plane:=PackedVector2Array([b-w*.20,b.lerp(mid,.55)-w*.73,mid-w,t.lerp(mid,.28)-w*.55,t-tip_w,t+tip_w,t.lerp(mid,.28)+w*.55,mid+w,b.lerp(mid,.55)+w*.73,b+w*.20])
	_poly(ink,mat,plane,tone,true)
	# Thin, subdued rachis plane and a broad feather face highlight,
	# truncated at the feather tip. Use only pixels inside this vane.
	var highlight:=PackedVector2Array([b.lerp(mid,.35),mid-w*.13,t.lerp(mid,.22)-w*.12,t.lerp(mid,.20)+w*.21,mid+w*.43,b.lerp(mid,.48)+w*.42])
	if w.length()>.65:_poly(ink,mat,highlight,mini(tone+1,4),false)
	# Edge-on flight feathers can be <1 texel wide after projection;
	# preserve the anatomically continuous feather shaft without using
	# a dark outline. It joins any aliased gaps along its curved vane.
	for segment in [[b,mid],[mid,t]]:
		var a:Vector2=segment[0]
		var z:Vector2=segment[1]
		var steps:=maxi(1,ceili(a.distance_to(z)*2.))
		for q in range(steps+1):
			var p:=Vector2i(a.lerp(z,float(q)/steps).floor())
			if Rect2i(Vector2i.ZERO,ink.get_size()).has_point(p) and ink.get_pixelv(p).a<.99:
				ink.set_pixelv(p,FEATHER[clampi(tone+1,0,4)])
				mat.set_pixelv(p,FEATHER_MAT)

# The longer extended bones and remiges retain their shared shoulder
# attachment. This is native geometry, not an image magnification: the
# individual feather vane widths, shading and rachises are rasterized
# afresh at the same texel pitch. The folded landmarks stay untouched.
static func _extended(p:Vector3)->Vector3:
	# The opened scapula-to-wrist arc rises around the shoulder, then
	# sweeps down and forward toward the long primaries. In model
	# depth the distal wing wraps around the figure, rather than
	# simply forming a flat spread behind it.
	var u:=clampf((p.x-1.6)/25.8,0.,1.)
	var arch:=13.*sin(u*PI)-22.*pow(u,3.)
	var forward_wrap:=10.*u*u
	return Vector3(1.6+(p.x-1.6)*1.87,-2.4+(p.y+2.4)*1.62+forward_wrap,p.z*1.50+arch)

static func _wing_geometry(fore:Vector2,side:int,spread:float,stroke:float,down:float,projector:=Callable())->Array:
	var cell:=Vector2i(86,92) if spread==0. and not projector.is_valid() else CELL
	var pivot:=Vector2i(43,38) if spread==0. and not projector.is_valid() else PIVOT
	var ink:=Image.create_empty(cell.x,cell.y,false,Image.FORMAT_RGBA8)
	var mat:=ink.duplicate()
	# The elbow/wrist shelf is a thick feathered shoulder plane, with
	# primary feathers rooted to the outer wrist and secondary remiges
	# attached along the inner arm. Interpolate all joint landmarks.
	var folded:=[Vector3(1.7,-2.8,0.),Vector3(3.8,-4.8,9.),Vector3(7.5,-8.6,14.),Vector3(10.,-11.2,10.),Vector3(11.,-13.,3.),Vector3(8.7,-11.5,-10.),Vector3(4.,-5.8,-10.)]
	var opened:=[Vector3(1.6,-2.4,0.),Vector3(5.,-2.7,4.),Vector3(11.,-3.8,9.),Vector3(16.,-.6,10.5),Vector3(19.2,4.9,9.5),Vector3(16.7,1.8,-1.),Vector3(5.,-2.,-5.)]
	var shelf:=PackedVector2Array()
	for i in folded.size():
		shelf.append(Vector2(pivot)+_wing_project(_bend(Vector3(folded[i]).lerp(_extended(opened[i]),spread),stroke,down),fore,side,projector))
	# Outermost primaries are longer and overlap the inner secondary
	# row. Folded length follows the ground clearance of the pose.
	var far:=fore.y>.3 or Vector2(-fore.y,fore.x).y*side<-.2
	for i in range(13):
		var u:=float(i)/12.
		var fb:=Vector3(2.8+7.8*sin(u*PI*.57),-4.0-8.1*u,1.+12.*sin(u*PI*.76))
		var ft:=Vector3(3.3+8.9*sin(u*PI*.69),-5.4-10.0*u,-11.-19.5*u)
		var ob:=Vector3(3.1+15.9*u,-3.0+8.4*u*u,1.5+7.5*sin(u*PI*.72))
		# The longer inner/middle primaries fill out the crescent below
		# the existing wrist height. Stagger the neighboring vane ends
		# slightly so individual tips remain legible even head-on.
		var outer_drape:=15.5*sin(u*PI)*smoothstep(.05,.46,u)+2.7*sin(u*PI)*float(i%2)
		var ot:=Vector3(5.+22.4*u,-5.0+13.5*u*u,-8.1+8.9*u+3.4*u*u-outer_drape)
		var b:=fb.lerp(_extended(ob),spread)
		var t:=ft.lerp(_extended(ot),spread)
		var w:=lerpf(3.7,7.8,spread)*(1.-lerpf(.20,.12,spread)*u)
		# The downward-facing row is slightly warmer grey; preserve
		# whites and upper-plane highlight on the near back feathers.
		_feather(ink,mat,b,t,w,fore,side,stroke,down,1+int(not far)+int(i%3==1),false,spread,pivot,projector)
	_poly(ink,mat,shelf,2+int(not far),true)
	# Layer shorter greater coverts over the primary/secondary roots.
	for i in range(11):
		var u:=float(i)/10.
		var b:=Vector3(2.4+7.0*sin(u*PI*.58),-3.6-7.5*u,3.+10.3*sin(u*PI*.78)).lerp(_extended(Vector3(3.+15.2*u,-2.3+7.4*u*u,3.2+5.6*sin(u*PI*.74))),spread)
		var t:=Vector3(3.2+7.6*sin(u*PI*.71),-4.7-8.5*u,-4.-7.7*u).lerp(_extended(Vector3(4.4+18.6*u,-3.0+9.1*u*u,-2.7+6.2*u)),spread)
		_feather(ink,mat,b,t,lerpf(2.9,5.8,spread),fore,side,stroke,down,3+int(not far),true,spread,pivot,projector)
	# Small overlapping marginal coverts and scapular feathers round
	# the upper leading edge instead of producing a flat polygon fan.
	for i in range(8):
		var u:=float(i)/7.
		var b:=Vector3(2.4+6.6*u,-3.0-7.3*u,3.+10.0*sin(u*PI*.66)).lerp(_extended(Vector3(2.6+16.9*u,-2.5+7.1*u*u,2.4+7.9*sin(u*PI*.7))),spread)
		var t:=b+Vector3(lerpf(1.3,2.7,spread),0.,lerpf(-3.6,-5.4,spread))
		_feather(ink,mat,b,t,lerpf(3.0,5.2,spread),fore,side,stroke,down,3+int(not far),true,spread,pivot,projector)
	_connected_wing(ink,mat)
	var bounds:=ink.get_used_rect()
	var unclipped:=bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<cell.x and bounds.end.y<cell.y
	# Cache only the used native region. The extended wings do not keep
	# larger empty RGBA pages in the shared bounded atlas.
	return [ink.get_region(bounds),mat.get_region(bounds),pivot-bounds.position,unclipped]

# A horizontal arc in model space: shoulder roots stay at the scapula,
# leading shelf travels around the ribs, distal remiges sweep inward.
# Each feather is rasterized anew instead of squeezing the open plate.
static func protect_point(p:Vector3)->Vector3:
	var u:=clampf((p.x-1.6)/25.8,0.,1.)
	var angle:=3.135*u
	var radial:=p.y-(-2.4+8.5*u*u)
	return Vector3(maxf(.85,lerpf(1.65,.85,u*u)+(23.0+radial*.55)*sin(angle)),-2.4+19.*(1.-cos(angle))-radial*cos(angle)*.55,p.z*1.03+7.*sin(u*PI)-8.5*pow(u,3.))

static func _protect_poly(ink:Image,mat:Image,depth:PackedFloat32Array,points:Array[Vector3],fore:Vector2,side:int,tone:int,bias:float,texture:=false)->void:
	var poly:=PackedVector2Array()
	var heights:=PackedFloat32Array()
	var across:=Vector2(-fore.y,fore.x)
	for raw:Vector3 in points:
		var p:=protect_point(raw)
		poly.append(Vector2(PIVOT)+_project(p,fore,side))
		var ground:=across.y*p.x*side+fore.y*p.y
		heights.append(ground+.52*p.z+bias)
	var tri:=Geometry2D.triangulate_polygon(poly)
	if tri.is_empty():return
	var rect:=Rect2(poly[0],Vector2.ZERO)
	for point in poly:rect=rect.expand(point)
	var minp:=Vector2i(rect.position.floor()).max(Vector2i.ZERO)
	var maxp:=Vector2i(rect.end.ceil()).min(CELL-Vector2i.ONE)
	var center:=rect.get_center()
	# Interpolate physical view depth in the same triangles that supply
	# pigment. A single vane can cross from behind the torso to in front.
	for i in range(0,tri.size(),3):
		var a:=poly[tri[i]]
		var b:=poly[tri[i+1]]
		var c:=poly[tri[i+2]]
		var ab:=b-a
		var ac:=c-a
		var det:=ab.cross(ac)
		if absf(det)<.00001:continue
		var bounds:=Rect2(a,Vector2.ZERO).expand(b).expand(c)
		var lo:=Vector2i(bounds.position.floor()).max(minp)
		var hi:=Vector2i(bounds.end.ceil()).min(maxp)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var q:=Vector2(x+.5,y+.5)
				var v:=q-a
				var w1:=v.cross(ac)/det
				var w2:=ab.cross(v)/det
				if w1<-.00001 or w2<-.00001 or w1+w2>1.00001:continue
				var d:=heights[tri[i]]*(1.-w1-w2)+heights[tri[i+1]]*w1+heights[tri[i+2]]*w2
				var at:=y*CELL.x+x
				if d<depth[at]:continue
				depth[at]=d
				var level:=tone+int(q.x<center.x-.5 and q.y<center.y)-int(q.x>center.x+rect.size.x*.25 and q.y>center.y)
				if texture and posmod(x*5+y*3,29)==0:level-=1
				ink.set_pixel(x,y,FEATHER[clampi(level,0,FEATHER.size()-1)])
				mat.set_pixel(x,y,FEATHER_MAT)

static func _protect_feather(ink:Image,mat:Image,depth:PackedFloat32Array,b:Vector3,t:Vector3,width:float,fore:Vector2,side:int,tone:int,bias:float,cover:=false)->void:
	var normal:Vector3=(t-b).normalized().cross(Vector3(0.,1.,.25)).normalized()
	var mid:=b.lerp(t,.52)+normal*.24
	var w:=normal*width*.5
	var tip_w:=w*(.27 if cover else .12)
	var edge:Array[Vector3]=[b-w*.20,b.lerp(mid,.55)-w*.73,mid-w,t.lerp(mid,.28)-w*.55,t-tip_w,t+tip_w,t.lerp(mid,.28)+w*.55,mid+w,b.lerp(mid,.55)+w*.73,b+w*.20]
	_protect_poly(ink,mat,depth,edge,fore,side,tone,bias,true)
	var shaft:Array[Vector3]=[b.lerp(mid,.35),mid-w*.13,t.lerp(mid,.22)-w*.12,t.lerp(mid,.20)+w*.21,mid+w*.43,b.lerp(mid,.48)+w*.42]
	_protect_poly(ink,mat,depth,shaft,fore,side,mini(tone+1,4),bias+.012)
	# At grazing angles a curved vane can become thinner than a texel.
	# Retain its real center shaft, not random surrounding speckle.
	var across:=Vector2(-fore.y,fore.x)
	for segment:Array in [[b,mid],[mid,t]]:
		var a:Vector3=segment[0]
		var z:Vector3=segment[1]
		var steps:=maxi(1,ceili(protect_point(a).distance_to(protect_point(z))*2.))
		for q in range(steps+1):
			var p:=protect_point(a.lerp(z,float(q)/steps))
			var at:=Vector2i((Vector2(PIVOT)+_project(p,fore,side)).floor())
			if not Rect2i(Vector2i.ZERO,CELL).has_point(at):continue
			if ink.get_pixelv(at).a>.99:continue
			var ground:=across.y*p.x*side+fore.y*p.y
			depth[at.y*CELL.x+at.x]=ground+.52*p.z+bias
			ink.set_pixelv(at,FEATHER[clampi(tone+1,0,4)])
			mat.set_pixelv(at,FEATHER_MAT)

static func _protect_single(fore:Vector2,side:int)->Array:
	var heading:=posmod(roundi(fore.angle()*8./TAU),8)
	var key:=[heading,side]
	if _protected.has(key):return _protected[key]
	var ink:=Image.create_empty(CELL.x,CELL.y,false,Image.FORMAT_RGBA8)
	var mat:=ink.duplicate()
	var depth:=PackedFloat32Array()
	depth.resize(CELL.x*CELL.y);depth.fill(-INF)
	var far:=fore.y>.3 or Vector2(-fore.y,fore.x).y*side<-.2
	for i in range(13):
		var u:=float(i)/12.
		var b:=Vector3(3.1+15.9*u,-3.0+8.4*u*u,1.5+7.5*sin(u*PI*.72))
		var drape:=13.*sin(u*PI)*smoothstep(.05,.46,u)+2.4*sin(u*PI)*float(i%2)
		var t:=Vector3(5.+22.4*u,-5.0+13.5*u*u,-8.1+8.9*u+3.4*u*u-drape)
		_protect_feather(ink,mat,depth,b,t,7.8*(1.-.12*u),fore,side,1+int(not far)+int(i%3==1),0.)
	# Sample the curved shelf, never fill the central cavity with a flat fan.
	for i in range(12):
		var u:=float(i)/12.
		var v:=float(i+1)/12.
		var b:=Vector3(1.6+17.6*u,-2.4+7.3*u*u,9.5*sin(u*PI*.65))
		var c:=Vector3(1.6+17.6*v,-2.4+7.3*v*v,9.5*sin(v*PI*.65))
		var lower:=Vector3(0.,-.7,-6.5)
		_protect_poly(ink,mat,depth,[b,c,c+lower,b+lower],fore,side,2+int(not far),.08,true)
	for i in range(11):
		var u:=float(i)/10.
		var b:=Vector3(3.+15.2*u,-2.3+7.4*u*u,3.2+5.6*sin(u*PI*.74))
		var t:=Vector3(4.4+18.6*u,-3.0+9.1*u*u,-2.7+6.2*u)
		_protect_feather(ink,mat,depth,b,t,5.8,fore,side,3+int(not far),.22,true)
	for i in range(8):
		var u:=float(i)/7.
		var b:=Vector3(2.6+16.9*u,-2.5+7.1*u*u,2.4+7.9*sin(u*PI*.7))
		_protect_feather(ink,mat,depth,b,b+Vector3(2.7,0.,-5.4),5.2,fore,side,3+int(not far),.40,true)
	_connected_wing(ink,mat)
	# Close only truly isolated projection pinholes, not the intentional
	# cavity or the serrated feather edge.
	var box:=ink.get_used_rect()
	var holes:Array[Vector2i]=[]
	for y in range(box.position.y+1,box.end.y-1):
		for x in range(box.position.x+1,box.end.x-1):
			if ink.get_pixel(x,y).a>0.:continue
			if ink.get_pixel(x-1,y).a>0. and ink.get_pixel(x+1,y).a>0. and ink.get_pixel(x,y-1).a>0. and ink.get_pixel(x,y+1).a>0.:holes.append(Vector2i(x,y))
	for p in holes:
		var q:=p+Vector2i.UP
		ink.set_pixelv(p,ink.get_pixelv(q))
		mat.set_pixelv(p,FEATHER_MAT)
		depth[p.y*CELL.x+p.x]=depth[q.y*CELL.x+q.x]
	var entry:=[ink,mat,depth]
	_protected[key]=entry
	return entry

static func _protect_pair(fore:Vector2)->Array:
	var heading:=posmod(roundi(fore.angle()*8./TAU),8)
	var key:=[heading,0]
	if _protected.has(key):return _protected[key]
	var left:=_protect_single(fore,-1)
	var right:=_protect_single(fore,1)
	var rear:=Image.create_empty(CELL.x,CELL.y,false,Image.FORMAT_RGBA8)
	var near:=rear.duplicate()
	var rear_mat:=rear.duplicate()
	var near_mat:=rear.duplicate()
	for y in range(CELL.y):
		for x in range(CELL.x):
			var at:=y*CELL.x+x
			var l:bool=left[0].get_pixel(x,y).a>0.
			var r:bool=right[0].get_pixel(x,y).a>0.
			if not l and not r:continue
			var piece:Array=left if l and (not r or left[2][at]>=right[2][at]) else right
			# Recover ground-plane depth from projected y and true
			# camera depth. Positive means in front of the ribs.
			var ground:float=(float(piece[2][at])+.52*(float(y)+.5-PIVOT.y))/1.2704
			var out:Image=near if ground>1.8 else rear
			var response:Image=near_mat if ground>1.8 else rear_mat
			out.set_pixel(x,y,piece[0].get_pixel(x,y))
			response.set_pixel(x,y,piece[1].get_pixel(x,y))
	var result:=[rear,rear_mat,near,near_mat]
	_protected[key]=result
	return result

static func _place_protect(ink:Image,mat:Image,native:Image,response:Image,anchor:Vector2i,root:Vector2,reflected:bool)->void:
	var box:=native.get_used_rect()
	var base:=anchor+Vector2i(root.round())
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var c:=native.get_pixel(x,y)
			if c.a<=0.:continue
			var p:=Vector2i(x,y)-PIVOT
			if reflected:p.x=-p.x
			var dst:=base+p
			if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(dst):continue
			ink.set_pixelv(dst,c)
			mat.set_pixelv(dst,response.get_pixel(x,y))

static func paint_protect_pair(ink:Image,mat:Image,anchor:Vector2i,root:Vector2,fore:Vector2,front:bool,reflected:=false)->void:
	var actual:=Vector2(-fore.x,fore.y) if reflected else fore
	var entry:=_protect_pair(actual)
	var offset:=2 if front else 0
	_place_protect(ink,mat,entry[offset],entry[offset+1],anchor,root,reflected)

static func _connected_wing(ink:Image,mat:Image)->void:
	var bounds:=ink.get_used_rect()
	var remaining:Dictionary={}
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if ink.get_pixel(x,y).a>.99:remaining[Vector2i(x,y)]=true
	var groups:Array=[]
	while not remaining.is_empty():
		var queue:Array=[remaining.keys()[0]]
		remaining.erase(queue[0])
		var group:Array=[]
		while not queue.is_empty():
			var p:Vector2i=queue.pop_back()
			group.append(p)
			for y in range(-1,2):
				for x in range(-1,2):
					var q:=p+Vector2i(x,y)
					if remaining.has(q):
						queue.append(q);remaining.erase(q)
		groups.append(group)
	var biggest:=[]
	for group in groups:
		if group.size()>biggest.size():biggest=group
	for group in groups:
		if group==biggest:continue
		for p:Vector2i in group:
			ink.set_pixelv(p,Color.TRANSPARENT);mat.set_pixelv(p,Color.TRANSPARENT)

static func _entry(fore:Vector2,side:int,phase:Vector2,down:float,reflected:bool)->Array:
	var actual:=Vector2(-fore.x,fore.y) if reflected else fore
	var actual_side:=side*(-1 if reflected else 1)
	var heading:=posmod(roundi(actual.angle()*8./TAU),8)
	var key:=[heading,actual_side,roundi(phase.x*64.),roundi(phase.y*64.),roundi(down*16.)]
	_tick+=1
	if not _wings.has(key):
		if _wings.size()>=CACHE_LIMIT:
			var oldest:Variant=null
			var time:=2147483647
			for k in _used:
				if _used[k]<time:time=_used[k];oldest=k
			_wings.erase(oldest);_used.erase(oldest)
		_wings[key]=_wing_geometry(Vector2.from_angle(heading*TAU/8.),actual_side,float(key[2])/64.,float(key[3])/64.,float(key[4])/16.)
	_used[key]=_tick
	return _wings[key]

static func paint_wing(ink:Image,mat:Image,anchor:Vector2i,root:Vector2,fore:Vector2,side:int,phase:Vector2,reflected:=false)->void:
	if phase==PROTECT_PHASE:
		var actual:=Vector2(-fore.x,fore.y) if reflected else fore
		var entry:=_protect_single(actual,side*(-1 if reflected else 1))
		_place_protect(ink,mat,entry[0],entry[1],anchor,root,reflected)
		return
	# Large folded flight feathers stop just above the foot line even
	# during kneeling, death and prostration. Do not bend through ground.
	# The longest outer primary projects differently in a rear, side,
	# and frontal pose. Solve its endpoint against the actual ground
	# line instead of shortening every view by the same screen factor.
	var across:=Vector2(-fore.y,fore.x)
	var tip_x:=3.3+8.9*sin(PI*.69)
	var tip_depth:float=(across.y*tip_x*side-fore.y*15.4)*.52
	var folded_down:=clampf((-root.y-3.-tip_depth)/30.5,.20,1.35)
	# The arched opened pose has long drooping primaries. On the
	# downstroke preserve enough ground clearance for their actual
	# vertical travel, rather than letting a standing wing sweep
	# through the floor. The depth projection remains independent.
	var open_down:=clampf((-root.y-3.)/maxf(24.,20.+55.*maxf(0.,-phase.y)),.20,1.)
	var down:=lerpf(folded_down,open_down,phase.x)
	var cached:Array=_entry(fore,side,phase,down,reflected)
	var native:Image=cached[0]
	var response:Image=cached[1]
	var bounds:=native.get_used_rect()
	var base:=anchor+Vector2i(root.round())
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var at:=Vector2i(x,y)
			var c:=native.get_pixelv(at)
			if c.a<=0.:continue
			var p:Vector2i=at-cached[2]
			if reflected:p.x=-p.x
			var dst:=base+p
			if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(dst):continue
			ink.set_pixelv(dst,c)
			mat.set_pixelv(dst,response.get_pixelv(at))

# Death wings are physically articulated and individually yield to the
# floor instead of rotating a standing bitmap with the trunk. Native
# feather geometry is rebuilt around the actual scapular pivot. The left
# wing catches and settles first, while the other completes its flutter.
static func paint_death_wing(ink:Image,mat:Image,anchor:Vector2i,fore:Vector2,side:int,frame:int,phase:Vector2)->void:
	var Motion=preload("res://human_fall_motion.gd")
	var pose:Dictionary=Motion.pose(frame,"angel")
	var spine:Vector3=pose.spine
	var across:Vector3=pose.across
	var forward:Vector3=-across.cross(spine).normalized()
	var root_3:Vector3=pose.torso+spine*1.6
	var root:=Motion.projected(root_3,fore)
	var weight:=smoothstep(8.,13.,float(frame))
	var delay:float=1.0 if side==-1 else .68
	# Feathers fan outward as wings lose tension, not into a vertical
	# tail. Tilt the outer wrist toward the actual resting plane.
	var spread:=clampf(phase.x+weight*(.11 if side==-1 else .19),.04,.74)
	var stroke:=phase.y-weight*.31*delay
	var projector:=func(p:Vector3,k:int)->Vector2:
		var offset:=across*(p.x*k)+forward*p.y+spine*p.z
		var distal:=smoothstep(2.,21.,absf(p.x))
		# Distal tips can continue sliding after the shoulder hits.
		# Physical ground contact caps each vane, never its whole sprite.
		var settled:=offset
		settled.z=maxf(-root_3.z+.58,offset.z*(1.-weight*.75*distal*delay)-root_3.z*weight*.20*distal)
		settled.x+=weight*distal*k*2.7
		return Motion.projected(settled,fore)
	var bank:=_wing_geometry(fore,side,spread,stroke,1.,projector)
	var native:Image=bank[0]
	var response:Image=bank[1]
	var bounds:=native.get_used_rect()
	var base:=anchor+Vector2i(root.round())
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var at:=Vector2i(x,y)
			var c:=native.get_pixelv(at)
			if c.a<=0.:continue
			var dst:=base+at-Vector2i(bank[2])
			if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(dst):continue
			ink.set_pixelv(dst,c)
			mat.set_pixelv(dst,response.get_pixelv(at))

static func halo_front(fore:Vector2)->bool:return fore.y<-.3

static func paint_halo(ink:Image,mat:Image,anchor:Vector2i,neck:Vector2,fore:Vector2,reflected:=false)->void:
	# A vertical golden disc lies behind the occiput. In true profile
	# it projects to a narrow ellipse. The solid gold disc deliberately
	# occludes the head in rear views, with the established depth order.
	var profile:=absf(fore.x)>.95
	# A true side view sees a narrow edge behind the cranial silhouette.
	# Offset this edge to the back of the hair, rather than into the skull.
	# Quantize the head pivot and local disc offset separately. Adding
	# the fractional offset before quantization caused a one-texel phase
	# difference whenever the walking head crossed a rounding boundary.
	var offset:=Vector2(-fore.x*(4.0 if profile else 2.7),(-3.2 if profile else -2.2)-fore.y*1.35)
	var center:=anchor+Vector2i(neck.round())+Vector2i(offset.round())
	var rx:=1.65 if profile else 1.1+5.0*absf(fore.y)
	var ry:=6.
	for y in range(-6,7):
		for x in range(-7,8):
			var d:=Vector2(float(x)/rx,float(y)/ry).length()
			if d>1.0:continue
			var at:=center+Vector2i(x,y)
			if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(at):continue
			var light_x:=x*(-1 if reflected else 1)
			var pigment:=HALO_LIGHT if d>.82 and light_x<0 and y<1 else HALO_RIM if d>.82 else HALO_FILL
			ink.set_pixelv(at,pigment)
			mat.set_pixelv(at,HALO_MAT)
