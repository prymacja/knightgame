extends SceneTree
# Actual GameFlow entry, real Escape input and application focus notification
# through the production tree in town, world and dungeon.
const Menu=preload("res://menu_theme.gd")
const Gear=preload("res://equipment_data.gd")
var checks:=0
var failures:=0
var flow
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

func capture(name:String)->void:
	if graphical:root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("pause-slot-dropdown-"+name+".png"))

func labels(parent:Node)->Array[String]:
	var result:Array[String]=[]
	for child in parent.find_children("*","Button",true,false):
		if child.visible:result.append(child.text)
	return result

func pause_signature()->Array:
	var result:Array=[demo.dialog.get_child(0).get_global_rect()]
	for c:Control in demo.content.get_children():
		if c.visible and (c is Label or c is Button):
			result.append([c.text,c.get_global_rect(),c.get_theme_font("font").resource_path,c.get_theme_font_size("font_size")])
	return result

func focus_pause(stage_name:String,desktop:=false)->void:
	var stage:Node=demo.stage
	tap(KEY_ESCAPE)
	await frames()
	check(demo.suspended and not flow.tuning.visible and labels(demo.dialog)==["Continue","Settings","Navigation","Save and quit"],"Escape shows standard expedition pause: "+stage_name)
	var expected:=pause_signature()
	capture(stage_name+"-escape")
	demo.resume_stage()
	await frames()
	if desktop:
		# Optional real X11 focus transfer from the external visual test
		# harness. The regular CI path uses the identical notification.
		print("DESKTOP_FOCUS_PROBE_READY")
		var deadline:=Time.get_ticks_msec()+8000
		while not demo.suspended and Time.get_ticks_msec()<deadline:await process_frame
	else:
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames()
	check(demo.suspended and demo.stage==stage and not flow.tuning.visible and is_instance_valid(demo.dialog),"Application focus loss pauses same active stage: "+stage_name)
	if demo.suspended and is_instance_valid(demo.dialog):
		check(pause_signature()==expected,"Focus-loss pause has identical visible controls, type and bounds: "+stage_name)
		capture(stage_name+"-focus")
		var panel:Node=demo.dialog
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await frames()
		check(demo.dialog==panel and demo.suspended,"Repeated loss/regain does not replace or resume pause: "+stage_name)
		demo.resume_stage()
		await frames()

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	flow=current_scene
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory="user://pause-focus-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	await focus_pause("town",graphical and "--desktop-focus" in OS.get_cmdline_user_args())
	demo._show_supplies()
	var shop:Node=demo.dialog
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames()
	check(demo.dialog==shop and demo.surface_service=="supplies" and demo.suspended,"Existing merchant modal unaffected by focus changes")
	demo._leave_supplies()
	tap(KEY_E)
	await frames()
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames()
	check(flow.equipment.visible and demo.suspended and not is_instance_valid(demo.dialog),"Open Equipment remains open during focus changes")
	tap(KEY_E)
	await frames()
	tap(KEY_ESCAPE)
	demo._open_settings(true)
	await frames()
	var tab:int=flow.tuning.tabs.current_tab
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames()
	check(flow.tuning.visible and flow.tuning.tabs.current_tab==tab and demo.suspended,"Open Navigation remains open during focus changes")
	flow.tuning.hide()
	demo.resume_stage()
	demo._open_surface("world")
	await frames()
	await focus_pause("world")
	demo._enter_floor(0)
	await frames()
	if demo._in_floor():
		demo.stage.set_physics_process(false)
		demo.stage.enemies.clear()
		await focus_pause("dungeon")
	else:check(false,"Actual dungeon reached for focus comparison")
	print("Standard focus-loss pause audit: ",checks," checks, failures ",failures)
	quit(failures)
