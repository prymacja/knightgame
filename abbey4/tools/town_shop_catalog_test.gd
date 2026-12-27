extends SceneTree
# Actual settlement landmark entry, purchase buttons, stock, inventory and
# durable run records from the same existing expedition at every merchant.
const Shops=preload("res://expedition/town_shop_catalog.gd")
const Gear=preload("res://equipment_data.gd")
const Travel=preload("res://travel_view.gd")
var checks:=0
var failures:=0
var demo
var graphical:=false

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func frames()->void:
	for i in 3:await process_frame
	if graphical:await RenderingServer.frame_post_draw

func tap(code:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.pressed=true
	root.push_input(event)
	event=event.duplicate();event.pressed=false;root.push_input(event)

func click(button:Button)->void:
	var p:=button.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=p;motion.global_position=p
	root.push_input(motion,true)
	for held in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT;event.position=p;event.global_position=p;event.pressed=held
		root.push_input(event,true)

func capture(name:String)->void:
	if graphical:root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("town-shop-"+name+".png"))

func enter(id:String)->void:
	var town:Node=demo.stage
	var approach:=Travel.service_position(id)
	town.player=approach
	town._update_camera()
	await frames()
	tap(KEY_SPACE)
	await frames()
	check(demo.stage==town and demo.suspended and demo.surface_service==Shops.service_for(id) and not is_instance_valid(town.prompt_layer),"Direct real marker entry: "+id)

func buy(id:String)->void:
	var button:Button=demo.armorer_buttons.get(id)
	check(is_instance_valid(button) and not button.disabled and button.text=="%d gold"%Shops.price(id),"Actual stock and plain price: "+id)
	if not is_instance_valid(button):return
	var old_gold:int=demo.inventory.gold
	var old_count:int=demo._stock_count(id)
	var scroll:ScrollContainer=button.get_parent().get_parent().get_parent()
	scroll.ensure_control_visible(button)
	await frames()
	click(button)
	await frames()
	var owned:bool=demo._stock_count(id)==old_count+1 if Gear.stackable(id) else demo.inventory.owns(id)
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(owned and demo.inventory.gold==old_gold-Shops.price(id) and saved.inventory.gold==demo.inventory.gold and demo.armorer_buttons[id]==button,"Real paid purchase persisted in place: "+id)

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var all:Dictionary={}
	for id in Shops.MERCHANTS:
		var stock:=Shops.stock(id)
		check(not stock.is_empty() and stock.all(func(item):return Shops.category(item)==id and Shops.price(item)>0),"Nonempty exclusive priced category: "+id)
		for item in stock:all[item]=int(all.get(item,0))+1
	var registered:=Gear.registered_ids().filter(func(id):return id not in Shops.DUNGEON_ONLY)
	check(all.size()==registered.size() and registered.all(func(id):return all.get(id,0)==1),"Every tradeable registered item appears in exactly one town stock")
	check(not all.has("gold") and Gear.RETIRED.all(func(id):return not all.has(id)) and Shops.DUNGEON_ONLY==["key"] and Gear.spawnable_id("key") and not all.has("key") and Shops.category("key")=="" and Shops.price("key")==0,"Gold, locked and legacy IDs and dungeon-earned keys never become merchant stock")
	check(Shops.stock("supplies",true)==["food","torch","fuel"] and Shops.stock("apothecary",true).is_empty() and not "potion" in Shops.stock("supplies"),"Villages retain travel essentials; town potion belongs only to Apothecary")
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	demo=current_scene.active
	demo.store.directory="user://town-shop-catalog-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.set_process(false)
	demo.inventory.gold=10000
	var cases={"shop":["reinforced_helm","bascinet","plumed_bascinet"],"supplies":["food","raw_meat"],"weaponsmith":["mace"],"tailor":["fine_tunic"],"saddler":["horse_armor"],"jeweler":["ring_gold_ruby","diamond"],"apothecary":["potion","bandage"],"chandler":["lantern","fuel","torch"],"general_goods":["ceramic_bowl","crozier"]}
	for id:String in Shops.MERCHANTS:
		await enter(id)
		var stage_before:Node=demo.stage
		var approach:Vector2=demo.stage.player
		check(demo.armorer_buttons.size()==Shops.stock(id).size() and demo.equipment_allowed(),"Correct actual merchant rows and Equipment access: "+id)
		for item:String in cases[id]:await buy(item)
		if id=="weaponsmith":
			demo.inventory.set_condition("mace",.25)
			demo._refresh_armorer_stock()
			var button:Button=demo.armorer_buttons.mace
			var cost:int=demo.inventory.repair_price("mace")
			var wallet:int=demo.inventory.gold
			check(button.text=="Repair   |   %d gold"%cost and not button.disabled,"Weaponsmith retains actual repair option for mace")
			button.pressed.emit()
			check(demo.inventory.condition_of("mace")==1. and demo.inventory.gold==wallet-cost,"Weapon repair performs same saved condition transaction")
		if id=="tailor":
			var button:Button=demo.armorer_buttons.fine_tunic
			var wallet:int=demo.inventory.gold
			button.pressed.emit()
			check(button.disabled and demo.inventory.gold==wallet and demo.inventory.owns("fine_tunic"),"Owned unique garment cannot be charged again")
		if id=="chandler":
			demo.inventory.materials.honeycomb=Gear.MAX_STACK
			demo.inventory.sync_materials()
			demo._refresh_armorer_stock()
			var wallet:int=demo.inventory.gold
			demo.armorer_buttons.honeycomb.pressed.emit()
			check(demo.armorer_buttons.honeycomb.disabled and demo.inventory.material_count("honeycomb")==Gear.MAX_STACK and wallet==demo.inventory.gold,"Capped material is dimmed and purchase rejects without debit")
			demo.inventory.materials.erase("honeycomb")
			demo.inventory.sync_materials()
			demo.resume_stage()
			check(not demo.armorer_buttons.honeycomb.disabled and demo.suspended,"Equipment return refreshes stock without leaving shop")
		if id=="apothecary":
			# A failed save must restore the physical stack and run counters.
			var path:String=demo.store.directory
			var bad:=path+"-bad-file"
			var file:=FileAccess.open(bad,FileAccess.WRITE)
			file.store_string("not a directory");file.close()
			demo.store.directory=bad
			var wallet:int=demo.inventory.gold
			var count:int=demo.run.potion
			demo.armorer_buttons.potion.pressed.emit()
			demo.store.directory=path
			check(demo.run.potion==count and demo.inventory.gold==wallet and demo.store.load_slot(demo.run.slot).potion==count,"Failed provision save rolls both run quantity and Gold back")
		if id=="jeweler":
			var long:Button=demo.armorer_buttons.get("pendant_gold_sarcophagus")
			var scroll:ScrollContainer=long.get_parent().get_parent().get_parent()
			scroll.ensure_control_visible(long)
			await frames()
			check(long.get_global_rect().end.x<=scroll.get_global_rect().end.x and scroll.get_v_scroll_bar().max_value>0.,"Long jewelry name and price fit scrollable shop pane")
			capture("jeweler")
		else:capture(id)
		demo._leave_supplies()
		check(demo.stage==stage_before and demo.stage.player==approach and not demo.suspended,"Back returns to exact same town and approach: "+id)
	for id:String in Shops.STUBS:
		await enter(id)
		var wallet:int=demo.inventory.gold
		var buttons:Array=demo.dialog.find_children("*","Button",true,false)
		var expected:Array=["Hospital","Orphanage","Back"] if id=="hospital" else ["Back"]
		check(buttons.map(func(b):return b.text)==expected and demo.content.get_child(0).text==Shops.LABELS[id] and demo.armorer_buttons.is_empty() and not demo.equipment_allowed(),"Institution exposes only its placeholder routes: "+id)
		capture(id)
		buttons[-1].pressed.emit()
		check(not demo.suspended and demo.inventory.gold==wallet,"Leave institution without gameplay side effects: "+id)
	demo.teleport("jeweler")
	await frames()
	check(demo.surface_service=="jeweler" and demo.stage.player==Travel.service_position("jeweler"),"Admin Navigation routes to actual distant town shop")
	demo.teleport("hospital")
	await frames()
	check(demo.surface_service=="hospital" and demo.stage.player==Travel.service_position("hospital") and demo.content.get_child(0).text=="Cloister","Legacy hospital destination routes to the actual Cloister marker and title")
	demo._leave_supplies()
	demo.run.location="shop"
	demo._restore_location()
	await frames()
	check(demo.run.location=="town" and demo.surface_service=="armorer" and demo.stage.player==Travel.service_position("shop"),"Legacy standalone shop save normalizes to current in-town modal")
	print("Town shop catalogue audit: ",checks," checks, failures ",failures)
	quit(failures)
