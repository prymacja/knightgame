extends SceneTree
const P=preload("res://poison_status.gd")
const B=preload("res://burn_status.gd")
const Gear=preload("res://equipment_data.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frame(g)->void:
	g._process(0.)
	g.painting.queue_redraw()
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
func clear_armor(g)->void:
	for slot in g.inventory.HEAD_LAYERS+g.inventory.BODY_LAYERS:g.inventory.body[slot]=""
func foe(g,id:String):
	var d=g.Devil.new();g._configure_enemy(d,id)
	d.pos=g.player+Vector2(45,0);d.mode="idle";d.cooldown=0.
	g.enemies.append(d);return d
func reset_hero(g)->void:
	P.clear(g);B.clear(g);g.hp=100;g.invulnerable=0.;g.guard=false;g.injury=0.;g.phase=g.Phase.FIGHT
func run()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame;await process_frame
	var g=current_scene;g.set_process(false);g.set_physics_process(false);g.settings.godmode=false
	g.enemies.clear();g.player=Vector2(820,340);g.direction=Vector2.RIGHT;g.mouse_in_window=false
	clear_armor(g)
	for id in P.VENOMOUS:
		var d=foe(g,id);reset_hero(g)
		check(P.bite_chance(id,g.inventory)==1. and P.bite_succeeds(id,g.inventory,.99999),id+" unarmored 100% chance")
		# Real authored contact occurs at the final windup tick.
		d.mode="wind";d.timer=.001;d.strike=d.pos.direction_to(g.player)
		g._devil(d,1./60.)
		check(g.hp<100 and P.active(g),id+" actual bite deals damage and introduces venom")
		g.enemies.erase(d)
	reset_hero(g)
	var rat=foe(g,"giant_rat");g._receive(rat)
	check(g.hp<100 and not P.active(g) and P.bite_chance("dragon",g.inventory)==0. and P.bite_chance("drake",g.inventory)==0.,"Non-snake bites and dragons never introduce venom")
	g.enemies.clear()
	g.inventory.body.padding="gambeson";g.inventory.set_condition("gambeson",1.,false)
	var padded:=P.bite_chance("giant_snake",g.inventory)
	g.inventory.body.mail_layer="mail";g.inventory.set_condition("mail",1.,false)
	var mailed:=P.bite_chance("giant_snake",g.inventory)
	g.inventory.body.chest="chestplate";g.inventory.set_condition("chestplate",1.,false)
	g.inventory.body.head="helmet";g.inventory.set_condition("helmet",1.,false)
	var layered:=P.bite_chance("giant_snake",g.inventory)
	clear_armor(g);g.inventory.body.chest="chestplate";g.inventory.body.head="helmet"
	g.inventory.set_condition("chestplate",1.,false);g.inventory.set_condition("helmet",1.,false)
	var full:=P.bite_chance("giant_snake",g.inventory)
	check(padded<1. and mailed<padded and layered<=full and absf(full-.05)<.005,"Worn protective layers reduce probability; intact chestplate and helmet yield ~5%")
	check(P.bite_succeeds("king_cobra",g.inventory,.049) and not P.bite_succeeds("king_cobra",g.inventory,.055),"Exact plate bite threshold, no random-test flake")
	g.inventory.set_condition("chestplate",0.,false)
	check(P.bite_chance("giant_snake",g.inventory)>full,"Broken plate provides no venom protection")
	clear_armor(g);reset_hero(g)
	var snake=foe(g,"king_cobra")
	g.inventory.body.left_arm="shield";g.inventory.body.right_arm="sword";g.inventory.set_condition("shield",1.,false)
	g.guard=true;g.guard_age=.40;g.barrier=g.guard_capacity("shield")
	g._receive(snake)
	check(g.hp==100 and not P.active(g),"Real shield contact prevents venom")
	reset_hero(g);g.invulnerable=.5;g._receive(snake)
	check(g.hp==100 and not P.active(g),"Hit invulnerability prevents damage and new venom")
	reset_hero(g);g.settings.godmode=true;g._receive(snake)
	check(g.hp==100 and not P.active(g),"God Mode prevents venom from a bite")
	g.poison_player();g._advance_player_poison(1.)
	check(g.hp==100 and is_equal_approx(g.poison_remaining,5.),"God Mode protects existing venom pulse without stopping expiration")
	g.settings.godmode=false;reset_hero(g);g.poison_player();g._advance_player_poison(.6)
	check(g.hp==100 and is_equal_approx(g.poison_tick,.4),"No injury until complete second elapses")
	g.poison_player();g.inventory.body.chest="chestplate";g.inventory.set_condition("chestplate",1.,false)
	g.guard=true;g.invulnerable=.62;var condition:float=g.inventory.condition_of("chestplate")
	g._advance_player_poison(.4)
	check(g.hp==97 and g.inventory.condition_of("chestplate")==condition,"Venom ignores armor, shield and hit invulnerability without gear wear")
	g._advance_player_poison(10.)
	check(g.hp==82 and not P.active(g),"Six nonstacking pulses expire exactly")
	reset_hero(g);g.hp=2;g.poison_player();g.ignite_player();g._advance_player_poison(1.)
	check(g.hp==0 and g.phase==g.Phase.DEAD and not P.active(g) and not B.active(g),"Lethal poison uses ordinary death phase and clears both statuses")
	reset_hero(g);g.enemies.clear();g.throwables.zones.clear();g.throwables.images.clear()
	g.player=Vector2(820,340);g.throwables._shatter("poison_flask",Vector2(878,330));g.throwables._shatter("water_bottle",Vector2(770,330))
	var patch:Dictionary=g.throwables.zones[0];var image:Dictionary=g.throwables.images[patch.seed]
	var at:Vector2=Vector2.INF
	for y in image.alpha.get_height():
		for x in image.alpha.get_width():
			if image.alpha.get_pixel(x,y).a>.5:at=image.top+Vector2(x*2+1,y*2+1);break
		if at.is_finite():break
	var d=foe(g,"wolf");d.pos=at;g.poison_enemy(d);g.poison_player()
	var visual=g.painting.poison_visuals
	visual.advance(.02,g.painting)
	var actor_sources:=false;var pool_sources:=false;var origins_valid:=true
	for particle in visual.bubbles:
		if typeof(particle.source)==TYPE_OBJECT and particle.source==d:actor_sources=true
		if typeof(particle.source)==TYPE_INT and particle.source==patch.seed:pool_sources=true;origins_valid=origins_valid and g.throwables.contains(patch,particle.position)
	check(actor_sources and pool_sources and origins_valid,"Bubble births originate from poisoned actor and exact clipped poison texels, not water")
	var first:Dictionary=visual.bubbles[0];var first_y:float=first.position.y
	visual.advance(.2,g.painting)
	check(first.position.y<first_y,"Bubbles drift upward at bounded speed")
	for i in 240:visual.advance(1./60.,g.painting)
	check(visual.bubbles.size()<=visual.BUDGET,"Emitter remains bounded over sustained poison")
	if DisplayServer.get_name()!="headless":
		g.settings.global_light=.6;g.settings.distance=16.;g.zoom_distance=-1.;g._set_distance(1.);g.crt=false
		g.inventory.body.left_arm="";g.inventory.body.right_arm="sword";g.inventory.accessories.clear();clear_armor(g)
		P.clear(d);P.clear(g);visual.bubbles.clear();visual.actor_wait.clear();visual.pool_wait.clear();await frame(g)
		var plain:PackedByteArray=g.world_buffer.get_texture().get_image().get_data();var material:PackedByteArray=g.surface_buffer.get_texture().get_image().get_data()
		g.poison_player();g.poison_enemy(d);await frame(g)
		check(g.world_buffer.get_texture().get_image().get_data()!=plain and g.surface_buffer.get_texture().get_image().get_data()==material,"Actual poison tint changes pigment only")
		for i in 75:visual.advance(1./60.,g.painting)
		await frame(g)
		check(g.surface_buffer.get_texture().get_image().get_data()==material and visual.bubbles.size()>0,"Actual rising bubbles do not change the material buffer")
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("snake-poison-bubbles-game.png"))==OK,"Actual in-game poison and bubbles capture")
		P.clear(d);P.clear(g);visual.bubbles.clear();await frame(g)
		check(g.world_buffer.get_texture().get_image().get_data()==plain,"Unpoisoned pigment exact after all bubbles and status clear")
	# Existing sources disappear after natural lifetimes, not forever.
	P.clear(d);P.clear(g);g.throwables.zones.clear();visual.advance(2.,g.painting)
	check(visual.bubbles.is_empty() and visual.actor_wait.is_empty() and visual.pool_wait.is_empty(),"Expired sources and particles retire completely")
	change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
	var flow=current_scene;flow.open_destination("expedition");await process_frame
	var demo=flow.active;demo.store.directory="user://snake-venom-test-"+str(Time.get_ticks_usec());demo.selected_profile={"name":"Martin","cognomen":"The Brave"};demo.seed_text="42";demo._start_run();await process_frame
	demo._enter_floor(0);var deadline:=Time.get_ticks_msec()+60000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	var stage=demo.stage;stage.set_physics_process(false);stage.set_process(false);stage.poison_player();stage._advance_player_poison(.37)
	var remaining:float=stage.poison_remaining;var tick:float=stage.poison_tick
	check(demo.checkpoint() and demo.run.poison_remaining==remaining and demo.run.poison_tick==tick,"Actual Game Demo checkpoints player status")
	demo._enter_floor(0,"resume");deadline=Time.get_ticks_msec()+60000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
	check(is_equal_approx(stage.poison_remaining,remaining) and is_equal_approx(stage.poison_tick,tick),"Actual stage resume restores exact venom duration and cadence")
	var before:Dictionary=demo._rest_burn_state();demo.sleep_until_dawn()
	check(not P.active(stage) and demo.run.poison_remaining==0.,"Overnight rest extinguishes player venom")
	demo._restore_rest_burn(before)
	check(is_equal_approx(stage.poison_remaining,remaining) and is_equal_approx(stage.poison_tick,tick) and demo.run.poison_remaining==remaining,"Failed rest rollback helper restores venom exactly")
	print("Snake venom audit: ",checks," checks, ",failures," failures")
	quit(failures)
