extends RefCounted

## Independent deterministic loot stream. Existing enemy art is reused;
## corpse data is deliberately independent of live actor nodes and timers.
const SHEET = preload("res://art/enemy_corpses.png")
const CELL := Vector2i(96,64)
const Inventory = preload("res://equipment_data.gd")
const Bandits=preload("res://bandit_enemy.gd")
const Skeletons=preload("res://skeleton_enemy.gd")
const GEMS := ["amber","amethyst","ruby","emerald","diamond"]

static func record(source:Dictionary, position:Vector2, axis:Vector2, seed_value:int, depth:int, legacy := false)->Dictionary:
	# Demons disperse: no body, marker, or materials.
	var kind:String=source.get("kind","")
	if kind=="demon" or source.get("sprite","") in ["bee_swarm","idol"]: return {}
	var id:String="corpse_"+source.id
	var face:=posmod(roundi(axis.angle()*8./TAU),8) if axis.length_squared()>.0001 else posmod(hash(id),8)
	var result:Dictionary={"id":id,"position":position,"source_enemy":source.id,"kind":kind,
		"sprite":source.get("sprite","penitent"),"heading":face,"loot":{},"condition":{}}
	# Pre-update runs already paid kill gold automatically. Keep their
	# recorded body location while never issuing a retroactive second reward.
	if legacy: return result
	# One final, deterministic reward instead of (never in addition to)
	# the ordinary dragon roll. Legacy already-persisted corpses are kept.
	if source.get("boss_one",false) and source.id=="foe_boss1_basilisk" and result.sprite=="basilisk":
		result.loot={"gold":80,"diamond":2,"ruby":2,"emerald":1,"raw_meat":3,"reinforced_helm":1}
		result.condition={"reinforced_helm":.72}
		result.loot_v2=true
		return result
	# Distinct authored Chief reward, never paid to debug or ordinary
	# actors and never copied from the original Basilisk's corpse ledger.
	if source.get("boss_chieftain",false) and source.id=="foe_boss2_chieftain" and result.sprite=="dog_chieftain":
		result.loot={"gold":100,"emerald":2,"ruby":2,"diamond":1,"halberd":1,"plain_shield":1}
		result.condition={"halberd":.78,"plain_shield":.60}
		result.loot_v2=true
		return result
	if result.sprite=="bandit":
		var gear:Dictionary=source.get("bandit_data",{})
		if gear.is_empty():gear=Bandits.roll(int(source.get("bandit_seed",hash(Vector4i(seed_value,depth,hash(source.id),0x626e64)))),depth,int(source.get("bandit_grade_cap",2)))
		var dropped:=Bandits.loot_from(gear)
		result.merge(dropped,true)
		return result
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector4i(seed_value,depth,hash(source.id),0x6c6f6f74))
	var loot:Dictionary=result.loot
	if result.sprite=="skeleton":
		if source.has("skeleton_seed") or source.has("skeleton_data"):
			var bones:Dictionary=source.get("skeleton_data",{})
			if bones.is_empty():bones=Skeletons.roll(int(source.skeleton_seed),int(source.get("skeleton_depth",depth)))
			result.merge(Skeletons.loot_from(bones),true)
			return result
		loot.sword=1
		loot.buckler=1
		result.condition={"sword":maxf(.05,rng.randf_range(.04,.32)),"buckler":maxf(.05,rng.randf_range(.04,.32))}
		return result
	match kind:
		"bandit","reanimated":
			var weapon:String=["sword","mace","spear"][rng.randi_range(0,2)]
			loot[weapon]=1
			var torso:String=["gambeson","mail","chestplate"][rng.randi_range(0,2)]
			loot[torso]=1
			if rng.randf()<.45: loot[["cap","coif","nasal"][rng.randi_range(0,2)]]=1
			if rng.randf()<.42: loot[["plain_shield","plain_wooden_shield","buckler","round_wooden_shield"][rng.randi_range(0,3)]]=1
			if rng.randf()<.35: loot.gold=rng.randi_range(1,3)
			if rng.randf()<.25: loot.food=1
			if rng.randf()<.25: loot.plain_surcoat=1
		"wild beast","dragon","drake":
			if rng.randf()<(.8 if kind in ["dragon","drake"] else .45): loot.raw_meat=rng.randi_range(1,2) if kind in ["dragon","drake"] else 1
			if depth>=2 and rng.randf()<(.72 if kind in ["dragon","drake"] else .24): loot[GEMS[rng.randi_range(0,GEMS.size()-1)]]=1
		"cultist","possessed":
			if rng.randf()<.45: loot.gold=rng.randi_range(1,2+depth)
			if rng.randf()<.28: loot[["bandage","incense","sealed_scroll"][rng.randi_range(0,2)]]=1
			if depth>=2 and rng.randf()<.14: loot[GEMS[rng.randi_range(0,GEMS.size()-1)]]=1
	for item: String in loot:
		if Inventory.CONDITION_KIND.has(item):
			# Most abandoned equipment is nearly unusable. Exact condition
			# is stored at death and never rerolled by save/reload.
			result.condition[item]=Bandits.drop_condition(item,rng.randf_range(.04,.32 if depth<2 else .48))
	return result

static func cell(body:Dictionary)->Rect2:
	var row:=0
	match body.get("sprite",""):
		"cantor":row=1
		"dragon":row=2
	return Rect2(Vector2i(posmod(int(body.get("heading",0)),8),row)*CELL,CELL)

static func rare(loot:Dictionary)->bool:
	return loot.has("diamond") or loot.has("ruby") or loot.has("emerald")
