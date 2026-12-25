extends SceneTree
# Actual production EQ input. A contextual item's first click is never
# executed when a second click or Ctrl-click selects equip/stow instead.
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var panel
var gear
var demo
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func _initialize()->void:
	run.call_deferred()
func frames()->void:
	await process_frame
	await process_frame
func idle_right()->void:
	await create_timer(panel.RIGHT_ACTION_WINDOW+.06,true).timeout
	await frames()
func cell_for(id:String):
	for cell in panel.grid_cells+panel.body_cells.values():
		if cell.item_id==id and cell.is_visible_in_tree():return cell
	return null
func click_cell(id:String,ctrl:=false,double:=false)->void:
	var cell=cell_for(id)
	check(is_instance_valid(cell),"Visible right-click source "+id)
	if not is_instance_valid(cell):return
	click_at_cell(cell,ctrl,double)
func click_at_cell(cell:Control,ctrl:=false,double:=false)->void:
	var at:Vector2=cell.get_global_transform_with_canvas()*(cell.size*.5)
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_RIGHT
		event.position=at
		event.global_position=at
		event.ctrl_pressed=ctrl
		event.double_click=double
		event.pressed=down
		root.push_input(event,true)
func key(code:int)->void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event,true)
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory="user://eq-right-action-audit"
	demo.seed_text="42"
	demo._start_run()
	await frames()
	gear=demo.inventory
	for id in ["hood_up","cape","lantern","ring_bronze"]:
		if not gear.owns(id) and Gear.ITEMS.has(id):gear.add_to_backpack(id)
	check(gear.move("hood_up","hood") and gear.move("cape","cape") and gear.move("lantern","accessories") and gear.move("ring_bronze","accessories"),"Prepare three worn actionable items and ordinary ring")
	gear.lantern_enabled=true
	gear.set_condition("lantern",.61,false)
	var saved_oil:float=gear.condition_of("lantern")
	panel=flow.equipment
	key(KEY_E)
	await frames()
	check(panel.visible and not panel.view_only,"Actual E opens editable equipment")
	if not panel.visible:quit(1);return
	var hp:float=gear.condition_of("nasal")
	click_cell("nasal")
	await frames()
	check(gear.body.head=="" and gear.location("nasal")=="backpack" and gear.condition_of("nasal")==hp,"Ordinary helmet immediately stows without wear change")
	click_cell("nasal")
	await frames()
	check(gear.body.head=="nasal" and gear.condition_of("nasal")==hp,"Backpack helmet immediately equips without wear change")
	check(gear.add_gear_copy("nasal",1,.38),"Independent spare helmet granted")
	gear.changed.emit()
	await frames()
	var spare_helm:String=gear.backpack.filter(func(id):return id.begins_with("reserve:nasal:"))[0]
	click_cell(spare_helm)
	await frames()
	check(gear.body.head=="nasal" and is_equal_approx(gear.condition_of("nasal"),.38) and gear.location(spare_helm)=="backpack" and gear.condition_of(spare_helm)==hp,"Spare helmet replaces the worn copy without cloning or losing condition")
	click_cell("ring_bronze")
	await frames()
	check(gear.location("ring_bronze")=="backpack","Accessory without an action stows immediately")
	click_cell("ring_bronze")
	await frames()
	check(gear.location("ring_bronze")=="accessories","Stored accessory occupies first free accessory square")
	click_cell("food")
	await frames()
	check(gear.location("food")=="backpack" and demo.run.food==1,"Ordinary single right-click on rations cannot consume or equip them")
	gear.add_to_backpack("water_bottle",2)
	gear.changed.emit()
	await frames()
	click_cell("water_bottle")
	await frames()
	check(gear.location("water_bottle")=="accessories" and gear.material_count("water_bottle")==2,"Right-click equips throwable stack without consuming a flask")
	click_cell("water_bottle")
	await frames()
	check(gear.location("water_bottle")=="backpack" and gear.material_count("water_bottle")==2,"Right-click stows throwable without consumption")
	var sword:float=gear.condition_of("sword")
	click_cell("sword")
	await frames()
	check(gear.body.right_arm=="" and gear.location("sword")=="backpack" and gear.condition_of("sword")==sword,"Held weapon stows immediately and safely")
	click_cell("sword")
	await frames()
	check(gear.body.right_arm=="sword" and gear.body.left_arm=="wooden_shield" and gear.condition_of("sword")==sword,"Stored weapon equips in free right hand without displacing shield")
	check(gear.move("sword","left_arm"),"Mirror existing weapon and shield via validated swap")
	gear.add_to_backpack("spear")
	gear.add_to_backpack("buckler")
	gear.changed.emit()
	await frames()
	click_cell("spear")
	await frames()
	check(gear.body.left_arm=="spear" and gear.body.right_arm=="wooden_shield" and gear.location("sword")=="backpack","Replacement weapon follows existing left-hand weapon")
	click_cell("buckler")
	await frames()
	check(gear.body.right_arm=="buckler" and gear.body.left_arm=="spear" and gear.location("wooden_shield")=="backpack","Replacement shield follows existing right-hand shield")
	click_cell("wooden_shield")
	await frames()
	check(gear.body.right_arm=="wooden_shield" and gear.body.left_arm=="spear","Original shield restores same mirrored slot")
	click_cell("spear")
	await frames()
	check(gear.move("wooden_shield","left_arm"),"Restore left shield and free right hand")
	await frames()
	click_cell("torch")
	await frames()
	check(gear.body.right_arm=="" and gear.location("torch")=="backpack","Mounted lantern rejects additional torch without displacing existing gear")
	click_cell("hood_up")
	check(gear.body.hood=="hood_up" and not panel.pending_right_action.is_empty(),"First cowl click is pending without state change")
	await idle_right()
	check(gear.body.hood=="hood_down" and not gear.owns("hood_up"),"Single worn cowl click toggles exactly once")
	# A refresh between two actual presses recreates grid cells, but the
	# pending action is matched by the authoritative source identity.
	click_cell("hood_down")
	gear.changed.emit()
	await frames()
	click_cell("hood_down",false,true)
	await idle_right()
	check(gear.body.hood=="" and gear.location("hood_down")=="backpack" and not gear.owns("hood_up"),"Double right-click stows folded cowl without raising it")
	check(gear.move("hood_down","hood"),"Re-equip folded cowl")
	await frames()
	click_cell("hood_down",true)
	await idle_right()
	check(gear.location("hood_down")=="backpack" and not gear.owns("hood_up"),"Ctrl+RMB stows a cowl without toggling")
	click_cell("hood_down")
	check(gear.location("hood_down")=="backpack" and not panel.pending_right_action.is_empty(),"Stored cowl first click pending without toggle")
	await idle_right()
	check(gear.location("hood_up")=="backpack" and not gear.owns("hood_down"),"Stored cowl single click changes state exactly once")
	click_cell("hood_up")
	await frames()
	click_cell("hood_up",false,true)
	await idle_right()
	check(gear.body.hood=="hood_up" and not gear.owns("hood_down"),"Stored cowl double right-click equips without toggling")
	click_cell("hood_up",true)
	await idle_right()
	check(gear.location("hood_up")=="backpack","Ctrl+RMB stows correctly after quick equip")
	click_cell("hood_up",true)
	await idle_right()
	check(gear.body.hood=="hood_up" and not gear.owns("hood_down"),"Ctrl+RMB re-equips same raised cowl")
	click_cell("hood_up",true)
	await frames()
	click_cell("lantern")
	check(gear.is_lit("lantern") and gear.lantern_mounted(),"Mounted lamp stays lit during double-press window")
	await idle_right()
	check(not gear.is_lit("lantern") and gear.lantern_mounted() and gear.condition_of("lantern")==saved_oil,"Single mounted lamp click extinguishes without moving or consuming oil")
	click_cell("lantern")
	await frames()
	click_cell("lantern")
	await idle_right()
	check(gear.location("lantern")=="backpack" and not gear.lantern_enabled and gear.condition_of("lantern")==saved_oil,"Double right-click stows same physical extinguished lamp without relighting")
	click_cell("lantern")
	await idle_right()
	check(gear.is_lit("lantern") and gear.location("lantern")=="backpack","Single backpack wick action toggles only after the double-press window")
	click_cell("lantern")
	await frames()
	click_cell("lantern",false,true)
	await idle_right()
	check(gear.lantern_mounted() and gear.is_lit("lantern") and gear.body.left_arm=="wooden_shield" and gear.condition_of("lantern")==saved_oil,"Stored lamp double-click mounts without displacing shield or changing wick")
	click_cell("lantern",true)
	await frames()
	check(gear.location("lantern")=="backpack","Ctrl+RMB stows equipped lamp")
	click_cell("wooden_shield")
	await frames()
	check(gear.location("wooden_shield")=="backpack" and gear.move("lantern","right_arm"),"Ordinary shield stows and handheld lamp restored")
	await frames()
	click_cell("lantern",true)
	await idle_right()
	check(gear.location("lantern")=="backpack" and gear.lantern_enabled and gear.condition_of("lantern")==saved_oil,"Ctrl+RMB stows handheld lamp without changing wick")
	click_cell("cape")
	check(not panel.cape_palette.visible,"Worn cape palette deferred to permit an unstow-free double-click")
	await idle_right()
	check(panel.cape_palette.visible,"Single cape click opens dye palette")
	panel.cape_palette.hide()
	click_cell("cape")
	click_cell("cape",false,true)
	await idle_right()
	check(gear.location("cape")=="backpack" and not panel.cape_palette.visible,"Double-click stows cape without opening dye popup")
	click_cell("cape")
	check(not panel.cape_palette.visible,"Stored cape first press defers dye popup")
	click_cell("cape",false,true)
	await idle_right()
	check(gear.body.cape=="cape" and not panel.cape_palette.visible,"Stored cape double-click equips without opening palette")
	click_cell("cape",true)
	await frames()
	check(gear.location("cape")=="backpack","Ctrl+RMB stows cape after quick equip")
	# Stored reserves are separate physical instances. A spare lamp's
	# normal action must not toggle the canonical lantern's wick or oil.
	check(gear.add_gear_copy("lantern",1,.42,true),"Independent spare lantern granted")
	gear.changed.emit()
	await frames()
	var spare:String=gear.backpack.filter(func(id):return id.begins_with("reserve:lantern:"))[0]
	click_cell(spare)
	await idle_right()
	check(not gear.copy_lit(spare) and gear.is_lit("lantern") and is_equal_approx(gear.condition_of(spare),.42),"Stored spare wick action keeps canonical lamp and reserve condition")
	click_cell(spare,true)
	await idle_right()
	check(gear.body.left_arm=="lantern" and not gear.is_lit("lantern") and is_equal_approx(gear.condition_of("lantern"),.42) and gear.copy_lit(spare) and is_equal_approx(gear.condition_of(spare),saved_oil),"Ctrl+RMB equips exact reserve lamp wick and condition")
	click_cell("lantern",true)
	await frames()
	check(gear.location("lantern")=="backpack" and not gear.is_lit("lantern"),"Stowing reserve-promoted lamp preserves extinguished state")
	check(gear.move("hood_up","hood"),"Restore contextual item for close and lock checks")
	await frames()
	click_cell("hood_up")
	key(KEY_E)
	await frames()
	check(not panel.visible and gear.body.hood=="hood_down","Closing EQ commits one pending single action before returning to game")
	check(demo.checkpoint(),"Ordinary expedition checkpoint succeeds")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.inventory.body.hood=="hood_down" and saved.inventory.body.right_arm=="" and saved.inventory.backpack.has("lantern"),"Existing expedition checkpoint records original physical items and states after unequip")
	panel.open(gear,true,demo.supplies())
	await frames()
	click_cell("hood_down",true)
	click_cell("hood_down",false,true)
	await idle_right()
	click_cell("sword")
	await frames()
	check(gear.body.hood=="hood_down" and panel.pending_right_action.is_empty() and gear.location("sword")=="backpack","Read-only EQ rejects both ordinary and actionable mutations")
	panel.open(gear,false,demo.supplies())
	await frames()
	# Some legacy runs legitimately have two physical cowls, one in
	# each state. A pending toggle swaps their state IDs in place.
	var legacy_index:int=gear._first_free("backpack")
	gear._put("backpack",legacy_index,"hood_up")
	gear.changed.emit()
	await frames()
	click_cell("hood_up")
	click_cell("hood_down",true)
	await frames()
	check(gear.body.hood=="" and gear.backpack[legacy_index]=="hood_down" and gear.location("hood_up")=="backpack","Pending stored cowl toggle plus Ctrl+RMB stows the clicked physical worn cowl")
	click_cell("hood_up",true)
	await frames()
	check(gear.body.hood=="hood_up" and gear.backpack[legacy_index]=="hood_down","Restore the same two physical cowls")
	click_cell("hood_down")
	click_cell("hood_up")
	check(panel.pending_right_action.get("id","")=="hood_down","Second single-click queues the current state ID after flushing the first")
	await idle_right()
	check(gear.body.hood=="hood_up" and gear.backpack[legacy_index]=="hood_down","Two singles toggle both physical cowls exactly once")
	# The second click may be coalesced in the same frame as the first,
	# before the deferred inventory refresh repaints either cowl.
	click_cell("hood_down")
	click_cell("hood_up")
	check(panel.body_cells.hood.item_id=="hood_down","Clicked worn cell immediately follows the new state ID")
	click_at_cell(panel.body_cells.hood,false,true)
	await idle_right()
	check(gear.body.hood=="" and gear.backpack[legacy_index]=="hood_up" and gear.location("hood_down")=="backpack","Same-frame second press stows the clicked cowl after another action flushed")
	click_cell("hood_down",true)
	await frames()
	click_cell("hood_down")
	await idle_right()
	check(gear.body.hood=="hood_up" and gear.backpack[legacy_index]=="hood_down","Both cowls restored to opposite states for left-drag test")
	# Changing the earlier source's state ID must update that cell too,
	# not just the one where the second click flushed the first.
	var legacy_cell=panel.grid_cells.filter(func(c):return c.destination=="backpack" and c.slot_index==legacy_index)[0]
	click_cell("hood_down")
	click_cell("hood_up")
	check(legacy_cell.item_id=="hood_up" and panel.body_cells.hood.item_id=="hood_down","Coalesced alternating presses synchronize both renamed physical cells")
	click_at_cell(legacy_cell,true)
	await idle_right()
	check(gear.body.hood=="hood_down" and gear.backpack[legacy_index]=="hood_up","Third coalesced Ctrl+RMB equips correct physical backpack cowl after both pending actions")
	click_cell("hood_up")
	await idle_right()
	check(gear.body.hood=="hood_up" and gear.backpack[legacy_index]=="hood_down","Restore alternating fixture before left drag")
	# A left press also flushes the pending right action. Keep the
	# clicked slot through a deferred equipment refresh before motion.
	click_cell("hood_down")
	var left_source=cell_for("hood_up")
	var from:Vector2=left_source.get_global_transform_with_canvas()*(left_source.size*.5)
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=from
	press.global_position=from
	root.push_input(press,true)
	await frames()
	check(is_instance_valid(panel.pressed_cell) and panel.pressed_cell.item_id=="hood_down" and gear.body.hood=="hood_down","Left drag holds refreshed authoritative cowl across deferred grid rebuild")
	var empty_index:int=gear._first_free("backpack")
	var target=panel.grid_cells.filter(func(c):return c.destination=="backpack" and c.slot_index==empty_index)[0]
	var to:Vector2=target.get_global_transform_with_canvas()*(target.size*.5)
	var motion:=InputEventMouseMotion.new()
	motion.position=to
	motion.global_position=to
	motion.relative=to-from
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	check(is_instance_valid(panel.preview) and panel.preview.item_id=="hood_down","Drag preview belongs to clicked cowl after state exchange")
	var release:=InputEventMouseButton.new()
	release.button_index=MOUSE_BUTTON_LEFT
	release.position=to
	release.global_position=to
	root.push_input(release,true)
	await frames()
	check(gear.body.hood=="" and gear.backpack[legacy_index]=="hood_up" and gear.backpack[empty_index]=="hood_down","Drag stows only the physical worn cowl, preserving other cowl index")
	check(gear.move("hood_down","hood"),"Restore folded cowl for remaining checks")
	gear._put("backpack",legacy_index,"")
	gear.changed.emit()
	await frames()
	# If another source legitimately moves during a deferred left press,
	# the stale displayed item cannot subsequently equip or drop.
	left_source=cell_for("sword")
	from=left_source.get_global_transform_with_canvas()*(left_source.size*.5)
	press.position=from
	press.global_position=from
	root.push_input(press,true)
	check(gear.move("sword","right_arm"),"External valid move changes the pressed cell before motion")
	await frames()
	root.push_input(motion,true)
	root.push_input(release,true)
	await frames()
	check(gear.body.right_arm=="sword" and not is_instance_valid(panel.preview) and not is_instance_valid(panel.pressed_cell),"Stale press is cancelled instead of moving a different physical item")
	check(gear.move("sword","backpack"),"Restore sword after stale-source audit")
	await frames()
	# Exercise the exact same legal limits through the newly added click
	# path, rather than inventing a second ring or headgear validator.
	for id in ["ring_silver","ring_gold","ring_bronze_amethyst","ring_bronze_ruby","ring_bronze_emerald","ring_bronze_amber","ring_bronze_agate","ring_bronze_bezoar","ring_bronze_coral"]:
		gear.add_to_backpack(id)
		gear.move(id,"accessories")
	gear.add_to_backpack("ring_bronze_diamond")
	gear.changed.emit()
	await frames()
	var before:Dictionary=Store.export_inventory(gear)
	click_cell("ring_bronze_diamond")
	await frames()
	check(Store.export_inventory(gear)==before and gear.location("ring_bronze_diamond")=="backpack","Eleventh ring quick equip is rejected atomically")
	gear.add_to_backpack("beekeeper_hat")
	gear.add_to_backpack("cap")
	gear.changed.emit()
	await frames()
	click_cell("beekeeper_hat")
	await frames()
	check(gear.body.head=="beekeeper_hat" and gear.body.hood=="hood_down" and gear.body.coif_layer=="" and gear.location("nasal")=="backpack","Exclusive hat quick equip uses normal head layering and stows incompatible coif")
	before=Store.export_inventory(gear)
	click_cell("cap")
	await frames()
	check(Store.export_inventory(gear)==before,"Incompatible cap quick equip leaves entire outfit and ownership untouched")
	click_cell("cape")
	check(not panel.cape_palette.visible,"Stored cape ordinary right action waits without showing palette early")
	await idle_right()
	check(panel.cape_palette.visible and gear.location("cape")=="backpack","Stored cape ordinary right action opens palette without equipping")
	panel.cape_palette.hide()
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		panel.open(gear,false,demo.supplies())
		await frames()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("equipment-right-click-finished.png"))
	panel.hide()
	print("Equipment right-click audit: ",checks," checks, failures ",failures)
	quit(failures)
