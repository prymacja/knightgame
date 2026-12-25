extends SceneTree
# Real expedition clock, actual lighting uniforms, held smoke and rendered
# falloff. An enabled censer is a candle-class source only while no torch
# or lit lantern is contributing.
const Gear=preload("res://equipment_data.gd")
const Tactics=preload("res://enemy_tactics.gd")
const Smoke=preload("res://censer_smoke.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",msg)
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false)
func capture(stage,name:String)->Image:
	stage._process(0.)
	stage.painting.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var img:Image=stage.lit.get_texture().get_image()
	img.save_png(OS.get_temp_dir().path_join("censer-light-"+name+".png"))
	return img
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://censer-light-test-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await process_frame
	demo.set_process(false)
	var gear:Gear=demo.inventory
	if not gear.owns("censer"):gear.add_to_backpack("censer")
	gear.add_to_backpack("incense",3);gear.add_to_backpack("amber",1)
	if not gear.owns("torch"):gear.add_to_backpack("torch")
	if not gear.owns("lantern"):gear.add_to_backpack("lantern")
	for hand:String in ["left_arm","right_arm"]:
		var id:String=gear.body[hand]
		if not id.is_empty():gear.move(id,"backpack")
	if gear.lantern_mounted():gear.move("lantern","backpack")
	gear.move("censer","right_arm")
	check(gear.load_censer("censer","incense") and gear.censer_remaining()==1. and not gear.censer_lit(),"Load starts unlit")
	demo._enter_floor(0,"entry");await process_frame
	var stage=demo.stage;freeze(stage)
	stage.enemies.clear();stage.paused=false;stage.mouse_in_window=false
	stage.settings.global_light=0.;stage.settings.brightness=1.
	stage.clock=2.1;stage.direction=Vector2.DOWN
	stage.placed_lights.clear()
	stage.painting.knight.equip(gear.body,gear.accessories)
	stage.painting.knight.render("Idle",0,2,stage.clock)
	stage._lantern();stage.painting._bind_lamps(stage.player)
	check(stage.light.get_shader_parameter("hand_lamp")==Vector4.ZERO and not stage.censer_light_active(),"Unlit vessel has no physical light")
	var unlit:Image
	if DisplayServer.get_name()!="headless":unlit=await capture(stage,"off")
	var before:=gear.censer_remaining()
	demo._process(60.)
	check(is_equal_approx(gear.censer_remaining(),before),"Unlit censer preserves charge through calendar advancement")
	check(gear.toggle_censer(),"Right click equivalent lights charge")
	stage._lantern();stage.painting._bind_lamps(stage.player)
	check(stage.active_censer_hands()==[1] and stage.censer_light_active(),"Held loaded lit censer active")
	check(stage.light.get_shader_parameter("hand_lamp")!=Vector4.ZERO and stage.light.get_shader_parameter("carried_torch")==0. and stage.light.get_shader_parameter("censer_light") and stage.light.get_shader_parameter("hero_lamp_count")==1 and stage.light.get_shader_parameter("extra_count")==0,"Only one weak actual centered light and hero source")
	check(Tactics.player_has_light(stage) and is_equal_approx(Tactics.light_range(stage),94.*1.23),"Enemy tactics uses candle range")
	if DisplayServer.get_name()!="headless":
		var candle:Image=await capture(stage,"on")
		check(unlit.get_data()!=candle.get_data(),"Actual renderer lights world on ignition")
		check(not stage.touch_sense.overlay.visible,"Real candle prevents nightvision overlay")
	var cycle:float=demo.run.cycle_seconds
	stage._physics_process(.25)
	check(is_equal_approx(gear.censer_remaining(),1.),"Floor physics never duplicates campaign fuel")
	demo._process(cycle*.125)
	check(is_equal_approx(gear.censer_remaining(),.875),"Exact eighth day campaign consumption")
	demo.suspended=true
	demo._process(cycle*.125)
	demo.suspended=false
	check(is_equal_approx(gear.censer_remaining(),.875),"Paused menu doesn't burn")
	gear.move("torch","left_arm")
	stage._lantern();stage.painting._bind_lamps(stage.player)
	check(not stage.censer_light_active() and stage.light.get_shader_parameter("hero_lamp_count")==1 and stage.light.get_shader_parameter("carried_torch")==1. and not stage.light.get_shader_parameter("censer_light") and stage.light.get_shader_parameter("extra_count")==0,"Torch supersedes censer instead of stacking")
	if DisplayServer.get_name()!="headless":
		stage.clock=2.1
		var both:Image=await capture(stage,"torch-censer-on")
		gear.toggle_censer();stage.clock=2.1
		var torch:Image=await capture(stage,"torch-censer-off")
		# Compare the entire lit buffer. Permit only the tiny local smoke
		# cloud; all environmental pixels must remain byte-identical.
		both.convert(Image.FORMAT_RGBA8);torch.convert(Image.FORMAT_RGBA8)
		var a:=both.get_data();var b:=torch.get_data()
		var size:=torch.get_size();var changed:=0;var valid:=a.size()==b.size()
		var center:=Vector2(size)*.5
		if valid:
			for i in range(0,a.size(),4):
				if a[i]==b[i] and a[i+1]==b[i+1] and a[i+2]==b[i+2] and a[i+3]==b[i+3]:continue
				changed+=1
				var at:=Vector2((i/4)%size.x,i/(4*size.x))
				if at.distance_to(center)>90.:valid=false
		check(valid and changed<=160,"Normal torch framebuffer unchanged outside a tiny local smoke area (%d changed pixels)"%changed)
		gear.toggle_censer()
	gear.move("torch","backpack");gear.move("lantern","accessories")
	stage._lantern();stage.painting._bind_lamps(stage.player)
	check(not stage.censer_light_active() and stage.light.get_shader_parameter("carried_torch")==1. and stage.light.get_shader_parameter("hero_lamp_count")==1,"Mounted lamp supersedes censer")
	gear.move("lantern","backpack")
	stage.throwables.timer=.2;stage.throwables.hand="right_arm"
	stage._lantern();stage.painting._bind_lamps(stage.player)
	check(not stage.censer_light_active() and stage.light.get_shader_parameter("hand_lamp")==Vector4.ZERO,"Throwing hand stows censer")
	before=gear.censer_remaining();demo._process(cycle*.05)
	check(is_equal_approx(gear.censer_remaining(),before),"Stowed throwing hand does not burn")
	stage.throwables.timer=0.
	gear.move("censer","backpack")
	before=gear.censer_remaining();demo._process(cycle*.05)
	check(is_equal_approx(gear.censer_remaining(),before),"Backpack stows charge")
	gear.move("censer","right_arm")
	demo._open_surface("world",Vector2(416,480));await process_frame
	freeze(demo.stage)
	demo.stage.is_walking=false
	before=gear.censer_remaining()
	demo._process(cycle*.05)
	check(is_equal_approx(gear.censer_remaining(),before-.05),"World-map ordinary day burns")
	demo.stage.set_process(true);demo.stage.is_walking=true
	before=gear.censer_remaining();demo._process(cycle*.01)
	check(is_equal_approx(gear.censer_remaining(),before-.1),"World travel accelerated calendar burns exact fraction")
	demo.stage.set_process(false)
	demo._open_surface("town",Vector2(416,480));await process_frame;freeze(demo.stage)
	before=gear.censer_remaining();demo._process(cycle*.05)
	check(is_equal_approx(gear.censer_remaining(),before-.05),"Town clock burns normally")
	# Reset existing charge with another eligible material; exhaustion
	# should clear the item rather than consume unexpectedly from bag.
	check(gear.load_censer("censer","amber") and gear.censer_lit() and gear.censer_fuel()=="amber" and gear.censer_remaining()==1.,"Replace with amber, keep switch")
	demo._process(cycle)
	check(gear.censer_fuel()=="" and not gear.censer_lit() and gear.censer_remaining()==0.,"One full day exhausts exactly one charge; no auto-reload")
	# Daylit encounter still has smoke/burn but no artificial light.
	gear.load_censer("censer","incense");gear.toggle_censer()
	var encounter={"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(416,480),"return_zoom":1,"state":preload("res://expedition/wilderness_floor.gd").new_state()}
	demo.run.minutes=720.;demo._enter_wilderness(encounter,"entry");await process_frame
	stage=demo.stage;freeze(stage);stage.enemies.clear();stage.paused=false
	stage._lantern();stage.painting._bind_lamps(stage.player)
	check(stage.light.get_shader_parameter("hand_lamp")==Vector4.ZERO and not stage.light.get_shader_parameter("censer_light") and stage.inventory.censer_lit(),"In full sun no artificial contribution")
	before=gear.censer_remaining();demo._process(cycle*.05)
	check(is_equal_approx(gear.censer_remaining(),before-.05),"Daylight smoke uses fuel")
	demo.run.minutes=0.;stage._lantern();stage.painting._bind_lamps(stage.player)
	check(stage.light.get_shader_parameter("hand_lamp")!=Vector4.ZERO and stage.light.get_shader_parameter("censer_light") and stage.light.get_shader_parameter("wick").z>0.,"Night encounter uses candle source")
	print("Censer clock and light: ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
