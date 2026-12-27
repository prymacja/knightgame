extends SceneTree
const Facing=preload("res://enemy_facing.gd")
const Kind=preload("res://enemy_kind.gd")
const Bandits=preload("res://bandit_enemy.gd")
const Skeletons=preload("res://skeleton_enemy.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+what)
func frames()->void:
	for i in 3:await process_frame
func actor(g,id:String):
	g.enemies.clear()
	var d=g.Devil.new();d.pos=Vector2(490,300);g._configure_enemy(d,id,1,4)
	d.mode="idle";d.timer=0.;d.cooldown=60.
	if id=="bandit":d.bandit_data.shield=""
	elif not Kind.wildlife(id):d.hit_stun=60.
	if id=="penitent":d.tactic="angry"
	g.enemies.append(d)
	return d
func pose_heading(g,d)->int:
	if d.creature=="bandit":return Bandits.pose(d,g.clock).heading
	if Skeletons.modular(d):return Skeletons.pose(d,g.clock,g._enemy_target_point(d)-d.pos).heading
	return int(g.painting.enemy_shadow_pose(d).heading)
func tick(g,d,angle:float,dt:=1./60.)->void:
	var radius:=110. if Kind.wildlife(d.creature) else 180.
	g.player=d.pos+Vector2.from_angle(angle)*radius
	g._devil(d,dt)
func capture(g,label:String)->void:
	if DisplayServer.get_name()=="headless":return
	g.settings.brightness=1.;g.settings.global_light=.85
	g._process(0.);g.painting.queue_redraw();await frames();await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("enemy-turning-"+label+".png"))==OK,"Actual in-game capture "+label)
func run()->void:
	change_scene_to_file("res://abbey.tscn");await frames()
	var g=current_scene;g.set_process(false);g.set_physics_process(false);g.phase=g.Phase.FIGHT
	var arena_walls:Array=g.walls.duplicate();var arena_voids:Array=g.voids.duplicate();var arena_obstacles:Array=g.obstacles.duplicate();var arena_bounds:Rect2=g.dungeon_bounds
	g.has_regent=false;g.dungeon_bounds=Rect2(0,0,1000,700);g.walls=[];g.voids=[];g.obstacles.clear();g.grids.clear()
	g.settings.enemy_speed=0.;g.settings.brightness=0.;g.settings.global_light=.6
	var ids:Array=Kind.spawn_ids()
	for id:String in ids:
		if Kind.loose_swarm(id):continue # fixed-view clouds, no facing sprite
		var d=actor(g,id)
		tick(g,d,deg_to_rad(20.))
		var first:=pose_heading(g,d)
		var stable:=true;var ordinary:=true
		for i in 120:
			tick(g,d,deg_to_rad(21. if i%2==0 else 24.))
			ordinary=ordinary and Facing.ordinary(d)
			stable=stable and pose_heading(g,d)==first and d.turn_heading==first
		check(stable and ordinary,id+" remains in one native heading across 120 near-boundary ticks")
		var turns:=0;var prior:=pose_heading(g,d);var shared:=true
		for i in 60:
			tick(g,d,deg_to_rad(-100. if i%2==0 else 100.))
			var h:=pose_heading(g,d)
			if h!=prior:turns+=1;prior=h
			shared=shared and h==d.turn_heading
		check(turns<=5 and turns>0 and shared,id+" at most five ordinary turns in one second; presented and stored heading identical (%d)"%turns)
	# The deadband must wrap over the final directional seam and the
	# cooldown must be measured in seconds, not physics-tick counts.
	for h in 8:
		var probe=actor(g,"drake")
		var origin:float=Facing.STEP*float(h)
		tick(g,probe,origin+deg_to_rad(20.))
		var stable:=true
		for i in 60:
			tick(g,probe,origin+deg_to_rad(21. if i%2==0 else 24.))
			stable=stable and pose_heading(g,probe)==h
		check(stable,"Native seam %d -> %d remains stable"%[h,(h+1)%8])
	for fps:int in [30,120]:
		var probe=actor(g,"drake")
		tick(g,probe,0.,1./fps)
		var prior:=pose_heading(g,probe);var turns:=0
		for i in fps:
			tick(g,probe,deg_to_rad(100. if i%2==0 else -100.),1./fps)
			var now:=pose_heading(g,probe)
			if now!=prior:turns+=1;prior=now
		check(turns>=4 and turns<=5,"Ordinary heading cap is five per second at %d Hz"%fps)
	var moving=actor(g,"small_demon");moving.hit_stun=0.;Facing.adopt(moving,Vector2.LEFT)
	g.settings.enemy_speed=1.;var before:Vector2=moving.pos;tick(g,moving,0.)
	check(moving.pos.x>before.x and moving.turn_heading==4,"Actual navigated movement is not locked by presentation cooldown")
	# Real corner detour: steering may switch immediately to a legal path,
	# while a heading change never exceeds the same per-second budget.
	g.walls=[Rect2(560,230,30,145)];g.grids.clear()
	var corner=actor(g,"drake");corner.hit_stun=0.;corner.cooldown=60.
	var anchor:Vector2=corner.pos;var target:=Vector2(660,310);var legal:=true;var last:=-1;var last_turn:=-999;var bounded:=true
	for i in 180:
		g.player=target;g._devil(corner,1./60.)
		var h:=pose_heading(g,corner)
		if last>=0 and h!=last:bounded=bounded and i-last_turn>=12;last_turn=i
		last=h;legal=legal and corner.pos.distance_to(g._resolve(corner.pos,corner.radius))<.5
	check(legal and bounded and corner.pos.distance_to(anchor)>30.,"Actor navigates a real wall corner without violating the turn interval or body clearance")
	g.walls=[];g.grids.clear();g.settings.enemy_speed=0.
	# True crossings remain responsive; a committed attack overrides a
	# recent idle turn without delaying windup or changing the strike ray.
	var d=actor(g,"drake")
	tick(g,d,0.)
	for i in 14:tick(g,d,PI/4.)
	check(pose_heading(g,d)==1,"Clear adjacent bearing is adopted after cooldown")
	Facing.adopt(d,Vector2.RIGHT)
	d.hit_stun=0.;d.cooldown=0.;g.player=d.pos+Vector2.UP*60.
	g._devil(d,1./60.)
	check(d.mode=="wind" and d.strike.is_equal_approx(Vector2.UP) and pose_heading(g,d)==6,"Actual committed strike turns immediately despite ordinary cooldown")
	var committed:Vector2=d.strike
	g.player=d.pos+Vector2.LEFT*95.;g._devil(d,.02)
	check(d.strike==committed and pose_heading(g,d)==6,"Committed windup remains locked when target moves away")
	var caster=actor(g,"cantor");caster.hit_stun=0.;caster.cooldown=0.
	tick(g,caster,0.)
	var point:Vector2=caster.mark
	g.player=caster.pos+Vector2.UP*180.;g._devil(caster,.02)
	check(caster.mode=="chant" and caster.mark==point and pose_heading(g,caster)==0,"Caster faces its genuine locked attack point rather than jittering toward a moving player")
	# Restore the original authored arena before drawing any preview. The
	# rendering wall/rock atlas belongs to that original geometry.
	g.walls=arena_walls;g.voids=arena_voids;g.obstacles.assign(arena_obstacles);g.dungeon_bounds=arena_bounds;g.has_regent=true;g.grids.clear()
	g.enemies.clear();g.enemies.append(d);d.pos=g._resolve(Vector2(640,350),d.radius);g.player=g._resolve_player(d.pos+Vector2.UP*60.)
	await capture(g,"committed")
	# Actual unalerted generated floor uses its own sensing-limited path;
	# that path must still advance a cooldown and save/restore exact values.
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene;flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://enemy-turning-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false);demo._enter_floor(0,"entry");await frames()
	g=demo.stage;g.set_process(false);g.set_physics_process(false);g.paused=false;g.mouse_in_window=false
	var keys:Array=g.actor_by_id.keys()
	check(not keys.is_empty(),"Generated floor has registered live enemies")
	var camp_keys:=keys.filter(func(id):return g.actor_by_id[id].bandit_data.get("camp_wait",false))
	check(not camp_keys.is_empty(),"Actual upper-floor seed has a calm hearth group to audit")
	if not keys.is_empty():
		var key:String=camp_keys[0] if not camp_keys.is_empty() else keys[0]
		d=g.actor_by_id[key];d.mode="idle";d.hit_stun=60.;d.velocity=Vector2.ZERO;d.cooldown=60.;g.alerted_until.clear()
		# Deliberately keep target outside sensing distance; no movement or
		# target retargeting is needed for the dormant face presentation.
		var outside:=400.
		g.player=d.pos+Vector2.from_angle(deg_to_rad(20.))*outside
		g._devil(d,1./60.)
		var stable_heading:int=d.turn_heading
		var steady:=stable_heading>=0
		var camp_bearing:Vector2=d.pos.direction_to(d.bandit_data.get("camp_site",d.pos+Vector2.RIGHT))
		var camp_pos:Vector2=d.pos
		for i in 60:
			g.player=d.pos+Vector2.from_angle(deg_to_rad(21. if i%2==0 else 24.))*outside
			g._devil(d,1./60.)
			steady=steady and d.turn_heading==stable_heading and pose_heading(g,d)==stable_heading
		check(steady,"Sensing-limited dungeon enemy does not jitter at boundary")
		check(d.bandit_data.get("camp_wait",false) and stable_heading==Facing.heading(camp_bearing) and d.pos==camp_pos and d.turn_wait==0.,"Calm hearth pose retains its actual fire bearing, position and elapsed turn clock despite unseen player motion")
		var saved_heading:int=d.turn_heading;var saved_wait:float=d.turn_wait
		g.snapshot()
		check(int(g.floor_state.enemies[key].turn_heading)==saved_heading and is_equal_approx(float(g.floor_state.enemies[key].turn_wait),saved_wait),"Exact ordinary heading and cooldown are checkpointed")
		demo.checkpoint();demo._enter_floor(0,"entry");await frames()
		g=demo.stage;g.set_physics_process(false);g.set_process(false);d=g.actor_by_id[key]
		check(d.turn_heading==saved_heading and is_equal_approx(d.turn_wait,saved_wait),"Real floor re-entry restores stable heading and cooldown")
		g.player=g._resolve_player(d.pos+Vector2.DOWN*76.)
		await capture(g,"floor")
		# Simulate a genuine older save with no new fields; replace the
		# state object so clearing the previous stage cannot re-snapshot it.
		var legacy:Dictionary=g.floor_state.duplicate(true)
		legacy.enemies[key].erase("turn_heading");legacy.enemies[key].erase("turn_wait")
		demo.run.floors[0]=legacy;demo._enter_floor(0,"entry")
		g=demo.stage;g.set_physics_process(false);g.set_process(false);d=g.actor_by_id[key]
		check(d.turn_heading==-1 and d.turn_wait==0.,"Old floor save without turn fields restores lazy neutral defaults")
		g.player=d.pos+Vector2.RIGHT*outside
		g._devil(d,1./60.)
		check(d.turn_heading>=0 and pose_heading(g,d)==d.turn_heading,"Old-save enemy adopts a legal heading on its first live simulation update")
		check(d.bandit_data.get("camp_wait",false) and d.turn_heading==Facing.heading(camp_bearing),"Older camp save adopts the hearth bearing, not the unseen player")
		# A second saved witness uses the original dormant branch without a
		# fire assignment, as well as an escape branch paused by hit stun.
		var ordinary_legacy:Dictionary=legacy.duplicate(true)
		ordinary_legacy.enemies[key].bandit_data.camp_wait=false
		ordinary_legacy.enemies[key].bandit_data.face=Vector2.from_angle(deg_to_rad(20.))
		ordinary_legacy.enemies[key].erase("turn_heading")
		ordinary_legacy.enemies[key].erase("turn_wait")
		demo.run.floors[0]=ordinary_legacy;demo._enter_floor(0,"entry")
		g=demo.stage;g.set_physics_process(false);g.set_process(false);d=g.actor_by_id[key]
		g.alerted_until.clear();g.player=d.pos+Vector2.RIGHT*outside
		g._devil(d,1./60.)
		check(not d.bandit_data.camp_wait and d.turn_heading==0 and pose_heading(g,d)==0,"Dormant non-camp legacy actor also initializes its native heading")
		var ordinary_steady:=true
		for i in 60:
			d.bandit_data.face=Vector2.from_angle(deg_to_rad(21. if i%2==0 else 24.))
			g._devil(d,1./60.)
			ordinary_steady=ordinary_steady and d.turn_heading==0 and pose_heading(g,d)==0
		check(ordinary_steady,"Original sensing-limited path retains sector hysteresis for actual ordinary bearing requests")
		d.flight_state="spared";d.mode="flee";d.hit_stun=.5;d.flight_wait=10.;d.turn_heading=-1;d.turn_wait=0.
		d.bandit_data.face=Vector2.RIGHT
		g._devil(d,1./60.)
		check(d.flight_state=="spared" and d.hit_stun>0. and d.turn_heading==0 and pose_heading(g,d)==0,"Stunned escaped-directed actor initializes the same presentation without cancelling escape")
		var stunned_wait:float=d.turn_wait
		g._devil(d,1./60.)
		check(d.flight_state=="spared" and d.turn_wait<stunned_wait and d.turn_heading==0,"Stunned flight still advances simulation-time turn cooldown")
		# Mercy uses the same discrete presentation after its immediate
		# kneeling transition. Moving around a helpless human must not
		# change his inert/harmless state or cause rapid directional jitter.
		for mercy_mode:String in ["beg","helpless"]:
			d.mode=mercy_mode;d.flight_state="panic" if mercy_mode=="beg" else "helpless"
			d.turn_heading=-1;d.turn_wait=0.
			var mercy_anchor:Vector2=d.pos
			var life:float=d.hp
			tick(g,d,deg_to_rad(20.))
			var still:=true
			for i in 60:
				tick(g,d,deg_to_rad(21. if i%2==0 else 24.))
				still=still and d.turn_heading==0 and pose_heading(g,d)==0
			var mercy_turns:=0;var mercy_prior:int=d.turn_heading
			for i in 60:
				tick(g,d,deg_to_rad(-100. if i%2==0 else 100.))
				if d.turn_heading!=mercy_prior:mercy_turns+=1;mercy_prior=d.turn_heading
			check(still and mercy_turns>0 and mercy_turns<=5 and d.mode==mercy_mode and d.pos==mercy_anchor and d.hp==life and Bandits.pose(d,g.clock).clip=="Pray",mercy_mode+" remains harmless and shares the ordinary native heading cap after kneeling")
	print("Enemy turning audit: ",checks," checks, ",failures," failures")
	quit(failures)
