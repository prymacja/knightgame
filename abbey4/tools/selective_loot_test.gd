extends SceneTree
# Selective pickup through the production floor input and preview stack.
const Layout=preload("res://expedition/layout.gd")
const Gear=preload("res://equipment_data.gd")
const ID:="corpse_debug_foe_selective_test"
var checks:=0
var failures:=0
var demo
var stage
var original_point:=Vector2.ZERO

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func frames()->void:
	await process_frame
	await process_frame

func freeze()->void:
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.hud.set_process(false)
	stage.resume_game()

func refresh()->void:
	stage._process(.05)
	stage.hud._process(.20)

func point_for(item:String)->Vector2:
	for i in stage.hud.loot_preview_items.size():
		if stage.hud.loot_preview_items[i].id==item:
			var geometry:Dictionary=stage.hud._loot_preview_layout()
			if not geometry.is_empty(): return stage.hud.loot_preview_cell(geometry,i).get_center()
	return Vector2.INF

func mouse(at:Vector2,down:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=at
	event.global_position=at
	event.pressed=down
	root.push_input(event,true)

func click(item:String)->bool:
	var p:=point_for(item)
	if p==Vector2.INF: return false
	var swing:int=stage.swing_id
	var queue:float=stage.attack_queue
	mouse(p,true)
	mouse(p,false)
	check(stage.swing_id==swing and stage.attack_queue==queue and not stage.attack_held and not stage.released_after_tap,
		"Tooltip click and release must not latch an attack or special tap")
	return true

func marker(id:String)->Dictionary:
	for m:Dictionary in stage.loot_markers(Layout.BOUNDS):
		if m.id==id: return m
	return {}

func approach(body:Dictionary)->bool:
	for radius:float in [32.,44.,16.,0.]:
		for i in range(8):
			var p:Vector2=body.position+Vector2.from_angle(i*TAU/8.)*radius
			if stage._resolve_player(p).distance_to(p)>1.: continue
			stage.player=p
			if demo.interaction_prompt().get("loot_id","")==body.id:
				original_point=p
				refresh()
				return true
	return false

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or "--preview" not in OS.get_cmdline_user_args(): return
	stage.resume_game()
	for i in range(4):
		stage._process(.03)
		stage.hud._process(.03)
		await process_frame
		await RenderingServer.frame_post_draw
	var dir:=OS.get_environment("TEMP").path_join("knightgame-selective-fixed-row")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir.path_join(name+".png"))

func _initialize()->void:
	run_test.call_deferred()

func run_test()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.tuning.values.godmode=false
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory="user://selective-loot-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await frames()
	freeze()
	stage.enemies.clear()
	demo.inventory.move("torch","left_arm")
	demo.inventory.set_condition("sword",.81)
	# Known contents, inserted into the authoritative saved corpse ledger.
	# Choose a valid real room, not mock coordinates or a fake HUD.
	var body:Dictionary={"id":ID,"kind":"bandit","source_enemy":"debug_foe_selective_test","sprite":"penitent","heading":2,
		"position":Vector2.ZERO,"loot":{"ruby":1,"raw_meat":2,"gold":3,"sword":1,"potion":2,"spear":1},"condition":{"sword":.64,"spear":.28}}
	var found:=false
	for room:Vector2 in stage.plan.rooms:
		if found: break
		for offset:Vector2 in [Vector2(45,28),Vector2(-45,28),Vector2(45,-28),Vector2(-45,-28),Vector2.ZERO]:
			var p:=room+offset
			if stage._resolve_player(p).distance_to(p)>1.: continue
			body.position=p
			stage.floor_state.corpses[ID]=body
			if approach(body):
				found=true
				break
	check(found,"Find reachable corpse marker in real generated floor")
	if not found: quit(1);return
	stage.direction=stage.player.direction_to(body.position)
	check(marker(ID).get("rare",false) and stage.hud.loot_preview_items.size()==6,"Initial real preview has all six item stacks and rare marker")
	var original_layout:Dictionary=stage.hud._loot_preview_layout()
	var old_camera:Vector2=stage.camera
	var old_zoom:Vector2=stage.view_size
	stage.camera+=Vector2(800.,-500.)
	stage.view_size*=.55
	check(stage.hud._loot_preview_layout()==original_layout and original_layout.rect.position==Vector2(419,629) and original_layout.columns==6,"Six items remain in one bottom-centred row through arbitrary camera pan and zoom")
	stage.camera=old_camera
	stage.view_size=old_zoom
	await capture("before")
	var gold:int=demo.inventory.gold
	var cursor=root.get_node("GamePointer")
	cursor.set_process(false)
	var saved_gain:float=cursor.sensitivity
	cursor.set_sensitivity(2.)
	check(cursor._wants_relative(),"Active expedition floor permits captured gain")
	cursor._set_relative_mode(true,false)
	var ruby_at:=point_for("ruby")
	var motion:=InputEventMouseMotion.new()
	motion.position=root.get_visible_rect().get_center()
	motion.global_position=motion.position
	motion.relative=(ruby_at-cursor.pointer_position)*.5
	motion.screen_relative=root.get_screen_transform().basis_xform(motion.relative)
	root.push_input(motion,true)
	check(cursor.pointer_position.distance_to(ruby_at)<.01,"High gain aims at actual loot cell despite locked native center")
	mouse(motion.position,true)
	mouse(motion.position,false)
	check(demo.inventory.material_count("ruby")==1 and not stage.attack_held,"Captured native-center click grants only ruby and never attacks")
	cursor._set_relative_mode(false,false)
	cursor.set_sensitivity(saved_gain)
	check(demo.cache_rewards(body).size()==5 and not demo.cache_rewards(body).has("ruby") and not marker(ID).is_empty() and not marker(ID).rare,"Remaining marker persists, rare cue no longer advertises taken ruby")
	check(stage.hud.loot_preview_items.size()==5 and point_for("ruby")==Vector2.INF,"Same pile immediately reflows only remaining stacks")
	check(not demo.collect_preview_item(ID,"ruby"),"Already-taken item cannot be granted by stale call")
	check(click("raw_meat") and demo.inventory.material_count("raw_meat")==2,"Click grants complete displayed material stack")
	var sword_count:int=demo.inventory.gear_copy_count("sword")
	check(click("sword") and is_equal_approx(demo.inventory.condition_of("sword"),.81) and demo.inventory.gold==gold and demo.inventory.gear_copy_count("sword")==sword_count+1 and demo.inventory.gear_reserves.keys().any(func(id):return Gear.catalog_id(id)=="sword" and is_equal_approx(demo.inventory.condition_of(id),.64)),"Duplicate worn gear appears as a separate physical copy with its own wear, no automatic sale")
	var converted:int=demo.inventory.gold
	check(click("gold") and demo.inventory.gold==converted+3,"Gold slot gives exact gold stack")
	check(demo.run.potion==0 and not demo.inventory.owns("spear") and demo.cache_rewards(body)=={"potion":2,"spear":1},"All other item stacks remain untouched")
	await capture("partial")
	# The gap between real slots is not a button; ordinary combat here
	# still works, without claiming either nearby item.
	var geometry:Dictionary=stage.hud._loot_preview_layout()
	var slot:Rect2=stage.hud.loot_preview_cell(geometry,0)
	var gap:=Vector2(slot.end.x+1.,slot.get_center().y)
	mouse(gap,true)
	check(stage.attack_held and stage.attack_queue>0. and demo.run.potion==0,"Grid gap remains ordinary gameplay input")
	mouse(gap,false)
	stage.attack_queue=0.
	stage.tap_left=0.
	stage.released_after_tap=false
	# Clicking a still-visible fading preview cannot loot through a wall
	# or trigger an attack.
	var stale:=point_for("potion")
	var walls:Array=stage.walls.duplicate()
	var mid:Vector2=(stage.player+body.position)*.5
	stage.walls.append(Rect2(mid-Vector2(4,4),Vector2(8,8)))
	stage.hud.loot_prompt=demo.interaction_prompt()
	stage.hud._update_loot_preview(.03)
	check(not stage.hud.loot_preview_active and stage.hud.loot_preview_progress>0.,"Blocked path leaves only a fading old preview")
	mouse(stale,true)
	mouse(stale,false)
	check(demo.run.potion==0 and not stage.attack_held and stage.attack_queue<=0.,"Stale slot clicks neither loot through wall nor attack")
	stage.walls=walls
	refresh()
	check(demo.checkpoint(),"Partial drop checkpoints")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.floors[0].loot_taken[ID].size()==4 and not saved.floors[0].opened.has(ID),"Save retains exact four claimed stacks and marker state")
	demo._resume_slot(demo.run.slot)
	await frames()
	freeze()
	body=stage.floor_state.corpses[ID]
	check(approach(body) and demo.cache_rewards(body)=={"potion":2,"spear":1},"Reload restores exact remainder and reachable preview")
	check(demo.inventory.material_count("ruby")==1 and demo.inventory.material_count("raw_meat")==2,"Reload restores acquired stacks")
	check(click("potion") and demo.run.potion==2 and stage.hud.loot_preview_items.size()==1,"Click leaves single remaining gear slot")
	check(click("spear") and demo.inventory.owns("spear") and is_equal_approx(demo.inventory.condition_of("spear"),.28),"Last item grants exact saved condition")
	check(stage.floor_state.opened.has(ID) and marker(ID).is_empty() and not stage.floor_state.get("loot_taken",{}).has(ID),"Last click removes marker; final opened flag prevents repeats")
	check(not demo.open_cache(body) and not demo.collect_preview_item(ID,"spear"),"Finished pile cannot duplicate loot")
	stage.hud._update_loot_preview(.20)
	check(stage.hud.loot_preview_items.is_empty(),"Last tooltip fades out normally")
	await capture("empty")
	# Real unique single-stack drop is exhausted by one click.
	var single:=body.duplicate(true)
	single.id="corpse_debug_foe_single_test"
	single.loot={"food":3}
	stage.floor_state.corpses[single.id]=single
	check(approach(single),"Single-stack marker reachable")
	check(click("food") and demo.run.food==4 and marker(single.id).is_empty(),"One-stack click removes marker immediately")
	# Ctrl whole-pile path must consume only the remainder after a click.
	var mixed:=single.duplicate(true)
	mixed.id="corpse_debug_foe_mixed_test"
	mixed.loot={"gold":2,"fuel":3}
	stage.floor_state.corpses[mixed.id]=mixed
	stage.hud._clear_loot_preview()
	check(approach(mixed),"Mixed pile reachable")
	var before_gold:int=demo.inventory.gold
	check(click("gold") and demo.inventory.gold==before_gold+2,"Selective gold from mixed pile")
	var ctrl:=InputEventKey.new()
	ctrl.physical_keycode=KEY_CTRL
	ctrl.location=KEY_LOCATION_LEFT
	ctrl.pressed=true
	root.push_input(ctrl)
	ctrl.pressed=false
	root.push_input(ctrl)
	await frames()
	check(demo.run.fuel==3 and demo.inventory.gold==before_gold+2 and marker(mixed.id).is_empty(),"Physical Left Ctrl collects exactly remaining stack without repaying gold")
	# A broken original chest is both a plan container and a prop.
	# Select through its actual marker, then use Ctrl on the residual loot;
	# its seeded bonuses may not be rerolled or resurrect the chest.
	var chest:Dictionary={}
	for cache:Dictionary in stage.plan.containers:
		var candidate:Dictionary=stage.prop_for_id(cache.id)
		if not candidate.is_empty() and not candidate.get("locked",false) and demo.cache_rewards(candidate).size()>=2:
			chest=candidate
			break
	check(not chest.is_empty(),"Generated real chest has more than one reward stack")
	if not chest.is_empty():
		check(stage.break_prop(chest),"Real chest breaks and exposes its marker")
		stage.hud._clear_loot_preview()
		check(approach(chest),"Actual smashed chest marker reachable")
		var rewards:Dictionary=demo.cache_rewards(chest)
		var taken:String=rewards.keys()[0]
		rewards.erase(taken)
		check(click(taken) and demo.cache_rewards(chest)==rewards and not marker(chest.id).is_empty(),"Broken chest click retains exact seeded bonus remainder")
		var before:Dictionary=demo.cache_rewards(chest)
		ctrl.pressed=true
		root.push_input(ctrl)
		ctrl.pressed=false
		root.push_input(ctrl)
		await frames()
		check(not before.is_empty() and stage.floor_state.opened.has(chest.id) and marker(chest.id).is_empty() and not stage.prop_active(chest),"Whole Ctrl consumes only smashed chest remainder without restoring chest")
		check(not demo.open_cache(chest),"Smashed chest cannot pay a second time")
	print("Selective loot audit: ",checks," checks; failures ",failures)
	quit(failures)
