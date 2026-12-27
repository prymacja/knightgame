extends SceneTree
# Manual actual World Map workload. Alternate real D/A input for 15s,
# then enter the first dungeon. Report visible frame fences, not FPS claims.
var demo
func _initialize()->void:run.call_deferred()
func frame()->void:
	await process_frame
	await RenderingServer.frame_post_draw
func key(code:int,pressed:bool)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=pressed
	Input.parse_input_event(e);Input.flush_buffered_events()
func locate(stage)->Vector2:
	for y in range(8,stage.Region.SIZE.y-8,8):
		for x in range(8,stage.Region.SIZE.x-8,8):
			var ok:=true
			for dx in range(-4,5):ok=ok and stage.region.walkable(Vector2i(x+dx,y))
			if ok:return Vector2(x,y)*stage.Region.PITCH
	return stage.player
func run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("A real graphical renderer is required for this moving-map frame probe")
		quit(1);return
	Engine.max_fps=60
	change_scene_to_file("res://game_flow.tscn");await frame();await frame();current_scene.open_destination("expedition");await frame()
	demo=current_scene.active;demo.store.directory="user://deep-background-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frame();demo._open_surface("world");await frame()
	var stage=demo.stage;stage.player=locate(stage);stage.facing=Vector2.RIGHT
	# Existing background layout and resource work remains active. Run an
	# actual held-key moving World Map, not a frozen dummy canvas.
	var before:=Time.get_ticks_usec();var start:=before;var last:Vector2=stage.player;var displacement:=0.;var samples:Array[float]=[];var moving:=0;var held:=KEY_D
	key(held,true)
	while Time.get_ticks_usec()-start<15000000:
		await frame()
		var now:=Time.get_ticks_usec();samples.append((now-before)/1000.);before=now
		displacement+=stage.player.distance_to(last);last=stage.player
		if stage.is_walking:moving+=1
		var next:=KEY_D if int((now-start)/650000.)%2==0 else KEY_A
		if next!=held:key(held,false);held=next;key(held,true)
	key(held,false)
	samples.sort();print("WORLD frames ",samples.size()," moving ",moving," distance ",displacement," p50 ",samples[samples.size()/2]," p95 ",samples[floori(samples.size()*.95)]," p99 ",samples[floori(samples.size()*.99)]," max ",samples[-1]," paused ",demo.suspended)
	if "--prepared" in OS.get_cmdline_user_args():
		var start_idle:=Time.get_ticks_usec();var flags:int=demo._floor_geometry_flags(0)
		while not demo.plan_cache.ready(0) or not demo.plan_cache.geometry_ready(0,flags):
			if Time.get_ticks_usec()-start_idle>10000000:print("GEOMETRY timeout");quit(3);return
			await frame()
		print("WORLD stationary immutable geometry ready ms ",(Time.get_ticks_usec()-start_idle)/1000.)
	var hits:int=demo.plan_cache.geometry_hits
	var t:=Time.get_ticks_usec();demo._request_floor(0)
	while demo.loading_floor:
		await frame()
		if Time.get_ticks_usec()-t>60000000:print("FLOOR timeout");quit(2);return
	await frame();root.get_texture().get_image()
	print("FLOOR actual entry after world ms ",(Time.get_ticks_usec()-t)/1000.," prepared geometry used ",demo.plan_cache.geometry_hits>hits)
	quit()
