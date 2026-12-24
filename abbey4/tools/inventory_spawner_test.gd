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
	return a==0 or b==0 or (a==1 and b in [2,3]) or (b==1 and a in [2,3]) or (right=="torch" and b==2) or (left=="torch" and a==2)

func mouse(at:Vector2,down:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	event.position=at
	event.global_position=at
	root.push_input(event,true)

func motion(at:Vector2,held:=false)->void:
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event,true)

func point(control:Control)->Vector2:
	return control.get_global_transform_with_canvas()*(control.size*.5)

func drag(from:Control,to:Vector2)->void:
	var source:=point(from)
	motion(source)
	mouse(source,true)
	motion(to,true)
	mouse(to,false)

func cell_for(panel,id:String)->Control:
	for c in panel.body_cells.values()+panel.grid_cells:
		if c.item_id==id: return c
	return null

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
	check(not gear.move("lantern","right_arm") and Store.export_inventory(gear)==before,"Dual handheld lights disallowed")
	check(gear.move("shield","right_arm") and gear.body.right_arm=="shield" and gear.body.left_arm=="torch" and gear.can_attack() and gear.can_guard(),"Torch can act as a weapon with a shield in either hand")
	check(gear.move("lantern","accessories") and gear.location("torch")=="backpack" and gear.body.left_arm=="" and gear.move("shield","left_arm") and gear.move("sword","right_arm") and gear.legal_loadout(),"Mounting lantern automatically stows handheld torch, freeing both hands")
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
	check(tuning.item_spawner_button.visible and not tuning.item_spawner_page.visible,"Item Spawner reachable from Navigation, not as a tab")
	tuning.open_item_spawner()
	await process_frame
	await process_frame
	check(tuning.item_spawner_page.visible and not tuning.tabs.visible and tuning.spawn_cells.size()==Gear.spawn_ids().size(),"Visual spawner contains clickable sprites for every active item and Gold")
	check(not tuning.spawn_cells.has("copper_ring") and not tuning.spawn_cells.has("greatsword") and not demo.spawn_item("copper_ring") and not demo.spawn_item("greatsword"),"Retired items are not newly wired or spawned")
	var granted:=true
	var visual:=true
	var gold_before:int=demo.inventory.gold
	for id in tuning.spawn_cells:
		var cell:Button=tuning.spawn_cells[id]
		visual=visual and cell.icon!=null and cell.text.is_empty() and cell.expand_icon and cell.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST
		# Exercise the real clickable icon, including lower scroll rows.
		var scroller:ScrollContainer=cell.get_parent().get_parent()
		scroller.ensure_control_visible(cell)
		await process_frame
		var where:=point(cell)
		if id=="gold":
			for click in 3:
				motion(where)
				mouse(where,true)
				mouse(where,false)
			granted=granted and demo.inventory.gold==gold_before+3
		elif Gear.stackable(id):
			for click in 3:
				motion(where)
				mouse(where,true)
				mouse(where,false)
			if id in Gear.PROVISIONS: granted=granted and int(demo.run[id])==3
			elif id=="torch": granted=granted and demo.inventory.torch_count()==4
			else: granted=granted and demo.inventory.material_count(id)==3
		else:
			var copies_before:int=demo.inventory.gear_copy_count(id)
			motion(where)
			mouse(where,true)
			mouse(where,false)
			granted=granted and demo.inventory.gear_copy_count(id)==copies_before+1 and not cell.disabled
	check(visual,"Grid uses real large nearest-filtered item sprites and no text picker")
	check(granted,"Each real icon grants one stack unit or one physical unique item per click")
	var swords_before:int=demo.inventory.gear_copy_count("sword")
	var sword_copy_ok:bool=demo.spawn_item("sword",1)
	check(sword_copy_ok and demo.inventory.gear_copy_count("sword")==swords_before+1 and not demo.spawn_item("halberd",10) and not demo.spawn_item("not_an_item",1) and not demo.spawn_item("ruby",-4) and not demo.spawn_item("ruby",10000),"Direct spawner allows one owned-gear copy and rejects non-stack bulk, invalid catalog and out-of-range quantities")
	tuning.hide()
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
	check(demo.inventory.materials.size()==Gear.MATERIALS.size() and demo.inventory.material_count("amber")==3 and demo.inventory.torch_count()==4 and demo.run.fuel==3 and not demo.inventory.owns("greatsword"),"All granted items, spare torches and Oil survive a real resume")
	# Real user input, not a call to move_to: perform the exact gestures
	# originally reported failing in the Equipment screen.
	flow.equipment.open(demo.inventory,false,demo.supplies())
	await process_frame
	await process_frame
	var panel=flow.equipment
	var shield_cell:=cell_for(panel,"wooden_shield")
	if shield_cell==null:
		quit(1)
		return
	shield_cell.get_parent().get_parent().ensure_control_visible(shield_cell)
	await process_frame
	var icon_fills:bool=shield_cell.icon_rect().size.x>=shield_cell.size.x-5
	check(icon_fills,"Inventory art fills nearly the full slot")
	check(not "Backpack material" in demo.inventory.item_tooltip("ruby") and demo.inventory.item_tooltip("ruby")=="Ruby ×3" and not demo.inventory.item_description("wooden_shield") in demo.inventory.item_tooltip("wooden_shield"),"Tooltips retain concise labels, counts and technical values only")
	drag(shield_cell,point(panel.body_cells.left_arm))
	await process_frame
	await process_frame
	check(demo.inventory.body.left_arm=="wooden_shield" and demo.inventory.owns("shield"),"Real drag equips wooden shield and retains replaced metal shield")
	var metal_cell:=cell_for(panel,"shield")
	metal_cell.get_parent().get_parent().ensure_control_visible(metal_cell)
	await process_frame
	drag(metal_cell,point(panel.body_cells.right_arm))
	await process_frame
	await process_frame
	check(demo.inventory.body.left_arm=="shield" and demo.inventory.body.right_arm=="sword","Dropping a replacement shield on the other arm correctly replaces worn shield")
	shield_cell=cell_for(panel,"wooden_shield")
	shield_cell.get_parent().get_parent().ensure_control_visible(shield_cell)
	await process_frame
	drag(shield_cell,point(panel.body_cells.left_arm))
	await process_frame
	await process_frame
	var torch_cell:=cell_for(panel,"torch")
	torch_cell.get_parent().get_parent().ensure_control_visible(torch_cell)
	await process_frame
	drag(torch_cell,point(panel.body_cells.right_arm))
	await process_frame
	await process_frame
	check(demo.inventory.body.right_arm=="torch" and demo.inventory.body.left_arm=="wooden_shield","Real drag equips torch with wooden shield")
	var lamp_cell:=cell_for(panel,"lantern")
	lamp_cell.get_parent().get_parent().ensure_control_visible(lamp_cell)
	await process_frame
	# Drop in the strip gutter rather than a square; all of the strip
	# is an accessible mounting target.
	var gutter:Vector2=panel.accessories_area.get_global_transform_with_canvas()*Vector2(3,3)
	drag(lamp_cell,gutter)
	await process_frame
	await process_frame
	check(demo.inventory.lantern_mounted() and demo.inventory.location("torch")=="backpack" and demo.inventory.body.left_arm=="wooden_shield" and demo.inventory.torch_count()==4,"Real drag into accessory strip gutter mounts lantern and safely stows active torch")
	var sword_cell:=cell_for(panel,"sword")
	sword_cell.get_parent().get_parent().ensure_control_visible(sword_cell)
	await process_frame
	drag(sword_cell,point(panel.body_cells.right_arm))
	await process_frame
	await process_frame
	check(demo.inventory.body.right_arm=="sword" and demo.inventory.body.left_arm=="wooden_shield" and demo.inventory.lantern_mounted(),"Real drag restores sword+wooden shield with mounted lantern")
	panel.hide()
	flow.open_destination("dungeon")
	await process_frame
	check(not tuning.item_spawner_button.visible and not tuning.item_spawner_page.visible,"Item Spawner is hidden outside a saved Game Demo run")
	print("Inventory/Spawner failures: ",failures)
	quit(failures)
