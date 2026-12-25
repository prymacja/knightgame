extends SceneTree

const Light=preload("res://angel_light.gd")
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func capture()->Image:
	await frames(3)
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func pixel(frame:Image,area,world:Vector2)->Color:
	var at:Vector2=area.get_global_transform_with_canvas()*(world*area.size/area.TEST_EXTENT)
	return frame.get_pixelv(Vector2i(at))
func choose(studio,id:String)->void:
	var index:int=studio.entity_values.find(id)
	studio.body_picker.select(index)
	studio.body_picker.item_selected.emit(index)
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var tex:=Light.texture()
	var raw:=tex.get_image()
	var white:=true
	for y in raw.get_height():
		for x in raw.get_width():
			var c:=raw.get_pixel(x,y)
			if c.a>0. and (c.r!=1. or c.g!=1. or c.b!=1.):white=false
	check(white and raw.get_pixelv(Light.NATIVE_SIZE/2).a>.99,"Pure white emitter, full interior intensity")
	check(raw.get_pixel(0,0).a==0. and raw.get_pixel(raw.get_width()/2,0).a==0.,"Soft transparent perimeter; no opaque disk")
	var foot:=Vector2(320,216)
	var field:=Light.bounds(foot,2.)
	check(Light.bounds(foot+Vector2(.2,.2),2.)==field and Light.bounds(foot+Vector2(20,30),2.).position==field.position+Vector2(20,30),"Field follows only snapped spatial position")
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://angel-light-test-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.pause_stage();demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_studio();await frames()
	var studio=tuning.studio
	studio.playing=false;studio.turning=false
	check(not studio.angel_light.visible,"Normal male has no extra light in Studio")
	choose(studio,"angel");await frames()
	check(studio.angel_light.visible and studio.angel_light.texture==Light.studio_texture(),"Actual Angel picker automatically enables cached light")
	var rect:=Rect2(studio.angel_light.position,studio.angel_light.size)
	check(Rect2(Vector2.ZERO,studio.preview_stage.size).encloses(rect) and studio.angel_light.modulate.a<=.40,"Restrained Studio field fits entire padded stage without obscuring pale wings")
	studio.heading=6;studio.flame_clock+=40.;studio._process(0.)
	check(studio.angel_light.texture==Light.studio_texture() and Rect2(studio.angel_light.position,studio.angel_light.size)==rect,"Turning and flame-clock changes leave glow identical")
	if graphical:
		var studio_frame:=await capture()
		check(studio_frame.save_png(OS.get_temp_dir().path_join("kg-angel-light-studio.png"))==OK,"Actual Angel Studio capture")
	tuning.open_studio_test();await frames()
	var area=tuning.studio_test
	area.set_physics_process(false)
	check(area.angel_preview and area.preview_model.look.angel,"Actual Test uses the Angel body without inventory light")
	area.player=foot;area.pose_clip="Idle";area.pose_frame=0;area.queue_redraw()
	if graphical:
		var a:=await capture()
		var inner:=pixel(a,area,foot+Vector2(48,-39))
		var fringe:=pixel(a,area,foot+Vector2(124,-39))
		var far:=pixel(a,area,foot+Vector2(202,-39))
		print("White light samples: ",inner," ",fringe," ",far)
		check(inner.r>.80 and absf(inner.r-inner.g)<.014 and absf(inner.r-inner.b)<.014 and fringe.r>far.r and fringe.r<inner.r and absf(far.r-104./255.)<.015,"Real Test ground has brilliant white near light, taper and unchanged far ground")
		area.elapsed+=40.;area.queue_redraw()
		var b:=await capture()
		check(pixel(b,area,foot+Vector2(48,-39))==inner and pixel(b,area,foot+Vector2(124,-39))==fringe,"Actual ground pixels unchanged after forty-second flame-clock shift")
		area.player+=Vector2(112,0);area.queue_redraw()
		var moved:=await capture()
		check(pixel(moved,area,area.player+Vector2(48,-39))==inner and pixel(moved,area,foot+Vector2(-80,-39)).r<.43,"Real white illumination translates with actor and leaves prior location")
		area.player=foot;area.queue_redraw()
		var final:=await capture()
		check(final.save_png(OS.get_temp_dir().path_join("kg-angel-light-test.png"))==OK,"Actual luminous Test capture")
		# Disable only the Angel emitter, not the actor: the untouched Test
		# ground must return to the exact original 104/255 RGB in each sample.
		area.angel_preview=false;area.queue_redraw()
		var unlit:=await capture()
		var original:=Color("686868")
		check(pixel(unlit,area,foot+Vector2(48,-39)).is_equal_approx(original) and pixel(unlit,area,foot+Vector2(124,-39)).is_equal_approx(original),"Nonemitting branch matches original unlit grey byte-for-byte")
		area.angel_preview=true
	tuning.close_studio_test();await frames()
	choose(studio,"male");await frames()
	check(not studio.angel_light.visible,"Returning to normal male removes the Angel light")
	tuning.open_studio_test();await frames()
	area=tuning.studio_test;area.set_physics_process(false)
	check(not area.angel_preview,"Ordinary Test actor remains nonemitting")
	if graphical:
		area.player=foot;area.queue_redraw()
		var normal:=await capture()
		check(pixel(normal,area,foot+Vector2(48,-39)).is_equal_approx(Color("686868")),"Actual ordinary Test ground matches original byte-for-byte")
	print("Angel light audit: ",checks," checks, failures ",failures)
	quit(failures)
