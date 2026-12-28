extends SceneTree

const Kind=preload("res://enemy_kind.gd")
const Layout=preload("res://expedition/layout.gd")
const Loot=preload("res://expedition/corpse_loot.gd")
const Cut=preload("res://blade.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	var baseline_arg:=args.find("--baseline")
	if baseline_arg>=0 and baseline_arg+1<args.size():
		var old:=GDScript.new()
		old.source_code=FileAccess.get_file_as_string(args[baseline_arg+1])
		var loaded:=old.reload()==OK
		check(loaded,"Exact old generator source compiles")
		if loaded:
			for depth in range(Layout.PROCEDURAL_FLOOR_COUNT):
				check(Layout.generate(42,depth,true,false,true,false)==old.call("generate",42,depth,true,false,true),"Exact previous nine-floor generator equality %d"%depth)
		if "--baseline-only" in args:
			print("Recovered enemy legacy equality ",checks,"; failures ",failures)
			quit(failures)
			return
	for depth in [0,3,6,8]:
		var plan:=Layout.generate(42,depth,true,false,true,true)
		var old:=Layout.generate(42,depth,true,false,true,false)
		check(not plan.is_empty() and not old.is_empty(),"Both population versions generate floor %d"%depth)
		if plan.is_empty() or old.is_empty(): continue
		check(plan.recovered_enemy_pool_v1 and not old.has("recovered_enemy_pool_v1"),"Population version is opt-in")
		check(plan.enemies.size()==3+depth and plan.enemies.size()<Layout.ENEMY_LIMIT,"Actor cap and stable group sizes")
		check(not old.enemies.any(func(e):return Kind.known(e.sprite)),"Visited population excludes new creatures")
		check(plan==Layout.generate(42,depth,true,false,true,true),"New population deterministic")
		if depth==0: check(plan.enemies==old.enemies,"Upper population unchanged")
		if depth==3: check(plan.enemies[0].sprite=="drake","Mid tier guarantees a drake")
		if depth==6: check(plan.enemies[0].sprite=="small_demon","Deep tier guarantees a small demon")
		if depth==8: check(plan.enemies[0].sprite=="dragon","Amphisbaena remains distinct final guaranteed enemy")
		var occupied:=plan.duplicate()
		occupied.rocks=plan.rocks.duplicate()
		for e in plan.enemies:
			occupied.rocks.append(Vector3(e.position.x,e.position.y,Kind.clearance(e.sprite)))
		check(Layout._prop_routes_ok(plan,Layout.route_grid(plan),Layout.route_grid(occupied)),"Both new creature bodies leave stairs reachable")
	await arena()
	if "--logic-only" not in OS.get_cmdline_user_args(): await expedition()
	print("Recovered enemy checks ",checks,"; failures ",failures)
	quit(failures)

func fresh(g,id:String,distance:=55.) -> Object:
	g.enemies.clear()
	g.player=Vector2(820,340)
	g.hp=100.
	g.phase=g.Phase.FIGHT
	g.freeze=0.
	g.injury=0.
	g.invulnerable=0.
	g.guard=false
	g.settings.godmode=false
	g.settings.enemy_attack=1.
	g.settings.enemy_speed=1.
	g.settings.enemy_recovery=1.
	var d=g.Devil.new()
	g._configure_enemy(d,id)
	d.pos=g.player+Vector2(distance,0.)
	d.cooldown=0.
	g.enemies.append(d)
	return d

func arena()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_process(false)
	g.set_physics_process(false)
	var p=g.painting
	var logic_only:bool="--logic-only" in OS.get_cmdline_user_args()
	for id in ["drake","small_demon"]:
		var profile:=Kind.profile(id)
		var d=fresh(g,id,float(profile.contact)-5.)
		check(d.creature==id and not d.dragon and not d.cantor and d.radius==profile.radius,"Distinct enemy identity and clearance")
		check(d.max_hp==profile.hp and d.hp==profile.hp,"Species health")
		g._devil(d,1./60.)
		check(d.mode=="wind" and is_equal_approx(d.timer,profile.wind),"Telegraphed attack begins")
		var loss:float=roundi(float(profile.damage)*g.inventory.damage_multiplier())
		while d.timer>.018 and d.mode=="wind":
			g._devil(d,1./60.)
			check(g.hp==100.,"No damage before registered strike frame")
		for i in 3:
			if d.mode=="wind": g._devil(d,1./60.)
		check(d.mode=="recover" and absf(g.hp-(100.-loss))<.1,"Exactly one registered contact applies species damage")
		var pose:Dictionary=p.creature_pose(d)
		check(pose.clip=="Strike" and absf(pose.phase-float(profile.contact_phase))<.001,"Contact coincides with authored frame")
		var hp_after:float=g.hp
		for i in 8: g._devil(d,1./60.)
		check(g.hp==hp_after,"Recovery cannot hit again")
		d=fresh(g,id,float(profile.contact)+9.)
		d.mode="wind"
		d.timer=.001
		d.strike=d.pos.direction_to(g.player)
		g._devil(d,1./60.)
		check(g.hp==100. and d.mode=="recover","Strike outside native reach cannot damage player")

		d=fresh(g,id,float(profile.contact)-5.)
		g.guard=true
		g.guard_age=.4
		g.barrier=100.
		g.direction=Vector2.RIGHT
		g._devil(d,1./60.)
		for i in 100:
			if d.mode!="wind": break
			g._devil(d,1./60.)
		check(d.mode=="stagger" and g.hp==100. and g.barrier<100.,"Real shield guard prevents health damage and staggers creature")
		d=fresh(g,id,float(profile.contact)-5.)
		d.hit_stun=.5
		g._devil(d,1./60.)
		check(d.mode=="idle" and d.hit_stun>0.,"Hit stun blocks new enemy intent")
		d=fresh(g,id,75.)
		d.pos=g.player+Vector2(50,0)
		var wall:=Rect2(g.player+Vector2(22,-30),Vector2(8,60))
		var original:Array=g.walls.duplicate()
		g.walls=g.walls.duplicate()
		g.walls.append(wall)
		g.grids.erase(int(d.radius))
		var step:Vector2=g._approach(d)
		check(step.is_finite() and g.grids.has(int(d.radius)),"Species-specific navigation grid handles walls")
		d.mode="wind"
		d.timer=.001
		d.strike=d.pos.direction_to(g.player)
		g._devil(d,1./60.)
		check(g.hp==100.,"No attack through masonry")
		g.walls.assign(original)
		g.grids.erase(int(d.radius))
		if logic_only: continue
		var sheet:Dictionary=p._creature_sheet(id)
		check(not sheet.is_empty(),"Actual native enemy atlas loaded")
		if sheet.is_empty(): continue
		var atlas:Resource=sheet.atlas
		var cells:Array=atlas.get_meta("cells")
		var clips:Dictionary=atlas.get_meta("clips")
		var bitmap:BitMap=p._mask(sheet.texture)
		check(bitmap.get_size()==Vector2i(sheet.texture.get_size()),"Registered native baked silhouette")
		check(sheet.texture.get_size()==sheet.spec.get_size(),"Pigment/material atlas sizes match")
		d=fresh(g,id)
		p.mask_only=true
		for heading in range(8):
			d.strike=Vector2.from_angle(heading*TAU/8.)
			for clip in ["Idle","Walk","Strike","Recoil","Fall"]:
				match clip:
					"Idle": d.mode="idle"
					"Walk": d.mode="walk"
					"Strike": d.mode="recover";d.timer=profile.recover
					"Recoil": d.mode="stagger";d.timer=.09
					"Fall": d.mode="dead";d.timer=.1
				g.player=d.pos+d.strike*60.
				p._draw_creature(d)
				check(p.enemy_poses.has(d) and p.enemy_poses[d][1]==sheet.texture,"Actual registered native pose "+id+" "+clip)
				if p.enemy_poses.has(d):
					var selected:Dictionary=p.creature_pose(d)
					var span:Vector2i=clips[clip]
					var index:=(span.x+clampi(floori(float(selected.phase)*span.y),0,span.y-1))*8+heading
					var data:Array=p.enemy_poses[d]
					check(data[3]==Rect2(cells[index]),"Native phase/heading resolves exact registered frame")
					var anchor:Vector2=atlas.get_meta("anchors")[index]
					var inverse:Transform2D=data[2]
					var ground:=inverse.affine_inverse()*(Vector2(data[4])+anchor)
					check(ground.distance_to(d.pos.snapped(Vector2(2,2)))<=1.5,"Registered foot anchor remains on physical actor")
		p.mask_only=false
		# A live player thrust must contact the new native enemy's own
		# silhouette, not the old Penitent/Amphisbaena mask.
		d=fresh(g,id)
		d.hp=.5
		g.direction=Vector2.RIGHT
		g.hold_direction=Vector2.RIGHT
		g.cut=Cut.THRUST
		g.swing_id+=1
		g.swing=.126
		g.swing_duration=.37
		g.attack_pose_hold=true
		g.inventory.body.right_arm="sword"
		g.inventory.body.left_arm="shield"
		g.inventory.set_condition("sword",1.,false)
		var found:=false
		for y in range(-18,20,6):
			if found: break
			for x in range(28,85,5):
				d.pos=g.player+Vector2(x,y)
				p.trace_headless()
				if p.touched.get(d,-1)==g.swing_id:
					found=true
					break
		check(found,"Live thrust interacts with independent native "+id+" silhouette")
		if found:
			g._sweep()
			check(d.hp<=0. and d.mode=="dead" and d.timer>0. and (not Kind.demon(id) or not d.demon_disperse.is_empty()),"New enemy starts finite native death presentation immediately")
		g.attack_pose_hold=false
		g.swing=0.
		g.enemies.clear()
		g.player=Vector2(820,340)
		check(g.spawn_random(id).contains(profile.label) and g.enemies[-1].creature==id,"Actual debug spawn selects distinct requested enemy")
	# Preserve default wave-one contents and retain the other old enemies.
	g.enemies.clear()
	g.wave=0
	g._spawn()
	check(g.enemies.size()==2 and g.enemies.all(func(d):return d.creature.is_empty()),"Initial Dungeon Demo wave unchanged")
	g.enemies.clear()
	g.wave=1
	g._spawn()
	check(g.enemies.any(func(d):return d.creature=="small_demon"),"Small demon in curated wave")
	g.enemies.clear()
	g.wave=2
	g._spawn()
	check(g.enemies.any(func(d):return d.creature=="drake") and g.enemies.any(func(d):return d.dragon),"Drake and Amphisbaena distinct in curated wave")

func expedition()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://recovered-enemy-regression"
	demo.seed_text="42"
	demo._start_run()
	# The historic recovered-species generation remains a supported saved version.
	demo._state(3).erase("enemy_tiers_v2")
	demo._state(3).erase("exit_room_v1")
	demo._enter_floor(3)
	var stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	var source:Dictionary=stage.plan.enemies[0]
	check(source.sprite=="drake" and stage.floor_state.recovered_enemy_pool_v1,"New mid-floor visit saves population version")
	var actual=stage.actor_by_id[source.id]
	check(actual.creature=="drake" and is_equal_approx(actual.max_hp,Kind.profile("drake").hp*source.hp_scale),"Real floor uses drake stats")
	var original:Dictionary=stage.plan.duplicate(true)
	# Exercise the real floor state serialization and re-entry for a
	# recovered actor whose stale east strike must not steer recoil.
	actual.mode="stagger"
	actual.timer=.18
	actual.strike=Vector2.RIGHT
	actual.recoil_facing=Vector2.UP
	stage.player=actual.pos+Vector2.LEFT*72.
	check(demo.checkpoint() and stage.floor_state.enemies[source.id].recoil_facing==Vector2.UP,
		"Checkpoint stores the exact recoil heading separately")
	demo._enter_floor(2)
	demo._enter_floor(3,"resume")
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	actual=stage.actor_by_id[source.id]
	check(actual.mode=="stagger" and actual.recoil_facing==Vector2.UP and stage.painting.creature_pose(actual).facing==Vector2.UP,
		"Revisit restores heading independently of stale attack")
	demo._enter_floor(2)
	var legacy:Dictionary=demo._state(3)
	legacy.enemies[source.id].erase("recoil_facing")
	legacy.position=Vector2(legacy.enemies[source.id].pos)+Vector2.LEFT*72.
	demo._enter_floor(3,"resume")
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	actual=stage.actor_by_id[source.id]
	check(actual.mode=="stagger" and Vector2(actual.recoil_facing).dot(Vector2.LEFT)>.99,
		"Legacy checkpoint without recoil heading recovers actual facing, not stale east strike")
	actual.hp=0.
	actual.timer=.55
	actual.mode="dead"
	actual.strike=Vector2.RIGHT
	actual.recoil_facing=Vector2.UP
	stage._enemy_killed(actual,Vector2.RIGHT)
	var body:Dictionary=stage.floor_state.corpses.get("corpse_"+source.id,{})
	check(not body.is_empty() and body.sprite=="drake" and body.heading==6,"Drake loot ledger retains native death facing")
	# Debug-spawned creatures must persist independently from generated
	# IDs, just like the existing spawn records. Use legal room centres.
	var spawned:Dictionary={}
	for room in stage.plan.rooms:
		stage.player=stage._resolve_player(room)
		var count:int=stage.enemies.size()
		stage.spawn_random("small_demon")
		if stage.enemies.size()>count:
			spawned=stage.floor_state.spawned_enemies[-1].duplicate(true)
			break
	check(not spawned.is_empty() and spawned.sprite=="small_demon" and spawned.kind=="demon","Debug spawn records independent new species")
	check(demo.checkpoint(),"Checkpoint native creature record")
	demo._state(6).erase("enemy_tiers_v2")
	demo._state(6).erase("exit_room_v1")
	demo._enter_floor(6)
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	source=stage.plan.enemies[0]
	check(source.sprite=="small_demon" and stage.actor_by_id[source.id].creature=="small_demon","Real deep floor uses small demon")
	actual=stage.actor_by_id[source.id]
	actual.hp=0.
	stage._enemy_killed(actual,Vector2.RIGHT)
	check(not stage.floor_state.corpses.has("corpse_"+source.id),"Small demon disperses without misleading corpse")
	demo.checkpoint()
	demo._enter_floor(3,"resume")
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	check(stage.plan==original and stage.floor_state.corpses.get(body.id,{})==body and not stage.actor_by_id.has(body.source_enemy),"Revisited native death ledger and ID remain exact")
	if not spawned.is_empty():
		check(stage.actor_by_id.has(spawned.id) and stage.actor_by_id[spawned.id].creature=="small_demon" and stage.floor_state.spawned_enemies.has(spawned),"Revisit restores living debug creature identity and record")
	# Simulate a previously visited nine-floor record from before this
	# change, which has no population flag. It must keep its old plan.
	var state:Dictionary=demo._state(4)
	state.erase("recovered_enemy_pool_v1")
	state.erase("enemy_tiers_v2")
	state.erase("irregular_v1")
	var expected:=Layout.generate(42,4,true,false,true,false)
	demo._enter_floor(4)
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	Layout.apply_loot_rules(expected,stage.floor_state.duplicate(true),42,4)
	check(stage.plan==expected and not stage.floor_state.has("recovered_enemy_pool_v1"),"Previously visited nine-floor record regenerated exactly with current unopened-loot migration")
	check(not stage.enemies.any(func(d):return Kind.known(d.creature)),"Legacy population unchanged")
