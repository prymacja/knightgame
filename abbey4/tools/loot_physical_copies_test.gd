extends SceneTree
# Production expedition, pointer and Equipment; prove every selected
# physical copy remains a real item, with exact partial/cap persistence.
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Corpse=preload("res://expedition/corpse_loot.gd")
const Bandit=preload("res://bandit_enemy.gd")
const Skeleton=preload("res://skeleton_enemy.gd")
var checks:=0
var failures:=0
var flow
var demo
var stage
var pointer
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func freeze()->void:
	stage=demo.stage;stage.set_process(false);stage.set_physics_process(false);stage.hud.set_process(false);stage.resume_game()
	pointer._set_relative_mode(false,false)
func refresh()->void:
	stage._process(0.);stage.hud._process(.20)
func click(at:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func motion(at:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at;e.global_position=at;e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
func key(code:int)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=true
	root.push_input(e,true);e=e.duplicate();e.pressed=false;root.push_input(e,true)
func cell(id:String)->Vector2:
	for i in stage.hud.loot_preview_items.size():
		if stage.hud.loot_preview_items[i].id==id:return stage.hud.loot_preview_cell(stage.hud._loot_preview_layout(),i).get_center()
	return Vector2.INF
func select(id:String)->bool:
	var p:=cell(id)
	if not p.is_finite():return false
	click(p,true);click(p,false);refresh()
	return true
func record(id:String,at:Vector2,items:Dictionary,condition:Dictionary)->Dictionary:
	var body:Dictionary={"id":id,"kind":"bandit","source_enemy":id.trim_prefix("corpse_"),"sprite":"bandit","position":at,"loot":items,"condition":condition}
	stage.floor_state.corpses[id]=body;stage.hud._clear_loot_preview();refresh()
	return body
func safe_ground()->Vector2:
	for room:Vector2 in stage.plan.rooms:
		for offset:Vector2 in [Vector2(45,28),Vector2(-45,28),Vector2(45,-28),Vector2(-45,-28),Vector2.ZERO]:
			var p:=room+offset
			if stage._resolve_player(p).distance_to(p)>1.:continue
			stage.player=p
			if demo.interaction_prompt().is_empty():return p
	return Vector2.INF
func count_wear(item:String,value:float)->int:
	var count:=0
	for id:String in demo.inventory.gear_reserves:
		if Gear.catalog_id(id)==item and is_equal_approx(demo.inventory.condition_of(id),value):count+=1
	return count
func fill_valid_spares()->Array[String]:
	# Construct a legal large pre-existing backpack in O(n), rather than
	# time thousands of unrelated Item Spawner clicks for this fixture.
	var fillers:Array[String]=[]
	if not demo.inventory.owns("mace"):demo.inventory.add_to_backpack("mace")
	var serial:=10000
	while demo.inventory.gear_reserves.size()<Gear.MAX_GEAR_COPIES-1:
		serial+=1
		var id:="reserve:mace:"+str(serial)
		demo.inventory.gear_reserves[id]={"condition":.8,"lantern_enabled":true}
		demo.inventory.backpack.append(id);fillers.append(id)
	return fillers
func remove_filler(id:String)->void:
	demo.inventory.gear_reserves.erase(id)
	var pos:int=demo.inventory.backpack.find(id)
	if pos>=0:demo.inventory.backpack[pos]=""

func run()->void:
	var valid:=true
	for seed in range(300):
		for outfit:Dictionary in [Bandit.roll(seed,0),Skeleton.roll(seed,4)]:
			var worn:Dictionary=outfit.duplicate(true)
			for item:String in worn.condition:
				worn.condition[item]=.001 if item not in ["torch","lantern"] else .023
			worn.provisions.food=2;worn.provisions.fuel=1
			var loot:=Bandit.loot_from(worn)
			valid=valid and loot.loot.get("food",0)==2 and loot.loot.get("fuel",0)==1
			for item:String in loot.condition:
				valid=valid and is_equal_approx(float(loot.condition[item]),.023 if item in ["torch","lantern"] else .05)
			valid=valid and worn.condition.values().all(func(v):return float(v)<.05)
	check(valid,"600 actual bandit/skeleton outfits snapshot ≥5% durability/edge, exact oil/fuel, provisions and no live wear repair")
	var legacy:=Corpse.record({"id":"old","kind":"bandit","sprite":"bandit"},Vector2.ZERO,Vector2.DOWN,42,0,true)
	check(legacy.loot.is_empty(),"Already-dead historic enemy never gains retroactive loot")
	change_scene_to_file("res://game_flow.tscn");await frames();flow=current_scene
	flow.tuning.values.godmode=false
	flow.open_destination("expedition");await frames();demo=flow.active
	demo.store.directory="user://loot-physical-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();demo._enter_floor(0)
	await frames();pointer=root.get_node("GamePointer");pointer.set_process(false);freeze()
	# Real natural enemy death hook, with deterministic known worn condition.
	var foe=stage.enemies.front()
	var source_id:String=""
	for id:String in stage.actor_by_id:
		if stage.actor_by_id[id]==foe:source_id=id;break
	var data:Dictionary=foe.bandit_data
	for item:String in data.condition:
		if item not in ["torch","lantern"]:data.condition[item]=0.
	data.provisions.food=2;data.provisions.fuel=1
	foe.hp=0.;stage._finish_enemy_death(foe,Vector2.RIGHT)
	var death:Dictionary=stage.floor_state.corpses.get("corpse_"+source_id,{})
	check(not death.is_empty() and death.loot.get("food",0)==2 and death.loot.get("fuel",0)==1 and death.condition.keys().all(func(item):return item in ["torch","lantern"] or is_equal_approx(float(death.condition[item]),.05)),"Actual natural bandit death records floored worn gear and its carried provisions")
	# Fixture isolated from ordinary marker priority after the real death.
	stage.floor_state.opened[death.id]=true;stage.enemies.clear()
	var at:=safe_ground()
	if not at.is_finite():check(false,"No reachable test ground");quit(failures);return
	demo.inventory.set_condition("sword",.81)
	var original_gold:int=demo.inventory.gold
	var old_count:int=demo.inventory.gear_copy_count("sword")
	var body:=record("corpse_debug_foe_new_copies",at,{"sword":2,"gold":3,"mail":1},{"sword":.05,"mail":.25})
	var first:=cell("sword");var last:=cell("mail")
	check(first.is_finite() and last.is_finite(),"Actual HUD shows generated physical gear and coin slots")
	click(first,true);motion(last);click(last,false);refresh()
	check(demo.cache_rewards(body).is_empty() and demo.inventory.gear_copy_count("sword")==old_count+2 and count_wear("sword",.05)==2 and demo.inventory.gold==original_gold+3 and is_equal_approx(demo.inventory.condition_of("sword"),.81),"Real mouse sweep acquires every physical copy and only the stated gold")
	key(KEY_E);await frames()
	var copies:=0
	for c in flow.equipment.grid_cells:
		if c.item_id.begins_with("reserve:sword:"):copies+=1
	check(flow.equipment.visible and copies>=2,"Both looted physical swords appear in the actual EQ backpack")
	key(KEY_E);await frames();pointer._set_relative_mode(false,false);refresh()
	var fillers:=fill_valid_spares()
	var mixed:=record("corpse_debug_foe_cap_copies",at,{"sword":2},{"sword":.32})
	stage.floor_state.player_drops[mixed.id]={"position":at,"items":{"sword":[{"count":1,"condition":0.}]}}
	var before:int=demo.inventory.gear_copy_count("sword")
	var zero_before:=count_wear("sword",0.)
	check(select("sword") and demo.inventory.gear_copy_count("sword")==before+1 and count_wear("sword",0.)==zero_before+1 and demo.cache_rewards(mixed)=={"sword":2},"One remaining copy slot recovers loose player gear at exact 0% and leaves generated units")
	before=demo.inventory.gear_copy_count("sword")
	check(select("sword") and demo.inventory.gear_copy_count("sword")==before and demo.cache_rewards(mixed)=={"sword":2},"Full physical copy cap leaves selected reward intact")
	remove_filler(fillers.pop_back())
	check(select("sword") and demo.inventory.gear_copy_count("sword")==before+1 and count_wear("sword",.32)==1 and demo.cache_rewards(mixed)=={"sword":1} and stage.floor_state.loot_taken[mixed.id].sword==1,"Freed copy capacity takes exactly one generated unit with partial claim")
	for id:String in fillers:remove_filler(id)
	var old_store:String=demo.store.directory
	var blocker:="user://loot-copy-block-"+str(Time.get_ticks_usec())
	var f:=FileAccess.open(blocker,FileAccess.WRITE);f.store_string("fixture");f.close()
	var prior:=Store.export_inventory(demo.inventory)
	demo.store.directory=blocker
	check(select("sword") and Store.export_inventory(demo.inventory)==prior and demo.cache_rewards(mixed)=={"sword":1},"Failed copy save rolls back physical inventory and generated claim")
	demo.store.directory=old_store
	check(select("sword") and demo.cache_rewards(mixed).is_empty() and count_wear("sword",.32)==2,"Restored save accepts exact remaining physical copy once")
	# Actual old active partial conflicts with generated partial: the fresh
	# reserves alone can fit; residual partial survives a real reload.
	demo.inventory.move("torch","left_arm");demo.inventory.set_condition("torch",.5)
	var torch_count:int=demo.inventory.torch_count()
	var torches:=record("corpse_debug_foe_torch_copies",at,{"torch":3},{"torch":.22})
	check(select("torch") and demo.inventory.torch_count()==torch_count+2 and is_equal_approx(demo.inventory.condition_of("torch"),.5) and demo.cache_rewards(torches)=={"torch":1},"Generated partial torch never silently sells; two fresh reserves collected")
	check(stage.floor_state.loot_taken.get(torches.id,{}).get("torch",0)==2 and stage.floor_state.loot_taken.get(torches.id,{}).get("__torch_partial_taken",true)==false,"Residual partial identity stored separately from exact count")
	demo._resume_slot(demo.run.slot);await frames();freeze();stage.enemies.clear();stage.player=at;refresh()
	check(demo.cache_rewards(torches)=={"torch":1} and demo.inventory.torch_count()==torch_count+2 and count_wear("sword",.32)==2,"Real checkpoint reload retains residual fuel and exact physical gear")
	check(select("torch") and demo.cache_rewards(torches)=={"torch":1} and demo.inventory.torch_count()==torch_count+2,"Incompatible partial cannot disappear after reload")
	demo.inventory.set_condition("torch",.5,false)
	demo.inventory.burn_lights(Gear.TORCH_SECONDS*.5)
	check(is_equal_approx(demo.inventory.condition_of("torch"),1.),"Burn active partial and promote full reserve")
	check(select("torch") and demo.cache_rewards(torches).is_empty() and demo.inventory.torch_count()==torch_count+2 and is_equal_approx(demo.inventory.condition_of("torch"),.22),"Freed active fuel slot recovers exact remaining partial")
	print("Physical loot copies: ",checks," checks, ",failures," failures")
	quit(failures)
