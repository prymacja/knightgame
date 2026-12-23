extends SceneTree
# Real scene graphical probe, not a synthetic shader fixture. Tests cast-shadow
# changes while actor art, contact shading and the camera remain identical.
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void:
	run.call_deferred()
func settle()->void:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
func delta_area(game,base:Image,cast:Image,tags:Image,center:Vector2,behind:bool)->Vector2:
	var changed:=0
	var max_delta:=0.
	var start:=20 if behind else -108
	var finish:=89 if behind else -94
	for x in range(start,finish,2):
		for y in range(-34,35,2):
			var at:=Vector2i(((center+Vector2(x,y)+game.painting.position)*.5).round())
			if not Rect2i(Vector2i.ZERO,tags.get_size()).has_point(at): continue
			if tags.get_pixelv(at).b>=.18: continue
			var diff:=base.get_pixelv(at).get_luminance()-cast.get_pixelv(at).get_luminance()
			max_delta=maxf(max_delta,diff)
			if diff>.025: changed+=1
	return Vector2(changed,max_delta)
func run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("Actual enemy shadow audit requires a graphical renderer")
		quit(1)
		return
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.paused=false
	game.settings.global_light=0.
	game.settings.brightness=1.
	game.settings.distance=16.
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.settings.godmode=true
	game.settings.highlight_enemies=false
	game.mouse_in_window=false
	game.phase=game.Phase.FIGHT
	game.inventory.add_to_backpack("torch")
	game.inventory.set_condition("torch",1.)
	game.inventory.body.left_arm="torch"
	game.player=Vector2(790,328)
	game.direction=Vector2.RIGHT
	game.enemies.clear()
	var out_dir:=OS.get_environment("TEMP").path_join("knightgame-shadow-render")
	var export_preview:bool="--preview" in OS.get_cmdline_user_args()
	if export_preview: DirAccess.make_dir_recursive_absolute(out_dir)
	for kind:String in ["penitent","cantor","dragon","drake","small_demon"]:
		game.enemies.clear()
		var d=game.Devil.new()
		game._configure_enemy(d,kind)
		d.pos=Vector2(900,328)
		d.strike=Vector2.LEFT
		d.facing=-1.
		game.enemies.append(d)
		game.paused=false
		game._process(0.)
		await settle()
		check(int(game.light.get_shader_parameter("actor_shadow_count"))==1,kind+" registered as real moving caster")
		var tags:Image=game.surface_buffer.get_texture().get_image()
		var cast:Image=game.lit.get_texture().get_image()
		if export_preview:
			root.get_texture().get_image().save_png(out_dir.path_join(kind+"-cast.png"))
		game.light.set_shader_parameter("actor_shadow_count",0)
		await settle()
		var base:Image=game.lit.get_texture().get_image()
		var behind:=delta_area(game,base,cast,tags,d.pos,true)
		var ahead:=delta_area(game,base,cast,tags,d.pos,false)
		check(behind.x>3 and behind.y>.035,"%s casts visible actual floor shadow (%s)"%[kind,behind])
		check(ahead.x<=behind.x*.25 and ahead.y<.04,"%s does not shadow a clear ray before the entire mesh (%s)"%[kind,ahead])
		if export_preview:
			root.get_texture().get_image().save_png(out_dir.path_join(kind+"-no-cast.png"))
		game.paused=false
		d.pos+=Vector2(0,-38.)
		game._process(0.)
		await settle()
		var moved:PackedVector4Array=game.light.get_shader_parameter("actor_shadow_body")
		check(absf(moved[0].y-d.pos.y)<8.,kind+" shadow geometry follows moving body")
		if export_preview:
			root.get_texture().get_image().save_png(out_dir.path_join(kind+"-moved.png"))
	print("Actual enemy shadow gameplay checks ",checks,"; failures ",failures)
	quit(failures)
