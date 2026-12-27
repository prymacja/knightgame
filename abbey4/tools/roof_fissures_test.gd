extends SceneTree
# Roof apertures are independent of layout/collision and restore deterministically.
const Roof=preload("res://roof_fissures.gd")
const Layout=preload("res://expedition/layout.gd")
var checks:=0
var failures:=0
func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(description)

func _initialize()->void:
	run_test.call_deferred()

func settle(game)->void:
	game.paused=false
	game._process(0.)
	for i in range(6): await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw

func point_mean(img:Image,game,p:Vector2,radius:int)->float:
	var at:=Vector2i(((p+Vector2(game.painting.position))*.5).round())
	var total:=0.
	var count:=0
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			var q:=at+Vector2i(x,y)
			if not Rect2i(Vector2i.ZERO,img.get_size()).has_point(q):continue
			total+=img.get_pixelv(q).get_luminance()
			count+=1
	return total/maxi(1,count)

# When there are no apertures, the production material intentionally leaves
# roof_daylight at the shader's declared zero default (the renderer may report
# an unset Variant). A nonempty registry must set the actual uniform.
func dark_roof(game)->bool:
	var value=game.light.get_shader_parameter("roof_daylight")
	return (value==null and int(game.light.get_shader_parameter("roof_count"))==0) or (value!=null and float(value)==0.)

func check_tier_registry(game,expected:int,label:String)->void:
	var fissures:Array=game.roof_fissures
	check(fissures.size()==expected and int(game.light.get_shader_parameter("roof_count"))==expected,label+": exact accepted and shader aperture counts")
	var geometry:PackedVector4Array=game.light.get_shader_parameter("roof_fissures")
	var slants:PackedFloat32Array=game.light.get_shader_parameter("roof_slants")
	var pools:PackedVector4Array=game.light.get_shader_parameter("roof_puddles")
	var native_pools:=Roof.puddles(fissures)
	var paired:bool=geometry.size()==Roof.LIMIT and slants.size()==Roof.LIMIT and int(game.light.get_shader_parameter("roof_puddle_count"))==native_pools.size() and game.painting.tiles.roof_fissures==fissures
	for i in Roof.LIMIT:
		if i<fissures.size():
			var f:Dictionary=fissures[i]
			var offset:=Roof.roof_offset(f)
			paired=paired and geometry[i].is_equal_approx(Vector4(f.position.x,f.position.y,f.radius,offset.y)) and is_equal_approx(slants[i],offset.x) and Roof._clear(f.position,f.radius+8.,game.plan,game.dungeon_bounds)
		else:paired=paired and geometry[i]==Vector4.ZERO and slants[i]==0.
	for i in native_pools.size():
		var pool:Dictionary=native_pools[i]
		paired=paired and pools[i].is_equal_approx(Vector4(pool.position.x,pool.position.y,pool.extent.x,pool.extent.y))
	check(paired,label+": exact position/radius/slant, registered wet pools and zero unused aperture slots")

func run_test()->void:
	var calendar=preload("res://expedition/run_calendar.gd")
	var solar=func(minute:float)->float:return calendar.at_solar_minute(0.,minute)
	check(Roof.daylight(0.)==0. and Roof.daylight(solar.call(18.*60.))==0. and Roof.daylight(23.*60.)==0.,"No night skylight")
	check(Roof.daylight(12.*60.)==1. and Roof.daylight(12.*60.+1440.)==1.,"Day/night calendar wraps")
	for i in range(1,8):
		var a:=Roof.daylight(solar.call(6.*60.+i*12.))
		var b:=Roof.daylight(solar.call(6.*60.+(i-1)*12.))
		check(a>b and a-b<.25,"Smooth sunrise progression")
	for i in range(1,9):
		var a:=Roof.daylight(solar.call(16.*60.+i*12.))
		var b:=Roof.daylight(solar.call(16.*60.+(i-1)*12.))
		check(a<b and b-a<.25,"Smooth dusk progression")
	for seed_value:int in [2,13,42,89,163]:
		var plan:=Layout.generate(seed_value,0)
		var before:=plan.duplicate(true)
		var fissures:=Roof.places(plan,seed_value,0,Layout.BOUNDS)
		check(fissures.size()>=2 and fissures.size()<=Roof.LIMIT,"Floor one receives multiple spaced fissures, seed %s"%seed_value)
		check(plan==before and fissures==Roof.places(plan,seed_value,0,Layout.BOUNDS),"No layout mutation; repeatable positions")
		for depth in range(1,9):
			check(Roof.places(plan,seed_value,depth,Layout.BOUNDS).is_empty(),"Legacy unversioned plan has no roof fissures below first floor")
		for f:Dictionary in fissures:
			var p:Vector2=f.position
			var r:float=f.radius
			check(Layout.BOUNDS.grow(-r).has_point(p) and Roof._clear(p,r+8.,plan,Layout.BOUNDS),"Pool and light clear of solids")
			check(f.rise>=76. and absf(f.slant)>0.,"Tall slightly oblique native shaft")
			# Every camera orientation, including the exact axial view where
			# a projected-vector normalization used to collapse or flip.
			for offset:Vector2 in [Vector2(0,-90),Vector2(0,90),Vector2(-90,0),Vector2(90,0),Roof.roof_offset(f)*224./Roof.ROOF_HEIGHT]:
				var eye:=p+offset
				var mid:=Roof.project_shaft(f,eye,224.,.5)
				var top:=Roof.project_shaft(f,eye,224.,1.)
				check(mid.is_finite() and top.is_finite() and Roof.project_shaft(f,eye,224.,0.)==p,"Stable perspective endpoints around each shaft")
				var chord:=Roof.ray_chord(mid,eye,224.,f)
				check(chord>0. and is_finite(chord),"Ray intersects fixed 3D shaft even in exact axial view")
				check(Roof.ray_chord(mid,eye,224.,f,Roof.ROOF_HEIGHT)==0.,"Roof-height opaque foreground clips the complete shaft")
				check(Roof.ray_chord(mid,eye,224.,f,Roof.ROOF_HEIGHT*.75)<=chord,"Foreground clips only hidden part of the ray")
			var axial:=p+Roof.roof_offset(f)*224./Roof.ROOF_HEIGHT
			var axial_center:=Roof.project_shaft(f,axial,224.,.5)
			var a_chord:=Roof.ray_chord(axial_center,axial,224.,f)
			check(absf(Roof.ray_chord(axial_center,axial+Vector2(.01,0),224.,f)-a_chord)<.1 and absf(Roof.ray_chord(axial_center,axial-Vector2(.01,0),224.,f)-a_chord)<.1,"No discontinuity crossing the shaft axis")
			check(f.puddles.size()>=3 and f.puddles.size()<=5,"Several dispersed pools around each source")
			var extents:Dictionary={}
			for pool:Dictionary in f.puddles:
				var center:Vector2=pool.position
				var extent:Vector2=pool.extent
				extents[extent]=true
				check(center.distance_to(p)>=10. and center.distance_to(p)<=120. and extent.x<=48. and extent.y<=34.,"Shifted puddles remain small and scattered")
				check(Roof._clear(center,maxf(extent.x,extent.y)*.5+4.,plan,Layout.BOUNDS),"Puddle avoids solid ground geometry")
				var only:Array=[{"puddles":[pool]}]
				var core:=Roof.local_wear(center,only,.65)
				var mid:=Roof.local_wear(center+Vector2(extent.x*.70,0),only,.65)
				var distant:=Roof.local_wear(center+Vector2(extent.x*1.1,0),only,.65)
				check(core>1.8 and core>mid and mid>.65 and is_equal_approx(distant,.65),"Wear feathered around each patch into original baseline")
			check(extents.size()>=2,"Puddle dimensions vary")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	await process_frame
	var demo=flow.active
	demo.store.directory="user://roof-fissure-audit"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	var game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	demo.set_process(false)
	var saved:Array=game.roof_fissures.duplicate(true)
	check(game.floor_state.get("dungeon_lights_camps_v1",false) and saved.size()==3 and game.painting.tiles.roof_fissures==saved,"Live new first floor binds all three static roof apertures and puddles")
	check(game.light.get_shader_parameter("roof_count")==saved.size(),"Production lighting uses real aperture count")
	check(game.light.get_shader_parameter("roof_puddle_count")==Roof.puddles(saved).size(),"Live shader binds all independent Wear patches")
	check(float(game.light.get_shader_parameter("roof_light_radius"))==game.FIXTURE_RADII.campfire and float(game.light.get_shader_parameter("roof_light_height"))==game.CAMP_EMITTER_HEIGHT,"Roof uses same real-light radius and emitter height as bonfire")
	if saved.is_empty():
		quit(failures+1)
		return
	var fissure:Dictionary=saved[0]
	var p:Vector2=fissure.position
	game.enemies.clear()
	game.settings.distance=16.
	game.settings.wear=.40
	game.settings.global_light=0.
	game.settings.brightness=1.
	game.mouse_in_window=false
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.player=game._resolve(p+Vector2(50.,62.),16.)
	game.direction=Vector2.UP
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()
	demo.run.minutes=12.*60.
	await settle(game)
	check(is_equal_approx(float(game.light.get_shader_parameter("roof_daylight")),1.),"Live noon binds complete daylight")
	if DisplayServer.get_name()!="headless":
		var out:=OS.get_environment("TEMP").path_join("knightgame-roof-fissures")
		DirAccess.make_dir_recursive_absolute(out)
		var day:=game.lit.get_texture().get_image() as Image
		root.get_texture().get_image().save_png(out.path_join("roof-fissure-day.png"))
		# Static paired native rows beneath the aperture must be genuine water.
		var relief:Texture2D=game.light.get_shader_parameter("flagstones")
		var map:=relief.get_image()
		var center:=Vector2i(((p-Layout.BOUNDS.position)*.5).round())
		var registered:=0
		for pool:Dictionary in Roof.puddles(saved):
			var at:=Vector2i(((Vector2(pool.position)-Layout.BOUNDS.position)*.5).round())
			var water_count:=0
			for y in range(-3,4):
				for x in range(-5,6):
					var color:=map.get_pixelv(at+Vector2i(x,y))
					if color.r<.1 and color.b>.55: water_count+=1
			if water_count>8: registered+=1
		check(registered>=Roof.puddles(saved).size()-1,"All scattered puddle masks use real native water tags")
		var stone_count:=0
		for y in range(-32,33,3):
			for x in range(-32,33,3):
				if abs(x)<20 and abs(y)<16: continue
				var material:=map.get_pixelv(center+Vector2i(x,y))
				if material.a>.9 and material.r>.10 and material.b>.2: stone_count+=1
		check(stone_count>25,"Surrounding themed stone material baked on the same native page")
		demo.run.minutes=solar.call(17.*60.)
		await settle(game)
		var dusk:=game.lit.get_texture().get_image() as Image
		root.get_texture().get_image().save_png(out.path_join("roof-fissure-dusk.png"))
		demo.run.minutes=22.*60.
		await settle(game)
		var night:=game.lit.get_texture().get_image() as Image
		root.get_texture().get_image().save_png(out.path_join("roof-fissure-night.png"))
		var lday:=point_mean(day,game,p,8)
		var ldusk:=point_mean(dusk,game,p,8)
		var lnight:=point_mean(night,game,p,8)
		print("Roof pool luminance day/dusk/night: ",lday,", ",ldusk,", ",lnight)
		check(lday>ldusk+.02 and ldusk>lnight+.02,"Actual GPU pool illuminates and smoothly dims")
		var beam_at:Vector2=Roof.project_shaft(fissure,game.wall_eye(),game.EYE_HEIGHT,.50)
		check(point_mean(day,game,beam_at,4)>point_mean(night,game,beam_at,4)+.025,"Visible 3D volumetric shaft independent of lantern")
		var illuminated:=0
		for ray in range(12):
			var q:=p+Vector2.from_angle(ray*TAU/12.)*105.
			if Roof._clear(q,8.,game.plan,Layout.BOUNDS) and game._walls_clear(p,q):
				if point_mean(day,game,q,3)>point_mean(night,game,q,3)+.05: illuminated+=1
		check(illuminated>=2,"Actual room light reaches paving far beyond the puddles")
		# Stationary noon with no lit carried wick or fixtures: changing
		# the shader clock cannot flicker the roof's own source.
		demo.run.minutes=12.*60.
		await settle(game)
		game.light.set_shader_parameter("wick",Vector3(0.,0.,0.))
		game.light.set_shader_parameter("clock",0.)
		for t in range(3): await process_frame
		await RenderingServer.frame_post_draw
		var lit_a:=game.lit.get_texture().get_image() as Image
		game.light.set_shader_parameter("clock",17.31)
		for t in range(3): await process_frame
		await RenderingServer.frame_post_draw
		var lit_b:=game.lit.get_texture().get_image() as Image
		check(absf(point_mean(lit_a,game,p,5)-point_mean(lit_b,game,p,5))<.005,"No source flicker during noon")
		# Isolate one real source, close a physical blocker on its ray and
		# check the same actual ground texel. The scene image does not change;
		# only the normal production wall shadow uniforms are modified.
		var q:=Vector2.INF
		for offset:Vector2 in [Vector2(80,0),Vector2(-80,0),Vector2(40,70),Vector2(-40,70),Vector2(0,80)]:
			var candidate:=p+offset
			if Roof._clear(candidate,10.,game.plan,Layout.BOUNDS) and game._walls_clear(p,candidate):
				q=candidate
				break
		check(q.is_finite(),"Find genuine unobstructed ground sample for real shadow comparison")
		if q.is_finite():
			game.light.set_shader_parameter("roof_count",1)
			game.light.set_shader_parameter("wick",Vector3(0.,0.,0.))
			for t in range(3): await process_frame
			await RenderingServer.frame_post_draw
			var open_image:=game.lit.get_texture().get_image() as Image
			var wall_uniform:PackedVector4Array=game.light.get_shader_parameter("walls")
			var blocked_walls:=wall_uniform.duplicate()
			var mid:Vector2=(p+q)*.5
			blocked_walls[0]=Vector4(mid.x-20.,mid.y-20.,mid.x+20.,mid.y+20.)
			game.light.set_shader_parameter("walls",blocked_walls)
			for t in range(3): await process_frame
			await RenderingServer.frame_post_draw
			var blocked_image:=game.lit.get_texture().get_image() as Image
			var open_lum:=point_mean(open_image,game,q,3)
			var blocked_lum:=point_mean(blocked_image,game,q,3)
			print("Roof actual shadow luminance exposed/occluded: ",open_lum," / ",blocked_lum)
			check(open_lum>blocked_lum+.035,"Real shadow blocker attenuates the white roof source")
			game.light.set_shader_parameter("walls",wall_uniform)
			game.light.set_shader_parameter("roof_count",saved.size())
		# Real rendered camera sweep with the physical light left unchanged.
		# Only the optical dust component is disabled for comparison, so the
		# test cannot falsely pass on the same broad ground light.
		var original_player:Vector2=game.player
		var views:Dictionary={"north":Vector2(0,-78),"north-far":Vector2(0,-124),"south":Vector2(0,78),"east":Vector2(78,0),"west":Vector2(-78,0),"axial":Roof.roof_offset(fissure)*game.EYE_HEIGHT/Roof.ROOF_HEIGHT-Vector2(0,8.)}
		for label:String in views:
			game.player=game._resolve(p+Vector2(views[label]),16.)
			game.direction=game.player.direction_to(p)
			game.light.set_shader_parameter("roof_scatter_strength",.32)
			await settle(game)
			var with_shaft:=game.lit.get_texture().get_image() as Image
			root.get_texture().get_image().save_png(out.path_join("roof-fissure-"+label+".png"))
			game.light.set_shader_parameter("roof_scatter_strength",0.)
			for t in range(3): await process_frame
			await RenderingServer.frame_post_draw
			var without:=game.lit.get_texture().get_image() as Image
			var peak:=0.
			for fraction:float in [.16,.24,.34,.44,.54,.64,.74]:
				var projected:Vector2=Roof.project_shaft(fissure,game.wall_eye(),game.EYE_HEIGHT,fraction)
				if Rect2(game.camera,game.view_size).grow(-8.).has_point(projected):
					peak=maxf(peak,point_mean(with_shaft,game,projected,2)-point_mean(without,game,projected,2))
			print("Roof shaft rendered from ",label," at ",game.player-p,": optical difference ",peak)
			check(peak>.012,"Actual optical shaft follows projected 3D ray from "+label)
		game.light.set_shader_parameter("roof_scatter_strength",.32)
		game.player=original_player
		game.direction=Vector2.UP
		await settle(game)
		# A separate normal-play capture with the torch in hand.
		game.inventory.body.right_arm="torch"
		game.inventory.set_condition("torch",1.)
		demo.run.minutes=12.*60.
		await settle(game)
		root.get_texture().get_image().save_png(out.path_join("roof-fissure-torch.png"))
	demo.run.minutes=22.*60.
	await settle(game)
	check(float(game.light.get_shader_parameter("roof_daylight"))==0.,"Live night turns roof light off")
	demo.checkpoint()
	# Newly generated procedural floors intentionally phase out daylight
	# over the upper tier. The previous no-skylight invariant still applies
	# to saved unversioned floors and to every floor below that tier.
	var saved_second:Array=[]
	for floor_index in [1,2,3]:
		demo._enter_floor(floor_index)
		game=demo.stage
		game.set_process(false)
		game.set_physics_process(false)
		var expected:=maxi(0,3-floor_index)
		var label:="New floor "+str(floor_index+1)
		check(game.floor_state.get("dungeon_lights_camps_v1",false),label+": versioned lighting enabled")
		check_tier_registry(game,expected,label)
		if floor_index==1:saved_second=game.roof_fissures.duplicate(true)
		game.enemies.clear()
		game.floor_state.lit_fixtures.clear()
		game._sync_fixtures()
		game.inventory.body.right_arm=""
		game.inventory.body.left_arm=""
		game.settings.global_light=0.
		game.settings.brightness=1.
		game.mouse_in_window=false
		var sample:=Vector2.ZERO
		if not game.roof_fissures.is_empty():
			sample=game.roof_fissures[0].position
			game.player=game._resolve(sample+Vector2(50.,62.),16.)
			game.direction=Vector2.UP
		demo.run.minutes=12.*60.
		await settle(game)
		var exposure=game.light.get_shader_parameter("roof_daylight")
		check(exposure!=null and is_equal_approx(float(exposure),1.) if expected>0 else dark_roof(game),label+": correct noon daylight uniform")
		var noon_luma:=0.
		if expected>0 and DisplayServer.get_name()!="headless":
			noon_luma=point_mean(game.lit.get_texture().get_image(),game,sample,8)
		demo.run.minutes=22.*60.
		await settle(game)
		check(dark_roof(game),label+": night extinguishes the roof source")
		if expected>0 and DisplayServer.get_name()!="headless":
			var night_luma:=point_mean(game.lit.get_texture().get_image(),game,sample,8)
			print(label," actual pool luminance noon/night ",noon_luma," / ",night_luma)
			check(noon_luma>night_luma+.02,label+": real rendered illumination not only a slot count")
	demo._enter_floor(1)
	game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	check(game.roof_fissures==saved_second and game.painting.tiles.roof_fissures==saved_second,"Versioned floor two re-entry preserves exact apertures and wet pools")
	# Model a previously saved upper floor without the new opt-in.
	demo._state(2).erase("dungeon_lights_camps_v1")
	demo._enter_floor(2)
	game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	check(not game.floor_state.has("dungeon_lights_camps_v1") and not game.plan.has("dungeon_lights_camps_v1"),"Visited legacy floor retains old unversioned lighting")
	check_tier_registry(game,0,"Legacy floor three")
	demo.run.minutes=12.*60.
	await settle(game)
	check(dark_roof(game),"Legacy upper floor has no noon skylight")
	demo._enter_floor(0)
	await process_frame
	game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	check(game.roof_fissures==saved and game.painting.tiles.roof_fissures==saved,"Actual revisit restores identical pools and shafts")
	print("Roof fissures audit: ",checks," checks, failures ",failures)
	quit(failures)
