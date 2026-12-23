extends RefCounted

const PropShadowData=preload("res://prop_shadow_data.gd")
const TREE_PATHS:=[
	"res://art/trees/pack_01/tree_birch.png","res://art/trees/pack_01/tree_dead_ash.png",
	"res://art/trees/pack_01/tree_fir.png","res://art/trees/pack_01/tree_oak.png","res://art/trees/pack_01/tree_willow.png",
	"res://art/trees/pack_02/tree_beech.png","res://art/trees/pack_02/tree_chestnut.png",
	"res://art/trees/pack_02/tree_hornbeam.png","res://art/trees/pack_02/tree_linden.png","res://art/trees/pack_02/tree_oak.png"]
const TERRAIN_PATH:="res://art/world_map/repeat_tiles/"
const THRESHOLD:=[0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
const TREE_SHAPE_BASE:=28
const TREE_RADII:=[7.,10.,7.,13.,10.,10.,12.,8.,9.,12.,12.]
const STUMP:=10
const STUMP_HEIGHT:=30.
const TREE_HEIGHT:=127.
static var _images:Dictionary={}
static var _trees:Dictionary={}
static var _shadow_data:ImageTexture
static var _ground_cache:Dictionary={}

static func _image(path:String)->Image:
	if not _images.has(path):
		var texture:Texture2D=load(path)
		var img:=texture.get_image()
		if img.is_compressed(): img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_images[path]=img
	return _images[path]

static func tree_height(species:int)->float:
	return STUMP_HEIGHT if species==STUMP else TREE_HEIGHT

# Author a native 30x24 stump using the original oak trunk bark pigment
# and a separately drawn open cut surface. No world-map icon is scaled.
static func _stump_image()->Image:
	if _images.has("cut_stump"): return _images.cut_stump
	var oak:=_image(TREE_PATHS[9])
	var art:=Image.create_empty(30,24,false,Image.FORMAT_RGBA8)
	for y in range(8,22):
		var flare:=maxf(0.,float(y-16)*.65)
		for x in range(1,29):
			var half:=9.+flare+float(posmod(hash(Vector2i(x/3,y/2)),3)-1)*.65
			if absf(float(x)-14.)>half: continue
			if y>=20 and absf(float(x)-14.)>7. and posmod(x+y,4)>1: continue
			var sample:=oak.get_pixel(clampi(44+x-14,0,oak.get_width()-1),clampi(80+(y-8),0,oak.get_height()-1))
			var bark:=sample if sample.a>.5 else Color("534535")
			bark=bark.darkened(.16+.25*float(x>15))
			if absf(float(x)-14.)>half-1.25 or y==21: bark=bark.darkened(.30)
			if posmod(x*3+y*5,13)<2: bark=bark.darkened(.24)
			bark.a=1.
			art.set_pixel(x,y,bark)
	# Broken rings and a darker bark lip make the silhouette obviously a
	# cut stump rather than a brown boulder or a miniature standing tree.
	for y in range(3,14):
		for x in range(3,27):
			var point:=Vector2((x-14.5)/11.,(y-8.)/5.)
			var radial:=point.length()
			if radial>1.: continue
			var color:=Color("5b4935")
			if radial<.88:
				var ring:=posmod(floori(radial*8.+sin(point.angle()*3.)*.28),3)
				color=[Color("897450"),Color("66543d"),Color("a08a5f")][ring]
				if posmod(x*5+y*3,11)<2: color=color.darkened(.17)
			if y<=5: color=color.lightened(.09)
			if y>=11: color=color.darkened(.13)
			art.set_pixel(x,y,color)
	# Irregular roots run into the ground from both sides.
	for p in [Vector2i(1,20),Vector2i(2,20),Vector2i(3,19),Vector2i(28,20),Vector2i(27,20),Vector2i(26,19)]:
		art.set_pixelv(p,Color("3c3328"))
	_images.cut_stump=art
	return art

static func tree(species:int,fade:int=0)->Dictionary:
	var key:=Vector2i(species,fade)
	if _trees.has(key): return _trees[key]
	var source:=_stump_image() if species==STUMP else _image(TREE_PATHS[species])
	var box:=source.get_used_rect()
	# The actual root line, not the rectangular image centre, anchors
	# increasingly asymmetric canopies in the native scene.
	var xsum:=0.
	var count:=0
	var bottom:=box.end.y-1
	for y in range(maxi(box.position.y,bottom-5),bottom+1):
		for x in range(box.position.x,box.end.x):
			if source.get_pixel(x,y).a>.5:
				xsum+=x
				count+=1
	var anchor:=Vector2(roundf(xsum/maxi(1,count)),float(bottom))
	var pigment:=source.duplicate() as Image
	var material:=Image.create_empty(source.get_width(),source.get_height(),false,Image.FORMAT_RGBA8)
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var ink:=source.get_pixel(x,y)
			if ink.a<=.5:
				pigment.set_pixel(x,y,Color.TRANSPARENT)
				continue
			# Native binary stencil: no blending of the actor's underlying
			# categorical material and the tree's owner tag.
			if fade>0 and y<bottom-8 and THRESHOLD[(y%4)*4+x%4]>= (9 if fade==1 else 4):
				pigment.set_pixel(x,y,Color.TRANSPARENT)
				continue
			ink.a=1.
			pigment.set_pixel(x,y,ink)
			var dx:float=(source.get_pixel(clampi(x+1,0,source.get_width()-1),y).get_luminance()-source.get_pixel(maxi(0,x-1),y).get_luminance())*.6
			var dy:float=(source.get_pixel(x,clampi(y+1,0,source.get_height()-1)).get_luminance()-source.get_pixel(x,maxi(0,y-1)).get_luminance())*.6
			material.set_pixel(x,y,Color(.5+clampf(dx,-.35,.35),.5+clampf(dy,-.35,.35),minf(tree_height(species),(bottom-y)*2.)/128.,1.))
	var info:Dictionary={"texture":ImageTexture.create_from_image(pigment),"material":ImageTexture.create_from_image(material),
		"anchor":anchor,"size":Vector2(source.get_size())*2.}
	_trees[key]=info
	return info

static func tree_rect(tree_record:Dictionary)->Rect2:
	var info:=tree(int(tree_record.species))
	return Rect2((Vector2(tree_record.position)-Vector2(info.anchor)*2.).snapped(Vector2(2,2)),info.size)

static func tree_fade(tree_record:Dictionary,player:Vector2)->int:
	# A foreground tree fades only if its actual projected canopy covers
	# the player silhouette; a real trunk remains solid to movement.
	if int(tree_record.species)==STUMP or float(tree_record.position.y)<=player.y: return 0
	var rect:=tree_rect(tree_record)
	var hero:=Rect2(player-Vector2(12.,72.),Vector2(24.,72.))
	if not rect.intersects(hero): return 0
	var box:Rect2=rect.intersection(hero)
	return 2 if box.size.y>18. and box.size.x>8. else 1

static func shadow_texture()->ImageTexture:
	if _shadow_data!=null: return _shadow_data
	# Append only encounter-local cylindrical trunk rows to the existing
	# primitive table. Legacy prop indices and shader instructions do not
	# change, and the same analytic height-limited light rays are reused.
	var count:=PropShadowData.ROWS.size()+TREE_RADII.size()
	var width:=PropShadowData.WIDTH
	var data:=PackedFloat32Array()
	data.resize(width*count*4)
	for y in PropShadowData.ROWS.size():
		var row:Array=PropShadowData.ROWS[y]
		for x in row.size(): data[y*width*4+x]=float(row[x])
	for i in TREE_RADII.size():
		var radius:float=TREE_RADII[i]
		var row:Array=[1.,0.,0.,0.,3.,1.,0.,0.,0.,0.,0.,0.,0.,tree_height(i),radius,radius*.68,0.,0.,0.,0.,0.,0.,0.,0.]
		for x in row.size(): data[(PropShadowData.ROWS.size()+i)*width*4+x]=float(row[x])
	_shadow_data=ImageTexture.create_from_image(Image.create_from_data(width,count,false,Image.FORMAT_RGBAF,data.to_byte_array()))
	return _shadow_data

static func ground(plan:Dictionary,extent:Rect2)->ImageTexture:
	var key:=str([plan.seed,plan.terrain,plan.axis,extent])
	if _ground_cache.has(key): return _ground_cache[key]
	var dims:=Vector2i(extent.size*.5)
	var forest:=_image(TERRAIN_PATH+"forest_floor.png")
	var grass:=_image(TERRAIN_PATH+"grass.png")
	var dirt:=_image(TERRAIN_PATH+"dirt_path.png")
	var out:=Image.create_empty(dims.x,dims.y,false,Image.FORMAT_RGBA8)
	var axis:Vector2=plan.axis
	var center:Vector2=plan.bounds.get_center()
	var seed_value:int=plan.seed
	for y in dims.y:
		for x in dims.x:
			var world:=extent.position+Vector2(x,y)*2.
			var local:=world-center
			var noise:=posmod(hash(Vector3i(x,y,seed_value)),256)/255.
			var base:Image=forest if plan.terrain=="forest" else grass
			var pixel:=base.get_pixel(x%base.get_width(),y%base.get_height())
			if plan.terrain=="forest":
				var clearing:=sin(local.x*.013+float(seed_value%17))*sin(local.y*.018)
				if clearing>.55 and noise<.36:
					pixel=grass.get_pixel(x%grass.get_width(),y%grass.get_height())
			if plan.terrain=="road":
				var along:=local.dot(axis)
				var across:=absf(local.cross(axis)-7.*sin(along*.025))
				if across<30.+8.*sin(along*.037)+noise*8.:
					pixel=dirt.get_pixel(x%dirt.get_width(),y%dirt.get_height())
					pixel=pixel.darkened(.05)
				elif across<46. and noise>.78: pixel=pixel.darkened(.15)
			# Sparse clusters and short grass blades at true native pitch,
			# with restrained value changes rather than map-scale details.
			var vein:=sin(float(x)*.037+sin(float(y)*.028)*2.)*cos(float(y)*.049)
			if vein>.38 and noise>.90:
				pixel=pixel.lightened(.12)
			elif noise<.037: pixel=pixel.darkened(.15)
			out.set_pixel(x,y,pixel)
	var texture:=ImageTexture.create_from_image(out)
	if _ground_cache.size()>=3: _ground_cache.clear()
	_ground_cache[key]=texture
	return texture