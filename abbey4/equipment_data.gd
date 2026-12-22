extends RefCounted

signal changed

const ITEMS := {
	"tunic": {"label": "Belted tunic", "slot": "under", "price": 3, "description": "Long sleeves, leather boots and belt."},
	"gambeson": {"label": "Gambeson", "slot": "chest", "price": 5, "description": "Sleeveless quilted padding.", "protection": 0.15},
	"mail": {"label": "Chainmail", "slot": "chest", "price": 7, "description": "Linked rings over the torso.", "protection": 0.24},
	"surcoat": {"label": "Heraldic tunic", "slot": "outer", "price": 4, "description": "Sleeveless outer layer bearing your coat of arms."},
	"cap": {"label": "Leather cap", "slot": "head", "price": 2, "description": "Soft leather head cover.", "protection": 0.05},
	"coif": {"label": "Mail coif", "slot": "head", "price": 4, "description": "Linked hood with an open face.", "protection": 0.12},
	"nasal": {"label": "Nasal helm", "slot": "head", "price": 6, "description": "Conical iron helm with a nasal bar.", "protection": 0.18},
	"lantern": {"label": "Lantern", "slot": "hand", "price": 5, "description": "Light in either hand."},
	"greatsword": {"label": "Two-handed sword", "slot": "right_arm", "price": 9, "description": "Locked for revision."},
	"spear": {"label": "Spear", "slot": "right_arm", "price": 6, "description": "Locked for revision."},
	"mace": {"label": "Mace", "slot": "right_arm", "price": 5, "description": "One-handed iron mace."},
	"wooden_shield": {"label": "Wooden shield", "slot": "left_arm", "price": 4, "description": "Full guard. Lower durability."},
	"buckler": {"label": "Buckler", "slot": "left_arm", "price": 3, "description": "Small guard arc. Can parry."},
	"torch": {"label": "Torch", "slot": "hand", "price": 4, "description": "Carry in either hand for light. With a sword and no shield, it allows one weak block."},
	"sword": {"label": "Sword", "slot": "right_arm", "price": 5, "description": "Enables sword attacks."},
	"shield": {"label": "Metal shield", "slot": "left_arm", "price": 5, "description": "Enables guard."},
	"helmet": {"label": "Bucket helmet", "slot": "head", "price": 3, "protection": 0.20, "description": "Protects the head."},
	"chestplate": {"label": "Plate armor", "slot": "chest", "price": 4, "protection": 0.30, "description": "Protects the chest."},
	"reinforced_helm": {"label": "Reinforced Helm", "slot": "head", "protection": 0.30, "price": 5, "description": "Adds head protection."},
	"reinforced_cuirass": {"label": "Reinforced Cuirass", "slot": "chest", "protection": 0.45, "price": 7, "description": "Adds chest protection."},
	"copper_ring": {"label": "Copper Ring", "slot": "accessories", "price": 3, "description": "An accessory for the equipped area."},
}
const LOCKED := ["greatsword","spear"]
const SHIELDS := ["shield","wooden_shield","buckler"]
const HANDS := ["","sword","mace","torch","lantern","shield","wooden_shield","buckler"]
const SHOP_STOCK := ["reinforced_helm", "reinforced_cuirass", "copper_ring", "sword","shield","helmet","chestplate","tunic","gambeson","mail","surcoat","cap","coif","nasal","lantern","mace","wooden_shield","buckler"]

var body: Dictionary[String, String] = {
	"under":"", "outer":"", "padding":"", "mail_layer":"", "head": "helmet", "chest": "chestplate", "right_arm": "sword", "left_arm": "shield"
}
# One unique active item per catalogue ID, plus spare full torches. A
# condition follows the item through equipment moves, not its body slot.
const CONDITION_KIND := {
	"torch":"Burn time", "lantern":"Oil", "sword":"Sharpness", "spear":"Sharpness",
	"greatsword":"Sharpness", "mace":"Durability", "shield":"Durability", "wooden_shield":"Durability",
	"buckler":"Durability", "gambeson":"Durability", "mail":"Durability",
	"chestplate":"Durability", "reinforced_cuirass":"Durability", "cap":"Durability",
	"coif":"Durability", "nasal":"Durability", "helmet":"Durability", "reinforced_helm":"Durability"
}
const ARMOR_PRIORITY := ["reinforced_cuirass","chestplate","mail","gambeson","reinforced_helm","helmet","nasal","coif","cap"]
const SHARP_ITEMS := ["sword","spear","greatsword"]
const PROVISIONS := ["food","fuel","potion"]
const TORCH_SECONDS:=180.
const LANTERN_SECONDS:=360.
var condition:Dictionary={}
var torch_reserve:=0
var accessories: Array[String] = []
var backpack: Array[String] = []
var gold: int = 0
var appearance := {}

# Studio is a run-local loadout tool. Inventory IDs are unique.
func equip_studio(look: Dictionary) -> bool:
	var next := body.duplicate()
	next.head=look.head
	next.chest=look.chest
	# Studio chooses the visible chest piece; retain separately equipped
	# underlying layers unless the chosen item is itself that layer.
	if next.chest==next.padding: next.padding=""
	if next.chest==next.mail_layer: next.mail_layer=""
	next.under="tunic" if look.tunic else ""
	next.outer="surcoat" if look.surcoat else ""
	next.right_arm=look.right_arm
	next.left_arm=look.left_arm
	if next.right_arm in SHIELDS and next.left_arm in SHIELDS: return false
	if next.right_arm!="" and next.right_arm==next.left_arm: return false
	for slot in next:
		if next[slot]!="" and not _accepts(next[slot],slot): return false
	for i in backpack.size():
		if backpack[i] in next.values(): backpack[i]=""
	for item in body.values():
		if item!="" and item not in next.values() and item not in backpack:
			_put("backpack",_first_free("backpack"),item)
	body.assign(next)
	for key in ["skin","hair","beard","hair_color","beard_color","cloth","padding","steel"]:
		appearance[key]=look[key]
	return true

func has_weapon() -> bool:
	var item:=weapon_item()
	return item=="sword" or (item=="mace" and condition_of(item)>0.)

func can_attack() -> bool:
	var item:=weapon_item()
	return has_weapon() or (item=="torch" and is_lit(item))

func shield_item() -> String:
	for item in [body.right_arm,body.left_arm]:
		if item in SHIELDS and condition_of(item)>0.: return item
	return ""

func can_guard() -> bool:
	return shield_item()!=""

func guard_speed_factor() -> float:
	match shield_item():
		"shield": return .46
		"wooden_shield": return .58
		"buckler": return .70
		_: return .80

func is_lit(item:String) -> bool:
	return item in ["torch","lantern"] and condition_of(item)>0.

func has_torch_equipped() -> bool:
	return is_lit(body.right_arm) or is_lit(body.left_arm)

func has_weak_guard() -> bool:
	return not can_guard() and has_weapon() and has_torch_equipped()

func condition_of(item:String) -> float:
	return clampf(float(condition.get(item,1.)),0.,1.) if CONDITION_KIND.has(item) else 1.

func set_condition(item:String,value:float,notify:=true) -> void:
	if not CONDITION_KIND.has(item): return
	condition[item]=clampf(value,0.,1.) if is_finite(value) else 1.
	if notify: changed.emit()

func weapon_item() -> String:
	for item in [body.right_arm,body.left_arm]:
		if item in ["sword","spear","greatsword","mace"]: return item
	for item in [body.right_arm,body.left_arm]:
		if item=="torch": return item
	return ""

func weapon_multiplier(item:String="") -> float:
	if item=="": item=weapon_item()
	return .5+.5*condition_of(item) if item in SHARP_ITEMS else 1.

func wear_weapon(item:String) -> void:
	if item in SHARP_ITEMS: set_condition(item,condition_of(item)-.02)
	elif item=="mace": set_condition(item,condition_of(item)-.01)

func can_sharpen() -> bool:
	for item in SHARP_ITEMS:
		if owns(item) and condition_of(item)<1.: return true
	return false

func sharpen_weapons() -> bool:
	if not can_sharpen(): return false
	for item in SHARP_ITEMS:
		if owns(item): set_condition(item,1.,false)
	changed.emit()
	return true

func damage_multiplier() -> float:
	var factor:=1.5
	for slot in ["head","chest","padding","mail_layer"]:
		var item:String=body.get(slot,"")
		if condition_of(item)>0.: factor-=float(ITEMS.get(item,{}).get("protection",0.))
	return maxf(.25,factor)

func wear_armor(raw_damage:float) -> void:
	for item in ARMOR_PRIORITY:
		if item in body.values() and condition_of(item)>0.:
			set_condition(item,condition_of(item)-raw_damage*.005)
			return

func wear_shield(item:String,perfect:bool) -> void:
	if item in SHIELDS:
		var cost:=.018 if perfect else .06
		if item=="wooden_shield": cost*=1.55
		elif item=="buckler": cost*=1.2
		set_condition(item,condition_of(item)-cost)

func torch_count() -> int:
	return int(owns("torch"))+torch_reserve

func burn_lights(seconds:float) -> void:
	if seconds<=0.: return
	for slot in ["right_arm","left_arm"]:
		var item:=body[slot]
		if item=="torch":
			var remaining:=condition_of("torch")-seconds/TORCH_SECONDS
			# Consume the actual elapsed time even over multiple replacements.
			while remaining<=0. and torch_reserve>0:
				torch_reserve-=1
				remaining+=1.
				set_condition("torch",remaining,false)
				changed.emit()
			if remaining<=0.:
				body[slot]=""
				condition.erase("torch")
				changed.emit()
			else: set_condition("torch",remaining,false)
		elif item=="lantern" and condition_of(item)>0.:
			var previous:=condition_of(item)
			set_condition(item,previous-seconds/LANTERN_SECONDS,false)
			if condition_of(item)==0.: changed.emit()

func can_refill_lantern() -> bool:
	return owns("lantern") and condition_of("lantern")<1.

func refill_lantern() -> bool:
	if not can_refill_lantern(): return false
	set_condition("lantern",1.)
	return true

func repair_price(item:String) -> int:
	if not owns(item) or CONDITION_KIND.get(item)!="Durability" or condition_of(item)>=1.: return 0
	return maxi(1,ceili(ITEMS[item].price*(1.-condition_of(item))*.6))

func repair(item:String) -> bool:
	var price:=repair_price(item)
	if price<=0 or gold<price: return false
	gold-=price
	set_condition(item,1.)
	return true

func award_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	changed.emit()

func owns(item_id: String) -> bool:
	return not item_id.is_empty() and (item_id in body.values() or item_id in accessories or item_id in backpack)

func item_label(item_id: String) -> String:
	var item: Dictionary = ITEMS.get(item_id, {})
	return item.get("label", "Empty")

func item_description(item_id: String) -> String:
	var item: Dictionary = ITEMS.get(item_id, {})
	return item.get("description", "")

func item_tooltip(item_id: String) -> String:
	var item: Dictionary = ITEMS[item_id]
	var lines := PackedStringArray([item.label, "Slot  %s" % String(item.slot).replace("_", " ").capitalize(), item.description])
	if item.has("protection"):
		lines.append("Protection  −%d%% of base damage" % roundi(item.protection * 100))
	if CONDITION_KIND.has(item_id):
		lines.append("%s  %d%%" % [CONDITION_KIND[item_id],roundi(condition_of(item_id)*100.)])
		if item_id=="torch": lines.append("Torches available  %d" % torch_count())
		if item_id in SHARP_ITEMS: lines.append("Weapon damage  %d%%" % roundi(weapon_multiplier(item_id)*100.))
		if condition_of(item_id)<=0. and CONDITION_KIND[item_id]=="Durability": lines.append("Worn out — repair at the Armorer")
	if item_id == "copper_ring":
		lines.append("No combat bonus")
	lines.append("Price  %d gold   ·   Resale  %d gold" % [item.price, floori(item.price * .5)])
	return "\n".join(lines)

func shop_items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item_id in SHOP_STOCK:
		var item: Dictionary = ITEMS[item_id].duplicate()
		item["id"] = item_id
		result.append(item)
	return result

func buy(item_id: String) -> bool:
	if item_id not in SHOP_STOCK or owns(item_id):
		return false
	var price: int = ITEMS[item_id].price
	if gold < price:
		return false
	gold -= price
	add_to_backpack(item_id)
	changed.emit()
	return true

func location(item_id: String) -> String:
	if item_id.is_empty():
		return ""
	if item_id in backpack:
		return "backpack"
	if item_id in accessories:
		return "accessories"
	for slot in body:
		if body[slot] == item_id:
			return slot
	return ""

func _grid(area: String) -> Array[String]:
	return backpack if area == "backpack" else accessories

func _first_free(area: String) -> int:
	var cells := _grid(area)
	var vacancy := cells.find("")
	return vacancy if vacancy >= 0 else cells.size()

func _slot_index(item_id: String, area: String) -> int:
	return _grid(area).find(item_id) if area in ["backpack","accessories"] else -1

func item_at(area: String, index: int = -1) -> String:
	if area in ["backpack","accessories"]:
		var cells := _grid(area)
		return cells[index] if index >= 0 and index < cells.size() else ""
	return body.get(area,"")

func _put(area: String, index: int, item_id: String) -> void:
	if area in ["backpack","accessories"]:
		var cells := _grid(area)
		while cells.size() <= index:
			cells.append("")
		cells[index] = item_id
	else:
		body[area] = item_id

func add_to_backpack(item_id: String) -> void:
	if item_id=="torch" and owns("torch"):
		torch_reserve+=1
		return
	_put("backpack",_first_free("backpack"),item_id)

func sync_provisions(stacks: Dictionary) -> void:
	# Counts belong to the run; their backpack squares belong to equipment.
	for item_id in PROVISIONS:
		var index := backpack.find(item_id)
		if int(stacks.get(item_id,0)) > 0:
			if index < 0:
				add_to_backpack(item_id)
		elif index >= 0:
			backpack[index] = ""

func _accepts(item_id: String, area: String) -> bool:
	if area == "backpack":
		return ITEMS.has(item_id) or item_id in PROVISIONS
	if not ITEMS.has(item_id):
		return false
	if item_id in LOCKED: return false
	if area in ["left_arm","right_arm"] and item_id in HANDS:
		return true
	if area=="padding": return item_id=="gambeson"
	if area=="mail_layer": return item_id=="mail"
	return ITEMS[item_id].slot == area

func can_move_to(item_id: String, destination: String, index: int) -> bool:
	var source := location(item_id)
	if source.is_empty() or not _accepts(item_id,destination):
		return false
	var source_index := _slot_index(item_id,source)
	if source == destination and source_index == index:
		return false
	if destination in ["backpack","accessories"] and index < 0:
		return false
	if destination in ["right_arm","left_arm"] and item_id in SHIELDS:
		var opposite := "left_arm" if destination=="right_arm" else "right_arm"
		if source!=opposite and body[opposite] in SHIELDS: return false
	var other := item_at(destination,index)
	return other.is_empty() or _accepts(other,source) or body.has(destination)

func move_to(item_id: String, destination: String, index: int) -> bool:
	if not can_move_to(item_id,destination,index):
		return false
	var source := location(item_id)
	var source_index := _slot_index(item_id,source)
	var displaced := item_at(destination,index)
	_put(destination,index,item_id)
	if displaced.is_empty() or _accepts(displaced,source):
		_put(source,source_index,displaced)
	else:
		_put(source,source_index,"")
		add_to_backpack(displaced)
	changed.emit()
	return true

func can_move(item_id: String, destination: String) -> bool:
	var index := _first_free(destination) if destination in ["backpack","accessories"] else -1
	return location(item_id) != destination and can_move_to(item_id,destination,index)

func move(item_id: String, destination: String) -> bool:
	if location(item_id) == destination:
		return false
	var index := _first_free(destination) if destination in ["backpack","accessories"] else -1
	return move_to(item_id,destination,index)
