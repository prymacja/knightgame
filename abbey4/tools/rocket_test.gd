extends SceneTree

const Gear=preload("res://equipment_data.gd")
const Art=preload("res://rocket_art.gd")
const Icons=preload("res://item_icons.gd")
const Bindings=preload("res://input_bindings.gd")
const Store=preload("res://expedition/run_store.gd")
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.paused=false;stage.mouse_in_window=false
	stage.settings.godmode=false;stage.phase=stage.Phase.FIGHT;stage.hp=100
func click(g,down:bool)->void:
	var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
	g._input(event)
func equip(g,hand:String)->void:
	check(g.inventory.move_to("rocket",hand),"Physical inventory equips Rocket in "+hand)
func safe_lane(g)->Array:
	for room:Vector2 in g.plan.rooms:
		var p:Vector2=g._resolve_player(room)
		for h in 8:
			var axis:=Vector2.from_angle(h*TAU/8.)
			if g._clear_path(p,p+axis*105.):return [p,axis]
	return []
func target(g,at:Vector2):
	var foe=g.Devil.new();g._configure_enemy(foe,"small_demon")
	foe.hp=10.;foe.max_hp=10.;foe.pos=at;foe.mode="idle";foe.radius=10.
	g.enemies.append(foe)
	return foe
func capture(g,path:String)->void:
	if DisplayServer.get_name()=="headless":return
	g.settings.global_light=.82;g._process(0.)
	await frames(4);await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(path))==OK,"Actual in-game capture "+path)
func run()->void:
	Bindings.reset()
	check(Gear.spawnable_id("rocket") and "rocket" in Gear.SHOP_STOCK and "rocket" in Gear.WEAPON_HANDS and not Gear.stackable("rocket"),"Independent physical weapon registry and stock")
	check(Icons.new().icon("rocket").get_size()==Vector2(32,32) and Art.icon_image().get_used_rect().has_area(),"Actual native 32-pixel inventory silhouette")
	for h in 8:
		check(Art.flight(h).get_image().get_used_rect().has_area(),"Native directional projectile art "+str(h))
	var rig:=Rig.new()
	for hand in ["right_arm","left_arm"]:
		for h in 8:
			for clip in ["Idle","Walk"]:
				rig.look=Rig.DEFAULT.duplicate();rig.look.right_arm="";rig.look.left_arm=""
				rig.render(clip,3 if clip=="Walk" else 0,h)
				var empty:=rig.pixels.get_data()
				rig.look[hand]="rocket";rig.render(clip,3 if clip=="Walk" else 0,h)
				check(rig.pixels.get_data()!=empty,"Held native rig pigment "+hand+" "+clip+" "+str(h))
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene;flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://rocket-audit-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	demo._enter_floor(0,"entry");await frames();var g=demo.stage;freeze(g);g.enemies.clear()
	var lane:=safe_lane(g);check(not lane.is_empty(),"Actual dungeon open lane")
	if lane.is_empty():quit(1);return
	g.player=lane[0];g.direction=lane[1]
	check(g.inventory.add_gear_copy("rocket",2) and g.inventory.gear_copy_count("rocket")==2,"Two independent physical weapons")
	equip(g,"right_arm")
	g.inventory.add_to_backpack("bomb",1);g.inventory.move_to("bomb","accessories",0)
	var aim:=InputEventKey.new();aim.physical_keycode=KEY_R;aim.pressed=true;g._input(aim)
	click(g,true);g._knight(1./60.,Vector2.ZERO,false);click(g,false)
	check(g.throwables.aiming and g.rockets.shots.is_empty() and g.inventory.gear_copy_count("rocket")==2 and g.inventory.material_count("bomb")==1,"Held throwable aim blocks a competing rocket attack and spends neither item")
	g.pause_game();aim.pressed=false;g._input(aim);g.paused=false
	g.inventory.move_to("bomb","backpack",g.inventory._first_free("backpack"))
	await capture(g,"rocket-held-right.png")
	click(g,true);g._knight(1./60.,Vector2.ZERO,false)
	check(g.inventory.body.right_arm=="" and g.inventory.gear_copy_count("rocket")==1 and g.rockets.shots.size()==1,"Actual attack consumes exactly one equipped copy and releases one shot")
	check(g.swing==0.,"No melee swing or trail queued")
	var start:Vector2=g.rockets.shots[0].position
	g.rockets.advance(.10)
	check(g.rockets.shots.size()==1 and absf(Vector2(g.rockets.shots[0].position-start).cross(lane[1]))<.001,"Straight 2D game travel")
	await capture(g,"rocket-flying.png")
	# Re-equipping while the primary input is still held cannot fire it.
	equip(g,"left_arm")
	g._knight(1./60.,Vector2.ZERO,false)
	check(g.rockets.shots.size()==1 and g.inventory.gear_copy_count("rocket")==1,"Held input never consumes spare")
	click(g,false)
	var shot_state:Array=g.rockets.snapshot()
	check(demo.checkpoint() and demo.run.floors[0].rockets==shot_state,"Shot and consumed gear coexist in run checkpoint")
	var disk:Dictionary=demo.store.load_slot(demo.run.slot)
	check(not disk.is_empty() and disk.floors[0].rockets==shot_state,"Actual saved file retains in-flight token")
	demo.run=disk;Store.restore_inventory(demo.inventory,disk.inventory)
	demo._enter_floor(0,"resume");g=demo.stage;freeze(g);g.enemies.clear()
	check(g.rockets.shots.size()==1 and g.rockets.shots[0].position.is_equal_approx(shot_state[0].position) and g.inventory.gear_copy_count("rocket")==1,"Resume restores flight without returning spent copy")
	var axis:Vector2=shot_state[0].direction;var point:Vector2=shot_state[0].position
	var farther=target(g,point+axis*55.);var nearer=target(g,point+axis*25.)
	g.rockets.advance(.2)
	check(g.rockets.shots.is_empty() and nearer.hp<10. and farther.hp==10.,"First enemy ends flight and alone receives game damage")
	g.rockets.advance(.3)
	check(farther.hp==10.,"Ended projectile cannot apply a second hit")
	check(not demo.store.load_slot(demo.run.slot).floors[0].has("rockets"),"Finished projectile is immediately absent from the committed floor")
	# A real blocker from the current floor must stop the next flight.
	g.enemies.clear();var barrier_lane:Array=[]
	for room:Vector2 in g.plan.rooms:
		var p:Vector2=g._resolve_player(room)
		for h in 8:
			var heading:=Vector2.from_angle(h*TAU/8.)
			if g._clear_path(p,p+heading*16.) and not g._clear_path(p,p+heading*60.):barrier_lane=[p,heading];break
		if not barrier_lane.is_empty():break
	check(not barrier_lane.is_empty(),"Actual floor blocker lane")
	if not barrier_lane.is_empty():
		g.player=barrier_lane[0];g.direction=barrier_lane[1]
		var blocked=target(g,g.player+g.direction*90.)
		await capture(g,"rocket-held-left.png")
		click(g,true);g._knight(1./60.,Vector2.ZERO,false);click(g,false)
		check(g.inventory.gear_copy_count("rocket")==0 and g.rockets.shots.size()==1,"Left hand fires last physical copy")
		g.rockets.advance(.35)
		check(g.rockets.shots.is_empty() and blocked.hp==10.,"Real obstacle ends shot before enemy beyond it")
	print("Rocket audit: ",checks," checks, ",failures," failures")
	quit(failures)
