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
# One representative, exact pigment from the polished stone face of each
# existing inventory amulet. Prefer a readable body hue to a tiny mineral
# inclusion or mirror-white highlight. At world scale a single texel is the
# entire gem face; no icon downsampling or runtime texture readback.
const WORLD_GEMS:={
	"diamond":"a5bcc0","amethyst":"9372a3","ruby":"b54550","emerald":"4f9367",
	"amber":"bd823a","agate":"ab9b7e","bezoar":"ad7854","chalazia":"ded9c8",
	"coral":"c77561","emery":"777771","eumetis":"68675f","fire_stones":"e3a456",
	"haematite":"bfbeb1","heliotrope":"557c57","jasper":"b96d50","nusae":"d3c9ae",
	"onyx":"343b3c","pontica":"70959c","pyrites":"ad9854","sapphire":"577eae",
	"sarcophagus":"9a9278","sard":"ab6249","sardonyx":"bc9881","sideritis":"819c91",
	"thirsitis":"bc574c","topaz":"c6a253","turquoise":"d1c68a"
}
const GEM_MAT:=Color(.105,.58,.025,1.)
const CORD_MAT:=Color(.023,.31,0.,1.)
const CORD_INK:=Color("8b7954")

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
	# Several pendants may be equipped: display the highest-value metal,
	# regardless of accessory slot order. Prices follow gold > silver > bronze.
	for metal in ["gold","silver","bronze"]:
		if "cross_"+metal in accessories:return metal
	return ""

static func is_gem_pendant(id:String)->bool:
	return id.begins_with("pendant_") and id.split("_",false,2).size()==3 and index_of(id)>=0

static func equipped_neckwear(accessories:Array,catalog:Dictionary)->String:
	# No accessory-slot limit changes. Select one worn renderable necklace,
	# irrespective of its cell order, using the existing equipment prices.
	# At equal prices prefer the cross, then the stable authored atlas order.
	var best:=""
	var best_price:=-1
	var best_cross:=false
	var best_index:=2147483647
	for raw:Variant in accessories:
		var id:=str(raw)
		var cross:=id in ["cross_bronze","cross_silver","cross_gold"]
		if not cross and not is_gem_pendant(id):continue
		if not catalog.has(id):continue
		var price:=int(catalog[id].price)
		var index:=index_of(id)
		if price>best_price or (price==best_price and (cross and not best_cross or cross==best_cross and index<best_index)):
			best=id
			best_price=price
			best_cross=cross
			best_index=index
	return best

static func dot(ink:Image,mat:Image,o:Vector2i,p:Vector2,c:Color,material:Color=MAT)->void:
	var q:=o+Vector2i(p.round())
	if Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q):
		ink.set_pixelv(q,c)
		mat.set_pixelv(q,material)

static func line(ink:Image,mat:Image,o:Vector2i,a:Vector2,b:Vector2,c:Color,material:Color=MAT)->void:
	var steps:=maxi(1,ceili(a.distance_to(b)*1.5))
	for i in range(steps+1):dot(ink,mat,o,a.lerp(b,float(i)/steps),c,material)

## Native projected pectoral cross follows the animated torso, not the
## sprite canvas. Foreshortened side views expose only the leading edge.
## Front belt, sleeves, head and cape remain above the pendant at draw time.
static func draw_cross(ink:Image,mat:Image,o:Vector2i,j:Dictionary,metal:String,southwest_bias:=1.)->void:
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
	# The canonical southwest near sleeve passes one native texel
	# farther over the sternum. Place the cross on the projected front
	# plane, not on the shoulder seam; its far arm remains legible
	# without painting jewelry over a genuinely foreground hand/shield.
	var chest_x:=roundf(fore.x*1.5)
	if fore.x<-.5 and fore.y>.3:chest_x-=southwest_bias
	var p:=torso+Vector2(chest_x,0.)
	var a:=torso+Vector2(-2,-3)
	var b:=torso+Vector2(2,-3)
	line(ink,mat,o,a,p,shade)
	line(ink,mat,o,b,p,shade)
	line(ink,mat,o,p,p+Vector2(0,4),mid)
	line(ink,mat,o,p+Vector2(-1,1),p+Vector2(1,1),mid)
	dot(ink,mat,o,p+Vector2(0,1),glint)


# The native amulet follows the same animated chest location as the cross.
# In front and quarter views its face is a single exact gem texel surrounded
# by four shaded bezel texels (bare polished stone rather than metal on a
# cord). Direct profiles expose only a single-cell width; northern views
# expose nothing. Foreground hands, cowls and other clothing overlay it.
static func draw_gem(ink:Image,mat:Image,o:Vector2i,j:Dictionary,id:String,reflected:=false)->void:
	if not is_gem_pendant(id):return
	var fore:Vector2=j.fore
	if fore.y<-.3:return
	var tokens:=id.split("_",false,2)
	var mounting:=tokens[1]
	var stone:=tokens[2]
	var gem:=Color(WORLD_GEMS[stone])
	var cord:=mounting=="rope"
	var shade:=CORD_INK if cord else Color(WORLD_METALS[mounting][0])
	var left:=gem.lightened(.20) if cord else Color(WORLD_METALS[mounting][3])
	var base:=gem.darkened(.23) if cord else Color(WORLD_METALS[mounting][2])
	var right:=gem.darkened(.38) if cord else Color(WORLD_METALS[mounting][1])
	var chain_mat:=CORD_MAT if cord else MAT
	var edge_mat:=GEM_MAT if cord else MAT
	var torso:Vector2=j.torso.round()
	var fall:=float(j.get("fallen",0.))
	var length:=lerpf(1.,.52,fall)
	var profile:=absf(fore.x)>.95
	var p:=torso+Vector2(signf(fore.x)*3. if profile else roundf(fore.x*1.5),0.)
	var center:=p+Vector2(0,1.)
	if profile:
		var neck:Vector2=j.neck
		line(ink,mat,o,Vector2(neck.x+signf(fore.x),torso.y-roundf(3.*length)),p,shade,chain_mat)
	else:
		line(ink,mat,o,torso+Vector2(-2,-roundf(3.*length)),p,shade,chain_mat)
		line(ink,mat,o,torso+Vector2(2,-roundf(3.*length)),p,shade,chain_mat)
		# Reflect the shading BEFORE Wardrobe mirrors the parts, so the
		# upper-left light remains physically consistent across hands.
		var lit_side:=Vector2.RIGHT if reflected else Vector2.LEFT
		dot(ink,mat,o,center+lit_side,left,edge_mat)
		dot(ink,mat,o,center-lit_side,right,edge_mat)
	dot(ink,mat,o,p,left,edge_mat)
	dot(ink,mat,o,center+Vector2.DOWN,base,edge_mat)
	dot(ink,mat,o,center,gem,GEM_MAT)
