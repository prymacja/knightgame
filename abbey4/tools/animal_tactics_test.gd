extends SceneTree
# Drive the actual game state machine, terrain resolver and persistent
# expedition ledger. The graphical branch captures finished native poses.
const Kind=preload("res://enemy_kind.gd")
const Tactical=preload("res://enemy_tactics.gd")
const Canid=preload("res://canid_tactics.gd")
const Bees=preload("res://bee_swarm.gd")
const DT:=1./60.
var game
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
func make_foe(id:String,at:Vector2):
	var d=game.Devil.new();d.pos=at;game._configure_enemy(d,id);d.cooldown=0.;game.enemies.append(d);return d
func frame(count:=1)->void:
	for tick in count:
		game.wolf_pack.prepare(game,DT)
		for d in game.enemies:game._devil(d,DT)
		game.invulnerable=maxf(0.,game.invulnerable-DT)
		game.clock+=DT
func center_point()->Vector2:
	for y in range(120,400,12):
		for x in range(340,1480,12):
			var c:=Vector2(x,y)
			var open:=true
			for h in 16:
				var p:=c+Vector2.from_angle(h*TAU/16.)*96.
				if not game._actor_position_clear(p,22.) or not game._clear_path(p,c,22.):open=false;break
			if open:return c
	return Vector2.INF
func check_shadow(d,clip:String)->void:
	var info:Dictionary=game.painting.enemy_shadow_pose(d)
	var model:Dictionary=game.SHADOW_VOXELS.get_meta("models")[Kind.family(d.creature)+"_actions"]
	game._bind_actor_shadows()
	var slots:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
	check(game.painting.creature_pose(d).clip==clip and int(info.frame)>=44 and slots[game.enemies.find(d)]==int(model.first)+int(info.frame)-44+1,"Actual "+clip+" native frame binds its appended silhouette caster")
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	game._process(0.);game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual visible "+name)
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	game=current_scene.active
	game.set_process(false);game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.settings.godmode=false
	game.settings.enemy_speed=1.;game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.
	game.settings.global_light=.6;game.settings.brightness=1.
	game.enemies.clear()
	game.guard=false
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.accessories.clear()
	# Ordinary equipped light and a tunic keep the completed native sprites
	# readable at real game scale, without changing damage protection.
	game.inventory.body.under="tunic"
	game.inventory.body.left_arm="torch"
	game.inventory.set_condition("torch",1.,false)
	var center:=center_point()
	check(center.is_finite(),"Find real open arena for native behavior test")
	if not center.is_finite():quit(1);return
	game.player=center;game.direction=Vector2.RIGHT;game.hp=100;game.invulnerable=0.
	var dog=make_foe("dog_blond",center+Vector2.RIGHT*64.)
	dog.tactic_seed=8
	game.velocity=Vector2.ZERO
	frame()
	check(dog.canid_pose=="Play" and game.painting.creature_pose(dog).clip=="Play" and dog.mode=="idle","A stable playful dog displays the wagging bow")
	check_shadow(dog,"Play")
	frame(16)
	await capture("animal-dog-play.png")
	game.enemies.clear()
	var wolf=make_foe("wolf",center+Vector2.RIGHT*78.)
	wolf.tactic_seed=7
	frame()
	check(wolf.mode=="idle" and wolf.canid_pose=="Bow" and game.painting.creature_pose(wolf).clip=="Bow","Fresh wolf displays cowering warning")
	check(game.hp==100,"Warning is not a fake attack")
	frame(24)
	check(wolf.mode=="idle" and wolf.canid_pose=="Bow","Warning reads visibly before pounce")
	check_shadow(wolf,"Bow")
	await capture("animal-warning.png")
	for i in 100:
		frame()
		if wolf.mode=="wind":break
	var leap:Dictionary=Kind.combat_profile(wolf)
	check(wolf.mode=="wind" and wolf.canid_leap and game.painting.creature_pose(wolf).clip=="Leap","First attack selects native jumping bite")
	var begin:Vector2=wolf.pos
	for i in 22:frame()
	check(wolf.pos.distance_to(begin)>5. and game._actor_position_clear(wolf.pos,wolf.radius),"Spring genuinely advances an actual swept actor")
	if wolf.mode=="wind":
		check_shadow(wolf,"Leap")
		await capture("animal-leap.png")
	for i in 30:
		if wolf.mode!="wind":break
		frame()
	check(wolf.mode=="recover" and game.hp<100,"Real leaping bite contacts once")
	var first_hp:float=game.hp
	frame(12);check(game.hp==first_hp,"Leap recovery cannot repeat contact")
	for i in 160:
		frame()
		if wolf.mode=="wind":break
	check(wolf.mode=="wind" and not wolf.canid_leap and game.painting.creature_pose(wolf).clip=="Strike","Grounded follow-up bite uses separate clip")
	var bite:=Kind.combat_profile(wolf)
	check(float(bite.wind)<float(leap.wind) and float(bite.recover)<float(leap.recover) and float(bite.cooldown)<float(leap.cooldown),"Ground bites are faster than the leaping bite at the same settings")
	# Low-health range and opportunity are not rerolled, including variants.
	game.enemies.clear()
	game.hp=100;game.invulnerable=0.

	var expected:Array=["wolf","wolf_white","dog","dog_blond","bear","boar","giant_rat","giant_rat_black","bat_swarm"]
	for id:String in expected:
		var d=make_foe(id,center+Vector2.RIGHT*70.)
		d.tactic_seed=3;d.hp=d.max_hp*.24
		var distance:float=d.pos.distance_to(center)
		if Kind.canid(id):
			frame()
			check(d.canid_pose=="Bow" and d.tactic=="flee","Wounded "+id+" cowers briefly before fleeing")
		for i in 50:frame()
		check(d.tactic=="flee" and d.pos.distance_to(center)>distance+4. and game._actor_position_clear(d.pos,d.radius),id+" wounded animal retreats via real clearance")
		check(game.hp==100,id+" retreat is not an attack")
		game.enemies.clear()
		d=make_foe(id,center+Vector2.RIGHT*40.)
		d.tactic_seed=10;d.hp=d.max_hp*.24
		frame()
		check(d.tactic=="enraged" and Tactical.attack_rate(d)>1. and Tactical.cooldown_rate(d)>1. and Tactical.recovery_rate(d)>1.,id+" rare stable rage accelerates combat")
		d.hp=d.max_hp # terminal rage persists even if restored by debug tools
		frame()
		check(d.tactic=="enraged",id+" does not revert from rage")
		game.enemies.clear();game.hp=100;game.invulnerable=0.
	# All cold-blooded enemies continue fighting even at the old 28%
	# threshold (also the old deterministic rage outcome). Legacy flee
	# and rage intents must no longer change their ordinary attack clocks.
	for id:String in ["giant_snake","king_cobra","two_legged_snake","winged_snake","giant_toad","basilisk","dragon","drake"]:
		for seed:int in [3,10]:
			var d=make_foe(id,center+Vector2.RIGHT*45.)
			d.tactic_seed=seed;d.hp=d.max_hp*.24
			d.tactic="flee" if seed==3 else "enraged"
			d.tactic_goal=d.pos+Vector2(50,0)
			frame()
			check(not Tactical.can_flee(d) and d.tactic=="" and not d.tactic_goal.is_finite() and Tactical.attack_rate(d)==1. and Tactical.cooldown_rate(d)==1. and Tactical.recovery_rate(d)==1. and d.mode in ["wind","lunge"],id+" wounded legacy tactic clears and genuine attack commits at normal rate")
			game.enemies.clear();game.hp=100;game.invulnerable=0.
	# A hive cloud has a separate finite lifecycle rather than the
	# wounded-animal retreat/rage roll. Low environmental HP does not
	# alter pursuit, and an obsolete saved tactic must not accelerate it.
	for seed:int in [3,10]:
		var bee=make_foe("bee_swarm",center+Vector2.RIGHT*70.)
		bee.tactic_seed=seed;bee.hp=bee.max_hp*.24
		var distance:float=bee.pos.distance_to(center)
		Tactical.update_wounded(bee,game)
		check(not Tactical.can_flee(bee) and bee.tactic=="","Bee cloud does not use either wounded survival roll")
		frame(24)
		check(bee.tactic=="" and bee.mode=="walk" and bee.pos.distance_to(center)<distance-4. and game._actor_position_clear(bee.pos,bee.radius),"Low-HP cloud still pursues through actual terrain")
		check(is_equal_approx(bee.bee_lifetime,Bees.LIFETIME-24.*DT),"Bee pursuit spends its independent lifetime budget")
		var before_hp:float=bee.hp
		game.apply_follower_hit(bee,center,Vector2.RIGHT,"sword",0)
		check(bee.hp==before_hp and bee.hit_stun==0.,"Follower sword still cannot physically wound the cloud")
		bee.tactic="flee" if seed==3 else "enraged"
		bee.tactic_goal=Vector2.INF
		bee.cooldown=.4
		frame()
		check(bee.tactic=="" and Tactical.attack_rate(bee)==1. and Tactical.cooldown_rate(bee)==1. and Tactical.recovery_rate(bee)==1. and is_equal_approx(bee.cooldown,.4-DT),"Obsolete survival tactic removed without changing actual sting timing")
		bee.bee_lifetime=.005
		var health_before:float=game.hp
		frame()
		check(Bees.dispersing(bee) and bee.hp>0. and is_equal_approx(bee.timer,Bees.FADE_SECONDS),"Lifetime expiry triggers the committed fade rather than animal retreat")
		frame(75)
		check(Bees.dispersing(bee) and Bees.opacity(bee)<.5 and game.hp==health_before,"Dying cloud fades while unable to sting")
		frame(72)
		check(bee.hp==0. and bee.mode=="dead" and game.hp==health_before,"Cloud disappears after finite fade without another attack")
		game.enemies.clear();game.hp=100;game.invulnerable=0.
	# A health threshold reached midway through a toad hop cannot snap
	# airborne anatomy to idle or make it reverse its flight in midair.
	var hopping=make_foe("giant_toad",center+Vector2.RIGHT*68.)
	hopping.mode="walk";hopping.stride=.50*TAU/1.5
	hopping.tactic_facing=Vector2.LEFT
	hopping.hp=hopping.max_hp*.24;hopping.tactic_seed=7
	var old_pos:Vector2=hopping.pos
	frame()
	check(hopping.tactic=="" and hopping.mode=="walk" and hopping.tactic_facing==Vector2.LEFT and hopping.pos.x<old_pos.x and Kind.hop_landing_pending(hopping.stride*1.5/TAU),"Wounded airborne toad completes its existing heading without panic")
	for i in 45:frame()
	check(hopping.pos.distance_to(center)<=old_pos.distance_to(center) and hopping.tactic=="" and hopping.mode in ["wind","recover"],"Wounded toad lands and attacks instead of turning away")
	game.enemies.clear()
	var wounded_hop=make_foe("giant_toad",center+Vector2.RIGHT*68.)
	wounded_hop.mode="walk";wounded_hop.stride=.50*TAU/1.5
	wounded_hop.tactic_facing=Vector2.LEFT;wounded_hop.tactic_seed=7
	wounded_hop.hp=wounded_hop.max_hp*.43
	var old_stride:float=wounded_hop.stride
	game.apply_follower_hit(wounded_hop,center,Vector2.RIGHT,"sword",0)
	frame()
	check(wounded_hop.hp>0. and wounded_hop.tactic=="" and wounded_hop.hit_stun>0. and wounded_hop.mode=="walk" and wounded_hop.stride>old_stride and wounded_hop.tactic_facing==Vector2.LEFT,"An actual hit-stunned toad crosses the wounded threshold without snapping its in-flight pose")
	game.enemies.clear()
	for id:String in ["winged_snake","two_legged_snake","small_demon","skeleton","bandit"]:
		var d=make_foe(id,center+Vector2.RIGHT*70.)
		d.hp=d.max_hp*.24;d.tactic_seed=10
		Tactical.update_wounded(d,game)
		check(d.tactic not in ["flee","enraged"],id+" mythical or human behavior is unchanged")
		game.enemies.clear()
	# Seeded stable rage chance for every natural species; variants are shared.
	var enrages:=0
	for seed in range(1,101):
		var d=game.Devil.new();d.creature="wolf";d.hp=.2;d.max_hp=1.;d.tactic_seed=seed
		Tactical.update_wounded(d,game)
		if d.tactic=="enraged":enrages+=1
	check(enrages==10,"Wounded initial rage is a single 10% stable roll")
	# A caught fleeing animal can become furious even before it hits a
	# wall. Drive the real follower sword contact while the pursuer is near.
	var chased=make_foe("bear",center+Vector2.RIGHT*62.)
	chased.tactic_seed=7;chased.hp=chased.max_hp*.27
	frame(8)
	var before_chase:float=chased.hp
	game.apply_follower_hit(chased,center,Vector2.RIGHT,"sword",0)
	frame()
	check(chased.hp<before_chase and chased.hp>0. and chased.tactic=="enraged","Actual repeat hit on a close fleeing animal triggers defensive rage")
	game.enemies.clear()
	# Artificially constrain real arena to force a corner. The same normal
	# physics/clearance probes remain in use; no synthetic mock actor.
	var original:Rect2=game.dungeon_bounds
	game.player=center
	game.dungeon_bounds=Rect2(center-Vector2(45,34),Vector2(90,68))
	var corner=make_foe("giant_rat",center+Vector2.RIGHT*30.)
	corner.hp=corner.max_hp*.2;corner.tactic_seed=1
	frame(180)
	check(corner.tactic=="enraged" and Tactical.attack_rate(corner)>1.,"Visible animal with depleted retreat space becomes terminally enraged")
	game.dungeon_bounds=original
	game.enemies.clear()
	# Head tracking for both directions uses the REAL body movement angle;
	# actor state is still a normal walk and the shadow uses the same clip.
	var stalk=make_foe("wolf_black",center+Vector2.RIGHT*75.)
	for side in [-1,1]:
		stalk.mode="walk";stalk.tactic_facing=Vector2(0,side)
		Canid.stalking(stalk,stalk.tactic_facing*60.,center,DT)
		var clip:String=game.painting.creature_pose(stalk).clip
		check(clip==("StalkRight" if side==1 else "StalkLeft") and game.painting.creature_pose(stalk).facing==stalk.tactic_facing,"Body heads perpendicular toward prey, preserving movement facing")
		check_shadow(stalk,clip)
	# Real group movement: both bow and stalking phases, then rear opening.
	game.enemies.clear();game.player=center;game.direction=Vector2.RIGHT;game.hp=100
	var rear=make_foe("wolf",center+Vector2.LEFT*78.)
	var front=make_foe("wolf_white",center+Vector2.RIGHT*78.)
	for d in game.enemies:d.tactic_seed=11
	var first_attacker=null
	var stalked:=false
	for i in 360:
		frame()
		for d in game.enemies:
			if d.canid_pose in ["StalkLeft","StalkRight"]:stalked=true
			if d.mode=="wind" and first_attacker==null:first_attacker=d
		if first_attacker!=null:break
	check(stalked and first_attacker!=null,"Pack stalks a moving ring before selecting an opening")
	check(first_attacker==rear,"Exposed rear is preferred over equally distant front")
	# Expedition snapshot roundtrip exercises the actual save state, even
	# for a mid-warning and a committed leaping clip.
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://animal-tactics-audit"
	demo.seed_text="42";demo._start_run();demo._enter_floor(0)
	await process_frame
	game=demo.stage;game.set_physics_process(false);game.set_process(false)
	game.spawn_random("wolf",true)
	game.spawn_random("giant_snake",true)
	var legacy_snakes:Array=game.enemies.filter(func(e):return e.creature=="giant_snake")
	check(legacy_snakes.size()==1,"Actual expedition debug spawn supplies a reptile for legacy save audit")
	if legacy_snakes.size()==1:
		legacy_snakes[0].tactic="flee";legacy_snakes[0].tactic_goal=legacy_snakes[0].pos+Vector2(90,0)
		legacy_snakes[0].hp=legacy_snakes[0].max_hp*.19
	game.spawn_random("bee_swarm",true)
	game.spawn_random("bee_swarm",true)
	var bees:Array=game.enemies.filter(func(e):return e.creature=="bee_swarm")
	check(bees.size()==2,"Real expedition creates two hive clouds for migration audit")
	if bees.size()==2:
		bees[0].tactic="flee";bees[0].hp=bees[0].max_hp*.2
		bees[0].bee_stings=2;bees[0].bee_lifetime=3.25
		bees[1].tactic="enraged";bees[1].hp=bees[1].max_hp*.2
		Bees.begin(bees[1],bees[1].pos+Vector2.LEFT)
		bees[1].timer=1.2
	var saved=game.enemies.filter(func(e):return e.creature=="wolf")
	check(not saved.is_empty(),"Real expedition creates a debug wolf")
	if not saved.is_empty():
		var d=saved[-1]
		d.canid_warn_left=.37;d.canid_warn_clip="Bow";d.canid_circle_time=1.2
		d.canid_leap_ready=false;d.canid_leap=true;d.mode="wind";d.timer=.22
		d.tactic="flee";d.tactic_seed=3;d.flee_failures=1;d.flee_last=d.pos;d.flee_last_hp=d.hp
		game.snapshot()
		demo._enter_floor(0)
		# Inspect immediately after synchronous recreation, before the next
		# physics tick intentionally decrements the active pursuit/fade budgets.
		game=demo.stage
		legacy_snakes=game.enemies.filter(func(e):return e.creature=="giant_snake")
		check(legacy_snakes.size()==1 and legacy_snakes[0].tactic=="" and not legacy_snakes[0].tactic_goal.is_finite() and is_equal_approx(legacy_snakes[0].hp,legacy_snakes[0].max_hp*.19),"Actual floor reconstruction sanitizes obsolete reptile panic before first physics frame and preserves HP")
		bees=game.enemies.filter(func(e):return e.creature=="bee_swarm")
		check(bees.size()==2 and bees.all(func(e):return e.tactic==""),"Saved obsolete bee retreat/rage intent sanitizes immediately on actual floor restore")
		var live:Array=bees.filter(func(e):return e.mode!=Bees.DISPERSE)
		var fading:Array=bees.filter(func(e):return e.mode==Bees.DISPERSE)
		check(live.size()==1 and live[0].bee_stings==2 and is_equal_approx(live[0].bee_lifetime,3.25),"Legacy active cloud keeps the exact independent sting/lifetime budget")
		check(fading.size()==1 and is_equal_approx(fading[0].timer,1.2) and fading[0].strike==Vector2.RIGHT and fading[0].hp>0.,"Legacy fading cloud retains committed heading, fade phase and live sentinel")
		await process_frame
		game=demo.stage;game.set_physics_process(false);game.set_process(false)
		saved=game.enemies.filter(func(e):return e.creature=="wolf")
		if not saved.is_empty():
			var d2=saved[-1]
			check(d2.tactic=="flee" and d2.flee_failures==1 and d2.flee_last.is_finite() and d2.canid_leap and not d2.canid_leap_ready and is_equal_approx(d2.canid_warn_left,.37) and is_equal_approx(d2.canid_circle_time,1.2),"Exact wound escape and committed canine state survives floor recreation")
		else:check(false,"Restore exact saved canine")

	print("Animal tactics audit: %d checks, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
