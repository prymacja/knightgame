extends SceneTree
# Actual production EQ input. A contextual item's first click is never
# executed when a second click or Ctrl-click selects stow instead.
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
	check(gear.location("nasal")=="backpack","Backpack non-actionable right click leaves it stored")
	click_cell("ring_bronze")
	await frames()
	check(gear.location("ring_bronze")=="backpack","Accessory without an action stows immediately")
	var sword:float=gear.condition_of("sword")
	click_cell("sword")
	await frames()
	check(gear.body.right_arm=="" and gear.location("sword")=="backpack" and gear.condition_of("sword")==sword,"Held weapon stows immediately and safely")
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
	await frames()
	check(gear.location("hood_up")=="backpack" and not gear.owns("hood_down"),"Stored cowl single click still immediately changes state")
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
	await frames()
	check(gear.is_lit("lantern") and gear.location("lantern")=="backpack","Single backpack wick action stays immediate")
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
	# Stored reserves are separate physical instances. A spare lamp's
	# normal action must not toggle the canonical lantern's wick or oil.
	check(gear.add_gear_copy("lantern",1,.42,true),"Independent spare lantern granted")
	gear.changed.emit()
	await frames()
	var spare:String=gear.backpack.filter(func(id):return id.begins_with("reserve:lantern:"))[0]
	click_cell(spare)
	await frames()
	check(not gear.copy_lit(spare) and gear.is_lit("lantern") and is_equal_approx(gear.condition_of(spare),.42),"Stored spare wick action keeps canonical lamp and reserve condition")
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
	check(gear.body.hood=="hood_down" and panel.pending_right_action.is_empty(),"Read-only EQ rejects Ctrl and double-click mutation")
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		panel.open(gear,false,demo.supplies())
		await frames()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("equipment-right-click-finished.png"))
	panel.hide()
	print("Equipment right-click audit: ",checks," checks, failures ",failures)
	quit(failures)
