extends RefCounted

const Layout = preload("res://expedition/layout_rules.gd")
const Inventory = preload("res://equipment_data.gd")
const NaturalCloth = preload("res://natural_cloth.gd")
const Heraldry = preload("res://heraldry.gd")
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
	# Only fresh expeditions use this kit. Leave Inventory.new() unchanged
	# for the independent Dungeon Demo, tests, and legacy-save fallback.
	var starter := Inventory.new()
	starter.body.assign({"under":"tunic","outer":"plain_surcoat","cape":"","padding":"","mail_layer":"mail","hood":"","coif_layer":"coif","head":"nasal","chest":"","right_arm":"sword","left_arm":"wooden_shield"})
	starter.gold=10
	var rng:=RandomNumberGenerator.new()
	rng.randomize()
	starter.appearance.cloth=NaturalCloth.random_dye(rng)
	starter.appearance.surcoat_color=Heraldry.starter_surcoat_color(profile,rng,starter.appearance.cloth)
	starter.add_to_backpack("torch")
	starter.sync_provisions({"food":1})
	return {
		"version": VERSION, "generator": Layout.VERSION, "id": Crypto.new().generate_random_bytes(16).hex_encode(),
		"slot": slot, "seed": seed_value, "profile": profile.duplicate(true), "location": "town", "depth": 0,
		"floors": {}, "max_depth": 0, "finished": false, "minutes": START_TIME, "last_rest": START_TIME,
		"followers": [], "morale": .5, "follower_serial": 0, "encounter_serial": 0, "horse_owned": false,
		"last_meal": START_TIME, "cycle_seconds": Inventory.CALENDAR_DAY_SECONDS, "hp": 100, "stamina": 100.,
		"barrier": 65., "shield_lock": 0., "repair_wait": 0.,
		"food": 1, "fuel": 0, "potion": 0, "inventory": export_inventory(starter),
	}

# Binary native Variants preserve all typed coordinates, colors and inventory
# values without formatting/parsing thousands of decorative dictionaries.
# Retain the legacy slot filename and read older ConfigFile saves transparently.
const RUN_MAGIC := 0x4B475231

# Cache immutable historical-floor arrays only for real checkpoint callers.
# Direct callers default to uncached packing and retain arbitrary edits.
var packed_floor_marks:Dictionary={}
var packed_floor_run_id:Variant=null

func clear_packed_floor_marks()->void:
	packed_floor_marks.clear()
	packed_floor_run_id=null

func _packed_marks(marks:Array)->Dictionary:
	var rects:=PackedVector4Array()
	var colors:=PackedColorArray()
	var flags:=PackedByteArray()
	rects.resize(marks.size())
	colors.resize(marks.size())
	flags.resize(marks.size())
	for i in marks.size():
		var mark:Dictionary=marks[i]
		if mark.size()>2 and (mark.size()!=3 or not mark.has("decorative")): return {}
		var rect:Rect2=mark.rect
		rects[i]=Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y)
		colors[i]=mark.color
		flags[i]=2 if mark.get("decorative",false) else (1 if mark.has("decorative") else 0)
	return {"rects":rects,"colors":colors,"flags":flags}

func _pack_run(data:Dictionary,cache_historical:bool)->Dictionary:
	var result:=data.duplicate()
	var floors:Dictionary=data.get("floors",{}).duplicate()
	result["floors"]=floors
	# A store survives the slot picker. Drop references even if the new
	# run has no floors, or a previously cached floor no longer exists.
	if not cache_historical or packed_floor_run_id!=data.get("id"):
		clear_packed_floor_marks()
	packed_floor_run_id=data.get("id") if cache_historical else null
	for depth in packed_floor_marks.keys():
		if not floors.has(depth) or not floors[depth].get("marks") is Array:packed_floor_marks.erase(depth)
	# Last visited depth stays in the run while walking on the surface
	# or fighting outside. Those modes snapshot no dungeon marks: all
	# dungeon arrays are historical. Unknown/legacy modes keep the old
	# conservative active-depth policy. A floor snapshot creates a new
	# marks array, so the existing identity guard handles departure.
	var active_depth:Variant=null if data.get("location") in ["world","town","village","monastery","encounter"] else data.depth
	for depth in floors:
		var original:Dictionary=floors[depth]
		if not original.get("marks") is Array: continue
		var marks:Array=original.marks
		var cache:Dictionary=packed_floor_marks.get(depth,{})
		var packed:Dictionary={}
		if cache_historical and depth!=active_depth and cache.get("id")==data.id and is_same(cache.get("source"),marks):
			packed=cache.packed
		else:
			packed=_packed_marks(marks)
			if cache_historical: packed_floor_marks[depth]={"id":data.id,"source":marks,"packed":packed}
		if packed.is_empty(): continue
		var floor_copy:=original.duplicate()
		floor_copy.erase("marks")
		floor_copy["packed_marks_v1"]=packed
		floors[depth]=floor_copy
	return result

func _unpack_run(data:Dictionary,expand_marks:=true)->Dictionary:
	var floors:Variant=data.get("floors",{})
	if not floors is Dictionary: return {}
	for depth in floors:
		var floor_data:Variant=floors[depth]
		if not floor_data is Dictionary: return {}
		if not floor_data.has("packed_marks_v1"): continue
		var packed:Variant=floor_data.packed_marks_v1
		if not packed is Dictionary: return {}
		var rects:Variant=packed.get("rects")
		var colors:Variant=packed.get("colors")
		var flags:Variant=packed.get("flags")
		if not rects is PackedVector4Array or not colors is PackedColorArray or not flags is PackedByteArray: return {}
		if rects.size()!=colors.size() or rects.size()!=flags.size(): return {}
		# The slot menu needs identity/version only. Still perform exactly the
		# same structural validation, without allocating thousands of mark
		# dictionaries which would immediately be discarded on that screen.
		if not expand_marks:continue
		var marks:Array=[]
		marks.resize(rects.size())
		for i in rects.size():
			var rect:Vector4=rects[i]
			var mark:Dictionary={"rect":Rect2(rect.x,rect.y,rect.z,rect.w),"color":colors[i]}
			if flags[i]>0: mark["decorative"]=flags[i]==2
			marks[i]=mark
		floor_data.erase("packed_marks_v1")
		floor_data["marks"]=marks
	return data

func _read_run(path:String,expand_marks:=true)->Dictionary:
	if not FileAccess.file_exists(path): return {}
	var input:=FileAccess.open(path,FileAccess.READ)
	if input==null: return {}
	if input.get_length()>=4 and input.get_32()==RUN_MAGIC:
		var value:Variant=input.get_var(false)
		return _unpack_run(value,expand_marks) if value is Dictionary else {}
	input.close()
	var old:Variant=_read(path,"run",{})
	return old if old is Dictionary else {}

func _write_run(path:String,data:Dictionary,cache_historical:=false)->Error:
	var error:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	if error!=OK: return error
	var temporary:=path+".tmp"
	var output:=FileAccess.open(temporary,FileAccess.WRITE)
	if output==null: return FileAccess.get_open_error()
	output.store_32(RUN_MAGIC)
	output.store_var(_pack_run(data,cache_historical),false)
	output.flush()
	error=output.get_error()
	output.close()
	if error!=OK: return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))
func load_slot(slot: int) -> Dictionary:
	var data: Dictionary = _read_run(_path(slot))
	if data.is_empty():
		return {}
	for entry: Dictionary in codex():
		if entry.id == data.get("id"):
			return {}
	return data

# Read the exact same committed slots and Codex suppression, but do not
# unpack decorative historical floor marks or retain the full save graph.
# Resume still independently re-reads and expands the selected save.
func slot_summaries()->Array[Dictionary]:
	var results:Array[Dictionary]=[]
	var outcomes:=codex()
	for slot in range(1,SLOTS+1):
		var data:=_read_run(_path(slot),false)
		var summary:Dictionary={}
		if not data.is_empty() and not outcomes.any(func(entry:Dictionary):return entry.id==data.get("id")):
			for key in ["id","version","generator","profile","seed"]:
				if data.has(key):summary[key]=data[key]
			# An invalid nonempty legacy dictionary is still an incompatible
			# save, not an available new slot.
			if summary.is_empty():summary["version"]=null
		results.append(summary)
	return results

func supported(data: Dictionary) -> bool:
	return data.get("version") == VERSION and data.get("generator") == Layout.VERSION

func codex() -> Array:
	return _read(directory.path_join("codex.cfg"), "outcomes", [])

func save_run(data: Dictionary,cache_historical:=false) -> Error:
	# The temporary death-choice screen is itself resumable. Only a
	# genuine zero-HP pending combat save may bypass the normal HP guard.
	var pending:bool=data.get("death_pending",false)==true
	if data.hp<=0:
		if not pending or data.hp!=0 or data.get("location","") not in ["floor","encounter"]:return ERR_INVALID_DATA
	elif pending:return ERR_INVALID_DATA
	return _write_run(_path(data.slot),data,cache_historical)

func record_death(data: Dictionary) -> Error:
	var records := codex()
	if not records.any(func(entry: Dictionary): return entry.id == data.id):
		records.push_front({
			"id": data.id, "profile": data.profile.duplicate(true), "seed": data.seed,
			"depth": data.max_depth, "minutes": data.minutes, "outcome": "Died in the wilderness" if data.get("location")=="encounter" else "Died in the monastery",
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
	inventory.capture_worn_dyes()
	return {
		"appearance": inventory.appearance.duplicate(), "item_colors":inventory.item_colors.duplicate(),
		"gold": inventory.gold, "body": inventory.body.duplicate(), "horse_gear":inventory.horse_gear.duplicate(),
		"accessories": inventory.accessories.duplicate(), "backpack": inventory.backpack.duplicate(),
		"condition": inventory.condition.duplicate(), "torch_reserve": inventory.torch_reserve, "lantern_enabled": inventory.lantern_enabled,
		"materials": inventory.materials.duplicate(), "loadouts": inventory.loadouts.duplicate(true), "gear_reserves": inventory.gear_reserves.duplicate(true), "censer_charges": inventory.censer_charges.duplicate(true),
	}

static func restore_inventory(inventory, data: Dictionary) -> void:
	inventory.appearance = data.get("appearance",{}).duplicate()
	for id:String in inventory.Dyes.FIELDS:
		var field:String=inventory.Dyes.field(id)
		if inventory.appearance.has(field) and not inventory.Dyes.valid(id,inventory.appearance[field]):inventory.appearance.erase(field)
	inventory.gold = data.get("gold", 20)
	inventory.condition={}
	inventory.lantern_enabled=bool(data.get("lantern_enabled",true))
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
		inventory.body.get_or_add("cape","")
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
		inventory.restore_horse_gear(data.get("horse_gear",{}))
		inventory.normalize_hand_loadout()
		inventory.normalize_unique_items()
	inventory.censer_charges={}
	inventory.item_colors={}
	inventory.restore_gear_reserves(data.get("gear_reserves",{}))
	inventory.restore_censer_charges(data.get("censer_charges",{}))
	inventory.restore_item_dyes(data.get("item_colors",{}))
	inventory.sync_materials()
	inventory.restore_loadouts(data.get("loadouts",{}))

	if inventory.torch_reserve>0 and not inventory.owns("torch"):
		inventory.torch_reserve-=1
		inventory.add_to_backpack("torch")
