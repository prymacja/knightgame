extends SceneTree
# Original independent per-flag loops are the exact recipe oracle.
const Layout=preload("res://expedition/layout.gd")
const Cache=preload("res://expedition/floor_plan_cache.gd")
var run_record:Dictionary={}
var checks:=0
var failures:=0
func _initialize()->void:test.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
# A floor with a persisted record from earlier versions regenerates its
# exact original prop layout. New and as-yet unvisited floors use the new
# themes; the first visit permanently records that choice.
func _progression_mask() -> int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("progression",false):
			mask|=1<<index
	return mask

# Previously visited themed floors still use their original object IDs.
func _legacy_coffin_mask() -> int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if floors.has(index) and floors[index].get("progression",false) and not floors[index].get("coffin_pool_v2",false):
			mask|=1<<index
	return mask

func _nine_floor_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("nine_floor_v1",false): mask|=1<<index
	return mask

func _recovered_enemy_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("recovered_enemy_pool_v1",false): mask|=1<<index
	return mask

func _irregular_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("irregular_v1",false): mask|=1<<index
	return mask

# Previously visited irregular plans originally included gates. New/untouched
# floor states omit them without reinterpreting their stable prop IDs or saves.
func _open_cells_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("open_cells_v1",false): mask|=1<<index
	return mask

# Existing visited floors keep their old enemy IDs and species. Only a
# never-generated upper floor uses the new human encounter stream.
func _bandit_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in range(3):
		if not floors.has(index) or floors[index].get("bandit_pool_v1",false):mask|=1<<index
	return mask

# A visited floor keeps its established roster and IDs. New procedural
# floors get the exact tier pool, independently of historical layout flags.
func _enemy_tier_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.PROCEDURAL_FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("enemy_tiers_v2",false):mask|=1<<index
	return mask

# Preserve previously visited plans and saved fixture/loot coordinates.
func _exit_room_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.PROCEDURAL_FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("exit_room_v1",false):mask|=1<<index
	return mask

# Cardinal stairs are a new geometry version, never retroactive.
func _cardinal_gate_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.PROCEDURAL_FLOOR_COUNT:
		if not floors.has(index) or (floors[index].get("exit_room_v1",false) and floors[index].get("cardinal_gates_v1",false)):mask|=1<<index
	return mask

# Only untouched and explicitly versioned procedural floors reserve the
# entrance chamber; never reinterpret an older saved encounter roster.
func _safe_entry_mask()->int:
	var mask:=0
	var floors:Dictionary=run_record.get("floors",{})
	for index in Layout.PROCEDURAL_FLOOR_COUNT:
		if not floors.has(index) or floors[index].get("safe_entry_v1",false):mask|=1<<index
	return mask

# Regeneration has an independent per-floor seed, leaving the run-wide
# seed, other floor records, and historical layouts untouched.
func floor_seed(index:int)->int:
	return int(run_record.get("floors",{}).get(index,{}).get("layout_seed",run_record.seed))

func _floor_seed_overrides()->Dictionary:
	var overrides:Dictionary={}
	for index in run_record.get("floors",{}):
		var state:Dictionary=run_record.floors[index]
		if state.has("layout_seed"):overrides[index]=int(state.layout_seed)
	return overrides


func reference_recipe(floors:Dictionary)->Array:
	run_record.floors=floors
	return [_progression_mask(),_legacy_coffin_mask(),_nine_floor_mask(),_recovered_enemy_mask(),_irregular_mask(),_open_cells_mask(),_bandit_mask(),_enemy_tier_mask(),_exit_room_mask(),_floor_seed_overrides(),_cardinal_gate_mask(),_safe_entry_mask(),not floors.has(Layout.BOSS_TWO_FLOOR) or bool(floors[Layout.BOSS_TWO_FLOOR].get("boss2_chieftain_v1",false))]

func sample(rng:RandomNumberGenerator,visited:int)->Dictionary:
	var result:Dictionary={}
	var keys:=["progression","coffin_pool_v2","nine_floor_v1","recovered_enemy_pool_v1","irregular_v1","open_cells_v1","bandit_pool_v1","enemy_tiers_v2","exit_room_v1","cardinal_gates_v1","safe_entry_v1","boss2_chieftain_v1"]
	for i in visited:
		var state:Dictionary={}
		for key:String in keys:
			match rng.randi_range(0,2):
				1:state[key]=true
				2:state[key]=false
		if rng.randf()<.4:state.layout_seed=rng.randi_range(-2000,2000)
		result[i]=state
	return result

func duration(floors:Dictionary,old:bool)->float:
	var start:=Time.get_ticks_usec()
	for i in 2000:
		if old:reference_recipe(floors)
		else:Cache.recipe_for(floors)
	return (Time.get_ticks_usec()-start)/1000.

func test()->void:
	var rng:=RandomNumberGenerator.new();rng.seed=712254
	var exact:=true
	for i in 600:
		var floors:=sample(rng,rng.randi_range(0,Layout.FLOOR_COUNT))
		if i%3==0:floors[17]={"layout_seed":-77}
		if i%5==0:floors["saved-extension"]={"layout_seed":42}
		exact=exact and Cache.recipe_for(floors)==reference_recipe(floors)
	check(exact,"600 deterministic mixed historical/current/missing floor flags plus independent override keys match the original mask loops")
	var cache:=Cache.new()
	var floors:Dictionary={}
	cache.reset_for_floors(42,floors)
	var expected:=Layout.generate(42,0,true,false,true,true,true,true,true,true,true,true,true)
	check(cache.obtain(0)==expected,"Real untouched Floor 1 uses the exact current seeded recipe")
	cache.obtain(1)
	var untouched:Dictionary=cache.plans[1]
	floors[0]={"progression":true,"nine_floor_v1":true,"layout_seed":77}
	cache.reset_for_floors(42,floors)
	var historical:=Layout.generate(77,0,true,true,true,false,false,false,false,false,false,false,false)
	check(not cache.ready(0) and is_same(untouched,cache.plans[1]) and cache.obtain(0)==historical,"Mutating one visited recipe invalidates only that floor and preserves exact historical override")
	cache.close()
	if "--profile" in OS.get_cmdline_user_args():
		for visited in [0,5,Layout.FLOOR_COUNT]:
			var states:=sample(rng,visited)
			var before:Array[float]=[];var after:Array[float]=[]
			for j in 7:
				if j%2==0:
					before.append(duration(states,true));after.append(duration(states,false))
				else:
					after.append(duration(states,false));before.append(duration(states,true))
			before.sort();after.sort()
			print("Recipe ",visited," visited, 2000 calls, paired median ms ",before[3]," / ",after[3])
	print("Floor recipe audit: ",checks," checks, ",failures," failures");quit(failures)
