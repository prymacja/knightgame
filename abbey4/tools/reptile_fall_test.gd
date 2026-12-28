extends SceneTree
# Native poses, real Studio/Test playback and physically grounded caster
# checks for the five deliberately different reptilian death actions.
const STUDIO=preload("res://sprite_studio.gd")
const AREA=preload("res://sprite_test_area.gd")
const KINDS=["giant_snake","two_legged_snake","winged_snake","king_cobra","basilisk"]
const CASTERS=preload("res://art/enemy_shadow_voxels.res")
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",label)
func settle()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func native_equal(a:Image,b:Image)->bool:
	return a.get_size()==b.get_size() and a.get_data()==b.get_data()
func visible_equal(a:Image,b:Image)->bool:
	if a.get_size()!=b.get_size():return false
	var x:=a.get_data();var y:=b.get_data()
	for i in range(0,x.size(),4):
		if x[i+3]!=y[i+3] or (x[i+3]>0 and (x[i]!=y[i] or x[i+1]!=y[i+1] or x[i+2]!=y[i+2])):return false
	return true
func framebuffer_exact(screen:Image,art:Image,origin:Vector2)->bool:
	for y in art.get_height():
		for x in art.get_width():
			var p:=art.get_pixel(x,y)
			if p.a<.99:continue
			var xy:=Vector2i((origin+Vector2(x+.5,y+.5)*4.).floor())
			if not Rect2i(Vector2i.ZERO,screen.get_size()).has_point(xy):return false
			var q:=screen.get_pixelv(xy)
			if absf(p.r-q.r)>.012 or absf(p.g-q.g)>.012 or absf(p.b-q.b)>.012:return false
	return true
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var studio:=STUDIO.new()
	root.add_child(studio)
	await settle()
	studio.set_process(false);studio.playing=false
	if graphical:root.warp_mouse(Vector2(30,40))
	var models:Dictionary=CASTERS.get_meta("models")
	for kind:String in KINDS:
		studio._set_body_type(kind)
		await settle()
		var rig=studio.enemy_model
		check(rig.motions().get("Fall",0)==8,kind+" native fall selection")
		var frame_model:Dictionary=models[kind]
		var b0:Array=frame_model.bounds[42]
		var b1:Array=frame_model.bounds[43]
		var b2:Array=frame_model.bounds[44]
		var b6:Array=frame_model.bounds[48]
		var b7:Array=frame_model.bounds[49]
		check(b6==b7 and b6[2]>=-4 and float(b6[5]-b6[2])<float(max(b1[5]-b1[2],b2[5]-b2[2]))*.72,kind+" grounded settled geometry after raised recoil")
		check(frame_model.bounds.size()==50 and b0!=b6,kind+" ordinary caster spans retained with authored collapse")
		studio.clip="Fall"
		if graphical:studio.motion_picker.select(studio.motion_values.find("Fall"))
		var on_screen:=true
		for heading in range(8):
			var frames:Array[Image]=[]
			var exact:=true
			var hashes:Dictionary={}
			for phase in range(8):
				studio.heading=heading;studio.clock=float(phase)
				if graphical:studio.direction.select(heading)
				studio._process(0.)
				var art:Image=rig.fine_pixels().duplicate()
				frames.append(art)
				exact=exact and native_equal(art,rig.sheet.get_region(rig.region)) and native_equal(rig.native_material,rig.relief.get_region(rig.region))
				hashes[hash(art.get_data())]=true
				if graphical and phase in [0,2,4,7]:
					await settle()
					var screen:=root.get_texture().get_image()
					on_screen=on_screen and framebuffer_exact(screen,rig.display_pixels(),studio.image.get_global_rect().position)
					if heading in [1,4]:screen.save_png(OS.get_temp_dir().path_join("reptile-fall-%s-%d-%d.png"%[kind,heading,phase]))
			check(exact and hashes.size()>=6 and visible_equal(frames[6],frames[7]),kind+" authored pigment/material and no post-settle snap heading "+str(heading))
		if graphical:check(on_screen,kind+" actual Studio Fall framebuffer across eight headings")
		var area:=AREA.new()
		area.configure_preview(rig,kind,{})
		root.add_child(area);await settle();area.set_physics_process(false)
		var test_ok:=true
		for heading in range(8):
			area.request_enemy_action("Idle")
			area.facing=Vector2.from_angle(heading*TAU/8.)
			area.aim_valid=false
			area.request_enemy_action("Fall")
			var seen:Dictionary={}
			for i in range(48):
				area.advance_preview(.05,Vector2.ZERO,false,false)
				if area.pose_clip=="Fall":seen[area.pose_frame]=true
			test_ok=test_ok and seen.size()==8 and area.enemy_down and area.pose_clip=="Fall" and area.pose_frame==7
			area.advance_preview(.4,Vector2.RIGHT,false,false)
			test_ok=test_ok and area.pose_frame==7 and area.enemy_down
		check(test_ok,kind+" real Test plays all eight Fall cells and holds corpse across all headings")
		area.queue_free();await settle()
	print("Reptile Fall audit: ",checks," checks; ",failures," failures")
	quit(failures)
