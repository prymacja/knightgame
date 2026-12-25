extends SceneTree

# Actual E menu input: run provisions consume only on double-click or the
# visible knight figure, and right-click toggles the one physical cowl.
var checks:=0
var failures:=0
var eq
var out_dir:=""

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func frames()->void:
	await process_frame
	await process_frame

func cell_for(id:String):
	for cell in eq.grid_cells+eq.body_cells.values():
		if cell.item_id==id and cell.is_visible_in_tree(): return cell
	return null

func point(control:Control)->Vector2:
	return control.get_global_transform_with_canvas()*(control.size*.5)

func key(code:int)->void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event,true)

func move(at:Vector2,held:=false)->void:
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event,true)

func mouse(at:Vector2,button:int,down:bool,double:=false)->void:
	var event:=InputEventMouseButton.new()
	event.position=at
	event.global_position=at
	event.button_index=button
	event.pressed=down
	event.double_click=double
	root.push_input(event,true)

func click(at:Vector2,button:=MOUSE_BUTTON_LEFT,double:=false)->void:
	move(at)
	mouse(at,button,true,double)
	mouse(at,button,false)

func double_click(cell:Control)->void:
	var at:=point(cell)
	click(at)
	click(at,MOUSE_BUTTON_LEFT,true)

func drag(cell:Control,at:Vector2)->void:
	var from:=point(cell)
	move(from)
	mouse(from,MOUSE_BUTTON_LEFT,true)
	move(at,true)
	check(is_instance_valid(eq.preview),"Real mouse gesture starts drag preview")
	mouse(at,MOUSE_BUTTON_LEFT,false)

func figure_point()->Vector2:
	var box:Rect2=eq.figure.get_global_rect()
	var middle:=box.get_center()
	if eq._figure_hit(middle): return middle
	for y in range(int(box.position.y),int(box.end.y),3):
		for x in range(int(box.position.x),int(box.end.x),3):
			if eq._figure_hit(Vector2(x,y)): return Vector2(x,y)
	return Vector2.INF

func capture(name:String)->void:
	if out_dir.is_empty() or DisplayServer.get_name()=="headless": return
	var cursor=root.get_node("GamePointer")
	cursor.set_process(false)
	cursor.mouse_inside=true
	move(Vector2(1110,49))
	cursor.pointer_position=Vector2(1110,49)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name+".png"))
	cursor.set_process(true)

func run()->void:
	if "--preview" in OS.get_cmdline_user_args():
		out_dir=OS.get_environment("TEMP").path_join("knightgame-equipment-gestures")
		DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.tuning.values.godmode=false
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://equipment-gestures-regression"
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.run.food=3
	demo.run.potion=3
	demo.run.fuel=2
	demo.inventory.add_to_backpack("hood_up")
	demo.inventory.add_to_backpack("lantern")
	demo.inventory.set_condition("lantern",.2,false)
	demo._enter_floor(0,"camp")
	await frames()
	check(demo._in_floor(),"Real expedition floor ready")
	if not demo._in_floor():
		quit(failures)
		return
	demo.stage.hp=40.
	demo.stage.stamina=35.
	key(KEY_E)
	await frames()
	eq=flow.equipment
	check(eq.visible and demo.stage.paused and eq.supply_actions.has("ration") and eq.supply_actions.has("potion"),"Real E menu wires counted run actions")
	var forbidden:=false
	for button:Node in eq.window.find_children("*","Button",true,false):
		if button.text in ["Refill lantern","Drink potion"]: forbidden=true
	check(not forbidden,"No obsolete drink/refill buttons")
	var food=cell_for("food")
	var pill=cell_for("potion")
	check(is_instance_valid(food) and food.quantity==3 and is_instance_valid(pill) and pill.quantity==3,"Both counted provisions displayed")
	if not is_instance_valid(food) or not is_instance_valid(pill):
		quit(failures)
		return
	click(point(food))
	await frames()
	check(demo.run.food==3,"Single click does not consume")
	var blank:=Vector2.INF
	# The fixed-pivot TextureRect extends beyond the window. Choose a real
	# transparent figure pixel inside EQ, not an actual ground-drop target.
	var frame:Rect2=eq.figure.get_global_rect().intersection(eq.window.get_global_rect().grow(-8.))
	for y in range(int(frame.position.y),int(frame.end.y),8):
		for x in range(int(frame.position.x),int(frame.end.x),8):
			var probe:=Vector2(x,y)
			if not eq._figure_hit(probe) and not is_instance_valid(eq._cell_at(probe)):
				blank=probe
				break
		if blank!=Vector2.INF:break
	check(blank!=Vector2.INF and eq._contains(eq.window,blank) and not eq._figure_hit(blank),"Transparent margin inside EQ is not a consume target")
	drag(cell_for("food"),blank)
	await frames()
	check(demo.run.food==3,"Drop on transparent part of figure widget preserves ration")
	double_click(cell_for("food"))
	await frames()
	check(demo.run.food==2 and is_equal_approx(demo.stage.stamina,60.) and cell_for("food").quantity==2,"Double-click uses exactly one ration and restores 25 stamina")
	var wearer:=figure_point()
	check(wearer!=Vector2.INF and eq._figure_hit(wearer),"Actual opaque wearer is accepted")
	drag(cell_for("food"),wearer)
	await frames()
	check(demo.run.food==1 and is_equal_approx(demo.stage.stamina,85.) and cell_for("food").quantity==1,"Figure drop consumes just one ration")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.food==1 and is_equal_approx(float(saved.stamina),85.),"Ration count and restored stamina checkpointed")
	double_click(cell_for("potion"))
	await frames()
	check(demo.run.potion==2 and is_equal_approx(demo.stage.hp,75.),"Double-click uses one potion and restores 35 HP")
	drag(cell_for("potion"),figure_point())
	await frames()
	check(demo.run.potion==1 and demo.stage.hp==100.,"Figure drop uses one potion and clamps HP")
	double_click(cell_for("potion"))
	await frames()
	check(demo.run.potion==1 and demo.stage.hp==100.,"Full health potion fails without consuming")
	saved=demo.store.load_slot(demo.run.slot)
	check(saved.potion==1 and saved.hp==100,"Potion count and health checkpointed")
	# One physical cowl, toggled anywhere in the inventory; both share icon.
	var inv=demo.inventory
	var index:int=inv.backpack.find("hood_up")
	var dye=inv.appearance.get("hood_color",inv.DEFAULT_HOOD_COLOR)
	var raised=cell_for("hood_up")
	var art=raised.icon
	click(point(raised),MOUSE_BUTTON_RIGHT)
	await create_timer(eq.RIGHT_ACTION_WINDOW+.05,true).timeout
	await frames()
	var folded=cell_for("hood_down")
	check(index>=0 and inv.backpack[index]=="hood_down" and inv.location("hood_up")=="" and folded.icon==art,"Backpack right-click preserves index, one cowl and identical icon")
	check(inv.appearance.get("hood_color",inv.DEFAULT_HOOD_COLOR)==dye,"Cowl dye unchanged")
	var helmet=eq.body_cells.head
	drag(folded,point(helmet))
	await frames()
	check(inv.body.hood=="hood_down" and inv.body.head=="nasal","Folded cowl routes into correct base while the original helmet stays")
	click(point(cell_for("hood_down")),MOUSE_BUTTON_RIGHT)
	await create_timer(eq.RIGHT_ACTION_WINDOW+.05,true).timeout
	await frames()
	check(inv.body.hood=="hood_up" and inv.location("hood_down")=="" and cell_for("hood_up").icon==art,"Worn right-click raises cowl without changing icon or slot")
	# For the final visual proof remove the covering helm through an actual
	# UI drag, leaving the raised/folded native cowl fully visible.
	var vacant=eq.grid_cells.filter(func(cell):return cell.destination=="backpack" and cell.item_id=="")[0]
	drag(cell_for("nasal"),point(vacant))
	await frames()
	check(inv.body.head=="" and inv.body.hood=="hood_up" and inv.location("nasal")=="backpack","Raised cowl remains as outer visible headwear after stowing helm")
	await capture("raised")
	click(point(cell_for("hood_up")),MOUSE_BUTTON_RIGHT)
	await create_timer(eq.RIGHT_ACTION_WINDOW+.05,true).timeout
	await frames()
	check(inv.body.hood=="hood_down" and demo.checkpoint(),"Worn cowl can fold again and checkpoint")
	saved=demo.store.load_slot(demo.run.slot)
	check(saved.inventory.body.hood=="hood_down" and not "hood_up" in saved.inventory.backpack,"Folded state retained without cloning")
	await capture("folded")
	# Read-only equipment cannot mutate counts or clothing via gestures.
	eq.open(inv,true,demo.supplies(),{"ration":demo.eat,"potion":demo.drink_potion,"refill":demo.refill_lantern,"counts":demo.supplies})
	await frames()
	double_click(cell_for("food"))
	click(point(cell_for("hood_down")),MOUSE_BUTTON_RIGHT)
	await frames()
	check(demo.run.food==1 and inv.body.hood=="hood_down","Locked equipment prevents provision use and cowl right-click")
	print("Equipment gesture checks ",checks,"; failures ",failures)
	quit(failures)
