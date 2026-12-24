extends SceneTree
# Drive the actual EQ right-button gesture in all lantern placements and
# the saved expedition. Real shader uniforms and native pose relief must
# turn off together with oil consumption.
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Art=preload("res://item_icons.gd")
var checks:=0
var failures:=0
var eq
var out:=""
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func frames()->void:
	await process_frame
	await process_frame
func _initialize()->void:
	run.call_deferred()
func key(code:int)->void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event,true)
func cell_for():
	for cell in eq.grid_cells+eq.body_cells.values():
		if cell.item_id=="lantern" and cell.is_visible_in_tree(): return cell
	return null
func click_cell()->void:
	var cell=cell_for()
	check(is_instance_valid(cell),"Actual lantern cell is visible")
	if not is_instance_valid(cell): return
	var at:Vector2=cell.get_global_transform_with_canvas()*(cell.size*.5)
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_RIGHT
		event.pressed=down
		event.position=at
		event.global_position=at
		root.push_input(event,true)
func capture(name:String)->void:
	if out.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func rig_hot(r)->int:
	var count:=0
	var box:Rect2i=r.relief.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var c:Color=r.relief.get_pixel(x,y)
			if c.a>.5 and c.b>.99 and c.g<.08: count+=1
	return count
func run()->void:
	if "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		out=OS.get_environment("TEMP").path_join("knightgame-lantern-toggle")
		DirAccess.make_dir_recursive_absolute(out)
	var art:=Art.new()
	var lit:=art.icon("lantern").get_image()
	var off:=art.icon("lantern",false).get_image()
	check(lit.get_size()==off.get_size() and lit.get_used_rect()==off.get_used_rect() and lit.get_data()!=off.get_data(),"EQ unlit icon changes native pane and preserves complete housing silhouette")
	for y in 32:
		for x in 32:
			check(lit.get_pixel(x,y).a==off.get_pixel(x,y).a,"No alpha fringe or clipped metal casing")
	var legacy:=Gear.new()
	legacy.add_to_backpack("lantern")
	legacy.set_condition("lantern",.5,false)
	var data:=Store.export_inventory(legacy)
	data.erase("lantern_enabled")
	Store.restore_inventory(legacy,data)
	check(legacy.is_lit("lantern"),"Existing save without switch defaults to historical lit-positive-oil state")
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://lantern-toggle-test"
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.inventory.add_to_backpack("lantern")
	demo.inventory.set_condition("lantern",.70,false)
	demo.inventory.body.left_arm=""
	demo.inventory.body.right_arm="sword"
	demo._enter_floor(0,"camp")
	var deadline:=Time.get_ticks_msec()+20000
	while demo.loading_floor and Time.get_ticks_msec()<deadline: await process_frame
	check(demo._in_floor(),"Actual expedition generated floor")
	if not demo._in_floor(): quit(failures+1); return
	var g=demo.stage
	g.set_physics_process(false)
	g.set_process(false)
	g.enemies.clear()
	g.settings.global_light=.13
	g.settings.brightness=1.
	g.settings.distance=16.
	g.mouse_in_window=false
	g._set_distance(1.)
	eq=flow.equipment
	for slot in ["backpack","left_arm","right_arm","accessories"]:
		# Body hand swaps preserve the one wielded weapon; mount frees both.
		if slot=="right_arm": demo.inventory.body.right_arm=""; demo.inventory.body.left_arm="sword"
		elif slot=="accessories": demo.inventory.body.right_arm="sword"; demo.inventory.body.left_arm=""
		if demo.inventory.location("lantern")!=slot:
			check(demo.inventory.move("lantern",slot),"Move unique lantern to "+slot)
		demo.inventory.lantern_enabled=true
		demo.inventory.set_condition("lantern",.7,false)
		key(KEY_E)
		await frames()
		check(eq.visible and not eq.view_only,"Open real EQ for placement "+slot)
		if not eq.visible: quit(failures+1); return
		click_cell()
		await create_timer(eq.RIGHT_ACTION_WINDOW+.05,true).timeout
		await frames()
		var cell=cell_for()
		check(not demo.inventory.is_lit("lantern") and not demo.inventory.lantern_enabled and demo.inventory.location("lantern")==slot,"Right-click toggles off without relocation in "+slot)
		check(is_instance_valid(cell) and cell.icon.get_image().get_data()==off.get_data(),"Actual EQ cell immediately uses extinguished icon")
		var saved:Dictionary=demo.store.load_slot(demo.run.slot)
		check(saved.inventory.has("lantern_enabled") and not saved.inventory.lantern_enabled,"Actual click immediately checkpoints off state")
		var restored:=Gear.new()
		Store.restore_inventory(restored,saved.inventory)
		check(not restored.is_lit("lantern") and restored.location("lantern")==slot and is_equal_approx(restored.condition_of("lantern"),.7),"Save/restore retains off switch, slot and exact oil")
		demo.inventory.burn_lights(45.)
		check(is_equal_approx(demo.inventory.condition_of("lantern"),.7),"Extinguished lantern never consumes oil")
		if slot=="accessories": await capture("equipment-off")
		key(KEY_E)
		await frames()
		g._lantern()
		var r=g.painting.knight
		r.equip(demo.inventory.body,demo.inventory.accessories)
		r.lantern_lit=demo.inventory.is_lit("lantern")
		r.render("Idle",0,2)
		g.painting._bind_lamps(g.player-Vector2(0,12.))
		check(g.light.get_shader_parameter("hero_lamp_count")==0 and g.light.get_shader_parameter("hand_lamp")==Vector4.ZERO and g.light.get_shader_parameter("carried_torch")==0.,"Off lamp removes world and hero emitters")
		check(rig_hot(r)==0 and r.self_light_cores.is_empty(),"Unlit pose emits no native glow pixels or self-light cores")
		if slot=="accessories":
			g._process(.01)
			g.hud._process(.016)
			g.painting.queue_redraw()
			await capture("gameplay-off")
		key(KEY_E)
		await frames()
		click_cell()
		await create_timer(eq.RIGHT_ACTION_WINDOW+.05,true).timeout
		await frames()
		check(demo.inventory.is_lit("lantern") and demo.inventory.location("lantern")==slot,"Second right-click lights same item")
		if slot=="accessories": await capture("equipment-on")
		key(KEY_E)
		await frames()
		g._lantern()
		r.equip(demo.inventory.body,demo.inventory.accessories)
		r.lantern_lit=demo.inventory.is_lit("lantern")
		r.render("Idle",0,2)
		g.painting._bind_lamps(g.player-Vector2(0,12.))
		var equipped:bool=slot!="backpack"
		check(g.light.get_shader_parameter("hero_lamp_count")==int(equipped) and (g.light.get_shader_parameter("hand_lamp")!=Vector4.ZERO)==equipped,"Relit equipped lantern restores one exact emitter; stored lamp stays dark")
		check((rig_hot(r)>0)==equipped,"Only worn lit lamp produces hot material")
		demo.inventory.burn_lights(36.)
		check(is_equal_approx(demo.inventory.condition_of("lantern"),.7-36./Gear.LANTERN_SECONDS if equipped else .7),"Only lit equipped lamp resumes oil burn")
		if slot=="accessories":
			g._process(.01)
			g.hud._process(.016)
			g.painting.queue_redraw()
			await capture("gameplay-on")
		# Return item to storage so the next slot uses ordinary move logic.
		if slot!="backpack": demo.inventory.move("lantern","backpack")
	check(demo.inventory.toggle_lantern() and not demo.inventory.lantern_enabled,"Manual off prior to oil top-up")
	demo.inventory.set_condition("lantern",.1,false)
	check(demo.inventory.refill_lantern() and not demo.inventory.is_lit("lantern") and demo.inventory.condition_of("lantern")==1.,"Refill preserves a manually extinguished lamp")
	demo.inventory.set_condition("lantern",0.,false)
	check(not demo.inventory.toggle_lantern() and not demo.inventory.is_lit("lantern"),"Empty lamp cannot ignite")
	print("Lantern toggle audit: ",checks," checks, failures ",failures)
	quit(failures)
