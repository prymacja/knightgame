extends SceneTree

# Focused new behavior + save regression. Real Abbey and Game Demo stages
# drive their native wardrobe, contact raster, navigation, damage and loot.
const B=preload("res://bandit_enemy.gd")
const Gear=preload("res://equipment_data.gd")
const Layout=preload("res://expedition/layout.gd")
const Cache=preload("res://expedition/floor_plan_cache.gd")
const Corpse=preload("res://expedition/corpse_loot.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Preview=preload("res://art/bandit_idle_preview.res")
const PreviewSpec=preload("res://art/bandit_idle_preview_spec.res")
const PreviewMeta=preload("res://art/bandit_idle_preview.tres")
var checks:=0
var failures:=0
var out:=OS.get_environment("TEMP").path_join("knightgame-bandits")

func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
func sample(weapon:String,shielded:=false,lit:=false,grade:=-1)->int:
	for i in 20000:
		var d:=B.roll(i,0)
		var lamp:bool=d.look.left_arm in ["torch","lantern"] or d.look.right_arm in ["torch","lantern"]
		if d.weapon==weapon and (d.shield!="")==shielded and lamp==lit and (grade==-1 or d.grade==grade):return i
	return -1
func freeze(stage)->void:
	stage.set_physics_process(false)
	stage.set_process(false)
func actor(stage,seed_value:int,at:Vector2):
	var d=stage.Devil.new()
	d.pos=at
	stage._configure_enemy(d,"bandit",seed_value,0)
	stage.enemies.append(d)
	return d
func settle(stage)->void:
	stage.paused=false
	stage._process(0.)
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(stage,file:String)->void:
	if DisplayServer.get_name()=="headless":return
	await settle(stage)
	root.get_texture().get_image().save_png(out.path_join(file))
func shape_matrix(stage)->void:
	var all_valid:=true
	for w:String in ["sword","spear","mace","battle_axe"]:
		for left:bool in [false,true]:
			var seed_value:=sample(w,true,false)
			var d=actor(stage,seed_value,stage.player+Vector2(70,0))
			d.bandit_data.left=left
			d.bandit_data.look.left_arm=w if left else d.bandit_data.shield
			d.bandit_data.look.right_arm=d.bandit_data.shield if left else w
			for h in 8:
				var axis:=Vector2.from_angle(h*TAU/8.)
				d.bandit_data.face=axis
				d.strike=axis
				for state:String in ["idle","walk","guard","wind","recover","stagger","flee"]:
					d.mode=state
					d.timer=.19
					d.stride=3.0
					var model=B.render(d,1.3)
					var body=B.render(d,1.3,true)
					var visible:Rect2i=model.pixels.get_used_rect()
					var anatomy:Rect2i=body.pixels.get_used_rect()
					var okay:bool=visible.has_area() and anatomy.has_area() and visible.encloses(anatomy) and visible.position.x>0 and visible.position.y>0 and visible.end.x<model.pixels.get_width() and visible.end.y<model.pixels.get_height() and anatomy.size.y>=(24 if state=="wind" else 31) and anatomy.size.y<=58 and anatomy.end.y>=model.ANCHOR.y-8 and anatomy.end.y<=model.ANCHOR.y+17
					if not okay: print("SHAPE ",w," left= ",left," heading= ",h," state= ",state," visible= ",visible," body= ",anatomy," anchor= ",model.ANCHOR)
					all_valid=all_valid and okay
			stage.enemies.erase(d)
	check(all_valid,"8 headings, both hands, four weapons, seven live poses: native padding, registered body and material silhouettes")
func run()->void:
	var rng_counts:={"poor":0,"armored":0,"shield":0,"light":0,"left":0,"axe":0,"brave":0}
	var consistent:=true
	for seed_value in range(600):
		var roll:=B.roll(seed_value,0)
		var look:Dictionary=roll.look
		var drop:=B.loot_from(roll)
		consistent=consistent and roll==B.roll(seed_value,0) and look.tunic and look.skin==0 and look.crest=="" and look.plain_surcoat and roll.weapon in ["sword","spear","mace","battle_axe"] and drop.loot.has(roll.weapon) and not drop.loot.has("tunic") and not drop.loot.has("surcoat") and not drop.loot.has("shield") and not drop.loot.has("wooden_shield")
		for item:String in roll.gear:consistent=consistent and drop.loot.get(item,0)>0 and (not Gear.CONDITION_KIND.has(item) or drop.condition[item]==roll.condition[item])
		rng_counts.poor+=int(roll.grade==0)
		rng_counts.armored+=int(roll.grade>0)
		rng_counts.shield+=int(roll.shield!="")
		rng_counts.light+=int("torch" in [look.left_arm,look.right_arm] or "lantern" in [look.left_arm,look.right_arm])
		rng_counts.left+=int(roll.left)
		rng_counts.axe+=int(roll.weapon=="battle_axe")
		rng_counts.brave+=int(roll.brave)
	check(consistent,"Deterministic actual carried gear, no heraldic or basic clothing drops")
	check(rng_counts.brave>=450 and rng_counts.brave<=520,"Stable seed classifies a substantial majority as brave: "+str(rng_counts.brave))
	check(rng_counts.poor>400 and rng_counts.shield>90 and rng_counts.shield<260 and rng_counts.light>50 and rng_counts.light<180 and rng_counts.left>60 and rng_counts.axe>15 and rng_counts.axe<100,"Common peasant outfits, rare equipment and lights: "+str(rng_counts))
	var art:=Preview.get_image()
	var spec:=PreviewSpec.get_image()
	var metadata:Array[Rect2i]=PreviewMeta.get_meta("cells")
	var valid_preview:=metadata.size()==32 and art.get_size()==spec.get_size()
	for cell:Rect2i in metadata:
		var color:=art.get_region(cell)
		var material:=spec.get_region(cell)
		valid_preview=valid_preview and not color.is_invisible() and color.get_used_rect()==material.get_used_rect()
	check(valid_preview,"32-frame native rotating thumbnail and paired material atlas")
	if not "--runtime-only" in OS.get_cmdline_user_args():
		for seed_value:int in [0,42,991]:
			for depth in 3:
				var plan:=Layout.generate(seed_value,depth,true,false,true,true,true,true,true)
				var old:=Layout.generate(seed_value,depth,true,false,true,true,true,true,false)
				check(not plan.is_empty() and not old.is_empty() and plan.enemies.size()==3+depth and plan.bandit_pool_v1,"Upper bandit floor %s/%s generated"%[seed_value,depth])
				if plan.is_empty() or old.is_empty():continue
				check(plan.enemies.all(func(e):return e.sprite=="bandit" and e.kind=="bandit" and e.has("bandit_seed") and e.hp_scale==1.) and old.enemies.all(func(e):return e.sprite!="bandit"),"Only versioned layout selects humane brigands; legacy species preserved")
				var occupied:=plan.duplicate()
				occupied.rocks=plan.rocks.duplicate()
				for e:Dictionary in plan.enemies:occupied.rocks.append(Vector3(e.position.x,e.position.y,18.))
				check(Layout._prop_routes_ok(plan,Layout.route_grid(plan),Layout.route_grid(occupied)) and Layout._player_prop_routes_ok(plan,Layout.player_route_grid(plan)),"Brigands preserve real padded routes")
				if seed_value==42:check(plan==Layout.generate(seed_value,depth,true,false,true,true,true,true,true),"Upper plan deterministic across generation")
	if DisplayServer.get_name()!="headless":DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("dungeon")
	await process_frame
	var game=flow.active
	freeze(game)
	game.enemies.clear()
	game.player=Vector2(820,340)
	game.phase=game.Phase.FIGHT
	game.hp=100
	game.settings.godmode=false
	game.inventory.body.right_arm="sword"
	game.inventory.body.left_arm=""
	game.inventory.body.under="tunic"
	game.inventory.body.head=""
	game.inventory.body.chest=""
	game.direction=Vector2.RIGHT
	await settle(game)
	if not "--skip-shape" in OS.get_cmdline_user_args():shape_matrix(game)
	# Exercise actual strikes against native player anatomy, not radius checks.
	var hit_count:=0
	var total_contact:=0
	for weapon:String in ["sword","spear","mace","battle_axe"]:
		var seed_value:=sample(weapon)
		for h in 8:
			var axis:=Vector2.from_angle(h*TAU/8.)
			var d=actor(game,seed_value,game.player-axis*40.)
			d.mode="wind";d.strike=axis;d.bandit_data.face=axis
			var reach_test:=false
			for distance:float in [27.,38.,49.,60.,73.]:
				d.pos=game.player-axis*distance
				for f in range(4,10):
					if game.painting.bandit_attack_contact(d,f):reach_test=true;break
				if reach_test:break
			total_contact+=1
			if reach_test:hit_count+=1
			d.pos=game.player-axis*230.
			check(not game.painting.bandit_attack_contact(d,7),"Weapon %s/%s misses a distant target"%[weapon,h])
			game.painting.release_bandit_masks(d)
			game.enemies.erase(d)
	check(hit_count==total_contact,"Native weapon raster contacts readable body in every weapon/direction: %d/%d"%[hit_count,total_contact])
	# Real player damage/guard callbacks and one-hit-per-swing timing.
	var attacker=actor(game,sample("spear"),game.player-Vector2(62,0))
	attacker.bandit_data.face=Vector2.RIGHT
	attacker.strike=Vector2.RIGHT
	attacker.mode="wind"
	attacker.timer=attacker.bandit_data.wind_duration
	game.hp=100
	game.invulnerable=0.
	game.guard=false
	var before_hp:int=game.hp
	for i in 75:
		game.clock+=1./60.
		game._devil(attacker,1./60.)
	check(game.hp<before_hp and int(attacker.bandit_data.hits)==1,"Real authored spear windup contacts once and damages player")
	var wall:=Rect2(game.player+Vector2(-30,-20),Vector2(8,40))
	var old_walls=game.walls
	game.walls=old_walls.duplicate()
	game.walls.append(wall)
	attacker.pos=game.player-Vector2(62,0)
	attacker.mode="wind";attacker.strike=Vector2.RIGHT
	check(not game.painting.bandit_attack_contact(attacker,7),"Actual solid wall prevents native bandit strike")
	game.walls=old_walls
	game.enemies.clear()
	game.painting.release_bandit_masks(attacker)
	# The actual player guard callback must intercept an incoming human spear
	# pixel, wear the player's shield, and leave the player's health intact.
	game.player=Vector2(820,340);game.direction=Vector2.RIGHT
	game.hp=100;game.invulnerable=0.;game.guard=true;game.guard_age=.40
	game.inventory.body.left_arm="plain_wooden_shield"
	game.inventory.set_condition("plain_wooden_shield",1.)
	game.barrier=65.
	var raised=actor(game,sample("spear"),game.player+Vector2(62,0))
	raised.mode="wind";raised.strike=Vector2.LEFT;raised.bandit_data.face=Vector2.LEFT
	raised.timer=raised.bandit_data.wind_duration
	for i in 45:
		game.clock+=1./60.
		game._devil(raised,1./60.)
		if raised.bandit_data.hits>0:break
	check(raised.bandit_data.hits==1 and game.hp==100 and game.inventory.condition_of("plain_wooden_shield")<1. and raised.mode=="stagger","Real player guard intercepts incoming bandit spear, consumes shield condition and staggers the attacker")
	game.painting.release_bandit_masks(raised);game.enemies.clear()
	game.guard=false;game.inventory.body.left_arm=""
	# Delayed, insufficiently reliable anticipation: each incoming attack token
	# gets one reaction decision, not a random chance on each physics tick.
	var attempt_count:=0
	var reaction_count:=0
	var instant_count:=0
	for seed_value in range(160):
		if B.roll(seed_value,0).shield=="":continue
		var d=actor(game,seed_value,game.player+Vector2(45,0))
		d.cooldown=10.;d.mode="idle"
		game.swing=.22;game.swing_id+=1;game.direction=Vector2.RIGHT
		B.advance(game,d,.001,game.player,0.)
		instant_count+=int(d.mode=="guard")
		for tick in 20:B.advance(game,d,.018,game.player,0.)
		reaction_count+=int(d.mode=="guard")
		attempt_count+=1
		game.enemies.clear()
	check(instant_count==0 and reaction_count>attempt_count/3 and reaction_count<attempt_count,"Imperfect delayed reactions (%d/%d successful, %d instant)"%[reaction_count,attempt_count,instant_count])
	game.swing=0.;game.attack_pose_hold=false
	# The player's real strike pipeline encounters a raised native bandit
	# shield. Block damage before gore and ordinary stun are allocated.
	var actual_guard=actor(game,sample("sword",true,false,1),game.player+Vector2(32,0))
	# AI itself chooses a shield-ready stance at honest melee distance,
	# not an injected guard flag. The player has not begun an attack yet.
	actual_guard.cooldown=10.
	game.swing=0.;game.attack_pose_hold=false
	for i in 240:
		game.clock+=1./60.
		game._devil(actual_guard,1./60.)
		if actual_guard.mode=="guard":break
	check(actual_guard.mode=="guard" and B.pose(actual_guard,game.clock).clip=="Guard","Shield-owning bandit proactively raises its actual native shield in combat")
	var actual_shield:=B.shield(actual_guard)
	actual_guard.bandit_data.condition[actual_shield]=1.
	game.direction=Vector2.RIGHT;game.cut=game.Cut.THRUST
	game.inventory.body.right_arm="sword";game.inventory.set_condition("sword",1.)
	game.swing_id+=1;game.swing=.06
	game.impulse=Vector2.ZERO;game.velocity=Vector2.ZERO
	if DisplayServer.get_name()!="headless":await settle(game)
	game._knight(1./60.,Vector2.ZERO,false)
	check(actual_guard.hp==actual_guard.max_hp and actual_guard.bandit_data.guards==1 and B.current_condition(actual_guard,actual_shield)<1.,"Actual player native stab is blocked by the bandit's raised shield")
	game.painting.release_bandit_masks(actual_guard);game.enemies.clear();game.swing=0.;game.attack_pose_hold=false
	# Finite torch disappears entirely at zero; an empty lantern remains as
	# worn equipment. These updates also run before a dormant enemy senses.
	var torch_seed:=-1
	var lantern_seed:=-1
	for seed_value in range(1000):
		var look:Dictionary=B.roll(seed_value,0).look
		if "torch" in [look.left_arm,look.right_arm] and torch_seed<0:torch_seed=seed_value
		if "lantern" in [look.left_arm,look.right_arm] and lantern_seed<0:lantern_seed=seed_value
		if torch_seed>=0 and lantern_seed>=0:break
	for lamp:String in ["torch","lantern"]:
		var carrier=actor(game,torch_seed if lamp=="torch" else lantern_seed,game.player+Vector2(40,0))
		check(B.light_item(carrier)==lamp,"Naturally rolled carried "+lamp)
		carrier.bandit_data.condition[lamp]=.0001
		B.tick_light(game,carrier,1.)
		var drop:=B.loot_from(carrier.bandit_data)
		check(B.light_item(carrier)=="" and drop.loot.has(lamp)==(lamp=="lantern"),"Zero fuel applies exact carried "+lamp+" state to visuals and drops")
		game.enemies.clear()
	# Human guard wears only the shield; a rear attack bypasses it and wears
	# the outer armor layer, never drops randomized substitute gear.
	var blocker=actor(game,sample("sword",true,false,1),game.player+Vector2(40,0))
	blocker.mode="guard";blocker.bandit_data.face=Vector2.LEFT
	var shield:String=B.shield(blocker)
	var old_shield:=B.current_condition(blocker,shield)
	var old_armor:=B.current_condition(blocker,"gambeson")
	var front:=B.incoming(game,blocker,1.,game.player)
	check(front.blocked and front.damage==0. and B.current_condition(blocker,shield)<old_shield and B.current_condition(blocker,"gambeson")==old_armor,"Physical front guard blocks, wears shield only")
	var rear:=B.incoming(game,blocker,1.,blocker.pos+Vector2(25,0))
	check(not rear.blocked and rear.damage>0. and rear.damage<15.,"Rear strike is not omnidirectionally blocked; armor reduces human HP damage")
	game.enemies.clear()
	game.painting.release_bandit_masks(blocker)
	# Deterministic runs from an overlapping side demonstrate split attack
	# slots, a bounded number of simultaneous attackers and wounded retreat.
	game.hp=100;game.invulnerable=0.;game.settings.godmode=true
	var group:Array=[]
	for i in 4:
		var d=actor(game,sample(["sword","spear","mace","battle_axe"][i]),game.player+Vector2(95.+i*17.,-30.+i*19.))
		d.cooldown=.25
		group.append(d)
	var slot_ids:={}
	for d in group:
		var slot:=B.flank_offset(game,d,game.player)
		slot_ids[roundi(slot.angle()*8./TAU)]=true
	check(slot_ids.size()>=3,"Four attackers starting from one side choose distinct native flank slots")
	var peak:=0
	var timings:Array[int]=[]
	for i in 200:
		game.clock+=1./60.
		var started:=Time.get_ticks_usec()
		for d in group:game._devil(d,1./60.)
		var elapsed:=Time.get_ticks_usec()-started
		timings.append(elapsed)
		var wind:=group.filter(func(d):return d.mode=="wind").size()
		peak=maxi(peak,wind)
	var bearings:={}
	for d in group:bearings[roundi((d.pos-game.player).angle()*8./TAU)]=true
	check(peak<=2 and bearings.size()>=3,"Real movement splits the attackers across the player without all four attacking simultaneously")
	timings.sort()
	print("Bandit group CPU ticks us: median ",timings[100]," p95 ",timings[190]," max ",timings[-1])
	var wounded=group[0]
	wounded.bandit_data.brave=false
	wounded.hp=wounded.max_hp*.19;wounded.mode="idle";wounded.hit_stun=0.
	wounded.pos=game.player+Vector2(42,0)
	var before_distance:float=wounded.pos.distance_to(game.player)
	for i in 60:
		game.clock+=1./60.
		game._devil(wounded,1./60.)
	check(wounded.mode=="flee" and wounded.pos.distance_to(game.player)>before_distance+25.,"Cowardly badly wounded bandit uses collision-safe retreat")
	game.enemies.clear()
	for d in group:game.painting.release_bandit_masks(d)
	# A brave bandit injured to exactly the same HP is still an active
	# attacker. Simulate an old persisted panic mode, then exercise actual
	# real bandit approach, proactive guard and counterattack.
	var brave=actor(game,sample("sword",true,false,1),game.player+Vector2(46,0))
	brave.bandit_data.brave=true
	brave.hp=brave.max_hp*.19;brave.mode="flee";brave.bandit_data.flee_goal=brave.pos+Vector2(150,0)
	brave.cooldown=0.;brave.hit_stun=0.;game.swing=0.;game.attack_pose_hold=false
	var guards:=0
	var attacks:=0
	var panicked:=false
	for i in 360:
		game.clock+=1./60.
		game._devil(brave,1./60.)
		guards+=int(brave.mode=="guard")
		attacks+=int(brave.mode=="wind")
		panicked=panicked or brave.mode=="flee"
	check(not panicked and attacks>0 and guards>0 and brave.pos.distance_to(game.player)<88.,"Wounded brave shield carrier exits legacy panic and alternates visible guard with real attacks")
	game.painting.release_bandit_masks(brave);game.enemies.clear()
	# Use real graphical actor/material/lighting passes for finished proof.
	if DisplayServer.get_name()!="headless":
		game.settings.godmode=false;game.settings.global_light=.16;game.settings.brightness=1.
		game.settings.distance=16.;game.zoom_distance=-1.;game._set_distance(1.)
		game.inventory.body.left_arm="torch";game.inventory.add_to_backpack("torch");game.inventory.set_condition("torch",1.)
		game.player=Vector2(820,340);game.direction=Vector2.UP;game.hp=100;game.injury=0.;game.parry=0.;game.flash=0.;game.invulnerable=0.;game.freeze=0.;game.guard=false;game.impulse=Vector2.ZERO;game.velocity=Vector2.ZERO;game.swing=0.;game.attack_pose_hold=false
		var a=actor(game,sample("sword",true,false,1),game.player+Vector2(-82,-61))
		a.mode="guard";a.bandit_data.face=Vector2.DOWN
		var b=actor(game,sample("spear",false,true,0),game.player+Vector2(76,-45))
		b.mode="wind";b.bandit_data.face=b.pos.direction_to(game.player);b.strike=b.bandit_data.face;b.timer=.24
		game.painting.bandit_attack_contact(b,6)
		var c=actor(game,sample("mace",false,false,0),game.player+Vector2(115,38))
		c.mode="walk";c.bandit_data.face=Vector2.LEFT;c.stride=3.
		var e=actor(game,sample("battle_axe",false,false,1),game.player+Vector2(-105,42))
		e.mode="idle";e.bandit_data.face=Vector2.RIGHT
		await capture(game,"bandits-actual-gameplay.png")
		var actor_tags:Image=game.surface_buffer.get_texture().get_image()
		var tagged:=0
		for actor_index in 4:
			var actor_tag:float=.59+.027*actor_index
			var pixels:=0
			for y in actor_tags.get_height():
				for x in actor_tags.get_width():
					var tag:=actor_tags.get_pixel(x,y).b
					if tag>=actor_tag-.004 and tag<actor_tag+.021:pixels+=1
			if pixels>10:tagged+=1
		check(tagged==4,"All four bandit wardrobes reach the actual registered pigment/material draw pass")
		check((int(game.light.get_shader_parameter("bandit_lamp_sheets"))&2)!=0 and int(game.light.get_shader_parameter("dynamic_fixture_count"))>=1,"Carried light uses actual enemy emitter slot, not a painted bright decoration")
		e.hp=e.max_hp*.19;e.mode="flee";e.bandit_data.face=Vector2.LEFT
		await capture(game,"bandits-flee-actual-gameplay.png")
	# Fresh Expedition generation, exact gear/condition state and loot-only
	# death ledger. The old floor generation flag is independently verified.
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://bandit-enemy-audit"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	freeze(stage)
	check(stage.floor_state.bandit_pool_v1 and stage.enemies.filter(func(d):return d.creature=="bandit").size()==3 and stage.enemies.filter(func(d):return d.creature=="bandit").all(func(d):return is_equal_approx(d.max_hp,35.)) and stage.enemies.all(func(d):return d.creature=="bandit" or stage.floor_state.get("dungeon_fauna",false)),"Actual upper dungeon creates three human enemies")
	# The persistent floor has its own sensing/AI gate. Confirm a live
	# shield carrier really reaches Guard there as well, then intercepts
	# an ordinary follower strike through the true campaign hit pipeline.
	var original_player:Vector2=stage.player
	var guard_site:=Vector2.INF
	var guard_origin:=Vector2.INF
	for room:Vector2 in stage.plan.rooms:
		if not stage._actor_position_clear(room,11.):continue
		for heading in 8:
			var candidate:=room+Vector2.from_angle(heading*TAU/8.)*36.
			if stage._actor_position_clear(candidate,11.) and stage._clear_path(room,candidate) and stage.enemies.all(func(other):return other.pos.distance_to(candidate)>45.):
				guard_origin=room;guard_site=candidate;break
		if guard_site.is_finite():break
	var actual_dungeon_guard:=false
	if guard_site.is_finite():
		stage.player=guard_origin
		var witness=actor(stage,sample("sword",true,false,1),guard_site)
		witness.bandit_data.brave=true
		witness.hp=witness.max_hp*.19;witness.cooldown=10.
		var item:=B.shield(witness)
		witness.bandit_data.condition[item]=1.
		for tick in 240:
			stage.clock+=1./60.
			stage._devil(witness,1./60.)
			if witness.mode=="guard":break
		var defended:bool=witness.mode=="guard" and B.pose(witness,stage.clock).clip=="Guard"
		stage.apply_follower_hit(witness,stage.player,stage.player.direction_to(witness.pos),"sword",0)
		actual_dungeon_guard=defended and is_equal_approx(witness.hp,witness.max_hp*.19) and witness.bandit_data.guards==1 and B.current_condition(witness,item)<1.
		stage.painting.release_bandit_masks(witness);stage.enemies.erase(witness)
		stage.player=original_player
	check(actual_dungeon_guard,"Real upper dungeon sensing activates wounded brave shield guard and genuinely intercepts a hit")
	var source:Dictionary=stage.plan.enemies.filter(func(e):return e.sprite=="bandit")[0]
	var live=stage.actor_by_id[source.id]
	var exact:Dictionary=live.bandit_data.duplicate(true)
	live.hp=live.max_hp*.61;live.bandit_data.condition[live.bandit_data.weapon]=.083
	live.bandit_data.brave=true
	exact.brave=true
	exact.condition[exact.weapon]=.083
	var id:String=source.id
	check(demo.checkpoint(),"Actual bandit save checkpoint")
	demo._enter_floor(1)
	freeze(demo.stage)
	check(demo.stage.enemies.filter(func(d):return d.creature=="bandit").size()==4 and demo.stage.enemies.all(func(d):return d.creature=="bandit" or demo.stage.floor_state.get("dungeon_fauna",false)),"Actual second upper dungeon creates four bandits")
	demo._enter_floor(0,"resume")
	stage=demo.stage;freeze(stage)
	live=stage.actor_by_id[id]
	check(is_equal_approx(live.hp,live.max_hp*.61) and live.bandit_data.seed==exact.seed and live.bandit_data.look==exact.look and live.bandit_data.condition==exact.condition and live.bandit_data.gear==exact.gear and live.bandit_data.brave==exact.brave,"Floor revisit preserves actual bandit HP, model, inventory, condition and bravery")
	var loot:=B.loot_from(live.bandit_data)
	live.hp=0.
	stage._finish_enemy_death(live,Vector2.DOWN)
	var death:Dictionary=stage.floor_state.corpses["corpse_"+id]
	check(death.loot==loot.loot and death.condition==loot.condition and not death.loot.has("tunic") and stage.dropped_loot().any(func(d):return d.id==death.id),"Real kill drops exactly carried gear and current condition, never a second random roll")
	check(not stage.visible_props(Rect2(death.position-Vector2(50,50),Vector2(100,100))).any(func(p):return p[1].kind=="corpse"),"No persistent visual corpse reintroduced")
	check(demo.checkpoint(),"Exact bandit drop checkpoint")
	demo._resume_slot(demo.run.slot)
	await process_frame
	stage=demo.stage;freeze(stage)
	check(not stage.actor_by_id.has(id) and stage.floor_state.corpses[death.id]==death,"Fresh disk load retains dead bandit and actual untouched loot")
	check(demo.open_cache(death) and not demo.open_cache(death),"Loot is claimable exactly once")
	# Simulate a visited historical upper floor with no new version bit.
	var legacy_state:Dictionary=demo._state(2)
	legacy_state.erase("bandit_pool_v1")
	legacy_state.erase("enemy_tiers_v2")
	legacy_state.erase("exit_room_v1")
	var prior:=Layout.generate(demo.run.seed,2,true,false,true,true,true,true,false)
	demo._enter_floor(2)
	stage=demo.stage;freeze(stage)
	check(demo.plan_cache.obtain(2)==prior and stage.enemies.all(func(d):return d.creature!="bandit") and not stage.floor_state.has("bandit_pool_v1"),"Visited legacy upper floor retains exact prior generation and species")
	check(demo.checkpoint(),"Legacy compatibility checkpoint")
	# Exercise the real road encounter stage with the explicitly versioned
	# plan, ordinary dry lamp behavior, and the mounted rider/horse contact.
	var encounter:Dictionary={"seed":73031,"terrain":"road","approach":Vector2.RIGHT,"return_position":Vector2(100,100),"return_zoom":1,"state":Land.state(),"bandit_pool_v1":true}
	var historical:=encounter.duplicate(true)
	historical.erase("bandit_pool_v1")
	check(Land.generate(historical).enemies[0].sprite!="bandit" and Land.generate(encounter).enemies[0].sprite=="bandit","Legacy road remains its original species; newly generated road selects real bandit")
	demo.run.horse_owned=true
	demo.run.minutes=720.
	demo._enter_wilderness(encounter,"entry")
	await process_frame
	stage=demo.stage;freeze(stage)
	check(stage.is_wilderness() and stage.enemies.size()==1 and stage.enemies[0].creature=="bandit","Actual road combat stage instantiates its native bandit")
	var road_foe=stage.enemies[0]
	B.setup(road_foe,torch_seed,0)
	var torch_condition:=B.current_condition(road_foe,"torch")
	B.tick_light(stage,road_foe,60.)
	stage._bind_dynamic_fire_lights()
	check(B.current_condition(road_foe,"torch")==torch_condition and int(stage.light.get_shader_parameter("dynamic_fixture_count"))==0,"Daylight bandit lamp remains lit without consuming fuel or creating dynamic light")
	demo.run.minutes=0.
	B.tick_light(stage,road_foe,1.)
	stage._bind_dynamic_fire_lights()
	check(is_equal_approx(B.current_condition(road_foe,"torch"),torch_condition-1./Gear.TORCH_SECONDS) and int(stage.light.get_shader_parameter("dynamic_fixture_count"))==1,"Midnight bandit lamp consumes fuel and produces one real dynamic source")
	demo.run.minutes=720.
	stage._bind_dynamic_fire_lights()
	check(stage.player_mounted(),"Owned horse appears in actual road combat")
	var mounted_contact:=false
	stage.player=stage.plan.entry+Vector2(110,0)
	stage.hp=100
	for heading in 8:
		var axis:=Vector2.from_angle(heading*TAU/8.)
		for distance:float in [29.,40.,55.,70.]:
			road_foe.pos=stage.player-axis*distance
			road_foe.strike=axis;road_foe.mode="wind";road_foe.bandit_data.face=axis
			if not stage._clear_path(road_foe.pos,stage.player):continue
			for frame in range(4,10):
				if stage.painting.bandit_attack_contact(road_foe,frame):mounted_contact=true;break
			if mounted_contact:break
		if mounted_contact:break
	check(mounted_contact,"Actual mounted rider/horse body can be contacted by native bandit attack")
	if DisplayServer.get_name()!="headless":
		road_foe.mode="guard" if B.shield(road_foe)!="" else "idle"
		road_foe.pos=stage.player+Vector2(70,-40)
		road_foe.bandit_data.face=Vector2.DOWN
		await capture(stage,"bandit-road-actual-gameplay.png")
	print("Bandit audit: ",checks," checks, ",failures," failures")
	quit(failures)