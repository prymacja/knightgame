extends "res://tools/spear_mace_test.gd"
# Exercise the exact pose-derived contact mask with both hands, real input,
# real enemies and an intact expedition prop. No external saves are touched.
const Layout=preload("res://expedition/layout.gd")

func orange(s:Dictionary)->bool:
	return s.gold and s.color.r>s.color.g and s.color.g>s.color.b*1.6

func reset_contact(scene)->void:
	scene.enemy_poses.clear()
	scene.touched.clear()
	scene.inner_touched.clear()
	scene.sword_touched.clear()
	scene.clear_head_contacts()
	scene.sword_motion_id=-1
	scene.sword_motion_frame=3
	scene.sword_motion=null

func run()->void:
	for weapon in ["halberd","battle_axe"]:
		var gear:=Gear.new()
		gear.gold=100
		check(weapon in Gear.WEAPON_HANDS and weapon in Gear.SHOP_STOCK and weapon in Gear.HANDS,weapon+" catalogue, shop, hand registry")
		check(gear.buy(weapon) and gear.move(weapon,"right_arm") and gear.can_attack() and gear.weapon_item()==weapon,weapon+" purchased and equipped")
		check(gear.move(weapon,"left_arm") and gear.weapon_item()==weapon,weapon+" equipped on either hand")
		gear.set_condition(weapon,.1,false)
		check(gear.weapon_multiplier(weapon)<1. and gear.can_sharpen(),weapon+" sharpness")
		gear.sharpen_weapons()
		check(is_equal_approx(gear.condition_of(weapon),1.),weapon+" sharpening")
	check(Gear.ITEMS.halberd.price>Gear.ITEMS.battle_axe.price and Gear.ITEMS.halberd.price>Gear.ITEMS.spear.price*3,"Halberd is expensive")
	check(Cut.attack_cost("halberd",false)>Cut.attack_cost("spear",true) and Cut.attack_cost("halberd",true)>Cut.attack_cost("spear",false),"Halberd both attacks cost extra stamina")
	var counts={"halberd":0,"battle_axe":0}
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	for i in 2000:
		var old:=Layout.revised_prop_loot("chest",2,rng,false,true,false)
		check(not old.has("halberd") and not old.has("battle_axe"),"Existing chest pool unchanged")
		var loot:=Layout.revised_prop_loot("chest",2,rng,false,true,true)
		for weapon in counts: counts[weapon]+=int(loot.has(weapon))
	check(counts.halberd>10 and counts.halberd<counts.battle_axe and counts.halberd<160,"Rare halberd and axe loot weights "+str(counts))
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.exploration=true
	game.mouse_in_window=false
	game.settings.attack_speed=1.
	game.settings.attack_linger_frames=6.
	game.settings.godmode=false
	game.settings.slash_push=1.
	game.settings.stab_push=1.
	var scene=game.painting
	var dot:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var tex:=ImageTexture.create_from_image(dot)
	var bits:=BitMap.new()
	bits.create_from_image_alpha(dot)
	scene.masks[tex]=bits
	for weapon in ["halberd","battle_axe"]:
		for alt in [false,true]:
			click_timing(game,weapon,alt,false)
			if alt:click_timing(game,weapon,true,true)
	for weapon in ["halberd","battle_axe","torch","mace"]:
		for alt in [false,true]:
			for left in [false,true]:
				var cut:=Cut.attack_cut(weapon,alt,0)
				held_trace(game,weapon,cut,alt,left)
				var rig:Rig=scene.knight
				var cells:Array[Vector2i]
				if cut==Cut.THRUST:
					cells=[mask_cell(rig,rig.strike_tip),mask_cell(rig,rig.strike_grip.lerp(rig.strike_tip,.55))]
				else:
					cells=head_pair(rig.tip_motion_regions(3,9))
				check(cells[0].x>=0 and cells[1].x>=0 and cells[0]!=cells[1],weapon+" registered native contact")
				reset_contact(scene)
				var first=contact_probe(game,scene,tex,cells[0],game.player+Vector2(65,0))
				var second=contact_probe(game,scene,tex,cells[1],game.player+Vector2(45,0))
				# Reverse the physical order on thrust so a list-order hit cannot
				# accidentally satisfy the first-contact rule.
				var lodges:bool=weapon=="halberd" and cut==Cut.THRUST
				game.enemies.assign([first,second] if lodges else [second,first])
				scene._trace_trail()
				check(scene.touched.has(first) and scene.touched.has(second),weapon+" both potential targets overlap native stroke")
				var expected_first=first
				if Cut.recoils(weapon) and game._head_hit_rank(second)<game._head_hit_rank(first):expected_first=second
				var contact:Vector2=scene.contact_points.get(expected_first,Vector2.INF)
				scene.sparks.clear()
				game._sweep()
				var damage:float=game.SWORD_BODY_DAMAGE
				match weapon:
					"halberd": damage=Cut.SPEAR_THRUST_DAMAGE if alt else game.SWORD_BODY_DAMAGE
					"battle_axe": damage=Cut.AXE_CHARGE_DAMAGE if alt else Cut.AXE_DAMAGE
					"torch": damage=game.STAB_MULTIPLIER if alt else 1.
					"mace": damage=Cut.MACE_CHARGE_DAMAGE if alt else Cut.MACE_DAMAGE
				var label:="%s alt %s left %s"%[weapon,alt,left]
				if Cut.recoils(weapon):
					var other=second if expected_first==first else first
					check(is_equal_approx(expected_first.hp,8.-damage) and other.hp==8. and game._mace_recoiling(),label+" first contact stops")
					var sparks:Array=scene.sparks.filter(func(s):return s.gold)
					check(sparks.size()==(7 if weapon=="torch" else 9) and sparks.all(func(s):return orange(s) and s.pos==contact),label+" sparks on real contact point and all orange")
					var phase_before:float=game.swing_phase()
					game._knight(1./60.,Vector2.ZERO,false)
					check(game.swing_phase()<phase_before and other.hp==8.,label+" recoil reverses")
				elif lodges:
					check(first.hp==8. and is_equal_approx(second.hp,8.-damage) and game._stab_lodged() and game._stab_contact_closed(),label+" lodges only at the nearest physical target, independent of list order")
					check(not game._mace_recoiling() and is_equal_approx(game.inventory.condition_of(weapon),.98),label+" one condition tick, no mace recoil")
					check(game.stab_pending_target==second and second.velocity.is_zero_approx() and is_equal_approx(game.stab_pending_velocity.length(),Cut.HALBERD_THRUST_PUSH),label+" original exact shove deferred until withdrawal")
					check(is_zero_approx(float(game.light.get_shader_parameter("trail_alpha"))),label+" invisible thrust contact, no visual ribbon")
					var held_phase:float=game.swing_phase()
					var pending_id:int=game.swing_id
					var held:=true
					for i in 10:
						game._knight(1./60.,Vector2.ZERO,false)
						game._sweep()
						held=held and game._stab_lodged() and is_equal_approx(game.swing_phase(),held_phase) and game.swing_id==pending_id and first.hp==8. and is_equal_approx(second.hp,8.-damage)
					check(held,label+" frozen extended pose never repeats or pierces another target")
					for i in 60:
						if not game._stab_lodged():break
						game._knight(1./60.,Vector2.ZERO,false)
					check(not game._stab_lodged() and game.swing_id==pending_id and is_equal_approx(second.velocity.length(),Cut.HALBERD_THRUST_PUSH) and game._stab_contact_closed(),label+" withdrawal applies original force without reopening contact")
				else:
					check(is_equal_approx(first.hp,8.-damage) and is_equal_approx(second.hp,8.-damage),label+" hits both targets at expected damage")
					check(not game._mace_recoiling() and is_equal_approx(game.inventory.condition_of(weapon),.98),label+" continues stroke and wears once")
				var hp_before:=[first.hp,second.hp]
				game._sweep()
				check(hp_before==[first.hp,second.hp],label+" exactly one damage per enemy")
	# Existing guard path, not merely the particle function.
	prep(game,"sword")
	game.player=Vector2(824,320)
	game.guard=true
	game.guard_age=0.
	game.barrier=game.guard_capacity()
	game.shield_lock=0.
	game.invulnerable=0.
	var attacker=game.Devil.new()
	attacker.pos=game.player+Vector2.RIGHT*45.
	scene.sparks.clear()
	game._receive(attacker)
	var block_sparks:Array=scene.sparks.filter(func(s):return s.gold)
	check(block_sparks.size()==19 and block_sparks.all(orange),"Successful shield block emits 19 orange sparks")
	await live_real_masks(game)
	await floor_stacks()
	print("Weapon expansion checks ",checks,"; failures ",failures)
	quit(failures)

func live_real_masks(game)->void:
	# Several actual enemy atlas silhouette positions in the real arena.
	for case in [["halberd",false],["halberd",true],["battle_axe",false],["torch",false]]:
		var weapon:String=case[0]
		var alt:bool=case[1]
		var cut:=Cut.attack_cut(weapon,alt,0)
		var lodges:bool=weapon=="halberd" and cut==Cut.THRUST
		var label:=weapon+" thrust" if lodges else weapon
		held_trace(game,weapon,cut,alt)
		# A real attack clears active guard: the preceding shield block probe
		# deliberately held guard, so avoid an impossible combined screenshot.
		game.guard=false
		game.shieldless_aim=false
		game.player=Vector2(806,328)
		game.direction=Vector2.RIGHT
		game.hold_direction=game.direction
		var scene=game.painting
		var candidates:Array=[]
		var found:Array=[]
		for radius:float in [40.,50.,60.,70.,80.,90.,110.]:
			for side in range(-4,5):
				var d=game.Devil.new()
				d.hp=8.
				d.max_hp=8.
				d.radius=13.
				d.pos=game.player+Vector2.from_angle(side*PI/12.)*radius
				if not game._clear_path(game.player,d.pos):continue
				game.enemies.assign([d])
				reset_contact(scene)
				scene.trace_headless()
				if scene.touched.has(d):
					if found.is_empty() or (absf(Vector2(found[0].pos).distance_to(game.player)-d.pos.distance_to(game.player))>18. if lodges else Vector2(found[0].pos).distance_to(d.pos)>18.):
						found.append(d)
						if found.size()==2: break
			if found.size()==2:break
		check(found.size()==2,label+" two actual enemy atlas mask overlaps")
		if found.size()!=2:continue
		if lodges:
			found.sort_custom(func(a,b):return Vector2(a.pos).distance_squared_to(game.player)>Vector2(b.pos).distance_squared_to(game.player))
		game.enemies.assign(found)
		reset_contact(scene)
		scene.trace_headless()
		check(scene.touched.has(found[0]) and scene.touched.has(found[1]),label+" simultaneous real atlas intersections")
		game._sweep()
		check(int(found[0].hp<8.)+int(found[1].hp<8.)==(1 if weapon=="torch" or lodges else 2),label+" correct real-mask pass-through count")
		if lodges:
			check(found[0].hp==8. and is_equal_approx(found[1].hp,8.-Cut.SPEAR_THRUST_DAMAGE) and game._stab_lodged(),label+" held blade lodges into nearest genuine atlas target only")
		if DisplayServer.get_name()!="headless":
			# Flush the two-stage viewport; one frame may still contain the
			# previous pose's light sheet. Advance the actual spark simulation
			# just far enough for the native streaks to separate.
			game.crt=false
			game.settings.global_light=.32
			scene.advance(.04)
			for i in 10:
				game._process(0.)
				await process_frame
				await RenderingServer.frame_post_draw
			check(scene.knight.primary==weapon,weapon+" actual rendered pose matches current item")
			if weapon=="torch":check(is_zero_approx(float(game.light.get_shader_parameter("trail_alpha"))),"Torch recoil never binds a stale white metal ribbon")
			if lodges:check(is_zero_approx(float(game.light.get_shader_parameter("trail_alpha"))) and game._stab_lodged(),label+" actual rendered held pose has no ribbon")
			var path:=OS.get_temp_dir().path_join("weapon-expansion-"+weapon+("-thrust" if lodges else "")+".png")
			root.get_texture().get_image().save_png(path)
			print("Actual gameplay capture ",path)

func floor_stacks()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://weapon-expansion-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	demo._state(0).progression=false
	demo._state(0).nine_floor_v1=false
	demo._state(0).irregular_v1=false
	demo._state(0).rare_chests_v2=false
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.enemies.clear()
	for case in [["halberd",false,"crate_stack_large"],["halberd",true,"barrel_stack"],["battle_axe",false,"crate_stack_four"],["battle_axe",true,"crate_stack_medium"],["torch",false,"crate_stack_small"]]:
		var weapon:String=case[0]
		var alt:bool=case[1]
		var target:Dictionary={}
		for prop:Dictionary in stage.plan.props:
			if prop.kind==case[2]:
				target=prop
				break
		check(not target.is_empty(),weapon+" real fixture exists")
		if target.is_empty():continue
		stage.floor_state.broken.erase(target.id)
		stage.floor_state.prop_hits.erase(target.id)
		stage.refresh_prop_collision()
		prep(stage,weapon)
		stage.cut=Cut.attack_cut(weapon,alt,0)
		stage.swing_alt=alt
		stage.swing_duration=Cut.attack_duration(weapon,alt)
		stage.swing=Cut.release_time(weapon)*.64
		stage.attack_pose_hold=true
		var scene=stage.painting
		var available:=false
		for heading in 8:
			var dir:=Vector2.from_angle(heading*PI/4.)
			for distance in [28.,38.,48.,58.,68.,78.,90.,110.,130.]:
				var desired:Vector2=(target.position-dir*distance).snapped(Vector2(2,2))
				if stage._resolve_player(desired).distance_to(desired)>1.:continue
				stage.player=desired
				stage.direction=dir
				stage.hold_direction=dir
				if not stage.prop_reachable(target): continue
				stage.swing_id+=1
				stage.strike_condition_id=stage.swing_id
				stage.strike_condition_weapon=weapon
				stage.strike_condition_factor=1.
				reset_contact(scene)
				scene.trace_headless()
				if scene.overlaps_prop(stage.prop_visual(target)):
					available=true
					break
			if available:break
		check(available,weapon+" actual native contact on "+str(target.kind))
		if not available:continue
		var hp:int=stage.prop_remaining_hits(target)
		check(hp>1,"Stack intact before strike")
		scene.sparks.clear()
		stage._sweep()
		if weapon=="torch":
			check(stage.prop_remaining_hits(target)==hp-1 and scene.sparks.any(orange),"Torch damages stack normally and sparks at contact")
		else:
			check(not stage.prop_active(target) and stage.prop_remaining_hits(target)==0 and demo.store.load_slot(demo.run.slot).floors[0].broken.has(target.id),weapon+" single contact destroys entire stack and persists")
