extends SceneTree
# Actual generated dungeon with maximum eight native combat rigs.
const Party=preload("res://expedition/follower_party.gd")
const Rig=preload("res://wardrobe.gd")
const DT:=1./60.
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func _initialize()->void:
	run.call_deferred()
func stats(name:String,values:Array[float])->void:
	values.sort()
	var avg:=0.
	for value in values:avg+=value
	print("%s n=%d mean=%.2f ms p50=%.2f p95=%.2f max=%.2f"%[name,values.size(),avg/values.size(),values[values.size()/2],values[mini(values.size()-1,floori(values.size()*.95))],values[-1]])
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	await process_frame
	var demo=flow.active
	demo.store.directory="user://follower-perf"
	demo.seed_text="42"
	demo._start_run()
	var records:Array=[]
	for i in 8:
		var look:=Rig.DEFAULT.duplicate()
		look.head="nasal"
		look.chest="mail"
		look.tunic=true
		look.surcoat=true
		look.cloth=Color.from_hsv(float(i)/8.,.3,.42)
		look.right_arm=["sword","spear","mace"][i%3]
		look.left_arm="plain_wooden_shield"
		records.append({"id":"knight-%d"%i,"name":"Knight %d"%i,"body":"male","role":"knight","combat":true,"look":look,"hp":100.,"price":5})
	demo.run.followers=records
	demo._enter_floor(0)
	var wait:=Time.get_ticks_msec()+20000
	while demo.loading_floor and Time.get_ticks_msec()<wait:await process_frame
	check(demo._in_floor(),"Actual dungeon loaded")
	if not demo._in_floor():quit(failures+1);return
	var g=demo.stage
	g.set_process(false)
	g.set_physics_process(false)
	g.resume_game()
	g.enemies.clear()
	g.settings.godmode=false
	g.mouse_in_window=false
	g.inventory.accessories.assign(["lantern"])
	g.inventory.set_condition("lantern",1.,false)
	g.inventory.lantern_enabled=true
	var party=g.follower_party
	party.prewarm_enabled=not "--no-contact-prewarm" in OS.get_cmdline_user_args()
	print("Committed contact prewarm: ",party.prewarm_enabled)
	check(party.actors.size()==8,"Max party contains eight living native knights")
	var phases:Dictionary={}
	for a in party.actors:phases[roundi(a.walk_time*100.)]=true
	check(phases.size()==8,"All eight walking phases staggered before first update")
	var center:Vector2=g.plan.rooms[0]
	for room:Vector2 in g.plan.rooms:
		if g._resolve(room+Vector2.RIGHT*40.,13.).distance_to(room+Vector2.RIGHT*40.)<.2 and g._resolve(room-Vector2.RIGHT*40.,13.).distance_to(room-Vector2.RIGHT*40.)<.2 and g._clear_path(room-Vector2.RIGHT*40.,room+Vector2.RIGHT*40.,10.):
			center=room
			break
	g.player=center
	var placed:Array[Vector2]=[g.player]
	for a in party.actors:
		a.pos=party._safe_place(center,a.index,placed)
		a.waiting=false
		a.target=null
		placed.append(a.pos)
	var actual:bool=DisplayServer.get_name()!="headless"
	var walk:Array[float]=[]
	var walk_gl:Array[float]=[]
	var attack_gl:Array[float]=[]
	if actual:
		g.settings.global_light=.38
		g.settings.brightness=1.
		g.settings.distance=16.
		g.zoom_distance=-1.
		g._set_distance(1.)
	var changed:=0
	for tick in 120:
		g.player=center+Vector2.RIGHT*sin(float(tick)*.07)*36.
		var old:String=str(party.actors.map(func(a):return a.pose_signature))
		var t:=Time.get_ticks_usec()
		g._physics_process(DT)
		walk.append(float(Time.get_ticks_usec()-t)/1000.)
		if str(party.actors.map(func(a):return a.pose_signature))!=old:changed+=1
		if actual:
			g._process(.016)
			g.hud._process(.016)
			g.painting.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			if tick>=5:walk_gl.append(float(Time.get_ticks_usec()-t)/1000.)
	check(changed>8,"Walking samples exercise many real native pose changes")
	stats("Eight follower actual floor walking physics",walk)
	if actual:stats("Eight follower moving GL incl physics",walk_gl)
	# Maximum deliberately synchronized native attack phase: all eight
	# knights traverse every registered attack frame in the same tick.
	g.enemies.clear()
	g.player=center
	var count:=0
	for a in party.actors:
		var enemy=g.Devil.new()
		g._configure_enemy(enemy,"penitent")
		enemy.hp=100.
		enemy.max_hp=100.
		enemy.cooldown=100.
		enemy.hit_stun=5.
		enemy.pos=g._resolve(a.pos+Vector2.RIGHT*35.,13.)
		enemy.mode="idle"
		g.enemies.append(enemy)
		a.pos=g._resolve(enemy.pos-Vector2.RIGHT*35.,Party.RADIUS)
		a.target=enemy
		a.facing=a.pos.direction_to(enemy.pos)
		if a.facing==Vector2.ZERO:a.facing=Vector2.RIGHT
		a.hit.clear()
		a.attack_time=0.
		a.recovery=0.
		a.hit_stun=0.
		a.pose_signature.clear()
		count+=1
	check(count==8,"Eight simultaneous real native attack clocks")
	var attack:Array[float]=[]
	for tick in 34:
		var t:=Time.get_ticks_usec()
		g._physics_process(DT)
		attack.append(float(Time.get_ticks_usec()-t)/1000.)
		if actual:
			g._process(.016)
			g.hud._process(.016)
			g.painting.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			attack_gl.append(float(Time.get_ticks_usec()-t)/1000.)
	stats("Eight synchronized native attack floor physics",attack)
	if actual:stats("Eight synchronized attack GL incl physics",attack_gl)
	check(g.enemies.any(func(d):return d.hp<100.),"Maximum-party native combat still deals actual enemy damage")
	if DisplayServer.get_name()!="headless":
		# Measure actual GL frames with the eight actors and their receiver
		# tags in a live stage. No fake shader/sprite preview.
		var frame_ms:Array[float]=[]
		g.settings.global_light=.38
		g.settings.brightness=1.
		g.settings.distance=16.
		g.zoom_distance=-1.
		g._set_distance(1.)
		for tick in 25:
			var t:=Time.get_ticks_usec()
			g._process(.016)
			g.hud._process(.016)
			g.painting.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			if tick>=5:frame_ms.append(float(Time.get_ticks_usec()-t)/1000.)
		stats("Eight follower actual GL frame wall time",frame_ms)
		check(g.light.get_shader_parameter("follower_count")==8,"Eight material receiver slots bound actual frame")
		var tags:Image=g.surface_buffer.get_texture().get_image()
		var wall_codes:=0
		var follower_codes:Dictionary={}
		for y in range(tags.get_height()):
			for x in range(tags.get_width()):
				var code:=roundi(tags.get_pixel(x,y).b*255.)
				if code>237:wall_codes+=1
				if code>=58 and code<=66 and code!=60:follower_codes[code]=true
		check(wall_codes>100 and follower_codes.size()>2,"Actual overlapping masonry retains wall tags separate from followers")
		var path:=OS.get_environment("TEMP").path_join("knightgame-followers")
		DirAccess.make_dir_recursive_absolute(path)
		root.get_texture().get_image().save_png(path.path_join("eight-knights-stress.png"))
	print("Follower performance audit: ",checks," checks, failures ",failures)
	quit(failures)
