extends SceneTree

var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func frames()->void:
	await process_frame
	await process_frame

func click(control:Control)->void:
	var at:=control.get_global_transform_with_canvas()*(control.size*.5)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=at
		event.global_position=at
		root.push_input(event,true)

func set_god(tuning,on:bool)->void:
	tuning.show_settings()
	for index in tuning.tabs.get_tab_count():
		if tuning.tabs.get_tab_title(index)=="Admin Commands":
			tuning.tabs.current_tab=index
			break
	await frames()
	if tuning.values.godmode!=on:
		click(tuning.god_button)
		await frames()
	check(tuning.god_button.button_pressed==on and tuning.values.godmode==on,"Actual toggling changes live God mode to "+str(on))
	tuning.hide()

func examine(stage,host,tuning)->void:
	stage.set_physics_process(false)
	stage.pause_game()
	if stage.enemies.is_empty():
		stage.spawn_random("penitent",true)
	var foe=stage.enemies[0]
	await set_god(tuning,true)
	check(stage.god_mode(),"Stage honours shared God mode")
	stage.hp=100
	stage.stamina=100.
	stage.stamina_cap=62.
	stage.guard=false
	stage.invulnerable=0.
	stage._apply_hit_damage(120.,Vector2.RIGHT,foe)
	check(stage.hp==100 and stage.phase!=stage.Phase.DEAD,"Unblocked real hit never depletes health")
	stage.attack_queue=1.
	stage.dodge_queue=1.
	stage.swing=0.
	stage.broken=0.
	stage.dodge=0.
	stage._knight(1./60.,Vector2.ZERO,false)
	check(stage.stamina==100. and stage.stamina_cap==100.,"Queued attack and dodge never deplete stamina")
	if host!=null:
		host.run.minutes+=1440.*2
		host._update_floor_status()
		check(stage.stamina_cap==100. and stage.stamina==100.,"Hunger and fatigue cannot deplete God mode stamina")
		check(host.checkpoint() and host.run.stamina==100. and host.run.hp==100,"Saved expedition retains protected vitals")
	await set_god(tuning,false)
	check(not stage.god_mode(),"Disabling the setting restores normal combat")
	# The God-mode stamina check launches an actual jump. Turning God mode
	# off while airborne does not remove the independently granted i-frames.
	check(stage.dodge>0.,"God-mode stamina witness really launched a jump")
	stage.hp=100
	stage.invulnerable=0.
	stage.guard=false
	stage._apply_hit_damage(24.,Vector2.RIGHT,foe)
	check(stage.hp==100,"Disabling God mode in flight preserves jump immunity")
	for i in 90:
		if stage.dodge<=0.:break
		stage._knight(1./60.,Vector2.ZERO,false)
	check(stage.dodge<=0.,"Actual landing completes independently of the God setting")
	stage.invulnerable=0.
	stage._apply_hit_damage(24.,Vector2.RIGHT,foe)
	check(stage.hp<100,"Real hit depletes health once disabled")
	stage.stamina=100.
	stage.stamina_cap=100.
	stage.swing=0.
	stage.dodge=0.
	stage.broken=0.
	stage.attack_linger_frames_left=0
	stage.dodge_queue=1.
	stage.attack_queue=0.
	stage._knight(1./60.,Vector2.ZERO,false)
	check(stage.stamina<100.,"Normal stamina cost returns once disabled")
	if host!=null:
		host._update_floor_status()
		check(stage.stamina_cap<100.,"Ordinary fatigue cap returns once disabled")

func check_defaults()->void:
	var fixture:="user://god-mode-default-%s.json"%Time.get_ticks_usec()
	var settings=preload("res://tuning.gd").new()
	settings.path=fixture
	root.add_child(settings)
	await frames()
	check(not settings.values.godmode and not settings.god_button.button_pressed,"Missing settings default to ordinary combat")
	settings.queue_free()
	await frames()
	var file:=FileAccess.open(fixture,FileAccess.WRITE)
	check(file!=null,"Temporary saved-setting fixture opened")
	if file==null:return
	file.store_string('{"godmode":true}')
	file.close()
	settings=preload("res://tuning.gd").new()
	settings.path=fixture
	root.add_child(settings)
	await frames()
	check(settings.values.godmode and settings.god_button.button_pressed,"Explicitly saved God mode remains enabled")
	for child in settings.settings_actions.get_children():
		if child is Button and child.text=="Reset defaults":
			child.pressed.emit()
			break
	check(not settings.values.godmode and not settings.god_button.button_pressed,"Reset defaults disables God mode in both model and button")
	settings.queue_free()
	await frames()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture))

func _initialize()->void:
	await check_defaults()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("dungeon")
	await frames()
	await examine(flow.active,null,flow.tuning)
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://god-mode-audit"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+20000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:
		await process_frame
	check(demo._in_floor(),"Actual Game Demo floor loaded")
	if demo._in_floor():
		demo.pause_stage()
		await examine(demo.stage,demo,flow.tuning)
		# The live toggle stays the same on floor navigation.
		await set_god(flow.tuning,true)
		demo._enter_floor(1)
		deadline=Time.get_ticks_msec()+20000
		while demo.loading_floor and Time.get_ticks_msec()<deadline:
			await process_frame
		check(demo._in_floor() and demo.stage.god_mode(),"God mode persists on next dungeon floor")
	print("God mode audit: ",checks," checks; failures ",failures)
	quit(failures)
