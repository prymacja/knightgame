extends SceneTree

const Store=preload("res://expedition/run_store.gd")
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func press_button(node:Node,words:String)->bool:
	if node is Button and node.text==words:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if press_button(child,words): return true
	return false

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_temp_dir().path_join(name)
	root.get_texture().get_image().save_png(path)
	print("Studio preview capture: ",path)

func key(code:int,pressed:=true)->InputEventKey:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=pressed
	return event

func _initialize()->void:
	run.call_deferred()

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://studio-isolation-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var game=demo.stage
	game.hp=64
	game.stamina=53.
	game.barrier=38.
	demo.inventory.gold=72
	demo.inventory.set_condition("sword",.65,false)
	demo.pause_stage()
	check(demo.checkpoint(),"Original run saved before sandbox")
	var original_run:Dictionary=demo.run.duplicate(true)
	var original_gear:=Store.export_inventory(demo.inventory).duplicate(true)
	var original_supplies:Dictionary=demo.supplies().duplicate(true)
	var original_player:Vector2=game.player
	var original_clock:float=game.clock
	var original_stage:int=game.get_instance_id()
	var save_path:String=demo.store._path(demo.run.slot)
	var original_bytes:=FileAccess.get_file_as_bytes(save_path)
	var original_elapsed:float=demo.save_elapsed
	demo._open_settings(true)
	var menu=flow.tuning
	menu.open_studio()
	await process_frame
	var editor=menu.studio
	check(editor.model.look.skin==demo.inventory.appearance.get("skin",editor.model.look.skin),"Studio starts from detached current appearance")
	editor.model.look.merge({"head":"nasal","chest":"","padding_layer":"gambeson","mail_layer":"","tunic":true,"surcoat":true,"cloth":Color("783547"),"skin":2,"hair_color":Color("302118"),"right_arm":"mace","left_arm":"round_wooden_shield"},true)
	var assembled:Dictionary=editor.model.look.duplicate(true)
	check(not editor.has_method("save_and_equip") and not press_button(editor,"Save & Equip"),"No live equip action exists in Studio")
	await capture("knight-studio-editor.png")
	check(press_button(editor,"Test"),"Real Test button launches detached test area")
	await process_frame
	var area=menu.studio_test
	area.set_physics_process(false)
	check(area.preview_model!=editor.model and area.preview_model.look==assembled and area.inventory==null,"Test uses copied assembled rig and no inventory")
	check(not editor.visible and not game.is_processing_input() and demo.suspended and game.paused,"Original stage input and clock stay frozen")
	var p:Vector2=area.player
	for i in 12: area.advance_preview(1./60.,Vector2.RIGHT,false,false)
	check(area.player.x>p.x and area.pose_clip=="Walk" and area.pose_frame>0,"Actual Town-style locomotion and authored walking pose")
	await capture("knight-studio-test-walk.png")
	var original_bindings:=Bindings.bindings().duplicate(true)
	Bindings.current["attack"]=[[KEY_J,0],[-MOUSE_BUTTON_MIDDLE,0]]
	Bindings.current["dodge"]=[[KEY_K,0],[]]
	root.push_input(key(KEY_J),true)
	check(area.attack_left>0. and not area.attack_alternate,"Remapped primary attack uses actual Blade timing")
	var alt:=InputEventMouseButton.new()
	alt.button_index=MOUSE_BUTTON_MIDDLE
	alt.position=Vector2(640,360)
	alt.pressed=true
	root.push_input(alt,true)
	root.push_input(key(KEY_J,false),true)
	root.push_input(key(KEY_J),true)
	check(not area.attack_alternate and area.attack_bindings_down.size()==2,"Overlapping attack alternatives never charge")
	root.push_input(key(KEY_J,false),true)
	alt.pressed=false
	root.push_input(alt,true)
	root.push_input(key(KEY_J),true)
	check(area.attack_alternate and is_equal_approx(area.attack_duration,1.12),"Full release followed by remapped double tap triggers charged mace pose")
	root.push_input(key(KEY_J,false),true)
	for i in 60:
		area.advance_preview(1./60.,Vector2.ZERO,false,false)
		if area.pose_frame>=7: break
	check(area.pose_clip=="FallCut" and area.pose_frame>=7,"Actual charged mace clip reaches release")
	await capture("knight-studio-test-strike.png")
	for i in 90: area.advance_preview(1./60.,Vector2.ZERO,false,false)
	area.advance_preview(1./60.,Vector2.ZERO,true,false)
	check(area.pose_clip=="Guard","Actual assembled shield takes guard pose")
	area._unhandled_input(key(KEY_K))
	area.advance_preview(1./60.,Vector2.ZERO,true,false)
	check(area.pose_clip=="AirGuard" and area.jump_left>0.,"Remapped jump and guard use aerial pose")
	Bindings.current=original_bindings
	check(Store.export_inventory(demo.inventory)==original_gear and demo.run==original_run and demo.supplies()==original_supplies,"Testing leaves all live profile, equipment, supplies and run state untouched")
	check(game.player==original_player and game.hp==64 and is_equal_approx(game.stamina,53.) and game.barrier==38. and game.clock==original_clock,"Testing preserves exact live HP, stamina, shield, position and clock")
	check(FileAccess.get_file_as_bytes(save_path)==original_bytes and demo.save_elapsed==original_elapsed,"Test never checkpoints or alters the real slot")
	area.preview_model.look.skin=0
	menu.escape()
	await process_frame
	check(menu.studio_test==null and menu.studio==editor and editor.visible and editor.model.look==assembled,"Escape returns to the same assembled Studio without sandbox mutations")
	editor._set_body_type("female")
	check(press_button(editor,"Test"),"Female test button remains available")
	await process_frame
	area=menu.studio_test
	area.set_physics_process(false)
	var before:Vector2=area.player
	for i in 12: area.advance_preview(1./60.,Vector2.LEFT,false,false)
	area._attack_press()
	check(area.female and area.player.x<before.x and area.pose_clip=="Walk" and area.attack_left==0.,"Female uses native walk only, never unsupported combat")
	await capture("knight-studio-test-female-walk.png")
	area._unhandled_input(key(KEY_C))
	area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.pose_clip=="Pray","Female preview kneels/prays")
	await capture("knight-studio-test-female-pray.png")
	check(press_button(area,"Return to Studio"),"Real Return to Studio button works")
	await process_frame
	check(menu.studio==editor and menu.studio_test==null and editor.body_type=="female","Return to Studio retains selected body type")
	check(press_button(editor,"Return to game"),"Real Return to game button resumes original scene")
	# Check immediately, before the next genuine gameplay physics tick.
	check(menu.studio==null and menu.studio_test==null and not menu.visible and not demo.suspended and not game.paused and game.is_processing_input(),"Studio closes and resumes original input/state")
	check(demo.stage.get_instance_id()==original_stage and game.player==original_player and game.hp==64 and is_equal_approx(game.stamina,53.) and game.barrier==38.,"Same live stage, position and vitals on return")
	check(Store.export_inventory(demo.inventory)==original_gear and demo.run==original_run and demo.supplies()==original_supplies and FileAccess.get_file_as_bytes(save_path)==original_bytes,"Return to game never grants equipment or changes save")
	demo.pause_stage()
	await capture("knight-studio-test-return.png")
	# Surface stages use the same path and may never instantiate a second run.
	demo._resume_slot(demo.run.slot)
	await process_frame
	demo.teleport("town")
	await process_frame
	demo.pause_stage()
	demo._open_settings(true)
	var town=demo.stage
	var town_position:Vector2=town.player
	menu.open_studio()
	check(press_button(menu.studio,"Test"),"Test from Town surface stage")
	await process_frame
	check(press_button(menu.studio_test,"Return to game"),"Return directly from test area")
	check(demo.stage==town and town.player==town_position and not demo.suspended,"Surface return preserves exact stage and position")
	print("Sprite Studio isolation audit ",checks," checks; failures ",failures)
	quit(failures)