extends SceneTree
# Original animated surface geometry, not an invented planar surrogate.
const Snake=preload("res://expedition/snake_solar_shadow.gd")
const Trees=preload("res://expedition/wilderness_art.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func shadow_pixels(data:Dictionary)->Dictionary:
	var result:Dictionary={}
	var image:Image=data.image
	var origin:=Vector2i(Vector2(data.offset)*.5)
	var box:=image.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if image.get_pixel(x,y).a>.5:result[origin+Vector2i(x,y)]=true
	return result
func run()->void:
	var worst:=0
	for kind:String in Snake.IDS:
		var all_frames:=true
		for i in 50:
			var data:=Snake.points(kind,i)
			all_frames=all_frames and data.size()>300 and data.size()%3==0
		check(all_frames,kind+" contains all 50 registered 3D surface frames")
		var coverage:=true
		var grounding:=true
		for frame in [0,11,25,29,44]:
			for heading in [0,1,2,4,6,7]:
				var basis:=Vector2.from_angle(heading*TAU/8.)
				var side:=Vector2(-basis.y,basis.x)
				var data:=Snake.points(kind,frame)
				for solar in [Vector2.ZERO,Trees.sun_vector(28),Trees.sun_vector(48),Trees.sun_vector(68)]:
					var began:=Time.get_ticks_usec()
					var cast:=Snake.image(kind,frame,heading,solar)
					worst=maxi(worst,Time.get_ticks_usec()-began)
					var pixels:=shadow_pixels(cast)
					var ground:=0
					for j in range(0,data.size(),3):
						var z:=int(data[j+2])-128
						var xy:=basis*(int(data[j])-128)+side*(int(data[j+1])-128)
						var projected:=Vector2i((xy+solar*maxf(0.,z)).round())
						coverage=coverage and pixels.has(projected)
						if z<=0:
							ground+=1
							grounding=grounding and pixels.has(Vector2i(xy.round()))
					grounding=grounding and ground>10
		check(coverage,kind+" all canonical headings and sun angles contain the independent x/y + height projection")
		check(grounding,kind+" grounded belly and tail cells stay anchored at every solar angle")
		var dawn:=Snake.image(kind,25,0,Trees.sun_vector(28))
		var noon:=Snake.image(kind,25,0,Trees.sun_vector(48))
		var eve:=Snake.image(kind,25,0,Trees.sun_vector(68))
		check(dawn.offset!=eve.offset and dawn.image.get_data()!=noon.image.get_data() and eve.image.get_data()!=noon.image.get_data(),kind+" raised attack genuinely changes its shadow with solar azimuth")
	print("Physical serpent cold mask max usec (descriptive): ",worst)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	var demo=current_scene.active
	demo.store.directory="user://serpent-solar-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	var data:Dictionary={"seed":42,"terrain":"plains","approach":Vector2.RIGHT,"wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_props_v3":true,"outdoor_props_v4":true,"state":Land.state(),"return_position":Vector2.ZERO,"return_zoom":1}
	demo.run.minutes=720.
	demo._enter_wilderness(data,"entry")
	await frames(4)
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false)
	check(stage.is_wilderness() and stage.daylight()>0.,"Real expedition loads a daylit wilderness encounter")
	stage.enemies.clear()
	stage.player=stage._resolve(stage.dungeon_bounds.get_center(),11.)
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	stage.clock=2.
	var actor=stage.Devil.new()
	stage._configure_enemy(actor,"winged_snake")
	stage.enemies.append(actor)
	actor.pos=stage._resolve(stage.player+Vector2(90,10),actor.radius)
	actor.mode="wind";actor.strike=Vector2.DOWN;actor.timer=float(stage.EnemyKind.profile(actor.creature).wind)*.18
	stage._process(0.);stage.painting.queue_redraw()
	await frames(3)
	var pose:Dictionary=stage.painting.enemy_shadow_pose(actor)
	var key:Array=["serpent",actor.creature,pose.frame,pose.heading,stage.solar_slot()]
	if DisplayServer.get_name()!="headless":
		var records:Array=stage.painting.outdoor_shadow_records
		check(records.any(func(r):return r.key is Array and r.key==key and r.foot==actor.pos),"Actual visible raised snake binds the same native 3D shadow frame and foot")
		check(records.any(func(r):return r.key is Array and r.key[0]=="rig"),"Ordinary mounted/unmounted knight still uses its existing shadow route")
		var before:Image=stage.world_buffer.get_texture().get_image()
		if "--preview" in OS.get_cmdline_user_args():
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("snake-solar-live.png"))
			for kind:String in Snake.IDS:
				stage._configure_enemy(actor,kind)
				actor.mode="walk"
				actor.stride=3.*TAU/(12.*1.5)
				actor.tactic_facing=Vector2.RIGHT
				stage._process(0.);stage.painting.queue_redraw();await frames()
				root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("snake-solar-"+kind+".png"))

		demo.run.minutes=0.;stage._process(0.);stage.painting.queue_redraw();await frames(3)
		check(stage.painting.outdoor_shadow_records.is_empty(),"Night retains no artificial solar shadow")
		check(stage.world_buffer.get_texture().get_image().get_data()!=before.get_data(),"Solar cast actually appears/removes in the native pigment buffer")
	print("Serpent solar audit: ",checks," checks, failures ",failures)
	quit(failures)
