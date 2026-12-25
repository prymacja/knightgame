extends SceneTree
const Tactics=preload("res://enemy_tactics.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:=3)->void:
	for i in n:await process_frame
func actor(g,at:Vector2):
	g.enemies.clear()
	var d=g.Devil.new();g._configure_enemy(d,"penitent");d.pos=at;d.cooldown=0.;g.enemies.append(d)
	return d
func reset(g)->void:
	g.enemies.clear();g.hp=100.;g.invulnerable=0.;g.impulse=Vector2.ZERO;g.guard=false;g.barrier=100.;g.barrier_shown=100.;g.guard_age=1.;g.phase=g.Phase.FIGHT
	g.settings.godmode=false;g.settings.enemy_speed=1.;g.settings.enemy_recovery=1.;g.settings.enemy_attack=1.;g.settings.brightness=1.
	g.inventory.body.right_arm="torch";g.inventory.body.left_arm="wooden_shield";g.inventory.set_condition("torch",1.,false)
	for item:String in g.inventory.body.values():
		if not item.is_empty():g.inventory.set_condition(item,1.,false)
func capture(g,label:String)->void:
	if DisplayServer.get_name()=="headless":return
	g._process(0.);await frames();await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("kg-leaper-"+label+".png"))
func run()->void:
	change_scene_to_file("res://abbey.tscn");await frames()
	var g=current_scene;g.set_physics_process(false);g.set_process(false)
	reset(g);g.has_regent=false;g.dungeon_bounds=Rect2(0,0,800,600);g.walls.assign([]);g.voids=[];g.obstacles.clear();g.grids.clear()
	# Repeated real attack simulation at the new reach, eight directions
	# and fastest/slowest permitted animation timing, shield/body contact.
	for pace:float in [.4,1.,2.]:
		for i in 8:
			for shield:bool in [false,true]:
				reset(g);g.settings.enemy_attack=pace;g.player=Vector2(400,300);g.direction=Vector2.from_angle(float(i)*TAU/8.);g.guard=shield
				var d=actor(g,g.player+g.direction*147.);var first:=-1
				g._devil(d,1./60.)
				var valid:bool=d.mode=="lunge" and d.tactic=="angry"
				for tick in 60:
					if g.hp<100. or g.barrier<100.:first=tick;break
					g._devil(d,1./60.)
				valid=valid and first>=0 and d.mode in ["recover","stagger"] and d.landing_time>0.
				if shield:valid=valid and g.hp==100. and g.barrier<100.
				else:valid=valid and g.hp<100.
				check(valid,"147-unit pounce/contact: pace %.1f direction %d guard %s tick %d"%[pace,i,shield,first])
	# Open rooms offer no actual reachable shelter; don't get stuck with
	# a shadow goal at zero motion or indefinitely drift sideways.
	reset(g);g.player=Vector2(400,300);var exposed=actor(g,Vector2(590,300));var start:Vector2=exposed.pos
	for i in 90:
		g._devil(exposed,1./60.)
		if exposed.mode=="lunge":break
	check(exposed.mode=="lunge" and exposed.tactic=="angry" and exposed.pos.distance_to(g.player)<start.distance_to(g.player),"Exposed open-room demon advances and pounces rather than endlessly kiting")
	# The old verified genuine wall refuge is still chosen, with rapid
	# movement and collision-safe body clearance, even when injured.
	reset(g);g.dungeon_bounds=Rect2(0,0,620,560);g.walls.assign([Rect2(205,95,85,40)]);g.grids.clear();g.player=Vector2(150,185)
	var hidden=actor(g,Vector2(310,185));var begin:Vector2=hidden.pos;var initial:=Tactics.player_light_at(g,begin)
	g._devil(hidden,1./60.)
	check(hidden.tactic=="shadow" and hidden.tactic_goal.is_finite() and hidden.pos.distance_to(begin)>1.3,"Real refuge route uses faster retreat (old speed 62, new speed 96)")
	check(not g._clear_path(g.player,hidden.tactic_goal),"Refuge is an occluded wall corner")
	var legal:=true
	for i in 95:
		g._devil(hidden,1./60.);legal=legal and g._resolve(hidden.pos,hidden.radius).distance_to(hidden.pos)<.5
	check(legal and Tactics.player_light_at(g,hidden.pos)<initial*.4,"Quicker shelter reaches genuine darkness and stays collision-safe")
	# Anger persists, but does not permit a wall-grazing body to launch.
	g.player=Vector2(196,151);hidden.pos=Vector2(303,142);hidden.mode="idle";hidden.tactic="angry";hidden.cooldown=0.;hidden.velocity=Vector2.ZERO
	g._devil(hidden,1./60.)
	check(hidden.mode!="lunge" and hidden.tactic=="angry","Angry pounce still requires entire body to clear wall")
	# Actual Game Demo generated floor entry and a spawned native actor.
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene;flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://leaper-balance-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false);demo._enter_floor(0,"entry");await frames()
	g=demo.stage;g.set_process(false);g.set_physics_process(false);g.paused=false;g.mouse_in_window=false;reset(g)
	var found:=false
	for i in [0,4,1,7,3,5,2,6]:
		for room:Vector2 in g.plan.rooms:
			var direction=Vector2.from_angle(float(i)*TAU/8.);var goal:Vector2=room+direction*147.
			if g._resolve_player(room).distance_to(room)>1. or g._resolve(goal,13.).distance_to(goal)>1. or not g._clear_path(room,goal,13.):continue
			g.player=room;g.direction=direction;var d=actor(g,goal);g.settings.global_light=.0;g.settings.distance=16.;g.clock=3.;g._devil(d,1./60.)
			found=true;check(d.mode=="lunge" and d.tactic=="angry","Generated dungeon actor commits long-range leap from real light")
			for frame in 8:g._devil(d,1./60.)
			await capture(g,"midflight")
			for frame in 25:
				if d.mode=="recover":break
				g._devil(d,1./60.)
			check(g.hp<100. and d.mode=="recover","Actual generated dungeon long leap strikes and recovers")
			await capture(g,"contact")
			break
		if found:break
	check(found,"Generated dungeon offers a legal new-range attack line")
	print("Leaper balance: ",checks," checks, ",failures," failures")
	quit(failures)
