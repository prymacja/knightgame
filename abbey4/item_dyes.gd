extends RefCounted
# Physical garment dyes and bascinet metal finishes. The plate palette
# remains the shared reference; a helmet finish never recolors the cuirass.
const Cloth=preload("res://natural_cloth.gd")
const FIELDS={
	"tunic":"cloth","fine_tunic":"cloth","plain_surcoat":"surcoat_color",
	"gambeson":"padding","habit":"habit_color",
	"hood_up":"hood_color","hood_down":"hood_color",
	"cape":"cape_color","cloak_down":"cloak_color","cloak_up":"cloak_color",
	"horse_caparison":"horse_caparison_color",
	"bycocket":"decorative_hat_color","calotte":"decorative_hat_color",
	"pileus_cornutus":"decorative_hat_color","skullcap":"decorative_hat_color",
	"bascinet":"bascinet_finish","plumed_bascinet":"bascinet_finish"
}
const DEFAULTS={
	"cloth":Color("68735b"),"surcoat_color":Color("68735b"),
	"padding":Color("b8a37e"),"habit_color":"brown",
	"hood_color":Color("625040"),"cape_color":Color("7a3731"),
	"cloak_color":Color("625040"),"horse_caparison_color":Color("7a3731"),
	"decorative_hat_color":Color("69503a"),"bascinet_finish":Color("969692")
}
const HABIT_NAMES=["Black","Brown","White"]
const HABIT_KEYS=["black","brown","white"]
const HABIT_SWATCHES=["45423d","69503a","a49980"]
const PADDING_NAMES=["Beige","Brown","Green","Grey"]
const PADDING_SWATCHES=["b8a37e","89563e","727661","69605d"]
const STEEL_NAMES=["Polished steel","Steel","Dark steel","Blackened steel"]
const STEEL_SWATCHES=["c5c6c1","969692","626562","393c3f"]
static func field(id:String)->String:return str(FIELDS.get(id,""))
static func default_value(id:String)->Variant:return DEFAULTS.get(field(id))
static func valid(id:String,value:Variant)->bool:
	if id=="habit":return value is String and value in HABIT_KEYS
	return FIELDS.has(id) and value is Color and is_finite(value.r) and is_finite(value.g) and is_finite(value.b) and is_equal_approx(value.a,1.)
static func current(id:String,appearance:Dictionary)->Variant:
	var default=default_value(id)
	if default==null:return null
	var fallback=appearance.get("cloth",default) if id=="plain_surcoat" else appearance.get("steel",default) if field(id)=="bascinet_finish" else default
	var value=appearance.get(field(id),fallback)
	return value if valid(id,value) else default
static func choices(id:String)->Array:
	var result:Array=[]
	if not FIELDS.has(id):return result
	var names:Array=HABIT_NAMES if id=="habit" else PADDING_NAMES if id=="gambeson" else STEEL_NAMES if field(id)=="bascinet_finish" else Cloth.NAMES
	var swatches:Array=HABIT_SWATCHES if id=="habit" else PADDING_SWATCHES if id=="gambeson" else STEEL_SWATCHES if field(id)=="bascinet_finish" else Cloth.SWATCHES
	for i in names.size():
		var ink:=Color(swatches[i])
		result.append({"name":names[i],"swatch":ink,"value":HABIT_KEYS[i] if id=="habit" else ink})
	return result
