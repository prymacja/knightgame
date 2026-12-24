extends SceneTree

# Actual root mouse press/drag/release on the real equipment view. Audit
# sparse, maximal and exclusive layer layouts and framebuffer captures.
var checks:=0
var failures:=0
var panel
var gear
var out_dir:=""

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func frames()->void:
	await process_frame
	await process_frame

func point(cell:Control)->Vector2:
	return cell.get_global_transform_with_canvas()*(cell.size*.5)

func visible_cells(column:String)->Array:
	var cells:Array=[]
	for child in panel.column_areas[column].get_children():
		if child.is_visible_in_tree(): cells.append(child)
	cells.sort_custom(func(a,b):return a.position.y<b.position.y)
	return cells

func ids(column:String)->Array:
	return visible_cells(column).map(func(cell):return cell.item_id)

func layout_audit(head:Array,body:Array,name:String)->void:
	check(ids("head")==head and ids("body")==body,name+" exact column item order and one legal vacant slot")
	var shown:Array=visible_cells("head")+visible_cells("body")
	shown.append(panel.body_cells.left_arm)
	shown.append(panel.body_cells.right_arm)
	for row in [visible_cells("head"),visible_cells("body")]:
		for i in range(1,row.size()):
			check(row[i].position.y-row[i-1].position.y==panel.CELL_SIDE,name+" no wasted or overlapping squares")
	for cell in shown+panel.grid_cells:
		check(cell.size==Vector2(68,68),name+" every slot is the same square size")
		if cell.icon!=null:
			check(cell.icon.get_size()==Vector2(32,32) and cell.icon_rect().size==Vector2(64,64),name+" full-size 2x native icon")
	for i in shown.size():
		var box:Rect2=shown[i].get_global_rect()
		check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(box),name+" visible square within actual screen")
		for j in range(i+1,shown.size()): check(not box.intersects(shown[j].get_global_rect()),name+" no visible cell collisions")
	for section in ["accessories","backpack"]:
		var cells:Array=panel.grid_cells.filter(func(cell):return cell.destination==section)
		var columns:=7 if section=="accessories" else 6
		var expected:=14 if section=="accessories" else 48
		check(cells.size()==expected,name+" exact baseline grid size "+section)
		for index in mini(cells.size(),expected):
			var cell:Control=cells[index]
			check(cell.position==Vector2((index%columns)*74,floori(float(index)/columns)*74).floor(),name+" ordered grid position "+section)
			var scroller:Control=cell.get_parent().get_parent()
			check(scroller.get_global_rect().encloses(cell.get_global_rect()),name+" entire baseline cell visible "+section)
	check(not panel.directions.visible,name+" no drag instruction")
	check(panel.backpack_area.get_theme_stylebox("panel") is StyleBoxEmpty and panel.accessories_area.get_theme_stylebox("panel") is StyleBoxEmpty,name+" no enclosing grid box")
	check(panel.body_cells.right_arm.get_global_rect().end.x<panel.column_areas.head.get_global_rect().position.x and panel.body_cells.left_arm.get_global_rect().position.x>panel.column_areas.body.get_global_rect().end.x,name+" arms flank the central columns")

func source_cell(id:String):
	for cell in panel.grid_cells+panel.body_cells.values():
		if cell.item_id==id and cell.is_visible_in_tree(): return cell
	return null

func mouse_button(at:Vector2,down:bool)->void:
	var button:=InputEventMouseButton.new()
	button.position=at
	button.global_position=at
	button.button_index=MOUSE_BUTTON_LEFT
	button.pressed=down
	root.push_input(button,true)

func mouse_move(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)

func drag(id:String,target,mid_refresh:=false)->void:
	var source=source_cell(id)
	check(is_instance_valid(source),"Real drag source exists for "+id)
	if not is_instance_valid(source): return
	if source.destination in ["backpack","accessories"]:
		var scroller:ScrollContainer=source.get_parent().get_parent()
		scroller.ensure_control_visible(source)
		await frames()
	mouse_button(point(source),true)
	mouse_move(point(target))
	check(is_instance_valid(panel.preview) and panel.pressed_cell==source,"Live drag retains its true source square for "+id)
	if mid_refresh:
		var preview=panel.preview
		gear.changed.emit()
		await frames()
		check(panel.preview==preview and panel.pressed_cell==source and panel.refresh_pending,"Mid-drag inventory update defers layout rebuild")
	mouse_button(point(target),false)
	await frames()
	check(not is_instance_valid(panel.preview) and not is_instance_valid(panel.pressed_cell),"Release clears preview for "+id)

func capture(name:String)->void:
	if out_dir.is_empty() or DisplayServer.get_name()=="headless": return
	var cursor=root.get_node("GamePointer")
	cursor.set_process(false)
	cursor.mouse_inside=true
	var at:=Vector2(1130,78)
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	cursor.pointer_position=at
	cursor.reticle.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name+".png"))
	cursor.set_process(true)

func _initialize()->void:
	if "--preview" in OS.get_cmdline_user_args():
		out_dir=OS.get_environment("TEMP").path_join("knightgame-equipment-columns")
		DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("dungeon")
	await frames()
	var dungeon=flow.active
	dungeon.pause_game()
	gear=dungeon.inventory
	for slot:String in gear.column_layers("head")+gear.column_layers("body"):
		gear.move(gear.body[slot],"backpack")
	for id in ["cap","coif","helmet","tunic","gambeson","mail","chestplate","surcoat","mitre","bishop_vestments","lantern","buckler","nasal","plain_surcoat","cape","heraldic_cape"]:
		if not gear.owns(id):gear.add_to_backpack(id)
	panel=flow.equipment
	panel.open(gear,false,{"food":3,"fuel":2,"potion":1})
	await frames()
	layout_audit([""],[""],"Empty")
	await capture("empty")
	# Equip in deliberately reverse and mixed order, always drop onto the
	# first existing square, not the item-specific hidden slot.
	await drag("helmet",visible_cells("head")[0],true)
	await drag("coif",visible_cells("head")[0])
	await drag("cap",visible_cells("head")[0])
	await drag("surcoat",visible_cells("body")[0])
	await drag("chestplate",visible_cells("body")[0])
	await drag("mail",visible_cells("body")[0])
	await drag("tunic",visible_cells("body")[0])
	await drag("gambeson",visible_cells("body")[0])
	await drag("cape",visible_cells("body")[0])
	layout_audit(["helmet","coif","cap"],["cape","surcoat","chestplate","mail","gambeson","tunic"],"Full")
	check(not panel.column_empty_cells.head.visible and not panel.column_empty_cells.body.visible,"Full columns do not have wasted extra squares")
	# Check actual mouse hit-testing and save index in the new last row.
	var accessory_last=panel.grid_cells.filter(func(cell):return cell.destination=="accessories" and cell.slot_index==13)[0]
	await drag("lantern",accessory_last)
	check(gear.item_at("accessories",13)=="lantern","Last accessory square accepts a real drag")
	var backpack_last=panel.grid_cells.filter(func(cell):return cell.destination=="backpack" and cell.slot_index==47)[0]
	await drag("lantern",backpack_last)
	check(gear.item_at("backpack",47)=="lantern","Last backpack square accepts a real drag")
	var first_accessory=panel.grid_cells.filter(func(cell):return cell.destination=="accessories" and cell.slot_index==0)[0]
	await drag("lantern",first_accessory)
	check(gear.item_at("accessories",0)=="lantern","Lantern can return to the first accessory square")
	# Preserve the old scrollable backpack behaviour; remove the now-vacant
	# trailing test gap so subsequent audits are of the baseline layout.
	while not gear.backpack.is_empty() and gear.backpack[-1]=="":
		gear.backpack.pop_back()
	gear.changed.emit()
	await frames()
	await capture("expanded")
	# Drop onto the last square of a full column: this should replace only
	# the appropriate category, not whichever slot was used as the target.
	await drag("nasal",visible_cells("head")[-1])
	check(ids("head")==["nasal","coif","cap"] and gear.owns("helmet"),"Same category replaces the correct layer")
	await drag("plain_surcoat",visible_cells("body")[0])
	check(ids("body")==["cape","plain_surcoat","chestplate","mail","gambeson","tunic"] and gear.owns("surcoat"),"Body replacement targets canonical slot regardless of square")
	var body_before:Dictionary=gear.body.duplicate()
	await drag("buckler",visible_cells("body")[1])
	check(gear.body==body_before and gear.owns("buckler"),"Incompatible equipment drop leaves every layer unchanged")
	# Exclusive items atomically stow every conflicting layer instead of
	# forcing eight manual inventory moves. Test drops onto occupied targets.
	await drag("mitre",visible_cells("head")[0])
	await drag("bishop_vestments",visible_cells("body")[0])
	for id in ["cap","coif","nasal","tunic","gambeson","mail","chestplate","plain_surcoat"]:
		check(gear.location(id)=="backpack" and source_cell(id)!=null,"Exclusive item stows and retains conflicting "+id)
	layout_audit(["mitre"],["cape","bishop_vestments"],"Exclusive")
	check(not panel.column_empty_cells.head.visible and not panel.column_empty_cells.body.visible,"Exclusive vestments retain the non-armoring cape and no further squares")
	var exclusive_before:Dictionary=gear.body.duplicate()
	await drag("coif",visible_cells("head")[0])
	await drag("chestplate",visible_cells("body")[0])
	check(gear.body==exclusive_before,"Exclusive columns refuse incompatible layers")
	await capture("exclusive")
	# The wearer can return to one vacant square in each column by normal drag.
	for id in ["mitre","bishop_vestments","cape"]:
		var empty=panel.grid_cells.filter(func(cell):return cell.destination=="backpack" and cell.item_id=="")[0]
		await drag(id,empty)
	layout_audit([""],[""],"Unequipped")
	print("Equipment columns checks ",checks,"; failures ",failures)
	quit(failures)
