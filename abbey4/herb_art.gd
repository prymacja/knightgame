extends RefCounted

## Independent native harvested botanical atlas. Neither the accepted base
## atlas nor its stable IDs are reordered. Art-only rows remain inspectable
## by name but are intentionally absent from EquipmentData's material list.
const NATIVE_SIZE:=32
const COLUMNS:=8
const ATLAS:Texture2D=preload("res://art/item_icons/herbs.png")
const LIVE_IDS:=[
	"mugwort","betony","st_johns_wort","mandrake","dwarf_elder","vervain","valerian","hounds_tongue",
	"henbane","centaury","tinder_fungus","tree_fungus"
]
const ARCHIVE_IDS:=[
	"periwinkle","nettle","plantain","helenium","peony","celandine","marigold_heliotrope","wild_teasel",
	"mistletoe","calamint_pennyroyal","balm_smallage","lily","rose","comfrey","radish","ricinus",
	"wolfsbane","hellebore","rue","cyclamen","rowan","ash","hazel","yew"
]
const IDS:=LIVE_IDS+ARCHIVE_IDS

static func index_of(id:String)->int:
	return IDS.find(id)

static func icon(id:String)->Texture2D:
	var index:=index_of(id)
	if index<0:return null
	var atlas:=AtlasTexture.new()
	atlas.atlas=ATLAS
	atlas.region=Rect2(index%COLUMNS*NATIVE_SIZE,index/COLUMNS*NATIVE_SIZE,NATIVE_SIZE,NATIVE_SIZE)
	atlas.filter_clip=true
	return atlas
