extends SceneTree
const Layout=preload("res://expedition/layout.gd")
const BossTwo=preload("res://expedition/boss_two_layout.gd")
const Bandits=preload("res://bandit_enemy.gd")
const Kind=preload("res://enemy_kind.gd")
const Blade=preload("res://blade.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func button_for(node:Node,words:String)->Button:
	if node is Button and node.text==words:return node
	for child in node.get_children():
		var found:=button_for(child,words)
		if found!=null:return found
	return null
func frames(n:=2)->void:
	for i in n:await process_frame
func capture(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.paused=false
	stage._process(0.)
	await frames(60);await RenderingServer.frame_post_draw
	var folder:=OS.get_temp_dir().path_join("knightgame-boss-two")
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder.path_join(name+".png"))==OK,"Actual checkpoint screenshot "+name)
func _initialize()->void:
	run.call_deferred()
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.paused=false
	stage.mouse_in_window=false
func run()->void:
	var plan:=Layout.generate(42,Layout.BOSS_TWO_FLOOR,false,false,false,false,false,true,false,false,false,false,false,false)
	check(Layout.BOSS_FLOOR==9 and Layout.BOSS_TWO_FLOOR==10 and Layout.FLOOR_COUNT==11 and plan.custom_floor=="Boss-2","Separate authored eleventh floor")
	check(plan==Layout.generate(-99,Layout.BOSS_TWO_FLOOR,true,false,true,true,true,true,true,true,true,true,true,false),"Boss-2 plan independent of seed and version flags")
	check(plan.enemies.size()==9 and plan.enemies[0].id==BossTwo.BOSS_ID and plan.enemies[0].sprite=="idol","One Idol, eight authored worshippers")
	check(plan.enemies.size()<=Layout.ENEMY_LIMIT and plan.walls.size()<=Layout.WALL_LIMIT and plan.fixtures.size()<8,"Existing actor, wall and fixture budgets")
	for gate:Dictionary in plan.gates:
		check(Layout.exterior_gate(plan,gate.sill,gate.normal),"Exterior stair face "+gate.kind)
	var occupied:Dictionary=plan.duplicate(true)
	for source:Dictionary in plan.enemies:
		occupied.rocks.append(Vector3(source.position.x,source.position.y,Kind.clearance(source.sprite)))
	check(Layout._prop_routes_ok(plan,Layout.route_grid(plan),Layout.route_grid(occupied)) and Layout._player_prop_routes_ok(plan,Layout.player_route_grid(plan)),"Actual routes remain clear with actor footprints and props")
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.tuning.codex_store.directory="user://boss2-test-"+str(Time.get_ticks_usec())
	button_for(flow.tuning.main_page,"Play").pressed.emit()
	await frames()
	if not is_instance_valid(flow.play_slots):quit(failures+1);return
	flow.play_slots.choices[0].pressed.emit()
	var deadline:=Time.get_ticks_msec()+60000
	while not is_instance_valid(flow.active) and Time.get_ticks_msec()<deadline:await process_frame
	var demo=flow.active
	if not is_instance_valid(demo):quit(failures+1);return
	demo.seed_text="42";demo._start_run();await frames()
	# Reproduce the actual persisted legacy recipe, not a debug visual
	# replacement of the newly authored encounter.
	demo._state(Layout.BOSS_TWO_FLOOR).erase("boss2_chieftain_v1")
	check(demo.checkpoint(),"Existing Idol floor record saved before Navigation")
	demo.pause_stage();demo._open_settings(true);await frames()
	var button:=button_for(flow.tuning.tabs.get_child(flow.tuning.teleport_tab),"Boss-2")
	check(is_instance_valid(button),"Boss-2 Navigation button")
	if button==null:quit(failures+1);return
	button.get_parent().get_parent().ensure_control_visible(button);await frames()
	button.pressed.emit();await frames()
	deadline=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	check(not demo.loading_floor and demo._in_floor(),"Actual Navigation loads Boss-2")
	if not demo._in_floor():quit(failures+1);return
	var stage=demo.stage;freeze(stage)
	var idol=stage.boss_actor()
	check(stage.is_boss_two() and not stage.is_boss_one() and stage.floor_title()=="Boss-2" and idol!=null and idol.pos==BossTwo.BOSS_POSITION,"Real stage and stable Idol instance")
	if idol==null:quit(failures+1);return
	check(not stage.boss_intro_active() and not demo.can_regenerate_floor() and stage.boss_bar.title=="Idol","Developer stage uses shared boss HUD without Basilisk cinematic or regeneration")
	check(stage.floor_state.lit_fixtures.size()==6 and stage.light.get_shader_parameter("fixture_count")==6 and stage.light.get_shader_parameter("boss_brazier_mask")==15,"Six real lit fixtures, four use existing triple boss output")
	var worshippers:Array=stage.enemies.filter(func(e):return e.bandit_data.get("idol_worship",false))
	check(worshippers.size()==8,"Eight actual worshippers")
	for d in worshippers:
		var pose:=Bandits.pose(d,stage.clock)
		var heading:=Vector2.from_angle(pose.heading*TAU/8.)
		check(pose.clip=="Prostration" and pose.frame==8 and heading.dot(d.pos.direction_to(idol.pos))>.92,"Prostrate facing the idol")
		var look:Dictionary=d.bandit_data.look
		check(look.garment=="habit" and look.habit_color=="white" and look.hood=="hood_up" and look.left_arm=="" and look.right_arm=="","White habit and empty hands")
		var art=Bandits.render(d,0.)
		check(art.pixels.get_used_rect().has_area() and art.last[0]=="Prostration","Actual native prostration raster")
	var before_hp:float=stage.hp
	stage.player=BossTwo.BOSS_POSITION+Vector2(0,66)
	for tick in 90:
		for d in stage.enemies:
			d.velocity=Vector2(120,-80)
			stage._devil(d,1./60.)
	check(idol.pos==BossTwo.BOSS_POSITION and idol.mode=="idle" and idol.velocity==Vector2.ZERO and idol.hp==idol.max_hp and stage.hp==before_hp,"Idol remains stationary even near player, with no pending attacks")
	check(worshippers.all(func(d):return d.mode=="idle" and d.velocity==Vector2.ZERO and d.pos in BossTwo.WORSHIPPERS),"Worshippers retain authored pose and sites")
	check(stage._resolve_player(idol.pos).distance_to(idol.pos)>=idol.radius+10.9,"Player cannot walk through the stationary stone body")
	check(not stage.ignite_enemy(idol) and not stage.poison_enemy(idol),"Stone placeholder has no flesh status effects")
	stage.player=Vector2(824,102);stage.direction=Vector2.UP
	stage.settings.distance=50.;stage.zoom_distance=-1.
	await capture(stage,"boss2-sanctum")
	stage.settings.distance=25.;stage.zoom_distance=-1.
	stage.player=Vector2(824,-44)
	await capture(stage,"boss2-close")
	# Take real authored masked contact through the standard melee receiver.
	stage.painting.mask_only=true;stage.painting._draw_creature(idol);stage.painting.mask_only=false
	var pose_record:Array=stage.painting.enemy_poses[idol]
	var contact:BitMap=stage.painting._mask(pose_record[1])
	check(contact.get_true_bit_count()>500 and pose_record[0].size==Vector2(112,152),"Actual native Idol image and contact footprint")
	stage._bind_actor_shadows()
	var index:int=stage.enemies.find(idol)
	var axis:PackedVector4Array=stage.light.get_shader_parameter("actor_shadow_axis")
	check(axis[index].w==128. and stage.light.get_shader_parameter("actor_shadow_count")==9,"Shared shadow slots include stone and all worshippers")
	# Real native weapon trace: search the near edge of the stone plinth
	# using the same samples as ordinary sword tests, never inject a hit.
	stage.inventory.body.right_arm="sword"
	stage.inventory.set_condition("sword",1.,false)
	var hit:=false
	for distance:float in [40.,46.,52.,58.,64.,70.]:
		if hit:break
		stage.player=idol.pos+Vector2(0,distance)
		stage.direction=Vector2.UP;stage.hold_direction=Vector2.UP
		for fraction:float in [.9,.85,.7,.58,.46,.32,.20,.12]:
			stage.painting.touched.clear();stage.painting.inner_touched.clear();stage.painting.sword_touched.clear()
			stage.painting.clear_head_contacts();stage.painting.sword_motion=null;stage.painting.traced_id=-1
			stage.swing_id+=1
			stage.swing_duration=Blade.attack_duration("sword",false)
			stage.swing=Blade.release_time("sword")*fraction
			stage.attack_pose_hold=true;stage.swing_alt=false;stage.cut=Blade.attack_cut("sword",false,0)
			stage.strike_condition_id=stage.swing_id;stage.strike_condition_weapon="sword";stage.strike_condition_factor=1.
			stage.painting.trace_headless()
			if stage.painting.touched.get(idol,-1)!=stage.swing_id:continue
			stage._sweep()
			hit=true
			break
	stage.swing=0.;stage.attack_pose_hold=false
	check(hit and idol.hp<idol.max_hp and idol.hp>0. and idol.pos==BossTwo.BOSS_POSITION and idol.velocity==Vector2.ZERO,"Confirmed native sword contact uses ordinary weapon damage without moving the Idol")
	var wounded:float=idol.hp
	stage.player=stage.plan.exit
	check(demo._nearby()[1]=="locked_exit" and not stage.exit_unlocked(),"Living Idol locks exit")
	demo._interact()
	check(not demo.run.finished and demo.run.depth==Layout.BOSS_TWO_FLOOR,"Locked gate cannot finish expedition")
	check(demo.checkpoint(),"Wounded boss checkpoint")
	var slot:int=demo.run.slot
	demo._resume_slot(slot);await frames()
	stage=demo.stage;freeze(stage);idol=stage.boss_actor()
	check(idol!=null and is_equal_approx(idol.hp,wounded) and idol.pos==BossTwo.BOSS_POSITION and not stage.exit_unlocked(),"Save/resume preserves partial health and fixed position")
	check(stage.enemies.filter(func(d):return d.bandit_data.get("idol_worship",false)).size()==8,"Save/resume preserves white prostrate roster")
	var gold:int=demo.inventory.gold
	idol.hp=0.;stage._finish_enemy_death(idol,Vector2.UP)
	check(stage.exit_unlocked() and stage.floor_state.corpses.is_empty() and demo.inventory.gold==gold,"Defeat unlocks exit without invented reward or flesh corpse")
	stage.player=stage.plan.exit
	demo._interact()
	check(demo.run.finished and demo.run.max_depth==11,"Terminal descent completes only after Idol defeated")
	demo._resume_slot(slot);await frames()
	stage=demo.stage;freeze(stage)
	check(stage.boss_actor()==null and stage.exit_unlocked() and demo.run.finished and stage.enemies.size()==8,"Defeat persists; no duplicated boss or peers on reload")
	stage.player=stage.plan.entry;demo._interact()
	check(demo.run.depth==Layout.BOSS_FLOOR and demo.stage.is_boss_one(),"Ascend returns to unchanged Boss-1")
	print("Boss-2 staging: %d checks, %d failures"%[checks,failures])
	quit(failures)
