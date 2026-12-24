extends SceneTree
# Real generated upper/middle floor and static viewport registration.
const Paving=preload("res://paving.gd")
const Masonry=preload("res://masonry.gd")
const Layout=preload("res://expedition/layout.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://themed-paving-test"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	var actual:=DisplayServer.get_name()!="headless"
	for depth in [0,3]:
		var expected:int=depth/3
		var t:=Time.get_ticks_msec()
		demo._enter_floor(depth)
		while demo.loading_floor and Time.get_ticks_msec()-t<30000:await process_frame
		await process_frame
		var stage=demo.stage
		check(stage!=null and not demo.loading_floor,"Generated depth %d loads in %d ms"%[depth+1,Time.get_ticks_msec()-t])
		if stage==null:continue
		stage.set_process(false)
		stage.set_physics_process(false)
		stage.resume_game()
		stage.enemies.clear()
		var tile:Paving=stage.painting.tiles
		var masonry:Masonry=stage.painting.masonry
		var pigment:Image=Paving.DEPTH_TILES[expected].get_image()
		var material:Image=Paving.DEPTH_MATERIALS[expected].get_image()
		check(tile.environment_theme==expected and masonry.environment_theme==expected,"Actual upper/middle theme selection")
		check(pigment.get_size()==Vector2i(512,512) and material.get_size()==pigment.get_size(),"Wide paired native pages imported without scaling")
		check(masonry.wall_pigment==Paving.DEPTH_TILES[expected] and masonry.wall_material.get_size()==Vector2(512,128),"Wall uses exact floor pigment bottom strip and paired registered 512x128 material")
		check(masonry.strip_height==256. and stage.light.get_shader_parameter("strip_height")==256. and stage.painting.material.get_shader_parameter("strip_height")==256.,"Existing physical wall projection period unchanged")
		var sample_count:=0
		var mismatch:=0
		var registered:=masonry.wall_material.get_image()
		for y in range(0,128,3):
			for x in range(0,512,5):
				var r:=registered.get_pixel(x,y)
				var orig:=material.get_pixel(x,material.get_height()-128+y)
				if roundi(r.b*255.)!=240+roundi(orig.b*15.) or r.g!=1.:mismatch+=1
				sample_count+=1
		check(sample_count>4000 and mismatch==0,"Exact wall mortar/elevation-tag source registration")
		if not actual:continue
		var room:Rect2=tile.floor_regions[0]
		for reg:Rect2 in tile.floor_regions:
			if reg.get_area()>room.get_area():room=reg
		stage.player=stage._resolve_player(room.get_center())
		stage.direction=Vector2.UP
		stage.mouse_in_window=false
		stage.settings.global_light=.91
		stage.settings.distance=36.
		stage.zoom_distance=-1.
		stage._set_distance(1.)
		stage._process(.01)
		stage.painting.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var native:Image=tile.get_viewport().get_texture().get_image()
		var material_native:Image=tile.relief.get_viewport().get_texture().get_image()
		var bounds:Rect2=tile.generated_bounds
		var actual_n:=0
		var actual_material_n:=0
		var sampled:=0
		for region:Rect2 in tile.floor_regions:
			for y in range(int(region.position.y)+8,int(region.end.y)-8,14):
				for x in range(int(region.position.x)+8,int(region.end.x)-8,14):
					var world:=Vector2(x,y)
					if tile.water_rows.any(func(r):return r.has_point(world)):continue
					var at:=Vector2i(((world-bounds.position)*.5).floor())
					if not Rect2i(Vector2i.ZERO,native.get_size()).has_point(at):continue
					var texel:=Vector2i(posmod(at.x,512),posmod(at.y,512))
					if native.get_pixelv(at).is_equal_approx(pigment.get_pixelv(texel)):actual_n+=1
					if material_native.get_pixelv(at).is_equal_approx(material.get_pixelv(texel)):actual_material_n+=1
					sampled+=1
		print("Paired viewport matching pigment/material ", actual_n,"/",actual_material_n," of ",sampled)
		check(sampled>500 and actual_n>=sampled*.98 and actual_material_n>=sampled*.98,"GPU actual static floor pigment and relief align at native pitch")
		var black:=true
		for region:Rect2 in stage.plan.get("outside",[]):
			var at:=Vector2i(((region.get_center()-bounds.position)*.5).floor())
			if Rect2i(Vector2i.ZERO,native.get_size()).has_point(at) and native.get_pixelv(at).get_luminance()>.01:black=false
		check(black,"No extended large-page overdraw beyond floor footprint")
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("themed-paving-depth-%d-wide.png"%(depth+1)))
		stage.settings.distance=16.
		stage.zoom_distance=-1.
		stage._set_distance(1.)
		stage._process(.01)
		stage.painting.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("themed-paving-depth-%d-normal.png"%(depth+1)))
	print("Themed paving audit: ",checks," checks, ",failures," failures")
	quit(failures)
