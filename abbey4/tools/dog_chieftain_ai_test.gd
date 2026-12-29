extends SceneTree
## Real Abbey actor state machine, registered weapon-contact path and
## ordinary native guard/ally damage handlers. Fixed-tick choreography
## is tested independent of the detached preview or render cadence.
const Chief=preload("res://dog_chieftain.gd")
const Facing=preload("res://enemy_facing.gd")
const Party=preload("res://expedition/follower_party.gd")
const Rig=preload("res://wardrobe.gd")
const Kind=preload("res://enemy_kind.gd")
const DT:=1./60.
var g
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",what)
func frames()->void:
	await process_frame
	await process_frame
func actor(axis:=Vector2.RIGHT,gap:=110.):
	g.enemies.clear()
	g.follower_party=null
	g.player=Vector2(500.,430.)+axis*gap
	g.hp=100
	g.invulnerable=0.
	g.dodge=0.
	g.guard=false
	g.broken=0.
	g.shield_lock=0.
	g.guard_age=.5
	g.barrier=100.
	g.injury=0.
	g.freeze=0.
	g.impulse=Vector2.ZERO
	g.inventory.body.left_arm="shield"
	g.inventory.body.right_arm="sword"
	g.inventory.set_condition("shield",1.,false)
	g.inventory.set_condition("sword",1.,false)
	g.painting.touched.clear()
	g.painting.sword_touched.clear()
	g.painting.inner_touched.clear()
	g.painting.sparks.clear()
	g.walls=[]
	g.grids.clear()
	var d=g.Devil.new()
	d.pos=Vector2(500.,430.)
	g._configure_enemy(d,"dog_chieftain",23,10,2,false)
	d.cooldown=0.
	g.enemies.append(d)
	return d
func clear_attack(d,frame_rate:=60)->Dictionary:
	var hp_before:float=g.hp
	var untouched:=true
	var count:=0
	while d.mode=="wind" and count<3*frame_rate:
		g._devil(d,1./float(frame_rate))
		if d.mode=="wind":untouched=untouched and g.hp==hp_before and not d.chief_active_hit
		count+=1
	return {"no_early":untouched,"ticks":count,"hit":d.chief_active_hit,"finished":d.mode in ["recover","stagger"]}
func native_contact(gap:float,heading:Vector2,move:String)->bool:
	var d=actor(heading,gap)
	Chief._commit(d,move,heading)
	var start:Vector2=d.pos
	var result:=clear_attack(d)
	var loss:float=100.-g.hp
	var phase:float=Chief.visual(d,0.).phase
	var displacement:Vector2=d.pos-start
	var valid:bool=result.no_early and result.finished and result.hit and loss>0. and is_equal_approx(phase,Chief.CONTACT_PHASE) and displacement.dot(heading)>0. and absf(displacement.cross(heading))<.1
	# Invulnerability deliberately removed each tick: if the contact were
	# emitted a second time during recovery it would become visible.
	var hp:float=g.hp
	for i in 12:
		g.invulnerable=0.
		g._devil(d,DT)
	valid=valid and g.hp==hp
	if not valid:print("WITNESS ",move," ",heading," gap ",gap," result ",result," loss ",loss," phase ",phase," displacement ",displacement)
	return valid
func primary_strike(d)->void:
	g.direction=g.player.direction_to(d.pos)
	g.cut=0
	g.swing_id+=1
	g.painting.touched[d]=g.swing_id
	g.painting.sword_touched[d]=Vector2i(g.swing_id,Rig.SwordZone.BODY)
	g._sweep()
func run()->void:
	change_scene_to_file("res://abbey.tscn")
	await frames()
	g=current_scene
	g.set_process(false);g.set_physics_process(false)
	g.phase=g.Phase.FIGHT
	g.has_regent=false
	g.dungeon_bounds=Rect2(0,0,1200,1000)
	g.walls=[];g.voids=[];g.obstacles.clear();g.grids.clear()
	g.settings.godmode=false
	g.settings.enemy_speed=1.;g.settings.enemy_attack=1.;g.settings.enemy_recovery=1.
	var d=actor()
	check(Kind.known(d.creature) and d.radius==24. and d.max_hp==24. and d.elite,"Dedicated durable boss profile without changing ordinary bandits")
	for move in ["Smash","Stab","Dash"]:
		var duration:=Chief.preview_duration(move)
		var exact:=true
		for i in 20:
			var phase:=float(i)/20.
			exact=exact and absf(Chief.preview_phase(move,Chief.preview_age(move,phase))-phase)<.00001
		check(exact and duration>0. and absf(Chief.preview_step(move,0.))<.001,"Shared gameplay/Studio phase is invertible: "+move)
	for move in ["smash","stab"]:
		var valid:=true
		for h in 8:
			valid=native_contact(100. if move=="smash" else 160.,Vector2.from_angle(float(h)*TAU/8.),move) and valid
		check(valid,"Real "+move+" reaches all eight headings exactly once at native impact phase")
	# Prove actual choice occurs rather than only direct fixture commits.
	d=actor(Vector2.RIGHT,110.);g._devil(d,DT)
	check(d.mode=="wind" and d.chief_move=="smash" and Chief.visual(d,0.).clip=="Smash","Close attack chooses visible overhead smash")
	d=actor(Vector2.RIGHT,170.);g._devil(d,DT)
	check(d.mode=="wind" and d.chief_move=="stab" and Chief.visual(d,0.).clip=="Stab","Distant attack chooses extension thrust")
	# Commitment cannot retarget a sidestepping player midway through tell.
	d=actor(Vector2.RIGHT,130.);Chief._commit(d,"smash",Vector2.RIGHT)
	g.player=d.pos+Vector2.UP*150.
	var result:=clear_attack(d)
	check(result.hit and g.hp==100 and d.strike==Vector2.RIGHT and Facing.heading(Chief.visual(d,0.).facing)==0,"Lateral escape whiffs; locked heading survives changed target")
	d=actor(Vector2.RIGHT,145.);Chief._commit(d,"stab",Vector2.RIGHT)
	g.walls=[Rect2(d.pos+Vector2(75.,-80.),Vector2(5.,160.))]
	result=clear_attack(d)
	check(result.hit and g.hp==100 and d.pos.x<=g.walls[0].position.x-d.radius+.1 and g._actor_position_clear(d.pos,d.radius),"Committed drive and polearm cannot cross a newly intervening physical wall")
	d=actor(Vector2.RIGHT,100.);Chief._commit(d,"smash",Vector2.RIGHT);g.dodge=.3
	result=clear_attack(d)
	check(g.hp==100 and result.hit,"Jump invulnerability consumes no damage and cannot replay a missed strike")
	# Ordinary and perfect guard responses remain the real _receive path.
	for move in ["smash","stab"]:
		for behavior in ["front","perfect","rear"]:
			d=actor(Vector2.RIGHT,100. if move=="smash" else 155.)
			Chief._commit(d,move,Vector2.RIGHT)
			g.guard=true;g.direction=Vector2.RIGHT if behavior=="rear" else Vector2.LEFT
			g.guard_age=.1 if behavior=="perfect" else .5
			result=clear_attack(d)
			var good:bool=g.hp<100 and g.barrier==100. if behavior=="rear" else g.hp==100 and d.mode=="stagger" and is_equal_approx(g.barrier,92. if behavior=="perfect" else 66.) and g.inventory.condition_of("shield")<1.
			check(good,move+" actual player "+behavior+" guard behavior")
	# The drive uses a cumulative fraction, not velocity per render frame.
	for move in ["smash","stab","dash"]:
		var end_points:Array[Vector2]=[]
		for rate:int in [30,60,120]:
			d=actor(Vector2.RIGHT,300.)
			Chief._commit(d,move,Vector2.RIGHT)
			result=clear_attack(d,rate)
			end_points.append(d.pos)
		check(end_points[0].distance_to(end_points[1])<.001 and end_points[1].distance_to(end_points[2])<.001,"Exact cumulative drive independent of 30/60/120 Hz: "+move)
	# Dash is backward while the visible head/shield keep the old bearing.
	d=actor(Vector2.RIGHT,80.);d.chief_serial=2
	g._devil(d,DT)
	var start:Vector2=d.pos
	check(d.mode=="wind" and d.chief_move=="dash" and Chief.visual(d,0.).clip=="Dash","Third crowded commitment chooses a distinct backward dash")
	result=clear_attack(d)
	check(d.pos.distance_to(start+Vector2.LEFT*76.)<.1 and g.hp==100 and d.strike==Vector2.RIGHT and d.chief_dash_cooldown>0.,"Dash retains head direction, finite movement and no phantom damage")
	d=actor(Vector2.RIGHT,80.)
	Chief._commit(d,"dash",Vector2.RIGHT)
	g.walls=[Rect2(d.pos+Vector2(-56.,-100.),Vector2(10.,200.))]
	result=clear_attack(d)
	check(g._actor_position_clear(d.pos,d.radius) and d.pos.x>467. and g.hp==100,"Swept retreat stops instead of crossing a nearby wall")
	# Stalk approaches with raised guard; attacks and recovery expose it.
	d=actor(Vector2.RIGHT,185.);d.cooldown=1.
	start=d.pos
	for i in 10:g._devil(d,DT)
	check(Chief.guarding(d) and Chief.visual(d,0.).clip=="Stalk" and d.pos.x>start.x,"Near cooled-down boss stalks while actually guarding")
	var shield:float=d.chief_shield
	primary_strike(d)
	check(d.hp==d.max_hp and d.chief_shield<shield and d.mode=="stagger" and g.inventory.condition_of("sword")<1.,"Registered frontal player weapon contact spends Chieftain shield and player weapon condition")
	# Recoil, recovery, rear, and destroyed shield are openings.
	for behavior in ["recovery","rear","depleted"]:
		d=actor(Vector2.RIGHT,80.)
		d.mode="walk";d.tactic="chief_stalk";d.tactic_facing=Vector2.RIGHT;Facing.adopt(d,Vector2.RIGHT)
		if behavior=="recovery":d.mode="recover";d.timer=.5
		elif behavior=="rear":g.player=d.pos+Vector2.LEFT*80.
		else:d.chief_shield=0.
		var prior:float=d.hp
		primary_strike(d)
		check(d.hp<prior,"Registered player weapon damages Chieftain during "+behavior)
	# Companions attack through the same frontal shield state, but their
	# physical hit from behind does normal damage to the vulnerable boss.
	for front in [true,false]:
		d=actor(Vector2.RIGHT,80.)
		d.mode="walk";d.tactic="chief_stalk";d.tactic_facing=Vector2.RIGHT;Facing.adopt(d,Vector2.RIGHT)
		var origin:Vector2=d.pos+(Vector2.RIGHT if front else Vector2.LEFT)*65.
		g.apply_follower_hit(d,origin,origin.direction_to(d.pos),"sword",Rig.SwordZone.BODY)
		check(d.hp==d.max_hp and d.chief_shield<1. and d.mode=="stagger" if front else d.hp<d.max_hp and d.chief_shield==1.,"Actual companion strike "+("front guard" if front else "rear vulnerability"))
	# Ally contact goes through the actual follower receive/armor handler,
	# never silently retargets the hero during a locked strike.
	d=actor(Vector2.RIGHT,400.)
	var party:=Party.new()
	party.configure(g,[{"id":"ally","name":"Ally","body":"male","role":"knight","combat":true,"hp":100.,"look":Rig.DEFAULT.duplicate()}],d.pos)
	g.follower_party=party
	var ally=party.actors[0]
	ally.pos=d.pos+Vector2.RIGHT*110.
	d.ally_target=ally;d.ally_mark=ally.pos
	Chief._commit(d,"smash",Vector2.RIGHT)
	result=clear_attack(d)
	check(ally.hp<100. and g.hp==100 and d.ally_target==ally,"Real committed companion attack uses the ally damage path, never the player")
	d.ally_target=null
	g.follower_party.release_combat_links();g.follower_party=null
	# A depleted shield does not leave the boss unable to answer a player
	# hugging its body inside the polearm's dead zone.
	d=actor(Vector2.from_angle(deg_to_rad(20.)),36.);d.chief_shield=0.;d.chief_serial=0
	var old_position:Vector2=d.pos
	for i in 180:
		g._devil(d,DT)
		if d.mode=="wind":break
	var repositioned:bool=d.mode=="wind" and d.pos.distance_to(old_position)>1. and not Chief.guarding(d)
	result=clear_attack(d)
	check(repositioned and result.hit and g.hp<100.,"Depleted-shield boss can reposition to strike a player inside polearm reach")
	# Ordinary hysteresis stays the shared simulation heading, not a
	# continuously changing render-only angle.
	d=actor(Vector2.RIGHT,180.);d.hit_stun=60.;d.cooldown=60.
	var stable:=true
	for i in 90:
		g.player=d.pos+Vector2.from_angle(deg_to_rad(20. if i%2==0 else 24.))*180.
		g._devil(d,DT)
		stable=stable and d.mode=="idle" and Facing.heading(Chief.visual(d,0.).facing)==0
	check(stable,"Ordinary idle obeys the shared directional deadband")
	# A source-only run can test AI independently before art import; the
	# integrated build has native tip/grip metadata for every heading.
	if ResourceLoader.exists(Chief.ATLAS_PATH):
		var all:=true
		for move in ["smash","stab"]:
			for h in 8:
				var vector:=Vector2.from_angle(float(h)*TAU/8.)
				d=actor(vector,130.);Chief._commit(d,move,vector)
				var segment:=Chief.weapon_segment(d)
				all=all and segment.size()==2 and segment[0].is_finite() and segment[1].is_finite() and segment[0].distance_to(segment[1])>5.
		check(all,"Real native distal weapon guard geometry is finite and distinct in all sixteen impact cells")
		# Search the actual native guard-run shape at independently chosen
		# ground positions. A distinct distal steel witness may intercept
		# even outside the ordinary body support. Terrain and rear aim
		# must still reject the very same reference witness.
		var witnesses:=0
		var stable_witness:=true
		for move in ["smash","stab"]:
			var found:=false
			for h in 8:
				if found:break
				var vector:=Vector2.from_angle(float(h)*TAU/8.)
				d=actor(vector,130.);Chief._commit(d,move,vector)
				var tip:Vector2=Chief.weapon_segment(d)[1]
				for dist:float in range(80,201,4):
					if found:break
					for side:float in range(-48,49,4):
						g.player=d.pos+vector*dist+vector.orthogonal()*side
						g.guard=true;g.direction=(tip-g.player+g.CHEST).normalized()
						if Chief.contact_at(d,g.player):continue
						var hit:=Chief._guard_contact(g,d)
						if not hit.is_finite():continue
						found=true;witnesses+=1
						# The returned point is really in an opaque native run.
						stable_witness=stable_witness and g.guard_runs().any(func(run:Rect2):return hit==hit.clamp(run.position,run.end))
						g._receive_enemy_target(d,hit)
						stable_witness=stable_witness and g.hp==100 and g.barrier<100. and d.mode=="stagger"
						g.direction=vector
						stable_witness=stable_witness and not Chief._guard_contact(g,d).is_finite()
						break
		check(witnesses==2 and stable_witness,"Each actual native blade has a genuine distal shield intercept beyond body support, not a rear hit")
	g.enemies.clear()
	print("Dog Chieftain AI audit: ",checks," checks, ",failures," failures")
	quit(failures)
