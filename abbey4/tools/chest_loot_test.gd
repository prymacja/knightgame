extends SceneTree

const Art=preload("res://dungeon_prop_art.gd")
const Expedition=preload("res://expedition/expedition.gd")
const Inventory=preload("res://equipment_data.gd")
const Layout=preload("res://expedition/layout.gd")
var failures:=0
func check(ok:bool,word:String)->void:
	print("PASS " if ok else "FAIL ",word)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

func run()->void:
	# Validate the actual atlas cells use the closed chest footprint/anchor
	# while their separate opaque normal plane matches exactly.
	check(Art.load_atlases(),"Open chest and original atlases load")
	var unique:Dictionary={}
	var matched:=true
	for heading in range(8):
		var prop:={"kind":"chest","heading":heading,"position":Vector2.ZERO,"lid_open":true}
		var closed:=prop.duplicate()
		closed.erase("lid_open")
		var cell:=Art.cell(prop)
		var art:=Art.atlas_image(prop).get_region(cell)
		var spec:=Art.atlas_image(prop,true).get_region(cell)
		unique[art.get_data().hex_encode()]=true
		matched=matched and Art.dest(closed)==Art.dest(prop) and not art.is_invisible() and Art.shape_index(prop)==Art.OPEN_CHEST_SHAPE
		for y in range(cell.size.y):
			for x in range(cell.size.x):
				matched=matched and art.get_pixel(x,y).a==spec.get_pixel(x,y).a
	check(matched and unique.size()==8,"Eight genuine same-anchor open chest views with matching physical metadata")
	# Distribution and allowed items: a chest should be substantially more
	# likely to contain bonus equipment than a barrel or furniture.
	var chest_count:=0
	var misc_count:=0
	var chest_gear:=0
	var misc_gear:=0
	var valid:=true
	for i in range(1000):
		for chest in [true,false]:
			var id:="cache_%d"%i
			var loot:=Expedition.cache_bonus(42,i%4,id,chest)
			valid=valid and loot==Expedition.cache_bonus(42,i%4,id,chest)
			if not loot.is_empty():
				if chest: chest_count+=1
				else: misc_count+=1
			for item in loot:
				valid=valid and (item in Inventory.PROVISIONS or (Inventory.ITEMS.has(item) and item not in Inventory.LOCKED))
				if Inventory.ITEMS.has(item) and item!="torch":
					if chest: chest_gear+=1
					else: misc_gear+=1
	check(valid and chest_count>650 and chest_count<850 and misc_count>80 and misc_count<220 and chest_gear>misc_gear*5 and misc_gear>0,
		"Deterministic weighted loot: %d bonus chests (%d equipment), %d common (%d equipment)"%[chest_count,chest_gear,misc_count,misc_gear])
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://chest-loot-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	# Select against the actual revised plan and cache IDs, not the
	# obsolete cache_bonus table. A preserved multi-chest floor gives
	# enough genuine gear rolls to exercise new and duplicate pickups.
	var seed_value:=-1
	var predicted:Dictionary={}
	for candidate in range(1,80):
		var plan:=Layout.generate(candidate,0,true,false,true,true,false,false)
		if plan.is_empty() or plan.containers.size()<3:continue
		Layout.apply_loot_rules(plan,{"loot_rules_v2":true,"rare_chests_v2":false,"round_shield_loot_v1":true,"polearm_loot_v1":true},candidate,0)
		var found:Dictionary={}
		var first:Dictionary=plan.containers[0]
		for cache:Dictionary in plan.containers:
			if cache.id==first.id:continue
			for item in cache.loot:
				if Inventory.ITEMS.has(item) and not Inventory.stackable(item) and item not in first.loot and item not in ["sword","shield","helmet","chestplate","surcoat","tunic"]:
					found[item]=true
		if found.size()>=2:
			seed_value=candidate
			predicted=plan
			break
	check(seed_value>=0,"Real deterministic multi-chest fixture has two different genuine gear rolls")
	if seed_value<0:quit(failures+1);return
	demo.seed_text=str(seed_value)
	demo._start_run()
	# Exercise multiple real chest pickups in a preserved visited-floor
	# fixture; prop_loot_balance_test separately covers rare chests.
	var state:Dictionary=demo._state(0)
	state.rare_chests_v2=false
	state.irregular_v1=false
	state.open_cells_v1=false
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.plan.containers==predicted.containers,"Production cache plan exactly matches selected deterministic rewards")
	var cache:Dictionary=stage.plan.containers[0]
	var chest:Dictionary=stage.prop_for_id(cache.id)
	check(not chest.is_empty() and stage.prop_active(chest),"Real expedition chest resolves to physical prop")
	if chest.is_empty(): quit(failures+1);return
	var original_heading:int=chest.heading
	var original_position:Vector2=chest.position
	var initial_slot:int=stage.prop_slots[chest.id]
	var initial_boxes:int=stage.prop_collision.size()
	var reward:Dictionary=demo.cache_rewards(cache)
	var reachable:Vector2=Layout.prop_approach(stage.player_grid(),stage._cell(stage.player,stage.player_grid()),chest,stage.plan)
	check(reachable.is_finite(),"Opened chest is approachable")
	if reachable.is_finite(): stage.player=reachable
	var chest_hint:Dictionary=demo.interaction_prompt()
	check(chest_hint.get("text","")=="Ctrl to loot" and chest_hint.get("bottom_right",false) and not chest_hint.has("loot"),"Closed chest only has bottom-right prompt; its hidden loot is not previewed")
	var ctrl:=InputEventKey.new()
	ctrl.physical_keycode=KEY_CTRL
	ctrl.location=KEY_LOCATION_LEFT
	ctrl.pressed=true
	root.push_input(ctrl)
	ctrl.pressed=false
	root.push_input(ctrl)
	await process_frame
	check(stage.floor_state.opened.has(cache.id) and not demo.open_cache(cache) and demo.status=="","Intact chest loots once via actual Left Ctrl without a Found notice")
	var visual:Dictionary=stage.prop_visual(chest)
	check(Art.is_open_chest(visual) and visual.heading==original_heading and visual.position==original_position,"Opening raises lid without moving or rotating chest")
	check(stage.prop_active(chest) and stage.prop_slots[chest.id]==initial_slot and stage.prop_collision.size()==initial_boxes,"Opened chest keeps exact physical floor collision and stable owner")
	var codes:PackedInt32Array=stage.light.get_shader_parameter("solid_prop_kinds")
	var heights:PackedFloat32Array=stage.light.get_shader_parameter("solid_prop_heights")
	check(codes[initial_slot]==Art.OPEN_CHEST_SHAPE and is_equal_approx(heights[initial_slot],Art.OPEN_CHEST_HEIGHT),"Opened lid registered with the right shadow volume and height")
	var visible:Array=stage.visible_props(Rect2(original_position-Vector2(70,70),Vector2(140,140)))
	check(visible.any(func(p):return p[1].kind=="solid" and p[1].prop.id==chest.id and Art.is_open_chest(p[1].prop)),"Visible prop pipeline uses the opened atlas")
	for item in reward:
		if Inventory.ITEMS.has(item) and item!="torch":
			check(demo.inventory.owns(item),"Found equipment is held in real inventory: "+item)
	# Search the other natural chests to exercise actual gear pickups and
	# duplicate conversion, rather than only sampling the deterministic table.
	var new_gear:=0
	var duplicate_gear:=0
	for other:Dictionary in stage.plan.containers:
		if other.id==cache.id: continue
		var reward_other:Dictionary=demo.cache_rewards(other)
		var expected_gold:int=reward_other.get("gold",0)
		var own_before:Dictionary={}
		for item in reward_other:
			if Inventory.ITEMS.has(item) and item!="torch":
				own_before[item]=demo.inventory.owns(item)
				# Exercise duplicate payout on the first suitable bonus.
				if not own_before[item] and duplicate_gear==0:
					demo.inventory.add_to_backpack(item)
					own_before[item]=true
				if own_before[item]:
					expected_gold+=maxi(1,floori(float(Inventory.ITEMS[item].price)*.5))
					duplicate_gear+=1
				else: new_gear+=1
		var gold_before:int=demo.inventory.gold
		check(demo.open_cache(other) and demo.inventory.gold-gold_before==expected_gold,"Chest reward exact; spare gear converted, if present")
		for item in own_before: check(demo.inventory.owns(item),"Item registered uniquely: "+item)
	check(duplicate_gear>0 and new_gear>0,"Real new gear collected; owned gear rewarded without a second copy")
	check(demo.checkpoint(),"Opened chest and loot checkpointed")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.floors[0].opened.has(chest.id) and not saved.floors[0].broken.has(chest.id),"Old-compatible opened IDs persist independently from destruction")
	demo._resume_slot(demo.run.slot)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	var restored:Dictionary=stage.prop_for_id(cache.id)
	check(Art.is_open_chest(stage.prop_visual(restored)) and stage.prop_active(restored) and restored.heading==original_heading,"Save resume restores genuinely open intact chest")
	check(not demo.open_cache(cache),"Resume never rerolls collected chest")
	check(stage.break_prop(restored) and not stage.prop_active(restored) and not stage.dropped_loot().any(func(p):return p.id==cache.id),"Breaking an opened chest drops no second loot")
	# Simulate a pre-update save in which a closed chest was smashed before its reward.
	var other_cache:Dictionary=stage.plan.containers[-1]
	var smashed:Dictionary=stage.prop_for_id(other_cache.id)
	stage.floor_state.opened.erase(smashed.id)
	stage.floor_state.broken[smashed.id]=true
	stage.refresh_prop_collision()
	check(not stage.prop_active(smashed) and stage.dropped_loot().any(func(p):return p.id==smashed.id),"Old smashed/unopened chest is still a collectible rubble drop")
	check(demo.open_cache(other_cache) and not stage.prop_active(smashed) and not Art.is_open_chest(stage.prop_visual(smashed)),"Looting prior smashed chest does not resurrect it")
	print("Chest loot audit failures ",failures)
	quit(failures)
