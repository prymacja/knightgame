extends RefCounted

# Presets contain locations, never copies of items or of their condition.
# The unique active item, its wear and stack counts remain authoritative.
const SLOT_COUNT:=10
# The EQ shows 14 cells but old inventory layouts may scroll into extra
# rows. Retain their exact indices; 64 complete rows is a generous bounded
# compatibility envelope, not extra default capacity.
const ACCESSORY_CELLS:=14
const MAX_ACCESSORY_CELLS:=7*64
const SWITCH_DELAY:=.5
const BODY_SLOTS:=["under","padding","mail_layer","chest","outer","cape","hood","coif_layer","head","right_arm","left_arm"]
const Jewelry=preload("res://jewelry_art.gd")

static func input_slot(event:InputEvent,saving:=false)->int:
	if not event is InputEventKey or not event.pressed or event.echo: return -1
	if event.ctrl_pressed!=saving or event.alt_pressed or event.meta_pressed or event.shift_pressed: return -1
	var code:int=event.physical_keycode if event.physical_keycode!=0 else event.keycode
	if code>=KEY_0 and code<=KEY_9: return code-KEY_0
	if code>=KEY_KP_0 and code<=KEY_KP_9: return code-KEY_KP_0
	return -1

static func _valid_index(index:int)->bool:
	return index>=0 and index<SLOT_COUNT

# Validate the complete target, not a series of intermediate drag/swap
# operations. In particular swapping hands or a mounted lamp produces no
# transient dual weapon/light combination. Gaps in accessories are saved.
static func validate(gear,raw:Variant)->Dictionary:
	if not raw is Dictionary: return {}
	var worn:Variant=raw.get("body")
	var extras:Variant=raw.get("accessories")
	if not worn is Dictionary or not extras is Array or (worn.size()!=BODY_SLOTS.size() and not (worn.size()==BODY_SLOTS.size()-1 and not worn.has("cape"))) or extras.size()>MAX_ACCESSORY_CELLS: return {}
	var body:Dictionary[String,String]={}
	var accessories:Array[String]=[]
	var seen:Dictionary={}
	for slot:String in BODY_SLOTS:
		# Old presets predate the optional cape; all other slots remain exact.
		if slot=="cape" and not worn.has(slot):
			body[slot]=""
			continue
		if not worn.has(slot) or not worn[slot] is String: return {}
		var id:String=worn[slot]
		if id!="":
			if seen.has(id) or not gear._accepts(id,slot): return {}
			seen[id]=true
		body[slot]=id
	# Scrollable overflow can contain genuinely equipped legacy items. Keep
	# every occupied position and internal gap, trimming only empty tails.
	for i in extras.size():
		if not extras[i] is String: return {}
		var id:String=extras[i]
		if id!="":
			if seen.has(id) or not gear._accepts(id,"accessories"): return {}
			seen[id]=true
		accessories.append(id)
	while not accessories.is_empty() and accessories.back()=="": accessories.pop_back()
	if not gear.legal_hands(body.right_arm,body.left_arm,"lantern" in accessories) or not gear._legal_wear(body): return {}
	if Jewelry.ring_count(accessories)>Jewelry.RINGS_MAX: return {}
	var result:Dictionary={"body":body,"accessories":accessories}
	if raw.has("horse_gear"):
		var mount:Variant=raw.horse_gear
		if not mount is Dictionary or mount.size()!=gear.HORSE_SLOTS.size():return {}
		var horse:Dictionary[String,String]={}
		for slot:String in gear.HORSE_SLOTS:
			if not mount.get(slot) is String:return {}
			var id:String=mount[slot]
			if id!="":
				if seen.has(id) or not gear._accepts(id,slot):return {}
				seen[id]=true
			horse[slot]=id
		result.horse_gear=horse
	return result

static func capture(gear,index:int)->bool:
	if not _valid_index(index): return false
	var body:Dictionary[String,String]={}
	for slot:String in BODY_SLOTS:
		body[slot]=gear.body.get(slot,"")
	var raw:Dictionary={"body":body,"accessories":gear.accessories}
	for id:String in gear.HORSE_ITEMS:
		if gear.owns(id):
			raw.horse_gear=gear.horse_gear
			break
	var preset:=validate(gear,raw)
	if preset.is_empty(): return false
	var counts:=_owned_counts(gear)
	for id:String in preset.body.values()+preset.accessories+preset.get("horse_gear",{}).values():
		if id!="" and int(counts.get(id,0))!=1: return false
	gear.loadouts[index]=preset
	return true

# Old runs have no presets. Ignore malformed entries, preserving other
# valid numbered slots (including ones currently missing a consumed torch).
static func restore(gear,raw:Variant)->Dictionary:
	var result:Dictionary={}
	if not raw is Dictionary: return result
	for index in SLOT_COUNT:
		var preset:=validate(gear,raw.get(index,raw.get(str(index),null)))
		if not preset.is_empty(): result[index]=preset
	return result

static func _owned_counts(gear)->Dictionary:
	var counts:Dictionary={}
	for entries in [gear.body.values(),gear.horse_gear.values(),gear.accessories,gear.backpack]:
		for id:String in entries:
			if id!="": counts[id]=int(counts.get(id,0))+1
	return counts

static func _stow(bag:Array[String],id:String)->void:
	var vacancy:=bag.find("")
	if vacancy<0: bag.append(id)
	else: bag[vacancy]=id

# Resolve every reference to an actual owned item first. Failure leaves
# every location and scalar untouched, even if a torch burned out during
# the delay. A worn-out item remains the same equippable item. A cowl's
# up/down spelling is its state, not another physical garment.
static func plan(gear,index:int)->Dictionary:
	if not _valid_index(index): return {}
	var target:=validate(gear,gear.loadouts.get(index))
	if target.is_empty(): return {}
	var counts:=_owned_counts(gear)
	var selected:Dictionary={}
	var horse:Dictionary=target.get("horse_gear",gear.horse_gear).duplicate()
	var desired_ids:Array=target.body.values()+target.accessories+horse.values()
	var cowl_from:=""
	var cowl_to:=""
	var cloak_from:=""
	var cloak_to:=""
	for id:String in desired_ids:
		if id=="": continue
		var actual:=id
		if int(counts.get(actual,0))==0 and gear.is_cowl(id):
			actual=gear._other_cowl(id)
			cowl_from=actual
			cowl_to=id
		if int(counts.get(actual,0))==0 and gear.is_cloak(id):
			actual=gear._other_cloak(id)
			cloak_from=actual
			cloak_to=id
		if int(counts.get(actual,0))!=1 or selected.has(actual): return {}
		selected[actual]=true
	# Malformed duplicate *worn* entries cannot be stowed safely. Leave
	# them intact rather than silently delete or increase inventory.
	var old_worn:Array=gear.body.values()+gear.accessories+gear.horse_gear.values()
	for old_id:String in old_worn:
		if old_id!="" and int(counts.get(old_id,0))!=1: return {}
	var bag:Array[String]=gear.backpack.duplicate()
	for i in bag.size():
		if selected.has(bag[i]): bag[i]=""
	for old_id:String in old_worn:
		if old_id!="" and not selected.has(old_id): _stow(bag,old_id)
	var condition:Dictionary=gear.condition.duplicate()
	if not cowl_from.is_empty():
		# Preserve any imported condition record attached to this one
		# physical garment, exactly as toggling its existing cowl state.
		condition.erase(cowl_to)
		if condition.has(cowl_from): condition[cowl_to]=condition[cowl_from]
		condition.erase(cowl_from)
	return {"body":target.body,"horse_gear":horse,"accessories":target.accessories,"backpack":bag,"condition":condition,"cowl_from":cowl_from,"cowl_to":cowl_to,"cloak_from":cloak_from,"cloak_to":cloak_to}

static func apply(gear,index:int,notify:=true)->bool:
	var draft:=plan(gear,index)
	if draft.is_empty(): return false
	# Commit once, with no affected stack counts, light state, gold, dyes
	# or unrelated item condition. UI/rig listeners see the final set only.
	var different:bool=gear.body!=draft.body or gear.horse_gear!=draft.horse_gear or gear.accessories!=draft.accessories or gear.backpack!=draft.backpack or gear.condition!=draft.condition
	if different:
		gear.capture_worn_dyes()
		for id:String in draft.body.values()+draft.horse_gear.values():gear.remember_item_dye(id)
		if not draft.cowl_from.is_empty():gear.rename_item_dye(draft.cowl_from,draft.cowl_to)
		if not draft.cloak_from.is_empty():gear.rename_item_dye(draft.cloak_from,draft.cloak_to)
		gear.body.assign(draft.body)
		gear.horse_gear.assign(draft.horse_gear)
		gear.accessories.assign(draft.accessories)
		gear.backpack.assign(draft.backpack)
		# Ordinary location-only switches do not even replace the live
		# condition dictionary. Only the equivalent cowl-state ID can change.
		if gear.condition!=draft.condition: gear.condition.assign(draft.condition)
		if not draft.cowl_from.is_empty():gear._promote_spare(draft.cowl_from)
		if not draft.cloak_from.is_empty():gear._promote_spare(draft.cloak_from)
		gear.sync_worn_dyes()
		if notify: gear.changed.emit()
	return true
