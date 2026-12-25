extends SceneTree
const G=preload("res://tools/enemy_guard_geometry_fixtures.gd")
const K=preload("res://enemy_kind.gd")
const Tongue=preload("res://toad_tongue.gd")
const B=preload("res://bandit_enemy.gd")
const S=preload("res://skeleton_enemy.gd")
var game
var checks:=0
var failures:=0
var capture_replay:=false
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless" or not capture_replay:return
	var old_mode:int=game.process_mode
	game.process_mode=Node.PROCESS_MODE_DISABLED
	game.settings.global_light=.65;game.barrier_shown=game.barrier;game.hud._process(.15);game._process(0.);game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual game capture "+name)
	game.process_mode=old_mode;game.set_physics_process(false);game.set_process(false)
func setup(center:Vector2,kind:String,at:Vector2,item:="buckler",seed_value:Variant=null):
	game.player=center;game.enemies.clear();game.guard=true;game.guard_age=.5;game.barrier=100.;game.broken=0.;game.shield_lock=0.;game.hp=100;game.invulnerable=0.;game.impulse=Vector2.ZERO;game.parry=0.
	game.inventory.body.left_arm=item;game.inventory.body.right_arm="sword"
	game.inventory.set_condition(item,1.,false);game.painting.sparks.clear();game.injury=0.;game.freeze=0.;game.flash=0.
	var d=game.Devil.new();game._configure_enemy(d,kind,seed_value,4);d.pos=at;d.strike=d.pos.direction_to(center);d.cooldown=0.;game.enemies.append(d)
	return d
func explicit_witnesses(center:Vector2)->void:
	# Reproduced using the stock arena geometry; the tongue or steel meets
	# actual buckler pixels even though the narrow centre ray misses.
	var d=setup(center,"giant_toad",center+Vector2(70,0))
	game.direction=Vector2.RIGHT.rotated(-1.5);d.tongue_aim=center+Vector2(-31.819805,-31.819805);d.strike=d.pos.direction_to(d.tongue_aim);d.mode="wind";d.timer=.001
	check(game._contact_distance(Vector2.RIGHT,d.radius)==0. and Tongue.contact(game,d,center).height==24.,"Toad displaced committed ray genuinely intercepts the off-axis guard")
	game._devil(d,1./60.)
	check(game.hp==100 and d.mode=="stagger" and is_equal_approx(game.barrier,66.) and is_equal_approx(game.inventory.condition_of("buckler"),.928),"Actual toad strike consumes ordinary guard, not HP")
	await capture("kg-toad-off-axis-shield.png")
	d=setup(center,"bandit",center+Vector2(38,0),"buckler",1)
	game.direction=Vector2.RIGHT.rotated(-1.5);d.strike=Vector2.LEFT;d.bandit_data.face=d.strike;d.mode="wind";d.timer=float(d.bandit_data.wind_duration)*.31;d.bandit_data.last_frame=6;d.bandit_data.attack_hit=false
	check(game._contact_distance(Vector2.RIGHT,d.radius)==0.,"Bandit visible steel fixture is outside centre-ray guard")
	game._devil(d,.05)
	check(game.hp==100 and d.mode=="stagger" and is_equal_approx(game.barrier,66.) and int(d.bandit_data.hits)==1,"Real sword frame intercepts shield once, no HP loss")
	await capture("kg-bandit-off-axis-shield.png")
	# Same physical weapon behind the guard may not acquire a witness.
	d=setup(center,"bandit",center+Vector2(38,0),"buckler",1)
	game.direction=Vector2.LEFT;d.strike=Vector2.LEFT;d.bandit_data.face=d.strike;d.mode="wind";d.timer=float(d.bandit_data.wind_duration)*.31;d.bandit_data.last_frame=6;d.bandit_data.attack_hit=false
	game._devil(d,.05)
	check(game.barrier==100. and d.mode!="stagger","Rear weapon never gains front guard immunity")
	# Terrain between the toad and target prevents even a ray witness.
	d=setup(center,"giant_toad",center+Vector2(70,0))
	game.direction=Vector2.RIGHT;d.tongue_aim=center;d.strike=Vector2.LEFT;d.mode="wind";d.timer=.001
	game.walls=game.walls.duplicate();game.walls.append(Rect2(center+Vector2(34,-18),Vector2(5,36)))
	game._devil(d,1./60.)
	check(game.hp==100 and game.barrier==100. and d.mode=="recover","Tongue cannot intercept through solid partition")
	game.walls.pop_back()
func special_front_rear(center:Vector2)->void:
	# Fixed authored body-contact families, actual motion and both directions.
	# Distinct swarm, magic and native tongue semantics have separate suites.
	for kind:String in ["dragon","penitent","skeleton","stag"]:
		for front in [true,false]:
			var radius:float=80. if kind in ["dragon","penitent","stag"] else 50.
			var d=setup(center,kind,center+Vector2(radius,0),"shield")
			game.direction=Vector2.RIGHT if front else Vector2.LEFT
			d.mode="idle";d.cooldown=0.
			var done:=false
			for tick in 160:
				game._devil(d,1./60.)
				if d.mode in ["stagger","recover"]:done=true;break
			check(done and (game.hp==100 and game.barrier<100. and d.mode=="stagger" if front else game.hp<100 and game.barrier==100.),kind+" actual committed "+("front guard" if front else "rear hit"))
func _initialize()->void:run.call_deferred()
func special_visual_tracking(center:Vector2)->void:
	# The rear bear swipe and defensive stag charge use different attack
	# clocks. Confirm native limb tracking independently of first strikes.
	for key:String in ["bear_second","stag","dragon"]:
		var witnessed:=0;var bypasses:=0;var count:=0
		for h in ([0,4] if key=="dragon" else range(8)):
			var axis:=Vector2.from_angle(h*TAU/8.)
			for distance:float in ([70.,85.,100.] if key=="dragon" else [50.,62.,76.]):
				var id:="bear" if key=="bear_second" else key
				var d=setup(center,id,center+axis*distance)
				if not game._actor_position_clear(d.pos,d.radius) or not game._clear_path(d.pos,center):continue
				d.strike=-axis
				if id=="bear":d.mode="recover";d.timer=K.profile(id).recover;d.bear_followup=true
				else:d.mode="wind";d.timer=game.BITE_WIND if id=="dragon" else float(K.profile(id).wind)
				var saw:=false
				for tick in 95:
					var frame:=0
					if id=="dragon":
						if d.mode not in ["wind","lunge"]:break
						frame=clampi(game.painting.dragon_frame(d)/16-60,0,15)
					elif id=="bear":
						if d.mode!="recover" or not d.bear_followup:break
						frame=clampi(floori(K.strike_recovery_phase(K.profile(id),float(K.profile(id).recover)-d.timer)*12.),5,9)
					else:
						if d.mode!="wind":break
						frame=clampi(floori((1.-d.timer/float(K.profile(id).wind))*12.),0,12)
					var aim:Vector2=d.pos+G.offset(key,d.strike,frame)-(game.player-Vector2(0,34.))
					if aim.length()>9.:game.direction=aim.normalized()
					if frame>=(12 if id=="dragon" else 7 if id=="bear" else 4) and G.witness(game,d,key,maxi(0,frame-1),frame,5.).is_finite():saw=true
					game._devil(d,1./60.)
				count+=1
				if key=="bear_second" and h==1 and distance==50.:
					check(game.hp==100 and d.mode=="stagger" and not d.bear_followup and is_equal_approx(game.barrier,66.) and is_equal_approx(game.inventory.condition_of("buckler"),.928),"Actual opposite paw guard consumes exactly one ordinary block")
					await capture("kg-bear-second-paw-shield.png")
				if saw:witnessed+=1
				if saw and game.hp<100:
					bypasses+=1
					print("SPECIAL BYPASS ",key," heading=",h," range=",distance)
		print(key," checked=",count," witnessed=",witnessed," early visual guard then damage=",bypasses)
		check(count>0 and bypasses==0,key+" independently timed contact tracking")
	# Modular skeletons use weapon-dependent reach and ordinary shield path.
	for item:String in ["sword","spear","mace","battle_axe"]:
		var seed0:=-1
		for i in 2000:
			if S.roll(i,4).weapon==item:seed0=i;break
		var ok:=seed0>=0
		for front in [true,false]:
			var d=setup(center,"skeleton",center+Vector2(float(S.REACHES[item])+5.,0),"shield",seed0)
			d.mode="idle";game.direction=Vector2.RIGHT if front else Vector2.LEFT
			for tick in 160:
				game._devil(d,1./60.)
				if d.mode in ["stagger","recover"]:break
			ok=ok and (game.hp==100 and game.barrier<100. if front else game.hp<100 and game.barrier==100.)
		check(ok,"Modular skeleton "+item+" frontal/rear guard")

func replay_captures(center:Vector2)->void:
	# Render fresh actual impacts after all deterministic simulation checks.
	# A graphical viewport can process input/focus during a frame boundary;
	# never let that asynchronous activity contaminate the attack matrix.
	var d=setup(center,"giant_toad",center+Vector2(70,0))
	game.direction=Vector2.RIGHT.rotated(-1.5);d.tongue_aim=center+Vector2(-31.819805,-31.819805);d.strike=d.pos.direction_to(d.tongue_aim);d.mode="wind";d.timer=.001
	game._devil(d,1./60.)
	await capture("kg-toad-off-axis-shield.png")
	d=setup(center,"bandit",center+Vector2(38,0),"buckler",1)
	game.direction=Vector2.RIGHT.rotated(-1.5);d.strike=Vector2.LEFT;d.bandit_data.face=d.strike;d.mode="wind";d.timer=float(d.bandit_data.wind_duration)*.31;d.bandit_data.last_frame=6;d.bandit_data.attack_hit=false
	game._devil(d,.05)
	await capture("kg-bandit-off-axis-shield.png")
	for key:String in ["bear_second","drake"]:
		var id:="bear" if key=="bear_second" else key
		var axis:=Vector2.from_angle(PI/4.) if id=="bear" else Vector2.RIGHT
		d=setup(center,id,center+axis*(50. if id=="bear" else 65.))
		var p:=K.profile(id)
		d.mode="recover" if id=="bear" else "wind";d.timer=p.recover if id=="bear" else p.wind;d.bear_followup=id=="bear"
		for tick in 95:
			if d.mode=="stagger":break
			var frame:=clampi(floori(K.strike_recovery_phase(p,float(p.recover)-d.timer)*12.),5,9) if id=="bear" else clampi(floori((1.-d.timer/float(p.wind))*float(p.contact_phase)*30.),0,16)
			var aim:Vector2=d.pos+G.offset(key,d.strike,frame)-(game.player-Vector2(0,34.))
			if aim.length()>9.:game.direction=aim.normalized()
			game._devil(d,1./60.)
		await capture("kg-bear-second-paw-shield.png" if id=="bear" else "kg-drake-off-axis-shield.png")

func run()->void:
	change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
	current_scene.open_destination("dungeon");await process_frame
	game=current_scene.active;game.set_physics_process(false);game.set_process(false)
	game.settings.godmode=false;game.settings.enemy_attack=1.;game.settings.enemy_speed=1.;game.phase=game.Phase.FIGHT
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.accessories.clear();game.inventory.body.left_arm="buckler";game.inventory.body.right_arm="sword"
	var center:=Vector2(842,328)
	await explicit_witnesses(center)
	special_front_rear(center)
	special_visual_tracking(center)
	game.inventory.body.left_arm="buckler";game.inventory.body.right_arm="sword"
	for key:String in G.DATA:
		if key in ["bear_second","stag","dragon"]:continue
		var id:=key.split("_")[0] if key.begins_with("wolf_") or key.begins_with("dog_") else key
		var p:=K.profile(id) if not K.canid(id) else K.canine_attack_profile(id,key.ends_with("leap"))
		var top:=floori(float(p.contact_phase)*G.DATA[key].size())
		var checked:=0;var misses:=0;var witnessed:=0;var examples:=[]
		for h in 8:
			var axis:=Vector2.from_angle(h*TAU/8.)
			for distance:float in [float(p.contact)-5.,float(p.contact)+5.,float(p.trigger)-2.]:
				game.player=center;game.enemies.clear()
				var d=game.Devil.new();game._configure_enemy(d,id);d.pos=center+axis*distance
				if not game._actor_position_clear(d.pos,d.radius) or not game._clear_path(d.pos,center):continue
				game.enemies.append(d);d.mode="wind";d.strike=-axis;d.timer=p.wind;d.cooldown=0.;d.canid_leap=key.ends_with("leap")
				game.hp=100;game.injury=0.;game.freeze=0.;game.flash=0.;game.invulnerable=0.;game.impulse=Vector2.ZERO;game.guard=true;game.guard_age=.5;game.barrier=100.;game.broken=0.;game.shield_lock=0.;game.inventory.set_condition("buckler",1.,false)
				var witness:=false;var witness_at:=0
				while d.mode=="wind":
					var frame:=clampi(floori((1.-d.timer/float(p.wind))*float(p.contact_phase)*G.DATA[key].size()),0,top)
					var aim:Vector2=d.pos+G.offset(key,d.strike,frame)-(game.player-Vector2(0,34.))
					if aim.length()>9.:game.direction=aim.normalized()
					if frame>=top-2 and G.witness(game,d,key,maxi(top-3,frame-1),frame,5.).is_finite():witness=true;witness_at=frame
					game._devil(d,1./60.)
				checked+=1
				if witness:witnessed+=1
				if key=="drake" and h in [0,4] and distance in [65.,75.]:
					check(game.hp==100 and d.mode=="stagger" and is_equal_approx(game.barrier,66.),"Drake visible moving jaw intercepted / heading %d / %s"%[h,distance])
					if h==0 and distance==65.:await capture("kg-drake-off-axis-shield.png")
				if (witness or key=="drake" and h in [0,4] and distance in [65.,75.]) and game.hp<100:
					misses+=1;examples.append([h,distance,witness_at,game.hp])
		check(checked>=23 and misses==0 and (key=="drake" or witnessed>0),key+" projected native attack tracking: %d / %d witnessed, %d bypasses %s"%[checked,witnessed,misses,examples])
		print(key," checked=",checked," witnessed=",witnessed," early visual guard then damage=",misses)
	if DisplayServer.get_name()!="headless":
		capture_replay=true
		await replay_captures(center)
	print("Enemy guard contact audit: ",checks," checks, ",failures," failures")
	quit(failures)
