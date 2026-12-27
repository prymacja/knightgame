extends SceneTree
# Versions, actual interactive picker (including an immediate selection and
# cancellation), exact native ground preparation, physical clear center.
const Land=preload("res://expedition/wilderness_layout.gd")
const Art=preload("res://expedition/wilderness_art.gd")
const Scenery=preload("res://expedition/wilderness_props.gd")
const Picker=preload("res://tools/encounter_picker_input.gd")
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)
func _initialize()->void:run.call_deferred()
func frames(n:=2)->void:
	for i in n:await process_frame
func key_v()->void:
	var press:=InputEventKey.new()
	press.physical_keycode=KEY_V
	press.pressed=true
	root.push_input(press)
	press=press.duplicate()
	press.pressed=false
	root.push_input(press)
func load_reference(path:String)->GDScript:
	var script:=GDScript.new()
	script.source_code=FileAccess.get_file_as_string(path)
	assert(script.reload()==OK)
	return script
func run()->void:
	var legacy:Script
	var old_art:Script
	var args:=OS.get_cmdline_user_args()
	if args.size()>=2:
		legacy=load_reference(args[0])
		old_art=load_reference(args[1])
	var expected:=Land.WIDE_BOUNDS.get_area()/Land.BOUNDS.get_area()
	check(expected>=2. and expected<2.02 and Land.WIDE_BOUNDS.get_center()==Land.BOUNDS.get_center(),"Double footprint at unchanged center")
	var all_clear:=true
	var all_legacy:=true
	var all_deterministic:=true
	var minimum_trees:={"forest":99,"road":99,"plains":99}
	for terrain:String in ["forest","plains","road"]:
		for seed_value:int in range(1,81):
			var data:Dictionary={"seed":seed_value,"terrain":terrain,"approach":Vector2.from_angle(seed_value*TAU/8.),"regional_encounter_v5":true,"regional_props_v6":true,"wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_hives_v1":true}
			var prior:=Land.generate(data)
			all_legacy=all_legacy and prior.bounds==Land.BOUNDS
			if legacy!=null:all_legacy=all_legacy and prior==legacy.generate(data)
			data.wide_arena_v7=true
			var plan:=Land.generate(data)
			all_deterministic=all_deterministic and plan==Land.generate(data) and plan.bounds==Land.WIDE_BOUNDS
			var middle:=Land.clear_middle(plan.bounds)
			for tree:Dictionary in plan.trees:
				all_clear=all_clear and not middle.grow(float(tree.radius)+19.).has_point(tree.position)
			for rock:Vector3 in plan.rocks:
				all_clear=all_clear and not middle.grow(rock.z+19.).has_point(Vector2(rock.x,rock.y))
			for scenery:Dictionary in plan.scenery:
				all_clear=all_clear and not Scenery.footprint(scenery).intersects(middle.grow(19.))
			for prop:Dictionary in plan.props:
				all_clear=all_clear and not middle.grow(40.).has_point(prop.position)
			minimum_trees[terrain]=mini(minimum_trees[terrain],plan.trees.size())
		print("Minimum tree count ",terrain," ",minimum_trees[terrain])
	check(all_legacy,"All 240 legacy layouts unchanged" if legacy!=null else "All 240 legacy layouts retain old bounds")
	check(all_deterministic,"All 240 new regional layouts deterministic, expanded")
	check(all_clear,"All regional props (including oriented scenery footprints) remain outside horse-clear central rectangle")
	check(minimum_trees.forest>=15 and minimum_trees.road>=2 and minimum_trees.plains>=2,"Regional standing tree counts retained")
	if old_art!=null:
		for terrain:String in ["road","plains","forest"]:
			var plan:Dictionary={"seed":42,"terrain":terrain,"axis":Vector2.RIGHT,"bounds":Land.BOUNDS}
			var extent:=Land.BOUNDS.grow(192.)
			var reference:Image=old_art.ground(plan,extent).get_image()
			var actual:=Art.ground_image(plan,extent,Art.ground_sources())
			check(reference.get_data()==actual.get_data(),terrain+" exact unchanged native ground pigment")
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	var demo=current_scene.active
	demo.force_async_encounter_picker=true
	demo.store.directory="user://arena-expansion-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo._open_surface("world")
	demo.run.minutes=720.
	await frames()
	var serial:int=demo.run.get("encounter_serial",0)
	var origin:Vector2=demo.stage.player
	# Cancel before the background terrain finishes; no serial, time or
	# stage change and no late task may reopen a dismissed encounter.
	key_v()
	await frames()
	check(is_instance_valid(demo.dialog),"Actual V opens encounter picker")
	check(Picker.click(root,demo),"Actual pending selection accepted")
	check(demo.pending_encounter_choice!=null,"Selection is pending before transition frame")
	check(Picker.click(root,demo,"Back"),"Actual Back dismisses pending picker")
	await frames()
	check(demo.run.location=="world" and demo.run.encounter_serial==serial and demo.stage.player==origin,"Cancel leaves exact world and unspent serial")
	key_v()
	await frames()
	var started:=Time.get_ticks_usec()
	var clicked:=Picker.click(root,demo)
	var click_ms:=(Time.get_ticks_usec()-started)/1000.
	check(clicked,"Actual visible picker selection")
	var peak:=0.
	var old:=Time.get_ticks_usec()
	var deadline:=Time.get_ticks_msec()+45000
	while not demo._in_encounter() and Time.get_ticks_msec()<deadline:
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await process_frame
		var now:=Time.get_ticks_usec()
		peak=maxf(peak,(now-old)/1000.)
		old=now
	print("Picker immediate handler/peak frame/total ms: ",click_ms," / ",peak," / ",(Time.get_ticks_usec()-started)/1000.,"; max script/asset warmup step ",demo.encounter_preparation.max_step_usec/1000.)
	check(demo._in_encounter(),"Queued choice arrives through actual picker without blocking input handler")
	if not demo._in_encounter():quit(failures+1);return
	var stage=demo.stage
	stage.set_physics_process(false)
	check(demo.run.encounter.wide_arena_v7 and stage.dungeon_bounds==Land.WIDE_BOUNDS and stage.plan.bounds==Land.WIDE_BOUNDS,"Live arena uses expanded movement, plan and native chalk bounds")
	check(stage.chalk_art.rect==Land.WIDE_BOUNDS.grow(4.) and stage.painting.tiles.generated_bounds==Land.WIDE_BOUNDS.grow(192.),"Actual chalk, ground/lighting extents registered to new native world footprint")
	var terrain_plan:Dictionary={"seed":stage.plan.seed,"terrain":stage.plan.terrain,"axis":stage.plan.axis,"bounds":stage.plan.bounds}
	check(Art.ground_cached(terrain_plan,stage.painting.tiles.generated_bounds),"Prepared terrain consumed from the worker cache")
	var position:Vector2=stage.plan.bounds.get_center()+Vector2(350,150)
	stage.player=position
	check(stage._resolve_player(position)==position,"Actual player collision admits far middle clearing")
	if DisplayServer.get_name()!="headless":
		stage.player=stage.plan.bounds.get_center()
		stage.settings.distance=16.
		stage.zoom_distance=-1.
		stage._set_distance(1.)
		stage._process(0.)
		await frames()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("arena-expanded-gameplay.png"))
		stage.settings.distance=100.
		stage.zoom_distance=-1.
		stage._set_distance(1.)
		stage._process(0.)
		await frames()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("arena-expanded-wide.png"))
		stage.player=position
	var saved:Dictionary=demo.run.encounter.duplicate(true)
	check(demo.checkpoint(),"New size checkpoints successfully")
	demo._restore_location()
	await frames(5)
	check(demo._in_encounter() and demo.stage.dungeon_bounds==Land.WIDE_BOUNDS and demo.stage.player==position,"Expanded saved encounter resumes same position/bounds")
	# Preserve the old encounter's exact geometry in the same actual stage.
	saved.erase("wide_arena_v7")
	saved.state=Land.state()
	demo._enter_wilderness(saved,"entry")
	await frames()
	check(demo.stage.dungeon_bounds==Land.BOUNDS,"Legacy encounter resumes with old bounds")
	# Warm scene, a distinct fresh terrain seed. Measure the actual click
	# path after the player has spent a moment inspecting the selector.
	for d in demo.stage.enemies.duplicate():
		d.hp=0.
		demo.stage._finish_enemy_death(d,Vector2.RIGHT)
	demo._leave_wilderness()
	await frames()
	# Exact stationary World Map recipe can warm before V without spending
	# anything. A moving or newly positioned player invalidates it.
	var idle_serial:int=demo.run.encounter_serial
	var idle_origin:Vector2=demo.stage.player
	var idle_recipe:Dictionary=demo._encounter_recipe(demo.stage.region.encounter_terrain(idle_origin))
	var idle_extent:Rect2=Land.WIDE_BOUNDS.grow(192.)
	var idle_deadline:=Time.get_ticks_msec()+10000
	while not demo.encounter_preparation.ground_ready(idle_recipe,idle_extent) and Time.get_ticks_msec()<idle_deadline:
		if DisplayServer.get_name()=="headless":OS.delay_msec(2)
		await process_frame
	check(demo.encounter_preparation.ground_ready(idle_recipe,idle_extent) and demo.run.encounter_serial==idle_serial and demo.stage.player==idle_origin and not demo._in_encounter(),"Stationary map warms exact next ground without spending encounter serial or changing position")
	key_v();await frames()
	check(demo.encounter_preview==idle_recipe and Picker.click(root,demo,"Back"),"V reuses exact idle terrain; Back cancels without spending it")
	await frames()
	check(demo.run.encounter_serial==idle_serial and demo.stage.player==idle_origin,"Idle-prepared picker cancellation leaves world and serial unchanged")
	var region=demo.stage.region
	var forest:=Vector2.INF
	for y in range(0,demo.stage.Region.SIZE.y,8):
		for x in range(0,demo.stage.Region.SIZE.x,8):
			var cell:=Vector2i(x,y)
			if not region.walkable(cell):continue
			var at:Vector2=Vector2(cell)*demo.stage.Region.PITCH
			if region.encounter_terrain(at)=="forest":
				forest=at
				break
		if forest.is_finite():break
	check(forest.is_finite(),"Actual world provides the dense forest case")
	if forest.is_finite():demo.stage.player=forest
	demo.run.minutes=720.
	key_v()
	await frames()
	check(demo.encounter_preview.seed!=idle_recipe.seed and demo.encounter_preview.terrain=="forest","Moved to a distinct seed; actual V requests the new recipe, not stale idle cache")
	deadline=Time.get_ticks_msec()+45000
	while not demo.encounter_preparation.ground_ready(demo.encounter_preview,demo.encounter_preview_extent) and Time.get_ticks_msec()<deadline:
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await process_frame
	check(demo.encounter_preparation.ground_ready(demo.encounter_preview,demo.encounter_preview_extent),"Next fresh arena's CPU terrain prepares during choice")
	started=Time.get_ticks_usec()
	check(Picker.click(root,demo),"Warm actual choice")
	var warm_click_ms:=(Time.get_ticks_usec()-started)/1000.
	old=Time.get_ticks_usec()
	peak=0.
	deadline=Time.get_ticks_msec()+45000
	while not demo._in_encounter() and Time.get_ticks_msec()<deadline:
		if DisplayServer.get_name()=="headless":OS.delay_msec(1)
		await process_frame
		var now:=Time.get_ticks_usec()
		peak=maxf(peak,(now-old)/1000.)
		old=now
	print("Picker prepared handler/peak frame/total ms: ",warm_click_ms," / ",peak," / ",(Time.get_ticks_usec()-started)/1000.)
	check(demo._in_encounter() and demo.stage.plan.terrain=="forest","Warm choice enters fresh dense forest arena")
	if DisplayServer.get_name()!="headless" and demo._in_encounter():
		stage=demo.stage
		stage.set_physics_process(false)
		stage.player=stage.plan.bounds.get_center()
		stage.settings.distance=100.
		stage.zoom_distance=-1.
		stage._set_distance(1.)
		stage._process(0.)
		await frames()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("arena-expanded-forest-wide.png"))
	print("Arena expansion and picker regression: ",checks," checks, ",failures," failures")
	quit(failures)
