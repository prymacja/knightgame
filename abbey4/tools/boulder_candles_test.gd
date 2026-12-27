extends SceneTree
# Contact and light-anchor regression for stone-mounted candles.
const Floor=preload("res://expedition/floor.gd")
const Masonry=preload("res://masonry.gd")
const Wear=preload("res://weathering.gd")
var checks:=0
var failures:=0
func check(ok:bool,word:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(word)
func _initialize()->void:
	run.call_deferred()
func settle(game)->void:
	game.paused=false
	game._process(0.)
	for i in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
func run()->void:
	var floor:=Floor.new()
	# Geometry-only fixture never enters the tree. Parent the nodes normally
	# adopted by _ready so freeing this off-tree instance frees their RIDs.
	floor.add_child(floor.lit)
	floor.add_child(floor.frame)
	floor.add_child(floor.display)
	# Exercise every generated radius, 1..3 candles and both snapped
	# center parities. The anchor must be within the actual painted hull.
	for r in range(13,23):
		for parity in [0,1]:
			var p:=Vector2(103+parity,181+parity)
			floor.rocks=[Vector3(p.x,p.y,r)]
			var hull:=Masonry.rock_outline(p,float(r),Wear.stream(p,17))
			for count in range(1,4):
				var fx:={"kind":"candle","count":count,"rock":0,"sill":p+Vector2(0,r+12),"lift":r*2.+13.}
				for i in range(count):
					var base:=floor._candle_foot(fx,i)
					check(Geometry2D.is_point_in_polygon(base-Vector2(0,1),hull),"Candle foot inside real hull")
					check(Geometry2D.is_point_in_polygon(base+Vector2(0,6),hull),"Wax drip remains on rock")
					check(base.y>p.y-r*.69 and base.y<p.y,"Foot seated on upper visible face, not above apex")
					check(floor._candle_wick(fx,i).y<base.y,"Wick shares anchored candle")
				check(floor._fixture_ground(fx).y==p.y,"Separate physical ground projection unchanged")
	for i in range(3):
		var wax:=floor._candle_wax(i).get_image()
		check(wax.get_size()==Vector2i(5,6) and wax.get_used_rect().size.y>=5,"Native pooled wax and drips")
	floor.free()
	if DisplayServer.get_name()=="headless":
		print("Boulder candle audit: ",checks," checks, failures ",failures)
		quit(failures)
		return
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	await process_frame
	var demo=flow.active
	demo.store.directory="user://boulder-candle-check"
	demo.seed_text="42"
	demo._start_run()
	# The original fixture/topology oracle intentionally exercises a visited legacy floor.
	demo._state(0).dungeon_lights_camps_v1=false
	demo._enter_floor(0)
	var game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	game.enemies.clear()
	game.settings.distance=16.
	game.settings.global_light=.38
	game.settings.brightness=1.
	game.mouse_in_window=false
	game.zoom_distance=-1.
	game._set_distance(1.)
	var fixtures:Array=game.plan.fixtures
	var found:Array=fixtures.filter(func(f):return int(f.get("rock",-1))>=0)
	check(not found.is_empty(),"Seed 42 actual floor has mounted candles")
	if found.is_empty():
		quit(failures)
		return
	var f:Dictionary=found[0]
	var stone:Vector3=game.rocks[f.rock]
	var p:=Vector2(stone.x,stone.y)
	var owner:int=game.walls.size()+f.rock
	game.player=game._resolve(f.position+Vector2(20,30),16.)
	game.direction=Vector2.UP
	game.floor_state.lit_fixtures.clear()
	game._sync_fixtures()
	await settle(game)
	var stamp:=game.surface_buffer.get_texture().get_image() as Image
	var box:=Rect2i(Vector2i(((p+game.painting.position)*.5).round())-Vector2i(24,33),Vector2i(48,50))
	var supported:=0
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var tag:=stamp.get_pixel(x,y)
			if tag.b>.207 and tag.b<.224 and roundi(tag.g*32.)-1==owner: supported+=1
	check(supported>12,"Mounted wax and candle pixels rendered with real host ID")
	# Hide fixture only, compare exact wax/candle contact against baked stone.
	var idx:=fixtures.find(f)
	fixtures.remove_at(idx)
	await settle(game)
	var host:=game.surface_buffer.get_texture().get_image() as Image
	fixtures.insert(idx,f)
	for i in range(f.count):
		var base:Vector2=game._candle_foot(f,i)
		var spot:=Vector2i(((base+game.painting.position)*.5).round())
		var stone_pixel:=host.get_pixelv(spot)
		check(stone_pixel.b>.9 and roundi(stone_pixel.g*32.)-1==owner,"Actual baked stone below each wax/candle foot")
		game.light_fixture(f)
	await settle(game)
	var lamp:PackedVector4Array=game.light.get_shader_parameter("fixtures")
	var ground:PackedVector3Array=game.light.get_shader_parameter("fixture_grounds")
	var emitter:Vector2=game._fixture_emitter(f)
	check(Vector2(lamp[0].x,lamp[0].y).distance_to(emitter)<.01 and roundi(ground[0].z)==owner and ground[0].y>emitter.y,"Emitter and host shadow anchored to real wick")
	var out:=OS.get_environment("TEMP").path_join("knightgame-boulder-candles")
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out.path_join("boulder-candle-game.png"))
	var lit:=game.lit.get_texture().get_image() as Image
	var crop:=lit.get_region(box)
	crop.resize(crop.get_width()*6,crop.get_height()*6,Image.INTERPOLATE_NEAREST)
	crop.save_png(out.path_join("boulder-candle-detail.png"))
	# Verify the maximum authored cluster in the same actual floor scene.
	# This changes only the test fixture, never the default seed or save.
	f.count=3
	game._sync_fixtures()
	game.settings.global_light=.65
	await settle(game)
	var cluster:=game.lit.get_texture().get_image() as Image
	var detail:=cluster.get_region(box)
	detail.resize(detail.get_width()*6,detail.get_height()*6,Image.INTERPOLATE_NEAREST)
	detail.save_png(out.path_join("boulder-three-candles-detail.png"))
	root.get_texture().get_image().save_png(out.path_join("boulder-three-candles-game.png"))
	print("Boulder candle audit: ",checks," checks, failures ",failures)
	quit(failures)
