extends SceneTree
# Explicit opt-in before/after trial; pass the original lantern.gdshader
# file on disk. Both shaders receive the exact same live stage uniforms.
const Burn=preload("res://burn_status.gd")
var failures:=0
var checks:=0
var old_shader:Shader
var new_shader:Shader
var output: String
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
	await RenderingServer.frame_post_draw
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.paused=false;stage.mouse_in_window=false
	# World HUD cues are composited inside lit, *after* the actual
	# illumination shader. Their independent real-frame aim fade would
	# otherwise change a 36-pixel ring while only the scene is frozen.
	# Disable the cue nodes, rather than masking pixels in comparisons.
	stage.hud.set_process(false)
	for cue:Node2D in [stage.hud.reticle,stage.hud.markers,stage.hud.loot_cues]:cue.hide()
	stage.enemies.clear();stage.settings.global_light=0.;stage.settings.brightness=1.;stage.settings.distance=16.;stage.clock=2.3;stage.direction=Vector2.RIGHT
	stage.zoom_distance=-1.;stage._set_distance(1.)
func params(material:ShaderMaterial)->Dictionary:
	var result:Dictionary={}
	for field:Dictionary in material.shader.get_shader_uniform_list():
		var name:String=field.name;var value:Variant=material.get_shader_parameter(name)
		if value!=null:result[name]=value
	return result
func apply(material:ShaderMaterial,shader:Shader,values:Dictionary)->void:
	material.shader=shader
	for name:String in values:material.set_shader_parameter(name,values[name])
func measure(stage)->Array[float]:
	var time:Array[float]=[]
	for i in 12:
		var start:=Time.get_ticks_usec()
		await process_frame;await RenderingServer.frame_post_draw
		stage.lit.get_texture().get_image()
		time.append(float(Time.get_ticks_usec()-start)*.001)
	return time
func capture(stage)->Array:
	await frames(3)
	return [stage.lit.get_texture().get_image(),stage.world_buffer.get_texture().get_image(),stage.surface_buffer.get_texture().get_image()]
func model(stage,kind:String,at:Vector2):
	var d=stage.Devil.new();stage._configure_enemy(d,kind);d.pos=stage._resolve(at,d.radius);d.mode="walk";d.stride=2.;stage.enemies.append(d);return d
func compare(stage,label:String,timing:=false)->void:
	stage._process(0.)
	await frames()
	var values:=params(stage.light);var all_equal:=true;var ref:Array=[]
	var before:Array[float]=[];var after:Array[float]=[]
	# The first old-old control and the adjacent new-new control must
	# both match, not only the last saved pair. Four timed swaps retain
	# the previous old-new-new-old ordering and balanced timing samples.
	var sequence:=[true,true,false,false,true]
	for index in sequence.size():
		var old:bool=sequence[index]
		apply(stage.light,old_shader if old else new_shader,values)
		var images:=await capture(stage)
		if ref.is_empty():ref=images
		var exact:Array[bool]=[]
		for i in 3:
			exact.append(images[i].get_data()==ref[i].get_data())
			all_equal=all_equal and exact[i]
			# Retain each permutation in full, even on failure.
			images[i].save_png(output.path_join(label+"-"+str(index)+"-"+("old" if old else "new")+"-"+str(i)+".png"))
		print("PERM ",label," ",index," old ",old," exact lit/pigment/material ",exact)
		if timing and index>0:
			var sample:=await measure(stage)
			if old:before.append_array(sample)
			else:after.append_array(sample)
	if timing:
		before.sort();after.sort()
		print("PAIRED ",label," median ",before[12],"/",after[12]," p95 ",before[22],"/",after[22])
	check(all_equal and values.size()>20,"Three actual native buffers byte-identical across old-old-new-new-old: "+label)
	apply(stage.light,new_shader,values);await frames()
func run()->void:
	if DisplayServer.get_name()=="headless":quit(1);return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	var path:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--baseline="):path=arg.trim_prefix("--baseline=")
	if path.is_empty() or not FileAccess.file_exists(path):push_error("Pass --baseline=<original lantern.gdshader path>");quit(1);return
	old_shader=Shader.new();old_shader.code=FileAccess.get_file_as_string(path);new_shader=load("res://lantern.gdshader")
	output=OS.get_temp_dir().path_join("kg-zero-lobes");DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://game_flow.tscn");await frames();var flow=current_scene;flow.open_destination("expedition");await frames();var demo=flow.active
	demo.store.directory="user://zero-lobes-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false);demo._enter_floor(0,"entry");await frames()
	var stage=demo.stage;freeze(stage)
	stage.inventory.body.left_arm="torch";stage.inventory.set_condition("torch",1.);stage.player=stage.plan.rooms[0]
	model(stage,"penitent",stage.player+Vector2(70,0));model(stage,"drake",stage.player+Vector2(-80,-40));var small=model(stage,"small_demon",stage.player+Vector2(20,66));Burn.ignite(small)
	for y in range(-14,15,2):stage.painting.paving._mark(stage.player+Vector2(32.,50.+y),30.,2.,Color("64171b",.88))
	stage.painting.paving.queue_redraw()
	stage.throwables._shatter("water_bottle",stage.player+Vector2(-30,60));stage.throwables._shatter("flame_flask",stage.player+Vector2(75,45))
	demo.run.minutes=720.;await compare(stage,"roof-actors-blood-water-fire",true)
	demo.run.minutes=0.;await compare(stage,"night-actors-blood-water-fire",true)
	stage.inventory.body.left_arm="";stage.inventory.body.right_arm="";stage.throwables.zones.clear();stage.enemies.clear()
	stage.floor_state.lit_fixtures.clear();stage._sync_fixtures();await compare(stage,"dark-touch",true)
	# Existing generated wall fixture and the no-carried-lamp light path.
	var fixture:Dictionary=stage.plan.fixtures[0]
	stage.light_fixture(fixture);stage.player=stage._resolve_player(fixture.position+Vector2(10,45));await compare(stage,"only-wall-fixture",true)
	var wild=preload("res://expedition/wilderness_layout.gd")
	var encounter:Dictionary={"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(640,320),"return_zoom":1,"wildlife_pool_v2":true,"outdoor_props_v3":true,"state":wild.state()}
	demo._enter_wilderness(encounter,"entry");await frames();stage=demo.stage;freeze(stage);stage.player=stage.plan.bounds.get_center();stage.inventory.body.left_arm="torch";stage.inventory.set_condition("torch",1.)
	model(stage,"wolf",stage.player+Vector2(75,0));model(stage,"bandit",stage.player+Vector2(-70,-30));demo.run.minutes=720.;await compare(stage,"forest-sun",true)
	demo.run.minutes=0.;await compare(stage,"forest-night-lamp",true)
	change_scene_to_file("res://abbey.tscn");await frames();stage=current_scene;freeze(stage);stage.player=Vector2(824,-850);model(stage,"penitent",stage.player+Vector2(80,0));await compare(stage,"flat-arena",true)
	print("Zero lobe audit: ",checks," checks, ",failures," failures")
	quit(failures)
