extends SceneTree
# Exercise the exact UI/texture path for variable-sized trimmed serpent
# cells. CPU native crop checks still use the real production texture.
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const Race=preload("res://enemy_studio_rig.gd")
const Kind=preload("res://enemy_kind.gd")
const SNAKES=["giant_snake","king_cobra","two_legged_snake","winged_snake"]
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func settle()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw

func pixel_check(screen:Image,art:Image,origin:Vector2,scale_factor:float)->bool:
	# Pixel centers avoid fractional Control placement at arbitrary
	# desktop size. Compare real output before any CRT/viewport effects.
	var box:=art.get_used_rect()
	for y:int in range(box.position.y,box.end.y):
		for x:int in range(box.position.x,box.end.x):
			var pigment:=art.get_pixel(x,y)
			if pigment.a<.99:continue # edge AA not used as a solid proof
			var point:=Vector2i((origin+Vector2(x+.5,y+.5)*scale_factor).floor())
			if not Rect2i(Vector2i.ZERO,screen.get_size()).has_point(point):return false
			var c:=screen.get_pixelv(point)
			if absf(c.r-pigment.r)>.012 or absf(c.g-pigment.g)>.012 or absf(c.b-pigment.b)>.012:return false
	return true

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var studio:=Studio.new()
	root.add_child(studio)
	await settle()
	studio.set_process(false)
	studio.playing=false
	if graphical:root.warp_mouse(Vector2(30,40))
	for kind:String in SNAKES:
		studio._set_body_type(kind)
		await settle()
		var rig:=studio.enemy_model
		var exact:=true
		var static_texture:=true
		var stage_visible:=true
		var id:=RID()
		var locked_position:=Vector2.INF
		var native_size:=rig.extent.size
		var canvas_id:=rig.stable_preview.get_instance_id()
		var dimensions:Dictionary={}
		var occupied:=0
		for clip:String in rig.motions():
			studio.clip=clip
			for h:int in 8:
				studio.heading=h
				for f:int in rig.motions()[clip]:
					studio.clock=float(f)
					studio._process(0.)
					var native:=rig.fine_pixels()
					var canvas:=rig.display_pixels()
					var offset:=Vector2i(rig.display_anchor()-rig.anchor)
					var crop:=Rect2i(offset,native.get_size())
					var used:=native.get_used_rect()
					dimensions[native.get_size()]=true
					exact=exact and Rect2i(Vector2i.ZERO,canvas.get_size()).encloses(crop) and canvas.get_region(crop).get_data()==native.get_data() and canvas.get_used_rect()==Rect2i(offset+used.position,used.size) and native.get_data()==rig.sheet.get_region(rig.region).get_data()
					exact=exact and rig.native_material.get_data()==rig.relief.get_region(rig.region).get_data()
					occupied+=1
					if not id.is_valid():id=studio.image.texture.get_rid();locked_position=studio.image.position
					static_texture=static_texture and studio.image.texture.get_rid()==id and studio.image.position==locked_position and canvas.get_instance_id()==canvas_id and studio.image.size==Vector2(native_size) and studio.image.texture.get_size()==Vector2(native_size) and studio.image.scale==Vector2.ONE*4.
					var art_region:=Rect2(studio.image.position+Vector2(canvas.get_used_rect().position)*4.,Vector2(canvas.get_used_rect().size)*4.)
					stage_visible=stage_visible and Rect2(Vector2.ZERO,studio.preview_stage.size).encloses(art_region)
		check(exact and occupied==400,kind+" all 400 exact cropped atlas pigment and material restored on native ground pivot")
		check(static_texture and dimensions.size()>12,kind+" all variable-sized source poses use same canvas, texture RID, control size, pivot and native pitch")
		check(stage_visible,kind+" all headings and clips fit native Studio preview unobstructed")
		# Palette recoloring remains local to the same authored IDs; no
		# missing or doubled pixels in trimmed-frame padding.
		var palette_ok:=true
		for h:int in 8:
			rig.look.palette=Race.default_palette(kind)
			rig.render("Strike",5,h)
			var original:Image=rig.fine_pixels().duplicate()
			var source_mask:PackedByteArray=rig.native_material.get_data()
			var origin:=Vector2i(rig.display_anchor()-rig.anchor)
			rig.look.palette.Scales="ad3731"
			rig.render("Strike",5,h)
			var changed:=0
			for y:int in original.get_height():
				for x:int in original.get_width():
					var at:=Vector2i(x,y)
					var before:=original.get_pixelv(at)
					var after:=rig.fine_pixels().get_pixelv(at)
					if before!=after:
						changed+=1
						palette_ok=palette_ok and before.a==after.a and rig._group_at(before,rig.region.position+at)=="Scales"
			palette_ok=palette_ok and changed>0 and rig.native_material.get_data()==source_mask and rig.display_pixels().get_region(Rect2i(origin,original.get_size())).get_data()==rig.fine_pixels().get_data()
		check(palette_ok,kind+" real Scale palette edits in all 8 directions preserve mask and anchor")
		rig.look.palette=Race.default_palette(kind)
		# Real graphical Studio capture, not the offline contact sheet.
		if graphical:
			var studio_pixels:=true
			for clip:String in ["Idle","Walk","Strike"]:
				studio.clip=clip
				studio.motion_picker.select(studio.motion_values.find(clip))
				for h:int in 8:
					studio.heading=h
					studio.direction.select(h)
					studio.clock=float(rig.motions()[clip]/2)
					studio._process(0.)
					await settle()
					var screen:=root.get_texture().get_image()
					studio_pixels=studio_pixels and pixel_check(screen,rig.display_pixels(),studio.image.get_global_rect().position,4.)
					screen.save_png(OS.get_temp_dir().path_join("snake-studio-%s-%s-%d.png"%[kind,clip,h]))
			check(studio_pixels,kind+" actual framebuffer matches every solid native texel across 24 Studio captures")
		var area:=Area.new()
		area.configure_preview(rig,kind,{})
		root.add_child(area)
		await settle()
		area.set_physics_process(false)
		var stage_ok:=true
		var timing_ok:=true
		for h:int in 8:
			var motion:=Vector2.from_angle(h*TAU/8.)
			area.player=area.TEST_EXTENT*.5
			area.aim_valid=false
			area.advance_preview(20.,motion,false,false)
			var extent:Rect2=Rect2(area.player+Vector2(rig.extent.position)*2.,Vector2(rig.extent.size)*2.)
			stage_ok=stage_ok and Rect2(Vector2.ZERO,area.TEST_EXTENT).encloses(extent)
			area.request_enemy_action("Strike")
			var profile:Dictionary=Kind.profile(kind)
			area.facing=motion
			area.enemy_action_facing=motion
			area.advance_preview(float(profile.wind),Vector2.ZERO,false,false)
			timing_ok=timing_ok and area.pose_clip=="Strike" and area.pose_frame==8
			extent=Rect2(area.player+Vector2(rig.extent.position)*2.,Vector2(rig.extent.size)*2.)
			stage_ok=stage_ok and Rect2(Vector2.ZERO,area.TEST_EXTENT).encloses(extent)
			area.advance_preview(float(profile.recover)+.02,Vector2.ZERO,false,false)
			timing_ok=timing_ok and area.enemy_action.is_empty()
		check(stage_ok and timing_ok,kind+" real Test movement and attack cannot crop at any edge; contact is authored Strike frame 8")
		if graphical:
			var test_pixels:=true
			var test_rid:=RID()
			for clip:String in ["Idle","Walk","Strike"]:
				for h:int in 8:
					area.player=area.TEST_EXTENT*.5
					area.pose_clip=clip
					area.facing=Vector2.from_angle(h*TAU/8.)
					area.pose_frame=int(rig.motions()[clip])/2
					area.queue_redraw()
					await settle()
					if not test_rid.is_valid():test_rid=area.preview_texture.get_rid()
					var shown:=area.preview_model.display_pixels() as Image
					var anchor:Vector2=area.preview_model.display_anchor()
					var origin:Vector2=(area.player.snapped(Vector2.ONE*2.)-anchor*2.)*area.size/area.TEST_EXTENT
					var screen:=root.get_texture().get_image()
					test_pixels=test_pixels and area.preview_texture.get_rid()==test_rid and pixel_check(screen,shown,origin,4.)
					screen.save_png(OS.get_temp_dir().path_join("snake-test-%s-%s-%d.png"%[kind,clip,h]))
			check(test_pixels,kind+" actual Test framebuffer matches 24 native poses using one continuous texture")
		area.queue_free()
		await settle()
	print("Snake Studio native registration: ",checks," checks, ",failures," failures")
	quit(failures)
