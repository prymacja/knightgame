extends SceneTree
# Deterministic production render and fenced frame/readback timing. Keep
# the native buffers, camera and every animated light phase frozen.
var game
var demo
var failures:=0
var output:String
func _initialize()->void:
	run.call_deferred()

func sync()->void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func checkpoint(label:String)->Image:
	for i in 4:await sync()
	var lit:Image=game.lit.get_texture().get_image()
	var pigment:Image=game.world_buffer.get_texture().get_image()
	var material:Image=game.surface_buffer.get_texture().get_image()
	for pair in [[lit,"lit"],[pigment,"pigment"],[material,"material"]]:
		if pair[0].save_png(output.path_join(label+"_"+pair[1]+".png"))!=OK:
			failures+=1
	if game.reduced_light_viewport!=null:
		if game.reduced_light_viewport.get_texture().get_image().save_png(output.path_join(label+"_light_pass.png"))!=OK:
			failures+=1
	if "--capture-frame" in OS.get_cmdline_user_args():
		if game.frame.get_texture().get_image().save_png(output.path_join(label+"_frame.png"))!=OK:
			failures+=1
	if "--images-only" in OS.get_cmdline_user_args():return lit
	# All passes are still live; get_image synchronizes GPU completion.
	var times:Array[float]=[]
	for batch in 3:
		for i in 12:
			var start:=Time.get_ticks_usec()
			await process_frame
			await RenderingServer.frame_post_draw
			game.lit.get_texture().get_image()
			times.append(float(Time.get_ticks_usec()-start)*.001)
	times.sort()
	print("TIMING ",label," median_ms ",times[18]," p95_ms ",times[34]," min_ms ",times[0])
	return lit

func sources(active:int,offscreen:int,near:bool)->void:
	var fires:=PackedVector4Array()
	for i in active:
		var offset:=Vector2.from_angle(float(i)*TAU/maxi(active,1))*90. if near else Vector2(7000.+i*100.,7000.)
		var p:Vector2=game.player+offset
		fires.append(Vector4(p.x,p.y,16.,48.))
	for i in offscreen:
		var p:Vector2=game.player+Vector2(7000.+i*100.,7000.)
		fires.append(Vector4(p.x,p.y,16.,48.))
	game.light.set_shader_parameter("throwable_fire_count",fires.size())
	fires.resize(8)
	game.light.set_shader_parameter("throwable_fire_lights",fires)
	# Copy this audit script to the older worktree for an exact comparison;
	# pre-fade shaders do not expose this optional uniform.
	if game.light.shader.get_shader_uniform_list().any(func(uniform):return uniform.name=="throwable_fire_power"):
		game.light.set_shader_parameter("throwable_fire_power",PackedFloat32Array([1.,1.,1.,1.,1.,1.,1.,1.]))

func run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("Lighting optimization audit requires a real graphical renderer")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	output=OS.get_temp_dir().path_join("knightgame-lighting-optimization")
	DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	await process_frame
	demo=current_scene.active
	demo.store.directory="user://lighting-optimization-audit"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	demo.set_process(false)
	game.enemies.clear()
	# Starter clothing may independently roll a dye in each fresh process.
	# Freeze the pigment as well as geometry, camera and light phase.
	game.inventory.appearance.cloth=Color("68735b")
	game.inventory.appearance.surcoat_color=Color("68735b")
	game.inventory.capture_worn_dyes()
	game.settings.distance=16.
	game.settings.wear=.40
	game.settings.global_light=0.
	game.settings.brightness=1.
	game.mouse_in_window=false
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.clock=1.25
	game.player=game._resolve(game.roof_fissures[0].position+Vector2(50.,62.),16.)
	game.direction=Vector2.UP
	# An equipped wick makes every scenario a *normal* lighting case,
	# so the deliberate no-light touch mode is excluded from equality.
	if "--carried-light" in OS.get_cmdline_user_args():
		game.inventory.body.left_arm="torch"
		game.inventory.set_condition("torch",1.)
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()
	demo.run.minutes=720.
	game._process(0.)
	await sync()
	var day:=await checkpoint("roof_day")
	demo.run.minutes=0.
	game._process(0.)
	await sync()
	var night:=await checkpoint("dungeon_night")
	sources(0,8,false)
	var distant:=await checkpoint("distant_fire_zones")
	sources(8,0,true)
	var nearby:=await checkpoint("near_fire_zones")
	sources(0,0,false)
	var night_repeat:=await checkpoint("night_repeat")
	# A dummy/default or failed shader may still produce an image.
	# Demand the actual near sources and skylight visibly change it,
	# while distant sources and restoring the count are exact no-ops.
	if day.get_data()==night.get_data() or nearby.get_data()==night.get_data() or distant.get_data()!=night.get_data() or night_repeat.get_data()!=night.get_data():
		push_error("Frozen render did not demonstrate expected roof/fire lighting")
		failures+=1
	# The ordinary spill uses a deliberately randomized scatter. Register
	# the same authored, wet native rows directly for an exact comparison
	# of the production blood reflection without changing its RNG.
	var blood_center:Vector2=game._resolve(game.player+Vector2(48.,30.),16.)
	for y in range(-14,15,2):
		var half_width:=24.*sqrt(maxf(0.,1.-pow(float(y)/16.,2.)))
		game.painting.paving._mark(blood_center+Vector2(0.,y),half_width*2.,2.,Color("64171b",.88))
	game.painting.paving.queue_redraw()
	game.inventory.add_to_backpack("torch")
	game.inventory.set_condition("torch",1.)
	game.inventory.body.left_arm="torch"
	game.settings.global_light=.12
	game._process(0.)
	await sync()
	await checkpoint("blood_reflection")
	print("Lighting optimization audit: ",failures," failures")
	quit(failures)
