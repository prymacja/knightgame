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

func run_test()->void:
	check(Roof.daylight(0.)==0. and Roof.daylight(18.*60.)==0. and Roof.daylight(23.*60.)==0.,"No night skylight")
	check(Roof.daylight(12.*60.)==1. and Roof.daylight(12.*60.+1440.)==1.,"Day/night calendar wraps")
	for i in range(1,8):
		var a:=Roof.daylight(6.*60.+i*12.)
		var b:=Roof.daylight(6.*60.+(i-1)*12.)
		check(a>b and a-b<.25,"Smooth sunrise progression")
	for i in range(1,9):
		var a:=Roof.daylight(16.*60.+i*12.)
		var b:=Roof.daylight(16.*60.+(i-1)*12.)
		check(a<b and b-a<.25,"Smooth dusk progression")
	for seed_value:int in [2,13,42,89,163]:
		var plan:=Layout.generate(seed_value,0)
		var before:=plan.duplicate(true)
		var fissures:=Roof.places(plan,seed_value,0,Layout.BOUNDS)
		check(fissures.size()>=2 and fissures.size()<=Roof.LIMIT,"Floor one receives multiple spaced fissures, seed %s"%seed_value)
		check(plan==before and fissures==Roof.places(plan,seed_value,0,Layout.BOUNDS),"No layout mutation; repeatable positions")
		for depth in range(1,9):
			check(Roof.places(plan,seed_value,depth,Layout.BOUNDS).is_empty(),"No roof fissures below first floor")
		for f:Dictionary in fissures:
			var p:Vector2=f.position
			var r:float=f.radius
			check(Layout.BOUNDS.grow(-r).has_point(p) and Roof._clear(p,r+8.,plan,Layout.BOUNDS),"Pool and light clear of solids")
			check(f.rise>=76. and absf(f.slant)>0.,"Tall slightly oblique native shaft")
			var core:=Roof.local_wear(p,fissures,.65)
			var mid:=Roof.local_wear(p+Vector2(r*1.35,0),[f],.65)
			var distant:=Roof.local_wear(p+Vector2(r*2.3,0),[f],.65)
			check(core>1.8 and core>mid and mid>.65 and is_equal_approx(distant,.65),"Wear feathered from pool to original baseline")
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
	check(saved.size()>=2 and game.painting.tiles.roof_fissures==saved,"Live floor binds static roof puddles")
	check(game.light.get_shader_parameter("roof_count")==saved.size(),"Production lighting uses real aperture count")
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
		var water_count:=0
		for y in range(-9,10):
			for x in range(-15,16):
				var color:=map.get_pixelv(center+Vector2i(x,y))
				if color.r<.1 and color.b>.55: water_count+=1
		check(water_count>45,"Real baked puddle material immediately beneath fissure")
		var stone_count:=0
		for y in range(-32,33,3):
			for x in range(-32,33,3):
				if abs(x)<20 and abs(y)<16: continue
				var material:=map.get_pixelv(center+Vector2i(x,y))
				if material.a>.9 and material.r>.10 and material.b>.2: stone_count+=1
		check(stone_count>25,"Surrounding themed stone material baked on the same native page")
		demo.run.minutes=17.*60.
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
		var beam_at:=p+Vector2(float(fissure.slant)*.5,-float(fissure.rise)*.5)
		check(point_mean(day,game,beam_at,4)>point_mean(night,game,beam_at,4)+.04,"Visible volumetric shaft independent of lantern")
		check(absf(point_mean(day,game,p+Vector2(0,100),4)-point_mean(night,game,p+Vector2(0,100),4))<.035,"No broad whole-room daylight")
		check(point_mean(day,game,p+Vector2(1.05*float(fissure.radius),0),3)>point_mean(night,game,p+Vector2(1.05*float(fissure.radius),0),3)+.025,"Daylight illuminates worn paving beyond the puddle")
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
	demo._enter_floor(1)
	await process_frame
	game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	check(game.roof_fissures.is_empty() and game.light.get_shader_parameter("roof_count")==0,"Deeper floor clean, no skylight")
	demo._enter_floor(0)
	await process_frame
	game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	check(game.roof_fissures==saved and game.painting.tiles.roof_fissures==saved,"Actual revisit restores identical pools and shafts")
	print("Roof fissures audit: ",checks," checks, failures ",failures)
	quit(failures)
