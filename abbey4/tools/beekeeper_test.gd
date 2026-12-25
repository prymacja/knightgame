extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Store=preload("res://expedition/run_store.gd")
const Icons=preload("res://item_icons.gd")
const Hat="beekeeper_hat"
var failures:=0
var checks:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func frames()->void:
	await process_frame
	await process_frame
func settle(game)->void:
	game._process(0.)
	await frames()
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func run()->void:
	var g:=Gear.new()
	g.gold=100
	for id in ["hood_up","coif","cap","mitre",Hat]:
		if not g.owns(id):check(g.buy(id),"Buy "+id)
	check(Hat in Gear.registered_ids() and Hat in Gear.spawn_ids() and Hat in Gear.SHOP_STOCK,"Normal catalog/shop")
	check(g.move("hood_up","head") and g.move("coif","head") and g.move(Hat,"head"),"Hat replaces helmet and coif")
	check(g.body.head==Hat and g.body.hood=="hood_up" and g.location("coif")=="backpack","Only cowl preserved")
	check(not g.can_move("coif","head") and not g.can_move("cap","head"),"Other head gear cannot stack")
	check(g.toggle_cowl("hood_up",false) and g.body.hood=="hood_down","Lowered cowl also compatible")
	check(g.legal_loadout() and not g.column_can_expand("head"),"Legal resulting outfit has exactly two head rows")
	check(g.add_gear_copy(Hat,1,.75),"Second physical hat")
	var spare:String=g.gear_reserves.keys()[0]
	check(g.move_to(spare,"head") and g.body.head==Hat and g.body.hood=="hood_down" and g.gear_copy_count(Hat)==2,"Reserve alias swaps with worn hat without disturbing cowl")
	check(g.save_loadout(0) and g.can_apply_loadout(0),"Quick loadout accepts hat and cowl")
	var g2:=Gear.new()
	Store.restore_inventory(g2,Store.export_inventory(g))
	check(g2.body.head==Hat and g2.body.hood=="hood_down","Save round trip")
	Store.restore_inventory(g2,{"body":{"head":Hat,"coif_layer":"coif","hood":"cap"}})
	check(g2.body.head==Hat and g2.body.coif_layer=="" and g2.body.hood=="" and g2.location("coif")=="backpack" and g2.location("cap")=="backpack","Legacy malformed outfit protects ownership")
	check(g.move("mitre","head") and g.body.hood=="" and g.location(Hat)=="backpack","Mitre replaces hat and cowl")
	check(g.move(Hat,"head") and g.body.hood=="" and g.column_can_expand("head"),"Hat alone can add cowl")
	var icon:=Icons.new().icon(Hat)
	check(icon!=null and icon.get_size()==Vector2(32,32) and Rect2i(1,1,30,30).encloses(icon.get_image().get_used_rect()),"Native icon, transparent perimeter")
	# A flush raised face screen should never resemble a second long
	# cylinder protruding through the side of the cowl.
	var wicker=preload("res://beekeeper_art.gd")
	for small:bool in [false,true]:
		var front_width:=0
		for heading:int in [2,1,3,0,4,5,6,7]:
			var pigment:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
			var material:=pigment.duplicate()
			wicker.paint(pigment,material,Vector2i(16,16),Vector2.ZERO,Vector2.from_angle(heading*TAU/8.),true,small)
			var bounds:=pigment.get_used_rect()
			if heading==2:
				front_width=bounds.size.x
				check(front_width>=7 and bounds.size.y>=7,"Broad upright south-facing wicker screen %s"%small)
			elif heading in [1,3]:
				check(bounds.size.x>=4 and bounds.size.x<front_width,"Diagonal screen genuinely foreshortens %s/%d"%[small,heading])
			elif heading in [0,4]:
				check(bounds.size.x==2 and bounds.size.y>=7 and bounds.position.x>=11 and bounds.end.x<=22,"Profile screen is a thin flush rim %s/%d"%[small,heading])
			else:check(not bounds.has_area(),"Rear cowl conceals wicker screen %s/%d"%[small,heading])
			check(bounds==material.get_used_rect(),"Registered screen material %s/%d"%[small,heading])
	var rig:=Rig.new()
	g.body.under="tunic"
	g.body.right_arm=""
	g.body.left_arm=""
	var mosaic:=Image.create_empty(8*36,3*44,false,Image.FORMAT_RGBA8)
	mosaic.fill(Color("282923"))
	for row in range(3):
		g.body.hood=["","hood_up","hood_down"][row]
		rig.equip(g.body)
		for heading in range(8):
			for clip in ["Idle","Walk","Guard","Across","Pray","Sit"]:
				rig.render(clip,0,heading)
				var bounds:=rig.pixels.get_used_rect()
				var matched:=true
				for y in range(bounds.position.y,bounds.end.y):
					for x in range(bounds.position.x,bounds.end.x):
						if (rig.pixels.get_pixel(x,y).a>0.)!=(rig.relief.get_pixel(x,y).a>0.):matched=false
				check(matched and bounds.has_area(),"Aligned "+str(row)+" "+str(heading)+" "+clip)
			rig.render("Idle",0,heading)
			mosaic.blit_rect_mask(rig.pixels,rig.pixels,Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(18,40),Vector2i(36,44)),Vector2i(heading*36,row*44))
	var out:=OS.get_temp_dir().path_join("kg-beekeeper-proof")
	DirAccess.make_dir_recursive_absolute(out)
	mosaic.resize(mosaic.get_width()*4,mosaic.get_height()*4,Image.INTERPOLATE_NEAREST)
	mosaic.save_png(out+"/native-turnaround.png")
	var studio:=preload("res://sprite_studio.gd").new()
	root.add_child(studio)
	await frames()
	var sel=studio.layer_selectors["male_head"]
	sel.select_layer("hood","hood_up")
	sel.select_layer("coif_layer","coif")
	sel.select_layer("head",Hat)
	check(studio.model.look.head==Hat and studio.model.look.hood=="hood_up" and studio.model.look.coif_layer=="","Actual Studio choices with cowl")
	sel.select_layer("hood","cap")
	check(studio.model.look.hood=="cap" and studio.model.look.head=="","Studio incompatible choice clears hat")
	studio.queue_free()
	await frames()
	change_scene_to_file("res://abbey.tscn")
	await frames()
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.enemies.clear()
	game.phase=game.Phase.FIGHT
	game.settings.godmode=false
	game.settings.enemy_speed=1.
	game.inventory.body.head=Hat
	game.inventory.body.hood="hood_up"
	game.inventory.body.coif_layer=""
	game.player=Vector2(842,328)
	game.guard=false
	var d=game.Devil.new()
	game._configure_enemy(d,"bee_swarm")
	d.pos=game.player+Vector2(6,0)
	d.cooldown=0.
	var old_hp:float=game.hp
	game._devil(d,1./60.)
	check(game.hp==old_hp and game.invulnerable==0. and d.cooldown==0.,"Actual unguarded bee contact immune before impact")
	game.inventory.body.left_arm="shield"
	game.inventory.set_condition("shield",1.,false)
	game.direction=Vector2.RIGHT
	game.guard=true
	game.guard_age=1.
	game.barrier=100.
	var shield_range:float=game._contact_distance(Vector2.RIGHT,d.radius)
	d.pos=game.player+Vector2(maxf(6.,shield_range-1.),0.)
	d.cooldown=0.
	check(shield_range>0.,"Real guard contact path active")
	game._devil(d,1./60.)
	check(game.barrier==100. and game.inventory.condition_of("shield")==1. and game.guard and d.cooldown==0.,"Immune bee guard contact costs no barrier, wear or recovery")
	game.guard=false
	game._receive(d)
	game._apply_hit_damage(4.,Vector2.RIGHT,d)
	check(game.hp==old_hp and game.invulnerable==0.,"Direct attack paths immune")
	game.inventory.body.head=""
	game.inventory.add_to_backpack(Hat)
	d.pos=game.player+Vector2(6,0)
	d.cooldown=0.
	game._devil(d,1./60.)
	check(game.hp<old_hp and game.invulnerable>0.,"Hat in backpack offers no protection")
	game.inventory.move(Hat,"head")
	game.invulnerable=0.
	game._configure_enemy(d,"bat_swarm")
	d.cooldown=0.
	old_hp=game.hp
	game._devil(d,1./60.)
	check(game.hp<old_hp,"Bats still cause damage")
	var party:=preload("res://expedition/follower_party.gd").new()
	party.configure(game,[{"hp":100.,"combat":true,"look":{"head":Hat,"right_arm":"sword"}}],game.player)
	var ally=party.actors[0]
	game._configure_enemy(d,"bee_swarm")
	d.pos=game.player
	ally.pos=game.player+Vector2(6,0)
	party.receive(d,ally)
	check(ally.hp==100. and ally.invulnerable==0. and ally.hit_stun==0.,"Follower wearing hat fully immune")
	ally.rig.look.head=""
	party.receive(d,ally)
	check(ally.hp<100. and ally.invulnerable>0.,"Unequipped follower receives normal bee attack")
	if DisplayServer.get_name()!="headless":
		game.enemies.clear()
		game.inventory.body.head=Hat
		game.inventory.body.under="tunic"
		game.inventory.body.chest=""
		game.inventory.body.left_arm=""
		game.inventory.body.right_arm=""
		game.player=Vector2(812,300)
		game.settings.global_light=.45
		game.settings.distance=16.
		game.zoom_distance=-1.
		game._set_distance(1.)
		game.settings.brightness=1.
		game.mouse_in_window=false
		game.hp=100
		game.injury=0.
		var size:=Vector2i(52,58)
		var rendered:=Image.create_empty(size.x*8,size.y*3,false,Image.FORMAT_RGBA8)
		for row in range(3):
			game.inventory.body.hood=["","hood_up","hood_down"][row]
			for heading in range(8):
				game.direction=Vector2.from_angle(heading*TAU/8.)
				await settle(game)
				var foot:=Vector2i(((game.player+game.painting.position)*.5).round())
				var rect:=Rect2i(foot-Vector2i(26,45),size)
				var lit:Image=game.lit.get_texture().get_image()
				if Rect2i(Vector2i.ZERO,lit.get_size()).encloses(rect):rendered.blit_rect(lit,rect,Vector2i(heading*size.x,row*size.y))
				if heading==2 and row==1:root.get_texture().get_image().save_png(out+"/game-raised-front.png")
		rendered.resize(rendered.get_width()*3,rendered.get_height()*3,Image.INTERPOLATE_NEAREST)
		rendered.save_png(out+"/game-turnaround.png")
		var panel:=preload("res://equipment.gd").new()
		root.add_child(panel)
		panel.open(game.inventory,false,{"food":2,"fuel":1,"potion":1})
		await frames()
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"/equipment.png")
		var cell=panel.body_cells["head"]
		var at:Vector2=cell.get_global_transform_with_canvas()*(cell.size*.5)
		var motion:=InputEventMouseMotion.new()
		motion.position=at
		motion.global_position=at
		root.push_input(motion,true)
		for down in [true,false]:
			var event:=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_RIGHT
			event.position=at
			event.global_position=at
			event.pressed=down
			root.push_input(event,true)
		await frames()
		check(game.inventory.body.head=="" and game.inventory.location(Hat)=="backpack","Actual right-click stows hat")
		panel.queue_free()
	print("Beekeeper audit: ",checks," checks, ",failures," failures")
	quit(failures)
