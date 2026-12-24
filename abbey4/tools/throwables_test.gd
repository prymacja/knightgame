extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Binding=preload("res://input_bindings.gd")
const Flask=preload("res://throwables.gd")
const Burn=preload("res://burn_status.gd")
const Store=preload("res://expedition/run_store.gd")
const Camp=preload("res://expedition/camp_rules.gd")
const Rig=preload("res://wardrobe.gd")
const Followers=preload("res://expedition/follower_party.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _initialize()->void:
	call_deferred("run")
func press(code:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.pressed=true
	root.push_input(event)
	event.pressed=false;root.push_input(event)
func shot(g,path:String)->void:
	if DisplayServer.get_name()=="headless":return
	g._process(.01)
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(path))==OK,"Actual "+path)
func area_pixels(g,patch:Dictionary)->int:
	var count:=0
	var image:Image=g.throwables.images[patch.seed].alpha
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).a>.5:count+=1
	return count
func run()->void:
	var inv:=Gear.new()
	inv.add_to_backpack("water_bottle",2)
	inv.add_to_backpack("flame_flask",3)
	check(Gear.item_info("water_bottle").label=="Water Flask" and Gear.item_info("flame_flask").label=="Fire Flash","Exact item labels")
	check(Camp.recipes(inv,{"fuel":2}).is_empty(),"No craft without bandage")
	inv.add_to_backpack("bandage")
	check(Camp.recipes(inv,{"fuel":2})[0].label=="Fire Flash","Existing recipe uses new label")
	check(inv.move_to("water_bottle","accessories",10) and inv.move_to("flame_flask","accessories",1),"Throwable stack can be slotted in Accessories")
	inv.add_to_backpack("flame_flask",2)
	check(inv.material_count("flame_flask")==5 and not "flame_flask" in inv.backpack,"Extra units merge into equipped stack")
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(inv))
	check(restored.accessories==inv.accessories and restored.materials==inv.materials,"Stack counts and exact reading-order indices persist")
	check(Flask.throwing_hand({"right_arm":"sword","left_arm":"shield"})=="right_arm" and Flask.throwing_hand({"right_arm":"wooden_shield","left_arm":"spear"})=="left_arm" and Flask.throwing_hand({"right_arm":"mace","left_arm":""})=="left_arm" and Flask.throwing_hand({"right_arm":"","left_arm":"sword"})=="right_arm" and Flask.throwing_hand({"right_arm":"","left_arm":""})=="right_arm","All hand fallback rules")
	Binding.reset()
	check(Binding.hint("throw")=="R" and Binding.hint("restart")=="F5","Default R throws and old restart moves to F5")
	var old:=Binding.defaults();old.erase("throw");old.restart=[[KEY_R,0],[]]
	old.interact=[[KEY_G,0],[]]
	Binding.load_saved(old)
	check(Binding.hint("throw")=="R" and Binding.hint("restart")=="F5" and Binding.hint("interact")=="G","Old defaults safely migrate without losing custom controls")
	old.restart=[[KEY_H,0],[]]
	Binding.load_saved(old)
	check(Binding.hint("restart")=="H" and Binding.hint("throw")=="R","Custom nonconflicting restart remains")
	old.restart=[[KEY_R,0],[]];old.interact=[[KEY_F5,0],[]]
	Binding.load_saved(old)
	check(Binding.hint("restart")=="F6" and Binding.hint("throw")=="R" and Binding.hint("interact")=="F5","Existing custom F5 binding preserved by safe restart fallback")
	Binding.reset()
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_physics_process(false);g.set_process(false)
	g.phase=g.Phase.FIGHT;g.enemies.clear();g.hp=100;g.settings.godmode=false
	g.player=Vector2(820,340);g.direction=Vector2.RIGHT;g.mouse_in_window=false
	g.inventory=restored
	g.inventory.add_to_backpack("lantern")
	g.inventory.move_to("lantern","accessories",4)
	g.inventory.set_condition("lantern",1.,false)
	g.inventory.lantern_enabled=true
	g.throwables.game=g
	check(g.throwables.equipped()==["flame_flask","water_bottle"],"Equipped items use reading order, not creation order")
	press(KEY_R)
	check(g.throwables.active() and g.throwables.item=="flame_flask" and g.throwables.pose()=="ThrowRight","Actual R input initiates right hand fire throw")
	g.throwables.advance(.20)
	check(g.inventory.material_count("flame_flask")==5 and g.throwables.projectiles.is_empty(),"No inventory charge before release")
	await shot(g,"throwable-windup.png")
	g.throwables.advance(.10)
	check(g.inventory.material_count("flame_flask")==4 and g.throwables.projectiles.size()==1,"Exactly one item consumed on release")
	g.throwables.advance(.13)
	check(g.throwables.projectiles.size()==1 and g.throwables.projectiles[0].lift>40.,"Airborne parabola rises before descending")
	await shot(g,"throwable-flight.png")
	g.throwables.advance(.5)
	check(g.throwables.projectiles.is_empty() and g.throwables.zones.size()==1,"Projectile shatters at landing")
	var patch:Dictionary=g.throwables.zones[0]
	check(patch.id=="flame_flask" and g.throwables.contains(patch,patch.position),"Ground fire extends over actual patch")
	var d=g.Devil.new();g._configure_enemy(d,"penitent");d.pos=patch.position;g.enemies.append(d)
	g.player=patch.position+Vector2(-12,10)
	# Follower and caster and enemy all receive the existing status.
	var party:=Followers.new()
	var ally:=Followers.Actor.new();ally.record={"hp":100.};ally.pos=patch.position
	party.actors.append(ally);g.follower_party=party
	g.throwables.advance(.1)
	check(Burn.active(g) and Burn.active(d) and Burn.active(ally),"Caster, follower and enemy walking in flames all ignite")
	g.follower_party=null
	g._bind_dynamic_fire_lights()
	var sources:PackedVector4Array=g.light.get_shader_parameter("throwable_fire_lights")
	check(g.light.get_shader_parameter("throwable_fire_count")==1 and sources[0].w==48. and is_equal_approx(g.light.get_shader_parameter("campfire_power"),1.65),"Independent bonfire-power fire light, no displaced original lamps")
	check("kind==3 ? 360." in g.LANTERN.code and "mobile && kind==3" in g.LANTERN.code,"Bonfire radius and power use exact production shader path")
	g.player=patch.position+Vector2(-60,10);g.direction=Vector2.RIGHT
	await shot(g,"throwable-fire-ground.png")
	var original_walls:Array=g.walls
	var original_voids:Array=g.voids
	g.walls=[];g.voids=[]
	g.throwables.zones.clear();g.throwables.images.clear()
	var point:=Vector2(600.,200.)
	g.throwables._shatter("water_bottle",point)
	var full:=area_pixels(g,g.throwables.zones.back())
	g.throwables.zones.clear()
	g.walls=[Rect2(point+Vector2(1,-100),Vector2(30,200))]
	var contact:Vector2=g.throwables.first_wall(point-Vector2(80,0),point+Vector2(80,0))
	check(contact.distance_to(point+Vector2.RIGHT)<.001,"Swept projectile collides at exact wall face")
	g.throwables._shatter("water_bottle",contact-Vector2.RIGHT*.75)
	var half:=area_pixels(g,g.throwables.zones.back())
	check(float(half)/full>.45 and float(half)/full<.56 and not g.throwables.water_at(point+Vector2(20,0)),"Half circle stops at wall, with no puddle inside/behind wall")
	g.walls.append(Rect2(point+Vector2(-100,1),Vector2(100,30)))
	g.throwables.zones.clear()
	g.throwables._shatter("water_bottle",point)
	var quarter:=area_pixels(g,g.throwables.zones.back())
	print("Clipped native patch ratios: half=",float(half)/full," quarter=",float(quarter)/full)
	check(float(quarter)/full>.20 and float(quarter)/full<.32,"Corner produces quarter-circle ground patch")
	var snap:Dictionary=g.throwables.snapshot()
	g.throwables.restore(snap)
	check(area_pixels(g,g.throwables.zones.back())==quarter,"Persistent water zone restores precise clipped mask")
	g.walls=original_walls;g.voids=original_voids
	g.throwables.zones.clear();g.throwables.images.clear();g.enemies.clear();Burn.clear(g)
	g.player=Vector2(480,250);g.direction=Vector2.RIGHT
	# Real projectile hitting the arena wall, with the player on the
	# correct side. Use the horizontal bar south of the corridor.
	g.inventory.move_to("flame_flask","backpack",g.inventory._first_free("backpack"))
	g.inventory.body.left_arm=""
	g.throwables.timer=0.
	press(KEY_R)
	check(g.throwables.active() and g.throwables.hand=="left_arm" and g.throwables.item=="water_bottle","Empty left hand prioritized once fire stack stowed")
	g.throwables.advance(.30)
	g.throwables.advance(.5)
	check(g.inventory.material_count("water_bottle")==1 and g.throwables.zones.size()==1 and g.throwables.water_at(g.throwables.zones.back().position) and g.throwables.zones.back().position.x<548.,"Water flask shatters against real arena wall and creates a clipped puddle")
	await shot(g,"throwable-water-ground.png")
	var rig:=Rig.new()
	rig.throw_flask="flame_flask"
	var all:=true
	for direction in 8:
		for clip in Rig.THROW_CLIPS:
			var frames:Dictionary={}
			for f in 8:
				rig.render(clip,f,direction)
				var rect:=rig.pixels.get_used_rect()
				all=all and rect.has_area() and rig.relief.get_used_rect()==rect
				frames[hash(rig.pixels.get_data())]=true
			all=all and frames.size()>=4
	check(all,"Both arms, all eight headings, material-registered moving throw frames")
	# Controls remap and zero-stack cleanup
	Binding.set_slot("throw",0,[KEY_H,0])
	g.throwables.timer=0.;g.player=Vector2(820,340);g.direction=Vector2.RIGHT
	press(KEY_H);g.throwables.advance(.30)
	check(g.inventory.material_count("water_bottle")==0 and not "water_bottle" in g.inventory.accessories,"Remapped throw consumes last unit and frees accessory")
	g.throwables.advance(.5)
	Binding.reset()
	# Production expedition checkpoint persists a spent stack and in-flight
	# projectile together, then restores the landed zone on floor re-entry.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://throwable-regression-"+str(Time.get_ticks_usec())
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo._enter_floor(0)
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(demo._in_floor() and not demo.loading_floor,"Actual expedition floor reached")
	if demo._in_floor():
		var stage=demo.stage
		stage.set_physics_process(false);stage.set_process(false)
		stage.paused=false;stage.mouse_in_window=false;stage.direction=Vector2.RIGHT
		demo.inventory.add_to_backpack("water_bottle",2)
		demo.inventory.move_to("water_bottle","accessories",0)
		check(stage.throwables.begin(),"Real expedition throw begins")
		stage.throwables.advance(.27)
		var saved:Dictionary=demo.store.load_slot(demo.run.slot)
		var data:Dictionary=saved.floors.get(0,saved.floors.get("0",{}))
		check(int(saved.inventory.materials.water_bottle)==1 and data.throwables.projectiles.size()==1,"Released flask and spent unit atomically checkpointed")
		stage.throwables.advance(.60)
		check(demo.checkpoint() and stage.throwables.zones.size()==1,"Actual landed pool checkpointed in floor state")
		var saved_patch:Dictionary=stage.throwables.snapshot()
		demo._enter_floor(0,"resume")
		deadline=Time.get_ticks_msec()+40000
		while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
		check(demo._in_floor() and demo.stage.throwables.zones.size()==1 and demo.stage.throwables.zones[0].position==saved_patch.zones[0].position and demo.inventory.material_count("water_bottle")==1,"Real floor re-entry restores patch and consumed count")

	print("Throwable audit ",checks," checks, ",failures," failures")
	quit(failures)
