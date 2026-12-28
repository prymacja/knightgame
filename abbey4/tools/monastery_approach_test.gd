extends SceneTree
# Actual World gate, native outdoor movement, real Floor 1 and both return paths.
const World=preload("res://world_view.gd")
const Travel=preload("res://travel_view.gd")
const Store=preload("res://expedition/run_store.gd")
const Pop=preload("res://settlement_population.gd")
const Stinky=preload("res://stinky_status.gd")
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0
var demo
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func key(code:Key,pressed:bool,location:=KEY_LOCATION_UNSPECIFIED)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.keycode=code;event.location=location;event.pressed=pressed
	event.ctrl_pressed=code==KEY_CTRL and pressed
	root.push_input(event,true)
func tap(code:Key,location:=KEY_LOCATION_UNSPECIFIED)->void:
	key(code,true,location);key(code,false,location)
func motion(code:Key,pressed:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=pressed
	Input.parse_input_event(event)
func walk_toward(goal:Vector2,code:Key,max_frames:=300)->bool:
	var local=demo.stage
	motion(code,true)
	for i in max_frames:
		await process_frame
		if local.player.distance_to(goal)<42.:break
	motion(code,false)
	await process_frame
	return local.player.distance_to(goal)<70.
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.get_size()==Vector2i(1280,720) and not image.is_empty(),"Actual rendered monastery "+name+" at ordinary logical resolution")
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():image.save_png(args[0].path_join(name+".png"))
func population_ok(local:Travel)->bool:
	var population:=local.inhabitants
	if population==null or population.actors.size()!=12 or not population.ambient.actors.is_empty():return false
	var appearances:Dictionary={}
	for actor:Dictionary in population.actors:
		if actor.role!="leper" or actor.body!="leper" or actor.has("offer_id") or not actor.get("approach_state","").is_empty():return false
		if not local._scenery_clear(actor.position,actor.position) or not Stinky.active(actor):return false
		appearances[[actor.look.variant,actor.look.missing_side]]=true
	return appearances.size()>=2
func wait_floor()->bool:
	var until:=Time.get_ticks_msec()+60000
	while not demo._in_floor() or demo.loading_floor:
		if Time.get_ticks_msec()>=until:return false
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await process_frame
	return true
func run()->void:
	var old:=Bindings.bindings().duplicate(true);Bindings.reset()
	root.size=Vector2i(1280,720)
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames();demo=current_scene.active
	demo.store.directory="user://monastery-approach-"+str(Time.get_ticks_usec())
	# A regular committed world save, not a bypass of the actual gate.
	var saved:Dictionary=demo.store.new_run(1,42,{"name":"Monastery","cognomen":"The Brave"})
	saved.location="world";saved.world_version=4;saved.map_position=Vector2(1880,1660);saved.minutes=720.
	check(demo.store.save_run(saved)==OK,"Created isolated actual committed World save")
	demo._resume_slot(1);await frames()
	var world:World=demo.stage
	var origin:=world.player
	var inventory:=Store.export_inventory(demo.inventory)
	check(world._nearest_landmark().destination=="dungeon" and demo.run.floors.is_empty(),"Saved hero resumes beside the ordinary World monastery gate with no floor visit")
	tap(KEY_SPACE);await frames()
	var local:Travel=demo.stage
	check(demo.run.location=="monastery" and not demo._in_floor() and local.mode=="monastery" and local.player==local.native_layout.entry and demo.run.monastery_world_return==origin,"Actual World input enters the independent outdoor monastery, not Floor 1")
	if demo.run.location!="monastery":Bindings.load_saved(old);quit(failures+1);return
	local._populate_settlement(6427)
	check(population_ok(local) and demo.hire_offers.is_empty() and demo.dog_hire_offer.is_empty() and local.chatter==null and demo.run.floors.is_empty(),"Exactly twelve varied wandering Stinky lepers, no offers, generic town chatter or premade dungeon visits")
	check(demo.date_hud.visible and demo.day_night_dial.visible and not demo.floor_hud.visible and local.native_layout.ground_tiles.size()==6 and local.native_layout.objects.size()==90,"Shared outdoor native map, day/night, camera and date; no dungeon HUD")
	var gate:Vector2=local.landmarks[0].position
	var entry:Vector2=local.native_layout.entry
	var path_clear:=true
	for y in range(int(gate.y),int(entry.y)+1,8):
		path_clear=path_clear and local._scenery_clear(Vector2(gate.x,y),Vector2(gate.x,y),false,Vector2.UP)
	check(path_clear and gate.distance_to(entry)>Travel.INTERACTION_RADIUS*5.,"Physical clear approach exceeds five interaction radii")
	await capture("arrival")
	# Zoom uses the same discrete local map controls and actual visible labels.
	local._change_settlement_zoom(-1)
	check(local.settlement_zoom==.5 and local.settlement_labels().any(func(v):return v.marker.destination=="dungeon_entry"),"Wide view shows the real ruined sanctuary and distant entrance label")
	await capture("wide")
	local._change_settlement_zoom(1)
	var start:=local.player
	motion(KEY_W,true)
	for i in 48:await process_frame
	motion(KEY_W,false);await frames()
	check(local.player.y<start.y-100 and local.player.distance_to(gate)>Travel.INTERACTION_RADIUS and local.player.distance_to(local.landmarks[1].position)>Travel.INTERACTION_RADIUS,"Actual keyboard moves up the footpath between the two reach zones")
	tap(KEY_SPACE);tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage==local and demo.run.floors.is_empty() and not demo.loading_floor,"No remote entry or accidental Ctrl exit away from either gate")
	var mid:=local.player
	check(demo.checkpoint() and demo.store.load_slot(1).map_position==mid,"Checkpoint preserves exact outdoor position")
	demo._resume_slot(1);await frames();local=demo.stage
	check(local.mode=="monastery" and local.player==mid and population_ok(local) and demo.run.monastery_world_return==origin and demo.run.floors.is_empty() and Store.export_inventory(demo.inventory)==inventory,"Save/resume restores Floor 0, inventory, World return and a new valid leper roster")
	check(await walk_toward(gate,KEY_W),"Actual keyboard can walk all the way to the dungeon doorway")
	await capture("doorway")
	var old_directory:String=demo.store.directory
	demo.store.directory=old_directory.path_join("run_1.cfg")
	tap(KEY_SPACE);await frames()
	check(demo.stage==local and not demo.loading_floor and demo.run.floors.is_empty(),"Failed pre-entry checkpoint cannot discard the outdoor stage")
	demo.store.directory=old_directory
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	var entered:=await wait_floor()
	check(entered and demo.run.depth==0 and demo.run.max_depth==1 and demo.run.location=="floor" and demo.run.floors.has(0),"Local gate alone enters actual Floor 1, with normal depth, seed and state")
	if not entered:Bindings.load_saved(old);quit(failures+1);return
	var floor_stage=demo.stage
	var authoritative_seed:int=floor_stage.floor_seed()
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.run.location=="monastery" and demo.stage.player==gate and demo.run.monastery_world_return==origin and demo.run.floors.has(0),"Actual ascending stairs return to the local sanctuary doorway, preserving dungeon progress")
	local=demo.stage
	if demo.run.location!="monastery":Bindings.load_saved(old);quit(failures+1);return
	check(await walk_toward(local.landmarks[1].position,KEY_S),"Actual movement returns to the monastery boundary")
	tap(KEY_SPACE);await frames()
	check(demo.stage is World and demo.stage.player==origin and demo.run.floors.has(0) and demo.run.max_depth==1,"Local path returns exact previous World coordinates without resetting floor progress")
	# An old save that was directly inside the dungeon remains readable,
	# and its original exit does not demand a new migration/visit.
	demo.run.erase("monastery_world_return")
	demo._enter_floor(0,"entry")
	check(demo.stage.floor_seed()==authoritative_seed and demo.run.floors.has(0),"Existing floor remains exact after the outdoor visit")
	demo._interact()
	check(demo.stage is World and demo.run.location=="world","Legacy/admin-direct floor ascent retains original World route")
	Bindings.load_saved(old)
	print("Monastery approach audit: ",checks," checks, ",failures," failures")
	quit(failures)
