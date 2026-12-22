extends RefCounted

# Eight headings, one native 64x64 cell each. The anchor is the
# projected physical ground centre, independent of the sprite's roof.
const KINDS:=["crate","barrel","chest","furniture","urn","sarcophagus","upright_sarcophagus","brazier"]
const CELL:=Vector2i(64,64)
const ANCHOR:=Vector2(32,48)
const MAX_PROPS:=24
const FIRST_OWNER:=64
# World-unit heights cap physical shadow rays. Sprite material B stores
# the per-texel projected height divided by 128.
const HEIGHTS:=[30.,35.6,32.35,27.,37.6,35.8,70.,34.3]
static var pigment_texture:Texture2D
static var material_texture:Texture2D
static var pigment_image:Image
static var material_image:Image
static var loot_texture:Texture2D

static func load_atlases()->bool:
	if pigment_texture!=null and material_texture!=null: return true
	var albedo:="res://art/dungeon_props/props.png"
	var response:="res://art/dungeon_props/props_material.png"
	if not ResourceLoader.exists(albedo) or not ResourceLoader.exists(response): return false
	pigment_texture=load(albedo)
	material_texture=load(response)
	pigment_image=pigment_texture.get_image()
	material_image=material_texture.get_image()
	if pigment_image.is_compressed(): pigment_image.decompress()
	if material_image.is_compressed(): material_image.decompress()
	return true

static func cell(prop:Dictionary)->Rect2i:
	return Rect2i(Vector2i(posmod(int(prop.heading),8),KINDS.find(prop.kind))*CELL,CELL)

static func dest(prop:Dictionary)->Rect2:
	return Rect2(Vector2(prop.position).snapped(Vector2(2,2))-ANCHOR*2.,Vector2(CELL)*2.)

static func height(prop:Dictionary)->float:
	var id:=KINDS.find(prop.kind)
	return HEIGHTS[id] if id>=0 else 0.

static func sample(prop:Dictionary,p:Vector2)->Color:
	if not load_atlases(): return Color.TRANSPARENT
	var rect:=dest(prop)
	if not rect.has_point(p): return Color.TRANSPARENT
	var texel:=Vector2i((p-rect.position)*.5)+cell(prop).position
	return pigment_image.get_pixelv(texel)

static func loot_icon()->Texture2D:
	if loot_texture!=null: return loot_texture
	# A small canvas sack and a few individual coins, native opaque ink.
	var im:=Image.create_empty(9,7,false,Image.FORMAT_RGBA8)
	var legend:Dictionary={".":Color.TRANSPARENT,"s":Color("514333"),"b":Color("806746"),"m":Color("a38a5a"),"o":Color("c4a56b"),"g":Color("e5c785")}
	var rows:=["..m......",".sob.....",".bmbo....","sbbmb..g.","sbmbb.gog",".sbbsgogo","..ss..oo."]
	for y in rows.size():
		for x in rows[y].length(): im.set_pixel(x,y,legend[rows[y][x]])
	loot_texture=ImageTexture.create_from_image(im)
	return loot_texture
