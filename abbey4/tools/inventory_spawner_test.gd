extends SceneTree

const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Rig=preload("res://wardrobe.gd")
var failures:=0

func check(ok:bool,words:String)->void:
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

func count_owned(gear:Gear,id:String)->int:
	var count:=0
	for item in gear.body.values()+gear.accessories+gear.backpack:
		if item==id: count+=1
	return count

func _expect_pair(right:String,left:String,mounted:bool)->bool:
	var group:=func(item:String)->int:
		if item.is_empty(): return 0
		if item in ["sword","mace","spear","greatsword"]: return 1
		if item in ["shield","wooden_shield","buckler"]: return 2
		if item in ["torch","lantern"]: return 3
		return -1
	var a:int=group.call(right)
	var b:int=group.call(left)
	if a<0 or b<0 or (mounted and (a==3 or b==3)): return false
	return a==0 or b==0 or (a==1 and b in [2,3]) or (b==1 and a in [2,3])

func run()->void:
	var ids:Array=["","sword","mace","spear","greatsword","shield","wooden_shield","buckler","torch","lantern","unknown"]
	var legal:=true
	for mounted:bool in [false,true]:
		for a:String in ids:
			for b:String in ids:
				legal=legal and Gear.legal_hands(a,b,mounted)==_expect_pair(a,b,mounted)
	check(legal,"All 242 category/mount hand combinations match the design rule")
	var gear:=Gear.new()
	gear.add_to_backpack("mace")
	gear.add_to_backpack("wooden_shield")
	gear.add_to_backpack("torch",3)
	gear.add_to_backpack("lantern")
	gear.add_to_backpack("copper_ring")
	gear.set_condition("lantern",.4,false)
	var before:=Store.export_inventory(gear)
	check(not gear.move("mace","left_arm") and not gear.move("wooden_shield","right_arm") and Store.export_inventory(gear)==before,"Invalid dual weapons/shields are refused transactionally")
	check(gear.move("torch","left_arm") and gear.body.left_arm=="torch" and gear.owns("shield"),"Weapon plus light swaps old shield into backpack")
	before=Store.export_inventory(gear)
	check(not gear.move("lantern","accessories") and not gear.move("lantern","right_arm") and not gear.move("shield","right_arm") and Store.export_inventory(gear)==before,"Mounted + handheld light, dual light and shield + light disallowed")
	check(gear.move("torch","backpack") and gear.move("lantern","accessories") and gear.move("shield","left_arm") and gear.legal_loadout(),"Mounted lantern frees hands for weapon and shield")
	check(gear.condition_of("lantern")==.4 and not gear.move("torch","left_arm"),"Mount preserves oil and blocks a second light")
	check(gear.move("sword","left_arm") and gear.body.left_arm=="sword" and gear.body.right_arm=="shield","Both legal hand assignments swap weapon and shield")
	check(gear.move("lantern","backpack") and gear.move("torch","right_arm") and gear.move("lantern","right_arm") and gear.torch_count()==3,"Replacing one light with another preserves all spare torches")
	var test_look:=Rig.DEFAULT.duplicate()
	test_look.right_arm="sword"
	test_look.left_arm="mace"
	before=Store.export_inventory(gear)
	check(not gear.equip_studio(test_look) and before==Store.export_inventory(gear),"Studio rejects invalid hands before granting/changing anything")
	test_look.left_arm="shield"
	check(gear.equip_studio(test_look) and gear.legal_loadout(),"Studio accepts valid sword + shield")
	check(gear.move("lantern","accessories"),"Lantern may mount with sword and shield")
	test_look.left_arm="torch"
	before=Store.export_inventory(gear)
	check(not gear.equip_studio(test_look) and before==Store.export_inventory(gear),"Studio cannot duplicate an accessory light")
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	var all_rolls:=true
	for mounted:bool in [true,false]:
		if not mounted: gear.move("lantern","backpack")
		for i in 256:
			var look:=Rig.random_look(rng,mounted)
			all_rolls=all_rolls and Gear.legal_hands(look.right_arm,look.left_arm,mounted) and gear.equip_studio(look)
	check(all_rolls,"512 random Studio equipment rolls are valid with or without a mounted lantern")
	var legacy:=Gear.new()
	Store.restore_inventory(legacy,{"body":{"right_arm":"mace","left_arm":"sword","head":"helmet","chest":"chestplate"},"accessories":[],"backpack":[],"condition":{"mace":.61,"sword":.72},"gold":3})
	check(legacy.body.right_arm=="mace" and legacy.body.left_arm=="" and legacy.owns("sword") and is_equal_approx(legacy.condition_of("sword"),.72),"Legacy dual weapons keep both items and conditions while stowing conflict")
	Store.restore_inventory(legacy,{"body":{"right_arm":"torch","left_arm":"shield"},"accessories":["lantern"],"backpack":[],"torch_reserve":2,"condition":{"torch":.33,"lantern":.56}})
	check(legacy.legal_loadout() and legacy.body.right_arm=="" and legacy.body.left_arm=="shield" and legacy.torch_count()==3 and legacy.owns("lantern") and is_equal_approx(legacy.condition_of("torch"),.33),"Legacy mounted + held conflict preserves light, shield, oil and spare torches")
	Store.restore_inventory(legacy,{"body":{"right_arm":"shield","left_arm":"lantern"},"accessories":[],"backpack":[]})
	check(legacy.legal_loadout() and legacy.owns("shield") and legacy.owns("lantern"),"Legacy shield-light pair is normalized without loss")
	Store.restore_inventory(legacy,{"body":{"right_arm":"sword","left_arm":"torch"},"accessories":[],"backpack":["sword","torch","torch","fuel","fuel"],"torch_reserve":1})
	legacy.sync_provisions({"fuel":4})
	check(legacy.legal_loadout() and legacy.torch_count()==4 and count_owned(legacy,"sword")==1 and count_owned(legacy,"torch")==1 and legacy.backpack.count("fuel")==1,"Legacy duplicate gear collapses to unique ID; extra torches remain actual spares")
	legacy.add_to_backpack("toadstool",7)
	legacy.add_to_backpack("toadstool",13)
	check(legacy.material_count("toadstool")==20 and count_owned(legacy,"toadstool")==1 and not legacy.move("toadstool","accessories"),"Material counts stack in one backpack cell and cannot equip")
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(legacy))
	check(restored.material_count("toadstool")==20 and restored.backpack==legacy.backpack,"Material inventory round-trips with exact quantity")
	check(Gear.item_info("fuel").label=="Oil" and "oil" not in Gear.registered_ids(),"Historic fuel key is solely exposed as Oil")
	# Actual Game Demo navigation, admin item selection and backpack.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://item-spawner-test"
	demo.seed_text="42"
	demo._start_run()
	demo.pause_stage()
	demo._open_settings(true)
	var tuning=flow.tuning
	check(not tuning.tabs.is_tab_hidden(tuning.item_spawner_tab),"Item Spawner tab is visible only in active Game Demo Navigation")
	tuning.open_item_spawner()
	check(tuning.tabs.current_tab==tuning.item_spawner_tab and tuning.spawn_picker.item_count==Gear.registered_ids().size(),"Actual spawner lists the full registered catalogue")
	tuning._populate_spawn_items("mushroom")
	check(tuning.spawn_picker.item_count>=1,"Item search filters by label or ID")
	tuning._populate_spawn_items("")
	var granted:=true
	for index in tuning.spawn_picker.item_count:
		tuning.spawn_picker.select(index)
		tuning.spawn_picker.item_selected.emit(index)
		var id:String=tuning.spawn_picker.get_item_metadata(index)
		if Gear.stackable(id):
			tuning.spawn_quantity.value=3
			tuning.spawn_button.pressed.emit()
			if id in Gear.PROVISIONS: granted=granted and int(demo.run[id])==3
			elif id=="torch": granted=granted and demo.inventory.torch_count()==4
			else: granted=granted and demo.inventory.material_count(id)==3
		else:
			if not tuning.spawn_button.disabled: tuning.spawn_button.pressed.emit()
			granted=granted and demo.inventory.owns(id) and count_owned(demo.inventory,id)==1 and tuning.spawn_button.disabled
	check(granted,"Real spawn button grants every catalogue item and exact stack quantities without cloning unique gear")
	check(not demo.spawn_item("sword",1) and not demo.spawn_item("not_an_item",1) and not demo.spawn_item("ruby",-4) and not demo.spawn_item("ruby",10000),"Direct spawner validates catalog, duplicate, negative and excessive quantities")
	flow.equipment.open(demo.inventory,false,demo.supplies())
	await process_frame
	var cells:Array=flow.equipment.grid_cells
	var vis:=true
	var art:=true
	for id in Gear.registered_ids():
		var matches:=cells.filter(func(cell):return cell.item_id==id)
		if demo.inventory.location(id) in ["head","chest","right_arm","left_arm"]:
			var body_cell=flow.equipment.body_cells[demo.inventory.location(id)]
			vis=vis and body_cell.item_id==id
			if "--icons-ready" in OS.get_cmdline_user_args(): art=art and body_cell.icon!=null and body_cell.icon.get_size()==Vector2(32,32)
		else:
			vis=vis and matches.size()==1
			if matches.size()==1:
				var cell=matches[0]
				if Gear.stackable(id): vis=vis and cell.quantity==(4 if id=="torch" else 3) and not cell.details.is_empty()
				if "--icons-ready" in OS.get_cmdline_user_args(): art=art and cell.icon!=null and cell.icon.get_size()==Vector2(32,32)
	check(vis and cells.any(func(cell):return cell.destination=="backpack" and cell.item_id==""),"All catalogue items and counts occupy navigable backpack/body cells with a spare destination")
	if "--icons-ready" in OS.get_cmdline_user_args(): check(art,"Every registered item displays an actual 32 × 32 native icon")
	var scroll:ScrollContainer=flow.equipment.backpack_area.get_child(0)
	check(scroll.get_v_scroll_bar().max_value>scroll.get_v_scroll_bar().page,"Large backpack remains vertically scrollable")
	flow.equipment.hide()
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.inventory.materials==demo.inventory.materials and saved.fuel==3 and saved.inventory.torch_reserve==3,"Spawner writes stacks to the actual save after every successful grant")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await process_frame
	check(demo.inventory.materials.size()==Gear.MATERIALS.size() and demo.inventory.material_count("amber")==3 and demo.inventory.torch_count()==4 and demo.run.fuel==3 and demo.inventory.owns("greatsword"),"All granted items, spare torches and Oil survive a real resume")
	flow.open_destination("dungeon")
	await process_frame
	check(tuning.tabs.is_tab_hidden(tuning.item_spawner_tab),"Item Spawner is hidden outside a saved Game Demo run")
	print("Inventory/Spawner failures: ",failures)
	quit(failures)
