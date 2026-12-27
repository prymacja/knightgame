extends RefCounted
## Physical native serpent projections. A billboard pixel is y-z, not
## the actual height of a long animal. Its tail and head can therefore
## be incorrectly thrown along the sun axis by the generic actor cast.
## These sparse canonical surface cells are sampled from the original
## animated meshes (including every rearing pose, hood and wing).
const IDS:=["giant_snake","two_legged_snake","winged_snake","king_cobra"]
const PATH:="res://art/snake_solar_points.res"
static var _families:Dictionary={}
static var _crow_poses:Array=[]
static func points(kind:String,frame:int)->PackedByteArray:
	if kind=="crow":
		if _crow_poses.is_empty() and ResourceLoader.exists("res://art/crow_solar_points.res"):
			var crow:Resource=load("res://art/crow_solar_points.res")
			_crow_poses=crow.get_meta("poses")
		return PackedByteArray() if _crow_poses.is_empty() else _crow_poses[clampi(frame,0,_crow_poses.size()-1)]
	if _families.is_empty() and ResourceLoader.exists(PATH):
		var source:Resource=load(PATH)
		_families=source.get_meta("families")
	if not _families.has(kind):return PackedByteArray()
	var poses:Array=_families[kind]
	return poses[clampi(frame,0,poses.size()-1)]

# Input coordinates are signed native cells; canonical heading is east.
# Project the true xy footprint and only actual height, never the
# vertical screen extent. Sweep each one-texel 3D sample cell; the
# eight corner taps and center retain continuous native coverage.
static func image(kind:String,frame:int,heading:int,solar:Vector2)->Dictionary:
	var data:=points(kind,frame)
	if data.is_empty():return {}
	var basis:=Vector2.from_angle(posmod(heading,8)*TAU/8.)
	var side:=Vector2(-basis.y,basis.x)
	var low:=Vector2.ZERO
	var high:=Vector2.ZERO
	var centers:=PackedVector2Array()
	centers.resize(data.size()/3)
	for j in centers.size():
		var i:=j*3
		var point:=basis*(int(data[i])-128)+side*(int(data[i+1])-128)+solar*maxf(0.,int(data[i+2])-128)
		centers[j]=point
		low=low.min(point)
		high=high.max(point)
	var pad:=ceili(solar.length())+2
	var origin:=Vector2i(low.floor())-Vector2i.ONE*pad
	var finish:=Vector2i(high.ceil())+Vector2i.ONE*pad
	var dims:=finish-origin+Vector2i.ONE
	var shadow:=Image.create_empty(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	var offsets:=PackedVector2Array([Vector2.ZERO])
	for x:float in [-.42,.42]:
		for y:float in [-.42,.42]:
			for h:float in [-.42,.42]:offsets.append(basis*x+side*y+solar*h)
	for center:Vector2 in centers:
		for offset:Vector2 in offsets:
			shadow.set_pixelv(Vector2i((center+offset).round())-origin,Color.WHITE)
	return {"image":shadow,"offset":Vector2(origin)*2.,"size":Vector2(shadow.get_size())*2.,"solar":solar}

static func cast(kind:String,frame:int,heading:int,solar:Vector2)->Dictionary:
	var result:=image(kind,frame,heading,solar)
	if result.is_empty():return result
	result.texture=ImageTexture.create_from_image(result.image)
	result.erase("image")
	return result
