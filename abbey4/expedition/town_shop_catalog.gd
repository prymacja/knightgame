extends RefCounted
## Canonical town trade categories. Gear retains its own physical IDs, prices,
## dyes and repair behavior; materials remain ordinary saved inventory stacks.
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const LABELS={
	"shop":"Armorer","supplies":"Provisioner","tavern":"Tavern",
	"weaponsmith":"Weaponsmith","tailor":"Tailor","saddler":"Saddler",
	"jeweler":"Jeweler","apothecary":"Apothecary","chandler":"Chandler",
	"general_goods":"General Goods","cathedral":"Cathedral","hospital":"Cloister"
}
const MERCHANTS=["shop","supplies","weaponsmith","tailor","saddler","jeweler","apothecary","chandler","general_goods"]
const STUBS=["cathedral","hospital"]
const PROVISIONER=["food","raw_meat","cooked_meat","chanterelle","brown_mushroom","water_bottle"]
const CHANDLER=["torch","fuel","incense","honeycomb","tinder_fungus","flame_flask","gunpowder","bomb","holy_hand_grenade"]
const GENERAL=["ceramic_bowl","grimoire","sealed_scroll"]
# Dungeon key progression is deliberately earned through floor loot,
# not sold as a bypass at an otherwise complete town catalogue.
const DUNGEON_ONLY=["key"]
const MEDICINAL=["potion","toadstool","yarrow","chamomile","sage","bandage","blood_bottle","ointment","poison_flask",
	"mugwort","betony","st_johns_wort","mandrake","dwarf_elder","vervain","valerian","hounds_tongue","henbane","centaury","tree_fungus"]
const STACK_PRICES={
	"raw_meat":2,"cooked_meat":3,"chanterelle":2,"brown_mushroom":2,"water_bottle":2,
	"incense":2,"honeycomb":2,"tinder_fungus":1,"flame_flask":5,"gunpowder":4,"bomb":12,"holy_hand_grenade":8,
	"ceramic_bowl":1,"grimoire":6,"sealed_scroll":3,
	"toadstool":1,"yarrow":1,"chamomile":1,"sage":1,"bandage":2,"blood_bottle":3,"ointment":4,"poison_flask":5,
	"mugwort":1,"betony":1,"st_johns_wort":1,"mandrake":2,"dwarf_elder":2,"vervain":1,"valerian":1,"hounds_tongue":1,
	"henbane":2,"centaury":1,"tree_fungus":1
}
const PRECIOUS=["diamond","amethyst","ruby","emerald","sapphire","topaz"]

static func id_for(service:String)->String:
	return "shop" if service=="armorer" else service

static func service_for(id:String)->String:
	return "armorer" if id=="shop" else id

static func is_merchant(service:String)->bool:
	return id_for(service) in MERCHANTS

static func category(id:String)->String:
	if id in Gear.RETIRED or id in DUNGEON_ONLY or id=="gold":return ""
	if id in PROVISIONER:return "supplies"
	if id in CHANDLER or id in ["lantern","censer"]:return "chandler"
	if id in GENERAL or id in ["crozier","beekeeper_hat"]:return "general_goods"
	if id in MEDICINAL:return "apothecary"
	if id in Gear.JewelryArt.STONES:return "jeweler"
	if not Gear.ITEMS.has(id):return ""
	var item:Dictionary=Gear.ITEMS[id]
	if item.has("jewelry"):return "jeweler"
	if id in Gear.HORSE_ITEMS:return "saddler"
	if id in Gear.WEAPON_HANDS:return "weaponsmith"
	if id in Gear.SHIELDS or item.has("protection"):return "shop"
	if id in Gear.SHOP_STOCK:return "tailor"
	return ""

static func price(id:String)->int:
	if Store.SUPPLIES.has(id):return Store.SUPPLIES[id]
	if Gear.ITEMS.has(id):return int(Gear.ITEMS[id].price)
	if id in Gear.JewelryArt.STONES:return 4 if id in PRECIOUS else 2
	return int(STACK_PRICES.get(id,0))

# Every stock rule and price comes from fixed catalogue constants. Build
# each ordered merchant list in one pass, retain no inventory-dependent
# state, and return a defensive copy to every caller.
static var _town_stock:Dictionary={}
static func _prepare_stock()->void:
	if not _town_stock.is_empty():return
	for merchant:String in MERCHANTS:
		var items:Array[String]=[]
		_town_stock[merchant]=items
	var seen:Dictionary={}
	for item in Gear.SHOP_STOCK+Gear.ITEMS.keys()+Store.SUPPLIES.keys()+Gear.MATERIALS.keys():
		var key:=str(item)
		if seen.has(key):continue
		seen[key]=true
		var section:=category(key)
		if _town_stock.has(section) and price(key)>0:_town_stock[section].append(key)

static func stock(id:String,village:=false)->Array[String]:
	id=id_for(id)
	var result:Array[String]=[]
	# Village shops retain the existing journey essentials and no new
	# merchants; the more specialized stock belongs to the town.
	if village:
		if id=="supplies":result.assign(["food","torch","fuel"])
		return result
	if id not in MERCHANTS:return result
	_prepare_stock()
	return _town_stock[id].duplicate()
