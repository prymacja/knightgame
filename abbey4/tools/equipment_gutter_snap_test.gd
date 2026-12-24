extends SceneTree
# Exercise actual press, drag motion and release through production Equipment.
const Gear=preload("res://equipment_data.gd")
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
func cell_at_slot(dest:String,index:int):
	for cell in panel.grid_cells:
		if cell.destination==dest and cell.slot_index==index:return cell
	return null
func cell_for(id:String):
	for cell in panel.grid_cells+panel.body_cells.values():
		if cell.item_id==id and cell.is_visible_in_tree():return cell
	return null
func rect(cell)->Rect2:
	return cell.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,cell.size)
func drag(id:String,to:Vector2)->void:
	var source=cell_for(id)
	check(is_instance_valid(source),"Visible drag source "+id)
	if not is_instance_valid(source):return
	var from:=rect(source).get_center()
	var press:=InputEventMouseButton.new()
	press.position=from
	press.global_position=from
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	root.push_input(press,true)
	var motion:=InputEventMouseMotion.new()
	motion.position=to
	motion.global_position=to
	motion.relative=to-from
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	check(is_instance_valid(panel.preview),"Actual drag begins for "+id)
	var release:=InputEventMouseButton.new()
	release.position=to
	release.global_position=to
	release.button_index=MOUSE_BUTTON_LEFT
	root.push_input(release,true)
	await frames()
	check(not is_instance_valid(panel.preview),"Drag preview clears after release")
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
	demo.store.directory="user://eq-gutter-audit"
	demo.seed_text="42"
	demo._start_run()
	await frames()
	gear=demo.inventory
	for id in ["ring_bronze","hood_up","lantern","tunic"]:
		if not gear.owns(id):gear.add_to_backpack(id)
	check(gear.move_to("ring_bronze","backpack",0),"Prepare ring in exact source cell")
	panel=flow.equipment
	key(KEY_E)
	await frames()
	check(panel.visible and not panel.view_only,"Actual E opens equipment")
	if not panel.visible:quit(1);return
	var target=cell_at_slot("backpack",8)
	var r:=rect(target)
	var to:=Vector2(r.position.x-1,r.get_center().y)
	check(panel._cell_at(to)==null and panel._drop_cell_at(to,"ring_bronze")==target,"Horizontal gutter chooses nearer slot 8")
	await drag("ring_bronze",to)
	check(gear.backpack[8]=="ring_bronze","Horizontal gutter moves into chosen backpack index")
	target=cell_at_slot("backpack",14)
	r=rect(target)
	to=Vector2(r.get_center().x,r.position.y-1)
	check(panel._cell_at(to)==null and panel._drop_cell_at(to,"ring_bronze")==target,"Vertical gutter chooses nearer slot 14")
	await drag("ring_bronze",to)
	check(gear.backpack[14]=="ring_bronze","Vertical gutter moves into chosen backpack index")
	# Rule against relocating to a farther free slot in the accessory strip.
	target=cell_at_slot("accessories",11)
	r=rect(target)
	to=Vector2(r.position.x-1,r.get_center().y)
	check(panel._cell_at(to)==null and panel._drop_cell_at(to,"ring_bronze")==target,"Accessory gutter resolves to the nearby specific slot")
	await drag("ring_bronze",to)
	check(gear.accessories[11]=="ring_bronze","Accessory slot 11 selected, not first empty slot")
	target=cell_at_slot("accessories",11)
	r=rect(target)
	await drag("ring_bronze",Vector2(r.end.x+1,r.get_center().y))
	check(gear.accessories[11]=="ring_bronze","Nearest source cell is an intentional no-op")
	# Exact incompatible squares never redirect an item to another area.
	var column=panel.column_empty_cells.head
	if not column.is_visible_in_tree():
		for cell in panel.body_cells.values():
			if cell.column=="head" and cell.is_visible_in_tree():column=cell;break
	r=rect(column)
	await drag("ring_bronze",r.get_center())
	check(gear.accessories[11]=="ring_bronze","Exact incompatible head drop preserves source")
	# Choose a valid head location from the padding without eating the click.
	to=Vector2(r.position.x-1,r.get_center().y)
	check(panel._cell_at(to)==null and panel._drop_cell_at(to,"hood_up")==column,"Head edge gutter chooses existing head column")
	await drag("hood_up",to)
	check(gear.body.hood=="hood_up","Head gutter applies legal layer insertion")
	# Body and hands participate in the same nearest-legal policy.
	check(gear.owns("tunic") and (gear.location("tunic")=="backpack" or gear.move("tunic","backpack")) and gear.move("sword","backpack"),"Prepare body and hand gear")
	await frames()
	var body=panel.column_empty_cells.body
	if not body.is_visible_in_tree():
		for cell in panel.body_cells.values():
			if cell.column=="body" and cell.is_visible_in_tree():body=cell;break
	r=rect(body)
	to=Vector2(r.end.x+1,r.get_center().y)
	check(panel._cell_at(to)==null and panel._drop_cell_at(to,"tunic")==body,"Body padding selects body layer")
	await drag("tunic",to)
	check(gear.body.under=="tunic","Body padding equips tunic")
	var hand=panel.body_cells.right_arm
	r=rect(hand)
	to=Vector2(r.position.x-1,r.get_center().y)
	check(panel._cell_at(to)==null and panel._drop_cell_at(to,"sword")==hand,"Hand padding selects specific hand")
	await drag("sword",to)
	check(gear.body.right_arm=="sword","Hand padding equips sword")
	# A scrolled row is eligible only inside its clipped viewport.
	check(gear.add_gear_copy("sword",65,.5,true),"Prepare overflow backpack copies")
	gear.changed.emit()
	await frames()
	var scroller=cell_at_slot("backpack",0).get_parent().get_parent()
	scroller.scroll_vertical=99999
	await frames()
	var scroll_rect:=rect(scroller)
	var offscreen=cell_at_slot("backpack",0)
	check(not scroll_rect.intersects(rect(offscreen)),"Overflow scroll clips earlier grid rows")
	check(panel._drop_cell_at(rect(offscreen).get_center(),"ring_bronze")!=offscreen,"Clipped old cell cannot capture a release")
	# A distant release outside the whole window must never snap.
	var w:=rect(panel.window)
	check(panel._drop_cell_at(w.position-Vector2(1,1),"ring_bronze")==null,"Outside window never snaps")
	check(panel._drop_cell_at(w.position+Vector2(1,1),"ring_bronze")==null,"Distant blank padding never snaps")
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var screenshot:=root.get_texture().get_image()
		if screenshot!=null and not screenshot.is_empty():screenshot.save_png(OS.get_environment("TEMP")+"/equipment-gutter-snap-finished.png")
	print("Equipment gutter snap audit: %d checks, failures %d"%[checks,failures])
	quit(int(failures>0))