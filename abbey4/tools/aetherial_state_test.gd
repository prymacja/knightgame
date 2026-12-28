extends SceneTree
const Art=preload("res://aetherial_art.gd")
const Light=preload("res://angel_light.gd")
const Mist=preload("res://demon_dispersal.gd")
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
				if maxf(c.r,maxf(c.g,c.b))!=0. or absf(c.a-.35)>.005:return false
				edge+=1
			else:
				var src:=source.get_pixelv(p)
				if absf(c.a-.4)>.005 or Vector3(c.r,c.g,c.b).distance_to(Vector3(src.r,src.g,src.b))>.005:return false
				inside+=1
	return edge>0 and inside>0 and before==source.get_data()
func pick(picker:OptionButton,index:int)->void:
	picker.select(index)
	picker.item_selected.emit(index)

func press(parent:Node,title:String)->bool:
	for button:Button in parent.find_children("*","Button",true,false):
		if button.text==title and button.is_visible_in_tree():
			button.pressed.emit()
			return true
	return false

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames()
	var target_dir:=OS.get_environment("AETHERIAL_CAPTURE_DIR")
	if target_dir.is_empty():target_dir=OS.get_temp_dir()
	root.get_texture().get_image().save_png(target_dir.path_join(name))

func expected_enemy(rig,state:int)->Image:
	var crop:=Art.image(rig.native_pixels,state)
	var expected:=Image.create_empty(rig.extent.size.x,rig.extent.size.y,false,Image.FORMAT_RGBA8)
	expected.fill(Color.TRANSPARENT)
	expected.blit_rect(crop,Rect2i(Vector2i.ZERO,crop.get_size()),Vector2i(rig.display_anchor()-rig.anchor))
	return expected

# Fall converts the last selected Dark live cell into a dynamic smoke
# image. The fatal key must preserve exactly the 35% outline / 40% native
# pigment oracle. Once smoke grows it no longer has an actor's contour or
# atlas material registration; compare to the independently seeded plume.
func check_dark_fall(studio,rig)->void:
	var fatal_ok:=true
	var vapor_ok:=true
	var gpu_ok:=true
	var source_ok:=true
	var tested:=0
	for heading in 8:
		studio.clip="Strike" if heading%2==0 else "Idle"
		studio.heading=heading;studio.clock=float((heading*3)%int(rig.motions()[studio.clip]));studio._process(0.)
		var source:Image=rig.native_pixels.duplicate()
		var material:PackedByteArray=rig.native_material.get_data()
		var anchor:Vector2=rig.anchor
		var region:Rect2i=rig.region
		var dark:=Art.image(source,Art.State.DARK)
		var cloud:=Mist.prepare(dark,anchor,hash(["penitent",heading]),"penitent")
		studio.clip="Fall";studio.clock=0.;studio._process(0.)
		var reuse:Texture2D=rig.display_texture()
		for f in Mist.FRAMES:
			studio.clock=float(f);studio._process(0.)
			var expected:=Mist.frame(cloud,float(f)/(Mist.FRAMES-1))
			var shown:Image=rig.display_pixels()
			vapor_ok=vapor_ok and shown.get_data()==expected.get_data() and rig.display_anchor()==Vector2(cloud.anchor) and studio.image.scale==Vector2(4.,4.) and rig.display_texture()==reuse and reuse is ImageTexture
			source_ok=source_ok and rig.region==region and rig.anchor==anchor and rig.native_pixels.get_data()==source.get_data() and rig.native_material.get_data()==material
			if f==0:
				fatal_ok=fatal_ok and audit(source,Art.State.DARK) and shown.get_region(Rect2i(Vector2i.ONE*Mist.PAD,dark.get_size())).get_data()==dark.get_data()
			elif f==Mist.FRAMES-1:vapor_ok=vapor_ok and not shown.get_used_rect().has_area()
			if DisplayServer.get_name()!="headless" and f in [0,Mist.FRAMES/2,Mist.FRAMES-1]:
				gpu_ok=gpu_ok and studio.image.texture.get_image().get_data()==expected.get_data()
			tested+=1
		studio.clip="Idle";studio.clock=0.;studio._process(0.)
		source_ok=source_ok and rig.display_pixels().get_data()==expected_enemy(rig,Art.State.DARK).get_data()
	check(fatal_ok,"Every directional Dark fatal cell preserves the exact original 35% contour and 40% interior alpha and geometry")
	check(vapor_ok and tested==8*Mist.FRAMES,"All %d Dark dynamic smoke frames reproduce the registered fatal source, native pivot and fully transparent final frame"%tested)
	check(source_ok,"Dynamic smoke leaves captured source pigment/material immutable and restores exact living Dark transform")
	if DisplayServer.get_name()!="headless":check(gpu_ok,"Actual Studio uploaded Dark Fall endpoints and plume midpoint match the independent smoke oracle")

func check_enemy(tuning,demo)->void:
	var studio=tuning.studio
	studio.set_process(false)
	choose(studio,"penitent")
	studio.playing=false;studio.turning=false
	pick(studio.motion_picker,studio.motion_values.find("Idle"));pick(studio.direction,2);studio.clock=0.;studio._process(0.)
	var rig=studio.enemy_model
	var selector:OptionButton=studio.enemy_state_picker
	check(selector.is_visible_in_tree() and selector.item_count==2 and selector.get_item_id(1)==Art.State.DARK and selector.get_item_text(1)=="Aetherial (Dark)" and not studio.angel_state_picker.is_visible_in_tree(),"Leaping Demon uniquely exposes Normal and Aetherial (Dark)")
	check(rig.aetherial_state()==Art.State.NORMAL and selector.selected==0 and studio.image.texture is AtlasTexture and rig._sheet==null,"Default Normal directly presents the untouched lazy production atlas")
	root.get_node("GamePointer").pointer_position=Vector2(45,715)
	await capture("leaping-demon-normal-studio.png")
	pick(selector,1);studio._process(0.)
	check(rig.aetherial_state()==Art.State.DARK and studio.image.texture is ImageTexture and studio.image.texture==rig.display_texture(),"Dark selection immediately updates the paused preview with a native texture")
	await capture("leaping-demon-dark-studio.png")
	var source_bytes:PackedByteArray=rig.sheet.get_data()
	var source_relief:PackedByteArray=rig.relief.get_data()
	var matched:=true
	var tested:=0
	var gpu_matched:=true
	var translucent:=true
	var reused:Texture2D=rig.display_texture()
	for motion in rig.motions():
		if motion=="Fall":continue # captured fatal Dark key and dynamic plume checked separately
		for heading in 8:
			for frame in rig.motions()[motion]:
				studio.clip=motion;studio.heading=heading;studio.clock=float(frame);studio._process(0.)
				var expected:=expected_enemy(rig,Art.State.DARK)
				translucent=translucent and audit(rig.native_pixels,Art.State.DARK)
				matched=matched and rig.display_pixels().get_data()==expected.get_data() and rig.native_pixels.get_data()==rig.sheet.get_region(rig.region).get_data() and rig.native_material.get_data()==rig.relief.get_region(rig.region).get_data() and studio.image.scale==Vector2(4.,4.) and rig.display_texture()==reused
				if DisplayServer.get_name()!="headless" and (frame==0 or frame==rig.motions()[motion]-1):
					gpu_matched=gpu_matched and studio.image.texture.get_image().get_data()==expected.get_data()
				tested+=1
	check(matched and tested==832,"All %d authored living Leaping Demon frames in eight headings preserve exact source geometry, native pitch, Dark pixels and reusable texture"%tested)
	check(translucent,"All authored living Demon frames use 35% black contours and 40% original interior; no opaque texels or filled holes")
	check_dark_fall(studio,rig)
	check(source_bytes==rig.sheet.get_data() and source_relief==rig.relief.get_data(),"Every authored pigment and material atlas byte remains untouched")
	if DisplayServer.get_name()!="headless":
		check(gpu_matched,"Actual Studio uploaded Dark pixels match the native oracle at the endpoints of every living directional motion")
	studio.clip="Idle";studio.heading=2;studio.clock=0.;studio._process(0.)
	studio.palette_pickers.Flesh.color_changed.emit(Color("8e5c4a"));studio._process(0.)
	var tinted:Image=rig.native_pixels.duplicate()
	check(tinted.get_data()!=rig.sheet.get_region(rig.region).get_data() and rig.display_pixels().get_data()==expected_enemy(rig,Art.State.DARK).get_data(),"Custom palette remains editable below the spectral transform")
	pick(selector,0);studio._process(0.)
	check(rig.display_pixels().get_data()==expected_enemy(rig,Art.State.NORMAL).get_data() and rig.native_pixels.get_data()==tinted.get_data(),"Normal restores the custom palette exactly")
	studio.palette_pickers.Flesh.color_changed.emit(Color(rig.default_palette("penitent").Flesh));studio._process(0.)
	check(studio.image.texture is AtlasTexture and rig.native_pixels.get_data()==rig.sheet.get_region(rig.region).get_data(),"Restoring the original palette returns directly to the Normal atlas")
	pick(selector,1);studio._process(0.)
	choose(studio,"cantor");studio._process(0.)
	check(not selector.is_visible_in_tree() and studio.enemy_model.aetherial_state()==Art.State.NORMAL and studio.image.texture is AtlasTexture,"Sorcerer Demon has no selector or leaked spectral state")
	choose(studio,"male");studio._process(0.)
	check(not selector.is_visible_in_tree() and not studio.angel_state_picker.is_visible_in_tree(),"Normal male remains free of spectral controls")
	choose(studio,"angel");studio._process(0.)
	check(not selector.is_visible_in_tree() and studio.angel_state_picker.is_visible_in_tree(),"Angel retains its separate Light-only selector")
	choose(studio,"penitent");studio._process(0.)
	check(selector.selected==1 and rig.aetherial_state()==Art.State.DARK,"Returning to the Leaping Demon retains its independent Dark selection")
	studio.clip="Strike";studio.clock=22.;studio.heading=3;studio._process(0.)
	var body:Dictionary=demo.inventory.body.duplicate(true)
	var look:Dictionary=rig.look.duplicate(true)
	check(press(studio,"Test"),"Actual Test button launches selected spectral Demon")
	await frames()
	var area=tuning.studio_test
	area.set_physics_process(false)
	area.player=Vector2(320,216);area.facing=Vector2.DOWN;area.pose_clip="Idle";area.pose_frame=0;area.queue_redraw()
	await frames()
	check(area.enemy_preview and area.preview_model!=rig and area.preview_model.look==look and area.preview_texture is ImageTexture,"Actual detached Test copies Dark state without sharing the original renderer")
	if DisplayServer.get_name()!="headless":
		check(area.preview_texture.get_image().get_data()==expected_enemy(area.preview_model,Art.State.DARK).get_data(),"Actual Test uses exact Dark native pose geometry and color")
	await capture("leaping-demon-dark-test.png")
	var start:Vector2=area.player
	area.advance_preview(.2,Vector2.RIGHT,false,false)
	area.queue_redraw();await frames()
	check(area.player.x>start.x and area.pose_clip=="Walk" and area.preview_model.aetherial_state()==Art.State.DARK,"Spectral Demon moves normally with the same visual state")
	area.request_enemy_action(area.preview_model.action())
	area.advance_preview(.32,Vector2.ZERO,false,false)
	area.queue_redraw();await frames()
	check(area.pose_clip=="Strike" and area.preview_model.aetherial_state()==Art.State.DARK and area.preview_model.display_pixels().get_data()==expected_enemy(area.preview_model,Art.State.DARK).get_data(),"Gameplay-style Test strike retains the exact Dark transform")
	await capture("leaping-demon-dark-strike.png")
	area.preview_model.look.aetherial=Art.State.NORMAL
	check(press(area,"Return to Studio"),"Actual Return to Studio closes detached Test")
	await frames()
	studio.set_process(false)
	check(studio.enemy_model.look==look and studio.clip=="Strike" and int(studio.clock)==22 and studio.heading==3 and selector.selected==1,"Detached Test edits do not change the Studio state or paused pose")
	check(press(studio,"Back to Navigation"),"Actual Back to Navigation closes Studio")
	await frames()
	tuning.open_studio();await frames()
	studio=tuning.studio;studio.set_process(false)
	check(studio.body_type=="penitent" and studio.enemy_model.look==look and studio.enemy_state_picker.selected==1 and studio.heading==3 and int(studio.clock)==22 and studio.clip=="Strike","Reopening remembers Dark state, paused heading and frame")
	check(demo.inventory.body==body,"Spectral preview never changes active player's inventory")

func run()->void:
	var raw:=Image.create_empty(9,9,false,Image.FORMAT_RGBA8)
	raw.fill_rect(Rect2i(1,1,7,7),Color.BROWN)
	raw.set_pixel(4,4,Color.TRANSPARENT)
	check(audit(raw,Art.State.LIGHT) and audit(raw,Art.State.DARK),"Light preserves every native pigment at 40% opacity, with no opaque rim; Dark keeps 40% native interior and a translucent 35% black rim")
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
	check(studio.angel_state_picker.is_visible_in_tree() and studio.angel_state_picker.item_count==2 and studio.angel_state_picker.get_item_text(1)=="Aetherial (Light)","Angel offers Normal and Aetherial (Light)")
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
	await check_enemy(tuning,demo)
	print("Aetherial audit: ",checks," checks, ",failures," failures")
	quit(failures)
