extends SceneTree
# Fixed target, exact native tongue ribbon and real arena physics, guard,
# obstruction, persistence and detached Sprite Studio.
const Tongue=preload("res://toad_tongue.gd")
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
var checks:=0
var failures:=0
var game
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func capture(name:String)->void:
	if not graphical:return
	game._process(0.)
	game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual game capture "+name)
func at_distance(distance:float,heading:Vector2)->Vector2:
	for i in 24:
		var ray:=heading.rotated(i*TAU/24.)
		var p:Vector2=game.player+ray*distance
		if game._actor_position_clear(p,11.) and game._clear_path(p,game.player,1.8):
			return p
	return Vector2.INF
func prepare(pos:Vector2):
	game.enemies.clear()
	game.hp=100;game.guard=false;game.invulnerable=0.;game.impulse=Vector2.ZERO;game.dodge=0.
	var d=game.Devil.new();game._configure_enemy(d,"giant_toad")
	d.pos=pos;d.mode="idle";d.cooldown=0.;game.enemies.append(d)
	return d
func wind(d)->void:
	game._devil(d,1./60.)
func finish(d)->void:
	for tick in 60:
		if d.mode!="wind":break
		game._devil(d,1./60.)
func _terrain_fixture(target:Vector2,origin:Vector2)->Rect2:
	var mid:=origin.lerp(target,.68)
	return Rect2(mid-Vector2(7,7),Vector2(14,14))
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var profile:=Kind.profile("giant_toad")
	check(profile.trigger==Tongue.REACH and profile.attack_step==0. and profile.wind==Tongue.WIND and profile.recover==Tongue.RECOVER,"Single shared planted ranged timing")
	check(Tongue.extension(0.)==0. and Tongue.extension(.5)==1. and Tongue.extension(.95)==0.,"Gather, extend and retract clock")
	var base:=Vector2(220,220)
	for h in 8:
		var facing:=Vector2.from_angle(h*TAU/8.)
		var close:=Tongue.cells(base,facing,.5,base+facing*50.)
		var far_cells:=Tongue.cells(base,facing,.5,base+facing*Tongue.REACH)
		check(close.size()>10 and far_cells.size()>close.size()*1.5 and far_cells.all(func(p):return Vector2(p.pixel).snapped(Vector2.ONE*2.)==p.pixel and float(p.height)>0.),"Native separate ribbon scales with aim, heading "+str(h))
		var tail:Vector2=base+facing*Tongue.REACH
		var nearest:=INF
		for p:Dictionary in far_cells:nearest=minf(nearest,Vector2(p.ground).distance_to(tail))
		check(nearest<1.6,"Actual endpoint is the requested distance, heading "+str(h))
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	game=current_scene.active
	game.set_process(false);game.set_physics_process(false)
	game.settings.godmode=false;game.settings.global_light=0.;game.settings.brightness=1.
	game.settings.enemy_speed=1.;game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.
	game.player=Vector2(842,328);game.phase=game.Phase.FIGHT
	game.mouse_in_window=false
	var outfit:Dictionary=game.inventory.body.duplicate(true)
	var accessories:Array=game.inventory.accessories.duplicate()
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.accessories.clear()
	var original:Vector2=game.player
	var start:=at_distance(94.,Vector2.RIGHT)
	check(start.is_finite(),"Clear actual arena ranged test site")
	if not start.is_finite():quit(failures+1);return
	var d=prepare(start)
	wind(d)
	check(d.mode=="wind" and d.tongue_aim==original,"Toad stops at range and commits target")
	finish(d)
	check(game.hp==100-roundi(float(profile.damage)*game.inventory.damage_multiplier()) and d.pos.distance_to(start)<.03 and d.mode=="recover","Stationary ranged tongue hits exactly once, at 94 world units")
	var hp:int=game.hp
	for i in 10:game._devil(d,1./60.)
	check(game.hp==hp,"Retraction cannot duplicate damage")
	d=prepare(start);wind(d)
	var fixed_mark:Vector2=d.tongue_aim
	var away:Vector2=(original-start).orthogonal().normalized()*42.
	game.player=original+away
	if not game._actor_position_clear(game.player,11.):game.player=original-away
	check(game._actor_position_clear(game.player,11.),"Side-step test uses a legal player location")
	finish(d)
	check(game.hp==100 and d.tongue_aim==fixed_mark,"Locked ray misses a lateral dodge")
	game.player=original
	d=prepare(start);wind(d)
	var locked:Vector2=d.tongue_aim
	d.pos=locked+d.strike*32.
	var past:=Tongue.contact(game,d,game.player)
	check(not past.hit and past.end==d.pos,"Knockback past locked point cannot reverse the tongue")
	d=prepare(start);wind(d)
	game.invulnerable=.2;game.dodge=.3
	finish(d)
	check(game.hp==100,"Existing airborne dodge invulnerability honored")
	d=prepare(start);wind(d)
	var old_walls:Array=game.walls
	game.walls=old_walls.duplicate()
	var wall:=_terrain_fixture(original,start)
	game.walls.append(wall)
	finish(d)
	check(game.hp==100 and not wall.has_point(d.tongue_end) and d.tongue_end.distance_to(start)<start.distance_to(original)*.73,"Newly blocked ray clips at near wall, no damage")
	game.walls=old_walls
	d=prepare(start);wind(d)
	game.inventory.body.left_arm="shield";game.inventory.body.right_arm="sword"
	game.inventory.set_condition("shield",1.,false)
	game.guard=true;game.guard_age=.40;game.direction=original.direction_to(start)
	game.barrier=game.guard_capacity("shield")
	var before:float=game.barrier
	finish(d)
	check(game.hp==100 and game.barrier<before and d.mode=="stagger","Front shield intercept uses actual guard damage and recoil")
	d=prepare(start);wind(d);game.guard=true;game.guard_age=.40;game.direction=-original.direction_to(start)
	game.barrier=game.guard_capacity("shield")
	finish(d)
	check(game.hp<100,"Rear-facing shield cannot intercept actual tongue")
	game.inventory.body.left_arm="";game.inventory.body.right_arm=""
	d=prepare(at_distance(128.,Vector2.RIGHT))
	var farther:Vector2=d.pos
	for i in 200:
		game._devil(d,1./60.)
		if d.mode=="wind":break
	check(d.mode=="wind" and d.pos.distance_to(farther)>10. and d.pos.distance_to(original)>50.,"Approaches by hops then plants at ranged attack distance")
	# Native body clip is independent of the dynamic tongue art.
	var rig:=Rig.new();rig.select_entity("giant_toad")
	check(absf(rig.action_time()-Tongue.WIND-Tongue.RECOVER)<.001,"Detached Studio shares actual action timing")
	rig.render("Strike",5,0)
	var exact_body:Image=rig.fine_pixels()
	var preview:=Tongue.preview_sprite(exact_body,rig.anchor,5,0,func(c:Color):return c)
	check(preview.get_used_rect().size.x>exact_body.get_used_rect().size.x+20 and preview.get_used_rect().end.x<128,"Editor scrubber composites the separate tongue at native pitch")
	var area:=Area.new();area.configure_preview(rig,"giant_toad",{})
	root.add_child(area);await process_frame
	area.set_physics_process(false)
	area.facing=Vector2.RIGHT
	area.request_enemy_action(rig.action())
	var area_start:Vector2=area.player
	for i in 36:area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.pose_clip=="Strike" and area.player==area_start and area.enemy_mark.distance_to(area_start)<=Tongue.REACH+.01,"Detached attack plants and limits mouse-directed tongue")
	if graphical:
		await process_frame;await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("toad-tongue-studio.png"))==OK,"Actual detached Studio tongue capture")
	area.queue_free();await process_frame
	# A fresh scene avoids damage/gore from earlier cases in final captures.
	if graphical:
		current_scene.open_destination("dungeon")
		await process_frame;await process_frame
		game=current_scene.active
		game.set_process(false);game.set_physics_process(false)
		game.settings.godmode=false;game.settings.global_light=0.;game.settings.brightness=1.
		game.settings.distance=16.;game.zoom_distance=-1.;game._set_distance(1.)
		game.inventory.body.assign(outfit);game.inventory.accessories.assign(accessories)
		game.inventory.body.right_arm="sword";game.inventory.body.left_arm=""
		if not "lantern" in game.inventory.accessories:game.inventory.accessories.append("lantern")
		game.inventory.set_condition("lantern",1.,false)
		game.player=original;game.phase=game.Phase.FIGHT;game.mouse_in_window=false
		for h in [0,2,4,6]:
			var facing:=Vector2.from_angle(h*TAU/8.)
			var site:=at_distance(92.,-facing)
			if not site.is_finite():continue
			d=prepare(site);game.direction=original.direction_to(site)
			wind(d)
			for i in 34:game._devil(d,1./60.)
			await capture("toad-tongue-heading-%d.png"%h)
	# Exercise the exact floor record, not a bespoke serializer.
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://toad-tongue-qa"
	demo.seed_text="42";demo._start_run();await process_frame
	var seed:=0
	while seed<100 and Land.generate({"seed":seed,"difficulty":"swarm","terrain":"plains","approach":Vector2.RIGHT,"wildlife_pool_v2":true}).enemies.all(func(e):return e.sprite!="giant_toad"):seed+=1
	check(seed<100,"Seeded real outdoor toad encounter available")
	if seed<100:
		var encounter:Dictionary={"seed":seed,"difficulty":"swarm","terrain":"plains","approach":Vector2.RIGHT,"wildlife_pool_v2":true,"outdoor_props_v3":true,"state":Land.state(),"return_position":Vector2.ZERO,"return_zoom":1}
		demo.run.minutes=720.
		demo._enter_wilderness(encounter,"entry");await process_frame
		game=demo.stage;game.set_process(false);game.set_physics_process(false)
		var id:String=game.actor_by_id.keys()[0]
		d=game.actor_by_id[id]
		var point:=at_distance(94.,Vector2.RIGHT)
		check(point.is_finite() and d.creature=="giant_toad","Actual expedition toad test site")
		if point.is_finite():
			d.pos=point;d.mode="wind";d.timer=.12
			d.strike=d.pos.direction_to(game.player)
			d.tongue_aim=game.player;d.tongue_end=game.player;d.tongue_height=Tongue.TARGET_HEIGHT
			var lock:Vector2=d.tongue_aim
			d.tongue_end=Tongue.contact(game,d,game.player).end
			var tip:Vector2=d.tongue_end
			game.snapshot()
			check(game.floor_state.enemies[id].tongue_aim==lock and game.floor_state.enemies[id].tongue_end==tip,"Actual active floor saves committed tongue endpoints")
			check(demo.checkpoint(),"Active tongue encounter checkpoint")
			demo._resume_slot(demo.run.slot);await process_frame
			game=demo.stage;game.set_process(false);game.set_physics_process(false)
			var restored=game.actor_by_id[id]
			check(restored.tongue_aim==lock and restored.tongue_end.distance_to(tip)<.1 and restored.mode=="wind","Save/re-entry preserves exact locked ray, not new target")
			if graphical:
				restored.timer=.001 # exact full extension immediately before the single committed contact
				game.direction=game.player.direction_to(restored.pos)
				game.settings.distance=16.;game.zoom_distance=-1.;game._set_distance(1.)
				game.mouse_in_window=false
				await capture("toad-tongue-wilderness.png")
	print("Toad tongue audit: ",checks," checks, ",failures," failures")
	quit(failures)
