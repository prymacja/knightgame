extends SceneTree
# Production UI CPU micro-profile, with fixed deterministic open paths and
# functional equivalence checks. Timings are descriptive, not CI thresholds.
const Gear=preload("res://equipment_data.gd")
const EquipmentView=preload("res://equipment.gd")
const Roster=preload("res://expedition/follower_roster.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,words:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",words)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func key(code:Key)->void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event,true)
func click(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=at
		event.global_position=at
		event.pressed=down
		root.push_input(event,true)
func timing(label:String,samples:Array)->void:
	var sorted:=samples.duplicate()
	sorted.sort()
	var total:=0.
	for value in sorted:total+=value
	print("PROFILE ",label,": n=",samples.size()," avg=",snappedf(total/samples.size()/1000.,.001)," ms p95=",snappedf(float(sorted[mini(sorted.size()-1,ceili(sorted.size()*.95)-1)])/1000.,.001)," ms max=",snappedf(float(sorted.back())/1000.,.001)," ms")
func measure(action:Callable,label:String,n:int)->void:
	var times:Array=[]
	for i in n:
		var start:=Time.get_ticks_usec()
		action.call()
		times.append(Time.get_ticks_usec()-start)
	timing(label,times)
func legacy_cell(panel,point:Vector2):
	# Deliberately keep the pre-optimization algorithm as a geometry oracle.
	for cell in panel.body_cells.values():
		if panel._contains(cell,point):return cell
	for cell in panel.column_empty_cells.values():
		if panel._contains(cell,point):return cell
	for cell in panel.grid_cells:
		var scroller:ScrollContainer=cell.get_parent().get_parent()
		if panel._contains(scroller,point) and panel._contains(cell,point):return cell
	return null
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("ui-performance-"+name+".png"))
func valid_details(panel,cell)->bool:
	var id:String=cell.item_id
	var count:int=panel.supply_stacks.get(id,0)
	var words:=""
	if Gear.MATERIALS.has(id):
		count=panel.inventory.material_count(id)
		words=panel.inventory.item_tooltip(id)
	elif count>0:words="%s ×%d"%[panel.inventory.item_label(id),count]
	elif not id.is_empty() and Gear.ITEMS.has(Gear.catalog_id(id)):words=panel.inventory.item_tooltip(id)
	if id=="torch":count=panel.inventory.torch_count()
	return cell.details==words and cell.quantity==count
func exercise_eq(flow,label:String)->void:
	var panel=flow.equipment
	var start:=Time.get_ticks_usec()
	key(KEY_E)
	timing(label+" first/reopen key (synchronous CPU)",[Time.get_ticks_usec()-start])
	await frames(4)
	check(panel.visible and panel.grid_cells.size()>=62,label+" real Equipment opened")
	var bag:ScrollContainer=panel.backpack_area.get_child(0)
	var points:Array[Vector2]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=739
	# Include cell interiors, gaps, blank/outside regions and clipped borders.
	for i in 200:
		points.append(Vector2(rng.randf_range(0.,1280.),rng.randf_range(0.,720.)))
	for cell in panel.grid_cells.slice(0,38):
		points.append(cell.get_global_rect().get_center())
	var same:=true
	var timings:Array=[]
	for point in points:
		start=Time.get_ticks_usec()
		var result=panel._cell_at(point)
		timings.append(Time.get_ticks_usec()-start)
		same=same and result==legacy_cell(panel,point)
	check(same,label+" cell lookup matches old hit geometry")
	timing(label+" hover hit lookup",timings)
	var cell_ids:Dictionary={}
	for cell in panel.grid_cells:cell_ids[str(cell.destination)+":"+str(cell.slot_index)]=cell.get_instance_id()
	var figure_hash:int=hash(panel.figure.texture.atlas.get_image().get_data())
	var warm:Array=[]
	for i in 6:
		panel.inventory.gold+=1
		start=Time.get_ticks_usec()
		panel._refresh()
		warm.append(Time.get_ticks_usec()-start)
		await frames()
	timing(label+" warm currency-only refresh CPU",warm)
	var reused:=0
	for cell in panel.grid_cells:
		if cell_ids.get(str(cell.destination)+":"+str(cell.slot_index))==cell.get_instance_id():reused+=1
	print("PROFILE ",label," retained cell instances ",reused," / ",panel.grid_cells.size())
	check(reused==panel.grid_cells.size(),label+" all real cells retained for currency-only refresh")
	check(hash(panel.figure.texture.atlas.get_image().get_data())==figure_hash,label+" gold changes leave paper doll pixels identical")
	var worn:String=panel.inventory.body.right_arm
	if not worn.is_empty() and Gear.CONDITION_KIND.has(worn):
		var condition:float=panel.inventory.condition_of(worn)
		panel.inventory.set_condition(worn,.37,false)
		panel._refresh()
		await frames()
		check((panel.body_cells.values()+panel.grid_cells).all(func(cell):return valid_details(panel,cell)),label+" retained cell hover technical text/count remains exact after wear change")
		panel.inventory.set_condition(worn,condition,false)
		panel._refresh()
		await frames()
	else:check(false,label+" worn weapon fixture available")
	bag=panel.backpack_area.get_child(0)
	bag.scroll_vertical=int(bag.get_v_scroll_bar().max_value)
	await frames(3)
	var far:=Vector2.ZERO
	for cell in panel.grid_cells:
		if cell.destination=="backpack" and bag.get_global_rect().has_point(cell.get_global_rect().get_center()):far=cell.get_global_rect().get_center()
	var scrolled_same:=panel._cell_at(far)==legacy_cell(panel,far)
	for i in 100:
		var point:=Vector2(rng.randf_range(bag.get_global_rect().position.x-5.,bag.get_global_rect().end.x+5.),rng.randf_range(bag.get_global_rect().position.y-5.,bag.get_global_rect().end.y+5.))
		scrolled_same=scrolled_same and panel._cell_at(point)==legacy_cell(panel,point)
	check(scrolled_same,label+" scrolled lookup matches original across lower/partial rows and gutters")
	var offset:=bag.scroll_vertical
	panel.inventory.gold+=1
	panel._refresh()
	await frames()
	check(panel.backpack_area.get_child(0).scroll_vertical==offset,label+" scrolling preserved on refresh")
	await capture(label)
	key(KEY_E)
	await frames()
	check(not panel.visible,label+" actual inventory closes")
func run()->void:
	var begin:=Time.get_ticks_usec()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	timing("launcher startup through first settled frames",[Time.get_ticks_usec()-begin])
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://ui-performance-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	await exercise_eq(flow,"ordinary")
	# Heavy but legitimate physical inventory, well below the 4096 limit.
	check(demo.inventory.add_gear_copy("mace",512,.75),"512 physical gear copies granted to disposable audit inventory")
	await exercise_eq(flow,"heavy")
	# Actual shop pages and candidate preview, with the same inventory.
	measure(demo._show_supplies,"Provisioner dialog CPU",5)
	check(demo.surface_service=="supplies","Actual Provisioner dialog")
	demo._leave_supplies()
	measure(demo._show_armorer,"Armorer dialog CPU",5)
	check(demo.surface_service=="armorer" and not demo.armorer_buttons.is_empty(),"Actual Armorer stock")
	await frames()
	demo.inventory.gold=10000
	measure(demo._refresh_armorer_stock,"Armorer in-place stock update CPU",5)
	var buy_id:=""
	for id in demo.armorer_buttons:
		if not demo.inventory.acquisition_owns(id):buy_id=id;break
	if not buy_id.is_empty():
		var buy:Button=demo.armorer_buttons[buy_id]
		var scroll:ScrollContainer=buy.get_parent().get_parent().get_parent()
		scroll.ensure_control_visible(buy)
		await frames()
		var cost:int=Gear.ITEMS[buy_id].price
		var wallet:int=demo.inventory.gold
		var offset:int=scroll.scroll_vertical
		var started:=Time.get_ticks_usec()
		click(buy.get_global_rect().get_center())
		timing("Armorer actual purchase CPU including checkpoint",[Time.get_ticks_usec()-started])
		await frames()
		check(demo.inventory.acquisition_owns(buy_id) and demo.inventory.gold==wallet-cost and demo.armorer_buttons[buy_id]==buy and buy.disabled and scroll.scroll_vertical==offset,"Real purchase updates same row and wallet, preserves scroll")
	else:check(false,"Armorer purchase fixture available")
	demo._leave_supplies()
	demo._show_tavern()
	var start:=Time.get_ticks_usec()
	demo._show_hire_menu()
	timing("hiring menu CPU",[Time.get_ticks_usec()-start])
	await frames()
	var preview=demo.dialog.find_child("HirePreview",true,false)
	if is_instance_valid(preview) and not demo.hire_offers.is_empty():
		var offer:Dictionary=demo.hire_offers[0]
		start=Time.get_ticks_usec()
		preview.show_offer(offer)
		timing("hire initial candidate hover",[Time.get_ticks_usec()-start])
		measure(func():preview.clear_offer();preview.show_offer(offer),"hire repeated same candidate hover",12)
		check(preview.visible and preview.portrait.texture!=null,"Actual hire portrait rendered")
	else:
		check(false,"Hire candidate available")
	demo.surface_service=""
	demo.resume_stage()
	demo.pause_stage()
	start=Time.get_ticks_usec()
	demo._open_settings(true)
	timing("pause Navigation CPU",[Time.get_ticks_usec()-start])
	var tuning=flow.tuning
	start=Time.get_ticks_usec()
	tuning.open_item_spawner()
	timing("item spawner open CPU",[Time.get_ticks_usec()-start])
	await frames()
	check(tuning.item_spawner_page.is_visible_in_tree(),"Actual spawner page")
	var ids:Array=Gear.spawn_ids()
	var all_ids:Array=Gear.ITEMS.keys()+Gear.PROVISION_INFO.keys()+Gear.MATERIALS.keys()+["gold","unknown-object","reserve:mace:2",""]
	check(all_ids.all(func(id):return Gear.spawnable_id(str(id))==(id in ids)),"Cached exact catalogue membership equals ordered spawner list for active and retired IDs")
	measure(tuning._update_spawn_cells,"item spawner availability refresh CPU",4)
	var cursor=root.get_node("GamePointer")
	var first:Button=tuning.spawn_grid.get_child(0)
	cursor.pointer_position=first.get_global_rect().get_center()
	measure(tuning._process.bind(0.),"item spawner visible hover CPU",150)
	await capture("spawner")
	tuning.open_navigation()
	start=Time.get_ticks_usec()
	tuning.open_studio()
	timing("Sprite Studio open CPU",[Time.get_ticks_usec()-start])
	await frames()
	var studio=tuning.studio
	check(is_instance_valid(studio) and studio.is_visible_in_tree(),"Actual Sprite Studio built")
	for body in ["male","female","elderly","drake"]:
		if body not in studio.entity_values:continue
		start=Time.get_ticks_usec()
		studio._set_body_type(body)
		timing("Studio "+body+" body switch CPU",[Time.get_ticks_usec()-start])
		await frames()
		measure(studio._process.bind(1./60.),"Studio "+body+" preview tick CPU",45)
	await capture("studio")
	tuning.close_studio()
	tuning.hide()
	demo.resume_stage()
	demo.teleport("world")
	await frames()
	# Measure the synchronous setup apart from authored dark/seat transition.
	start=Time.get_ticks_usec()
	demo._start_surface_camp()
	timing("field camp synchronous entry CPU",[Time.get_ticks_usec()-start])
	var camp=demo.surface_camp
	for i in 210:
		if is_instance_valid(camp) and not camp.transitioning:break
		await process_frame
	check(is_instance_valid(camp) and camp.menu.visible,"Actual field camp menu settled")
	if is_instance_valid(camp):
		measure(func():camp.render_native_frame(1.),"field camp cached scene render CPU",8)
		await capture("camp")
	print("UI performance audit: ",checks," checks; ",failures," failures")
	quit(failures)
