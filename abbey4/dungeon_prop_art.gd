extends RefCounted

# Eight headings per family; the original art uses 64×64 cells and the larger sets 96×96. The anchor is the
# projected physical ground centre, independent of the sprite's roof.
const BASE_KINDS:=["crate","barrel","chest","furniture","urn","sarcophagus","upright_sarcophagus","brazier"]
const STACK_KINDS:=["crate_stack_small","crate_stack_medium","crate_stack_large","barrel_side","barrel_stack"]
const FURNITURE_KINDS:=["table_side","chair_broken","wardrobe_side","loom","bench_broken","stool_overturned","bookstand_damaged"]
const EXTRA_STACK_KINDS:=["crate_stack_four","barrel_stack_three"]
const EXTRA_FURNITURE_KINDS:=["spindle"]
const DEPTH_KINDS:=["mineral_deposit","spider_cocoon","explorer_remains"]
const SPECIAL_KINDS:=["cell_bars","chapel_pew","chapel_altar"]
const LIGHT_KINDS:=["candelabrum_1","candelabrum_2","candelabrum_3","candelabrum_4","candelabrum_5","broken_chandelier","fire_basket"]
const LEGACY_KINDS:=BASE_KINDS+STACK_KINDS+FURNITURE_KINDS+EXTRA_STACK_KINDS+EXTRA_FURNITURE_KINDS
const KINDS:=LEGACY_KINDS+DEPTH_KINDS+SPECIAL_KINDS+LIGHT_KINDS
const CELL:=Vector2i(64,64)
const ANCHOR:=Vector2(32,48)
const LARGE_CELL:=Vector2i(96,96)
const LARGE_ANCHOR:=Vector2(48,72)
const MAX_PROPS:=48
const FIRST_OWNER:=64
# Opened chest is a visual/physical state, not another spawnable prop kind.
const OPEN_CHEST_SHAPE:=23
const OPEN_CHEST_HEIGHT:=43.5
const LOCKED_CHEST_SHAPE:=27
const LOCKED_CHEST_HEIGHT:=33.
# World-unit heights cap physical shadow rays. Sprite material B stores
# the per-texel projected height divided by 128.
const HEIGHTS:=[30.,35.6,32.35,27.,37.6,35.8,70.,34.3,60.24,60.24,60.24,28.11,70.78,31.,39.,30.,64.,21.,16.,40.,60.24,49.19,40.,38.,40.75,10.,82.,32.,44.,73.,73.,73.,73.,73.,22.,38.]
static var light_pigment:Texture2D
static var light_material:Texture2D
static var light_pigment_image:Image
static var light_material_image:Image
static var special_pigment:Texture2D
static var special_material:Texture2D
static var special_pigment_image:Image
static var special_material_image:Image
static var depth_pigment:Texture2D
static var depth_material:Texture2D
static var depth_pigment_image:Image
static var depth_material_image:Image
static var pigment_texture:Texture2D
static var material_texture:Texture2D
static var pigment_image:Image
static var material_image:Image
static var loot_texture:Texture2D
static var open_chest_pigment:Texture2D
static var open_chest_material:Texture2D
static var open_chest_image:Image
static var open_chest_material_image:Image
static var locked_chest_pigment:Texture2D
static var locked_chest_material:Texture2D
static var locked_chest_image:Image
static var locked_chest_material_image:Image
static var stack_pigment:Texture2D
static var stack_material:Texture2D
static var stack_image:Image
static var stack_material_image:Image
static var furniture_pigment:Texture2D
static var furniture_material:Texture2D
static var furniture_image:Image
static var furniture_material_image:Image

static func _image(texture:Texture2D)->Image:
	var im:=texture.get_image()
	if im.is_compressed(): im.decompress()
	return im

static func load_atlases()->bool:
	if pigment_texture==null or material_texture==null:
		if not ResourceLoader.exists("res://art/dungeon_props/props.png") or not ResourceLoader.exists("res://art/dungeon_props/props_material.png"): return false
		pigment_texture=load("res://art/dungeon_props/props.png")
		material_texture=load("res://art/dungeon_props/props_material.png")
		pigment_image=_image(pigment_texture)
		material_image=_image(material_texture)
	if stack_pigment==null:
		if not ResourceLoader.exists("res://art/dungeon_props/stacks.png") or not ResourceLoader.exists("res://art/dungeon_props/stacks_material.png"): return false
		stack_pigment=load("res://art/dungeon_props/stacks.png")
		stack_material=load("res://art/dungeon_props/stacks_material.png")
		stack_image=_image(stack_pigment)
		stack_material_image=_image(stack_material)
	if furniture_pigment==null:
		if not ResourceLoader.exists("res://art/dungeon_props/furniture.png") or not ResourceLoader.exists("res://art/dungeon_props/furniture_material.png"): return false
		furniture_pigment=load("res://art/dungeon_props/furniture.png")
		furniture_material=load("res://art/dungeon_props/furniture_material.png")
		furniture_image=_image(furniture_pigment)
		furniture_material_image=_image(furniture_material)
	if open_chest_pigment==null:
		if not ResourceLoader.exists("res://art/dungeon_props/chest_open.png") or not ResourceLoader.exists("res://art/dungeon_props/chest_open_material.png"): return false
		open_chest_pigment=load("res://art/dungeon_props/chest_open.png")
		open_chest_material=load("res://art/dungeon_props/chest_open_material.png")
		open_chest_image=_image(open_chest_pigment)
		open_chest_material_image=_image(open_chest_material)
	if locked_chest_pigment==null:
		if not ResourceLoader.exists("res://art/dungeon_props/chest_locked.png") or not ResourceLoader.exists("res://art/dungeon_props/chest_locked_material.png"): return false
		locked_chest_pigment=load("res://art/dungeon_props/chest_locked.png")
		locked_chest_material=load("res://art/dungeon_props/chest_locked_material.png")
		locked_chest_image=_image(locked_chest_pigment)
		locked_chest_material_image=_image(locked_chest_material)
	if depth_pigment==null:
		if not ResourceLoader.exists("res://art/dungeon_props/depth_props.png") or not ResourceLoader.exists("res://art/dungeon_props/depth_props_material.png"): return false
		depth_pigment=load("res://art/dungeon_props/depth_props.png")
		depth_material=load("res://art/dungeon_props/depth_props_material.png")
		depth_pigment_image=_image(depth_pigment)
		depth_material_image=_image(depth_material)
	if special_pigment==null:
		if not ResourceLoader.exists("res://art/dungeon_props/special_rooms.png") or not ResourceLoader.exists("res://art/dungeon_props/special_rooms_material.png"): return false
		special_pigment=load("res://art/dungeon_props/special_rooms.png")
		special_material=load("res://art/dungeon_props/special_rooms_material.png")
		special_pigment_image=_image(special_pigment)
		special_material_image=_image(special_material)
	if light_pigment==null:
		if not ResourceLoader.exists("res://art/dungeon_props/light_furniture.png") or not ResourceLoader.exists("res://art/dungeon_props/light_furniture_material.png"):return false
		light_pigment=load("res://art/dungeon_props/light_furniture.png")
		light_material=load("res://art/dungeon_props/light_furniture_material.png")
		light_pigment_image=_image(light_pigment)
		light_material_image=_image(light_material)
	return true

static func is_open_chest(prop:Dictionary)->bool:
	return prop.kind=="chest" and prop.get("lid_open",false)

static func is_locked_chest(prop:Dictionary)->bool:
	return prop.kind=="chest" and prop.get("locked",false) and not is_open_chest(prop)

static func shape_index(prop:Dictionary)->int:
	if is_open_chest(prop): return OPEN_CHEST_SHAPE
	if is_locked_chest(prop): return LOCKED_CHEST_SHAPE
	# Keep legacy indices 0–22 and open chest 23 stable.
	if prop.kind in SPECIAL_KINDS: return 28+SPECIAL_KINDS.find(prop.kind)
	if prop.kind in LIGHT_KINDS:return 31+LIGHT_KINDS.find(prop.kind)
	var index:=KINDS.find(prop.kind)
	return index+1 if prop.kind in DEPTH_KINDS else index

static func atlas_texture(prop:Dictionary,material:=false)->Texture2D:
	if is_open_chest(prop): return open_chest_material if material else open_chest_pigment
	if is_locked_chest(prop): return locked_chest_material if material else locked_chest_pigment
	if prop.kind in SPECIAL_KINDS: return special_material if material else special_pigment
	if prop.kind in LIGHT_KINDS:return light_material if material else light_pigment
	if prop.kind in DEPTH_KINDS: return depth_material if material else depth_pigment
	if prop.kind in BASE_KINDS: return material_texture if material else pigment_texture
	if prop.kind in STACK_KINDS or prop.kind in EXTRA_STACK_KINDS: return stack_material if material else stack_pigment
	return furniture_material if material else furniture_pigment

static func atlas_image(prop:Dictionary,material:=false)->Image:
	if is_open_chest(prop): return open_chest_material_image if material else open_chest_image
	if is_locked_chest(prop): return locked_chest_material_image if material else locked_chest_image
	if prop.kind in SPECIAL_KINDS: return special_material_image if material else special_pigment_image
	if prop.kind in LIGHT_KINDS:return light_material_image if material else light_pigment_image
	if prop.kind in DEPTH_KINDS: return depth_material_image if material else depth_pigment_image
	if prop.kind in BASE_KINDS: return material_image if material else pigment_image
	if prop.kind in STACK_KINDS or prop.kind in EXTRA_STACK_KINDS: return stack_material_image if material else stack_image
	return furniture_material_image if material else furniture_image

static func cell(prop:Dictionary)->Rect2i:
	var heading:=posmod(int(prop.heading),8)
	if is_open_chest(prop) or is_locked_chest(prop): return Rect2i(Vector2i(heading,0)*CELL,CELL)
	if prop.kind in SPECIAL_KINDS: return Rect2i(Vector2i(heading,SPECIAL_KINDS.find(prop.kind))*LARGE_CELL,LARGE_CELL)
	if prop.kind in LIGHT_KINDS:return Rect2i(Vector2i(heading,LIGHT_KINDS.find(prop.kind))*CELL,CELL)
	if prop.kind in DEPTH_KINDS:
		return Rect2i(Vector2i(heading,DEPTH_KINDS.find(prop.kind))*CELL,CELL)
	if prop.kind in BASE_KINDS:
		return Rect2i(Vector2i(heading,BASE_KINDS.find(prop.kind))*CELL,CELL)
	var kinds:Array=STACK_KINDS+EXTRA_STACK_KINDS if prop.kind in STACK_KINDS or prop.kind in EXTRA_STACK_KINDS else FURNITURE_KINDS+EXTRA_FURNITURE_KINDS
	return Rect2i(Vector2i(heading,kinds.find(prop.kind))*LARGE_CELL,LARGE_CELL)

static func dest(prop:Dictionary)->Rect2:
	var small:bool=prop.kind in BASE_KINDS or prop.kind in DEPTH_KINDS or prop.kind in LIGHT_KINDS
	var anchor:=ANCHOR if small else LARGE_ANCHOR
	var size:=CELL if small else LARGE_CELL
	return Rect2(Vector2(prop.position).snapped(Vector2(2,2))-anchor*2.,Vector2(size)*2.)

static func height(prop:Dictionary)->float:
	if is_open_chest(prop): return OPEN_CHEST_HEIGHT
	if is_locked_chest(prop): return LOCKED_CHEST_HEIGHT
	var id:=KINDS.find(prop.kind)
	return HEIGHTS[id] if id>=0 else 0.

static func sample(prop:Dictionary,p:Vector2)->Color:
	if not load_atlases(): return Color.TRANSPARENT
	var rect:=dest(prop)
	if not rect.has_point(p): return Color.TRANSPARENT
	var texel:=Vector2i((p-rect.position)*.5)+cell(prop).position
	return atlas_image(prop).get_pixelv(texel)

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
