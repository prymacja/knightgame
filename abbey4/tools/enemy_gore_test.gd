extends SceneTree
# Five species, same native pixel pitch, real death hook and actual GPU scene.
const SPECIES:=["small_demon","penitent","cantor","dragon","drake"]
const DT:=1./60.
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func frames()->void:
	await process_frame
	await process_frame
func native_colors(source:Dictionary)->Dictionary:
	var colors:Dictionary={}
	var image:Image=source.image
	var cell:Rect2i=source.region
	for y in range(cell.position.y,cell.end.y):
		for x in range(cell.position.x,cell.end.x):
			var c:=image.get_pixel(x,y)
			if c.a<.85: continue
			c.a=1.
			colors[c]=true
	return colors
func _initialize()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("dungeon")
	await frames()
	var game=flow.active
	game.set_process(false)
	game.set_physics_process(false)
	game.resume_game()
	game.phase=game.Phase.FIGHT
	game.exploration=true
	game.player=Vector2(824,328)
	game.direction=Vector2.RIGHT
	game.mouse_in_window=false
	game.settings.distance=16.
	game.settings.global_light=.38
	game.settings.brightness=1.
	game.inventory.accessories.assign(["lantern"])
	game.inventory.set_condition("lantern",1.,false)
	game.zoom_distance=-1.
	game._set_distance(1.)
	var counts:Dictionary={}
	var spans:Dictionary={}
	var sampled:Dictionary={}
	var preview:bool=DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args()
	var out:=OS.get_environment("TEMP").path_join("knightgame-enemy-gore")
	if preview: DirAccess.make_dir_recursive_absolute(out)
	for kind:String in SPECIES:
		game.enemies.clear()
		game.painting.chunks.clear()
		game.painting.sparks.clear()
		game.painting.paving.remains.clear()
		var d=game.Devil.new()
		game._configure_enemy(d,kind)
		d.pos=game.player+Vector2.RIGHT*70.
		d.mode="idle"
		d.timer=0.
		d.cooldown=20.
		game.enemies.append(d)
		var gold:int=game.inventory.gold
		var colors:=native_colors(game.painting._gore_source(d))
		check(colors.size()>5,kind+" has usable real source pigment")
		d.hp=0.
		game._finish_enemy_death(d,Vector2.RIGHT)
		check(d.mode=="dead" and d.timer==0. and d.velocity==Vector2.ZERO,kind+" no visible dying actor/body")
		counts[kind]=game.painting.chunks.size()
		var sampled_colors:Dictionary={}
		var max_area:=0
		for c:Dictionary in game.painting.chunks:
			check(c.gore and colors.has(c.color),kind+" chunk selects actual atlas pigment")
			check(c.fragment_image.get_size().x>=2 and c.fragment_image.get_size().y>=2,kind+" native fragment dimensions")
			max_area=maxi(max_area,c.fragment_image.get_width()*c.fragment_image.get_height())
			sampled_colors[c.color]=true
		sampled[kind]=sampled_colors
		spans[kind]=max_area
		check(game.painting.paving.remains.size()>0 and game.painting.sparks.size()>0,kind+" death creates blood pool and spray")
		check(game.inventory.gold>gold,kind+" Arena existing gold reward")
		var before:int=game.painting.chunks.size()
		var awarded:int=game.inventory.gold
		game._finish_enemy_death(d,Vector2.RIGHT)
		check(game.painting.chunks.size()==before and game.inventory.gold==awarded,kind+" duplicate finish is idempotent")
		check(game.painting.snapshot_remains().size()>game.painting.paving.remains.size(),kind+" mid-flight gibs included in snapshot")
		for i in 12: game.painting.advance(DT)
		if preview:
			game._process(.01)
			game.hud._process(.016)
			game.painting.queue_redraw()
			await frames()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join(kind+".png"))
		for i in 120: game.painting.advance(DT)
		check(game.painting.chunks.is_empty(),kind+" fragments settle rather than leaking temporary actors")
		check(game.painting.paving.remains.size()>0,kind+" leaves persistent pigment")
	check(counts.small_demon<counts.penitent and counts.penitent==counts.cantor and counts.cantor<counts.dragon and counts.dragon==counts.drake,"Small < medium < large burst budgets: "+str(counts))
	check(spans.small_demon<=spans.penitent and spans.small_demon<=spans.cantor and spans.dragon>=spans.small_demon and spans.drake>=spans.small_demon,"Native chunk area scales with body: "+str(spans))
	for i in SPECIES.size():
		for j in range(i+1,SPECIES.size()):
			var a:Dictionary=sampled[SPECIES[i]]
			var b:Dictionary=sampled[SPECIES[j]]
			check(a.keys().any(func(c):return not b.has(c)) or b.keys().any(func(c):return not a.has(c)),"Species have distinctive atlas pigment instead of one red palette")
	print("Enemy gore audit: ",checks," checks, failures ",failures)
	quit(failures)
