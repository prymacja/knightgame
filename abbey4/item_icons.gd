extends RefCounted

## Native 32x32 inventory illustrations. Atlas order is stable, matching
## asset_sources/item_icons/bake.py and art/item_icons/manifest.json.
## Icons are fixed reference objects (not current-pose wardrobe captures).
## The inventory cells already use nearest filtering and integer magnification.
const NATIVE_SIZE := 32
const COLUMNS := 8
const ATLAS: Texture2D = preload("res://art/item_icons/items.png")
const IDS := [
	"sword","greatsword","spear","mace","shield","wooden_shield","buckler","torch",
	"lantern","helmet","reinforced_helm","nasal","cap","coif","chestplate","reinforced_cuirass",
	"tunic","gambeson","mail","surcoat","copper_ring","food","fuel","potion",
	"toadstool","chanterelle","brown_mushroom","yarrow","chamomile","sage","incense","grimoire",
	"sealed_scroll","bandage","water_bottle","blood_bottle","ointment","ceramic_bowl","diamond","amethyst",
	"ruby","emerald","amber","raw_meat","cooked_meat","gold",
]
# "fuel" is the existing legacy oil save key; both label paths use one oil art.
const ALIASES := {"oil":"fuel","rations":"food"}
var icons: Dictionary = {}

func configure(_style: Dictionary) -> void:
	# Retain the interface with Equipment. A native illustration must not
	# be recolored/resized to match the currently equipped knight.
	pass

func icon(item: String) -> Texture2D:
	if item.is_empty(): return null
	var canonical: String = ALIASES.get(item,item)
	if icons.has(canonical): return icons[canonical]
	var index := IDS.find(canonical)
	if index < 0: return null
	var texture := AtlasTexture.new()
	texture.atlas = ATLAS
	texture.region = Rect2(index%COLUMNS*NATIVE_SIZE,index/COLUMNS*NATIVE_SIZE,NATIVE_SIZE,NATIVE_SIZE)
	texture.filter_clip = true
	icons[canonical] = texture
	return texture
