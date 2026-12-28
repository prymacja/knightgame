extends SceneTree
## Drive the real entry point without preloading the scene under test, and
## report descriptive process-local timings rather than a CPU-specific threshold.
var checks:=0
var failures:=0
var previous:=0
const FLOOR:="res://expedition/floor.tscn"
const ARENA:="res://abbey.tscn"
func check(ok:bool,words:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",words)
	if not ok:failures+=1
func mark(phase:String)->void:
	var now:=Time.get_ticks_msec()
	print("Startup timing: ",phase," ",now-previous," ms; process ",now," ms")
	previous=now
func frame()->void:
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(label:String)->void:
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("abbey-startup-"+label+".png"))
func click(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	for held in [true,false]:
		var button:=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT
		button.position=at
		button.global_position=at
		button.pressed=held
		root.push_input(button,true)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	mark("engine")
	var packed:PackedScene=load("res://game_flow.tscn")
	mark("load launcher")
	var flow:=packed.instantiate()
	root.add_child(flow)
	current_scene=flow
	await frame()
	mark("first menu")
	check(is_instance_valid(flow.tuning.main_button) and flow.tuning.main_button.is_visible_in_tree() and flow.active==null,"The first actual rendered menu has a usable Play button without an active game")
	check(flow.shared_weather==null and not ResourceLoader.has_cached(FLOOR) and not ResourceLoader.has_cached(ARENA),"The launcher has loaded neither combat scene nor auxiliary weather renderer")
	check(not ResourceLoader.has_cached("res://arms_catalog.res") and not ResourceLoader.has_cached("res://art/heraldry/catalog_metadata.res"),"The title loads neither historical crest pixels nor unused runtime catalog metadata")
	check(flow.tuning.spawn_cells.is_empty() and flow.tuning.enemy_spawn_cells.is_empty(),"Unused item/caster thumbnails are not instantiated behind the title")
	check(not is_instance_valid(flow._equipment) and not flow.equipment_visible() and not ResourceLoader.has_cached("res://equipment.gd"),"Title has no hidden Equipment panel or equipment script")
	check(not ResourceLoader.has_cached("res://wardrobe.gd") and not ResourceLoader.has_cached("res://art/attack_geometry.res") and not ResourceLoader.has_cached("res://expedition/layout.gd"),"Title reads only navigation/save metadata, not actual native actor or generation resources")
	check(flow.tuning._spawn_art==null and not ResourceLoader.has_cached("res://item_icons.gd"),"Title does not instantiate the inventory/spawner icon catalogue")
	var sound:Node=flow._soundscape
	check(sound.samples.keys().all(func(cue):return cue in ["click","dice"]) and sound.beds.keys().all(func(key):return key=="fire" or sound.beds[key].stream==null),"Title retains menu cues and ambience without loading unrelated combat audio")
	capture("menu")
	flow.tuning.codex_store.directory="user://startup-loading-audit-"+str(Time.get_ticks_usec())
	click(flow.tuning.main_button.get_global_rect().get_center())
	await frame()
	await frame()
	mark("Play slots")
	check(is_instance_valid(flow.play_slots) and flow.active==null and not ResourceLoader.has_cached("res://expedition/expedition.gd"),"Immediate real pointer Play shows the actual read-only slots without expedition graph")
	if not is_instance_valid(flow.play_slots):
		quit(failures+1)
		return
	check(flow.play_slots.choices.size()==3 and flow.play_slots.choices.all(func(b):return b.text=="New expedition"),"All three empty slots are immediately usable")
	check(sound.samples.keys().all(func(cue):return cue in ["click","dice"]),"Read-only slot shell retains title-only audio until an actual selection")
	check(not ResourceLoader.has_cached("res://surface_camp.gd") and not ResourceLoader.has_cached("res://expedition/hire_preview.gd"),"Play slots do not compile unopened camp and hiring preview graphs")
	# Dummy output does not play audio, but this explicitly validates the
	# same first-Play preparation routine without starting native voices.
	var audible:bool=sound.audio_output
	sound.audio_output=true
	sound.prepare_gameplay_audio()
	sound.audio_output=audible
	var audio_complete:bool=sound.samples.size()==sound.sample_paths.size()
	for cue:String in sound.sample_paths:
		var takes:Array=sound.samples.get(cue,[])
		audio_complete=audio_complete and takes.size()==sound.sample_paths[cue].size() and takes.all(func(take):return take is AudioStream)
	for key:String in sound.beds:
		audio_complete=audio_complete and sound.beds[key].stream is AudioStreamOggVorbis and sound.beds[key].stream.loop
	check(audio_complete and sound.gameplay_audio_prepared,"Actual cue-bank preparation still covers all recorded streams before gameplay")
	var shell=flow.play_slots
	click(shell.choices[0].get_global_rect().get_center())
	var creator_deadline:=Time.get_ticks_msec()+60000
	while not is_instance_valid(flow.active) and Time.get_ticks_msec()<creator_deadline:await frame()
	await frame()
	var demo=flow.active
	if not is_instance_valid(demo):quit(failures+1);return
	mark("Creator")
	check(is_instance_valid(demo.stage) and demo.stage.expedition_setup and flow.shared_weather==null,"Creator opens with no dungeon rendering")
	check(not ResourceLoader.has_cached("res://arms_catalog.res"),"Actual Character Creator never needs the historical high-resolution crest pixels")
	demo.stage.seed_override="42"
	demo.stage._name_edit.text="Martin"
	demo.stage._confirm({})
	await frame();await frame()
	demo.stage.skip_button.pressed.emit()
	await frame();await frame()
	mark("Town")
	check(demo.run.location=="town" and not ResourceLoader.has_cached(FLOOR) and flow.shared_weather==null,"Fresh town enters without loading the complete dungeon scene")
	capture("town")
	check(not is_instance_valid(flow._equipment),"First Town does not initialize an unopened inventory window")
	# Open via the same hotkey handler as ordinary play. Verify retained
	# instance, pause/resume and first-use art, without modifying inventory.
	var open_eq:=InputEventKey.new()
	open_eq.keycode=KEY_E
	open_eq.physical_keycode=KEY_E
	open_eq.pressed=true
	root.push_input(open_eq,true)
	await frame()
	check(flow.equipment_visible() and is_instance_valid(flow._equipment) and demo.suspended,"First actual E opens initialized Equipment and pauses Town")
	var first_eq=flow._equipment
	if flow.equipment_visible():flow.equipment.close()
	await frame()
	check(not flow.equipment_visible() and flow._equipment==first_eq and not demo.suspended,"Closing first-use Equipment resumes Town and retains the panel")
	demo.pause_stage()
	demo._open_settings(true)
	await frame()
	flow.tuning.open_studio()
	await frame()
	mark("Sprite Studio")
	check(is_instance_valid(flow.tuning.studio) and flow.tuning.studio.is_visible_in_tree() and flow.shared_weather==null and not ResourceLoader.has_cached(FLOOR),"First Sprite Studio is fully usable without any dungeon scene/weather load")
	capture("studio")
	flow.tuning.return_studio_game()
	await frame()
	demo.plan_cache.clear()
	demo._request_floor(0)
	check(demo.loading_floor and is_instance_valid(demo.dialog) and demo.suspended,"First real floor request uses the pre-existing preparation panel")
	var frames:=0
	var deadline:=Time.get_ticks_msec()+60000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:
		await frame()
		frames+=1
	await frame()
	mark("first dungeon")
	check(frames>0 and not demo.loading_floor and demo._in_floor(),"Cold scene/layout preparation advances real frames and enters the floor")
	check(is_instance_valid(flow.shared_weather) and flow.shared_weather.size==Vector2i(1024,1536),"Actual dungeon uses the original invariant native weather page")
	capture("dungeon")
	if demo._in_floor():demo.stage.set_physics_process(false)
	print("Startup loading audit: ",checks," checks, failures ",failures)
	quit(failures)
