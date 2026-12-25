extends SceneTree
# Real physical input events through the expedition and current settlement maps.
const Travel=preload("res://travel_view.gd")
const World=preload("res://world_view.gd")
const Village=preload("res://village_view.gd")
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0
var demo
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames()->void:
	await process_frame
	await process_frame
func key(code:Key,pressed:bool,location:=KEY_LOCATION_UNSPECIFIED,chord:=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.keycode=code;event.location=location;event.pressed=pressed
	event.ctrl_pressed=chord or (code==KEY_CTRL and pressed)
	event.alt_pressed=code==KEY_ALT and pressed
	root.push_input(event,true)
func tap(code:Key,location:=KEY_LOCATION_UNSPECIFIED)->void:
	key(code,true,location);key(code,false,location)
func town()->void:
	demo._open_surface("town",Travel.service_position("jeweler"))
	await frames()
	demo.stage.set_process(false)
func run()->void:
	var original:=Bindings.bindings().duplicate(true)
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	demo=current_scene.active
	demo.store.directory="user://settlement-quick-exit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	var initial:Travel=demo.stage
	initial.set_process(false)
	# A distant real jeweler, not the gate, must still allow service click /
	# Space while ordinary Left Ctrl exits directly without entering it.
	initial.player=Travel.service_position("jeweler");initial._update_camera()
	check(initial._nearest_landmark().destination=="jeweler" and initial.player.distance_to(initial.landmarks[3].position)>initial.INTERACTION_RADIUS,"Town fixture is near a real shop and far from exit gate")
	key(KEY_CTRL,true,KEY_LOCATION_LEFT);await frames()
	check(demo.stage==initial and not initial.entry_pending,"Press alone never exits before standalone modifier release")
	key(KEY_Z,true,KEY_LOCATION_UNSPECIFIED,true);key(KEY_Z,false,KEY_LOCATION_UNSPECIFIED,true);key(KEY_CTRL,false,KEY_LOCATION_LEFT);await frames()
	check(demo.stage==initial and not demo.suspended,"Ctrl chord cancels settlement exit near a shop")
	tap(KEY_CTRL,KEY_LOCATION_RIGHT);await frames()
	check(demo.stage==initial,"Unbound Right Ctrl does not trigger the default Left Ctrl exit")
	tap(KEY_SPACE);await frames()
	check(demo.stage==initial and demo.suspended and demo.surface_service=="jeweler","Space retains ordinary nearby shop interaction")
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage==initial and demo.suspended and demo.surface_service=="jeweler","Ctrl cannot exit a suspended shop modal")
	demo._leave_supplies()
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage is World and demo.run.location=="world" and not demo.suspended and not is_instance_valid(demo.stage.prompt_layer),"Left Ctrl exits town directly from a shop approach, without entering it")
	if not demo.stage is World:Bindings.load_saved(original);quit(failures+1);return
	var normal_town_return:Vector2=demo.stage.player
	await town()
	var local:Travel=demo.stage
	local.player=local._safe_position(local.map_extent*.5);local._update_camera()
	check(local._nearest_landmark().is_empty(),"Town interior fixture has no nearby location")
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage is World and demo.stage.player==normal_town_return,"Ctrl exits empty town interior to the normal town world-map return")
	if not demo.stage is World:Bindings.load_saved(original);quit(failures+1);return
	var world:World=demo.stage
	var site:Dictionary=world.landmarks.filter(func(v):return v.kind=="village" and v.id!="east")[0]
	world.player=world.region.valid_arrival(site.position);world._update_camera()
	var return_at:=world.player
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage is Village and demo.run.village_world_return==return_at,"World Ctrl still enters a nearby village and preserves actual arrival")
	if not demo.stage is Village:Bindings.load_saved(original);quit(failures+1);return
	var village:Village=demo.stage
	village.set_process(false)
	village.player=village.landmarks[2].approach;village._update_camera()
	tap(KEY_F);await frames()
	check(demo.stage==village and demo.surface_service=="tavern" and demo.suspended,"F still enters a nearby village service")
	demo.escape();await frames()
	# Mounted departure still gathers the owned mount for overland travel.
	demo.run.horse_owned=true;village.set_horse_owned(true)
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage is World and demo.stage.player==return_at and demo.stage.uses_horse(),"Mounted Ctrl leaves village to exact original overland coordinate")
	if not demo.stage is World:Bindings.load_saved(original);quit(failures+1);return
	world=demo.stage
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	if not demo.stage is Village:check(false,"Mounted world Ctrl re-enters village");Bindings.load_saved(original);quit(failures+1);return
	village=demo.stage;village.set_process(false)
	# Entry may be tight around a gate; choose a legal open native point
	# near the Tavern, then use the real Q contextual mount interaction.
	village.player=village._safe_position(village.landmarks[2].approach,true,Vector2.RIGHT)
	village.facing=Vector2.RIGHT
	if not village.can_toggle_mount():
		for point:Vector2 in village.inhabitants.resident_spawns:
			village.player=village._safe_position(point,true,Vector2.RIGHT)
			if village.can_toggle_mount():break
	tap(KEY_Q);await frames()
	check(demo.stage==village and village.parked_mount.is_finite() and not village.uses_horse(),"Q still dismounts normally before quick exit")
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage is World and demo.stage.player==return_at and demo.stage.uses_horse() and not demo.run.has("settlement_mount"),"Dismounted Ctrl leaves village, retains horse ownership and return coordinate")
	# Explicit context remaps are left authoritative, and the shared
	# primary interaction's replacement key performs the same local exit.
	demo.run.horse_owned=false
	await town()
	check(Bindings.set_slot("interact",0,[KEY_ALT,KEY_LOCATION_LEFT]).is_empty(),"Primary interaction is remappable")
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage is Travel and not demo.stage is World and not demo.suspended,"Remapped former Ctrl no longer exits")
	tap(KEY_ALT,KEY_LOCATION_LEFT);await frames()
	check(demo.stage is World,"Remapped primary interaction exits the local settlement")
	Bindings.reset();await town()
	check(Bindings.set_slot("surface_interact",0,[KEY_CTRL,KEY_LOCATION_LEFT]).is_empty(),"Explicit surface Ctrl remap remains allowed")
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(demo.stage is Travel and not demo.stage is World and demo.surface_service=="jeweler" and demo.suspended,"Explicit surface-enter binding still overrides shared alias")
	Bindings.load_saved(original)
	print("Settlement quick exit audit: %d checks, %d failures"%[checks,failures])
	quit(failures)
