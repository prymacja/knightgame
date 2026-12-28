extends SceneTree
## Live launcher → accepted Creator → prologue → northern castle arrival.
const Intro=preload("res://expedition/intro_cutscene.gd")
const Creator=preload("res://character_creator.gd")
const Travel=preload("res://travel_view.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var graphical:=false
var flow

func check(ok:bool,words:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",words)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frame()->void:
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func frames(count:=2)->void:
	for i in count:await frame()
func wait_for(predicate:Callable)->bool:
	var deadline:=Time.get_ticks_msec()+60000
	while not predicate.call() and Time.get_ticks_msec()<deadline:await frame()
	return predicate.call()
func click(button:Control)->void:
	var at:=button.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=at;motion.global_position=at;root.push_input(motion,true)
	for held in [true,false]:
		var input:=InputEventMouseButton.new();input.button_index=MOUSE_BUTTON_LEFT;input.position=at;input.global_position=at;input.pressed=held;root.push_input(input,true)
func tap(key:int)->void:
	for held in [true,false]:
		var input:=InputEventKey.new();input.physical_keycode=key;input.keycode=key;input.pressed=held;root.push_input(input,true)
func capture(label:String)->void:
	if graphical and "--preview" in OS.get_cmdline_user_args():root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("intro-cutscene-"+label+".png"))
func accept_creator(creator:Control)->void:
	creator.seed_override="42"
	creator._name_edit.text="Martin"
	creator._refresh_name()
	await frames()
	check(not creator._continue.disabled,"Recognized name and patron permit actual Creator Continue")
	click(creator._continue)
	await frames()
func town_ready(demo)->bool:
	return is_instance_valid(demo.stage) and demo.stage is Travel and demo.stage.mode=="town" and not demo.suspended

func check_arrival(demo,id:String,expected:Vector2,description:String)->void:
	var town=demo.stage
	check(town_ready(demo) and town.player==expected,description)
	if not town_ready(demo):return
	check(town._building_clear(expected,expected) and town._building_clear(expected,expected+Vector2(0.,24.)),"Closed castle gate has a valid clear southward approach")
	check(town._walking_bounds().has_point(expected) and not town._building_clear(expected,expected-Vector2(0.,60.)),"Arrival remains outside the physical gate and inside walk bounds")
	check(town.settlement_viewport().has_point(expected) and town.facing==Vector2.DOWN,"Actual camera centers the knight facing out from the castle")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.id==id and saved.location=="town" and saved.map_position==expected and saved.settlement_layout_version==Travel.SettlementLayout.VERSION,"Persisted arrival, slot identity and coordinate version match live Town")
	check(demo.inventory.gold==10 and demo.run.food==1 and demo.inventory.body.head=="nasal" and demo.date_hud.visible and demo.day_night_dial.visible,"Original starter kit and ordinary surface HUD ready for play")

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frames()
	flow=current_scene
	flow.tuning.codex_store.directory="user://intro-audit-"+str(Time.get_ticks_usec())
	click(flow.tuning.main_button);await frames()
	check(is_instance_valid(flow.play_slots) and flow.active==null,"Actual title Play opens the lightweight slot picker")
	if not is_instance_valid(flow.play_slots):quit(failures+1);return
	click(flow.play_slots.choices[0])
	if not await wait_for(func():return is_instance_valid(flow.active) and is_instance_valid(flow.active.stage) and flow.active.stage is Creator):quit(failures+1);return
	var demo=flow.active
	await accept_creator(demo.stage)
	check(demo.stage is Intro and demo.suspended and not demo.equipment_allowed(),"Accepted new Creator enters one paused prologue, not live Town")
	if not demo.stage is Intro:quit(failures+1);return
	var intro:Control=demo.stage
	var expected:=Intro.arrival(Travel.SettlementLayout.read("town"),Travel.town_entry_position())
	check(expected==Vector2(1344.,1250.) and expected!=Travel.town_entry_position(),"Authored northern castle facade gives its own distinct forecourt arrival")
	var id:String=demo.run.id
	var saved:Dictionary=demo.store.load_slot(1)
	check(saved.id==id and saved.location=="town" and saved.map_position==expected,"First durable save already records castle arrival if the intro is interrupted")
	var before:float=demo.run.minutes
	await frames(90)
	check(demo.run.minutes==before and not demo.hud.visible and not demo.date_hud.visible and not demo.day_night_dial.visible,"Intro owns no gameplay clock and hides gameplay HUD")
	check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(intro.next_button.get_global_rect()) and Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(intro.skip_button.get_global_rect()),"Continue and Skip fit the real logical viewport")
	check(intro.dialogue.text.contains("monastery") and intro.speaker.text=="Steward" and intro.page==0,"First page clearly assigns the knight the monastery mission")
	tap(KEY_E);tap(KEY_F3);demo.pause_on_focus_loss();await frames()
	check(demo.stage==intro and not flow.equipment_visible() and not demo.hud.visible,"Equipment, debug readouts and focus loss cannot break the prologue")
	capture("mission")
	click(intro.next_button);await frames()
	check(demo.stage==intro and intro.page==1 and intro.speaker.text=="Knight" and intro.skip_button.visible,"Continue moves to the knight's answer and leaves Skip available")
	click(intro.next_button);await frames()
	check(intro.page==2 and intro.next_button.text=="Depart" and intro.skip_button.visible,"Final dialogue offers Depart or Skip")
	capture("departure")
	click(intro.next_button);await frames()
	check_arrival(demo,id,expected,"Completing every page enters the northern castle forecourt")
	if not town_ready(demo):quit(failures+1);return
	capture("arrival")
	var moved:=expected+Vector2(0.,40.)
	demo.stage.player=moved;demo.stage._update_camera();demo.checkpoint();demo._show_slots();await frames()
	demo._resume_slot(1);await frames()
	check(town_ready(demo) and demo.stage.player==moved and demo.run.id==id,"Resuming an already played slot never replays the cinematic or recenters the player")
	demo._show_slots();await frames()
	demo._choose_knight(2);await frames();await accept_creator(demo.stage)
	check(demo.stage is Intro and demo.stage.page==0,"Second fresh slot has its own new intro")
	if not demo.stage is Intro:quit(failures+1);return
	id=demo.run.id
	intro=demo.stage
	click(intro.skip_button);intro.finish();await frames()
	check_arrival(demo,id,expected,"Skipping instantly reaches the very same castle gate arrival once")
	if not town_ready(demo):quit(failures+1);return
	demo._show_slots();await frames()
	demo._choose_knight(3);await frames();await accept_creator(demo.stage)
	if not demo.stage is Intro:quit(failures+1);return
	id=demo.run.id
	demo._show_slots();await frames()
	demo._resume_slot(3);await frames()
	check(town_ready(demo) and demo.stage.player==expected and demo.run.id==id,"Closing during the mock prologue resumes the already-saved forecourt without replay")
	print("Intro cutscene audit: ",checks," checks, ",failures," failures")
	quit(failures)
