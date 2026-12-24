extends SceneTree

var failures:=0
var game
func check(ok: bool,words: String) -> void:
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1

func settle() -> void:
	game.paused=false
	game._process(0.)
	game.painting.queue_redraw()
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw

func check_guard_movement() -> void:
	var gear=game.inventory
	var origin: Vector2=game.player
	var initial: Dictionary=gear.body.duplicate()
	for pair in [["shield",.46],["wooden_shield",.58],["buckler",.70],["",.80],["torch",.80]]:
		gear.body.left_arm=pair[0]
		game.player=origin
		game.velocity=Vector2.ZERO
		for i in 12: game._knight(1./60.,Vector2.RIGHT,true)
		game.hud._process(.2)
		var shield: bool=gear.can_guard()
		check(is_equal_approx(game.velocity.x,122.*game.settings.move_speed*pair[1]),"guard speed "+str(pair))
		check(game.guard==(shield or pair[0]=="torch") and game.hud.guard_alpha==1. and
			game.hud.weak_display==(pair[0] in ["","torch","buckler"]),"reticle and block eligibility "+str(pair))
		await settle()
		check(game.painting.knight.last[0]==("Guard" if shield else "Walk"),"guard walk "+str(pair))
		if not shield:
			game.velocity=Vector2.ZERO
			await settle()
			check(game.painting.knight.last[0]=="Idle","no cower at rest")
			game.dodge=.1
			await settle()
			check(game.painting.knight.last[0]=="Jump","no airborne cower")
			game.dodge=0.
	gear.body.assign(initial)
	game.player=origin
	game.velocity=Vector2.ZERO
	game._knight(1./60.,Vector2.ZERO,false)
	game.hud._process(.2)

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://studio-combat-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	game=demo.stage
	game.set_physics_process(false)
	game.set_process(false)
	game.enemies.clear()
	game.direction=Vector2.DOWN
	game.mouse_in_window=false
	game.settings.distance=10.
	game.zoom_distance=-1.
	game.settings.global_light=0.
	game.settings.light_placer=false
	game.settings.guy_randomizer=false
	game.settings.brightness=1.
	game.paused=false
	var rig=game.painting.knight
	var gear=game.inventory
	await check_guard_movement()
	var look: Dictionary=rig.DEFAULT.duplicate()
	look.merge({"head":"nasal","right_arm":"shield","left_arm":"sword"},true)
	check(demo.inventory.equip_studio(look) and gear.can_attack() and gear.can_guard(),"left sword with right shield")
	var key:=InputEventKey.new()
	key.pressed=true
	key.physical_keycode=KEY_L
	game._unhandled_input(key)
	check(game.placed_lights.is_empty(),"disabled placer")
	await settle()
	var dark: Image=game.lit.get_texture().get_image()
	game.settings.light_placer=true
	game._unhandled_input(key)
	await settle()
	var added: Image=game.lit.get_texture().get_image()
	var gain:=0.
	for y in range(310,410):
		for x in range(575,705):
			gain+=added.get_pixel(x,y).get_luminance()-dark.get_pixel(x,y).get_luminance()
	check(game.placed_lights.size()==1 and gain>1.,"placed light contributes to floor (%.2f)" % gain)
	game.placed_lights.clear()
	for item in ["torch","lantern"]:
		look.right_arm=item
		look.left_arm=""
		demo.inventory.equip_studio(look)
		await settle()
		var lamp: Vector4=game.light.get_shader_parameter("hand_lamp")
		var center:Vector2=(game.player-Vector2(0,game.jump_height())).snapped(Vector2(2,2))-Vector2(0,game.painting.BODY_LIGHT_HEIGHT)
		check(Vector2(lamp.x,lamp.y)==center and Vector2(lamp.z,lamp.w)==game.player,"%s light is centered on the body" % item)
		# The visible wick is no longer the lighting uniform. Sample the rig
		# pigment/material at the independently rendered hand instead.
		var foot:Vector2=(game.player-Vector2(0,game.jump_height())).snapped(Vector2(2,2))
		var point:Vector2=foot+rig.wicks[0]*2.
		var cell:=Vector2i((point+game.painting.position)*.5)
		var lit: Image=game.lit.get_texture().get_image()
		var val:=lit.get_pixelv(cell).get_luminance()
		var local:=Vector2i(rig.wicks[0]+Vector2(rig.ANCHOR))
		check(rig.relief.get_pixelv(local).b>.99 and val>.48,"%s wick has an emissive core (%.3f)" % [item,val])
		# With the physical illumination disabled, the visible flame remains
		# luminous (wall/candle lights do not determine the carried flame).
		game.settings.brightness=0.
		await settle()
		var dark_flame:Image=game.lit.get_texture().get_image()
		var dark_value:=dark_flame.get_pixelv(cell).get_luminance()
		check(dark_value>.48 and absf(val-dark_value)<.04,"%s remains independently luminous with scene light disabled (%.3f / %.3f)" % [item,val,dark_value])
		game.settings.brightness=1.
		await settle()
		root.get_texture().get_image().save_png(OS.get_environment("TEMP").path_join("knight-hand-"+item+".png"))
		if item=="torch":
			game.attack_queue=.15
			game._knight(1./60.,Vector2.ZERO,false)
			check(game.swing>0.,"torch-only attack")
			game.swing=0.
	game.settings.guy_randomizer=true
	key.physical_keycode=KEY_F5
	game._unhandled_input(key)
	check(gear.appearance!= {} and gear.appearance.cloth!=look.cloth and demo.store.load_slot(demo.run.slot).inventory.body==gear.body,"randomized loadout saved")
	check("spear" in gear.HANDS and "spear" in gear.SHOP_STOCK and "spear" not in gear.LOCKED and not gear.buy("greatsword"),"one-handed spear unlocked, two-handed weapon remains locked")
	quit(failures)
