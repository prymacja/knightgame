extends SceneTree
## Actual launcher pointer and keyboard/controller paths, read-only save
## summary, cancellation, stale choice rejection, handoff and resume.
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var flow
var store:=Store.new()
var graphical:=false
func check(ok:bool,words:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",words)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frame()->void:
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func frames(count:=2)->void:
	for i in count:await frame()
func wait_for(predicate:Callable)->bool:
	var deadline:=Time.get_ticks_msec()+60000
	while not predicate.call() and Time.get_ticks_msec()<deadline:await frame()
	return predicate.call()
func click(control:Control)->void:
	var at:=control.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=at;motion.global_position=at;root.push_input(motion,true)
	for held in [true,false]:
		var button:=InputEventMouseButton.new();button.position=at;button.global_position=at;button.button_index=MOUSE_BUTTON_LEFT;button.pressed=held;root.push_input(button,true)
func tap(key:int)->void:
	for held in [true,false]:
		var event:=InputEventKey.new();event.physical_keycode=key;event.keycode=key;event.pressed=held;root.push_input(event,true)
func accept_controller()->void:
	for held in [true,false]:
		var event:=InputEventJoypadButton.new();event.button_index=JOY_BUTTON_A;event.pressed=held;root.push_input(event,true)
func labels(content:VBoxContainer)->Array[String]:
	var result:Array[String]=[]
	for child in content.get_children():
		if child is Button or (child is Label and child.visible):result.append(child.text)
	return result
func capture(label:String)->void:
	if graphical:root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("play-slot-shell-"+label+".png"))
func stable_menu(content:VBoxContainer)->Image:
	if not graphical:return null
	# The production CRT uses TIME for jitter. Temporarily zero that
	# dynamic component in both otherwise real draws and place focus and
	# pointer identically; compare the actual resulting menu pixels.
	var strength:float=flow.tuning.values.tube_strength
	flow.tuning.values.tube_strength=0.
	var motion:=InputEventMouseMotion.new();motion.position=Vector2(80,80);motion.global_position=motion.position;root.push_input(motion,true)
	for child in content.get_children():
		if child is Button:child.grab_focus();break
	await frames()
	var result:=root.get_texture().get_image()
	flow.tuning.values.tube_strength=strength
	return result
func bytes(slot:int)->PackedByteArray:
	return FileAccess.get_file_as_bytes(store.directory.path_join("run_%d.cfg"%slot))
func open_shell()->CanvasLayer:
	click(flow.tuning.main_button)
	await frames()
	return flow.play_slots
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frames()
	flow=current_scene
	store.directory="user://play-slot-shell-audit-"+Crypto.new().generate_random_bytes(16).hex_encode()
	flow.tuning.codex_store.directory=store.directory
	var saved:=store.new_run(1,827,{"name":"Martin","cognomen":"The Brave"})
	var unsupported:=store.new_run(2,828,{"name":"Legacy","cognomen":"Knight"});unsupported.generator=-1
	# The existing legacy ConfigFile slot format is still readable.
	check(store.save_run(saved)==OK and store._write(store._path(2),"run",unsupported)==OK,"Disposable supported binary and incompatible legacy slots")
	var initial_one:=bytes(1);var initial_two:=bytes(2)
	var shell:=await open_shell()
	check(is_instance_valid(shell) and flow.active==null and not flow.tuning.visible,"Actual pointer Play opens slot shell without expedition")
	if not is_instance_valid(shell):quit(failures+1);return
	check(not ResourceLoader.has_cached("res://expedition/expedition.gd") and not ResourceLoader.has_cached("res://wardrobe.gd"),"First visible slot frame has no heavy actor/expedition graph")
	var expected:Array[String]=["Play","Resume Martin The Brave   |   Seed 827","Requires its original generation version","New expedition","Main Menu"]
	check(labels(shell.content)==expected and shell.choices.size()==2,"Same supported, incompatible, empty and Main Menu rows, stable original order")
	check(root.gui_get_focus_owner()==shell.choices[0],"First usable choice receives normal focus")
	capture("mixed")
	var shell_pixels:=await stable_menu(shell.content)
	var parent=flow.play_slots
	flow._queue_launch("expedition");await frame()
	check(flow.play_slots==parent and flow.active==null,"Repeated Play cannot launch a duplicate shell")
	# Focus loss before the queued choice is committed cancels it, with
	# no stage start, no checkpoint and no save contents modified.
	click(shell.choices[0]);check(not shell.pending.is_empty(),"Pointer captures exactly one saved slot")
	flow.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(shell.pending.is_empty() and not shell.focused and flow.active==null,"Focus loss cancels pending choice without starting unfocused gameplay")
	var stage_index:int=shell.script_index
	await frames(3)
	check(shell.script_index==stage_index,"Unfocused shell does no speculative compile work")
	flow.notification(NOTIFICATION_APPLICATION_FOCUS_IN);await frames()
	check(shell.focused and flow.active==null,"Focus regain leaves the same read-only shell")
	# Escape retains the previous slot-list behavior and cancels selection.
	click(shell.choices[1]);tap(KEY_ESCAPE);await frame()
	check(shell.pending.is_empty() and flow.active==null,"Escape cancels preparation and leaves ordinary slot list")
	check(bytes(1)==initial_one and bytes(2)==initial_two and not FileAccess.file_exists(store.directory.path_join("run_3.cfg")),"Browsing/cancellation changes no save bytes")
	click(shell.content.get_child(-1));await frames()
	check(not is_instance_valid(flow.play_slots) and flow.active==null and flow.tuning.main_page.visible,"Main Menu returns before selection, cancelling queued work")
	# Cold choice, including controller repeat/double click. Explicitly
	# commit a new slot only from the actual Creator confirmation later.
	shell=await open_shell()
	shell.choices[0].grab_focus();tap(KEY_DOWN)
	check(root.gui_get_focus_owner()==shell.choices[1],"Keyboard navigation moves past incompatible label to the actual next choice")
	tap(KEY_ENTER)
	check(shell.pending.get("action")=="new" and shell.pending.get("slot")==3,"Keyboard Enter captures the correct empty slot")
	accept_controller();click(shell.choices[0])
	check(shell.pending.get("slot")==3,"Repeated controller/pointer input cannot change queued choice")
	check(await wait_for(func():return is_instance_valid(flow.active)),"Actual selected new slot completes bounded preparation")
	var demo=flow.active
	if not is_instance_valid(demo):quit(failures+1);return
	await frame()
	check(flow.destination=="expedition" and not is_instance_valid(flow.play_slots) and demo.selected_slot==3 and demo.stage.expedition_setup and demo.run.is_empty(),"One genuine Creator for slot three; no unconfirmed save")
	check(bytes(1)==initial_one and bytes(2)==initial_two and not FileAccess.file_exists(store.directory.path_join("run_3.cfg")),"Creator entry does not mutate any save")
	capture("creator")
	demo.stage.back_requested.emit();await frames()
	check(is_instance_valid(demo.dialog) and labels(demo.content)==expected,"Creator Back restores identical ordinary slots")
	capture("ordinary-slots")
	var ordinary_pixels:=await stable_menu(demo.content)
	if graphical:check(shell_pixels.get_data()==ordinary_pixels.get_data(),"Actual shell and ordinary slot framebuffer exactly match with dynamic CRT jitter disabled")
	# The warm ordinary list stays the live expedition path; Main Menu then
	# Play again takes the lightweight shell, with cached graph allowed.
	click(demo.content.get_child(-1));await frames()
	shell=await open_shell()
	check(is_instance_valid(shell) and shell.store.directory==store.directory,"Reopening Play retains exact canonical store path")
	check(await wait_for(func():return shell.expedition_script!=null) and flow.active==null and shell.pending.is_empty(),"Idle slot browsing prepares resources without constructing an expedition or writing slots")
	click(shell.content.get_child(-1));await frames()
	check(flow.active==null and not is_instance_valid(flow.play_slots) and flow.tuning.main_page.visible,"Back after complete preparation still returns directly to title")
	shell=await open_shell()
	# Test stale summary: remove supported slot while a resume is queued.
	click(shell.choices[0]);check(shell.pending.get("slot")==1,"Warm resume captures selected identity")
	check(DirAccess.remove_absolute(ProjectSettings.globalize_path(store.directory.path_join("run_1.cfg")))==OK,"Disposable fixture simulates a slot removed during preparation")
	check(await wait_for(func():return is_instance_valid(flow.play_slots) and flow.play_slots.pending.is_empty()),"Changed slot cancels stale selection instead of launching a different run")
	check(flow.active==null and labels(shell.content)[1]=="New expedition","Removed slot becomes ordinary empty choice, no run resurrected")
	check(store.save_run(saved)==OK,"Restore disposable supported fixture")
	# The old empty label is stale before the next click. It cannot now
	# create a new character over the restored existing run.
	click(shell.choices[0]);await frame()
	check(shell.pending.is_empty() and flow.active==null and labels(shell.content)[1].begins_with("Resume Martin"),"A stale empty label cannot overwrite the restored occupied slot")
	# Simulate a Codex-first/delete-second death interruption. The suppressed
	# stale file must be shown as empty just as in the live slot list.
	var dead:=store.new_run(3,829,{"name":"Fallen","cognomen":"Knight"})
	check(store.save_run(dead)==OK,"Disposable third slot saved")
	var stale:=bytes(3)
	check(store.record_death(dead)==OK and not FileAccess.file_exists(store.directory.path_join("run_3.cfg")),"Genuine Codex deletion removes its slot")
	var f:=FileAccess.open(store.directory.path_join("run_3.cfg"),FileAccess.WRITE);f.store_buffer(stale);f.close()
	var codex_bytes:=FileAccess.get_file_as_bytes(store.directory.path_join("codex.cfg"))
	shell.refresh();await frames()
	check(labels(shell.content)==expected and store.load_slot(3).is_empty(),"Codex suppresses interrupted stale slot in shared rows")
	# This project currently binds native ui_accept to keyboard only.
	# Preserve that default; prove the same widget accepts a configured
	# controller mapping without introducing any new production binding.
	var mapped:=InputEventJoypadButton.new();mapped.button_index=JOY_BUTTON_A
	var controller_was_bound:=InputMap.event_is_action(mapped,"ui_accept")
	if not controller_was_bound:InputMap.action_add_event("ui_accept",mapped)
	shell.choices[0].grab_focus();accept_controller()
	check(shell.pending.get("slot")==1 and shell.pending.get("action")=="resume","Configured native controller accepts the genuine supported slot")
	if not controller_was_bound:InputMap.action_erase_event("ui_accept",mapped)
	check(await wait_for(func():return is_instance_valid(flow.active)),"Supported resume completes ordinary expedition handoff")
	demo=flow.active;await frame()
	check(demo.run.id==saved.id and demo.run.slot==1 and demo.run.seed==827 and demo.run.location=="town","Resume restores exact selected identity, slot, seed and location")
	check(bytes(2)==initial_two and bytes(3)==stale and FileAccess.get_file_as_bytes(store.directory.path_join("codex.cfg"))==codex_bytes,"Resume leaves unrelated incompatible/Codex/stale slots untouched")
	capture("resume-town")
	demo._show_pause();await frames();click(demo.content.get_child(-1));await frames()
	check(is_instance_valid(demo.dialog) and demo.run.is_empty() and labels(demo.content)==expected,"Actual Save and quit still returns to ordinary slot rows")
	print("Play slot shell audit: ",checks," checks, failures ",failures)
	quit(failures)
