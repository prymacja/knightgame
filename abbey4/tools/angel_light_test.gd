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
func luma(c:Color)->float:return c.r*.2126+c.g*.7152+c.b*.0722
func audit_ink(pigment:Image,material:Image)->bool:
	var before:=pigment.get_data()
	var mats:=material.get_data()
	var lit:=Light.illuminate(pigment,material)
	var alpha_ok:=true
	var count:=0
	var total:=0.
	var clipping:=false
	for y in pigment.get_height():
		for x in pigment.get_width():
			var a:=pigment.get_pixel(x,y)
			var b:=lit.get_pixel(x,y)
			if a.a!=b.a:alpha_ok=false
			if a.a<=0.:continue
			var mat:=material.get_pixel(x,y)
			if mat.g<.08 and mat.b>.80:
				if a!=b:alpha_ok=false
				continue
			if maxf(a.r,maxf(a.g,a.b))<.96 and maxf(b.r,maxf(b.g,b.b))>=.999:clipping=true
			if luma(b)<luma(a)-.005:alpha_ok=false
			total+=luma(b)-luma(a)
			count+=1
	return alpha_ok and not clipping and count>0 and total/float(count)>.078 and before==pigment.get_data() and mats==material.get_data()

func audit_frame(before:Image,after:Image,area,foot:Vector2)->bool:
	var source:Image=area.preview_model.pixels
	var count:=0
	var raised:=0
	var total:=0.
	for y:int in source.get_height():
		for x:int in source.get_width():
			if source.get_pixel(x,y).a<.99:continue
			var at:=foot-Vector2(area.preview_model.ANCHOR)*2.+Vector2(x*2+1,y*2+1)
			var a:=pixel(before,area,at);var b:=pixel(after,area,at)
			var delta:=luma(b)-luma(a)
			if delta>.025:raised+=1
			total+=delta;count+=1
	print("Actual opaque actor texels: ",count," brightened ",raised," mean luminance lift ",total/maxi(count,1))
	# Only the actor's precise used region may differ. The exact
	# surrounding ground, HUD, UI and white field are not touched.
	var used:=source.get_used_rect()
	var origin:=foot-Vector2(area.preview_model.ANCHOR)*2.
	var transform:Transform2D=area.get_global_transform_with_canvas()
	var top:=Vector2i((transform*((origin+Vector2(used.position)*2.)*area.size/area.TEST_EXTENT)).floor())
	var bottom:=Vector2i((transform*((origin+Vector2(used.end)*2.)*area.size/area.TEST_EXTENT)).ceil())
	var same_outer:=true
	for region:Rect2i in [Rect2i(0,0,before.get_width(),top.y),Rect2i(0,bottom.y,before.get_width(),before.get_height()-bottom.y),Rect2i(0,top.y,top.x,bottom.y-top.y),Rect2i(bottom.x,top.y,before.get_width()-bottom.x,bottom.y-top.y)]:
		if region.has_area():same_outer=same_outer and before.get_region(region).get_data()==after.get_region(region).get_data()
	check(same_outer,"Actual before/after differences are confined to actor bounds")
	return count>100 and raised>count*.85 and total/float(count)>.075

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
	var sample:=Image.create_empty(4,1,false,Image.FORMAT_RGBA8)
	var mat:=sample.duplicate() as Image
	sample.fill(Color(.32,.23,.14,1.))
	sample.set_pixel(3,0,Color(.32,.32,.32,.5))
	mat.set_pixel(0,0,Color(.025,.39,.04,1.))
	mat.set_pixel(1,0,Color(.70,.83,.72,1.))
	mat.set_pixel(2,0,Color(.1,.03,.85,1.))
	mat.set_pixel(3,0,Color(.025,.39,.04,1.))
	var shaded:=Light.illuminate(sample,mat)
	var neutral:=shaded.get_pixel(3,0)
	check(luma(shaded.get_pixel(1,0))>luma(shaded.get_pixel(0,0)) and shaded.get_pixel(2,0)==sample.get_pixel(2,0) and neutral.r==neutral.g and neutral.g==neutral.b and neutral.a==sample.get_pixel(3,0).a,"Material-aware white reflection, partial alpha and independent hot core preserved")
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
	# Verify representative folded, extended, flapping and walking poses
	# in all eight headings against the unmodified native material planes.
	var all_ink:=true
	for motion:String in ["Idle","Walk","WingOpen","WingFlap"]:
		for heading:int in 8:
			studio.clip=motion;studio.heading=heading;studio.clock=5. if motion=="WingFlap" else 3. if motion=="Walk" else 0.;studio.model.last=[]
			studio._process(0.)
			all_ink=all_ink and audit_ink(studio.model.pixels,studio.model.relief)
	check(all_ink,"All 32 native motion/heading samples gain strong white fill without alpha, palette clipping or source mutation")
	studio.clip="Idle";studio.clock=0.;studio.heading=2;studio.model.last=[];studio._process(0.)
	if graphical:
		check(studio.image.texture.get_image().get_data()==Light.lit_wardrobe_pixels(studio.model).get_data(),"Actual Studio texture is the illuminated native pigment copy")
		studio.set_process(false)
		var lit_ink:Image=studio.image.texture.get_image()
		studio.image.texture.update(studio.model.fine_pixels())
		var studio_before:=await capture()
		studio_before.save_png(OS.get_temp_dir().path_join("kg-angel-self-light-studio-before.png"))
		studio.image.texture.update(lit_ink)
		var studio_frame:=await capture()
		check(studio_frame.save_png(OS.get_temp_dir().path_join("kg-angel-self-light-studio-after.png"))==OK,"Actual Angel Studio capture")
	tuning.open_studio_test();await frames()
	var area=tuning.studio_test
	area.set_physics_process(false)
	check(area.angel_preview and area.preview_model.look.angel,"Actual Test uses the Angel body without inventory light")
	area.player=foot;area.pose_clip="Idle";area.pose_frame=0;area.queue_redraw()
	if graphical:
		var a:=await capture()
		var lit_body:Image=area.preview_texture.get_image()
		check(lit_body.get_data()==Light.lit_wardrobe_pixels(area.preview_model).get_data(),"Actual Test texture matches material-aware Angel self-light")
		area.preview_texture.update(area.preview_model.fine_pixels());area.queue_redraw()
		var old_body:=await capture()
		area.preview_texture.update(lit_body);area.queue_redraw()
		a=await capture()
		check(audit_frame(old_body,a,area,foot),"Actual opaque character pixels brighten, not just surrounding ground")
		old_body.save_png(OS.get_temp_dir().path_join("kg-angel-self-light-test-before.png"))
		a.save_png(OS.get_temp_dir().path_join("kg-angel-self-light-test-after.png"))
		var inner:=pixel(a,area,foot+Vector2(48,-39))
		var fringe:=pixel(a,area,foot+Vector2(124,-39))
		var far:=pixel(a,area,foot+Vector2(202,-39))
		print("White light samples: ",inner," ",fringe," ",far)
		check(inner.r>.80 and absf(inner.r-inner.g)<.014 and absf(inner.r-inner.b)<.014 and fringe.r>far.r and fringe.r<inner.r and absf(far.r-104./255.)<.015,"Real Test ground has brilliant white near light, taper and unchanged far ground")
		area.elapsed+=40.;area.queue_redraw()
		var b:=await capture()
		check(area.preview_texture.get_image().get_data()==lit_body.get_data(),"Actual illuminated sprite texels remain exact after forty seconds")
		check(pixel(b,area,foot+Vector2(48,-39))==inner and pixel(b,area,foot+Vector2(124,-39))==fringe,"Actual ground pixels unchanged after forty-second flame-clock shift")
		area.player+=Vector2(112,0);area.queue_redraw()
		var moved:=await capture()
		check(pixel(moved,area,area.player+Vector2(48,-39))==inner and pixel(moved,area,foot+Vector2(-80,-39)).r<.43,"Real white illumination translates with actor and leaves prior location")
		area.player=foot;area.queue_redraw()
		var final:=await capture()
		check(final.save_png(OS.get_temp_dir().path_join("kg-angel-self-light-test.png"))==OK,"Actual luminous Test capture")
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
	studio.clip="Idle";studio.clock=0.;studio.model.last=[];studio._process(0.)
	if graphical:check(studio.image.texture.get_image().get_data()==studio.model.fine_pixels().get_data(),"Ordinary Studio sprite remains exact original pigment")
	tuning.open_studio_test();await frames()
	area=tuning.studio_test;area.set_physics_process(false)
	check(not area.angel_preview,"Ordinary Test actor remains nonemitting")
	if graphical:
		area.player=foot;area.queue_redraw()
		var normal:=await capture()
		check(area.preview_texture.get_image().get_data()==area.preview_model.fine_pixels().get_data(),"Ordinary Test sprite remains exact original pigment")
		check(pixel(normal,area,foot+Vector2(48,-39)).is_equal_approx(Color("686868")),"Actual ordinary Test ground matches original byte-for-byte")
	print("Angel light audit: ",checks," checks, failures ",failures)
	quit(failures)
