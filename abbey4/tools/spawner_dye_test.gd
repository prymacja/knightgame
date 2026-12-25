extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Art=preload("res://item_icons.gd")
var checks:=0
var failures:=0
var tuning
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func click(c:Control,which:=MOUSE_BUTTON_LEFT,ctrl:=false)->void:
	var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
	var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=which;e.pressed=down;e.ctrl_pressed=ctrl;root.push_input(e,true)
func visible_cell(id:String)->Button:
	var c:Button=tuning.spawn_cells[id]
	c.get_parent().get_parent().ensure_control_visible(c)
	await frames()
	return c
func audit_model()->void:
	var g:=Gear.new()
	var a:=Art.new();a.configure({})
	for id:String in Gear.Dyes.FIELDS:
		var choices:=Gear.Dyes.choices(id)
		var first:Dictionary=choices[0];var last:Dictionary=choices[-1]
		var first_image:=a.icon_variant(id,first.value).get_image();var last_image:=a.icon_variant(id,last.value).get_image()
		check(first_image.get_size()==Vector2i(32,32) and first_image.get_data()!=last_image.get_data(),id+" native dyes differ")
		check(g.add_gear_copy(id,1,1.,true,{},first.value) and g.item_color(id)==first.value,id+" explicit stored dye")
		if g.location(id)=="backpack":check(g.quick_equip(id) and g.item_color(id)==first.value,id+" worn dye matches selected item")
		check(g.add_gear_copy(id,1,1.,true,{},last.value),id+" second physical item")
		var spare:String=""
		for alias:String in g.gear_reserves:
			if Gear.catalog_id(alias)==id:spare=alias;break
		check(not spare.is_empty() and g.item_color(id)==first.value and g.item_color(spare)==last.value,id+" spare does not overwrite existing pigment")
		check(g.quick_equip(spare) and g.item_color(id)==last.value and g.item_color(spare)==first.value,id+" equipping spare swaps exact pigment identity")
		var snapshot:=Store.export_inventory(g)
		var r:=Gear.new();Store.restore_inventory(r,snapshot)
		check(r.item_color(id)==last.value and r.item_color(spare)==first.value,id+" save roundtrip")
		var drop:=r.take_for_ground(spare,"backpack",r.backpack.find(spare))
		check(drop.get("dye")==first.value and r.add_gear_copy(id,1,1.,true,{},drop.dye),id+" ground transfer carries own dye")
		g=Gear.new()
	var c:=Gear.new()
	var blue:=Color("445667");var red:=Color("7a3731")
	c.add_gear_copy("cloak_down",1,1.,true,{},blue);c.quick_equip("cloak_down")
	c.add_gear_copy("cloak_down",1,1.,true,{},red)
	check(c.toggle_cloak("cloak_down") and c.item_color("cloak_up")==blue and c.item_color("cloak_down")==red,"Cloak toggles and promotes stored copy without mixing colors")
	check(c.save_loadout(0) and c.toggle_cloak("cloak_up") and c.apply_loadout(0) and c.item_color("cloak_up")==blue,"Cloak preset preserves original pigment")
	check(not c.item_tooltip("sword").contains("Price") and not c.item_tooltip("sword").contains("Sharpness") and not c.item_tooltip("sword").contains("Damage") and not c.item_tooltip("sword").contains("Either hand"),"Sword hover removes price, damage, sharpness and redundant hand slot")
	check(Gear.item_info("horse_caparison").label=="Caparison" and Gear.item_info("horse_armor").label=="Barding" and Gear.ITEMS.horse_armor.price==45,"Only visible horse gear labels change")
func run()->void:
	audit_model()
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://spawner-dye-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	var g=demo.inventory
	var original:Variant=g.item_color("tunic")
	tuning=flow.tuning
	demo.pause_stage();demo._open_settings(true);tuning.open_item_spawner();await frames()
	var tunic:Button=await visible_cell("tunic")
	var before:int=g.gear_copy_count("tunic")
	click(tunic,MOUSE_BUTTON_RIGHT);await frames()
	check(tuning.spawn_dye_panel.visible and tuning.spawn_dye_id=="tunic" and tuning.spawn_dye_grid.get_child_count()==8 and g.gear_copy_count("tunic")==before,"Right-click opens palette, not grant")
	var old_preview:PackedByteArray=tuning.spawn_dye_preview.texture.get_image().get_data()
	click(tuning.spawn_dye_grid.get_child(6));await frames()
	check(tuning.spawn_dye_panel.size.y<300 and tuning.spawn_dye_panel.position.x>=tuning.panel.get_global_rect().end.x,"Compact side box occupies free space beside main spawner")
	check(tuning.spawn_dye_value==Color("445667") and tuning.spawn_dye_preview.texture.get_image().get_data()!=old_preview,"Select Blue changes live native preview")
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		var out:=OS.get_temp_dir().path_join("knight-spawner-dye")
		DirAccess.make_dir_recursive_absolute(out)
		await frames();await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("spawner.png"))
	click(tuning.spawn_dye_add);await frames()
	var alias:String=""
	for id:String in g.gear_reserves:
		if Gear.catalog_id(id)=="tunic":alias=id
	check(not tuning.spawn_dye_panel.visible and g.gear_copy_count("tunic")==before+1 and g.item_color("tunic")==original and g.item_color(alias)==Color("445667"),"Add closes and grants one distinct Blue tunic without altering equipped cloth")
	click(tunic,MOUSE_BUTTON_RIGHT);await frames()
	var gold:Button=await visible_cell("gold")
	var old_gold:int=g.gold
	click(gold);await frames()
	check(not tuning.spawn_dye_panel.visible and g.gold==old_gold+1,"Click another item closes popup and grants normally")
	click(gold,MOUSE_BUTTON_RIGHT);await frames()
	check(not tuning.spawn_dye_panel.visible and g.gold==old_gold+1,"Non-dyeable item right-click never grants")
	check(g.quick_equip(alias) and g.item_color("tunic")==Color("445667") and g.appearance.cloth==Color("445667") and g.item_color(alias)==original,"Equip selected spare transfers actual game appearance")
	check(demo.checkpoint() and demo.run.inventory.item_colors.tunic==Color("445667"),"Saved physical dye survives real checkpoint")
	tuning.hide()
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(not demo.loading_floor and demo._in_floor(),"Actual dungeon loads for dyed drop")
	if demo._in_floor():
		demo.stage.set_process(false);demo.stage.set_physics_process(false);demo.stage.resume_game();demo.pause_stage()
		check(demo.drop_inventory_item("tunic","under",-1) and not g.item_colors.has("reserve:tunic:1") and g.item_color("tunic")==original,"Dropping equipped Blue tunic promotes original physical spare, preserving its natural dye")
		var marker:Dictionary={}
		for record:Dictionary in demo.stage.loot_marker_records():
			if demo.cache_rewards(record).has("tunic"):marker=record;break
		check(not marker.is_empty() and demo.stage.floor_state.player_drops[marker.id].items.tunic[0].dye==Color("445667"),"Actual loose loot stores selected Blue pigment")
		if not marker.is_empty():
			check("tunic" in demo._take_cache(marker,["tunic"]) and g.item_color("reserve:tunic:1")==Color("445667") and g.item_color("tunic")==original,"Recovery restores exact dye to new physical reserve without overwriting original")
	print("Spawner dye audit: ",checks," checks, failures ",failures)
	quit(failures)
