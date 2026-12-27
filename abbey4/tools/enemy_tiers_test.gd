extends SceneTree

const Layout=preload("res://expedition/layout.gd")
const Kind=preload("res://enemy_kind.gd")
const Bandits=preload("res://bandit_enemy.gd")
const Rig=preload("res://wardrobe.gd")
const Contact=preload("res://expedition/follower_contact_rig.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false)
func verify_rosters()->void:
	var valid:=true
	var middle_dragons:=0
	var deep_drakes:=0
	var canine:=0
	var upper_count:=0
	for seed_value in range(512):
		for depth in 9:
			var roster:=Layout.tier_roster(seed_value,depth)
			valid=valid and roster.size()==depth+3 and roster==Layout.tier_roster(seed_value,depth)
			if depth<3:
				valid=valid and roster.all(func(sprite):return sprite=="bandit")
				for serial in roster.size():
					canine+=int(Layout.tier_cynocephalus(seed_value,depth,serial));upper_count+=1
			elif depth<6:
				valid=valid and roster.all(func(sprite):return sprite in ["small_demon","skeleton","dragon"]) and roster.count("small_demon")>roster.size()/2 and roster.count("skeleton")>=1 and roster.count("dragon")<=1
				middle_dragons+=roster.count("dragon")
			else:
				valid=valid and roster.all(func(sprite):return sprite in ["small_demon","penitent","cantor","dragon","drake"]) and roster.has("small_demon") and roster.has("penitent") and roster.has("cantor") and roster.has("dragon") and roster.count("drake")<=1
				deep_drakes+=roster.count("drake")
	check(valid,"4,608 deterministic rosters obey every exact tier, count, majority and cap")
	var canine_rate:=float(canine)/upper_count
	var middle_rate:=float(middle_dragons)/1536.
	var deep_rate:=float(deep_drakes)/1536.
	check(canine_rate>.04 and canine_rate<.08 and middle_rate>.10 and middle_rate<.24 and deep_rate>.10 and deep_rate<.22,"Rare variants / floor prevalence: cynocephali %.3f, middle dragon %.3f, deep Drake %.3f"%[canine_rate,middle_rate,deep_rate])
	print("Pool rates: canine ",snappedf(canine_rate,.001)," middle dragon ",snappedf(middle_rate,.001)," deep Drake ",snappedf(deep_rate,.001))
func verify_plans()->void:
	for seed_value:int in [0,42,991]:
		for depth in 9:
			var p:=Layout.generate(seed_value,depth,true,false,true,true,true,true,true,true)
			check(not p.is_empty(),"Accepted new plan %d depth %d"%[seed_value,depth])
			if p.is_empty():continue
			check(p.get("enemy_tiers_v2",false) and p.enemies.map(func(e):return e.sprite)==Layout.tier_roster(seed_value,depth),"Placed exact stable roster, never rerolled by rejected positions")
			var valid:=true
			var occupied:=p.duplicate();occupied.rocks=p.rocks.duplicate()
			var ids:={}
			for e:Dictionary in p.enemies:
				valid=valid and not ids.has(e.id) and e.position.distance_to(p.entry)>=215. and Layout._clear(e.position,36.,p.walls,p.rocks,p)
				for prior in p.enemies:
					if prior.id!=e.id:valid=valid and e.position.distance_to(prior.position)>=76.
				ids[e.id]=true
				occupied.rocks.append(Vector3(e.position.x,e.position.y,Kind.clearance(e.sprite)))
				if e.sprite=="skeleton":valid=valid and e.has("skeleton_seed") and e.skeleton_depth==depth and e.kind=="reanimated"
				if e.sprite=="bandit":valid=valid and e.bandit_seed!=null and e.bandit_depth==depth and e.hp_scale==1. and e.has("bandit_cynocephalus")
			check(valid and Layout._prop_routes_ok(p,Layout.route_grid(p),Layout.route_grid(occupied)) and Layout._player_prop_routes_ok(p,Layout.player_route_grid(p)),"Native clearance, unique IDs, both full actor and player navigation paths")
			if seed_value==42:check(p==Layout.generate(seed_value,depth,true,false,true,true,true,true,true,true),"Exact deterministic plan regeneration")
	var boss:=Layout.generate(42,9,true,false,true,true,true,true,true,true)
	check(boss==Layout.generate(-99,9,false,true,false,false,false,false,false,false) and boss.custom_floor=="Boss-1" and not boss.has("enemy_tiers_v2"),"Authored floor 10 is untouched by all pool flags or seeds")
func verify_canine_masks()->void:
	var rig:=Rig.new();var contact:=Contact.new()
	var good:=true
	for weapon:String in ["sword","spear","mace","battle_axe"]:
		for left:bool in [false,true]:
			for heading in 8:
				var aim:=Vector2.from_angle(heading*TAU/8.+.09)
				var offhand:="plain_wooden_shield"
				rig.look=Rig.DEFAULT.duplicate(true);rig.look.cynocephalus=true;rig.look.skin=2
				rig.look.head="";rig.look.hood="";rig.look.coif_layer=""
				rig.look.right_arm=offhand if left else weapon
				rig.look.left_arm=weapon if left else offhand
				for frame in [4,6,9]:
					rig.render("Jab" if weapon=="spear" else "Across",frame,heading,0.,aim)
					contact.build(weapon,offhand,left,frame,aim,true)
					good=good and contact.spark.get_data()==rig.spark.get_data() and (weapon!="sword" or contact.sword_regions.get_data()==rig.sword_regions.get_data())
					if not good:print("Canine mask discrepancy ",weapon," ",left," ",heading," ",frame);break
	check(good,"192 canine exact live Wardrobe/contact raster comparisons, both hands and eight headings")
	# Exact jab cache must never reuse the ordinary shorter-human pose.
	contact.build("spear","",false,6,Vector2.RIGHT,false)
	var normal:=contact.spark.get_data()
	contact.build("spear","",false,6,Vector2.RIGHT,true)
	var canine:=contact.spark.get_data()
	contact.build("spear","",false,6,Vector2.RIGHT,false)
	check(normal!=canine and contact.spark.get_data()==normal,"Cynocephalus contact cache distinguishes actual taller jab and restores human mask")
func run()->void:
	verify_rosters()
	if not "--runtime-only" in OS.get_cmdline_user_args():verify_plans()
	verify_canine_masks()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://enemy-tier-version-audit"
	var seed_value:=0
	while not range(3).any(func(i):return Layout.tier_cynocephalus(seed_value,0,i)):seed_value+=1
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"};demo.seed_text=str(seed_value);demo._start_run()
	var canine_id:=""
	var canine_data:Dictionary={}
	var first_sources:Array=[]
	var canine_hp:=0.
	for depth in 10:
		demo._enter_floor(depth)
		var stage=demo.stage;freeze(stage)
		if depth==9:
			check(stage.plan.custom_floor=="Boss-1" and stage.plan.enemies==Layout.generate(seed_value,9).enemies,"Actual Boss-1 uses unchanged hand-authored actor set")
			continue
		check(stage.floor_state.enemy_tiers_v2 and stage.plan.enemies.filter(func(e):return not str(e.id).begins_with("foe_dungeon_fauna_")).map(func(e):return e.sprite)==Layout.tier_roster(seed_value,depth),"Actual expedition floor %d uses exact new pool"%(depth+1))
		var all_spawned:bool=stage.enemies.size()==3+depth+stage.floor_state.get("dungeon_fauna",[]).size()
		for source:Dictionary in stage.plan.enemies:
			var actor=stage.actor_by_id.get(source.id)
			all_spawned=all_spawned and actor!=null and stage._enemy_sprite(actor)==source.sprite and is_equal_approx(actor.max_hp,float(Kind.profile(source.sprite).get("hp",7. if source.sprite=="dragon" else 3.))*source.hp_scale)
			if source.sprite=="bandit":
				var canine:bool=source.get("bandit_cynocephalus",false)
				all_spawned=all_spawned and bool(actor.bandit_data.look.get("cynocephalus",false))==canine
				if canine and depth==0 and canine_id=="":
					canine_id=source.id
					actor.hp=actor.max_hp*.63
					canine_hp=actor.hp
					actor.bandit_data.condition[actor.bandit_data.weapon]=.071
					canine_data=actor.bandit_data.duplicate(true)
					var native=Bandits.render(actor,1.)
					check(native.look.cynocephalus and native.look.skin==2 and native.look.head=="" and native.look.hood=="" and native.look.coif_layer=="" and native.pixels.get_used_rect()==native.relief.get_used_rect(),"Actual rare canine actor renders its native compatible registered wardrobe")
					check(not Bandits.loot_from(actor.bandit_data).loot.keys().any(func(item):return item in ["helmet","nasal","cap","coif","hood_up","hood_down"]),"No invisible incompatible headgear drops from canine bandit")
		check(all_spawned,"Runtime actors preserve actual species, health scales and variant phenotype")
		if depth==0:first_sources=stage.plan.enemies.duplicate(true)
		check(demo.checkpoint(),"Actual floor checkpoint")
	check(canine_id!="","Selected generated first floor had a naturally rolled cynocephalus")
	demo._enter_floor(0,"resume")
	var stage=demo.stage;freeze(stage)
	var restored=stage.actor_by_id.get(canine_id)
	check(restored!=null and is_equal_approx(restored.hp,canine_hp) and restored.bandit_data.look==canine_data.look and restored.bandit_data.gear==canine_data.gear and restored.bandit_data.condition==canine_data.condition and stage.plan.enemies==first_sources,"Floor revisit preserves exact canine outfit, condition, HP and roster")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	stage=demo.stage;freeze(stage);restored=stage.actor_by_id.get(canine_id)
	check(restored!=null and restored.bandit_data.look==canine_data.look and restored.bandit_data.condition==canine_data.condition,"Fresh disk load retains actual canine variant without reroll")
	# Simulate a genuinely historical visited upper and middle floor state in
	# another run, with only the old version flags and no current tier bit.
	demo.selected_slot=2;demo.seed_text="42";demo._start_run()
	for depth:int in [0,3,6]:
		var old_state:Dictionary=demo._state(depth);old_state.erase("safe_entry_v1");old_state.erase("enemy_tiers_v2");old_state.erase("exit_room_v1");old_state.erase("diagonal_masonry_v1");old_state.erase("dungeon_lights_camps_v1");old_state.erase("dungeon_fauna_v1")
		var expected:=Layout.generate(42,depth,true,false,true,true,true,true,depth<3,false)
		demo._enter_floor(depth)
		stage=demo.stage;freeze(stage)
		check(stage.plan.enemies==expected.enemies and demo.plan_cache.obtain(depth)==expected and not stage.floor_state.has("enemy_tiers_v2"),"Historical floor %d and cache retain exact previous layout/species/IDs"%(depth+1))
	print("Enemy tiers audit: ",checks," checks, ",failures," failures")
	quit(failures)