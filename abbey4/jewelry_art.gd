extends RefCounted

## Independent native jewelry atlas; old inventory raster order is unchanged.
const ATLAS: Texture2D=preload("res://art/item_icons/jewelry.png")
const COLUMNS:=12
const METALS:=["bronze","silver","gold"]
const STONES:=["diamond","amethyst","ruby","emerald","amber","agate","bezoar","chalazia","coral","emery","eumetis","fire_stones","haematite","heliotrope","jasper","nusae","onyx","pontica","pyrites","sapphire","sarcophagus","sard","sardonyx","sideritis","thirsitis","topaz","turquoise"]
const RINGS_MAX:=10
const WORLD_METALS:={
	"bronze":["604333","885b3b","b27c50","dba975"],
	"silver":["4e5353","767b76","a0a49a","c3c6b6"],
	"gold":["72552c","a37c36","ca9f52","e0c17a"]
}
const MAT:=Color(.16,.51,.08,1.)

static func index_of(id:String)->int:
	var tokens:=id.split("_",false,2)
	if tokens.size()<2:return -1
	var kind:String=tokens[0]
	if kind=="pendant" and tokens[1]=="rope" and tokens.size()==3:
		var raw_index:=STONES.find(tokens[2])
		return METALS.size()*(3+STONES.size()*2)+raw_index if raw_index>=0 else -1
	var metal_index:=METALS.find(tokens[1])
	if metal_index<0:return -1
	var offset:=metal_index*(3+STONES.size()*2)
	if tokens.size()==2:return offset+["ring","pendant","cross"].find(kind) if kind in ["ring","pendant","cross"] else -1
	var gem_index:=STONES.find(tokens[2])
	if gem_index<0 or kind not in ["ring","pendant"]:return -1
	return offset+3+gem_index*2+int(kind=="pendant")

static func icon(id:String)->Texture2D:
	var i:=index_of(id)
	if i<0:return null
	var texture:=AtlasTexture.new()
	texture.atlas=ATLAS
	texture.region=Rect2(i%COLUMNS*32,i/COLUMNS*32,32,32)
	texture.filter_clip=true
	return texture

static func is_ring(id:String)->bool:
	return id=="copper_ring" or (id.begins_with("ring_") and index_of(id)>=0)

static func ring_count(items:Array)->int:
	var count:=0
	for id in items:
		if is_ring(str(id)):count+=1
	return count

static func equipped_cross(accessories:Array)->String:
	# Several pendants may be equipped: display the first Christian cross.
	# Stable slot order defines which metal is visually outermost.
	for id in accessories:
		if str(id) in ["cross_bronze","cross_silver","cross_gold"]: return str(id).trim_prefix("cross_")
	return ""

static func dot(ink:Image,mat:Image,o:Vector2i,p:Vector2,c:Color)->void:
	var q:=o+Vector2i(p.round())
	if Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q):
		ink.set_pixelv(q,c)
		mat.set_pixelv(q,MAT)

static func line(ink:Image,mat:Image,o:Vector2i,a:Vector2,b:Vector2,c:Color)->void:
	var steps:=maxi(1,ceili(a.distance_to(b)*1.5))
	for i in range(steps+1):dot(ink,mat,o,a.lerp(b,float(i)/steps),c)

## Native projected pectoral cross follows the animated torso, not the
## sprite canvas. Foreshortened side views expose only the leading edge.
## Front belt, sleeves, head and cape remain above the pendant at draw time.
static func draw_cross(ink:Image,mat:Image,o:Vector2i,j:Dictionary,metal:String)->void:
	if not WORLD_METALS.has(metal):return
	var fore:Vector2=j.fore
	if fore.y<-.3:return
	var torso:Vector2=j.torso.round()
	var neck:Vector2=j.neck
	var ramp:Array=WORLD_METALS[metal]
	var shade:=Color(ramp[0])
	var mid:=Color(ramp[2])
	var glint:=Color(ramp[3])
	if absf(fore.x)>.95:
		var s:=signf(fore.x)
		var p:=torso+Vector2(s*3.,0)
		line(ink,mat,o,Vector2(neck.x+s,torso.y-3.),p,shade)
		line(ink,mat,o,p,p+Vector2(0,4),mid)
		dot(ink,mat,o,p+Vector2(0,1),glint)
		return
	var p:=torso+Vector2(roundf(fore.x*1.5),0.)
	var a:=torso+Vector2(-2,-3)
	var b:=torso+Vector2(2,-3)
	line(ink,mat,o,a,p,shade)
	line(ink,mat,o,b,p,shade)
	line(ink,mat,o,p,p+Vector2(0,4),mid)
	line(ink,mat,o,p+Vector2(-1,1),p+Vector2(1,1),mid)
	dot(ink,mat,o,p+Vector2(0,1),glint)
