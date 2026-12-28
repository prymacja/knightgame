extends RefCounted

## Native orthographic standalone resident rig. The art is authored in
## anatomical coordinates, not reflected from an opposite heading.
## Each pose has a registered low-gloss material mask.
const ANCHOR:=Vector2i(72,90)
const CELL:=Vector2i(42,48)
const PIVOT:=Vector2i(21,40)
const FALL_CELL:=Vector2i(52,60)
const FALL_PIVOT:=Vector2i(26,42)
const MOTIONS:={"Idle":4,"Walk":8,"Fall":16}
const VARIANT_IDS:=[
	"one_leg_l","one_leg_r","one_leg_alt",
	"one_arm_l","one_arm_r","one_arm_alt",
	"crawl_1","crawl_2","crawl_3",
]
const COLOR_PATH:="res://art/lepers/leper.png"
const MATERIAL_PATH:="res://art/lepers/leper_spec.png"
static var pigment_atlas:Image
static var material_atlas:Image
static var fall_pigment_atlas:Image
static var fall_material_atlas:Image
var look:={"variant":0,"missing_side":-1}
var pixels:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var relief:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var art:ImageTexture
var spec:ImageTexture
var last:Array=[]

static func variant_index(value:Variant)->int:
	if value is String:
		var at:=VARIANT_IDS.find(value)
		return maxi(at,0)
	return clampi(int(value),0,8)

static func atlas_cell(variant:int,missing_side:int,clip:String,frame:int,heading:int)->Rect2i:
	var group:=variant*2+int(missing_side>0) if variant<6 else 12+variant-6
	if clip=="Fall":return Rect2i(Vector2i(group%4*8+posmod(heading,8),group/4*16+posmod(frame,16))*FALL_CELL,FALL_CELL)
	var row:=group/4*12+posmod(frame,8 if clip=="Walk" else 4)+(4 if clip=="Walk" else 0)
	var column:=group%4*8+posmod(heading,8)
	return Rect2i(Vector2i(column,row)*CELL,CELL)

static func _load_atlases()->void:
	if pigment_atlas==null:
		var pigment:=load(COLOR_PATH) as Texture2D
		pigment_atlas=pigment.get_image()
	if material_atlas==null:
		var material:=load(MATERIAL_PATH) as Texture2D
		material_atlas=material.get_image()

func _init()->void:
	_load_atlases()
	art=ImageTexture.create_from_image(pixels)
	spec=ImageTexture.create_from_image(relief)

func render(clip:String,frame:int,heading:int,_clock:float=0.,_aim:=Vector2.ZERO,_settle:=1.,_build_charge_wake:=true)->bool:
	if not MOTIONS.has(clip): clip="Idle"
	var variant:=variant_index(look.get("variant",0))
	var missing_side:=int(look.get("missing_side",1 if variant%2 else -1))
	heading=posmod(heading,8)
	frame=posmod(frame,int(MOTIONS[clip]))
	var key:Array=[variant,missing_side if variant<6 else 1,clip,frame,heading]
	if key==last:return false
	last=key
	var cell:=atlas_cell(variant,missing_side,clip,frame,heading)
	pixels.fill(Color.TRANSPARENT)
	relief.fill(Color.TRANSPARENT)
	if clip=="Fall":
		# Separate native bake; no extra idle/walk asset load or replacement.
		if fall_pigment_atlas==null:
			fall_pigment_atlas=(load("res://art/lepers/leper_fall.png") as Texture2D).get_image()
			fall_material_atlas=(load("res://art/lepers/leper_fall_spec.png") as Texture2D).get_image()
		pixels.blit_rect(fall_pigment_atlas,cell,ANCHOR-FALL_PIVOT)
		relief.blit_rect(fall_material_atlas,cell,ANCHOR-FALL_PIVOT)
	else:
		pixels.blit_rect(pigment_atlas,cell,ANCHOR-PIVOT)
		relief.blit_rect(material_atlas,cell,ANCHOR-PIVOT)
	art.update(pixels)
	spec.update(relief)
	return true
