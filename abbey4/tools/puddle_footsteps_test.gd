extends SceneTree
# Real expedition floor/actor tests, with optional production GPU liquid
# comparisons. No permanent blood is created by the transient splash cache.
const Wet=preload("res://wet_motion.gd")
const Paving=preload("res://paving.gd")
var checks:=0
var failures:=0
const STEP:=1./60.
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void:
	run.call_deferred()

func settle(g)->void:
	g.paused=false
	g._process(0.)
	for i in 5: await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw

func reset_tracks(g)->void:
	var wet=g.painting.wet_motion
	wet.waves.clear()
	wet.drops.clear()
	wet.tracks.clear()
	g.painting.advance(STEP)

func valid_foot(g,p:Vector2)->bool:
	return p.distance_to(g._resolve(p,16.))<.2

func find_wet_center(g,near:Vector2,blood:bool)->Vector2:
	for radius in [0,4,8,12,16,20,24,28,32]:
		for i in 12:
			var p:Vector2=near+Vector2.from_angle(i*TAU/12.)*radius
			if not valid_foot(g,p): continue
			if blood and g.painting.paving.blood_puddle_at(p): return p
			if not blood and g.painting.tiles.water_at(p): return p
	return Vector2.INF

func compare_ripple(g,point:Vector2,kind:int)->void:
	var wet=g.painting.wet_motion
	# Hold one real impact and its particles; only switch the actual
	# production wet-wave binding. Geometry, actor shadows and clock
	# remain frozen for exact native wet/dry pixel comparisons.
	await settle(g)
	var active:=g.lit.get_texture().get_image() as Image
	var mat:=g.surface_buffer.get_texture().get_image() as Image
	var flag:Texture2D=g.light.get_shader_parameter("flagstones")
	var slab:=flag.get_image()
	var bounds:Vector4=g.light.get_shader_parameter("flagstone_bounds")
	g.light.set_shader_parameter("wet_impulse_count",0)
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var still:=g.lit.get_texture().get_image() as Image
	var tags:=g.surface_buffer.get_texture().get_image() as Image
	var changed:=0
	var dry_changed:=0
	var wet_cells:=0
	var center:=Vector2i(((point+Vector2(g.painting.position))*.5).round())
	for y in range(-19,20):
		for x in range(-25,26):
			var q:=center+Vector2i(x,y)
			if not Rect2i(Vector2i.ZERO,mat.get_size()).has_point(q):continue
			var world:Vector2=Vector2(q)*2.+Vector2.ONE-g.painting.position
			var sp:=Vector2i(((world-Vector2(bounds.x,bounds.y))*.5).floor())
			if not Rect2i(Vector2i.ZERO,slab.get_size()).has_point(sp):continue
			var material:=mat.get_pixelv(q)
			var ground:=slab.get_pixelv(sp)
			var liquid:=material.b>.295 and material.b<.34 if kind==Wet.BLOOD else material.b<.09 and ground.r<.1 and ground.b>.55
			if liquid: wet_cells+=1
			var a:=active.get_pixelv(q)
			var b:=still.get_pixelv(q)
			if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.018:
				if liquid: changed+=1
				else: dry_changed+=1
	check(wet_cells>30 and changed>5,"Production GPU wave changes actual liquid pixels")
	check(dry_changed==0,"Dry tiles and all other material IDs unaffected by the ripple")
	check(mat.get_data()==tags.get_data(),"Wave does not modify the paired native material buffer")
	print("Wet GPU ",kind,": ",changed," changed wet texels, ",dry_changed," dry texels.")
	g.light.set_shader_parameter("wet_impulse_count",wet.waves.size())
	g.light.set_shader_parameter("wet_impulses",wet.shader_waves())
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var out:=OS.get_environment("TEMP").path_join("knightgame-wet-footsteps")
	DirAccess.make_dir_recursive_absolute(out)
	var name:="water" if kind==Wet.WATER else "blood"
	root.get_texture().get_image().save_png(out.path_join(name+"-actual.png"))
	var detail:=active.get_region(Rect2i(center-Vector2i(36,38),Vector2i(72,66)))
	detail.resize(detail.get_width()*5,detail.get_height()*5,Image.INTERPOLATE_NEAREST)
	detail.save_png(out.path_join(name+"-detail.png"))
	var still_detail:=still.get_region(Rect2i(center-Vector2i(36,38),Vector2i(72,66)))
	still_detail.resize(still_detail.get_width()*5,still_detail.get_height()*5,Image.INTERPOLATE_NEAREST)
	still_detail.save_png(out.path_join(name+"-still-detail.png"))

func run()->void:
	# Bounded deterministic movement/effect logic, including exact nearest
	# wet coverage and wet top-mark ordering, without any scene assumptions.
	var tiles:=Paving.new()
	var marks:=Paving.new()
	tiles.register_water_rect(Rect2(10,10,40,26))
	check(tiles.water_at(Vector2(15,15)) and not tiles.water_at(Vector2(51,15)),"Only actual registered water rows trigger footsteps")
	marks._mark(Vector2(28,22),28.,20.,Color("64171b",.88))
	marks._mark(Vector2(75,75),2.,2.,Color("64171b",.85))
	check(marks.blood_puddle_at(Vector2(28,22)) and not marks.blood_puddle_at(Vector2(75,75)),"Wet blood pool, not isolated fleck")
	marks._mark(Vector2(28,22),2.,2.,Color("aa5241"))
	check(not marks.wet_blood_at(Vector2(28,22)),"Top dry mark masks the wet mark exactly")
	marks.remains.clear()
	check(not marks.wet_blood_at(Vector2(28,22)),"Blood index discards removed marks")
	var motion:=Wet.new()
	for i in 70:
		motion.advance(STEP)
		motion.observe(0,Vector2(20,20),true,1.,tiles,marks,STEP)
		motion.finish_tick()
	check(motion.waves.is_empty() and motion.drops.is_empty(),"Idle actor never creates waves")
	# Walking, jumping, bounded particle count and recovery cleanup.
	for i in 13:
		motion.advance(STEP)
		motion.observe(0,Vector2(20.+i*1.1,20),true,1.,tiles,marks,STEP)
		motion.finish_tick()
	check(not motion.waves.is_empty() and not motion.drops.is_empty(),"Movement cadence makes water splashes")
	motion.waves.clear()
	motion.drops.clear()
	for i in 4:
		motion.advance(STEP)
		motion.observe(0,Vector2(34.+i,20),false,1.,tiles,marks,STEP)
		motion.finish_tick()
	check(motion.waves.is_empty(),"Airborne actor does not splash")
	motion.advance(STEP)
	motion.observe(0,Vector2(37,20),true,1.,tiles,marks,STEP)
	motion.finish_tick()
	check(motion.waves.size()==1,"Landing makes one grounded impact")
	for i in 60:
		motion._stamp(Vector2(25,20),Vector2.RIGHT,Wet.WATER,1.)
	check(motion.waves.size()==Wet.MAX_WAVES and motion.drops.size()<=Wet.MAX_DROPS and motion.shader_waves().size()==Wet.MAX_WAVES,"Visual arrays bounded in crowded pools")
	for i in 60:
		motion.advance(STEP)
		motion.finish_tick()
	check(motion.waves.is_empty() and motion.drops.is_empty() and motion.tracks.is_empty(),"Evaporated effects and vanished actor tracks freed")
	tiles.free()
	marks.free()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	await process_frame
	var demo=flow.active
	demo.store.directory="user://wet-footsteps-audit"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	var g=demo.stage
	g.set_process(false)
	g.set_physics_process(false)
	demo.set_process(false)
	g.enemies.clear()
	g.settings.global_light=.12
	g.settings.brightness=.5
	g.settings.godmode=true
	g.settings.distance=16.
	g.zoom_distance=-1.
	g._set_distance(1.)
	g.mouse_in_window=false
	g.inventory.add_to_backpack("torch")
	g.inventory.set_condition("torch",1.)
	g.inventory.body.left_arm="torch"
	demo.run.minutes=17.75*60.
	await settle(g)
	var roof:Vector2=g.roof_fissures[0].puddles[0].position
	var water:=find_wet_center(g,roof,false)
	check(water.is_finite(),"Live roof puddle participates in the real water-footprint registry")
	if not water.is_finite():
		quit(failures+1)
		return
	g.player=g._resolve(water-Vector2(13,0),16.)
	g.velocity=Vector2.ZERO
	g.direction=Vector2.RIGHT
	reset_tracks(g)
	for i in range(10):
		g._knight(STEP,Vector2.RIGHT,false)
		g.painting.advance(STEP)
	var wet=g.painting.wet_motion
	check(wet.waves.any(func(w):return w.kind==Wet.WATER) and wet.drops.any(func(d):return d.kind==Wet.WATER),"Actual knight movement in first-floor puddle emits water wave and droplets")
	check(g.light.get_shader_parameter("wet_impulse_count")==wet.waves.size(),"Actual shader receives physical splashes")
	var gpu:=DisplayServer.get_name()!="headless"
	if gpu and not wet.waves.is_empty():
		await compare_ripple(g,wet.waves[0].p,Wet.WATER)
	# A distant enemy has no carried flame; turn up the test lighting so
	# its viscous wave is still visible and measurable in the proof crop.
	g.settings.global_light=.20
	g.settings.brightness=1.
	demo.run.minutes=17.*60.
	# Choose a dry neighboring patch to test enemy steps in a real
	# persistent blood mark. Native marks retain their exact material ID.
	var blood_center:=Vector2.INF
	for ray in 16:
		var candidate:Vector2=g._resolve(roof+Vector2.from_angle(ray*TAU/16.)*46.,16.)
		if candidate.distance_to(roof)>35. and not g.painting.tiles.water_at(candidate):
			blood_center=candidate
			break
	check(blood_center.is_finite(),"Reachable dry neighboring ground for blood fixture")
	if not blood_center.is_finite():
		quit(failures+1)
		return
	g.painting.paving.spill(blood_center,Vector2.RIGHT,false)
	var blood:=find_wet_center(g,blood_center,true)
	check(blood.is_finite(),"Native combat-spill path has a connected pool")
	if not blood.is_finite():
		quit(failures+1)
		return
	# The combat spill is deliberately random in production. Keep the
	# rendering assertion reproducible by adding native wet rows around
	# the verified connected contact without modifying production RNG.
	for y in range(-14,15,2):
		var half_width:=24.*sqrt(maxf(0.,1.-pow(float(y)/16.,2.)))
		g.painting.paving._mark(blood+Vector2(0,y),half_width*2.,2.,Color("64171b",.88))
	g.painting.paving.queue_redraw()
	var foe=g.Devil.new()
	g._configure_enemy(foe,"small_demon")
	foe.mode="walk"
	foe.cooldown=3.
	foe.pos=g._resolve(blood-Vector2(8,0),foe.radius)
	g.player=g._resolve(blood+Vector2(76,0),16.)
	g.enemies.append(foe)
	reset_tracks(g)
	var old_count:int=g.painting.paving.remains.size()
	for i in range(13):
		g._devil(foe,STEP)
		g.painting.advance(STEP)
	check(wet.waves.any(func(w):return w.kind==Wet.BLOOD) and wet.drops.any(func(d):return d.kind==Wet.BLOOD),"Actual pursuing enemy makes blood splash")
	check(g.painting.paving.remains.size()==old_count,"Transient footsteps do not append persistent stains or alter loot saves")
	if gpu and not wet.waves.is_empty():
		var wave:Dictionary=wet.waves.filter(func(w):return w.kind==Wet.BLOOD)[0]
		await compare_ripple(g,wave.p,Wet.BLOOD)
	for i in range(60):
		g.painting.advance(STEP)
	check(wet.waves.is_empty() and wet.drops.is_empty() and g.light.get_shader_parameter("wet_impulse_count")==0,"All world shader events expire with no stationary ripples")
	print("Wet footsteps audit: ",checks," checks, failures ",failures)
	quit(failures)
