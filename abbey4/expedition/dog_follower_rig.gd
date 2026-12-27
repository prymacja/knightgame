extends RefCounted
## A companion uses the production canine body, not the humanoid wardrobe.
## The source sheets share an unscaled 64x64 cell and its actual foot pivot.
## A bounded shared pose cache avoids new texture uploads on each same gait.
const IDS:=["dog","dog_brown","dog_black","dog_white","dog_blond"]
const ANCHOR:=Vector2i(32,40)
const CELL:=Vector2i(64,64)
const CACHE_LIMIT:=128
static var _sources:Dictionary={}
static var _material:Image
static var _frames:Dictionary={}
var look:Dictionary={"entity":"dog"}
var last:Array=[]
var pixels:Image
var relief:Image
var art:ImageTexture
var spec:ImageTexture

static func variant(style:Dictionary)->String:
	var id:=str(style.get("entity","dog"))
	return id if id in IDS else "dog"

static func _source(id:String)->Dictionary:
	if not _sources.has(id):
		var path:="res://art/%s_turn"%id
		var metadata:Resource=load(path+".tres")
		var image:Image=load(path+".png").get_image()
		if _material==null:
			_material=load("res://art/dog_turn_spec.png").get_image()
			if _material.is_compressed():_material.decompress()
			_material.convert(Image.FORMAT_RGBA8)
		if image.is_compressed():image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		_sources[id]={"atlas":metadata,"image":image,"material":_material}
	return _sources[id]

func frame_count(clip:String)->int:
	var atlas:Resource=_source(variant(look)).atlas
	var clips:Dictionary=atlas.get_meta("clips")
	return int(clips.get(clip,clips.Idle).y)

func render(clip:String,frame:int,heading:int,_clock:=0.,_aim:=Vector2.ZERO,_settle:=1.,_build_charge_wake:=true)->bool:
	var id:=variant(look)
	var source:=_source(id)
	var atlas:Resource=source.atlas
	var clips:Dictionary=atlas.get_meta("clips")
	# The dog rests naturally on its paws by the hearth. There is no
	# human sitting or weapon-bearing pose in the canine source art.
	if not clips.has(clip):clip="Idle"
	var span:Vector2i=clips[clip]
	var pose:=Vector3i(span.x,clampi(frame,0,span.y-1),posmod(heading,8))
	var key:=[id,pose]
	if key==last:return false
	last=key
	var data:Dictionary=_frames.get(key,{})
	if data.is_empty():
		var index:=(pose.x+pose.y)*8+pose.z
		var region:Rect2i=atlas.get_meta("cells")[index]
		assert(region.size==CELL and Vector2i(atlas.get_meta("anchors")[index])==ANCHOR)
		var ink:Image=source.image.get_region(region)
		var response:Image=source.material.get_region(region)
		# The follower surface pass multiplies its unique receiver ID by
		# blue. Unlike humanoid wardrobe pages the canine material stores
		# reflectance there; preserve native RG normals/coverage but use
		# an opaque blue carrier for the receiver tag. Raw relief remains
		# available unchanged to surface/camp art composition.
		var encoded:=response.duplicate() as Image
		for y in CELL.y:
			for x in CELL.x:
				var m:=encoded.get_pixel(x,y)
				if m.a>0.:encoded.set_pixel(x,y,Color(m.r,m.g,1.,m.a))
		data={"pixels":ink,"relief":response,"art":ImageTexture.create_from_image(ink),"spec":ImageTexture.create_from_image(encoded)}
		if _frames.size()>=CACHE_LIMIT:_frames.erase(_frames.keys()[0])
		_frames[key]=data
	pixels=data.pixels
	relief=data.relief
	art=data.art
	spec=data.spec
	return true

func fine_pixels()->Image:
	var fine:=pixels.duplicate() as Image
	fine.resize(CELL.x*2,CELL.y*2,Image.INTERPOLATE_NEAREST)
	return fine
