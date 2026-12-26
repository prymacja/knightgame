extends SceneTree
# Real Pause -> Navigation -> Town/Village editor -> same live expedition.
# User overrides and save slots are never read from/written to their normal paths.
const Layout=preload("res://settlement_layout.gd")
const Travel=preload("res://travel_view.gd")
const World=preload("res://world_view.gd")
var checks:=0
var failures:=0
var flow:Node
var demo:Node
var old_root:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func find_button(node:Node,label:String)->Button:
	if node is Button and node.text==label and node.is_visible_in_tree():return node
	for child:Node in node.get_children():
		var found:=find_button(child,label)
		if found!=null:return found
	return null
func tap(code:Key,ctrl:=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.keycode=code;event.ctrl_pressed=ctrl;event.pressed=true
	root.push_input(event,true)
	event=event.duplicate();event.pressed=false;root.push_input(event,true)
func enter_editor(label:String)->bool:
	demo._show_pause()
	await frames()
	var nav:=find_button(demo,"Navigation")
	check(nav!=null,"Pause has Navigation")
	if nav==null:return false
	nav.pressed.emit()
	await frames()
	var button:=find_button(flow.tuning,label)
	check(button!=null,"Navigation includes "+label)
	if button==null:return false
	button.pressed.emit()
	await frames(4)
	check(is_instance_valid(demo.settlement_editor),"Real button opens editor")
	return is_instance_valid(demo.settlement_editor)
func snapshot(stage:Node)->Array:
	var people:Array=[]
	for actor in stage.inhabitants.actors:people.append([actor.get("name"),actor.get("role"),actor.get("offer_id")])
	return people
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await frames()
	await RenderingServer.frame_post_draw
	var folder:=OS.get_environment("SETTLEMENT_CAPTURE_DIR") if OS.has_environment("SETTLEMENT_CAPTURE_DIR") else OS.get_temp_dir()
	var path:=folder.path_join("settlement-editor-navigation-"+name+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Actual editor viewport "+name)
	print("CAPTURE ",path)
func run()->void:
	old_root=Layout.edit_root
	Layout.edit_root="user://editor-navigation-audit-"+str(Time.get_ticks_usec())+"/"
	Layout.invalidate("town");Layout.invalidate("village")
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	flow=current_scene
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory="user://editor-navigation-run-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	if not demo.stage is Travel or demo.stage is World:
		check(false,"Actual Town stage");finish();return
	var stage:Travel=demo.stage
	var people:=snapshot(stage)
	var at:=stage.player
	var inv:Array=demo.inventory.backpack.duplicate(true)
	var gold:int=demo.inventory.gold
	if await enter_editor("Town editor"):
		var editor:Control=demo.settlement_editor
		check(editor.opened and editor.kind=="town","Native Town editor opens with asset catalogue")
		check(demo.suspended and not stage.can_process() and demo.stage==stage,"Town stays paused in place")
		var minutes:float=demo.run.minutes
		tap(KEY_E);tap(KEY_Q);tap(KEY_V)
		await frames(4)
		check(demo.run.minutes==minutes and demo.stage==stage and stage.player==at,"Editor consumes no campaign time or gameplay inputs")
		check(not flow.equipment.visible,"Inventory hotkey cannot open over editor")
		await capture("town")
		tap(KEY_ESCAPE)
		await frames(4)
		if is_instance_valid(demo.settlement_editor):
			demo.settlement_editor.escape();await frames()
		check(not is_instance_valid(demo.settlement_editor) and demo.stage==stage and not demo.suspended,"Escape returns directly to unchanged Town stage")
		check(snapshot(stage)==people,"Unchanged editor retains exact hire/resident identity")
	if await enter_editor("Village editor"):
		check(demo.settlement_editor.opened and demo.settlement_editor.kind=="village","Village editor opens from Town without teleport")
		await capture("village")
		demo.settlement_editor.escape();await frames()
		if is_instance_valid(demo.settlement_editor):demo.settlement_editor.escape();await frames()
		check(demo.stage==stage and demo.run.location=="town" and not demo.suspended,"Village editor returns to prior Town, not Village")
	# The UI save callback, not a direct test reload, updates the actual
	# live stage. Place a passable plant to avoid moving the test character.
	if await enter_editor("Town editor"):
		var editor:Control=demo.settlement_editor
		var id:String=editor.model.place("Village_Nettles",0,at+Vector2(80,0))
		check(not id.is_empty(),"Place a native palette asset in the active town")
		editor._sync_map()
		editor._update_controls()
		var save:=find_button(editor,"Save")
		check(save!=null and not save.disabled,"Save enabled for changed map")
		if save!=null:save.pressed.emit()
		await frames()
		check(editor.saved_changes and not editor.model.dirty,"Real Save publishes local override")
		var leave:=find_button(editor,"Return")
		if leave!=null:leave.pressed.emit()
		await frames()
		check(demo.stage==stage and stage.native_layout.by_id.has(id) and not demo.suspended,"Save and Return refresh actual Town immediately in place")
		check(snapshot(stage)==people,"Live edit retains the exact resident identities")
		await capture("town-edited-play")
	if await enter_editor("Town editor"):
		var editor:Control=demo.settlement_editor
		var reset:=find_button(editor,"Reset map")
		if reset!=null:reset.pressed.emit()
		await frames()
		var restore:=find_button(editor,"Restore")
		check(restore!=null,"Reset map requires explicit confirmation")
		if restore!=null:restore.pressed.emit()
		await frames()
		var save:=find_button(editor,"Save")
		if save!=null:save.pressed.emit()
		await frames()
		var leave:=find_button(editor,"Return")
		if leave!=null:leave.pressed.emit()
		await frames()
		check(demo.stage==stage and stage.native_layout.objects.size()==Layout.read_raw("town",true).objects.size(),"Confirmed reset and save restore authored live town")
		check(not FileAccess.file_exists(Layout.override_path("town")),"Reset deletes only the isolated editor override")
	check(demo.inventory.backpack==inv and demo.inventory.gold==gold and demo.run.seed==42,"Editor navigation never mutates save equipment or seed")
	finish()
func finish()->void:
	Layout.edit_root=old_root
	Layout.invalidate("town");Layout.invalidate("village")
	print("Settlement editor Navigation: %d checks, %d failures"%[checks,failures])
	quit(failures)
