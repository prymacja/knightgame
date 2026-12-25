extends SceneTree
# The two new equipment systems share a palette, physical inventory and
# numbered presets. Exercise the actual E menu without mocking either.
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var eq
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func tap(code:int,ctrl:=false)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=down;e.ctrl_pressed=ctrl;root.push_input(e,true)
func click(c:Control,which:=MOUSE_BUTTON_RIGHT,ctrl:=false,shift:=false)->void:
	var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
	var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=which;e.pressed=down;e.ctrl_pressed=ctrl;e.shift_pressed=shift;e.position=at;e.global_position=at;root.push_input(e,true)
func cell(id:String)->Control:
	for c:Control in eq.body_cells.values()+eq.horse_cells.values()+eq.grid_cells:
		if c.item_id==id and c.is_visible_in_tree():return c
	return null
func wait_action()->void:
	await create_timer(eq.RIGHT_ACTION_WINDOW+.08,true).timeout
	await frames()
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://combined-cloak-mount-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo.run.horse_owned=true
	demo.stage.set_horse_owned(true)
	var g=demo.inventory
	for id:String in ["cloak_down","horse_caparison","horse_armor","heraldic_caparison","cape"]:
		check(demo.spawn_item(id),"Actual spawner "+id)
	eq=flow.equipment
	tap(KEY_E);await frames()
	check(eq.visible and eq.horse_panel.visible,"Actual EQ exposes horse and player cells together")
	click(cell("cloak_down"),MOUSE_BUTTON_RIGHT,true);await frames()
	click(cell("horse_caparison"),MOUSE_BUTTON_RIGHT,true);await frames()
	click(cell("horse_armor"));await frames()
	check(g.body.cape=="cloak_down" and g.item_at("caparison")=="horse_caparison" and g.horse_armored(),"Both physical equipment layers active")
	click(cell("cloak_down"),MOUSE_BUTTON_RIGHT,false,true);await frames()
	check(eq.dye_target=="cloak" and eq.cape_palette.visible,"Cloak opens shared palette with cloak target")
	click(eq.cape_palette.get_child(0).get_child(4),MOUSE_BUTTON_LEFT);await frames()
	check(g.appearance.cloak_color==Color("7a3731") and not g.appearance.has("horse_caparison_color"),"Cloak selected red only")
	click(cell("horse_caparison"));await wait_action()
	check(eq.dye_target=="horse_caparison" and eq.cape_palette.visible,"Horse opens same palette with horse target")
	click(eq.cape_palette.get_child(0).get_child(6),MOUSE_BUTTON_LEFT);await frames()
	check(g.appearance.horse_caparison_color==Color("445667") and g.appearance.cloak_color==Color("7a3731"),"Horse selected blue without changing cloak")
	tap(KEY_0,true);await frames()
	check(g.loadouts.has(0),"Actual EQ capture both cloak and both horse gear")
	click(cell("cloak_down"));await wait_action()
	check(g.body.cape=="cloak_up" and g.item_at("caparison")=="horse_caparison" and g.horse_armored() and g.appearance.horse_caparison_color==Color("445667"),"Hood toggle preserves horse gear and its newly dyed color")
	click(cell("heraldic_caparison"));await frames()
	click(cell("horse_armor"));await frames()
	check(g.item_at("caparison")=="heraldic_caparison" and not g.horse_armored() and g.body.cape=="cloak_up","Horse swap leaves raised player cloak untouched")
	tap(KEY_1,true);await frames()
	check(g.loadouts.has(1) and g.apply_loadout(0) and g.body.cape=="cloak_down" and g.item_at("caparison")=="horse_caparison" and g.horse_armored() and not g.owns("cloak_up"),"Saved preset restores both layers atomically across alternate hood state")
	check(g.apply_loadout(1) and g.body.cape=="cloak_up" and g.item_at("caparison")=="heraldic_caparison" and not g.horse_armored(),"Second preset restores distinct horse and raised cloak")
	var saved:=Store.export_inventory(g)
	var r:=Gear.new();Store.restore_inventory(r,saved)
	check(Store.export_inventory(r)==saved,"Combined full snapshot roundtrip")
	var directory:String=demo.store.directory
	demo.store.directory="user://combined-block-"+str(Time.get_ticks_usec())
	var file:=FileAccess.open(demo.store.directory,FileAccess.WRITE)
	if file!=null:file.store_string("block");file.close()
	check(not demo.change_cloak("toggle","cloak_up",Color.WHITE) and Store.export_inventory(g)==saved,"Failed cloak checkpoint rolls back both gear layers and dye")
	demo.store.directory=directory
	print("Combined cloak/horse audit: ",checks," checks, failures ",failures)
	quit(failures)
