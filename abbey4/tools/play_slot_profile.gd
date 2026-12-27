extends SceneTree
## Manual cold/warm pointer route, deliberately never preloading the
## gameplay graph or asserting hardware-dependent wall-clock thresholds.
## `-- --idle` also measures the actual speculative prep interval before
## selection. The former synchronous implementation can run this probe.
var flow
var graphical:=false
var shell_route:=false
func _initialize()->void:run.call_deferred()
func frame()->void:
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func click(control:Control)->void:
	var at:=control.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=at;motion.global_position=at;root.push_input(motion,true)
	for held in [true,false]:
		var button:=InputEventMouseButton.new();button.position=at;button.global_position=at;button.button_index=MOUSE_BUTTON_LEFT;button.pressed=held;root.push_input(button,true)
func wait_for(name:String,start:int,handler:int,done:Callable)->bool:
	var peak:=float(handler)/1000.;var old:=Time.get_ticks_usec()
	while not done.call():
		if Time.get_ticks_usec()-start>60000000:print("TIMEOUT ",name);return false
		await frame()
		var now:=Time.get_ticks_usec();peak=maxf(peak,(now-old)/1000.);old=now
	await frame()
	if graphical:root.get_texture().get_image()
	var finish:=Time.get_ticks_usec()
	peak=maxf(peak,(finish-old)/1000.)
	print("PLAY_ROUTE ",name," handler ",handler/1000.," ms peak ",peak," ms visible ",(finish-start)/1000.," ms")
	return true
func browse(label:String,idle:bool)->bool:
	var start:=Time.get_ticks_usec();click(flow.tuning.main_button);var handler:=Time.get_ticks_usec()-start
	if not await wait_for(label+"-slots",start,handler,func():return is_instance_valid(flow.play_slots) if shell_route else is_instance_valid(flow.active)):return false
	var panel=flow.play_slots if shell_route else flow.active
	panel.store.directory=flow.tuning.codex_store.directory
	if not shell_route:panel._show_slots();await frame()
	if idle and shell_route:
		start=Time.get_ticks_usec()
		if not await wait_for(label+"-idle-prepare",start,0,func():return panel.expedition_script!=null):return false
		print("PLAY_ROUTE_MAX_SCRIPT_STEP ",panel.max_step_usec/1000.," ms")
	var first:Button=panel.choices[0] if shell_route else panel.content.find_children("*","Button",true,false)[0]
	var prep:Dictionary={"max_usec":0}
	if shell_route:panel.slot_requested.connect(func(_action:String,_slot:int):prep.max_usec=panel.max_step_usec)
	start=Time.get_ticks_usec();click(first);handler=Time.get_ticks_usec()-start
	if not await wait_for(label+"-creator",start,handler,func():return is_instance_valid(flow.active) and is_instance_valid(flow.active.stage)):return false
	if shell_route:print("PLAY_ROUTE_MAX_SELECTION_STEP ",label," ",float(prep.max_usec)/1000.," ms")
	flow.active.stage.back_requested.emit();await frame();await frame()
	click(flow.active.content.get_child(-1));await frame();await frame()
	return flow.active==null and flow.tuning.main_page.visible
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frame();await frame();flow=current_scene
	if graphical:root.get_texture().get_image()
	print("PLAY_ROUTE_TITLE process ",Time.get_ticks_msec()," ms")
	shell_route="play_slots" in flow
	flow.tuning.codex_store.directory="user://play-slot-profile-"+str(Time.get_ticks_usec())
	if not await browse("cold","--idle" in OS.get_cmdline_user_args()):quit(1);return
	if not await browse("warm",false):quit(1);return
	print("Play slot timing completed")
	quit()
