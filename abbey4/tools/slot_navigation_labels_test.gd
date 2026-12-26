extends SceneTree
# Actual GameFlow entry and selected slot callbacks; real Navigation menu.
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

func point(p:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.position=p;event.global_position=p
	root.push_input(event,true)

func mouse(p:Vector2,held:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT;event.position=p;event.global_position=p;event.pressed=held
	root.push_input(event,true)

func click(p:Vector2)->void:
	point(p)
	mouse(p,true);mouse(p,false)

func capture(name:String)->void:
	if graphical:root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("pause-slot-dropdown-"+name+".png"))

func labels(parent:Node)->Array[String]:
	var result:Array[String]=[]
	for child in parent.find_children("*","Button",true,false):
		if child.visible:result.append(child.text)
	return result

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	flow=current_scene
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory="user://pause-slot-dropdown-"+str(Time.get_ticks_usec())
	demo._show_slots()
	await frames()
	check(labels(demo.dialog)==["New expedition","New expedition","New expedition","Main Menu"],"All empty run choices omit slot-number captions")
	capture("empty-slots")
	# Clicking the second visually identical choice must preserve its
	# original file/slot callback rather than falling back to slot one.
	var options:Array=demo.dialog.find_children("*","Button",true,false)
	click(options[1].get_global_rect().get_center())
	await frames()
	check(demo.selected_slot==2 and demo.stage.expedition_setup,"Actual second New expedition opens Creator for slot two")
	demo.seed_text="42"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo._start_run()
	await frames()
	demo._show_slots()
	await frames()
	check(labels(demo.dialog)==["New expedition","Resume Martin The Brave   |   Seed 42","New expedition","Main Menu"],"Saved slot displays identity and seed only, with unchanged order")
	capture("saved-slots")
	options=demo.dialog.find_children("*","Button",true,false)
	click(options[1].get_global_rect().get_center())
	await frames()
	check(demo.run.slot==2 and demo.run.seed==42,"Actual second Resume retains correct saved slot")
	demo._show_pause()
	demo._open_settings(true)
	await frames()
	var nav:Control=flow.tuning.tabs.get_child(flow.tuning.teleport_tab)
	var nav_labels:=labels(nav)
	check(["Character Creator","World Map","Town","Village D","World Map editor","Town editor","Village editor"].all(func(name):return name in nav_labels),"Navigation retains generic destinations and editor")
	check(["Armorer","Provisioner","Tavern","Weaponsmith","Tailor","Saddler","Jeweler","Apothecary","Chandler","General Goods","Cathedral","Hospital","Cloister"].all(func(name):return name not in nav_labels),"Navigation omits every individual service location")
	check(nav_labels.any(func(name):return name.contains("Floor 1")) and nav_labels.any(func(name):return name.contains("Boss-1")),"Navigation retains dungeon floors and boss destination")
	capture("navigation")
	print("Slot and Navigation labels audit: ",checks," checks, failures ",failures)
	quit(failures)
