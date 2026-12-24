extends SceneTree
# Production expedition generation and native attack masks. The measured
# landed-hit counts exclude enemy movement/guarding: a controlled workload
# with the real weapon condition, damage, armor wear, and death paths.
const Bones=preload("res://skeleton_enemy.gd")
const Kind=preload("res://enemy_kind.gd")
const Cut=preload("res://blade.gd")
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
var baseline:bool="--baseline" in OS.get_cmdline_user_args()
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func freeze(stage)->void:
	stage.set_process(false)
	stage.set_physics_process(false)
func sample(grade:String)->int:
	for seed_value in range(12000):
		var data:=Bones.roll(seed_value,4)
		var look:Dictionary=data.look
		if data.shield!="":continue
		var body:bool=look.chest!="" or look.mail_layer!="" or look.padding_layer!=""
		var head:bool=look.head!="" or look.coif_layer!=""
		match grade:
			"bare":
				if not body and not head:return seed_value
			"helmet":
				if not body and look.head!="" and look.coif_layer=="":return seed_value
			"plate":
				if look.chest!="" and look.mail_layer!="" and look.padding_layer!="" and look.head!="" and float(data.condition.get("chestplate",0.))>.22:return seed_value
	return -1
func make_actor(stage,id:String,seed_value:int,at:Vector2):
	var d=stage.Devil.new()
	d.pos=at
	stage._configure_enemy(d,id,seed_value if id=="skeleton" else null,4)
	d.max_hp*=1.+.09*stage.depth
	d.hp=d.max_hp
	d.mode="idle"
	stage.enemies.assign([d])
	return d
func trace_contact(stage,d,weapon:String,axis:Vector2,at:Vector2,phase:float)->bool:
	stage.player=at
	stage.direction=axis
	stage.hold_direction=axis
	stage.swing_id+=1
	stage.swing_duration=Cut.attack_duration(weapon,false)
	stage.swing=Cut.release_time(weapon)*phase
	stage.attack_pose_hold=true
	stage.swing_alt=false
	stage.cut=Cut.THRUST if weapon=="spear" else 0
	stage.strike_condition_id=stage.swing_id
	stage.strike_condition_weapon=weapon
	stage.strike_condition_factor=stage.inventory.weapon_multiplier(weapon)
	stage.painting.trace_headless()
	if stage.painting.touched.get(d,-1)!=stage.swing_id:return false
	if weapon=="sword":
		var zone:Vector2i=stage.painting.sword_touched.get(d,Vector2i(-1,Rig.SwordZone.NONE))
		if zone.x!=stage.swing_id or zone.y!=Rig.SwordZone.BODY:return false
	return true
func hit(stage,d,weapon:String,preferred:Dictionary)->Dictionary:
	# Bypass the AI only, not the native weapon/actor intersection or damage.
	d.mode="idle"
	d.hurt=0.
	d.velocity=Vector2.ZERO
	d.hit_stun=0.
	stage.mace_hit_cooldown=0.
	if not preferred.is_empty():
		d.pos=preferred.foot
		if trace_contact(stage,d,weapon,preferred.axis,preferred.player,preferred.phase):
			stage._sweep()
			return preferred
	var feet:Array=[d.pos]
	feet.append_array(stage.plan.rooms)
	for foot:Vector2 in feet:
		foot=foot.snapped(Vector2(2,2))
		if stage._resolve(foot,d.radius).distance_to(foot)>.5:continue
		d.pos=foot
		for heading in range(8):
			var axis:=Vector2.from_angle(heading*PI/4.)
			for dist:float in ([40.,50.,60.,70.,80.,90.] if weapon=="spear" else [25.,33.,42.,50.,58.,66.]):
				var at:Vector2=(foot-axis*dist).snapped(Vector2(2,2))
				if stage._resolve_player(at).distance_to(at)>.5 or not stage._clear_path(at,foot):continue
				for phase:float in [.64,.52,.38]:
					if not trace_contact(stage,d,weapon,axis,at,phase):continue
					stage._sweep()
					return {"foot":foot,"player":at,"axis":axis,"phase":phase}
	return {}
func measure(stage,kind:String,grade:String,weapon:String,at:Vector2)->Dictionary:
	var d=make_actor(stage,kind,sample(grade) if kind=="skeleton" else 0,at)
	stage.inventory.body.right_arm=weapon
	stage.inventory.body.left_arm=""
	stage.inventory.set_condition(weapon,1.,false)
	var first:=0.
	var armor_before:Dictionary=d.skeleton_data.get("condition",{}).duplicate(true)
	var strikes:=0
	var pose:Dictionary={}
	while d.hp>0. and strikes<25:
		var before:float=d.hp
		pose=hit(stage,d,weapon,pose)
		if pose.is_empty() or d.hp>=before:break
		if strikes==0:
			first=before-d.hp
			if kind=="skeleton" and grade!="bare":
				check(d.skeleton_data.condition!=armor_before,"Live armor condition decreases on landed hit")
		strikes+=1
	check(d.hp<=0. and d.mode=="dead","Actual native "+weapon+" contacts defeat "+kind+" "+grade)
	var result:Dictionary={"hits":strikes,"hp":d.max_hp,"first_damage":first,"attack_seconds":float(strikes)*Cut.attack_duration(weapon,false)}
	print(kind," ",grade," ",weapon,": ",result)
	return result
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://skeleton-balance-test"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	demo.set_process(false)
	var natural_id:=""
	for depth:int in [3,4,5]:
		demo._enter_floor(depth)
		var stage=demo.stage
		freeze(stage)
		var skeleton_count:=0
		for id:String in stage.actor_by_id:
			var d=stage.actor_by_id[id]
			if d.creature!="skeleton":continue
			skeleton_count+=1
			var scaled:float=Kind.profile("skeleton").hp*(1.+.09*depth)
			check(Bones.modular(d) and is_equal_approx(d.max_hp,scaled) and is_equal_approx(d.hp,scaled),"Real generated middle floor skeleton receives scaled profile")
			check(d.mode=="dormant","Natural skeleton remains a dormant heap")
			check(d.max_hp>Kind.profile("small_demon").hp*(1.+.09*depth) and d.max_hp<7.*(1.+.09*depth),"Skeleton remains medium between Small Demon and dragon")
		check(skeleton_count>0,"Middle floor contains natural skeletons")
	# Controlled live hit-count comparison on actual Floor 5 geometry,
	# using unchanged deterministic equipment rolls and native body masks.
	demo._enter_floor(4)
	var stage=demo.stage
	freeze(stage)
	var at:Vector2=stage.plan.rooms[0]
	for id:String in stage.actor_by_id:
		if stage.actor_by_id[id].creature=="skeleton":
			natural_id=id
			at=stage.actor_by_id[id].pos
			break
	check(not natural_id.is_empty(),"Actual natural actor available")
	for grade:String in ["bare","helmet","plate"]:check(sample(grade)>=0,"Real deterministic roll covers "+grade)
	var small:=measure(stage,"small_demon","bare","sword",at)
	var bare:=measure(stage,"skeleton","bare","sword",at)
	var helmet:=measure(stage,"skeleton","helmet","sword",at)
	var plate:=measure(stage,"skeleton","plate","sword",at)
	var dragon:=measure(stage,"dragon","bare","sword",at)
	var mace:=measure(stage,"skeleton","bare","mace",at)
	var spear:=measure(stage,"skeleton","bare","spear",at)
	check(is_equal_approx(bare.first_damage,small.first_damage) and is_equal_approx(bare.first_damage,dragon.first_damage),"Bare body damage is shared with demons and dragon")
	check(helmet.first_damage<bare.first_damage and plate.first_damage<helmet.first_damage,"Armored skeletons retain meaningful mitigation")
	check(bare.hits>small.hits and helmet.hits>=bare.hits and plate.hits>helmet.hits,"Medium skeleton and armor hit counts are ordered")
	check(bare.hits<dragon.hits and mace.hits<bare.hits and spear.hits<=mace.hits,"Heavy weapons remain effective; dragons tougher than bare skeleton")
	if not baseline:
		check(bare.hits<=5 and helmet.hits<=6 and plate.hits<=9,"Moderate hit budget, including rare plate")
		check(mace.hits<=4 and spear.hits<=3,"Moderate ordinary mace and spear hit budget")
	# The real run's unmodified natural actor records serialize independently.
	if not baseline:
		demo._enter_floor(5)
		freeze(demo.stage)
		demo._enter_floor(4,"resume")
		stage=demo.stage
		freeze(stage)
		var natural=stage.actor_by_id[natural_id]
		var hp_before:float=natural.max_hp*.37
		natural.hp=hp_before
		var other_ids:Array=[]
		for id:String in stage.actor_by_id:
			if id!=natural_id and stage.actor_by_id[id].creature=="skeleton":
				other_ids.append(id)
		check(other_ids.size()>=2,"Actual floor supplies another full and defeated skeleton")
		var full_id:String=other_ids[0]
		var dead_id:String=other_ids[1]
		stage.actor_by_id[full_id].hp=stage.actor_by_id[full_id].max_hp
		stage.actor_by_id[dead_id].hp=0.
		var demon_id:=""
		for id:String in stage.actor_by_id:
			if stage.actor_by_id[id].creature=="small_demon":
				demon_id=id
				break
		var demon_hp:float=stage.actor_by_id[demon_id].max_hp*.43
		stage.actor_by_id[demon_id].hp=demon_hp
		check(demo.checkpoint(),"Save current wounded, full and defeated skeletons")
		var slot:int=demo.run.slot
		var saved:Dictionary=demo.store.load_slot(slot)
		var record:Dictionary=saved.floors[4].enemies[natural_id]
		check(is_equal_approx(float(record.get("skeleton_max_hp",0.)),natural.max_hp) and is_equal_approx(float(record.hp),hp_before),"Current slot saves max and wounded HP")
		# Emulate the pre-balance save lacking the optional max field.
		record.erase("skeleton_max_hp")
		record.hp=4.5*(1.+.09*4)*.37
		var old_full:Dictionary=saved.floors[4].enemies[full_id]
		old_full.erase("skeleton_max_hp")
		old_full.hp=4.5*(1.+.09*4)
		var old_dead:Dictionary=saved.floors[4].enemies[dead_id]
		old_dead.erase("skeleton_max_hp")
		var old_corpse:Dictionary=saved.floors[4].corpses["corpse_"+dead_id].duplicate(true)
		var old_gear:Dictionary=record.skeleton_data.duplicate(true)
		check(demo.store.save_run(saved)==OK,"Write realistic pre-balance saved health")
		demo._resume_slot(slot)
		stage=demo.stage
		freeze(stage)
		natural=stage.actor_by_id[natural_id]
		check(is_equal_approx(natural.hp,hp_before) and natural.hp<=natural.max_hp and natural.skeleton_data==old_gear,"Old wounded skeleton migrates proportionally without altering gear")
		check(is_equal_approx(stage.actor_by_id[full_id].hp,stage.actor_by_id[full_id].max_hp),"Legacy full-health actor receives new cap")
		check(not stage.actor_by_id.has(dead_id) and stage.floor_state.corpses["corpse_"+dead_id]==old_corpse,"Legacy dead actor and existing loot remain exactly untouched")
		check(is_equal_approx(stage.actor_by_id[demon_id].hp,demon_hp) and not stage.floor_state.enemies[demon_id].has("skeleton_max_hp"),"Other enemy health and record are unaffected by migration")
		check(demo.checkpoint(),"Checkpoint migrated save")
		demo._resume_slot(slot)
		stage=demo.stage
		freeze(stage)
		natural=stage.actor_by_id[natural_id]
		check(is_equal_approx(natural.hp,hp_before),"Repeated resume does not rescale again")
		natural.hp=0.
		check(demo.checkpoint(),"Save defeated skeleton")
		var dead:Dictionary=demo.store.load_slot(slot)
		check(dead.floors[4].enemies[natural_id].hp<=0. and dead.floors[4].corpses.has("corpse_"+natural_id),"Dead actor and actual equipment loot persist")
		demo._resume_slot(slot)
		check(not demo.stage.actor_by_id.has(natural_id) and demo.stage.floor_state.corpses.has("corpse_"+natural_id),"Defeated skeleton never resurrects on migration")
		stage=demo.stage
		freeze(stage)
		var before:int=stage.enemies.size()
		stage.spawn_random("skeleton",true)
		check(stage.enemies.size()==before+1 and Bones.modular(stage.enemies[-1]) and is_equal_approx(stage.enemies[-1].hp,3.25),"Actual expedition admin spawn has new unscaled health")
		check(is_equal_approx(Bones.restored_health({"hp":4.5},3.25,1.),3.25),"Unscaled legacy save full health converts")
		flow.open_destination("dungeon")
		await process_frame
		var arena=flow.active
		freeze(arena)
		arena.enemies.clear()
		arena.spawn_random("skeleton",true)
		check(arena.enemies.size()==1 and not Bones.modular(arena.enemies[0]) and is_equal_approx(arena.enemies[0].hp,3.25),"Actual Dungeon Demo fixed-atlas debug spawn shares new cap")
	print("Skeleton balance: ",checks," checks, ",failures," failures")
	quit(failures)
