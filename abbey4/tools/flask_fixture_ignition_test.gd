extends SceneTree
# Real generated expedition fixtures, throw binding, active patch and saved
# floor state. Synthetic fixture records are used only for the cross-wall
# negative if the selected map has no two-sided wall fixture at this seed.
const Flask=preload("res://throwables.gd")
var checks:=0
var failures:=0
var game
var demo
var graphical:=false

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func settle_capture(label:String)->void:
	if not graphical:return
	game._process(0.)
	game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("flask-fixture-"+label+".png"))

func saved_floor()->Dictionary:
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	return saved.floors.get(0,saved.floors.get("0",{}))

func clear_patches()->void:
	game.throwables.restore({})

func press_throw()->void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_R
	event.pressed=true
	root.push_input(event)
	game.throwables.advance(Flask.AIM_HALF_CYCLE)
	event.pressed=false
	root.push_input(event)

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	await process_frame
	demo=current_scene.active
	demo.store.directory="user://flask-fixture-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	# The original fixture/topology oracle intentionally exercises a visited legacy floor.
	demo._state(0).dungeon_lights_camps_v1=false
	demo._enter_floor(0)
	game=demo.stage
	game.set_process(false);game.set_physics_process(false);demo.set_process(false)
	game.enemies.clear()
	game.paused=false;game.mouse_in_window=false
	game.settings.global_light=0.;game.settings.brightness=1.
	demo.run.minutes=0.
	game.floor_state.fire=false
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()
	var types:Dictionary={}
	for fixture:Dictionary in game.plan.fixtures:
		types[fixture.kind]=true
	check(types.has("torch") and types.has("brazier") and types.has("candle"),"Generated floor contains all three fixture types")
	var fixture:Dictionary=game.plan.fixtures[0]
	var ground:Vector2=game._fixture_ground(fixture)
	game.throwables._shatter("water_bottle",ground)
	game.throwables._shatter("poison_flask",ground)
	check(game.floor_state.lit_fixtures.is_empty() and not game.floor_state.fire,"Water and poison cannot ignite any fixture")
	clear_patches()
	# Exercise real terrain and the real native fire mask across a wall.
	var blocked:Dictionary={}
	for f:Dictionary in game.plan.fixtures:
		var target:Vector2=game._fixture_ground(f)
		for di in 16:
			var p:=target+Vector2.from_angle(di*TAU/16.)*38.
			if game._resolve_player(p).distance_to(p)>1. or game._walls_clear(p,target):continue
			blocked={"fixture":f,"point":p,"target":target}
			break
		if not blocked.is_empty():break
	var synthetic:=false
	if blocked.is_empty():
		for wall:Rect2 in game.walls:
			if not wall.has_area():continue
			var axis:=Vector2.DOWN if wall.size.x>=wall.size.y else Vector2.RIGHT
			var half:=wall.size.y*.5 if axis==Vector2.DOWN else wall.size.x*.5
			var a:=wall.get_center()+axis*(half+4.)
			var b:=wall.get_center()-axis*(half+4.)
			if a.distance_to(b)>Flask.RADIUS-2. or game._walls_clear(a,b):continue
			var f:Dictionary={"id":"audit_cross_wall","kind":"candle","sill":b,"position":b,"wall":-1,"count":1,"lift":0.}
			game.plan.fixtures.append(f)
			blocked={"fixture":f,"point":a,"target":b}
			synthetic=true
			break
	check(not blocked.is_empty(),"A real dungeon wall separates a fixture inside fire range from the impact")
	if not blocked.is_empty():
		game.throwables._shatter("flame_flask",blocked.point)
		var patch:Dictionary=game.throwables.zones.back()
		check(not game.throwables.contains(patch,blocked.target) and not game.floor_state.lit_fixtures.has(blocked.fixture.id),"Masonry-clipped fire never lights a fixture through the wall")
		if synthetic:game.plan.fixtures.erase(blocked.fixture)
	clear_patches()
	game.floor_state.lit_fixtures.clear();game.floor_state.fire=false;game._sync_fixtures()
	# Find a clear trajectory ending on an actual fixture's ground.
	var throw_site:Dictionary={}
	for f:Dictionary in game.plan.fixtures:
		var target:Vector2=game._fixture_ground(f)
		for di in 24:
			var direction:=Vector2.from_angle(di*TAU/24.)
			var origin:=target-direction*Flask.RANGE
			if game._resolve_player(origin).distance_to(origin)>.2 or not game._walls_clear(origin,target):continue
			throw_site={"fixture":f,"origin":origin,"axis":direction}
			break
		if not throw_site.is_empty():break
	check(not throw_site.is_empty(),"Generated room offers actual R-throw trajectory to a fixture")
	if not throw_site.is_empty():
		game.player=throw_site.origin;game.direction=throw_site.axis
		game.inventory.add_to_backpack("flame_flask",1)
		game.inventory.move_to("flame_flask","accessories",0)
		var count:int=game.inventory.material_count("flame_flask")
		press_throw()
		game.throwables.advance(.27)
		check(game.throwables.projectiles.size()==1,"Actual R binding releases the fire flask")
		game.throwables.advance(.50)
		var data:=saved_floor()
		check(game.floor_state.lit_fixtures.has(throw_site.fixture.id) and data.lit_fixtures.has(throw_site.fixture.id),"Real impact lights and immediately persists the fixture")
		check(game.inventory.material_count("flame_flask")==count-1 and data.throwables.projectiles.is_empty() and data.throwables.zones.size()==1,"Impact checkpoint has one spent unit, one patch, no duplicate airborne flask")
		game.player=game._resolve_player(game._fixture_ground(throw_site.fixture)+Vector2(35.,34.))
		await settle_capture("actual-impact")
	clear_patches()
	# Every authored cylinder/support kind, including clusters on rocks,
	# uses its own ground anchor, and the campfire its ordinary saved flag.
	for f:Dictionary in game.plan.fixtures:
		var target:Vector2=game._fixture_ground(f)
		if f.kind=="candle" and f.get("rock",-1)<0:target=game._candle_foot(f,0)+Vector2(0.,f.lift)
		game.throwables._shatter("flame_flask",target)
		check(game.floor_state.lit_fixtures.has(f.id),"Actual "+str(f.kind)+" support ignites: "+str(f.id))
		clear_patches()
	game.throwables._shatter("flame_flask",game._fire_position())
	check(game.floor_state.fire and saved_floor().fire,"Fire flask lights real campfire and saves without carried torch")
	game.player=game._resolve_player(game._fire_position()+Vector2(40,42))
	await settle_capture("campfire")
	game.throwables.advance(Flask.FIRE_TIME+1.)
	check(game.throwables.zones.is_empty() and game.floor_state.fire and game.floor_state.lit_fixtures.size()==game.plan.fixtures.size(),"Temporary flames expire while all ordinary fixtures stay lit")
	demo.checkpoint()
	demo._enter_floor(0)
	game=demo.stage
	game.set_process(false);game.set_physics_process(false)
	check(game.floor_state.fire and game.floor_state.lit_fixtures.size()==game.plan.fixtures.size() and game.throwables.zones.is_empty(),"Re-entry restores permanent real fixtures without obsolete zone")
	await settle_capture("restored-campfire")
	print("Flask fixture ignition audit: ",checks," checks, failures ",failures)
	quit(failures)
