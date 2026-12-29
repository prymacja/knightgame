extends RefCounted
## One low-priority worker pre-generates pure layout data. No Nodes, GPU
## resources or save records enter the worker. Never hand a mutable cached
## plan directly to Floor.configure (it appends saved admin props).
const Layout = preload("res://expedition/layout.gd")
const Furniture=preload("res://expedition/dungeon_light_furniture.gd")
const GEOMETRY_DIAGONAL:=1
const GEOMETRY_LIGHTS:=2

class Job extends RefCounted:
	var seed_value: int
	var floor_index: int
	var progression: bool
	var legacy_coffins: bool
	var nine_floor: bool
	var recovered_enemies:bool
	var irregular:bool
	var open_cells:bool
	var bandits:bool
	var enemy_tiers:bool
	var exit_room:bool
	var cardinal_gates:bool
	var safe_entry:bool
	var boss2_chieftain:bool
	var result: Dictionary
	var raw_geometry:Dictionary={}
	var geometry_flags:=-1
	var geometry_result:Dictionary={}
	func generate() -> void:
		if geometry_flags>=0:
			# Every input is a private copy; no scene, save ledger, inventory,
			# texture, GPU or ResourceLoader operation on this worker.
			geometry_result=raw_geometry
			if geometry_flags&GEOMETRY_DIAGONAL:Layout.add_diagonal_partition(geometry_result,seed_value,floor_index)
			if geometry_flags&GEOMETRY_LIGHTS:
				Furniture.apply(geometry_result,{"dungeon_lights_camps_v1":true,"bandit_fires_initialized":true},seed_value,floor_index)
		else:result=Layout.generate(seed_value,floor_index,progression,legacy_coffins,nine_floor,recovered_enemies,irregular,open_cells,bandits,enemy_tiers,exit_room,cardinal_gates,safe_entry,boss2_chieftain)

var seed_value: int
var enabled := false
var progression_mask:=0
var legacy_coffin_mask:=0
var nine_floor_mask:=0
var recovered_enemy_mask:=0
var irregular_mask:=0
var open_cells_mask:=0
var bandit_mask:=0
var enemy_tier_mask:=0
var exit_room_mask:=0
var cardinal_gate_mask:=0
var safe_entry_mask:=0
var boss2_chieftain:=true
var seed_overrides:Dictionary={}
var plans: Dictionary = {}
var prepared_geometry:Dictionary={}
var geometry_hits:=0
var task_id := -1
var job: Job

# Untouched floors always predict the current recipe. Scan the live saved
# flags exactly once per versioned floor instead of repeating eleven loops
# every frame. Explicit false/missing flags retain their legacy meaning.
static func recipe_for(floors:Dictionary)->Array:
	var all:=(1<<Layout.FLOOR_COUNT)-1
	var procedural:=(1<<Layout.PROCEDURAL_FLOOR_COUNT)-1
	var progression:=all
	var legacy:=0
	var nine:=all
	var recovered:=all
	var irregular:=all
	var open_cells:=all
	var bandits:=7
	var enemy_tiers:=procedural
	var exit_rooms:=procedural
	var cardinal:=procedural
	var safe:=procedural
	for index in Layout.FLOOR_COUNT:
		if not floors.has(index):continue
		var state:Dictionary=floors[index]
		var bit:=1<<index
		if not state.get("progression",false):progression&=~bit
		elif not state.get("coffin_pool_v2",false):legacy|=bit
		if not state.get("nine_floor_v1",false):nine&=~bit
		if not state.get("recovered_enemy_pool_v1",false):recovered&=~bit
		if not state.get("irregular_v1",false):irregular&=~bit
		if not state.get("open_cells_v1",false):open_cells&=~bit
		if index<3 and not state.get("bandit_pool_v1",false):bandits&=~bit
		if index<Layout.PROCEDURAL_FLOOR_COUNT:
			if not state.get("enemy_tiers_v2",false):enemy_tiers&=~bit
			if not state.get("exit_room_v1",false):
				exit_rooms&=~bit
				cardinal&=~bit
			elif not state.get("cardinal_gates_v1",false):cardinal&=~bit
			if not state.get("safe_entry_v1",false):safe&=~bit
	# Preserve all explicit seed overrides, not only those in current
	# procedural ranges, just as the old independent dictionary scan.
	var overrides:Dictionary={}
	for index in floors:
		var state:Dictionary=floors[index]
		if state.has("layout_seed"):overrides[index]=int(state.layout_seed)
	return [progression,legacy,nine,recovered,irregular,open_cells,bandits,enemy_tiers,exit_rooms,overrides,cardinal,safe,not floors.has(Layout.BOSS_TWO_FLOOR) or bool(floors[Layout.BOSS_TWO_FLOOR].get("boss2_chieftain_v1",false))]

func reset_for_floors(seed:int,floors:Dictionary)->void:
	var r:=recipe_for(floors)
	reset(seed,r[0],r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9],r[10],r[11],r[12])

func reset(new_seed: int, new_progression_mask := 0, new_legacy_coffin_mask := 0, new_nine_floor_mask:=0,new_recovered_enemy_mask:=0,new_irregular_mask:=0,new_open_cells_mask:=(1<<Layout.FLOOR_COUNT)-1,new_bandit_mask:=0,new_enemy_tier_mask:=0,new_exit_room_mask:=0,new_seed_overrides:Dictionary={},new_cardinal_gate_mask:=0,new_safe_entry_mask:=0,new_boss2_chieftain:=true) -> void:
	collect()
	if not enabled or seed_value!=new_seed:
		plans.clear();prepared_geometry.clear()
	else:
		# A versioned generation flag belongs to exactly one floor, not
		# the whole expedition. Retain all unaffected prefetched plans.
		var changed:=(progression_mask^new_progression_mask)|(legacy_coffin_mask^new_legacy_coffin_mask)|(nine_floor_mask^new_nine_floor_mask)|(recovered_enemy_mask^new_recovered_enemy_mask)|(irregular_mask^new_irregular_mask)|(open_cells_mask^new_open_cells_mask)|(bandit_mask^new_bandit_mask)|(enemy_tier_mask^new_enemy_tier_mask)|(exit_room_mask^new_exit_room_mask)|(cardinal_gate_mask^new_cardinal_gate_mask)|(safe_entry_mask^new_safe_entry_mask)
		if boss2_chieftain!=new_boss2_chieftain:changed|=1<<Layout.BOSS_TWO_FLOOR
		if changed!=0 or seed_overrides!=new_seed_overrides:
			for index in Layout.FLOOR_COUNT:
				if changed&(1<<index) or seed_overrides.get(index,new_seed)!=new_seed_overrides.get(index,new_seed):
					plans.erase(index);prepared_geometry.erase(index)
	seed_value=new_seed
	progression_mask=new_progression_mask
	legacy_coffin_mask=new_legacy_coffin_mask
	nine_floor_mask=new_nine_floor_mask
	recovered_enemy_mask=new_recovered_enemy_mask
	irregular_mask=new_irregular_mask
	open_cells_mask=new_open_cells_mask
	bandit_mask=new_bandit_mask
	enemy_tier_mask=new_enemy_tier_mask
	exit_room_mask=new_exit_room_mask
	cardinal_gate_mask=new_cardinal_gate_mask
	safe_entry_mask=new_safe_entry_mask
	boss2_chieftain=new_boss2_chieftain
	if seed_overrides!=new_seed_overrides:seed_overrides=new_seed_overrides.duplicate()
	enabled=true

func clear() -> void:
	collect()
	enabled=false
	plans.clear();prepared_geometry.clear()

func collect() -> void:
	if task_id==-1 or not WorkerThreadPool.is_task_completed(task_id): return
	_finish()

func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(task_id)
	if enabled and job.seed_value==_seed(job.floor_index) and job.progression==_themed(job.floor_index) and job.legacy_coffins==_legacy_coffins(job.floor_index) and job.nine_floor==_nine_floor(job.floor_index) and job.recovered_enemies==_recovered_enemies(job.floor_index) and job.irregular==_irregular(job.floor_index) and job.open_cells==_open_cells(job.floor_index) and job.bandits==_bandits(job.floor_index) and job.enemy_tiers==_enemy_tiers(job.floor_index) and job.exit_room==_exit_room(job.floor_index) and job.cardinal_gates==_cardinal_gates(job.floor_index) and job.safe_entry==_safe_entry(job.floor_index) and job.boss2_chieftain==_chieftain(job.floor_index):
		if job.geometry_flags>=0:
			if not job.geometry_result.is_empty():prepared_geometry[job.floor_index]={"flags":job.geometry_flags,"plan":job.geometry_result}
		else:plans[job.floor_index]=job.result
	task_id=-1
	job=null

func _seed(index:int)->int:
	return int(seed_overrides.get(index,seed_value))

func _themed(index: int) -> bool:
	return (progression_mask & (1<<index)) != 0

func _legacy_coffins(index: int) -> bool:
	return (legacy_coffin_mask & (1<<index)) != 0

func _nine_floor(index:int)->bool:
	return (nine_floor_mask & (1<<index)) != 0

func _recovered_enemies(index:int)->bool:
	return (recovered_enemy_mask & (1<<index)) != 0

func _irregular(index:int)->bool:
	return (irregular_mask & (1<<index)) != 0

func _open_cells(index:int)->bool:
	return (open_cells_mask & (1<<index)) != 0

func _bandits(index:int)->bool:
	return (bandit_mask & (1<<index)) != 0

func _enemy_tiers(index:int)->bool:
	return (enemy_tier_mask & (1<<index)) != 0

func _exit_room(index:int)->bool:
	return (exit_room_mask & (1<<index)) != 0

func _cardinal_gates(index:int)->bool:
	return (cardinal_gate_mask & (1<<index)) != 0

func _safe_entry(index:int)->bool:
	return (safe_entry_mask & (1<<index)) != 0

func _chieftain(index:int)->bool:
	return index!=Layout.BOSS_TWO_FLOOR or boss2_chieftain

func request(index: int) -> void:
	collect()
	if not enabled or index<0 or index>=Layout.FLOOR_COUNT or plans.has(index) or task_id!=-1: return
	job=_make_job(index)
	task_id=WorkerThreadPool.add_task(job.generate,false,"Generate dungeon floor %d"%(index+1))

func _make_job(index:int)->Job:
	var job:=Job.new()
	job.seed_value=_seed(index)
	job.floor_index=index
	job.progression=_themed(index)
	job.legacy_coffins=_legacy_coffins(index)
	job.nine_floor=_nine_floor(index)
	job.recovered_enemies=_recovered_enemies(index)
	job.irregular=_irregular(index)
	job.open_cells=_open_cells(index)
	job.bandits=_bandits(index)
	job.enemy_tiers=_enemy_tiers(index)
	job.exit_room=_exit_room(index)
	job.cardinal_gates=_cardinal_gates(index)
	job.safe_entry=_safe_entry(index)
	job.boss2_chieftain=_chieftain(index)
	return job

func geometry_ready(index:int,flags:int)->bool:
	collect()
	return flags==0 or (prepared_geometry.has(index) and prepared_geometry[index].flags==flags)

func request_geometry(index:int,flags:int)->void:
	collect()
	if not enabled or flags==0 or not plans.has(index) or task_id!=-1 or geometry_ready(index,flags):return
	job=_make_job(index);job.geometry_flags=flags;job.raw_geometry=plans[index].duplicate(true)
	task_id=WorkerThreadPool.add_task(job.generate,false,"Prepare dungeon geometry %d"%(index+1))

func obtain_geometry(index:int,flags:int)->Dictionary:
	collect()
	if flags==0 or not prepared_geometry.has(index) or prepared_geometry[index].flags!=flags:return {}
	geometry_hits+=1
	return prepared_geometry[index].plan.duplicate(true)

func remember_geometry(index:int,flags:int,plan:Dictionary)->void:
	if flags==0 or not enabled or not plans.has(index):return
	prepared_geometry[index]={"flags":flags,"plan":plan.duplicate(true)}

func ready(index: int) -> bool:
	collect()
	return plans.has(index)

func obtain(index: int) -> Dictionary:
	collect()
	if task_id!=-1 and job.geometry_flags<0 and job.seed_value==_seed(job.floor_index) and job.floor_index==index and job.progression==_themed(index) and job.legacy_coffins==_legacy_coffins(index) and job.nine_floor==_nine_floor(index) and job.recovered_enemies==_recovered_enemies(index) and job.irregular==_irregular(index) and job.open_cells==_open_cells(index) and job.bandits==_bandits(index) and job.enemy_tiers==_enemy_tiers(index) and job.exit_room==_exit_room(index) and job.cardinal_gates==_cardinal_gates(index) and job.safe_entry==_safe_entry(index) and job.boss2_chieftain==_chieftain(index): _finish()
	if not plans.has(index): plans[index]=Layout.generate(_seed(index),index,_themed(index),_legacy_coffins(index),_nine_floor(index),_recovered_enemies(index),_irregular(index),_open_cells(index),_bandits(index),_enemy_tiers(index),_exit_room(index),_cardinal_gates(index),_safe_entry(index),_chieftain(index))
	return plans[index].duplicate(true)

func close() -> void:
	# Reap a pending task before the owning expedition is removed.
	enabled=false
	if task_id!=-1: _finish()
	plans.clear();prepared_geometry.clear()
