extends SceneTree
# Real keyboard travel and V picker, with only nonblocking preparation
# allowed before an explicit transition. No artificial frame thresholds.
const Picker=preload("res://tools/encounter_picker_input.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frame()->void:
	if DisplayServer.get_name()=="headless":OS.delay_msec(1)
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func key(code:int,pressed:bool)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=pressed
	Input.parse_input_event(e);Input.flush_buffered_events()
func locate(stage)->Vector2:
	for y in range(8,stage.Region.SIZE.y-8,8):
		for x in range(8,stage.Region.SIZE.x-8,8):
			var ok:=true
			for dx in range(-4,5):ok=ok and stage.region.walkable(Vector2i(x+dx,y))
			if ok:return Vector2(x,y)*stage.Region.PITCH
	return stage.player
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frame();await frame();current_scene.open_destination("expedition");await frame()
	var demo=current_scene.active;demo.force_async_encounter_picker=true;demo.store.directory="user://world-preparation-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frame();demo._open_surface("world");await frame()
	var stage=demo.stage;stage.player=locate(stage);stage.facing=Vector2.RIGHT
	var prep=demo.encounter_preparation
	var serial:int=demo.run.encounter_serial
	var start:Vector2=stage.player
	var walking:=0
	key(KEY_D,true)
	for i in 45:
		await frame()
		if stage.is_walking:walking+=1
	key(KEY_D,false)
	await frame()
	check(walking>0 and stage.player.distance_to(start)>5. and demo.run.encounter_serial==serial and demo.run.location=="world","Actual moving World Map retains responsive travel and does not spend the encounter seed")
	check(prep.texture_index>0 and prep.script_index==0 and prep.scene==null,"Only asynchronously imported textures prepare during ordinary keyboard travel; no main-thread combat graph compile")
	var stopped:Vector2=stage.player
	var recipe:Dictionary=demo._encounter_recipe(stage.region.encounter_terrain(stopped))
	var extent:Rect2=recipe.bounds.grow(192.)
	var deadline:=Time.get_ticks_msec()+12000
	while not prep.ground_ready(recipe,extent) and Time.get_ticks_msec()<deadline:
		await frame()
	check(prep.ground_ready(recipe,extent) and stage.player==stopped and prep.script_index==0 and demo.run.encounter_serial==serial,"Stationary map safely caches exact ground recipe, still no synchronous GDScript prewarm")
	var v:=InputEventKey.new();v.physical_keycode=KEY_V;v.keycode=KEY_V;v.pressed=true;root.push_input(v);v=v.duplicate();v.pressed=false;root.push_input(v)
	await frame();await frame()
	check(is_instance_valid(demo.dialog) and demo.encounter_preview==recipe and prep.script_index==0,"Actual V chooser is responsive before a selection, no silent scene compile")
	check(Picker.click(root,demo,"Back"),"Actual Back dismisses prepared picker")
	await frame()
	check(not is_instance_valid(demo.dialog) and demo.run.location=="world" and demo.run.encounter_serial==serial and stage.player==stopped and prep.script_index==0,"Canceled picker neither spawns an encounter nor compiles gameplay graph")
	demo._request_floor(0)
	deadline=Time.get_ticks_msec()+60000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await frame()
	await frame()
	check(demo._in_floor() and demo.stage.depth==0 and not demo.loading_floor and prep.floor_ready() and prep.script_index>0,"Explicit dungeon entry uses the existing bounded compilation stages, enters actual floor, preserves prefetch")
	print("World preparation audit: ",checks," checks, ",failures," failures")
	quit(failures)
