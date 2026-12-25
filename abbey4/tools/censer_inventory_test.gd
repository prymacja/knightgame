extends SceneTree
# Actual Equipment interactions and checkpointed, physical fuel records.
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var eq
var demo
var out:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func check_model()->void:
	var g:=Gear.new()
	g.add_to_backpack("censer")
	check(not g.censer_lit() and not g.censer_active() and g.censer_fuel()=="" and g.censer_remaining()==0.,"New vessel is empty/off")
	check(not g.toggle_censer() and not g.load_censer("censer","ruby"),"Empty cannot ignite; unrelated gem rejected")
	for fuel:String in Gear.CENSER_FUELS:
		g.add_to_backpack(fuel,2)
		check(g.load_censer("censer",fuel) and g.material_count(fuel)==1 and g.censer_fuel()==fuel and g.censer_remaining()==1. and not g.censer_lit(),"Each registered fragrant fuel loads exactly one item: "+fuel)
	check(g.toggle_censer() and g.censer_lit() and not g.censer_active() and not g.burn_censer(.2),"Stowed lit charge is preserved")
	check(g.move("censer","right_arm") and g.censer_active() and g.burn_censer(.25) and is_equal_approx(g.censer_remaining(),.75),"Held lit censer burns one quarter day")
	check(not g.burn_censer(.2,false,"right_arm") and is_equal_approx(g.censer_remaining(),.75),"Temporarily concealed throwing hand pauses burning")
	check(g.toggle_censer() and not g.burn_censer(.2) and is_equal_approx(g.censer_remaining(),.75),"Off pauses consumption")
	check(g.toggle_censer() and g.load_censer("censer","amber") and g.censer_lit() and g.censer_fuel()=="amber" and g.material_count("amber")==0 and g.material_count("tree_fungus")==1,"Replacing consumes new fuel, discards old charge and retains active switch")
	check(g.burn_censer(.999) and g.censer_lit() and g.burn_censer(.001) and not g.censer_active() and g.censer_fuel()=="","One full day exhausts and extinguishes")
	check(g.load_censer("censer","incense") and g.toggle_censer() and g.burn_censer(.4),"Prepare distinct partially burnt canonical vessel")
	check(g.add_gear_copy("censer",1),"Grant physical spare")
	var spare:String=g.gear_reserves.keys()[0]
	check(g.load_censer(spare,"sage") and not g.censer_lit(spare) and g.censer_fuel()=="incense","Spare loads independent fuel")
	check(g.quick_equip(spare) and g.censer_fuel()=="sage" and not g.censer_lit() and g.censer_fuel(spare)=="incense" and is_equal_approx(g.censer_remaining(spare),.6) and g.censer_lit(spare),"Quick equip exchanges exact physical charge")
	var saved:=Store.export_inventory(g)
	var r:=Gear.new();Store.restore_inventory(r,saved)
	check(r.censer_charges==g.censer_charges and r.gear_reserves==g.gear_reserves,"Saved canonical and spare charge roundtrip")
	var drop:=r.take_for_ground("censer",r.location("censer"),-1)
	check(drop.censer_charge.fuel=="sage" and r.censer_fuel()=="incense" and r.censer_lit() and is_equal_approx(r.censer_remaining(),.6),"Dropping canonical promotes spare with intact loaded state")
	check(r.add_gear_copy("censer",1,1.,true,drop.censer_charge) and r.censer_fuel(r.gear_reserves.keys()[0])=="sage","Recovered item preserves fuel and switch")
	var before:=r.material_count("incense")
	check(r.empty_censer("censer") and r.censer_fuel()=="" and not r.censer_lit() and r.material_count("incense")==before,"Empty destroys charge, never refunds fuel")
	saved.erase("censer_charges");Store.restore_inventory(r,saved)
	check(r.censer_charges.is_empty(),"Legacy save defaults all vessels empty/off")
	saved.censer_charges={"censer":{"fuel":"ruby","remaining":.2,"enabled":true},spare:{"fuel":"sage","remaining":-1.,"enabled":true},"sword":{"fuel":"sage","remaining":1.,"enabled":true}}
	Store.restore_inventory(r,saved)
	check(r.censer_charges.is_empty(),"Malformed charges and non-censer IDs rejected")
func cell(id:String):
	for c in eq.body_cells.values()+eq.grid_cells:
		if c.item_id==id and c.is_visible_in_tree():return c
	return null
func point(id:String)->Vector2:
	var c=cell(id)
	return c.get_global_transform_with_canvas()*(c.size*.5) if c!=null else Vector2.INF
func motion(at:Vector2,down:=false)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at;e.global_position=at;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e,true)
func button(at:Vector2,down:bool,which:=MOUSE_BUTTON_LEFT,ctrl:=false,double:=false)->void:
	var e:=InputEventMouseButton.new()
	e.position=at;e.global_position=at;e.button_index=which;e.pressed=down;e.ctrl_pressed=ctrl;e.double_click=double
	root.push_input(e,true)
func click(id:String,which:=MOUSE_BUTTON_RIGHT,ctrl:=false,double:=false)->void:
	var at:=point(id)
	if not at.is_finite():return
	motion(at);button(at,true,which,ctrl,double);button(at,false,which,ctrl,double)
func drag(fuel:String,id:String)->bool:
	var source:=point(fuel);var target:=point(id)
	if not source.is_finite() or not target.is_finite():return false
	motion(source);button(source,true);motion(target,true)
	var dragging:=is_instance_valid(eq.preview)
	button(target,false)
	return dragging
func key(code:int)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=down;root.push_input(e,true)
func wait_action()->void:
	await create_timer(eq.RIGHT_ACTION_WINDOW+.08,true).timeout
	await frames()
func capture(name:String)->void:
	if out.is_empty():return
	await frames();await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func run()->void:
	check_model()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory="user://censer-inventory-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	var g=demo.inventory
	g.add_to_backpack("censer")
	g.add_to_backpack("incense",2)
	g.add_to_backpack("amber")
	g.add_to_backpack("sage")
	g.add_to_backpack("ruby")
	g.changed.emit()
	eq=flow.equipment
	key(KEY_E);await frames()
	check(eq.visible and not eq.view_only,"Actual E opens editable EQ")
	check(drag("incense","censer"),"Actual drag one incense onto backpack censer")
	await frames()
	check(g.censer_fuel()=="incense" and g.material_count("incense")==1 and not g.censer_lit() and cell("censer").details.contains("Loaded  Incense"),"Loaded fuel and off status appear in tooltip")
	click("censer");await wait_action()
	check(g.censer_lit() and g.location("censer")=="backpack","Right click toggles without equipping")
	click("censer",MOUSE_BUTTON_RIGHT,true);await frames()
	check(g.censer_active() and g.censer_lit(),"Ctrl-right equips lit item without toggling")
	click("censer");await frames();click("censer",MOUSE_BUTTON_RIGHT,false,true);await wait_action()
	check(g.location("censer")=="backpack" and g.censer_lit(),"Double right stows without toggling")
	click("censer",MOUSE_BUTTON_RIGHT,true);await frames()
	check(g.censer_active() and drag("amber","censer"),"Actual fuel drop onto equipped censer")
	await frames()
	check(g.censer_fuel()=="amber" and g.material_count("amber")==0 and g.censer_lit() and cell("censer").details.contains("Loaded  Amber"),"Same-count fuel replacement invalidates tooltip state and keeps switch")
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		out=OS.get_temp_dir().path_join("knight-censer-inventory")
		DirAccess.make_dir_recursive_absolute(out)
		motion(point("censer"));await create_timer(.2,true).timeout;await capture("loaded-censer")
	check(drag("ruby","censer"),"Ineligible drop enters normal drag path")
	await frames()
	check(g.material_count("ruby")==1 and g.censer_fuel()=="amber","Ineligible drop cannot destroy or replace charge")
	click("censer",MOUSE_BUTTON_LEFT,true);await frames()
	check(g.censer_fuel()=="" and not g.censer_lit() and g.material_count("amber")==0,"Ctrl-left empties without restoring material")
	check(drag("sage","censer"),"Third actual ingredient accepted")
	await frames();click("censer");await wait_action()
	check(g.censer_fuel()=="sage" and g.censer_lit(),"Loaded third ingredient ignites")
	check(demo.run.inventory.censer_charges.censer==g.censer_charges.censer,"Each EQ fuel mutation immediately checkpointed")
	var previous:=Store.export_inventory(g)
	# Bad store path makes a real checkpoint fail; no ingredient lost.
	var directory:String=demo.store.directory
	demo.store.directory="user://censer-forbidden/invalid"
	DirAccess.make_dir_recursive_absolute(demo.store.directory.get_base_dir())
	var file:=FileAccess.open(demo.store.directory,FileAccess.WRITE)
	if file!=null:file.store_string("block");file.close()
	check(not demo.change_censer("empty","censer") and Store.export_inventory(g)==previous,"Failed checkpoint rolls back fuel and bag")
	demo.store.directory=directory
	# Recover a real loaded vessel from a dungeon ground marker.
	key(KEY_E);await frames()
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(not demo.loading_floor and demo._in_floor(),"Actual dungeon loads for loose-item persistence")
	if demo._in_floor():
		demo.stage.set_process(false);demo.stage.set_physics_process(false)
		demo.stage.resume_game()
		demo.pause_stage()
		var loaded:Dictionary=g.censer_charges.censer.duplicate()
		check(demo.drop_inventory_item("censer",g.location("censer"),-1) and not g.owns("censer"),"Actual drop removes loaded vessel and its inventory charge")
		var marker:Dictionary={}
		for record:Dictionary in demo.stage.loot_marker_records():
			if demo.cache_rewards(record).has("censer"):marker=record;break
		check(not marker.is_empty() and demo.stage.floor_state.player_drops[marker.id].items.censer[0].censer_charge==loaded,"Loose loot marker stores the physical charge")
		if not marker.is_empty():
			check("censer" in demo._take_cache(marker,["censer"]) and g.censer_charges.censer==loaded and g.censer_lit(),"Recovering actual loose vessel restores exact charge, fuel and switch")
	print("Censer inventory audit: ",checks," checks, failures ",failures)
	quit(failures)
