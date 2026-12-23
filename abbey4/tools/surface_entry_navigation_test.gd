extends SceneTree
# Real keyboard events, the real expedition and actual Navigation signals.
const World=preload("res://world_view.gd")
const Village=preload("res://village_view.gd")
const Travel=preload("res://travel_view.gd")
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0
var flow
var demo

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func frames()->void:
	await process_frame
	await process_frame

func key(code:Key,pressed:bool,location:=KEY_LOCATION_UNSPECIFIED,chord:=false)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.location=location
	e.ctrl_pressed=chord or (code==KEY_CTRL and pressed)
	e.pressed=pressed
	root.push_input(e,true)

func tap(code:Key,location:=KEY_LOCATION_UNSPECIFIED)->void:
	key(code,true,location)
	key(code,false,location)

func go_near(index:int)->void:
	demo.stage.player=demo.stage.landmarks[index].position
	if demo.stage is World:demo.stage._update_camera()

func labels(node:Node)->Array[String]:
	var result:Array[String]=[]
	if node is Label or node is Button:result.append(node.text)
	for child in node.get_children():result.append_array(labels(child))
	return result

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_temp_dir().path_join("knightgame-"+name+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Finished actual screenshot: "+name)
	print("CAPTURE ",path)

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	flow=current_scene
	var original:=Bindings.bindings().duplicate(true)
	Bindings.reset()
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory="user://surface-entry-admin-audit"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	await frames()
	if not demo.stage is Travel or demo.stage is World:demo._open_surface("town",Vector2(416,480))
	demo.inventory.gold=100
	# SPACE -> armorer; same stage map is frozen under provisioner-style modal.
	go_near(0)
	var same_town:Node=demo.stage
	var original_at:Vector2=demo.stage.player
	tap(KEY_SPACE)
	await frames()
	check(demo.stage==same_town and demo.surface_service=="armorer" and demo.suspended and not is_instance_valid(demo.stage.prompt_layer),"Space enters armorer directly over original town")
	check(demo.armorer_buttons.has("reinforced_helm") and demo.armorer_buttons.reinforced_helm.text=="5 gold","Armorer displays bare gold price")
	check(labels(demo.dialog).all(func(t:String):return not t.contains("Buy for")),"Armorer contains no old Buy for wording")
	await capture("armorer-finished")
	demo.armorer_buttons.reinforced_helm.pressed.emit()
	await frames()
	check(demo.inventory.owns("reinforced_helm") and demo.inventory.gold==95,"Ordinary price button purchases and persists equipment")
	check(demo.store.load_slot(demo.run.slot).inventory.gold==95,"Shop checkpoint retains spend")
	demo._leave_supplies()
	check(demo.stage==same_town and demo.stage.player==original_at and not demo.suspended,"Back returns to exact shop approach position")
	# Enter -> provisioner; exclude potion and direct lantern refill only.
	go_near(1)
	tap(KEY_ENTER)
	await frames()
	check(demo.surface_service=="supplies" and not is_instance_valid(demo.stage.prompt_layer),"Enter opens provisioner immediately")
	check(labels(demo.dialog).all(func(t:String):return not t.contains("Buy Potion") and not t.contains("Refill Lantern")),"No potion or refill purchase rows")
	await capture("provisioner-finished")
	demo._leave_supplies()
	if "--shops-only" in OS.get_cmdline_user_args():
		Bindings.load_saved(original)
		print("Shop render audit: ",checks," checks, failures ",failures)
		quit(failures)
		return
	go_near(2)
	tap(KEY_F)
	await frames()
	check(demo.surface_service=="tavern","F opens tavern immediately")
	demo.escape()
	go_near(3)
	tap(KEY_Q)
	await frames()
	check(demo.stage is World and not is_instance_valid(demo.stage.prompt_layer),"Q exits town directly")
	if not demo.stage is World:quit(failures+1);return
	var village:Dictionary=demo.stage.landmarks.filter(func(site):return site.kind=="village")[0]
	demo.stage.player=village.position
	demo.stage._update_camera()
	# The standalone Left Ctrl activates on release; chords are cancelled.
	key(KEY_CTRL,true,KEY_LOCATION_LEFT)
	key(KEY_Z,true,KEY_LOCATION_UNSPECIFIED,true)
	key(KEY_Z,false,KEY_LOCATION_UNSPECIFIED,true)
	key(KEY_CTRL,false,KEY_LOCATION_LEFT)
	await frames()
	check(demo.stage is World,"Ctrl chord does not enter a location")
	tap(KEY_CTRL,KEY_LOCATION_LEFT)
	await frames()
	check(demo.stage is Village and demo.run.village_world_return==village.position and not is_instance_valid(demo.stage.prompt_layer),"Left Ctrl directly enters nearby village")
	if not demo.stage is Village:quit(failures+1);return
	go_near(1)
	tap(KEY_Q)
	await frames()
	check(demo.stage is World and demo.stage.player==village.position,"Village exit restores world position immediately")
	check(Bindings.set_slot("surface_interact",0,[KEY_CTRL,KEY_LOCATION_LEFT]).is_empty(),"Explicit surface Ctrl remap is allowed alongside floor interaction")
	tap(KEY_CTRL,KEY_LOCATION_LEFT)
	await frames()
	check(demo.stage is Village,"Explicit modifier remap enters on standalone release")
	if demo.stage is Village:
		go_near(1)
		tap(KEY_Q)
		await frames()
	Bindings.reset()
	# Real admin navigation within a live (not cleared) encounter.
	demo.stage.zoom=2
	demo.stage.facing=Vector2.LEFT
	demo.stage._update_camera()
	var return_at:Vector2=demo.stage.player
	demo._start_wilderness()
	await frames()
	check(demo._in_encounter(),"Combat encounter entered")
	if not demo._in_encounter():quit(failures+1);return
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.hp=73.
	var prior_gold:int=demo.inventory.gold
	var prior_floors:Dictionary=demo.run.floors.duplicate(true)
	check(not stage.is_calm(),"Encounter remains uncleared")
	demo._show_pause()
	demo._open_settings(true)
	await frames()
	check(flow.tuning.visible and flow.tuning.tabs.current_tab==flow.tuning.teleport_tab,"Real Navigation tab opens from active encounter")
	flow.tuning.navigate.emit("world")
	await frames()
	check(demo.stage is World and not demo.run.has("encounter") and demo.stage.player==return_at and demo.stage.zoom==2 and demo.stage.facing==Vector2.LEFT,"Navigation returns directly to world with recorded coordinates and no orphan encounter")
	check(demo.run.hp==73 and demo.inventory.gold==prior_gold and demo.run.floors==prior_floors,"Admin escape preserves live health, inventory and dungeon ledger")
	if not demo.stage is World:quit(failures+1);return
	demo._start_wilderness()
	await frames()
	check(demo._in_encounter(),"Second encounter enters normally")
	demo._show_pause()
	demo._open_settings(true)
	flow.tuning.navigate.emit("floor:2")
	var deadline:=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<deadline and (demo.loading_floor or demo._in_encounter()):
		await process_frame
	check(demo.run.location=="floor" and demo.run.depth==1 and not demo.run.has("encounter") and not flow.tuning.visible,"Admin Navigation to a dungeon floor works from encounter")
	Bindings.load_saved(original)
	print("Direct entry and Navigation audit: ",checks," checks, failures ",failures)
	quit(failures)
