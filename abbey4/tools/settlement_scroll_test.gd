extends SceneTree
# Real expedition local maps, native camera/click coordinates and saved returns.
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
const World=preload("res://world_view.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func snap(label:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await frames()
	await RenderingServer.frame_post_draw
	var path:=OS.get_temp_dir().path_join("settlement-scroll-"+label+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Actual view "+label)
func walk(stage:Travel,key:Key,seconds:float)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	Input.parse_input_event(event)
	for i in roundi(seconds*60.):stage._process(1./60.)
	event=event.duplicate()
	event.pressed=false
	Input.parse_input_event(event)
func tap(key:Key)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	root.push_input(event,true)
	event.pressed=false
	root.push_input(event,true)
func layout(stage:Travel,label:String)->void:
	check(stage.map_extent==Travel.MAP_SIZE*2.,label+" expands both dimensions, retaining native pixel pitch")
	check(stage.inhabitants.actors.size()==(20 if stage is Village else 35),label+" exact resident count")
	check(stage.inhabitants.actors.all(func(a):return not stage.inhabitants._blocked(a.position)),label+" all resident feet clear")
	check(stage._settlement_scenery().size()>8,label+" dispersed simple buildings")
	var old:=stage.player
	stage.player=Vector2(1850,1010)
	stage._update_camera()
	check(stage.camera_offset==Vector2(1210,650),label+" camera follows both axes exactly")
	stage.player=Vector2(2510,1340)
	stage._update_camera()
	check(stage.camera_offset==Travel.MAP_SIZE,label+" far camera clamps without exposing void")
	stage.player=old
	stage._update_camera()
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://settlement-scroll-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.run.minutes=720.
	demo._update_hud()
	var town:Travel=demo.stage
	town.set_process(false)
	layout(town,"Town")
	check(town.landmarks.size()==13 and town.landmarks.map(func(v):return v.destination)==["shop","supplies","tavern","world","weaponsmith","tailor","saddler","jeweler","apothecary","chandler","general_goods","cathedral","hospital"],"All Town service markers and original indices registered")
	check(town.landmarks.filter(func(v):return v.destination!="world").all(func(v):return town._building_clear(Travel.service_position(v.destination),Travel.service_position(v.destination))),"All service approaches are open")
	await snap("town-entry")
	# Walking through a simple house is blocked, but entrance apron is accessible.
	town.player=Travel.service_position("weaponsmith")
	var at:=town.player
	town._move_settlement_player(at-Vector2(0,200))
	check(town.player.y>town.landmarks[4].position.y-20 and town._building_clear(town.player,town.player),"Actual swept movement cannot enter building")
	town.player=Vector2(1340,525)
	walk(town,KEY_D,1.8)
	check(town.player.x>1650 and town.camera_offset.x>900,"Actual keyboard moves and scrolls the town horizontally")
	town.player=Vector2(2300,850)
	walk(town,KEY_S,1.2)
	check(town.player.y>1060 and town.camera_offset.y>700-10,"Actual keyboard moves and scrolls the town vertically")
	town.player=Travel.service_position("hospital")
	town._update_camera()
	await snap("town-civic")
	town.player=Travel.service_position("jeweler")
	town._update_camera()
	await snap("town-trade")
	# Native click world transform on a far service marker. Capture signal
	# without invoking yet-unintegrated service menu routing.
	var received:Array[String]=[]
	town.navigate.disconnect(demo._queue_travel)
	town.navigate.connect(func(id:String):received.append(id))
	var mouse:=InputEventMouseButton.new()
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.pressed=true
	var local:Vector2=(town.landmarks[7].position-town.camera_offset)*town.size/Travel.MAP_SIZE
	mouse.position=town.get_global_transform_with_canvas()*local
	mouse.global_position=mouse.position
	town._unhandled_input(mouse)
	check(received==["jeweler"],"Scrolled pointer click translates back to actual service world position")
	town.clear_pending_entry()
	# Direct resume must start at the correct camera before the first update.
	demo._open_surface("town",Vector2(1810,1000))
	await frames()
	check(demo.stage.player==Vector2(1810,1000) and demo.stage.camera_offset==Vector2(1170,640),"Far settlement restoration begins on the right camera")
	demo._travel("world")
	await frames()
	var world:World=demo.stage
	var site:Dictionary=world.landmarks.filter(func(v):return v.kind=="village" and v.id!="east")[0]
	world.player=world.region.valid_arrival(site.position)
	var return_at:Vector2=world.player
	demo._travel(site.destination)
	await frames()
	var village:Village=demo.stage
	village.set_process(false)
	layout(village,"Village")
	await snap("village-entry")
	village.player=Vector2(1780,850)
	village._update_camera()
	await snap("village-far")
	village.player=village.landmarks[1].position
	tap(KEY_SPACE)
	await frames()
	check(demo.stage is World and demo.stage.player==return_at,"Village exit restores exact original overland coordinate")
	# Explicitly select Village D using its ordinary Navigation ID.
	world=demo.stage
	var east:Dictionary=world.landmarks.filter(func(v):return v.kind=="village" and v.id=="east")[0]
	world.player=east.position
	demo._travel(east.destination)
	await frames()
	check(demo.stage is Village and demo.stage.is_leper_testing() and demo.stage.inhabitants.actors.size()==20 and demo.stage.inhabitants.actors.all(func(a):return a.role=="leper"),"Village D still owns its 20 dedicated test lepers")
	print("Settlement scrolling audit: %d checks, %d failures"%[checks,failures])
	quit(failures)
