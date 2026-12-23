extends SceneTree

var failures:=0
var checks:=0

func check(ok:bool, words:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1

func _initialize()->void:
	call_deferred("_test")

func _press(keycode:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=keycode
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func _wait(demo, opened:bool)->bool:
	var until:=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<until:
		var exists:=is_instance_valid(demo.surface_camp)
		if opened and exists and not demo.surface_camp.transitioning: return true
		if not opened and not exists: return true
		await process_frame
	return false

func _test()->void:
	var dark:=preload("res://art/dungeon_props/camp_unlit.png").get_image()
	var embers:=preload("res://art/dungeon_props/camp_lit.png").get_image()
	check(dark.get_size()==Vector2i(72,48) and embers.get_size()==dark.get_size(),"Both complete native decal states use same grid")
	var alpha_ok:=true
	var changed:=0
	for y in dark.get_height():
		for x in dark.get_width():
			var a:=dark.get_pixel(x,y)
			var b:=embers.get_pixel(x,y)
			if a.a!=b.a or a.a not in [0.,1.]: alpha_ok=false
			if a!=b: changed+=1
	check(alpha_ok and changed>30,"Unlit and lit fire share stable opaque ground, with energized ember pixels")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	var demo=flow.active
	demo.store.directory="user://dungeon-camp-regression"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var floor_stage=demo.stage
	floor_stage.player=floor_stage.plan.camp
	floor_stage.set_physics_process(false)
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C is not available before bonfire is lit")
	floor_stage.light_camp()
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C is unavailable while dungeon threats remain even if lit")
	for foe in floor_stage.enemies: foe.hp=0.
	demo._update_floor_status()
	floor_stage.player=floor_stage.plan.entry
	_press(KEY_C)
	await process_frame
	check(not is_instance_valid(demo.surface_camp),"C cannot open camp from far away")
	floor_stage.player=floor_stage.plan.camp
	await process_frame
	var before:Vector2=floor_stage.view_size
	var before_pos:Vector2=floor_stage.player
	var before_setting:float=floor_stage.settings.distance
	var mins:float=demo.run.minutes
	_press(KEY_C)
	await process_frame
	await process_frame
	check(is_instance_valid(demo.surface_camp) and demo.suspended and floor_stage.paused and demo.surface_camp.transitioning,"C starts gradual close-up and suspends the actual dungeon")
	check(await _wait(demo,true),"Actual menu enters after slow zoom")
	check(demo.stage==floor_stage and floor_stage.view_size.x<before.x and floor_stage.settings.distance==before_setting and floor_stage.player==before_pos,"Live scene zooms with no teleport or settings mutation")
	check(demo.surface_camp.dungeon_stage==floor_stage and not demo.surface_camp.scene_visible and demo.surface_camp.menu.visible,"Same field camp menu overlays live dungeon, not fabricated background")
	check(demo.run.minutes-mins<2.,"Dungeon camp transition freezes expedition clock")
	var t:float=floor_stage.camp_visual_clock
	floor_stage._process(.05)
	check(floor_stage.camp_visual_clock>t and floor_stage.paused,"Bonfire visual clock advances independently of paused physics")
	demo.run.food=2
	demo.surface_camp.refresh_dungeon_buttons()
	demo.surface_camp.dungeon_buttons.eat.pressed.emit()
	check(demo.run.food==1,"Actual menu action retains dungeon meal mechanics")
	demo.surface_camp.exit_button.pressed.emit()
	check(await _wait(demo,false) and demo.stage==floor_stage and not demo.suspended and floor_stage.view_size==before and not floor_stage.camp_zoom_active and floor_stage.player==before_pos,"Exit reverses zoom and resumes exact same scene, position, and camera distance")
	floor_stage.hp=44
	floor_stage.stamina=17.
	_press(KEY_C)
	await process_frame
	check(await _wait(demo,true),"Dungeon C can be reused")
	demo.surface_camp.rest_button.pressed.emit()
	check(await _wait(demo,false),"Rest until sunrise exits dungeon camp after checkpoint")
	var saved:Dictionary=demo.store.load_slot(1)
	var hunger_capped:=maxf(52.,100.-maxf(0.,(float(saved.minutes)-float(saved.last_meal))/60.-10.))
	check(saved.hp==100 and is_equal_approx(float(saved.stamina),hunger_capped) and saved.location=="floor" and saved.depth==0 and saved.floors[0].fire,"Rest persists real floor health, stamina with hunger cap and lit fire, without teleport")
	check(absf(fposmod(saved.minutes,1440.)-360.)<.01 and saved.last_rest==saved.minutes,"Rest advances to dawn and saves exact time")
	# Flat decals are rendered as paired ground art before actor sorting;
	# unlike a foreground standing object, the fireplace is still present
	# even when the player walks straight across it.
	floor_stage.player=floor_stage._fire_position()-Vector2(0,4)
	var props:Array=floor_stage.visible_props(Rect2(floor_stage.player-Vector2(100,100),Vector2(200,200)))
	check(props.any(func(p):return p[1].kind=="camp" and p[1].lit),"Lit camp remains in actual scene from its overlapping north edge")
	check(not floor_stage.prop_collision.any(func(box):return box.has_point(floor_stage._fire_position())),"Campfire has no standing-object collision footprint")
	print("Dungeon camp audit: %d checks; %d failures"%[checks,failures])
	quit(failures)
