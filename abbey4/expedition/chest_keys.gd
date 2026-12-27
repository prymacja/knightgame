extends RefCounted

# A separate deterministic progression reward; no change to the original
# geometry, chest rarity, price or independent per-object loot RNG.
const ITEM:="key"
const RECORD:="chest_keys_v1"
const STORAGE:=["crate","barrel","urn","sarcophagus","upright_sarcophagus","furniture","wardrobe_side","crate_stack_small","crate_stack_medium","crate_stack_large","crate_stack_four","barrel_side","barrel_stack","barrel_stack_three"]

static func locked(state:Dictionary,cache:Dictionary,prop:Dictionary={})->bool:
	var id:String=str(cache.get("cache_id",cache.get("id",prop.get("cache_id",prop.get("id","")))))
	return (bool(cache.get("locked",false)) or bool(prop.get("locked",false))) and not state.get("unlocked_chests",{}).has(id) and not state.get("opened",{}).has(id)

static func unlocked(state:Dictionary,prop:Dictionary)->bool:
	return bool(prop.get("locked",false)) and state.get("unlocked_chests",{}).has(prop.get("cache_id",prop.get("id","")))

static func _can_hold(state:Dictionary,prop:Dictionary)->bool:
	var id:String=prop.get("id","")
	# Older exposed caches must retain their exact prior rolls. Never
	# retrofit a claimed or partly collected reward, or an optional cell.
	return not id.is_empty() and prop.get("breakable",false) and not prop.get("locked",false) and not state.get("broken",{}).has(id) and not state.get("opened",{}).has(id) and not state.get("loot_taken",{}).has(id) and not state.get("legacy_loot_ids",{}).has(id)

static func prepare(plan:Dictionary,state:Dictionary,seed_value:int,depth:int)->void:
	var props:Array=plan.get("props",[])
	var locked_count:=0
	var seen:Dictionary={}
	for cache:Dictionary in plan.get("containers",[])+props:
		var id:String=cache.get("cache_id",cache.get("id",""))
		if id.is_empty() or seen.has(id) or not locked(state,cache):continue
		seen[id]=true
		locked_count+=1
	if not state.has(RECORD):
		if locked_count<=0:return
		var candidates:Array=[]
		var ordinary_chests:Array=[]
		var retired:Array=[]
		for prop:Dictionary in props:
			if prop.kind in STORAGE and _can_hold(state,prop):candidates.append(prop)
			elif prop.kind=="chest" and _can_hold(state,prop):ordinary_chests.append(prop)
			elif prop.kind in STORAGE and state.get("broken",{}).has(prop.id):retired.append(prop)
		# Normal floor generation has numerous reachable physical storage
		# objects. An unlocked chest is also a breakable container.
		if candidates.is_empty():candidates=ordinary_chests
		var rng:=RandomNumberGenerator.new()
		rng.seed=hash(Vector4i(seed_value,depth,0x6b6579,locked_count))
		candidates.sort_custom(func(a,b):return str(a.id)<str(b.id))
		if not candidates.is_empty():
			var prop:Dictionary=candidates[rng.randi_range(0,candidates.size()-1)]
			state[RECORD]={"holder":prop.id,"position":prop.position,"count":locked_count}
		else:
			# Historical explored and fully looted floors may have no intact
			# breakables. Recover a separate key left in the wreckage, never
			# reset or rewrite a claimed reward ledger. Old unusual layouts
			# without an ordinary broken storage object use the reachable
			# original entrance position.
			retired.sort_custom(func(a,b):return str(a.id)<str(b.id))
			var at:Vector2=plan.get("entry",Vector2.ZERO)
			var id:="chest_key_recovery"
			if not retired.is_empty():
				var source:Dictionary=retired[rng.randi_range(0,retired.size()-1)]
				at=source.position
				id="chest_key_recovery_"+str(source.id)
			state[RECORD]={"holder":id,"position":at,"count":locked_count,"recovery":true}
	var record:Dictionary=state.get(RECORD,{})
	if record.is_empty() or record.get("recovery",false):return
	var id:String=record.get("holder","")
	for prop:Dictionary in props:
		if prop.get("id","")!=id:continue
		# The generated prop's loot is reconstructed every visit. Exact
		# assignment, rather than +=, also makes prepare idempotent.
		if not prop.has("loot"):prop.loot={}
		prop.loot[ITEM]=maxi(1,int(record.get("count",1)))
		# Existing admin-generated records already mark loot_v2, and
		# generated ordinary props get it in Layout.apply_loot_rules.
		break

static func recovery_drop(state:Dictionary)->Dictionary:
	var record:Dictionary=state.get(RECORD,{})
	if not record.get("recovery",false) or state.get("opened",{}).has(record.get("holder","")):return {}
	return {"id":record.holder,"kind":"key_cache","position":record.position,"loot":{ITEM:maxi(1,int(record.get("count",1)))},"loot_v2":true}
