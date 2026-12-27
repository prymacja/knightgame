extends SceneTree
# Real Godot input events through the production root pointer, real menu
# controls and floor. Tests do not move the user's physical mouse.
var checks:=0
var failures:=0
var cursor
var out_dir:=""
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1

func frames()->void:
	await process_frame
	await process_frame

func absolute(at:Vector2,viewport:Window=null)->void:
	if viewport==null: viewport=root
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	viewport.push_input(event,true)

func relative_motion(base:Vector2,delta:Vector2,viewport:Window=null)->Vector2:
	if viewport==null: viewport=root
	absolute(base,viewport)
	var event:=InputEventMouseMotion.new()
	event.position=base+delta
	event.global_position=event.position
	event.relative=delta
	event.screen_relative=viewport.get_screen_transform().basis_xform(delta)
	viewport.push_input(event,true)
	return base+delta

func button(at:Vector2,down:bool,viewport:Window=null)->void:
	if viewport==null: viewport=root
	var event:=InputEventMouseButton.new()
	event.position=at
	event.global_position=at
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	viewport.push_input(event,true)

func click_native(target:Vector2)->void:
	absolute(target)
	button(target,true)
	button(target,false)

func key(code:Key)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=true
	root.push_input(e,true)

func capture(name:String,at:Vector2,sync_absolute:=true)->void:
	if out_dir.is_empty() or DisplayServer.get_name()=="headless": return
	cursor.set_process(false)
	cursor.mouse_inside=true
	if sync_absolute: absolute(at)
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.get_pixelv(Vector2i(at)).is_equal_approx(Color("b19563")),"Visible gold cursor center aligns with event coordinate in "+name)
	image.save_png(out_dir.path_join(name+".png"))
	cursor.set_process(false)

func _initialize()->void:
	run_test.call_deferred()

func run_test()->void:
	if "--preview" in OS.get_cmdline_user_args():
		out_dir=OS.get_environment("TEMP").path_join("knightgame-mouse-sensitivity")
		DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	cursor=root.get_node("GamePointer")
	var flow=current_scene
	var tuning=flow.tuning
	var slider:HSlider=tuning.sliders.mouse_sensitivity
	var saved_sensitivity:float=slider.value
	var real_settings_path:String=tuning.path
	# The production settings path is beside the project, not user://.
	# Test saving to an isolated profile file, never the existing settings.
	tuning.path="user://mouse-sensitivity-regression.json"
	slider.value=1.
	check(slider.min_value==.5 and slider.max_value==2. and slider.step==.05 and slider.value==1. and tuning.tabs.get_child(tuning.style_tab).is_ancestor_of(slider),"Mouse sensitivity is an actual 0.50x–2.00x Visuals slider, default 1.00x")
	check(cursor.get_index()==root.get_child_count()-1,"Pointer preprocessor receives root _input before scene/GUI")
	relative_motion(Vector2(400,300),Vector2(20,10))
	check(cursor.pointer_position==Vector2(420,310),"Default 1.00x is exactly identity")
	var launch:Button=tuning.main_page.get_children()[0]
	cursor.set_process(false) # Synthetic audit never changes real capture mode.
	# Identity probe now lands inside Play after the launcher was shortened.
	# Start outside before observing a new mouse_entered transition.
	absolute(Vector2(32,32))
	await frames()
	var hovered:=[false]
	launch.mouse_entered.connect(func(): hovered[0]=true)
	slider.value=2.
	check(cursor.sensitivity==2. and not cursor._wants_relative(),"Saved high gain leaves launcher native")
	absolute(launch.get_global_rect().get_center())
	await frames()
	click_native(launch.get_global_rect().get_center())
	await frames()
	check(is_instance_valid(flow.play_slots) and flow.active==null and not cursor._wants_relative(),"Real Play click remains native at 2x setting")
	check(hovered[0],"Native reticle and menu hover agree")
	if not is_instance_valid(flow.play_slots): quit(1);return
	flow.open_destination("dungeon") # Internal test fixture.
	await frames()
	var dungeon=flow.active
	check(cursor._wants_relative(),"Active dungeon permits captured gain")
	cursor.mouse_inside=true
	absolute(Vector2(620,330))
	cursor._set_relative_mode(true,false)
	var center:=root.get_visible_rect().get_center()
	relative_motion(center-Vector2(10,10),Vector2(10,10))
	check(cursor.pointer_position==Vector2(640,350) and dungeon.pointer==cursor.pointer_position,"At 2x the locked native point and adjusted combat aim remain independent")
	button(center,true)
	check(dungeon.pointer==Vector2(640,350) and dungeon.attack_held,"Actual LMB at native center attacks at displayed virtual position")
	button(center,false)
	absolute(center)
	check(cursor.pointer_position==Vector2(640,350),"Zero-motion capture notification does not move virtual cursor")
	await capture("gameplay-2x",Vector2(640,350),false)
	slider.value=.5
	relative_motion(center-Vector2(40,40),Vector2(40,40))
	check(cursor.pointer_position==Vector2(660,370) and dungeon.pointer==cursor.pointer_position,"0.5x applies half-speed relative distance without resetting origin")
	await capture("gameplay-half",Vector2(660,370),false)
	for i in 4: relative_motion(center-Vector2(1,0),Vector2(1,0))
	check(cursor.pointer_position==Vector2(662,370),"0.5x preserves fractional movement across repeated small deltas")
	cursor._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not cursor._relative_mode and not cursor._wants_relative(),"Focus loss immediately releases virtual capture")
	cursor._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	absolute(Vector2(730,400))
	check(cursor.pointer_position==Vector2(730,400),"Focus regain accepts new native position")
	cursor._set_relative_mode(true,false)
	key(KEY_ESCAPE)
	await frames()
	check(dungeon.paused and tuning.pause_page.visible and not cursor._wants_relative(),"Escape opens Pause which forbids relative capture")
	cursor._set_relative_mode(false,false)
	click_native(tuning.resume_button.get_global_rect().get_center())
	await frames()
	check(not dungeon.paused and cursor._wants_relative(),"Continue native click resumes eligible gameplay")
	key(KEY_E)
	await frames()
	check(flow.equipment.visible and not cursor._wants_relative(),"Inventory opens and releases relative capture policy")
	key(KEY_ESCAPE)
	await frames()
	check(not flow.equipment.visible and cursor._wants_relative(),"Inventory Escape returns to eligible gameplay")
	key(KEY_ESCAPE)
	await frames()
	tuning.show_settings()
	for i in tuning.tabs.get_tab_count():
		if tuning.tabs.get_tab_title(i)=="Visuals": tuning.tabs.current_tab=i
	await frames()
	var at:=slider.get_global_rect().get_center()
	check(slider.is_visible_in_tree(),"Sensitivity slider is actually visible in Visuals tab")
	await capture("visuals-sensitivity",at)
	# Exercise a physical click into the actual slider after scaling, then
	# ensure its callback takes effect and no remapped click leaks to combat.
	var before:float=slider.value
	var target:=slider.get_global_rect().position+Vector2(slider.size.x*.78,slider.size.y*.5)
	click_native(target)
	await frames()
	check(slider.value>before and is_equal_approx(slider.value,cursor.sensitivity),"Actual Visuals slider click updates live sensitivity")
	var handle:Vector2=slider.get_global_rect().position+Vector2(slider.size.x*.85,slider.size.y*.5)
	absolute(handle)
	button(handle,true)
	var pressed_value:float=slider.value
	var drag:=InputEventMouseMotion.new()
	drag.position=handle-Vector2(24,0)
	drag.global_position=drag.position
	drag.relative=Vector2(-24,0)
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag,true)
	button(cursor.pointer_position,false)
	check(slider.value<pressed_value and is_equal_approx(cursor.sensitivity,slider.value),"Native dragging at non-default gameplay sensitivity updates the slider and releases cleanly")
	slider.value=1.35
	tuning._save()
	var persisted=JSON.parse_string(FileAccess.get_file_as_string(tuning.path))
	check(persisted is Dictionary and is_equal_approx(float(persisted.get("mouse_sensitivity",0.)),1.35),"Live sensitivity is persisted by the normal Save action in isolated settings")
	await capture("visuals-sensitivity-saved",slider.get_global_rect().get_center())
	# Embedded Godot popup receives the same transform in its own viewport.
	for i in tuning.tabs.get_tab_count():
		if tuning.tabs.get_tab_title(i)=="Admin Commands": tuning.tabs.current_tab=i
	await frames()
	var popup:PopupMenu=tuning.cycle_picker.get_popup()
	tuning.cycle_picker.show_popup()
	await frames()
	check(popup.visible and cursor._popup_pointers.has(popup),"Embedded popup has its production native pointer")
	if cursor._popup_pointers.has(popup):
		var overlay=cursor._popup_pointers[popup]
		slider.value=2.
		relative_motion(Vector2(10,10),Vector2(5,5),popup)
		check(overlay.at==Vector2(15,15) and not cursor._wants_relative(),"Popup-local 2x setting maintains native coordinates and prevents capture")
		button(Vector2(15,15),true,popup)
		button(Vector2(15,15),false,popup)
		check(overlay.at==Vector2(15,15),"Popup reticle uses exact native click coordinates")
	popup.hide()
	await frames()
	slider.value=1.
	relative_motion(Vector2(400,300),Vector2(20,10))
	check(cursor.pointer_position==Vector2(420,310),"Restoring default removes all adjustment immediately")
	tuning.path=real_settings_path
	slider.value=saved_sensitivity
	print("Mouse sensitivity audit: ",checks," checks; failures ",failures)
	quit(failures)
