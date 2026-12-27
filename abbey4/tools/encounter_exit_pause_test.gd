extends SceneTree
# Drive the actual Game Demo input path and standard pause panel. No player
# slot is overwritten. On Dummy, check the audio pause state and frozen
# timers; with a real driver additionally check active native voice pause.
const Bindings=preload("res://input_bindings.gd")
const Picker=preload("res://tools/encounter_picker_input.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func key_event(code:Key,down:bool,location:=KEY_LOCATION_UNSPECIFIED,chord:=false)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code;e.keycode=code;e.location=location;e.pressed=down
	e.ctrl_pressed=chord or (code==KEY_CTRL and down)
	root.push_input(e,true)
func tap(code:Key,location:=KEY_LOCATION_UNSPECIFIED)->void:
	key_event(code,true,location);key_event(code,false,location)
func button(demo,words:String)->Button:
	if is_instance_valid(demo.dialog):
		for child:Node in demo.dialog.find_children("*","Button",true,false):
			if child.text==words:return child
	return null
func click_button(demo,words:String)->void:
	await frames()
	var target:=button(demo,words)
	if target!=null:
		var e:=InputEventMouseMotion.new()
		e.position=target.get_global_rect().get_center();e.global_position=e.position
		root.push_input(e,true)
	Picker.click(root,demo,words)
	await frames()
func pause_timers(sound)->Array:
	return [sound.refresh,sound.detail_wait,sound.deep_wait,sound.cough_wait,sound.breath_wait,sound.heartbeat_requests,sound.animal_tick,sound.workshop_wait]
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args():return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("encounter-exit-"+name+".png"))
func run()->void:
	var old:=Bindings.bindings().duplicate(true)
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	var sound=flow._soundscape
	check(not sound.ambient_paused,"Title remains audible; it is not a game pause")
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://encounter-exit-pause-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	var town=demo.stage
	var town_id:int=town.get_instance_id()
	# Exercise the real AudioStreamPlayer API even on Dummy with an entirely
	# silent looping PCM witness; on an audible renderer use live bed voices.
	var witness:Array[AudioStreamPlayer]=[]
	var ui_voice:AudioStreamPlayer
	if not sound.audio_output:
		var silence:=AudioStreamWAV.new()
		var bytes:=PackedByteArray();bytes.resize(16384)
		silence.data=bytes
		silence.mix_rate=8192
		silence.loop_mode=AudioStreamWAV.LOOP_FORWARD
		silence.loop_end=16384
		var bed:AudioStreamPlayer=sound.beds.day
		var ambient_voice:AudioStreamPlayer=sound.pool[0]
		ui_voice=sound.pool[1]
		ambient_voice.set_meta("ambient_voice",true)
		ui_voice.set_meta("ambient_voice",false)
		witness=[bed,ambient_voice]
		for voice:AudioStreamPlayer in witness+[ui_voice]:
			voice.stream=silence
			voice.volume_db=-18.
			voice.play()
		await frames()
	else:
		await frames(9)
		for voice:AudioStreamPlayer in sound.beds.values():
			if voice.playing:witness.append(voice)
	tap(KEY_ESCAPE)
	await frames()
	check(demo.suspended and button(demo,"Continue")!=null and sound.ambient_paused,"Actual Escape pauses both game and ambient playback")
	var frozen:=pause_timers(sound)
	sound._process(0.7)
	check(pause_timers(sound)==frozen,"Pause freezes ambient detail cadence and mix/fade timers")
	check(not witness.is_empty() and witness.all(func(voice):return voice.stream_paused),"Native active environment players receive exact stream pause, not just gain reduction")
	if ui_voice!=null:check(ui_voice.playing and not ui_voice.stream_paused,"UI playback remains independent of ambient pause")
	await click_button(demo,"Continue")
	check(not sound.ambient_paused and not demo.suspended and demo.stage.get_instance_id()==town_id,"Continue resumes same game and ambient beds")
	check(witness.all(func(voice):return not voice.stream_paused),"Continue releases native stream pause on those same players")
	if ui_voice!=null:
		for voice:AudioStreamPlayer in witness+[ui_voice]:
			voice.stop();voice.stream=null;voice.remove_meta("ambient_voice")
		await frames(12)
	flow._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(demo.suspended and sound.ambient_paused and button(demo,"Continue")!=null,"Focus loss synchronously pauses ambience and standard game panel")
	flow._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(sound.ambient_paused and demo.suspended,"Focus regain never auto-resumes")
	await click_button(demo,"Continue")
	tap(KEY_E);await frames()
	check(flow.equipment_visible() and demo.suspended and sound.ambient_paused,"Actual Equipment overlay pauses the game ambience")
	tap(KEY_ESCAPE);await frames()
	check(not flow.equipment_visible() and not demo.suspended and not sound.ambient_paused,"Closing Equipment restores active audio")
	demo._show_town_service("tavern")
	await frames(9)
	check(demo.suspended and demo.surface_service=="tavern" and not sound.ambient_paused,"Active Tavern has its own ambience rather than gameplay-pause silence")
	tap(KEY_ESCAPE);await frames()
	if demo.run.is_empty():Bindings.load_saved(old);quit(failures+1);return
	demo._open_surface("world")
	await frames()
	var world=demo.stage
	var origin:Vector2=world.player
	world.facing=Vector2.RIGHT;world.zoom=2
	world._update_camera()
	var floors:Dictionary=demo.run.floors.duplicate(true)
	var depth:int=demo.run.depth
	tap(KEY_V);await frames()
	check(Picker.click(root,demo),"Actual wilderness picker opens from the world")
	await Picker.wait_for_encounter(demo)
	await frames()
	check(demo._in_encounter(),"Selected real combat encounter")
	if not demo._in_encounter():Bindings.load_saved(old);quit(failures+1);return
	var stage=demo.stage
	stage.set_physics_process(false)
	var encounter_id:int=stage.get_instance_id()
	var encounter_seed:int=demo.run.encounter.seed
	check(not stage.is_calm(),"Hostile encounter cannot leave before defeat")
	tap(KEY_CTRL,KEY_LOCATION_RIGHT);await frames()
	check(not demo.suspended and not is_instance_valid(demo.dialog),"Right Ctrl is not the default interaction")
	key_event(KEY_CTRL,true,KEY_LOCATION_LEFT)
	await frames()
	check(not demo.suspended,"Holding Ctrl alone does not open the panel before release")
	key_event(KEY_Z,true,KEY_LOCATION_UNSPECIFIED,true);key_event(KEY_Z,false,KEY_LOCATION_UNSPECIFIED,true)
	key_event(KEY_CTRL,false,KEY_LOCATION_LEFT)
	await frames()
	check(not demo.suspended,"Ctrl chord is not an encounter exit tap")
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	var leave:=button(demo,"Exit to Map")
	var stay:=button(demo,"Return")
	check(leave!=null and stay!=null and leave.disabled and demo.suspended and stage.paused and sound.ambient_paused,"Alert encounter Ctrl opens paused two-choice dialog with exit disabled")
	await capture("alert")
	await click_button(demo,"Exit to Map")
	check(demo._in_encounter() and demo.suspended and demo.stage.get_instance_id()==encounter_id,"Disabled exit cannot bypass hostile safety gate")
	await click_button(demo,"Return")
	check(not demo.suspended and not stage.paused and not sound.ambient_paused and stage.get_instance_id()==encounter_id and demo.run.encounter.seed==encounter_seed,"Return resumes exact encounter, not a reroll")
	tap(KEY_C);await frames()
	check(not is_instance_valid(demo.surface_camp),"Alert remains unable to camp")
	check(Bindings.set_slot("interact",0,[KEY_G,0]).is_empty(),"Physical remap accepted")
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(not demo.suspended,"Former Ctrl no longer invokes remapped interaction")
	tap(KEY_G);await frames()
	check(demo.suspended and button(demo,"Return")!=null,"Remapped interaction invokes encounter panel")
	tap(KEY_ESCAPE);await frames()
	check(not demo.suspended and not stage.paused,"Escape cancels exit panel without leaving")
	Bindings.reset()
	for foe in stage.enemies.duplicate():
		foe.hp=0.
		stage._finish_enemy_death(foe,Vector2.RIGHT)
	await frames()
	check(stage.is_calm(),"Normal death hooks clear hostile group")
	var drops:Array=stage.loot_marker_records()
	check(not drops.is_empty(),"Defeated encounter retains loot")
	if not drops.is_empty():
		var marker:Dictionary=drops[0]
		stage.player=marker.position
		var hint:Dictionary=demo.interaction_prompt()
		check(hint.get("kind","")=="loot","Reachable loot retains priority over exit")
		tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
		check(not is_instance_valid(demo.dialog) and stage.loot_marker_records().all(func(drop):return drop.id!=marker.id),"Ctrl Loot All still claims actual nearby drop")
	# Move to a clear site not containing loot. User can deliberately leave
	# unclaimed corpses/props behind, but no distant reward is granted.
	var retreat:=Vector2.INF
	var center:Vector2=stage.plan.bounds.get_center()
	for x in range(-150,151,30):
		for y in range(-150,151,30):
			var at:=center+Vector2(x,y)
			if stage._actor_position_clear(at,11.) and stage.dropped_loot().all(func(d):return d.position.distance_to(at)>64.):retreat=at;break
		if retreat.is_finite():break
	check(retreat.is_finite(),"Calm exit has an ordinary remote ground witness")
	if not retreat.is_finite():Bindings.load_saved(old);quit(failures+1);return
	stage.player=retreat
	tap(KEY_CTRL,KEY_LOCATION_LEFT);await frames()
	check(button(demo,"Exit to Map")!=null and not button(demo,"Exit to Map").disabled and sound.ambient_paused,"Calm exit requires explicit confirmation from anywhere")
	await capture("calm")
	var save_directory:String=demo.store.directory
	demo.store.directory=save_directory.path_join("run_%d.cfg"%demo.run.slot)
	await click_button(demo,"Exit to Map")
	check(demo._in_encounter() and demo.suspended and demo.stage.get_instance_id()==encounter_id and button(demo,"Return")!=null,"Failed checkpoint keeps encounter and confirmation intact")
	demo.store.directory=save_directory
	await click_button(demo,"Exit to Map")
	check(demo.run.location=="world" and not demo.run.has("encounter") and demo.stage.player==origin and demo.stage.zoom==2 and demo.stage.facing==Vector2.RIGHT,"Confirmed exit restores exact World return position, direction and zoom")
	check(demo.run.depth==depth and demo.run.floors==floors and not sound.ambient_paused,"Exit only clears encounter and resumes overworld ambience")
	Bindings.load_saved(old)
	print("Encounter exit and ambient pause audit: ",checks," checks, ",failures," failures")
	quit(failures)
