extends SceneTree
# Run with the normal renderer at a fixed 60 fps. Inspect both the raw
# lantern output and the CRT result. The latter must not lift black levels.
var game
var failures := 0
var checks := 0
var preview := false

func check(ok: bool, label: String) -> void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failures += 1

func settle() -> void:
	for i in 12:
		await process_frame
		game.paused = false
		game.mouse_in_window = false
	await RenderingServer.frame_post_draw

func peak(frame: Image, region: Rect2i) -> float:
	var result := 0.
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			result = maxf(result,frame.get_pixel(x,y).get_luminance())
	return result

func sample(frame:Image,label:String,region:Rect2i)->float:
	var value:=peak(frame,region)
	print("Lighting pixel probe ",label,": ",snappedf(value,.0001))
	return value

func brighter_pixels(lit:Image,unlit:Image,region:Rect2i)->int:
	var count:=0
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			if lit.get_pixel(x,y).get_luminance()-unlit.get_pixel(x,y).get_luminance()>.02:
				count+=1
	return count

func darker_pixels(lit:Image,reference:Image,region:Rect2i)->int:
	var count:=0
	for y in range(region.position.y,region.end.y):
		for x in range(region.position.x,region.end.x):
			if lit.get_pixel(x,y).get_luminance()<reference.get_pixel(x,y).get_luminance()-.02:
				count+=1
	return count

func capture(label:String)->void:
	if not preview:return
	var directory:=OS.get_temp_dir().path_join("knightgame-lighting-gauntlet")
	DirAccess.make_dir_recursive_absolute(directory)
	var raw:=reference_frame()
	var raw_path:=directory.path_join(label+"_raw.png")
	var crt_path:=directory.path_join(label+"_crt.png")
	var material_path:=directory.path_join(label+"_material.png")
	raw.save_png(raw_path)
	root.get_texture().get_image().save_png(crt_path)
	game.surface_buffer.get_texture().get_image().save_png(material_path)
	print("Lighting capture ",raw_path)
	print("Lighting capture ",crt_path)
	print("Lighting capture ",material_path)

# Retain the complete unresized frame and all three native planes. The
# coordinate probes below use a 640 x 360 reference, but equality must
# not be able to hide one-pixel differences in the downsampled frame.
func buffers()->Dictionary:
	return {"frame":game.frame.get_texture().get_image().get_data(),
		"lit":game.lit.get_texture().get_image().get_data(),
		"pigment":game.world_buffer.get_texture().get_image().get_data(),
		"material":game.surface_buffer.get_texture().get_image().get_data()}

func same_buffers(reference:Dictionary,candidate:Dictionary)->bool:
	var exact:=true
	for key:String in reference:
		var equal:bool=reference[key]==candidate[key]
		if not equal:print("Changed buffer: ",key)
		exact=exact and equal
	return exact

func light_load(game,count:int)->Dictionary:
	var sources:=PackedVector2Array()
	for i in 9:sources.append(Vector2(10000.+float(i)*100.,10000.))
	game.light.set_shader_parameter("extra_lamps",sources)
	game.light.set_shader_parameter("extra_count",count)
	for i in 8:
		await process_frame
		await RenderingServer.frame_post_draw
	var result:=reference_frame()
	var native:=buffers()
	if preview:
		var directory:=OS.get_temp_dir().path_join("knightgame-lighting-gauntlet")
		DirAccess.make_dir_recursive_absolute(directory)
		var image_path:=directory.path_join("offscreen_"+str(count)+"_raw.png")
		result.save_png(image_path)
		print("Lighting load capture ",image_path)
	var times:Array[float]=[]
	for i in 20:
		var started:=Time.get_ticks_usec()
		await process_frame
		await RenderingServer.frame_post_draw
		game.frame.get_texture().get_image()
		times.append(float(Time.get_ticks_usec()-started)/1000.)
	times.sort()
	var median:=times[floori(float(times.size())*.5)]
	var p95:=times[mini(times.size()-1,ceili(float(times.size())*.95)-1)]
	print("Off-screen extra light count ",count," fenced frame/readback median ",snappedf(median,.001)," ms; p95 ",snappedf(p95,.001)," ms")
	return {"image":result,"native":native,"median":median,"p95":p95}

# Coordinate fixtures are in the 640 x 360 reference frame at distance 10.
func reference_frame() -> Image:
	var img:Image=game.frame.get_texture().get_image()
	img.resize(640,360,Image.INTERPOLATE_NEAREST)
	return img

func _initialize():
	preview="--preview" in OS.get_cmdline_user_args()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	game = current_scene
	game.set_physics_process(false)
	game.phase = game.Phase.FIGHT
	game.player = Vector2(1260,290)
	game.settings.distance=10
	game.direction = Vector2.RIGHT
	if game.enemies.is_empty():
		game._spawn()
	game.enemies.resize(1)
	var d = game.enemies[0]
	d.pos = Vector2(1450,292)
	d.mode = "wind"
	d.timer = .18
	d.strike = Vector2.LEFT
	await settle()
	# Pixel probes measure the light/material buffer, not the live HUD aim
	# reticle that can overlap a wall sample region.
	game.hud.reticle.hide()
	game.hud.markers.hide()
	var pointer=root.get_node_or_null("GamePointer")
	if pointer!=null:pointer.reticle.hide()
	var frame = reference_frame()
	var region = Rect2i(489,153,42,45)
	check(sample(frame,"enemy behind wall",region)==0.,"no enemy light through the wall")
	check(peak(root.get_texture().get_image(),Rect2i(985,313,64,70))==0.,"CRT preserves unlit black")
	game.enemies.clear()
	await settle()
	frame=reference_frame()
	var wall = Rect2i(386,108,32,89)
	capture("initial_wall")
	check(sample(frame,"ceiling cut",wall)==0.,"ceiling cut has no highlights")
	check(sample(frame,"south wall side",Rect2i(386,230,32,46))==0.,"side light cannot wrap onto the south face")
	game.player=Vector2(1340,418)
	await settle()
	frame=reference_frame()
	capture("south_wall_light")
	var south_wall_region:=Rect2i(308,98,36,47)
	var south_wall_lit:=sample(frame,"south-facing brick with lantern",south_wall_region)
	var prior_brightness:float=game.settings.brightness
	game.settings.brightness=0.
	await settle()
	var south_wall_unlit:=sample(reference_frame(),"south-facing brick without lantern",south_wall_region)
	game.settings.brightness=prior_brightness
	await settle()
	check(south_wall_lit-south_wall_unlit>.02,"south-facing bricks catch light from below")
	game.player=Vector2(762,132)
	await settle()
	frame=reference_frame()
	check(peak(frame,Rect2i(276,188,28,40))==0.,"hall corner stays dark from behind")
	game.player = Vector2(1420,335)
	game.enemies.assign([d])
	game.direction = Vector2(1,-.2).normalized()
	d.pos = Vector2(1540,335)
	await settle()
	frame = reference_frame()
	capture("enemy_same_side")
	var view_center:Vector2=game.player-Vector2(0,34.)
	var enemy_pixel:Vector2=Vector2(320,180)+(d.pos-view_center)*.5
	var enemy_region:=Rect2i(Vector2i(enemy_pixel)-Vector2i(28,38),Vector2i(56,76))
	var enemy_lit:=sample(frame,"enemy same side with lantern",enemy_region)
	prior_brightness=game.settings.brightness
	game.settings.brightness=0.
	await settle()
	var enemy_off_frame:=reference_frame()
	var enemy_unlit:=sample(enemy_off_frame,"enemy same side without lantern",enemy_region)
	game.settings.brightness=prior_brightness
	await settle()
	var enemy_on_frame:=reference_frame()
	var enemy_gained:=brighter_pixels(enemy_on_frame,enemy_off_frame,enemy_region)
	print("Enemy pixels brightened by lantern: ",enemy_gained)
	check(enemy_gained>4 and enemy_lit>=enemy_unlit,"light reveals the enemy on the same side")
	game.enemies.clear()
	game.player=Vector2(887,-266)
	game.guard=true
	await settle()
	frame=reference_frame()
	check(peak(frame,Rect2i(330,90,90,180))==0.,"right wall hides guard and far tip")
	game.guard=false
	game.direction=Vector2.UP
	var counts: Array[int]=[]
	for y in [-1030,-1150,-1460]:
		game.player=Vector2(824,y)
		await settle()
		var surface=game.surface_buffer.get_texture().get_image()
		var hero:=0
		for row in range(66,110):
			for x in range(142,178):
				var tag=surface.get_pixel(x+480,row+270).b
				if tag>.375 and tag<.475:
					hero+=1
		counts.append(hero)
	check(counts[0]>100 and counts[1]>5 and counts[1]<counts[0],"knight visible through gaps in ribs")
	check(counts[2]<counts[0]/4,"skull occludes the knight")
	# Compare the same frozen scene with and without the fading trail.
	# Dimming a reflective floor pixel here would leave a black afterimage.
	game.player=Vector2(1056,391)
	game.cut=0
	game.swing=.08
	await settle()
	game.set_process(false)
	# The organ HUD has its own real-frame heartbeat and breathing clock,
	# independent of the frozen arena. Freeze that clock and its other
	# presentation updates for this paired lighting trial. Keep the HUD
	# visible: the complete pre-CRT framebuffer still must be byte-exact.
	game.hud.set_process(false)
	game.hud.loot_cues.hide()
	await RenderingServer.frame_post_draw
	var lit:Image=reference_frame()
	game.light.set_shader_parameter("trail_alpha",0.)
	await RenderingServer.frame_post_draw
	var base:Image=reference_frame()
	var brighter:=0
	var darker:=0
	for y in range(60,230):
		for x in range(210,430):
			var diff:=lit.get_pixel(x,y).get_luminance()-base.get_pixel(x,y).get_luminance()
			if diff>.02:
				brighter+=1
			if diff<-.02:
				darker+=1
	check(brighter>50 and darker==0,"fading slash adds light without darkening the background")
	var sample_wall: Rect2 = game.walls[0]
	game.player = Vector2(sample_wall.get_center().x,sample_wall.position.y-20.)
	game.cover.fill(1.)
	game._update_cover(1.)
	check(absf(game.cover[0]-.25)<.001,"arena wall cutaways retain 25% opacity")
	var no_extra:=await light_load(game,0)
	for count:int in [1,3,8]:
		var offscreen:=await light_load(game,count)
		check(same_buffers(no_extra.native,offscreen.native),"Off-screen source count "+str(count)+" leaves the complete frame and all native buffers pixel-identical")
	var active_sources:=PackedVector2Array()
	active_sources.resize(9)
	for i in 9:active_sources[i]=Vector2(10000.+float(i)*100.,10000.)
	active_sources[0]=game.light.get_shader_parameter("player")
	game.light.set_shader_parameter("extra_lamps",active_sources)
	game.light.set_shader_parameter("extra_count",1)
	for i in 8:
		await process_frame
		await RenderingServer.frame_post_draw
	var active_light:=reference_frame()
	var active_region:=Rect2i(220,100,200,160)
	var active_gained:=brighter_pixels(active_light,no_extra.image,active_region)
	var active_darkened:=darker_pixels(active_light,no_extra.image,active_region)
	print("In-range extra source changed ",active_gained," pixels; darkened ",active_darkened)
	var active_native:=buffers()
	# The positive control must actually light native pixels; pigment and
	# material cannot change from a source without a physical sprite.
	var pure_light_change:bool=active_native.lit!=no_extra.native.lit and active_native.pigment==no_extra.native.pigment and active_native.material==no_extra.native.material
	game.light.set_shader_parameter("extra_count",0)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var restored:=same_buffers(no_extra.native,buffers())
	check(active_gained>10 and active_darkened==0 and pure_light_change and restored,"In-range source still lights the visible scene without darkening it; removing it restores every native buffer exactly")
	print("Lighting arena audit: ",checks," checks, ",failures," failures")
	quit(failures)
