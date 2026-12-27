extends SceneTree
const Picker=preload("res://tools/encounter_picker_input.gd")
var demo
var folder:=OS.get_environment("ENCOUNTER_CAPTURE")
func _initialize()->void:run.call_deferred()
func frames(n:=2)->void:
	for i in n:await process_frame
func v()->void:
	var e:=InputEventKey.new();e.physical_keycode=KEY_V;e.pressed=true;root.push_input(e);e=e.duplicate();e.pressed=false;root.push_input(e)
func locate(terrain:String)->Vector2:
	for y in range(0,demo.stage.Region.SIZE.y,8):
		for x in range(0,demo.stage.Region.SIZE.x,8):
			var cell:=Vector2i(x,y)
			if not demo.stage.region.walkable(cell):continue
			var at:Vector2=Vector2(cell)*demo.stage.Region.PITCH
			if demo.stage.region.encounter_terrain(at)==terrain:return at
	return Vector2.INF
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("expedition");await frames()
	demo=current_scene.active;demo.force_async_encounter_picker=true;demo.store.directory="user://entry-prof-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo._open_surface("world");await frames()
	var order:=OS.get_cmdline_user_args()
	var prepared:=order.has("--prepared")
	if prepared:order.remove_at(order.find("--prepared"))
	if order.is_empty():order=PackedStringArray(["road","plains","forest"])
	for terrain:String in order:
		var at:=locate(terrain)
		if not at.is_finite():print("NO SITE ",terrain);quit(1);return
		demo.stage.player=at;demo.stage.facing=Vector2.RIGHT;demo.run.minutes=720.
		if prepared:
			var recipe:Dictionary=demo._encounter_recipe(terrain)
			var extent:Rect2=recipe.bounds.grow(192.)
			var prep_start:=Time.get_ticks_usec()
			while not demo.encounter_preparation.ground_ready(recipe,extent) or demo.encounter_preparation.texture_index<demo.encounter_preparation.TEXTURES.size() or not demo.encounter_preparation.requests.is_empty():
				if Time.get_ticks_usec()-prep_start>60000000:print("PREP TIMEOUT");quit(4);return
				if DisplayServer.get_name()=="headless":OS.delay_msec(1)
				await process_frame
			print("Stationary asynchronous ground/texture preparation ms ",float(Time.get_ticks_usec()-prep_start)/1000.)
		var start:=Time.get_ticks_usec();v();await frames(1)
		var menu:=(Time.get_ticks_usec()-start)/1000.;start=Time.get_ticks_usec()
		if not Picker.click(root,demo):print("CLICK FAIL");quit(2);return
		var click:=(Time.get_ticks_usec()-start)/1000.;var peak:=0.;var before:=Time.get_ticks_usec()
		while not demo._in_encounter():
			if Time.get_ticks_usec()-start>60000000:print("TIMEOUT");quit(3);return
			if DisplayServer.get_name()=="headless":OS.delay_msec(1)
			await process_frame
			var now:=Time.get_ticks_usec();peak=maxf(peak,(now-before)/1000.);before=now
		var entered:=Time.get_ticks_usec();demo.stage.set_physics_process(false);demo.stage.set_process(false)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			demo.stage.lit.get_texture().get_image()
		var fence:=Time.get_ticks_usec()
		print("ENTRY ",terrain," menu ",menu," click ",click," stage ",(entered-start)/1000.," fence ",(fence-entered)/1000.," TOTAL ",(fence-start)/1000.," peak ",peak," roster ",demo.stage.enemies.size())
		if not folder.is_empty() and DisplayServer.get_name()!="headless":
			demo.stage._process(0.);demo.stage.painting.queue_redraw();await frames(3);await RenderingServer.frame_post_draw
			DirAccess.make_dir_recursive_absolute(folder)
			for key:String in ["world_buffer","surface_buffer","lit"]:demo.stage.get(key).get_texture().get_image().save_png(folder.path_join(terrain+"-"+key+".png"))
		for d in demo.stage.enemies.duplicate():d.hp=0.;demo.stage._finish_enemy_death(d,Vector2.RIGHT)
		demo._leave_wilderness();await frames()
	quit()
