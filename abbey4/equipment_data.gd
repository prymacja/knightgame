extends RefCounted

signal changed

const ITEMS := {
	"torch": {"label": "Torch", "slot": "hand", "price": 4, "description": "Carry in either hand for light. With a sword and no shield, it allows one weak block."},
	"sword": {"label": "Sword", "slot": "right_arm", "price": 5, "description": "Enables sword attacks."},
	"shield": {"label": "Shield", "slot": "left_arm", "price": 5, "description": "Enables guard."},
	"helmet": {"label": "Helmet", "slot": "head", "price": 3, "protection": 0.20, "description": "Protects the head."},
	"chestplate": {"label": "Chestplate", "slot": "chest", "price": 4, "protection": 0.30, "description": "Protects the chest."},
	"reinforced_helm": {"label": "Reinforced Helm", "slot": "head", "protection": 0.30, "price": 5, "description": "Adds head protection."},
	"reinforced_cuirass": {"label": "Reinforced Cuirass", "slot": "chest", "protection": 0.45, "price": 7, "description": "Adds chest protection."},
	"copper_ring": {"label": "Copper Ring", "slot": "accessories", "price": 3, "description": "An accessory for the equipped area."},
}
const SHOP_STOCK := ["reinforced_helm", "reinforced_cuirass", "copper_ring"]

var body: Dictionary[String, String] = {
	"head": "helmet", "chest": "chestplate", "right_arm": "sword", "left_arm": "shield"
}
var accessories: Array[String] = []
var backpack: Array[String] = []
var gold: int = 0

func can_attack() -> bool:
	return body.right_arm == "sword" or body.left_arm == "sword"

func can_guard() -> bool:
	return body.left_arm == "shield"

func has_torch_equipped() -> bool:
	return body.right_arm == "torch" or body.left_arm == "torch"

func has_weak_guard() -> bool:
	return not can_guard() and can_attack() and has_torch_equipped()

func damage_multiplier() -> float:
	var head: Dictionary = ITEMS.get(body.head, {})
	var chest: Dictionary = ITEMS.get(body.chest, {})
	return 1.5 - float(head.get("protection", 0.0)) - float(chest.get("protection", 0.0))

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
	backpack.append(item_id)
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

func can_move(item_id: String, destination: String) -> bool:
	var source := location(item_id)
	if source.is_empty() or source == destination or not ITEMS.has(item_id):
		return false
	if item_id in ["torch", "sword"] and destination in ["left_arm", "right_arm"]:
		return true
	return destination == "backpack" or ITEMS[item_id].slot == destination

func move(item_id: String, destination: String) -> bool:
	if not can_move(item_id, destination):
		return false
	var source := location(item_id)
	match source:
		"backpack":
			backpack.erase(item_id)
		"accessories":
			accessories.erase(item_id)
		_:
			body[source] = ""
	match destination:
		"backpack":
			backpack.append(item_id)
		"accessories":
			accessories.append(item_id)
		_:
			if not body[destination].is_empty():
				backpack.append(body[destination])
			body[destination] = item_id
	changed.emit()
	return true
