extends SceneTree
# GPU-only regression: the native projected masonry tag must remain in its
# own namespace even where the relief atlas filter grazes the wall border.
# Seed 70019 reproduces the former symmetric yellow false embers in chapel.
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func run()->void:
	if DisplayServer.get_name()=="headless":
		print("Projected wall material regression requires a graphical renderer; skipped.")
		quit(0)
		return
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://projected-wall-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="70019"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.enemies.clear()
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm="torch"
	stage.inventory.set_condition("torch",1.,false)
	var chapel:Dictionary=stage.plan.special_rooms.filter(func(r):return r.kind=="chapel")[0]
	stage.player=chapel.bounds.get_center()
	stage.direction=Vector2.UP
	stage.mouse_in_window=false
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	for ambient:float in [.0,.91]:
		stage.settings.global_light=ambient
		stage._process(.01)
		stage.painting.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var material:Image=stage.surface_buffer.get_texture().get_image()
		var pigment:Image=stage.world_buffer.get_texture().get_image()
		var lit:Image=stage.lit.get_texture().get_image()
		var midpoint:=material.get_size()/2
		var wall_mats:=0
		var false_embers:=0
		var gleams:=0
		var flame:=0
		# Interior wall boundaries lie ten world units inside room footprint.
		# Sample the adjacent native texels, not a rescaled desktop screenshot.
		for wx:float in [chapel.bounds.position.x+10.,chapel.bounds.end.x-10.]:
			var native_x:=midpoint.x+roundi((wx-stage.player.x)*.5)
			for x in range(native_x-1,native_x+2):
				for y in range(midpoint.y-66,midpoint.y+82):
					var at:=Vector2i(x,y)
					var m:=material.get_pixelv(at)
					var p:=pigment.get_pixelv(at)
					var c:=lit.get_pixelv(at)
					var owner:=roundi(m.g*32.)-1
					if owner<0 or owner>=stage.walls.size():continue
					var wall:Rect2=stage.walls[owner]
					if wall.size.x>=wall.size.y:continue
					if absf(wx-wall.position.x)>22. and absf(wx-wall.end.x)>22.:continue
					if p.get_luminance()>.2:continue
					wall_mats+=1
					if m.b<=.93 and absf(m.b-.18)>.004:false_embers+=1
					if c.r>.65 and c.g>.45 and c.b<c.g*.8:gleams+=1
		for y in range(midpoint.y-60,midpoint.y+15):
			for x in range(midpoint.x-35,midpoint.x+35):
				var at:=Vector2i(x,y)
				var m:=material.get_pixelv(at)
				var c:=lit.get_pixelv(at)
				if m.b>.429 and m.b<.475 and m.g<.08 and c.r>.75:flame+=1
		check(wall_mats>40,"Sampled real native chapel wall material near both seams (ambient %.2f): %d"%[ambient,wall_mats])
		check(false_embers==0 and gleams==0,"No phantom ember material or hot yellow flecks on dark mortar (ambient %.2f): %d invalid, %d hot"%[ambient,false_embers,gleams])
		check(flame>=2,"Actual handheld torch flame remains bright (ambient %.2f): %d lit flame texels"%[ambient,flame])
		if "--preview" in OS.get_cmdline_user_args():
			var out:=OS.get_environment("TEMP")
			var suffix: String="dark" if ambient==0. else "bright"
			root.get_texture().get_image().save_png(out.path_join("projected-wall-"+suffix+".png"))
			material.save_png(out.path_join("projected-wall-"+suffix+"-material.png"))
			lit.save_png(out.path_join("projected-wall-"+suffix+"-native.png"))
	print("Projected wall tag checks ",checks," failures ",failures)
	quit(failures)
