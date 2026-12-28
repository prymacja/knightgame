extends SceneTree
# Original-palette previews sample the production texture, not an uploaded
# crop. Test all available creatures, incl. fixed-cell bear/wild animals,
# across every Studio frame and the playable Test entry point.
const Studio=preload("res://sprite_studio.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const Tongue=preload("res://toad_tongue.gd")
const Kind=preload("res://enemy_kind.gd")
const Mist=preload("res://demon_dispersal.gd")
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func settle()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw

func framebuffer_matches(screen:Image,art:Image,origin:Vector2,pitch:float)->bool:
	var rect:=art.get_used_rect()
	for y:int in range(rect.position.y,rect.end.y):
		for x:int in range(rect.position.x,rect.end.x):
			var c:=art.get_pixel(x,y)
			if c.a<.99:continue
			var point:=Vector2i((origin+Vector2(x+.5,y+.5)*pitch).floor())
			if not Rect2i(Vector2i.ZERO,screen.get_size()).has_point(point):return false
			var actual:=screen.get_pixelv(point)
			if absf(c.r-actual.r)>.012 or absf(c.g-actual.g)>.012 or absf(c.b-actual.b)>.012:return false
	return true

# Demon Fall has a procedural native pigment texture, not an authored
# atlas crop. Test it separately without relaxing any living clip witness.
# Witness the actual preceding pose (different attack/idle frames in every
# heading), the correct profile, and the independently prepared vapor.
func demon_fall_studio(studio,model,kind:String)->int:
	var geometry:=true
	var registration:=true
	var unmodified:=true
	var stage_ok:=true
	var gpu_ok:=true
	var tested:=0
	var atlas_bytes:PackedByteArray=model.sheet.get_data()
	var relief_bytes:PackedByteArray=model.relief.get_data()
	var canvas_id:int=model.stable_preview.get_instance_id()
	for h:int in 8:
		studio.heading=h
		studio.clip=model.action() if h%2==0 else "Idle"
		studio.clock=float((h*3)%int(model.motions()[studio.clip]))
		studio._process(0.)
		var live:Image=model.native_pixels.duplicate()
		var relief:PackedByteArray=model.native_material.get_data()
		var pivot:Vector2=model.anchor
		var cell:Rect2i=model.region
		var expected:=Mist.prepare(live,pivot,hash([kind,h]),kind)
		studio.clip="Fall";studio.clock=0.;studio._process(0.)
		# Cloud stage reserves additional height; allow the real container
		# its normal layout pass, then measure the fixed cloud ground pivot.
		await settle()
		studio._process(0.)
		var shown:Texture2D=studio.image.texture
		var rid:=shown.get_rid()
		var foot:Vector2=studio.image.position+model.display_anchor()*4.
		for f:int in Mist.FRAMES:
			studio.clock=float(f);studio._process(0.)
			var image:=Mist.frame(expected,float(f)/(Mist.FRAMES-1))
			var actual:Image=model.display_pixels()
			var bounds:=actual.get_used_rect()
			geometry=geometry and actual.get_data()==image.get_data() and actual.get_size()==Vector2i(expected.size) and model.display_anchor()==Vector2(expected.anchor)
			if f==0:
				geometry=geometry and actual.get_region(Rect2i(Vector2i.ONE*Mist.PAD,live.get_size())).get_data()==live.get_data() and bounds.has_area()
			elif f==Mist.FRAMES-1:geometry=geometry and not bounds.has_area()
			registration=registration and studio.image.texture==shown and shown is ImageTexture and shown.get_rid()==rid and studio.image.scale==Vector2.ONE*4. and studio.image.position+model.display_anchor()*4.==foot
			unmodified=unmodified and model.region==cell and model.anchor==pivot and model.native_pixels.get_data()==live.get_data() and model.native_material.get_data()==relief
			if bounds.has_area():
				var art_region:=Rect2(studio.image.position+Vector2(bounds.position)*4.,Vector2(bounds.size)*4.)
				stage_ok=stage_ok and Rect2(Vector2.ZERO,studio.preview_stage.size).encloses(art_region)
			if graphical and f in [0,Mist.FRAMES/2,Mist.FRAMES-1]:
				await settle()
				gpu_ok=gpu_ok and shown.get_image().get_data()==image.get_data()
				# At the opaque fatal key the actual Studio framebuffer
				# must carry the exact original native source at its pivot.
				if f==0:gpu_ok=gpu_ok and framebuffer_matches(root.get_texture().get_image(),image,studio.image.get_global_rect().position,4.)
			tested+=1
		studio.clip="Idle";studio.clock=0.;studio._process(0.)
		registration=registration and studio.image.texture==model.preview_atlas and model.stable_preview.get_instance_id()==canvas_id
		await settle()
		studio._process(0.)
	check(tested==8*Mist.FRAMES and geometry,kind+" all dynamic Fall frames reproduce the correct native fatal cell, species-specific smoke and transparent end")
	check(registration,kind+" dynamic Fall owns one reusable upload per heading with a fixed native ground pivot; Idle restores original atlas")
	check(stage_ok,kind+" all actual dynamic Fall silhouettes fit the settled native Studio stage")
	check(unmodified and atlas_bytes==model.sheet.get_data() and relief_bytes==model.relief.get_data(),kind+" dissolving pigment never modifies its captured native source, material or complete atlases")
	if graphical:check(gpu_ok,kind+" actual Studio uploads and fatal-frame framebuffer match the independent dynamic smoke oracle")
	return tested

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var studio:=Studio.new()
	root.add_child(studio)
	await settle()
	studio.set_process(false);studio.playing=false
	if graphical:root.warp_mouse(Vector2(30,40))
	var frame_total:=0
	var vapor_total:=0
	for kind:String in Rig.ids():
		if kind=="skeleton":continue # the modular wardrobe is not an enemy atlas
		studio._set_body_type(kind)
		await settle()
		var model:=studio.enemy_model
		var motions:Dictionary=model.motions()
		var locomotion:="Fly" if motions.has("Fly") else "Run" if motions.has("Run") else "Walk"
		var action:=model.action()
		var required:=[ "Idle",locomotion]
		if not action.is_empty():required.append(action)
		var registered:=true
		for expected:String in required:
			registered=registered and motions.has(expected) and studio.motion_values.has(expected)
		check(registered,kind+" actual Idle/locomotion and any declared action are in the native rig and Studio picker")
		# A broken registration is an explicit test failure, not a
		# dictionary-access exception that hangs the runner until timeout.
		if not registered:continue
		if kind in ["hare","doe"]:
			var expected_passive:Array=["Idle","Idle Dig","Idle Alert","Run","Fall"] if kind=="hare" else ["Idle","Idle Paw","Run","Fall"]
			check(motions.keys()==expected_passive and action.is_empty(),kind+" passive contract includes Idle/Run, authored ambient actions and terminal Fall, no attack")
		var canvas_id:=model.stable_preview.get_instance_id()
		var texture_id:=RID()
		var fixed_foot:=Vector2.INF
		var ok:=true
		var crop_ok:=true
		var inside:=true
		var all_frames:=0
		for clip:String in model.motions():
			if Kind.demon(kind) and clip=="Fall":continue # independently verified dynamic pigment below
			studio.clip=clip
			for h:int in 8:
				studio.heading=h
				for f:int in model.motions()[clip]:
					studio.clock=float(f)
					studio._process(0.)
					var body:=model.fine_pixels()
					var offset:=Vector2i(model.display_anchor()-model.anchor)
					var crop:=Rect2i(offset,body.get_size())
					var used:=body.get_used_rect()
					var complete:=model.display_pixels()
					crop_ok=crop_ok and complete.get_region(crop).get_data()==body.get_data() and complete.get_used_rect()==Rect2i(offset+used.position,used.size) and body.get_data()==model.sheet.get_region(model.region).get_data() and model.native_material.get_data()==model.relief.get_region(model.region).get_data()
					var display:Texture2D=studio.image.texture
					var anchor:=model.display_anchor()
					var actual_bounds:=complete.get_used_rect()
					if kind=="giant_toad" and clip=="Strike":
						anchor=Vector2(Tongue.PREVIEW_ANCHOR)
						var tongue:=Tongue.preview_sprite(body,model.anchor,f,h,func(c):return c)
						actual_bounds=tongue.get_used_rect()
						ok=ok and display is ImageTexture and display.get_size()==Vector2(tongue.get_size())
					else:
						if not texture_id.is_valid():texture_id=display.get_rid()
						ok=ok and display is AtlasTexture and display==model.preview_atlas and display.get_rid()==texture_id and display.get_size()==Vector2(model.extent.size) and model.recolor_texture==null
						ok=ok and Rect2i(model.preview_atlas.region)==model.region and model.preview_atlas.margin==Rect2(Vector2(offset),Vector2(model.extent.size-model.region.size))
					var foot:=studio.image.position+anchor*4.
					if not fixed_foot.is_finite():fixed_foot=foot
					ok=ok and fixed_foot==foot and model.stable_preview.get_instance_id()==canvas_id and studio.image.scale==Vector2.ONE*4.
					var art_region:=Rect2(studio.image.position+Vector2(actual_bounds.position)*4.,Vector2(actual_bounds.size)*4.)
					inside=inside and Rect2(Vector2.ZERO,studio.preview_stage.size).encloses(art_region)
					all_frames+=1
		frame_total+=all_frames
		check(crop_ok and all_frames>0,kind+" every Studio registered atlas body crop reconstructs exact production pigment/material")
		check(ok,kind+" original-palette poses share one source atlas RID, integer margin, fixed native pitch and ground pivot")
		check(inside,kind+" all registered atlas silhouettes (including tongue) fit Studio stage")
		if Kind.demon(kind):
			check(int(motions.Fall)==Mist.FRAMES and studio.motion_values.has("Fall") and is_equal_approx(model.fps("Fall"),float(Mist.FRAMES)/Mist.DURATION),kind+" actual Fall entry uses the dynamic smoke clock")
			vapor_total+=await demon_fall_studio(studio,model,kind)
		# The palette editor only changes pigment. A physical mask remains
		# identical, custom palette reuses one stable upload, restoration
		# returns to the original source AtlasTexture.
		var palette_ok:=true
		var palette:=Rig.default_palette(kind)
		if not palette.is_empty():
			var key:String=palette.keys()[0]
			model.look.palette[key]="eb27b8"
			studio.clip=locomotion;studio.heading=0;studio.clock=0.;studio._process(0.)
			var edited:=model.display_texture()
			palette_ok=edited is ImageTexture and edited.get_size()==Vector2(model.extent.size)
			for h:int in 8:
				studio.heading=h;studio.clock=float(h%int(motions[locomotion]));studio._process(0.)
				palette_ok=palette_ok and model.display_texture()==edited and model.native_material.get_data()==model.relief.get_region(model.region).get_data()
			if graphical:
				await settle()
				palette_ok=palette_ok and framebuffer_matches(root.get_texture().get_image(),model.display_pixels(),studio.image.get_global_rect().position,4.)
			model.look.palette=palette
			studio._process(0.)
			palette_ok=palette_ok and studio.image.texture==model.preview_atlas
		check(palette_ok,kind+" edited palette remains stable and reset returns to production atlas")
		if graphical:
			var graphical_ok:=true
			var full:=kind in ["bear","boar","giant_rat","giant_toad","dragon","drake","penitent","cantor"]
			for clip:String in required:
				studio.motion_picker.select(studio.motion_values.find(clip))
				studio.clip=clip
				for h:int in (range(8) if full else [1]):
					studio.heading=h
					studio.direction.select(h)
					studio.clock=float(int(model.motions()[clip])/2)
					studio._process(0.)
					await settle()
					var art:=model.display_pixels()
					if kind=="giant_toad" and clip=="Strike":
						art=Tongue.preview_sprite(model.fine_pixels(),model.anchor,int(studio.clock),h,func(c):return c)
					var screen:=root.get_texture().get_image()
					graphical_ok=graphical_ok and framebuffer_matches(screen,art,studio.image.get_global_rect().position,4.)
					if full and h in [0,2,4,6]:screen.save_png(OS.get_temp_dir().path_join("enemy-registration-%s-%s-%d.png"%[kind,clip,h]))
			check(graphical_ok,kind+" actual Studio rendered exact source/tongue texels")
		var area:=Area.new()
		area.configure_preview(model,kind,{})
		root.add_child(area)
		await settle()
		area.set_physics_process(false)
		var stage_ok:=true
		for h:int in 8:
			area.player=area.TEST_EXTENT*.5
			area.advance_preview(20.,Vector2.from_angle(h*TAU/8.),false,false)
			var box:=Rect2(area.player+Vector2(model.extent.position)*2.,Vector2(model.extent.size)*2.)
			stage_ok=stage_ok and Rect2(Vector2.ZERO,area.TEST_EXTENT).encloses(box)
		check(stage_ok,kind+" actual Test movement keeps the whole body rectangle inside each diagonal and cardinal stage edge")
		if graphical:
			var view_ok:=true
			var test_clips:=[locomotion]
			if not action.is_empty():test_clips.append(action)
			for test_clip:String in test_clips:
				for h:int in (range(8) if kind in ["bear","boar","giant_rat","giant_toad","dragon","drake"] and test_clip==action else [1]):
					area.player=area.TEST_EXTENT*.5
					area.pose_clip=test_clip
					area.pose_frame=int(motions[test_clip])/2
					area.facing=Vector2.from_angle(h*TAU/8.)
					area.enemy_action="" # body only, separately aimed toad ribbon has dedicated tests
					area.queue_redraw()
					await settle()
					var shown:=area.preview_model.display_pixels() as Image
					var origin:Vector2=(area.player.snapped(Vector2.ONE*2.)-area.preview_model.display_anchor()*2.)*area.size/area.TEST_EXTENT
					var screen:=root.get_texture().get_image()
					view_ok=view_ok and area.preview_texture is AtlasTexture and framebuffer_matches(screen,shown,origin,4.)
					if kind=="bear" and test_clip==action and h in [0,2,4,6]:screen.save_png(OS.get_temp_dir().path_join("enemy-registration-bear-test-%d.png"%h))
			check(view_ok,kind+" actual Test drawing samples the registered atlas directly")
		area.queue_free()
		await settle()
	print("Enemy Studio atlas registration: ",checks," checks, ",failures," failures; ",frame_total," atlas poses, ",vapor_total," dynamic vapor poses")
	quit(failures)
