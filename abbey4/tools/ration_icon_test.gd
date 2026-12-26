extends SceneTree

# Actual saved run: closed-loop provisioner purchase, shop EQ and Item
# Spawner all expose the same registered native ration, with no price or
# consumption rule changes. Provisioner stock itself is text-only by design.
const Art=preload("res://item_icons.gd")
const Travel=preload("res://travel_view.gd")
const Shops=preload("res://expedition/town_shop_catalog.gd")
var checks:=0
var failures:=0
var native:PackedByteArray
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize()->void:
	run.call_deferred()
func frames()->void:
	for i in 3:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func key(code:int)->void:
	for pressed in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code;event.pressed=pressed
		root.push_input(event)
func click(at:Vector2)->void:
	for held in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT;event.position=at;event.global_position=at;event.pressed=held
		root.push_input(event,true)
func preview(name:String)->void:
	if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("ration-icon-"+name+".png"))
func exact(texture:Texture2D)->bool:
	return texture!=null and texture.get_size()==Vector2(32,32) and texture.get_image().get_data()==native
func cell_for(flow):
	for cell in flow.equipment.grid_cells:
		if cell.item_id=="food":return cell
	return null
func run()->void:
	var art:=Art.new()
	native=art.icon("food").get_image().get_data()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://ration-icon-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	check(demo.stage is Travel and demo.run.food==1,"Fresh expedition retains one counted Rations item")
	key(KEY_E)
	await frames()
	var cell=cell_for(flow)
	check(flow.equipment.visible and cell!=null and exact(cell.icon) and cell.quantity==1 and cell.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Actual E Equipment uses exact native Rations icon")
	preview("equipment")
	key(KEY_E)
	await frames()
	demo.pause_stage();demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_item_spawner()
	await frames()
	var spawner:Button=tuning.spawn_cells.food
	var scroll:ScrollContainer=spawner.get_parent().get_parent()
	scroll.ensure_control_visible(spawner)
	await frames()
	check(spawner.is_visible_in_tree() and exact(spawner.icon) and spawner.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Real Item Spawner shares exact ration cell")
	preview("spawner")
	click(spawner.get_global_rect().get_center())
	await frames()
	check(demo.run.food==2 and demo.store.load_slot(demo.run.slot).food==2,"Spawner grants exactly one Ration and persists it")
	tuning.hide();demo.resume_stage()
	await frames()
	demo.stage.player=Travel.service_position("supplies")
	demo.stage._update_camera()
	await frames()
	key(KEY_SPACE)
	await frames()
	var button:Button=demo.armorer_buttons.get("food")
	check(demo.surface_service==Shops.service_for("supplies") and button!=null and button.text=="%d gold"%Shops.price("food"),"Actual Provisioner retains plain Rations price row")
	preview("provisioner")
	if button==null:quit(failures+1);return
	var wallet:int=demo.inventory.gold
	click(button.get_global_rect().get_center())
	await frames()
	check(demo.run.food==3 and demo.inventory.gold==wallet-Shops.price("food") and demo.store.load_slot(demo.run.slot).food==3,"Paid Ration purchase retains exact balance and stack count")
	key(KEY_E)
	await frames()
	cell=cell_for(flow)
	check(flow.equipment.visible and cell!=null and exact(cell.icon) and cell.quantity==3,"Actual shop Equipment renders the same art with counted quantity")
	preview("shop-equipment")
	key(KEY_E)
	await frames()
	check(demo.surface_service==Shops.service_for("supplies") and not flow.equipment.visible,"Closing Equipment returns to the intact shop")
	print("Ration icon live audit: ",checks," checks, ",failures," failures")
	quit(failures)
