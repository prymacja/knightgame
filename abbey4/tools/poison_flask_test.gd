extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Icons=preload("res://item_icons.gd")
const Poison=preload("res://poison_status.gd")
const Burn=preload("res://burn_status.gd")
const Flask=preload("res://throwables.gd")
const Bindings=preload("res://input_bindings.gd")
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func press_throw()->void:
	var e:=InputEventKey.new()
	e.physical_keycode=KEY_R;e.pressed=true;root.push_input(e)
	e.pressed=false;root.push_input(e)
func foe(g,kind:String,at:Vector2):
	var d=g.Devil.new()
	g._configure_enemy(d,kind,42,3)
	d.pos=at;d.mode="idle";d.cooldown=0.
	g.enemies.append(d)
	return d
func same_coverage(a:Image,b:Image)->bool:
	if a.get_size()!=b.get_size():return false
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x,y).a!=b.get_pixel(x,y).a:return false
	return true
func native_green(a:Image)->int:
	var count:=0
	for y in a.get_height():
		for x in a.get_width():
			var p:=a.get_pixel(x,y)
			if p.a>.5 and p.g>maxf(p.r,p.b)*1.10:count+=1
	return count
func covered_point(g,patch:Dictionary)->Vector2:
	var data:Dictionary=g.throwables.images[patch.seed]
	var image:Image=data.alpha
	var best:=Vector2.INF
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).a<=.5:continue
			var p:Vector2=data.top+Vector2(x*2+1,y*2+1)
			if p.distance_squared_to(patch.position)<best.distance_squared_to(patch.position):best=p
	return best
func frame(g)->void:
	g._process(0.)
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
func graphics(g,d,other)->void:
	if DisplayServer.get_name()=="headless":return
	g.clock=2.
	g.crt=false
	g.settings.global_light=.38
	g.settings.distance=16.;g.zoom_distance=-1.;g._set_distance(1.)
	g.settings.brightness=1.
	g.inventory.add_to_backpack("lantern")
	g.inventory.move_to("lantern","accessories",3)
	g.inventory.set_condition("lantern",1.,false);g.inventory.lantern_enabled=true
	Poison.clear(d);Poison.clear(other)
	await frame(g)
	var plain:Image=g.world_buffer.get_texture().get_image()
	var tags:Image=g.surface_buffer.get_texture().get_image()
	g.poison_enemy(d)
	await frame(g)
	var green:Image=g.world_buffer.get_texture().get_image()
	var tags2:Image=g.surface_buffer.get_texture().get_image()
	var changed:=0;var background:=0;var colored:=0
	var tag:float=g.actor_tag(d)
	for y in tags.get_height():
		for x in tags.get_width():
			var p:=Vector2i(x,y)
			var a:=plain.get_pixelv(p);var b:=green.get_pixelv(p)
			if a==b:continue
			if tags.get_pixelv(p).b>=tag-.004 and tags.get_pixelv(p).b<tag+.021:
				changed+=1
				if b.g>maxf(b.r,b.b):colored+=1
			else:background+=1
	check(changed>25 and colored>changed*.75,"Actual living enemy pigment turns green inside silhouette")
	check(background<10 and tags.get_data()==tags2.get_data(),"Unpoisoned background, other actors and paired material pixels remain unchanged")
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("poison-flask-actual.png"))==OK,"Actual in-game Poison Flask render")
	Poison.clear(d)
	await frame(g)
	check(g.world_buffer.get_texture().get_image().get_data()==plain.get_data(),"Clearing poison restores the exact original pigment")

func run()->void:
	var inv:=Gear.new()
	var icons:=Icons.new()
	check(Gear.item_info("poison_flask").label=="Poison Flask" and Gear.spawnable_id("poison_flask") and Gear.stackable("poison_flask"),"Poison Flask catalog and spawner registration")
	var art:=icons.icon("poison_flask").get_image()
	var water:=icons.icon("water_bottle").get_image()
	check(art.get_size()==Vector2i(32,32) and same_coverage(art,water) and native_green(art)>100,"Native green glass icon retains water-flask silhouette")
	var flight:=Flask.flask_pixels(false,true,true)
	check(flight.get_size()==Vector2i(7,9) and same_coverage(flight,Flask.flask_pixels(false,true)) and native_green(flight)>10,"Native held and airborne green glass silhouette without flame")
	inv.add_to_backpack("poison_flask",2)
	inv.add_to_backpack("water_bottle",1)
	check(inv.move_to("poison_flask","accessories",0) and inv.move_to("water_bottle","accessories",1),"Poison stack can occupy reading-order Accessories")
	inv.add_to_backpack("poison_flask",1)
	check(inv.material_count("poison_flask")==3 and "poison_flask" not in inv.backpack,"Extra poison units merge into the equipped stack")
	Bindings.reset()
	change_scene_to_file("res://abbey.tscn")
	await process_frame;await process_frame
	var g=current_scene
	g.set_process(false);g.set_physics_process(false)
	g.phase=g.Phase.FIGHT;g.enemies.clear();g.hp=100
	g.player=Vector2(820,340);g.direction=Vector2.RIGHT;g.mouse_in_window=false
	g.inventory=inv;g.throwables.game=g
	check(g.throwables.equipped()==["poison_flask","water_bottle"],"Poison flask follows existing HUD and throw selection")
	press_throw()
	check(g.throwables.active() and g.throwables.item=="poison_flask","Actual R input initiates the poison throw")
	g.throwables.advance(.27)
	check(g.throwables.projectiles.size()==1 and g.throwables.projectiles[0].id=="poison_flask" and inv.material_count("poison_flask")==2 and g.throwables.projectiles[0].lift>0.,"Exactly one released unit follows existing airborne parabola")
	g.throwables.advance(.50)
	check(g.throwables.zones.size()==1 and g.throwables.zones[0].id=="poison_flask","Poison Flask shatters into green ground zone")
	# Audit deterministic water geometry/material reuse independently of walls.
	var walls:Array=g.walls;var voids:Array=g.voids
	var blocked=foe(g,"wolf",Vector2(898,330))
	var victim=foe(g,"bandit",Vector2(878,330))
	g.walls=[];g.voids=[];g.throwables.zones.clear();g.throwables.images.clear()
	var center:=Vector2(878,330)
	g.throwables._shatter("poison_flask",center)
	var patch:Dictionary=g.throwables.zones.back()
	var p:Dictionary=g.throwables.images[patch.seed]
	var full:Image=p.alpha
	var liquid:Image=p.material_image
	var water_patch:=patch.duplicate(true);water_patch.id="water_bottle"
	g.throwables._build_patch(water_patch)
	var ordinary:Dictionary=g.throwables.images[patch.seed]
	check(same_coverage(full,ordinary.alpha) and liquid.get_data()==ordinary.material_image.get_data() and native_green(full)>70,"Poison uses identical reflective water geometry/material but green pigment")
	g.walls=[Rect2(center+Vector2(1,-100),Vector2(32,200))]
	g.throwables._build_patch(patch)
	var wet_spot:=covered_point(g,patch)
	check(wet_spot.is_finite() and g.throwables.contains(patch,wet_spot) and not g.throwables.contains(patch,center+Vector2(20,0)) and not g.throwables.water_at(center+Vector2(20,0)),"Wall blocks poison and wet footsteps precisely")
	victim.pos=wet_spot
	var armor:Dictionary=victim.bandit_data.condition.duplicate(true)
	var hp:float=victim.hp
	g.player=wet_spot;g.throwables.advance(.1)
	check(Poison.active(victim) and not Poison.active(blocked) and g.hp==100,"Only exposed enemies acquire poison, not blocked targets or hero")
	g._advance_enemy_poison(victim,.6)
	check(victim.hp==hp and is_equal_approx(victim.poison_tick,.4),"No damage until first elapsed second")
	g.throwables._shatter("poison_flask",center);g.throwables.advance(.01)
	check(is_equal_approx(victim.poison_tick,.4),"Overlapping pools refresh without stacking or resetting cadence")
	g._advance_enemy_poison(victim,.4)
	check(is_equal_approx(victim.hp,hp-Poison.damage(victim.max_hp)) and victim.bandit_data.condition==armor,"Exact poison damage bypasses human armor without wearing it")
	victim.pos=center+Vector2(-80,0)
	g.throwables.advance(.1)
	var lingering:float=victim.poison_remaining
	var before:float=victim.hp
	g._advance_enemy_poison(victim,lingering+2.)
	check(not Poison.active(victim) and is_equal_approx(victim.hp,maxf(0.,before-Poison.damage(victim.max_hp)*5)),"Poison lingers independently then expires without surplus damage")
	Poison.restore(victim,2.4,.15)
	check(Poison.advance(victim,.149)==0 and Poison.advance(victim,.001)==1,"Saved partial pulse retains exact phase")
	Poison.restore(victim,null,null)
	check(not Poison.active(victim),"Legacy missing status loads unpoisoned")
	# Death routes through existing rewards exactly once, including simultaneous burn.
	victim.hp=.1;g.poison_enemy(victim);Burn.ignite(victim)
	var gold:int=g.inventory.gold
	g._advance_enemy_poison(victim,1.)
	var reward:int=g.inventory.gold
	g._advance_enemy_poison(victim,10.);g._advance_enemy_burn(victim,10.)
	check(victim.hp==0. and victim.mode=="dead" and reward>gold and g.inventory.gold==reward and not Poison.active(victim) and not Burn.active(victim),"Poison death rewards only once and clears both statuses")
	var snap:Dictionary=g.throwables.snapshot()
	var saved:PackedByteArray=g.throwables.images[patch.seed].alpha.get_data()
	g.throwables.restore(snap)
	check(g.throwables.images[patch.seed].alpha.get_data()==saved and g.throwables.zones.size()==2,"Poison pools restore deterministic clipped native pigment")
	g.walls=walls;g.voids=voids
	# Fresh graphical arena avoids prior blood/loot obscuring the liquid.
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://abbey.tscn")
		await process_frame;await process_frame
		g=current_scene
		g.set_process(false);g.set_physics_process(false)
		g.phase=g.Phase.FIGHT;g.enemies.clear();g.hp=100
		g.inventory=inv;g.throwables.game=g
		g.player=Vector2(820,340);g.throwables._shatter("poison_flask",Vector2(876,322))
		var green_pool:Dictionary=g.throwables.zones.back()
		var visible=foe(g,"wolf",covered_point(g,green_pool))
		var untouched=foe(g,"wolf_black",Vector2(765,340))
		await graphics(g,visible,untouched)
	# Full actual Game Demo spawner/release/checkpoint and per-enemy status reload.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://poison-regression-"+str(Time.get_ticks_usec())
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"};demo.seed_text="42";demo._start_run()
	await process_frame
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+60000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(demo._in_floor() and not demo.loading_floor,"Actual Game Demo floor entered")
	if demo._in_floor():
		var stage=demo.stage
		stage.set_physics_process(false);stage.set_process(false);stage.paused=false;stage.mouse_in_window=false;stage.direction=Vector2.RIGHT
		check(demo.spawn_item("poison_flask",2) and demo.inventory.move_to("poison_flask","accessories",0),"Actual Game Demo Item Spawner and equip grant")
		check(stage.throwables.begin(),"Real expedition poison throw begins")
		stage.throwables.advance(.27)
		var disk:Dictionary=demo.store.load_slot(demo.run.slot)
		var data:Dictionary=disk.floors.get(0,disk.floors.get("0",{}))
		check(int(disk.inventory.materials.poison_flask)==1 and data.throwables.projectiles[0].id=="poison_flask","Spent flask and airborne projectile atomically checkpointed")
		stage.throwables.advance(.60)
		var zone:Dictionary=stage.throwables.zones[0]
		var enemy_id:String=stage.actor_by_id.keys()[0]
		var enemy=stage.actor_by_id[enemy_id]
		enemy.pos=covered_point(stage,zone)
		stage.throwables.advance(.01)
		stage._advance_enemy_poison(enemy,.37)
		var remaining:float=enemy.poison_remaining;var tick:float=enemy.poison_tick
		check(remaining>0. and demo.checkpoint(),"Real pool applies poison and checkpoints enemy status")
		demo._enter_floor(0,"resume")
		deadline=Time.get_ticks_msec()+60000
		while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
		var resumed=demo.stage
		check(demo._in_floor() and resumed.throwables.zones[0].id=="poison_flask" and demo.inventory.material_count("poison_flask")==1,"Actual floor resume restores pool and spent stack")
		var restored=resumed.actor_by_id[enemy_id]
		check(is_equal_approx(restored.poison_remaining,remaining) and is_equal_approx(restored.poison_tick,tick),"Actual floor resume restores exact per-enemy poison lifetime and cadence")
	print("Poison Flask audit: ",checks," checks, ",failures," failures")
	quit(failures)
