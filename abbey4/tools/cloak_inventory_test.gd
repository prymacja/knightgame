extends SceneTree
# Actual equipment pointer controls and mutually exclusive layer transitions.
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Art=preload("res://item_icons.gd")
var checks:=0
var failures:=0
var eq
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func check_model()->void:
	var g:=Gear.new()
	g.gold=99
	check(Gear.spawnable_id("cloak_down") and not Gear.spawnable_id("cloak_up") and "cloak_down" in Gear.SHOP_STOCK,"One canonical shop and spawner listing")
	check(g.buy("cloak_down") and not g.buy("cloak_down") and g.acquisition_owns("cloak_up"),"One physical cloak purchase, both states equivalent acquisition")
	g.add_to_backpack("cape");g.add_to_backpack("hood_up");g.add_to_backpack("coif")
	check(g.move("cape","cape") and g.move("hood_up","hood") and g.move("coif","coif_layer"),"Prepare cape, cowl, coif and helmet")
	check(g.quick_equip("cloak_down") and g.body.cape=="cloak_down" and g.location("cape")=="backpack" and g.location("hood_up")=="backpack" and g.body.head=="helmet" and g.body.coif_layer=="coif","Equipping cloak stows cape and cowl but not helmets/coif")
	check(g.toggle_cloak("cloak_down") and g.body.cape=="cloak_up" and g.body.head=="helmet" and g.body.coif_layer=="coif" and g.legal_loadout(),"Raising cloak retains armor under hood")
	check(g.save_loadout(2) and g.toggle_cloak("cloak_up") and g.body.cape=="cloak_down" and g.apply_loadout(2) and g.body.cape=="cloak_up" and not g.owns("cloak_down"),"Preset recognizes physical cloak across up/down state")
	g.add_to_backpack("mitre")
	check(g.quick_equip("mitre") and g.body.head=="mitre" and g.body.cape=="" and g.location("cloak_up")=="backpack","Equipping mitre stows raised cloak")
	check(g.quick_equip("cloak_up") and g.body.head.is_empty() and g.location("mitre")=="backpack","Equipping raised cloak stows mitre")
	check(g.toggle_cloak("cloak_up") and g.quick_equip("mitre") and g.body.cape=="cloak_down" and g.body.head=="mitre","Lowered cloak and bishop hat compatible")
	check(g.toggle_cloak("cloak_down") and g.body.head.is_empty() and g.location("mitre")=="backpack","Raising cloak stows mitre without item loss")
	check(g.quick_equip("hood_up") and g.body.hood=="hood_up" and g.location("cloak_up")=="backpack","New cowl stows cloak via reverse incompatibility")
	check(g.quick_equip("cloak_up") and g.body.hood.is_empty() and g.body.cape=="cloak_up","New cloak stows cowl via quick equip")
	g.appearance.cloak_color=Color("445667")
	var saved:=Store.export_inventory(g)
	var r:=Gear.new();Store.restore_inventory(r,saved)
	check(r.body==g.body and r.backpack==g.backpack and r.appearance.cloak_color==Color("445667"),"Save restores active hood and dye")
	r.body.head="mitre";r.body.hood="hood_up"
	r.normalize_wear_layers()
	check(r.body.head.is_empty() and r.body.hood.is_empty() and r.body.cape=="cloak_up" and r.owns("mitre") and r.owns("hood_up"),"Malformed conflicting saved layers are safely stowed")
	check(g.add_gear_copy("cloak_down"),"Grant additional folded physical cloak")
	check(g.toggle_cloak("cloak_down") and g.body.cape=="cloak_up" and g.gear_copy_count("cloak_up")==2 and not g.owns("cloak_down"),"Toggling stored folded cloak when raised one worn does not lower wearer")
	var spare:String=g.gear_reserves.keys()[0]
	check(g.toggle_cloak(spare) and g.body.cape=="cloak_up" and g.location("cloak_down")=="backpack" and g.gear_copy_count("cloak_up")==1,"Toggle spare separately, preserve physical count")
	check(g.toggle_cloak("cloak_up") and g.body.cape=="cloak_down" and g.gear_copy_count("cloak_down")==2,"Toggling worn cloak with equal target state preserves other physical copy")
	var copy:String=g.gear_reserves.keys()[0]
	check(g.quick_equip(copy) and g.body.cape=="cloak_down" and g.gear_copy_count("cloak_down")==2,"Quick-equip physically separate same-state copy")
	var art:=Art.new();art.configure({"cloak_color":Color("69503a")})
	var brown:=art.icon("cloak_down").get_image()
	art.configure({"cloak_color":Color("445667")})
	var blue:=art.icon("cloak_down").get_image()
	check(brown.get_size()==Vector2i(32,32) and brown.get_data()!=blue.get_data(),"Native 32-pixel dye dispatch updates EQ icon")
	check(art.icon("cloak_up").get_image().get_data()!=blue.get_data(),"Raised cloak icon is distinct")
func cell(id:String):
	for c in eq.body_cells.values()+eq.grid_cells:
		if c.item_id==id and c.is_visible_in_tree():return c
	return null
func click_control(c:Control,which:=MOUSE_BUTTON_RIGHT,ctrl:=false,double:=false,shift:=false)->void:
	var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
	var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=at;e.global_position=at;e.button_index=which;e.pressed=down;e.ctrl_pressed=ctrl;e.double_click=double;e.shift_pressed=shift
		root.push_input(e,true)
func click(id:String,ctrl:=false,double:=false,shift:=false)->void:
	var c=cell(id)
	if c!=null:click_control(c,MOUSE_BUTTON_RIGHT,ctrl,double,shift)
func key(code:int)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=down;root.push_input(e,true)
func wait_action()->void:
	await create_timer(eq.RIGHT_ACTION_WINDOW+.08,true).timeout
	await frames()
func run()->void:
	check_model()
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://cloak-inventory-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	var g=demo.inventory
	check(demo.spawn_item("cloak_down") and demo.spawn_item("cape") and demo.spawn_item("hood_up"),"Actual Item Spawner grants registered cloak and alternate garments")
	g.move("cape","cape");g.move("hood_up","hood")
	eq=flow.equipment
	key(KEY_E);await frames()
	check(eq.visible and not eq.view_only,"Actual E opens editable equipment")
	click("cloak_down",true);await frames()
	check(g.body.cape=="cloak_down" and g.body.hood.is_empty() and g.location("cape")=="backpack" and g.location("hood_up")=="backpack","Ctrl-right equips folded cloak and stows conflicting garments")
	click("cloak_down");await wait_action()
	check(g.body.cape=="cloak_up" and g.body.head=="nasal" and cell("cloak_up").details.contains("hood raised"),"Right-click raised hood retains armor and correct tooltip")
	click("cloak_up");await frames();click("cloak_up",false,true);await wait_action()
	check(g.body.cape.is_empty() and g.location("cloak_up")=="backpack","Rapid double right stows without lowering hood")
	click("cloak_up",true);await frames()
	check(g.body.cape=="cloak_up","Ctrl-right restores the raised cloak unchanged")
	click("cloak_up",false,false,true);await frames()
	check(eq.cape_palette.visible and eq.dye_target=="cloak" and eq.cape_palette.get_child(0).get_child_count()==8,"Shift right opens eight natural colors without toggling")
	if eq.cape_palette.visible:click_control(eq.cape_palette.get_child(0).get_child(6),MOUSE_BUTTON_LEFT);await frames()
	check(g.appearance.cloak_color==Color("445667") and g.body.cape=="cloak_up" and not eq.cape_palette.visible,"Select Blue cloak dye, preserving raised state")
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		var out:=OS.get_temp_dir().path_join("knight-cloak-inventory")
		DirAccess.make_dir_recursive_absolute(out)
		await frames();await RenderingServer.frame_post_draw
		var c=cell("cloak_up");var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
		var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
		await frames();await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("cloak-equipped.png"))
	# Real save error must restore the hood, any displaced hat and dye.
	var saved:=Store.export_inventory(g)
	var directory:String=demo.store.directory
	demo.store.directory="user://cloak-blocker-"+str(Time.get_ticks_usec())
	var file:=FileAccess.open(demo.store.directory,FileAccess.WRITE)
	if file!=null:file.store_string("block");file.close()
	check(not demo.change_cloak("toggle","cloak_up",Color.WHITE) and Store.export_inventory(g)==saved,"Failed checkpoint rolls back cloak state, slots and dye")
	demo.store.directory=directory
	key(KEY_E);await frames()
	check(demo.run.inventory.body.cape=="cloak_up" and demo.run.inventory.appearance.cloak_color==Color("445667"),"Closing actual EQ checkpoints raised state and dye")
	print("Cloak inventory audit: ",checks," checks, failures ",failures)
	quit(failures)
