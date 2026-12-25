extends SceneTree
# Exact production arena and Game Demo attack phases with native Leap art,
# real swept collision, shield contact, landed recovery and save state.
const Kind=preload("res://enemy_kind.gd")
const Canid=preload("res://canid_tactics.gd")
const DT:=1./60.
var game
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
func frame(d,dt:=DT)->void:
	game.wolf_pack.prepare(game,dt)
	game._devil(d,dt)
	game.invulnerable=maxf(0.,game.invulnerable-dt)
	game.clock+=dt
func spawn(id:String,at:Vector2):
	game.enemies.clear()
	var d=game.Devil.new();d.pos=at;game._configure_enemy(d,id);d.cooldown=0.;game.enemies.append(d)
	return d
func prep(center:Vector2)->void:
	game.player=center;game.direction=Vector2.RIGHT;game.hp=100.;game.invulnerable=0.;game.guard=false;game.guard_age=0.;game.velocity=Vector2.ZERO;game.impulse=Vector2.ZERO
	game.shield_lock=0.;game.broken=0.;game.barrier=100.
	# Each independent encounter starts clean; never present the previous
	# test injury/impact overlay as if the next animal already bit.
	game.injury=0.;game.flash=0.;game.parry=0.;game.freeze=0.
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.accessories.clear()
	game.inventory.body.under="tunic"
	game.inventory.body.left_arm="torch"
	game.inventory.set_condition("torch",1.,false)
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
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	game._process(0.);game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual visible "+name)
func shadow_ok(d)->bool:
	var info:Dictionary=game.painting.enemy_shadow_pose(d)
	var model:Dictionary=game.SHADOW_VOXELS.get_meta("models")[Kind.family(d.creature)+"_actions"]
	game._bind_actor_shadows()
	var slots:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
	return int(info.frame)>=88 and int(info.frame)<100 and slots[game.enemies.find(d)]==int(model.first)+int(info.frame)-44+1
func seek_wind(d,max_ticks:=150)->bool:
	for i in max_ticks:
		frame(d)
		if d.mode=="wind":return true
	return false
func check_approach(id:String,center:Vector2,axis:Vector2,show:bool)->void:
	prep(center)
	var profile:=Kind.canine_attack_profile(id,true)
	var distance:float=float(profile.trigger)-2.
	var d=spawn(id,center+axis*distance)
	d.tactic_seed=7
	frame(d)
	check(d.mode=="idle" and d.canid_pose in ["Bow","Play"] and game.hp==100.,id+" initial warning remains stationary and non-damaging")
	if not seek_wind(d):check(false,id+" commits actual far approach");return
	check(d.canid_leap and game.painting.creature_pose(d).clip=="Leap" and d.strike.dot(-axis)>.999,id+" commits native leap from outside ground bite distance")
	var begin:Vector2=d.pos
	var before_contact:float=game.hp
	var planted:=true;var flight:=false;var legal:=true;var native:=true;var shown:=false
	for i in 100:
		if d.mode!="wind":break
		frame(d)
		if d.mode=="wind":
			var phase:=Canid.wind_phase(profile,d.timer)
			if phase<Canid.LAUNCH_PHASE-.0001 and d.pos.distance_to(begin)>.05:planted=false
			if phase>Canid.LAUNCH_PHASE and d.pos.distance_to(begin)>5.:
				flight=true
				native=native and shadow_ok(d)
				if show and not shown and phase>=.48:
					await capture("canid-"+id+"-flight-game.png")
					shown=true
			if game.hp!=before_contact:legal=false
		if not game._actor_position_clear(d.pos,d.radius) or absf((d.pos-begin).cross(axis))>.25 or d.pos.distance_to(center)<d.radius+11.-.05:legal=false
	check(planted and flight and native,id+" crouch planted, actual airborne advance and registered native shadow")
	check(legal and d.mode=="recover" and game.hp<before_contact,id+" hits once at actual authored contact, without body crossing or terrain violation")
	var contact:Vector2=d.pos
	var hp:float=game.hp
	var landed:=false;var after_landing:=Vector2.INF
	for i in 90:
		if d.mode!="recover":break
		frame(d)
		if d.mode=="recover" and Canid.recovery_phase(profile,d.timer)>=Canid.LAND_PHASE:
			if not landed:after_landing=d.pos;landed=true
			elif d.pos.distance_to(after_landing)>.05:legal=false
		if d.pos.distance_to(center)<d.radius+11.-.05 or not game._actor_position_clear(d.pos,d.radius):legal=false
	check(landed and contact.distance_to(d.pos)>2. and legal and game.hp==hp,id+" completes real forward flight then stationary landing; no repeat damage")
	for i in 120:
		if d.mode=="wind":break
		frame(d)
	check(d.mode=="wind" and not d.canid_leap and game.painting.creature_pose(d).clip=="Strike",id+" close follow-up remains a grounded bite")
	# A separated target re-arms a genuine leap without requiring it to
	# leave the whole hunting circle or re-roll a new animal.
	d.mode="idle";d.cooldown=0.;d.timer=0.;d.canid_warn_left=0.;d.landing_time=0.;d.canid_leap_ready=false
	game.player=d.pos-axis*distance
	if not game._actor_position_clear(game.player,11.) or not game._clear_path(d.pos,game.player,d.radius):
		game.player=center;d.pos=center+axis*distance
	frame(d)
	check(d.mode=="wind" and d.canid_leap,id+" re-arms a pounce from the next attacking approach")
	print(id," leap start ",distance," contact gap ",snappedf(contact.distance_to(center),.01)," wind travel ",snappedf(begin.distance_to(contact),.01))
func terrain_and_guard(id:String,center:Vector2)->void:
	# The authored arena wall array is constant; use an isolated mutable
	# copy for a deterministic grazing/introduced-obstacle falsifier.
	game.walls=game.walls.duplicate()
	prep(center)
	var profile:=Kind.canine_attack_profile(id,true)
	var distance:float=float(profile.trigger)-2.
	var d=spawn(id,center+Vector2.RIGHT*distance);d.canid_warn_left=0.
	# Center ray grazes a real obstacle while the wider body cannot pass.
	var grazing:=Rect2(center+Vector2(distance*.5-5.,4.),Vector2(10.,12.))
	game.walls.append(grazing)
	check(game._clear_path(d.pos,center) and not game._clear_path(d.pos,center,d.radius),id+" physical body-clearance falsifier")
	frame(d)
	check(d.mode!="wind" and not d.canid_leap,id+" cannot commit a pounce through a blocked body path")
	game.walls.erase(grazing)
	# If scenery becomes blocked after commit, the actual flight stops
	# before the new wall. Center ray and bite do not pass through it.
	d.pos=center+Vector2.RIGHT*distance;d.mode="idle";d.cooldown=0.;d.canid_leap_ready=true
	frame(d)
	check(d.mode=="wind" and d.canid_leap,id+" real leap begins before obstruction")
	var wall:=Rect2(center+Vector2(distance*.47-3.,-18.),Vector2(6.,36.))
	game.walls.append(wall)
	for i in 75:
		if d.mode!="wind" and d.mode!="recover":break
		frame(d)
	check(game.hp==100. and d.pos.x>=wall.end.x+d.radius-.1 and game._actor_position_clear(d.pos,d.radius),id+" committed flight stops at obstacle with no tunnelling or bite")
	game.walls.erase(wall)
	# A moving target cannot cause the airborne attacker to turn/hit it
	# somewhere else. This is a genuine miss, not aimed interpolation.
	prep(center);d=spawn(id,center+Vector2.RIGHT*distance);d.canid_warn_left=0.;frame(d)
	var original:Vector2=d.strike
	game.player=center+Vector2.DOWN*68.
	var y:float=d.pos.y
	for i in 60:
		if d.mode!="wind":break
		frame(d)
	check(d.strike==original and absf(d.pos.y-y)<.05 and game.hp==100.,id+" sidestep evades committed non-homing leap")
	# Frontal shield actually intercepts the bite at its real reticle;
	# no damage, shield wears, no forward flight after block, native landing.
	prep(center);d=spawn(id,center+Vector2.RIGHT*distance);d.canid_warn_left=0.
	game.inventory.body.left_arm="shield";game.inventory.body.right_arm="sword"
	game.inventory.set_condition("shield",1.,false);game.guard=true;game.guard_age=.40;game.direction=Vector2.RIGHT;game.barrier=game.guard_capacity("shield")
	var barrier:float=game.barrier
	frame(d)
	for i in 70:
		if d.mode!="wind":break
		frame(d)
	check(d.mode=="stagger" and game.hp==100. and game.barrier<barrier and game.inventory.condition_of("shield")<1.,id+" native airborne bite uses normal shield block and wear")
	check(d.landing_time>0. and d.landing_phase>=Canid.CONTACT_PHASE and game.painting.creature_pose(d).clip=="Leap" and shadow_ok(d),id+" shield rebound retains the just-contacted airborne silhouette and shadow")
	if d.landing_time>0.:
		await capture("canid-"+id+"-blocked-landing-game.png")
	var block:Vector2=d.pos
	for i in 18:frame(d)
	check(d.landing_time<=0. and d.pos.x>=block.x-.1 and game.hp==100.,id+" blocked landing settles and recoils away, never hits again")
	# A shield bash can intercept an animal even before its authored
	# bite frame. Use the actual guard silhouette contact and impulse.
	prep(center);d=spawn(id,center+Vector2.RIGHT*distance);d.canid_warn_left=0.;frame(d)
	for i in 45:
		if d.mode!="wind" or Canid.wind_phase(profile,d.timer)>=.46:break
		frame(d)
	var airborne:=Canid.interrupted_phase(d)
	game.player=d.pos-Vector2.RIGHT*45.
	game.direction=Vector2.RIGHT;game.inventory.body.left_arm="shield";game.inventory.body.right_arm="sword"
	game.inventory.set_condition("shield",1.,false);game.stamina=100.
	var foe_hp:float=d.hp
	game._begin_bash();game._bash_contacts()
	check(airborne>=Canid.LAUNCH_PHASE and d.mode=="stagger" and is_equal_approx(d.landing_phase,airborne) and d.landing_time>0. and d.hp==foe_hp and game.painting.creature_pose(d).clip=="Leap",id+" actual shield bash preserves airborne descent, knockback and no damage")
	game._cancel_bash()
func save_roundtrip()->void:
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://canid-leap-roundtrip";demo.seed_text="42";demo._start_run();demo._enter_floor(0)
	await process_frame
	game=demo.stage;game.set_physics_process(false);game.set_process(false)
	game.spawn_random("dog_blond",true)
	var dogs:Array=game.enemies.filter(func(e):return e.creature=="dog_blond")
	check(dogs.size()==1,"Actual expedition spawns the dog variant")
	if dogs.is_empty():return
	var d=dogs[0]
	var id:Variant=game.actor_by_id.find_key(d)
	d.canid_leap_ready=false;d.canid_leap=true;d.mode="recover";d.strike=Vector2.RIGHT;d.timer=.34
	d.landing_time=Canid.landing_remaining(Kind.combat_profile(d),d.timer,1.);d.canid_warn_left=0.
	var timer:float=d.timer;var landing:float=d.landing_time;var foot:Vector2=d.pos
	check(demo.checkpoint(),"Actual midflight save checkpoint")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	game=demo.stage;game.set_physics_process(false);game.set_process(false)
	check(game.actor_by_id.has(id),"Actual saved dog restored")
	if not game.actor_by_id.has(id):return
	d=game.actor_by_id[id]
	check(d.mode=="recover" and d.canid_leap and not d.canid_leap_ready and d.strike==Vector2.RIGHT and d.pos==foot and is_equal_approx(d.timer,timer) and is_equal_approx(d.landing_time,landing),"Committed landing progress persists precisely, without losing original bearing")
	var hp:float=game.hp
	for i in 10:frame(d)
	check(game.hp==hp,"Restored already-contacted recovery cannot bite again")
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	game=current_scene.active;game.set_process(false);game.set_physics_process(false)
	game.phase=game.Phase.FIGHT;game.settings.godmode=false;game.settings.enemy_speed=1.;game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.
	game.settings.global_light=.6;game.settings.brightness=1.
	game.enemies.clear()
	var center:=center_point()
	check(center.is_finite(),"Find legal real arena for eight-direction leaps")
	if not center.is_finite():quit(1);return
	var variants=["wolf","wolf_brown","wolf_black","wolf_white","dog","dog_brown","dog_black","dog_white","dog_blond"]
	for i in variants.size():
		var id:String=variants[i]
		await check_approach(id,center,Vector2.from_angle(i*TAU/8.),id in ["wolf","dog_blond"])
	for id:String in ["wolf","dog"]:await terrain_and_guard(id,center)
	await save_roundtrip()
	print("Canid leap audit: ",checks," checks, ",failures," failures")
	quit(failures)
