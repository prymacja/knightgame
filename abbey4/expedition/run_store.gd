extends RefCounted

const Layout = preload("res://expedition/layout.gd")
const Inventory = preload("res://equipment_data.gd")
const SLOTS := 3
const VERSION := 1
const START_TIME := 6. * 60.
const SUPPLIES := {"food": 3, "torch": 4, "fuel": 2, "potion": 5}

var directory := "user://expeditions"

func _path(slot: int) -> String:
	return directory.path_join("run_%d.cfg" % slot)

func _read(path: String, key: String, fallback: Variant) -> Variant:
	var file := ConfigFile.new()
	return file.get_value("expedition", key, fallback) if file.load(path) == OK else fallback

func _write(path: String, key: String, data: Variant) -> Error:
	var folder := ProjectSettings.globalize_path(directory)
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		return error
	var file := ConfigFile.new()
	file.set_value("expedition", key, data)
	var temporary := path + ".tmp"
	error = file.save(temporary)
	if error != OK:
		return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path))

func new_run(slot: int, seed_value: int, profile: Dictionary) -> Dictionary:
	# Gift these once at run creation, without replacing an equipped item.
	# The fully exported inventory uses exactly the usual backpack and torch rules.
	var starter := Inventory.new()
	starter.gold = 20
	starter.add_to_backpack("torch")
	starter.add_to_backpack("surcoat")
	return {
		"version": VERSION, "generator": Layout.VERSION, "id": Crypto.new().generate_random_bytes(16).hex_encode(),
		"slot": slot, "seed": seed_value, "profile": profile.duplicate(true), "location": "town", "depth": 0,
		"floors": {}, "max_depth": 0, "finished": false, "minutes": START_TIME, "last_rest": START_TIME,
		"last_meal": START_TIME, "cycle_seconds": 1200., "hp": 100, "stamina": 100.,
		"barrier": 100., "shield_lock": 0., "repair_wait": 0.,
		"food": 0, "fuel": 0, "potion": 0, "inventory": export_inventory(starter),
	}

func load_slot(slot: int) -> Dictionary:
	var data: Dictionary = _read(_path(slot), "run", {})
	if data.is_empty():
		return {}
	for entry: Dictionary in codex():
		if entry.id == data.get("id"):
			return {}
	return data

func supported(data: Dictionary) -> bool:
	return data.get("version") == VERSION and data.get("generator") == Layout.VERSION

func codex() -> Array:
	return _read(directory.path_join("codex.cfg"), "outcomes", [])

func save_run(data: Dictionary) -> Error:
	if data.hp <= 0:
		return ERR_INVALID_DATA
	return _write(_path(data.slot), "run", data)

func record_death(data: Dictionary) -> Error:
	var records := codex()
	if not records.any(func(entry: Dictionary): return entry.id == data.id):
		records.push_front({
			"id": data.id, "profile": data.profile.duplicate(true), "seed": data.seed,
			"depth": data.max_depth, "minutes": data.minutes, "outcome": "Died in the monastery",
			"reached_bottom": data.finished, "recorded_at": Time.get_datetime_string_from_system(false, true),
		})
		var result := _write(directory.path_join("codex.cfg"), "outcomes", records)
		if result != OK:
			return result
	# The Codex entry takes precedence if an interruption happens between these writes.
	var path := ProjectSettings.globalize_path(_path(data.slot))
	return DirAccess.remove_absolute(path) if FileAccess.file_exists(path) else OK

static func export_inventory(inventory) -> Dictionary:
	inventory.normalize_wear_layers()
	return {
		"appearance": inventory.appearance.duplicate(),
		"gold": inventory.gold, "body": inventory.body.duplicate(),
		"accessories": inventory.accessories.duplicate(), "backpack": inventory.backpack.duplicate(),
		"condition": inventory.condition.duplicate(), "torch_reserve": inventory.torch_reserve,
		"materials": inventory.materials.duplicate(),
	}

static func restore_inventory(inventory, data: Dictionary) -> void:
	inventory.appearance = data.get("appearance",{}).duplicate()
	inventory.gold = data.get("gold", 20)
	inventory.condition={}
	inventory.materials={}
	var raw_materials: Variant=data.get("materials",{})
	if raw_materials is Dictionary:
		for id in raw_materials:
			if inventory.MATERIALS.has(id) and typeof(raw_materials[id]) in [TYPE_INT,TYPE_FLOAT]:
				var quantity:=clampi(int(raw_materials[id]),0,inventory.MAX_STACK)
				if quantity>0: inventory.materials[id]=quantity
	var saved_condition:Variant=data.get("condition",{})
	if saved_condition is Dictionary:
		for item in saved_condition:
			if item in inventory.CONDITION_KIND and typeof(saved_condition[item]) in [TYPE_INT,TYPE_FLOAT]:
				inventory.set_condition(item,float(saved_condition[item]),false)
	inventory.torch_reserve=clampi(int(data.get("torch_reserve",0)),0,inventory.MAX_STACK-1)
	if data.has("body"):
		inventory.body.assign(data.body)
		inventory.body.get_or_add("under","")
		inventory.body.get_or_add("outer","")
		inventory.body.get_or_add("padding","")
		inventory.body.get_or_add("mail_layer","")
		inventory.body.get_or_add("hood","")
		inventory.body.get_or_add("coif_layer","")
		inventory.accessories.assign(data.get("accessories",[]))
		inventory.backpack.assign(data.get("backpack",[]))
		for slot in ["head","chest","right_arm","left_arm"]: inventory.body.get_or_add(slot,"")
		if inventory.body.head=="norse": inventory.body.head="nasal"
		for i in inventory.backpack.size():
			if inventory.backpack[i]=="norse": inventory.backpack[i]="nasal"
		inventory.normalize_hand_loadout()
		inventory.normalize_unique_items()
	inventory.sync_materials()

	if inventory.torch_reserve>0 and not inventory.owns("torch"):
		inventory.torch_reserve-=1
		inventory.add_to_backpack("torch")
