extends SceneTree

const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func point(node:Control)->Vector2:return node.get_global_transform_with_canvas()*(node.size*.5)
func motion(at:Vector2,held:=false)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at;e.global_position=at;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func mouse(at:Vector2,held:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=held
	root.push_input(e,true)
func click(at:Vector2)->void:
	motion(at);mouse(at,true);mouse(at,false)
func frames()->void:
	await process_frame;await process_frame
func copies(gear:Gear,id:String)->Array:
	return gear.gear_reserves.keys().filter(func(k):return Gear.catalog_id(k)==id)
func cell_for(panel,id:String):
	for cell in panel.grid_cells:
		if cell.item_id==id:return cell
	return null
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await RenderingServer.frame_post_draw
	var out:=OS.get_environment("TEMP")
	if out.is_empty():out=OS.get_temp_dir()
	var dir:=out.path_join("knightgame-spawner-copies")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir.path_join(name+".png"))
func run()->void:
	var gear:=Gear.new()
	gear.set_condition("sword",.24,false)
	check(gear.add_gear_copy("sword",2,.83) and gear.gear_copy_count("sword")==3 and is_equal_approx(gear.condition_of("sword"),.24),"Two copies are separate physical cells, not a condition repair")
	var copy:String=copies(gear,"sword")[0]
	check(gear.move_to(copy,"right_arm") and gear.body.right_arm=="sword" and is_equal_approx(gear.condition_of("sword"),.83) and is_equal_approx(gear.condition_of(copy),.24),"Selecting a spare equips it while its displaced physical item becomes the spare")
	check(gear.save_loadout(0) and gear.can_apply_loadout(0),"Extra physical swords do not invalidate legal type-based loadout")
	var before:=Store.export_inventory(gear)
	check(not gear.move_to(copy,"head") and before==Store.export_inventory(gear),"Illegal spare destinations never change item condition or ownership")
	var restored:=Gear.new()
	Store.restore_inventory(restored,before)
	check(restored.gear_reserves==gear.gear_reserves and restored.backpack==gear.backpack and is_equal_approx(restored.condition_of(copy),.24),"Spare identities and independent conditions survive save migration")
	var taken:=restored.take_for_ground(copy,"backpack",restored.backpack.find(copy))
	check(taken.id=="sword" and taken.count==1 and is_equal_approx(taken.condition,.24) and restored.gear_copy_count("sword")==2,"Dropping a spare removes exactly its own physical condition")
	taken=restored.take_for_ground("sword","right_arm")
	check(taken.count==1 and is_equal_approx(taken.condition,.83) and restored.gear_copy_count("sword")==1 and restored.location("sword")=="backpack" and is_equal_approx(restored.condition_of("sword"),.83),"Dropping the active item promotes a remaining real spare without equipping it")
	check(restored.legal_loadout() and restored.can_apply_loadout(0),"Promoted spare is a real owned item for a saved preset")
	var lamp:=Gear.new()
	check(lamp.add_gear_copy("lantern",1,.37,false) and lamp.add_gear_copy("lantern",1,.92,true),"Two independent lantern conditions")
	var spare_lamp:String=copies(lamp,"lantern")[0]
	check(lamp.move_to(spare_lamp,"accessories",0) and lamp.lantern_mounted() and lamp.is_lit("lantern") and not lamp.copy_lit(spare_lamp) and is_equal_approx(lamp.condition_of(spare_lamp),.37),"Selected lantern carries its own fuel and wick state")
	var cowl:=Gear.new()
	check(cowl.add_gear_copy("hood_up",3) and cowl.move("hood_up","head"),"Three physical raised cowls, one worn")
	var raised:String=copies(cowl,"hood_up")[0]
	var raised_cell:=cowl.backpack.find(raised)
	check(cowl.toggle_cowl("hood_up") and cowl.body.hood=="hood_down" and cowl.backpack[raised_cell]=="hood_up" and cowl.gear_copy_count("hood_up")==2 and cowl.gear_copy_count("hood_down")==1,"Toggling worn cowl promotes an existing raised spare in place")
	var cowl_copy:String=copies(cowl,"hood_up")[0]
	check(cowl.move_to(cowl_copy,"head") and cowl.body.hood=="hood_up" and cowl.gear_copy_count("hood_up")==2,"Remaining raised spare can be equipped immediately without reload")
	check(cowl.toggle_cowl(cowl_copy) and cowl.gear_copy_count("hood_up")==1 and cowl.gear_copy_count("hood_down")==2,"Right-click hood change on spare retains every physical cowl")
	var cowl_loaded:=Gear.new()
	Store.restore_inventory(cowl_loaded,Store.export_inventory(cowl))
	check(cowl_loaded.gear_reserves==cowl.gear_reserves and cowl_loaded.backpack==cowl.backpack and cowl_loaded.body==cowl.body,"Both cowl states and reserves survive reload")
	var preset_cowl:=Gear.new()
	check(preset_cowl.add_gear_copy("hood_down") and preset_cowl.move("hood_down","head") and preset_cowl.save_loadout(1) and preset_cowl.toggle_cowl("hood_down") and preset_cowl.add_gear_copy("hood_up",2),"Preset conversion test has two raised spares and no canonical folded cowl")
	var prior:=Store.export_inventory(preset_cowl)
	check(preset_cowl.can_apply_loadout(1) and prior==Store.export_inventory(preset_cowl),"Preset validation does not change reserve state")
	check(preset_cowl.apply_loadout(1) and preset_cowl.body.hood=="hood_down" and preset_cowl.owns("hood_up") and preset_cowl.gear_copy_count("hood_up")==2 and preset_cowl.gear_copy_count("hood_down")==1,"Preset-driven hood conversion promotes old-state spare atomically")
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://spawner-copies-test-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.pause_stage();demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_item_spawner()
	await frames()
	var gold:int=demo.inventory.gold
	var gold_cell:Button=tuning.spawn_cells.gold
	motion(point(gold_cell));tuning._process(0.)
	check(tuning.spawn_tooltip.visible and tuning.spawn_tooltip_label.text=="Gold" and gold_cell.icon!=null and gold_cell.text=="","Actual gold icon hover displays name-only tooltip")
	await capture("spawner-gold-tooltip")
	for i in 3:click(point(gold_cell))
	check(demo.inventory.gold==gold+3 and not demo.inventory.owns("gold"),"Three actual gold clicks increase only the correct run gold ledger")
	demo.inventory.set_condition("sword",.31,false)
	var original:Dictionary={}
	for id in ["sword","chestplate","shield"]:
		var button:Button=tuning.spawn_cells[id]
		var scroller:ScrollContainer=button.get_parent().get_parent()
		scroller.ensure_control_visible(button)
		await frames()
		original[id]=demo.inventory.gear_copy_count(id)
		motion(point(button));tuning._process(0.)
		check(tuning.spawn_tooltip.visible and tuning.spawn_tooltip_label.text==Gear.item_info(id).label and not button.disabled,"Repeated gear icon remains enabled with exact hover name: "+id)
		for i in 2:click(point(button))
		check(demo.inventory.gear_copy_count(id)==original[id]+2,"Two identical clicked gear pieces retained: "+id)
	check(is_equal_approx(demo.inventory.condition_of("sword"),.31),"Existing worn sword was not repaired by spawning new swords")
	var sword_copy:String=copies(demo.inventory,"sword")[0]
	check(demo.inventory.condition_of(sword_copy)==1.,"Each newly spawned sword has full condition")
	# Actual inventory drag from the reserve cell to the existing right-hand
	# square: the selected copy becomes the active item, and old wear stays.
	tuning.hide();flow.equipment.open(demo.inventory,false,demo.supplies())
	await frames()
	var panel=flow.equipment
	var reserve_cell=cell_for(panel,sword_copy)
	check(reserve_cell!=null and reserve_cell.icon!=null and reserve_cell.details.begins_with("Sword"),"Actual backpack reserve has ordinary sword sprite and tooltip")
	if reserve_cell==null:quit(1);return
	reserve_cell.get_parent().get_parent().ensure_control_visible(reserve_cell)
	await frames()
	await capture("spawner-spare-before-equip")
	var source:=point(reserve_cell)
	var dest:=point(panel.body_cells.right_arm)
	motion(source);mouse(source,true);motion(dest,true);mouse(dest,false)
	await frames()
	check(demo.inventory.body.right_arm=="sword" and demo.inventory.condition_of("sword")==1. and is_equal_approx(demo.inventory.condition_of(sword_copy),.31),"Dragging real spare cell equips full sword while old worn sword remains available")
	await capture("spawner-spare-after-equip")
	panel.hide()
	check(demo.checkpoint(),"Actual game checkpoint persists spare equipment")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await frames()
	check(demo.inventory.gear_copy_count("sword")==original.sword+2 and is_equal_approx(demo.inventory.condition_of(sword_copy),.31) and demo.inventory.gold==gold+3,"Actual run resume preserves duplicated gear, exact wear and gold")
	var before_overflow:int=demo.inventory.backpack.size()
	var before_copy_count:int=demo.inventory.gear_copy_count("sword")
	check(not demo.spawn_item("sword",60) and demo.inventory.gear_copy_count("sword")==before_copy_count,"Bulk unique gear grants remain forbidden")
	var all_grants:=true
	for i in 60:
		all_grants=demo.spawn_item("sword") and all_grants
	check(all_grants and demo.inventory.gear_copy_count("sword")==before_copy_count+60 and demo.inventory.backpack.size()>maxi(before_overflow,48),"Repeated single-copy grants use scrollable backpack overflow without overwriting items")
	flow.equipment.open(demo.inventory,false,demo.supplies())
	await frames()
	var scroll:ScrollContainer=flow.equipment.backpack_area.get_child(0)
	check(scroll.get_v_scroll_bar().max_value>scroll.get_v_scroll_bar().page,"Full backpack remains scrollable with an empty destination")
	print("Spawner copies audit: ",checks," checks, failures ",failures)
	quit(failures)
