extends SceneTree
const Art=preload("res://aetherial_art.gd")
const Light=preload("res://angel_light.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func choose(studio,id:String)->void:
	var i:int=studio.entity_values.find(id)
	studio.body_picker.select(i)
	studio.body_picker.item_selected.emit(i)
func audit(source:Image,state:int)->bool:
	var before:=source.get_data()
	var ghost:=Art.image(source,state)
	var edge:=0
	var inside:=0
	for y in source.get_height():
		for x in source.get_width():
			var p:=Vector2i(x,y)
			var c:=ghost.get_pixelv(p)
			if not Art.occupied(source,p):
				if c.a!=0.:return false
			elif state==Art.State.LIGHT:
				var src:=source.get_pixelv(p)
				if absf(c.a-.4)>.005 or Vector3(c.r,c.g,c.b).distance_to(Vector3(src.r,src.g,src.b))>.005:return false
				if Art.contour(source,p):edge+=1
				else:inside+=1
			elif Art.contour(source,p):
				if c!=Color.BLACK:return false
				edge+=1
			else:
				if absf(c.a-Art.INTERIOR_ALPHA)>.005:return false
				inside+=1
	return edge>0 and inside>0 and before==source.get_data()
func run()->void:
	var raw:=Image.create_empty(9,9,false,Image.FORMAT_RGBA8)
	raw.fill_rect(Rect2i(1,1,7,7),Color.BROWN)
	raw.set_pixel(4,4,Color.TRANSPARENT)
	check(audit(raw,Art.State.LIGHT) and audit(raw,Art.State.DARK),"Light preserves every native pigment at 40% opacity, with no opaque rim; Dark unchanged")
	check(Art.image(raw,Art.State.NORMAL)==raw,"Normal path returns unmodified source")
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://aetherial-test-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.pause_stage();demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_studio();await frames()
	var studio=tuning.studio
	studio.playing=false;studio.turning=false
	check(not studio.angel_state_picker.is_visible_in_tree(),"Normal male has no Aetherial state selector")
	choose(studio,"angel");await frames()
	check(studio.angel_state_picker.is_visible_in_tree() and studio.angel_state_picker.item_count==2 and studio.angel_state_picker.get_item_text(1)=="Aetherial (Light)","Angel alone offers Normal and Aetherial (Light)")
	var all_ink:=true
	for motion:String in ["Idle","Walk","WingOpen","WingFlap","Protect"]:
		for heading in 8:
			studio.clip=motion;studio.heading=heading;studio.clock=3.;studio.model.last=[];studio._process(0.)
			all_ink=all_ink and audit(studio.model.pixels,Art.State.LIGHT) and audit(studio.model.pixels,Art.State.DARK)
	check(all_ink,"All 40 assembled Angel motion/heading samples preserve native geometry in both states")
	studio.heading=2;studio.clip="Idle";studio.clock=0.;studio.model.last=[];studio._process(0.)
	studio.angel_state_picker.select(1);studio.angel_state_picker.item_selected.emit(1);studio._process(0.)
	check(studio.model.look.aetherial==Art.State.LIGHT and not studio.angel_light.visible,"Selected state changes paused sprite and suppresses opaque light wash")
	if DisplayServer.get_name()!="headless":
		check(studio.image.texture.get_image().get_data()==Art.wardrobe_pixels(studio.model,Art.State.LIGHT).get_data(),"Actual Studio texture matches exact spectral pixels")
		await frames()
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("aetherial-angel-studio.png"))
	tuning.open_studio_test();await frames()
	var area=tuning.studio_test
	area.set_physics_process(false)
	area.player=Vector2(320,216);area.pose_clip="Idle";area.pose_frame=0;area.queue_redraw()
	await frames()
	check(area.angel_preview and area.preview_model.look.aetherial==Art.State.LIGHT,"Actual Test carries detached chosen Angel state")
	if DisplayServer.get_name()!="headless":
		check(area.preview_texture.get_image().get_data()==Art.wardrobe_pixels(area.preview_model,Art.State.LIGHT).get_data(),"Actual Test uses exact spectral texture")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("aetherial-angel-test.png"))
	# The distinct new wing hold must compose with the independently selected state.
	var protect_button:Button=null
	for button:Button in area.find_children("*","Button",true,false):
		if button.text=="Protect":protect_button=button;break
	check(protect_button!=null,"Aetherial Angel Test exposes the Protect action")
	if protect_button!=null:protect_button.pressed.emit()
	for i in 120:area.advance_preview(1./60.,Vector2.ZERO,false,false)
	area.queue_redraw();await frames()
	check(area.pose_clip=="Protect" and area.posed_rest=="Protect" and area.preview_model.look.aetherial==Art.State.LIGHT,"Protect holds with the independently selected Aetherial state")
	if DisplayServer.get_name()!="headless":
		check(area.preview_texture.get_image().get_data()==Art.wardrobe_pixels(area.preview_model,Art.State.LIGHT).get_data(),"Protect Test texture uses the same translucent native pigment")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("aetherial-angel-protect.png"))
	tuning.close_studio_test();await frames()
	studio.angel_state_picker.select(0);studio.angel_state_picker.item_selected.emit(0);studio._process(0.)
	check(studio.angel_light.visible and studio.model.look.aetherial==Art.State.NORMAL,"Switching to Normal restores steady Angel illumination")
	if DisplayServer.get_name()!="headless":
		check(studio.image.texture.get_image().get_data()==Light.lit_wardrobe_pixels(studio.model).get_data(),"Normal Angel pigment restored byte-exact")
	choose(studio,"male");await frames()
	check(not studio.angel_state_picker.is_visible_in_tree() and not studio.angel_light.visible,"Other body types expose no spectral options")
	print("Aetherial audit: ",checks," checks, ",failures," failures")
	quit(failures)
