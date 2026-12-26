extends SceneTree

const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Rig=preload("res://wardrobe.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var gear:=Gear.new()
	gear.gold=30
	check(is_equal_approx(gear.damage_multiplier(),1.),"Starting armor preserves base damage")
	gear.add_to_backpack("gambeson")
	gear.add_to_backpack("mail")
	check(gear.move("gambeson","padding") and gear.move("mail","mail_layer") and is_equal_approx(gear.damage_multiplier(),.61),"Independent padding, mail and plate protections add")
	gear.set_condition("chestplate",.02,false)
	gear.wear_armor(16.)
	check(gear.condition_of("chestplate")==0. and gear.condition_of("mail")==1. and gear.condition_of("gambeson")==1. and gear.condition_of("helmet")==1. and is_equal_approx(gear.damage_multiplier(),.91),"Only outer plate wears; exhausted plate stops protecting")
	gear.wear_armor(16.)
	check(is_equal_approx(gear.condition_of("mail"),.92) and gear.condition_of("gambeson")==1.,"Outer intact mail takes next hit")
	check(gear.repair("chestplate") and gear.condition_of("chestplate")==1. and gear.gold<30,"Armorer restores broken armor for gold")
	var full_shields:=true
	for item in ["shield","plain_shield","wooden_shield","plain_wooden_shield","round_wooden_shield","buckler"]:
		var multiplier:=1.55 if "wooden" in item else (1.2 if item=="buckler" else 1.)
		var divisor:=1. if item=="buckler" else 5.
		full_shields=full_shields and is_equal_approx(Gear.shield_wear_cost(item,false),.06*multiplier/divisor) and is_equal_approx(Gear.shield_wear_cost(item,true),.018*multiplier/divisor)
	check(full_shields,"All full-size metal/wood variants last five times longer; buckler keeps distinct wear")
	gear.wear_shield("shield",true)
	check(is_equal_approx(gear.condition_of("shield"),.9964),"Parry wears shield less")
	gear.set_condition("shield",.01,false)
	gear.wear_shield("shield",false)
	check(not gear.can_guard() and gear.condition_of("shield")==0. and gear.owns("shield"),"Broken shield does not block; remains repairable")
	gear.repair("shield")
	check(gear.can_guard(),"Repaired shield blocks")
	gear.add_to_backpack("torch")
	gear.add_to_backpack("torch")
	gear.add_to_backpack("torch")
	check(gear.torch_count()==3 and gear.move("torch","left_arm"),"Spare torches stack without ambiguous equipped IDs")
	gear.set_condition("torch",.1,false)
	gear.burn_lights(Gear.TORCH_SECONDS*.2)
	check(gear.body.left_arm=="torch" and gear.torch_count()==2 and is_equal_approx(gear.condition_of("torch"),.9),"Burned torch auto-replaced with remaining elapsed time")
	gear.move("torch","backpack")
	var stowed:=gear.condition_of("torch")
	gear.burn_lights(100.)
	check(gear.condition_of("torch")==stowed,"Backpack torch does not burn")
	gear.move("torch","left_arm")
	gear.burn_lights(Gear.TORCH_SECONDS*2.)
	check(gear.body.left_arm=="" and gear.torch_count()==0 and not gear.owns("torch"),"Last torch disappears when exhausted")
	gear.add_to_backpack("lantern")
	gear.move("lantern","left_arm")
	gear.burn_lights(Gear.LANTERN_SECONDS)
	check(gear.owns("lantern") and gear.body.left_arm=="lantern" and not gear.has_torch_equipped() and gear.condition_of("lantern")==0.,"Empty lantern stays equipped but extinguished")
	check(gear.refill_lantern() and gear.has_torch_equipped(),"Oil refill restores lantern")
	gear.add_to_backpack("spear")
	gear.add_to_backpack("mace")
	gear.set_condition("sword",.25,false)
	gear.set_condition("spear",.3,false)
	gear.set_condition("mace",.4,false)
	check(is_equal_approx(gear.weapon_multiplier("sword"),.625) and is_equal_approx(gear.weapon_multiplier("spear"),.65),"Sharpness scales edged damage")
	check(gear.sharpen_weapons() and gear.condition_of("sword")==1. and gear.condition_of("spear")==1. and is_equal_approx(gear.condition_of("mace"),.4),"Sharpen sword and carried spear, not mace")
	gear.set_condition("sword",.42,false)
	gear.add_to_backpack("torch")
	gear.add_to_backpack("torch")
	gear.set_condition("torch",.37,false)
	var saved:=Store.export_inventory(gear)
	var restored:=Gear.new()
	Store.restore_inventory(restored,saved)
	check(restored.body==gear.body and restored.backpack==gear.backpack and restored.torch_count()==2 and is_equal_approx(restored.condition_of("torch"),.37) and is_equal_approx(restored.condition_of("sword"),.42),"Condition and reserve round-trip with all slots")
	var legacy:=Gear.new()
	Store.restore_inventory(legacy,{"body":{"head":"helmet","chest":"chestplate","right_arm":"sword","left_arm":"shield"},"accessories":[],"backpack":["torch"],"gold":20})
	check(legacy.body.padding=="" and legacy.body.mail_layer=="" and legacy.condition_of("sword")==1. and legacy.torch_count()==1,"Legacy inventories migrate to full condition without changing loadout")

	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.settings.godmode=false
	game.player=Vector2(824,-850)
	game.phase=game.Phase.FIGHT
	game.direction=Vector2.RIGHT
	game.hold_direction=game.direction
	game.cut=0
	game.swing=.1824
	game.swing_duration=.495
	game.attack_pose_hold=true
	game.inventory.set_condition("sword",.5,false)
	game.painting.trace_headless()
	check(game.painting.knight.sword_tatter_percent==50,"Live sword tattering is inverse sharpness")
	var motion:PackedByteArray=game.painting.knight.sword_motion_regions(3,9).get_data()
	game.inventory.set_condition("sword",0.,false)
	game.painting.trace_headless()
	check(game.painting.knight.sword_tatter_percent==100 and game.painting.knight.sword_motion_regions(3,9).get_data()==motion,"Dullest sword frays to head without losing fresh movement")
	game.inventory.set_condition("sword",1.,false)
	game.painting.trace_headless()
	check(game.painting.knight.sword_tatter_percent==0,"Full sharpness restores default trail")
	game.inventory.set_condition("sword",.5,false)
	game.enemies.clear()
	game.swing_id+=1
	var d1=game.Devil.new()
	var d2=game.Devil.new()
	for d in [d1,d2]:
		d.hp=3.
		d.pos=game.player+Vector2(40,0)
		game.enemies.append(d)
		game.painting.touched[d]=game.swing_id
		game.painting.sword_touched[d]=Vector2i(game.swing_id,Rig.SwordZone.BODY)
	game._sweep()
	check(is_equal_approx(d1.hp,2.25) and is_equal_approx(d2.hp,2.25) and is_equal_approx(game.inventory.condition_of("sword"),.48),"Dull sword damages both targets at same per-swing factor; wear once")
	game._sweep()
	check(is_equal_approx(game.inventory.condition_of("sword"),.48),"Already hit targets do not wear weapon twice")
	game.swing_id+=1
	game.painting.touched.clear()
	game._sweep()
	check(is_equal_approx(game.inventory.condition_of("sword"),.48),"Miss does not dull weapon")
	game.inventory.body.right_arm="mace"
	game.inventory.set_condition("mace",.25,false)
	game.painting.trace_headless()
	check(game.painting.knight.sword_tatter_percent==75 and game.painting.knight.weathered_mace_sweep,"Mace trail follows structural wear")
	game.inventory.set_condition("mace",0.,false)
	check(not game.inventory.can_attack(),"Worn out mace cannot start new attacks")
	game.inventory.gold=10
	check(game.inventory.repair("mace") and game.inventory.can_attack(),"Armorer repairs worn mace without sharpening")
	game.inventory.body.right_arm="sword"
	game.inventory.body.left_arm="lantern"
	game.inventory.set_condition("lantern",0.,false)
	game.swing=0.
	game.attack_pose_hold=false
	game.painting.trace_headless()
	game.painting._bind_lamps(game.player)
	var hot:=false
	for y in range(game.painting.knight.relief.get_used_rect().position.y,game.painting.knight.relief.get_used_rect().end.y):
		for x in range(game.painting.knight.relief.get_used_rect().position.x,game.painting.knight.relief.get_used_rect().end.x):
			var material:Color=game.painting.knight.relief.get_pixel(x,y)
			if material.b>.99 and material.g<.08: hot=true
	check(game.light.get_shader_parameter("hand_lamp")==Vector4.ZERO and game.painting.knight.wicks.is_empty() and not hot,"Empty lantern emits neither scene light nor visible emissive wick")
	game.inventory.set_condition("lantern",1.,false)
	game.painting.trace_headless()
	game.painting._bind_lamps(game.player)
	check(game.light.get_shader_parameter("hand_lamp")!=Vector4.ZERO and not game.painting.knight.wicks.is_empty(),"Refilled lantern emits light and wick again")
	game.inventory.body.padding="gambeson"
	game.inventory.body.mail_layer="mail"
	game.inventory.body.left_arm="shield"
	game.inventory.set_condition("chestplate",.02,false)
	game.hp=100
	game.invulnerable=0.
	game.guard=false
	d1.pos=game.player-game.direction*34.
	game._receive(d1)
	check(game.hp==90 and game.inventory.condition_of("chestplate")==0. and game.inventory.condition_of("mail")==1.,"Actual unguarded hit uses all armor before outer wear")
	game.invulnerable=0.
	game.guard=true
	game.guard_age=.4
	game.inventory.set_condition("shield",.01,false)
	d1.pos=game.player+game.direction*34.
	var health:float=game.hp
	game._receive(d1)
	check(game.hp==health and game.inventory.condition_of("shield")==0. and not game.guard,"Actual blocking hit depletes shield and ends guard")
	game.inventory.body.left_arm="torch"
	game.inventory.torch_reserve=1
	game.inventory.set_condition("torch",.0001,false)
	game.attack_pose_hold=false
	game.swing=0.
	game.freeze=0.
	game._physics_process(.05)
	check(game.inventory.body.left_arm=="torch" and game.inventory.torch_reserve==0 and game.inventory.condition_of("torch")>.99,"Actual active physics burns and replaces a torch")

	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://durability-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.inventory.gold=100 # Exercise supply/condition integration independently of the current starter budget.
	check(demo.buy_supply("torch") and demo.buy_supply("torch") and demo.buy_supply("fuel") and demo.spawn_item("potion"),"Provisioner stocks spare torches and oil; Item Spawner grants removed potion stock")
	demo.inventory.add_to_backpack("lantern")
	demo.inventory.add_to_backpack("spear")
	demo.inventory.add_to_backpack("mace")
	demo.inventory.set_condition("sword",.25,false)
	demo.inventory.set_condition("spear",.25,false)
	demo.inventory.set_condition("mace",.25,false)
	demo.inventory.set_condition("lantern",0.,false)
	demo.inventory.set_condition("torch",.7,false)
	demo._enter_floor(1,"camp")
	await process_frame
	for foe in demo.stage.enemies: foe.hp=0.
	demo._update_floor_status()
	demo.pause_stage()
	demo._show_camp()
	check(demo.stage.is_calm() and demo.sharpen_at_camp() and demo.inventory.condition_of("sword")==1. and demo.inventory.condition_of("spear")==1. and demo.inventory.condition_of("mace")==.25,"Calm camp sharpens both edged weapons but not mace")
	flow.equipment.open(demo.inventory,false,demo.supplies(),{"refill":demo.refill_lantern,"potion":demo.drink_potion,"counts":demo.supplies})
	await process_frame
	var panel=flow.equipment
	check(panel.body_cells.has("padding") and panel.body_cells.has("mail_layer"),"Equipment exposes layered slots and oil action")
	var fuel_cell=_eq_cell(panel,"fuel")
	var lantern_cell=_eq_cell(panel,"lantern")
	if is_instance_valid(fuel_cell) and is_instance_valid(lantern_cell):
		_eq_drag(fuel_cell,lantern_cell)
	else: check(false,"Oil and lantern are visible cells")
	await process_frame
	await process_frame
	check(demo.run.fuel==0 and demo.inventory.condition_of("lantern")==1. and not demo.refill_lantern() and _eq_cell(panel,"fuel")==null,"Equipment refill consumes exactly one oil and refuses without oil")
	flow.tuning.values.godmode=false
	demo.stage.hp=40
	var potion_cell=_eq_cell(panel,"potion")
	if is_instance_valid(potion_cell): _eq_double_click(potion_cell)
	else: check(false,"Potion is visible for double click")
	await process_frame
	await process_frame
	check(demo.stage.hp==75 and demo.run.potion==0 and not demo.drink_potion() and _eq_cell(panel,"potion")==null,"Equipment potion consumes a stack unit and restores health")
	flow.equipment.hide()
	check(demo.checkpoint(),"Checkpoint saves new condition schema")
	var stored:Dictionary=demo.store.load_slot(demo.run.slot)
	var reloaded:=Gear.new()
	Store.restore_inventory(reloaded,stored.inventory)
	check(reloaded.condition_of("sword")==1. and reloaded.condition_of("mace")==.25 and reloaded.condition_of("torch")==.7 and reloaded.torch_count()==3 and stored.potion==0 and stored.fuel==0,"Real save/reload retains condition, spare torches and supply counts")
	print("Durability failures ",failures)
	quit(failures)
func _eq_cell(panel,id:String):
	for cell in panel.grid_cells+panel.body_cells.values():
		if cell.item_id==id and cell.is_visible_in_tree(): return cell
	return null

func _eq_point(control:Control)->Vector2:
	return control.get_global_transform_with_canvas()*(control.size*.5)

func _eq_mouse(at:Vector2,down:bool,double:=false)->void:
	var event:=InputEventMouseButton.new()
	event.position=at
	event.global_position=at
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	event.double_click=double
	root.push_input(event,true)

func _eq_drag(from:Control,to:Control)->void:
	var at:=_eq_point(from)
	_eq_mouse(at,true)
	var motion:=InputEventMouseMotion.new()
	motion.position=_eq_point(to)
	motion.global_position=motion.position
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	_eq_mouse(motion.position,false)

func _eq_double_click(cell:Control)->void:
	var at:=_eq_point(cell)
	_eq_mouse(at,true)
	_eq_mouse(at,false)
	_eq_mouse(at,true,true)
	_eq_mouse(at,false)
