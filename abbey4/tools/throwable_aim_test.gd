extends SceneTree
const Flask=preload("res://throwables.gd")
const Gear=preload("res://equipment_data.gd")
const Icons=preload("res://item_icons.gd")
const Binding=preload("res://input_bindings.gd")
const Catalog=preload("res://expedition/town_shop_catalog.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func key(code:int,down:bool,echo:=false)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=down;e.echo=echo;root.push_input(e)
func freeze(g)->void:
	g.set_process(false);g.set_physics_process(false);g.paused=false;g.phase=g.Phase.FIGHT;g.mouse_in_window=false;g.direction=Vector2.RIGHT
func reset(g)->void:
	g.throwables.restore({});g.inventory.accessories.fill("");g.enemies.clear();g.hp=100
func enemy(g,at:Vector2,health:float):
	var d=g.Devil.new();g._configure_enemy(d,"penitent");d.pos=at;d.hp=health;d.max_hp=health;d.mode="idle";g.enemies.append(d);return d
func pixels(image:Image)->int:
	var count:=0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).a>.5:count+=1
	return count
func capture(g,label:String)->void:
	if DisplayServer.get_name()=="headless":return
	g._process(0.)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_temp_dir().path_join("throwable-aim-"+label+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Actual in-game capture: "+label)
func run()->void:
	Binding.reset()
	var gear:=Gear.new();var icons:=Icons.new()
	for id in ["gunpowder","bomb","holy_hand_grenade"]:
		check(Gear.stackable(id) and id in Gear.spawn_ids() and Catalog.category(id)=="chandler" and Catalog.price(id)>0,"Stackable spawner and Chandler catalogue: "+id)
		var image:Image=icons.icon(id).get_image()
		check(image.get_size()==Vector2i(32,32) and pixels(image)>80 and pixels(image)<1024,"Native distinct inventory silhouette: "+id)
	check(icons.icon("bomb").get_image().get_data()!=icons.icon("holy_hand_grenade").get_image().get_data(),"Bomb and Holy Hand Grenade have distinct inventory art")
	check(Flask.item_pixels("bomb").get_size()==Vector2i(7,9) and Flask.item_pixels("holy_hand_grenade").get_data()!=Flask.item_pixels("water_bottle").get_data(),"Held and airborne art is native and differentiated")
	change_scene_to_file("res://abbey.tscn");await process_frame;await process_frame
	var g=current_scene;freeze(g);reset(g)
	var wall_backup:Array=g.walls;var void_backup:Array=g.voids
	g.player=Vector2(820,340);g.walls=[];g.voids=[]
	g.inventory.add_to_backpack("holy_hand_grenade",2);g.inventory.move_to("holy_hand_grenade","accessories",0)
	g.inventory.add_to_backpack("bomb",4);g.inventory.move_to("bomb","accessories",1)
	g.inventory.add_to_backpack("gunpowder",2)
	check(not g.inventory.move_to("gunpowder","accessories",2) and g.throwables.equipped()==["holy_hand_grenade","bomb"],"Gunpowder is material-only; new throwables obey reading-order Accessories")
	key(KEY_R,true)
	check(g.throwables.aiming and not g.throwables.active() and is_equal_approx(g.throwables.aim_range(),Flask.MIN_RANGE),"Physical press starts minimum-range preview, not weapon animation")
	var center:Vector2=g.throwables.preview_center();var dots:PackedVector2Array=g.throwables.preview_dots()
	check(dots.size()>50 and Array(dots).all(func(p):return absf(p.distance_to(center)-Flask.HOLY_RADIUS)<.01),"Holy ring dots match actual larger radius")
	g.throwables.advance(Flask.AIM_HALF_CYCLE*.5);key(KEY_R,true,true)
	check(is_equal_approx(g.throwables.aim_range(),(Flask.MIN_RANGE+Flask.RANGE)*.5),"Range grows continuously and key-repeat does not reset phase")
	g.throwables.advance(Flask.AIM_HALF_CYCLE*.5)
	check(is_equal_approx(g.throwables.aim_range(),Flask.RANGE),"Held range reaches maximum")
	g.throwables.advance(Flask.AIM_HALF_CYCLE*.5)
	check(is_equal_approx(g.throwables.aim_range(),(Flask.MIN_RANGE+Flask.RANGE)*.5),"Range reverses smoothly toward minimum")
	g.throwables.advance(Flask.AIM_HALF_CYCLE*.5)
	check(is_equal_approx(g.throwables.aim_range(),Flask.MIN_RANGE) and g.inventory.material_count("holy_hand_grenade")==2 and g.throwables.projectiles.is_empty(),"Full oscillation repeats without spending anything")
	g.throwables.advance(Flask.AIM_HALF_CYCLE*.33)
	g.direction=Vector2.DOWN
	var locked:Vector2=g.throwables.preview_center()
	key(KEY_R,false)
	check(g.throwables.active() and not g.throwables.aiming and g.throwables.cast_target.is_equal_approx(locked),"Release commits the exact current aim in the updated direction")
	g.throwables.advance(.27)
	check(g.inventory.material_count("holy_hand_grenade")==1 and g.throwables.projectiles.size()==1,"One unit spent only on native animation release")
	g.throwables.advance(.6)
	check(g.throwables.zones.size()==1 and g.throwables.zones[0].position.is_equal_approx(locked) and g.throwables.water_at(locked),"Real larger water patch lands on the preview point")
	var holy:Dictionary=g.throwables.zones[0];var normal:=holy.duplicate(true);normal.id="water_bottle";normal.seed+=1
	g.throwables._build_patch(normal)
	var holy_art:Image=g.throwables.images[holy.seed].alpha;var water_art:Image=g.throwables.images[normal.seed].alpha
	check(pixels(holy_art)>pixels(water_art)*1.6 and holy_art.get_width()>water_art.get_width(),"Larger sacred splash really covers more native wet texels")
	var saved:Dictionary=g.throwables.snapshot();g.throwables.restore(saved)
	check(g.throwables.zones.size()==1 and g.throwables.water_at(locked) and g.throwables.images[holy.seed].alpha.get_data()==holy_art.get_data(),"Sacred wet patch restores byte-identically")
	# Alternate binding is one logical held gesture; release last only.
	Binding.set_slot("throw",1,[KEY_H,0]);g.inventory.move_to("holy_hand_grenade","backpack",g.inventory._first_free("backpack"));g.direction=Vector2.RIGHT
	key(KEY_R,true);key(KEY_H,true);key(KEY_R,false)
	check(g.throwables.aiming and not g.throwables.active() and g.throwables.item=="bomb","Alternate binding holds preview until final physical release")
	g.throwables.advance(Flask.AIM_HALF_CYCLE*.5)
	g.walls=[Rect2(g.player+Vector2(85,-90),Vector2(15,180))]
	var near_wall:Vector2=g.throwables.preview_center();dots=g.throwables.preview_dots()
	check(is_equal_approx(near_wall.x,g.player.x+84.25) and dots.size()>5 and Array(dots).all(func(p):return p.x<g.player.x+85. and absf(p.distance_to(near_wall)-Flask.BOMB_RADIUS)<.01),"Smaller bomb ring stops at wall and shows only reachable arc")
	g.pause_game();key(KEY_H,false);g.paused=false
	check(not g.throwables.aiming and not g.throwables.active() and g.inventory.material_count("bomb")==4,"Pause cancels preview and ignores late release without spending")
	# Test actual wall-clipped damage against living entities and exact one-shot consumption.
	g.walls=[];g.direction=Vector2.RIGHT;g.player=Vector2(820,340)
	key(KEY_R,true);g.throwables.advance(Flask.AIM_HALF_CYCLE*.5)
	var blast:Vector2=g.throwables.preview_center()
	var close=enemy(g,blast+Vector2(-12,0),9.);var dead=enemy(g,blast+Vector2(-8,10),1.)
	var far=enemy(g,blast+Vector2(-45,0),9.);var blocked=enemy(g,blast+Vector2(15,0),9.)
	g.walls=[Rect2(blast+Vector2(4,-80),Vector2(6,160))]
	key(KEY_R,false);g.throwables.advance(.27)
	check(g.inventory.material_count("bomb")==3 and g.throwables.projectiles.size()==1,"Bomb uses same one-unit throw animation/airborne ledger")
	g.throwables.advance(.60)
	check(is_equal_approx(close.hp,9.-Flask.BOMB_DAMAGE) and dead.mode=="dead" and far.hp==9. and blocked.hp==9.,"Bomb high damage once, ordinary death path, no damage outside radius or through wall")
	check(g.throwables.zones.size()==1 and g.throwables.projectiles.is_empty() and not g.throwables.impacts.is_empty(),"Explosion is transient; no persistent damaging zone")
	g.throwables.advance(1.)
	check(is_equal_approx(close.hp,9.-Flask.BOMB_DAMAGE) and g.throwables.impacts.is_empty(),"No repeated blast damage after the visual disperses")
	g.walls=wall_backup;g.voids=void_backup
	Binding.reset()
	# Actual Game Demo spawner/save flow, then resume a spent airborne bomb.
	change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
	var flow=current_scene;flow.open_destination("expedition");await process_frame
	var demo=flow.active;demo.store.directory="user://throw-aim-"+str(Time.get_ticks_usec());demo.selected_profile={"name":"Martin","cognomen":"The Brave"};demo.seed_text="42";demo._start_run();await process_frame;demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+60000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(demo._in_floor(),"Actual expedition enters generated floor")
	if demo._in_floor():
		var stage=demo.stage;freeze(stage)
		check(demo.spawn_item("bomb",2) and demo.spawn_item("holy_hand_grenade",2) and demo.spawn_item("gunpowder",3) and demo.inventory.move_to("bomb","accessories",0),"Actual Item Spawner grants and equips new items")
		key(KEY_R,true);stage.throwables.advance(Flask.AIM_HALF_CYCLE*.33);key(KEY_R,false);stage.throwables.advance(.27)
		var disk:Dictionary=demo.store.load_slot(demo.run.slot);var data:Dictionary=disk.floors.get(0,disk.floors.get("0",{}))
		check(int(disk.inventory.materials.bomb)==1 and data.throwables.projectiles.size()==1 and data.throwables.projectiles[0].has("range"),"Saved one spent bomb and exact charged projectile range together")
		demo._enter_floor(0,"resume");deadline=Time.get_ticks_msec()+60000
		while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
		if demo._in_floor():
			stage=demo.stage;freeze(stage)
			check(stage.throwables.projectiles.size()==1 and demo.inventory.material_count("bomb")==1,"Resume retains one airborne bomb without duplicating quantity")
			stage.throwables.advance(.6)
			disk=demo.store.load_slot(demo.run.slot);data=disk.floors.get(0,disk.floors.get("0",{}))
			check(data.throwables.projectiles.is_empty() and int(disk.inventory.materials.bomb)==1 and not data.throwables.zones.any(func(z):return z.id=="bomb"),"Bomb impact checkpoints removal and never creates repeatable saved blast")
	# Render on the actual generated room, never the isolated synthetic
	# geometry used above to probe exact collision/damage boundaries.
	if demo._in_floor() and DisplayServer.get_name()!="headless":
		var stage=demo.stage;freeze(stage);demo.set_process(false)
		stage.enemies.clear();stage.throwables.restore({});stage.inventory.accessories.fill("");stage.inventory.sync_materials()
		stage.settings.distance=18.;stage.zoom_distance=-1.;stage._set_distance(1.)
		stage.settings.global_light=.30;stage.settings.brightness=1.;stage.crt=false
		if not stage.inventory.owns("lantern"):stage.inventory.add_to_backpack("lantern")
		stage.inventory.move_to("lantern","accessories",4);stage.inventory.set_condition("lantern",1.,false);stage.inventory.lantern_enabled=true
		var start:Vector2=stage.player;var axis:=Vector2.RIGHT;var found:=false;var best_clearance:=-1.
		for room:Vector2 in stage.plan.rooms:
			if stage._resolve(room,40.).distance_to(room)>.2:continue
			var clearance:=1000.
			for prop:Dictionary in stage.plan.get("props",[]):clearance=minf(clearance,room.distance_to(Vector2(prop.position)))
			if clearance<=best_clearance:continue
			for di in 16:
				var direction:=Vector2.from_angle(di*TAU/16.)
				var origin:=room-direction*Flask.RANGE
				if stage._resolve(origin,14.).distance_to(origin)>.2 or not stage._clear_path(origin,room,2.):continue
				start=origin;axis=direction;found=true;best_clearance=clearance;break
		check(found,"Real dungeon offers a clear charged throw route")
		if found:
			stage.player=start;stage.direction=axis
			check(stage.inventory.move_to("holy_hand_grenade","accessories",0) and stage.inventory.move_to("bomb","accessories",1),"Sacred and bomb stacks both equipped in graphical witness")
			key(KEY_R,true);stage.throwables.advance(Flask.AIM_HALF_CYCLE*.5)
			await capture(stage,"holy-mid")
			stage.throwables.advance(Flask.AIM_HALF_CYCLE*.5)
			check(stage.throwables.aiming and stage.throwables.item=="holy_hand_grenade" and stage.throwables.preview_dots().size()>20,"Actual dungeon sacred preview is active")
			await capture(stage,"holy-max")
			key(KEY_R,false);stage.throwables.advance(.27);stage.throwables.advance(.6)
			var sacred:Vector2=stage.throwables.zones[0].position
			stage.player=stage._resolve(sacred+Vector2(-30,60),12.)
			await capture(stage,"holy-pool")
			stage.inventory.move_to("holy_hand_grenade","backpack",stage.inventory._first_free("backpack"))
			stage.throwables.restore({});stage.player=start;stage.direction=axis
			key(KEY_R,true);stage.throwables.advance(Flask.AIM_HALF_CYCLE)
			check(stage.throwables.aiming and stage.throwables.item=="bomb" and stage.throwables.preview_dots().size()>12,"Actual dungeon bomb preview is active")
			await capture(stage,"bomb-aim")
			key(KEY_R,false);stage.throwables.advance(.27);stage.throwables.advance(.6);stage.throwables.advance(.13)
			check(stage.throwables.impacts.any(func(impact):return impact.id=="bomb"),"Actual bomb burst exists at captured frame")
			stage.player=stage._resolve(sacred+Vector2(-25,38),12.)
			await capture(stage,"bomb-impact")
	print("Throwable aim audit: ",checks," checks, ",failures," failures")
	quit(failures)
