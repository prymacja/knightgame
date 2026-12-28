extends SceneTree
# Manual end-to-end timing: real pointer Play, creator, fresh floor,
# descent/ascent, save/slot resume, and existing return-to-Town action.
var flow
var demo
func _initialize()->void:run.call_deferred()
func frame()->void:
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func click(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new();motion.position=at;motion.global_position=at;root.push_input(motion,true)
	for held in [true,false]:
		var button:=InputEventMouseButton.new();button.button_index=MOUSE_BUTTON_LEFT;button.position=at;button.global_position=at;button.pressed=held;root.push_input(button,true)
func wait_for(label:String,start:int,handler:int,done:Callable)->bool:
	var peak:=float(handler)/1000.;var old:=Time.get_ticks_usec()
	while not done.call():
		if Time.get_ticks_usec()-start>60000000:print("TIMEOUT ",label);return false
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await frame()
		var now:=Time.get_ticks_usec();peak=maxf(peak,(now-old)/1000.);old=now
	# Actual visible frame, with a completed readback rather than only Node creation.
	await frame()
	if DisplayServer.get_name()!="headless":root.get_texture().get_image()
	var finish:=Time.get_ticks_usec()
	peak=maxf(peak,(finish-old)/1000.)
	var elapsed:=float(finish-start)/1000.
	print("TRANSITION ",label," handler ",handler/1000.," ms peak ",peak," ms visible ",elapsed," ms")
	return true
func route_floor(index:int,arrival:="entry")->bool:
	var start:=Time.get_ticks_usec();demo._request_floor(index,arrival)
	var handler:=Time.get_ticks_usec()-start
	return await wait_for("floor-%d-%s"%[index+1,arrival],start,handler,func():return demo._in_floor() and demo.stage.depth==index and not demo.loading_floor)
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frame();await frame();flow=current_scene
	var start:=Time.get_ticks_usec();click(flow.tuning.main_button.get_global_rect().get_center());var handler:=Time.get_ticks_usec()-start
	if not await wait_for("Play",start,handler,func():return is_instance_valid(flow.play_slots)):quit(1);return
	var shell=flow.play_slots
	shell.store.directory="user://transition-route-profile-"+str(Time.get_ticks_usec());shell.refresh();await frame()
	start=Time.get_ticks_usec();click(shell.choices[0].get_global_rect().get_center());handler=Time.get_ticks_usec()-start
	if not await wait_for("Creator",start,handler,func():return is_instance_valid(flow.active) and is_instance_valid(flow.active.stage)):quit(1);return
	demo=flow.active
	demo.stage.seed_override="42";demo.stage._name_edit.text="Martin";start=Time.get_ticks_usec();demo.stage._confirm({});handler=Time.get_ticks_usec()-start
	if not await wait_for("Intro",start,handler,func():return is_instance_valid(demo.stage) and "skip_button" in demo.stage):quit(1);return
	start=Time.get_ticks_usec();click(demo.stage.skip_button.get_global_rect().get_center());handler=Time.get_ticks_usec()-start
	if not await wait_for("Town",start,handler,func():return is_instance_valid(demo.stage) and "mode" in demo.stage and demo.stage.mode=="town"):quit(1);return
	if not await route_floor(0):quit(1);return
	print("Shared resource preparation maximum main-thread step ms ",float(demo.encounter_preparation.max_step_usec)/1000.)
	if not await route_floor(1):quit(1);return
	if not await route_floor(0,"exit"):quit(1);return
	demo.checkpoint();demo._show_slots();await frame()
	start=Time.get_ticks_usec();demo._resume_slot(1,true);handler=Time.get_ticks_usec()-start
	if not await wait_for("saved-floor-resume",start,handler,func():return demo._in_floor() and not demo.loading_floor):quit(1);return
	start=Time.get_ticks_usec();demo._return_to_town();handler=Time.get_ticks_usec()-start
	if not await wait_for("return-town",start,handler,func():return demo.run.location=="town"):quit(1);return
	print("Transition route profile completed")
	quit()
