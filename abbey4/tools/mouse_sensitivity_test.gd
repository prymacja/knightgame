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
	event.screen_relative=delta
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

func click_adjusted(target:Vector2,multiplier:float)->void:
	# Use the raw coordinates before OS warp feedback, deliberately outside
	# the button. The adjusted click must still hit the displayed point.
	var base:=target-Vector2(0,80)
	var delta:=Vector2(0,80./multiplier)
	var raw:=relative_motion(base,delta)
	check(cursor.pointer_position.distance_to(target)<1. and raw.distance_to(target)>20.,"Scaled physical motion lands at intended UI coordinate, not raw coordinates")
	button(raw,true)
	button(raw,false)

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
	cursor.set_process(true)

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
	check(slider.min_value==.5 and slider.max_value==2. and slider.step==.05 and slider.value==1. and slider.get_parent().get_parent().get_parent().name=="Visuals","Mouse sensitivity is an actual 0.50x–2.00x Visuals slider, default 1.00x")
	check(cursor.get_index()==root.get_child_count()-1,"Pointer preprocessor receives root _input before scene/GUI")
	relative_motion(Vector2(400,300),Vector2(20,10))
	check(cursor.pointer_position==Vector2(420,310),"Default 1.00x is exactly identity")
	var launch:Button=tuning.main_page.get_children()[0]
	var hovered:=[false]
	launch.mouse_entered.connect(func(): hovered[0]=true)
	slider.value=2.
	check(cursor.sensitivity==2.,"Slider live value immediately changes pointer gain")
	click_adjusted(launch.get_global_rect().get_center(),2.)
	await frames()
	check(flow.destination=="dungeon" and is_instance_valid(flow.active),"Real launcher button receives adjusted 2x click, not raw outside coordinate")
	check(hovered[0],"Adjusted pointer motion produces actual menu hover at the displayed button")
	if flow.destination!="dungeon": quit(1);return
	var dungeon=flow.active
	cursor.set_process(false)
	cursor.mouse_inside=true
	relative_motion(Vector2(620,330),Vector2(10,10))
	check(cursor.pointer_position==Vector2(640,350) and dungeon.pointer==cursor.pointer_position,"At 2x both rendered pointer and actual combat aim receive scaled event")
	button(Vector2(630,340),true)
	check(dungeon.pointer==Vector2(640,350) and dungeon.attack_held,"Actual LMB before warp feedback attacks at adjusted pointer coordinate")
	button(Vector2(630,340),false)
	# Simulate the OS feedback event independently without moving the physical mouse.
	cursor._motion_state.pending=true
	cursor._motion_state.warped=true
	cursor._motion_state.raw=Vector2(630,340)
	cursor._motion_state.target=Vector2(640,350)
	var echo:=InputEventMouseMotion.new()
	echo.position=Vector2(640,350)
	echo.global_position=echo.position
	echo.relative=Vector2(10,10)
	root.push_input(echo,true)
	check(cursor.pointer_position==Vector2(640,350) and not cursor._motion_state.pending,"Warp feedback cannot create recursive gain or an extra cursor jump")
	await capture("gameplay-2x",Vector2(640,350),false)
	cursor.set_process(true)
	slider.value=.5
	relative_motion(Vector2(620,330),Vector2(40,40))
	check(cursor.pointer_position==Vector2(640,350) and dungeon.pointer==cursor.pointer_position,"At 0.5x actual combat aim shares half-speed pointer position")
	await capture("gameplay-half",Vector2(640,350),false)
	# Four tiny 1-pixel deltas must accumulate to two logical pixels rather
	# than being rounded away by the platform warp.
	absolute(Vector2(500,300))
	for i in 4:
		var step:=InputEventMouseMotion.new()
		step.position=cursor.pointer_position+Vector2(1,0)
		step.global_position=step.position
		step.relative=Vector2(1,0)
		root.push_input(step,true)
	check(cursor.pointer_position==Vector2(502,300),"0.5x preserves fractional movement across repeated small deltas")
	cursor._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	cursor._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	absolute(Vector2(730,400))
	check(cursor.pointer_position==Vector2(730,400) and not cursor._motion_state.pending,"Focus regain accepts new absolute cursor with no warp or jump")
	key(KEY_ESCAPE)
	await frames()
	check(dungeon.paused and tuning.pause_page.visible,"Pause still opens with active sensitivity")
	click_adjusted(tuning.resume_button.get_global_rect().get_center(),.5)
	await frames()
	check(not dungeon.paused,"Real Continue button receives adjusted 0.5x click")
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
	click_adjusted(target,.5)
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
	check(slider.value<pressed_value and is_equal_approx(cursor.sensitivity,slider.value),"Dragging the actual Visuals slider at non-default sensitivity updates it and releases cleanly")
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
		var p:=Vector2(10,10)
		relative_motion(p,Vector2(5,5),popup)
		check(overlay.at==Vector2(20,20),"Popup-local real motion uses same 2x adjustment")
		relative_motion(Vector2(1,1),Vector2(-1,0),popup)
		check(popup.get_visible_rect().has_point(overlay.at),"Scaled popup coordinates remain inside its own boundaries")
		# PopupMenu's native row selection is not exposed to synthetic
		# Window.push_input in headless mode; verify shared coordinates
		# and dispatch via a real popup button event instead.
		var pressed:=InputEventMouseButton.new()
		pressed.position=Vector2(12,12)
		pressed.global_position=pressed.position
		pressed.button_index=MOUSE_BUTTON_LEFT
		pressed.pressed=true
		relative_motion(Vector2(8,8),Vector2(4,4),popup)
		cursor._adjust_mouse(pressed,popup,overlay.motion)
		check(pressed.position==overlay.at and pressed.position==Vector2(16,16),"Popup-local click targets the logical reticle before warp feedback")
	popup.hide()
	await frames()
	slider.value=1.
	relative_motion(Vector2(400,300),Vector2(20,10))
	check(cursor.pointer_position==Vector2(420,310),"Restoring default removes all adjustment immediately")
	tuning.path=real_settings_path
	slider.value=saved_sensitivity
	print("Mouse sensitivity audit: ",checks," checks; failures ",failures)
	quit(failures)
