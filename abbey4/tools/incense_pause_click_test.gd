extends SceneTree

var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func button(node:Node,caption:String)->Button:
	if node is Button and node.text==caption and node.is_visible_in_tree():return node
	for child in node.get_children():
		var found:=button(child,caption)
		if found!=null:return found
	return null
func click(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new();motion.position=at;motion.global_position=at;root.push_input(motion,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		root.push_input(e,true)
func click_button(node:Node,caption:String)->bool:
	var found:=button(node,caption)
	if found==null:return false
	click(found.get_global_rect().get_center());return true
func escape()->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=KEY_ESCAPE;e.keycode=KEY_ESCAPE;e.pressed=down;root.push_input(e,true)
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://incense-wall-pause-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false)
	var gear=demo.inventory
	for slot:String in ["right_arm","left_arm"]:
		if not gear.body[slot].is_empty():gear.move(gear.body[slot],"backpack")
	if gear.lantern_mounted():gear.move("lantern","backpack")
	if not gear.owns("censer"):gear.add_to_backpack("censer")
	gear.add_to_backpack("incense",1);gear.move("censer","right_arm")
	check(gear.load_censer("censer","incense") and gear.toggle_censer(),"Actual held censer loaded and ignited")
	demo._enter_floor(0,"entry");await frames()
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false);stage.enemies.clear();stage.paused=false;stage.mouse_in_window=false
	stage.phase=stage.Phase.FIGHT
	var fog=stage.incense
	# Press the real attack binding. Reach the actual swing-release frame
	# but pause before recovery; this used to permanently eat menu LMB.
	click(Vector2(640,350))
	for i in 100:
		if stage.censer_swing.emitted:break
		stage.censer_swing.advance(1./60.)
	fog.tick(.25);fog.sync_view()
	check(stage.censer_swing.active() and stage.censer_swing.emitted and fog.visible,"Actual mouse swing is committed with dispersed smoke")
	var swing_time:float=stage.censer_swing.time
	escape();await frames()
	check(stage.paused and is_instance_valid(demo.dialog),"Real Escape opens the campaign pause menu during the committed swing")
	check(click_button(demo.dialog,"Settings"),"Visible Settings button receives real mouse press/release")
	await frames()
	check(flow.tuning.visible and stage.paused and stage.censer_swing.time==swing_time,"Settings opens; committed swing stays frozen and doesn't swallow UI presses")
	escape();await frames()
	check(is_instance_valid(demo.dialog) and stage.paused,"Escape returns from Settings to pause menu")
	if is_instance_valid(demo.dialog):check(click_button(demo.dialog,"Navigation"),"Real Navigation click on smoke-filled paused floor")
	await frames()
	check(flow.tuning.visible and flow.tuning.tabs.current_tab==flow.tuning.teleport_tab,"Navigation opens by mouse while swing remains committed")
	escape();await frames()
	if is_instance_valid(demo.dialog):check(click_button(demo.dialog,"Continue"),"Real Continue click on smoke-filled paused floor")
	await frames()
	check(not stage.paused and stage.censer_swing.active() and stage.censer_swing.time==swing_time,"Continue resumes the same committed swing without attack/menu state leakage")
	print("Incense pause clicks: ",checks," checks, failures ",failures)
	quit(failures)
