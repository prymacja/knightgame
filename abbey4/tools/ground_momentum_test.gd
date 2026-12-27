extends SceneTree
# Real combat/settlement movement and native registered ground dust.
const Dust=preload("res://ground_dust.gd")
const Drive=preload("res://horse_drive.gd")
const Wild=preload("res://expedition/wilderness_floor.gd")
const Kind=preload("res://enemy_kind.gd")
const DT:=1./60.
var checks:=0
var failures:=0
var folder:=OS.get_temp_dir().path_join("knightgame-ground-momentum")
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false)
func shot(stage,label:String)->void:
	if DisplayServer.get_name()=="headless":return
	if stage.get("painting")!=null:
		stage._process(0.);stage.painting.queue_redraw()
	else:stage.queue_redraw()
	await frames()
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(label+".png"))

func art()->void:
	var native:=true
	for outdoors:bool in [false,true]:
		for variant in 2:
			var coverage:Array=[]
			for phase in Dust.FRAMES:
				var p:Image=Dust.texture(phase,variant,outdoors).get_image()
				var colors:Dictionary={};var cells:=0
				native=native and p.get_size()==Dust.SIZE
				for y in p.get_height():
					for x in p.get_width():
						var ink:=p.get_pixel(x,y)
						native=native and (ink.a==0. or ink.a==1.)
						if ink.a>0.:
							cells+=1;colors[ink.to_html()]=true
				native=native and colors.size()<=3 and cells>0 and cells<=52
				coverage.append(cells)
			native=native and coverage[2]>coverage[0] and coverage[-1]<coverage[2]
	check(native,"All 24 native puff poses use hard alpha, sparse three-shade ink and expansion/dissolution")
	var hoof_art:=true
	for variant in 2:
		var coverage:Array[int]=[]
		for phase in Dust.FRAMES:
			var p:=Dust.horse_texture(phase,variant).get_image()
			var cells:=0;var varied_rows:Dictionary={}
			for y in p.get_height():
				var row:=0
				for x in p.get_width():
					var a:=p.get_pixel(x,y).a
					hoof_art=hoof_art and (a==0. or a==1.)
					if a>0.:cells+=1;row+=1
				if row>0:varied_rows[row]=true
			hoof_art=hoof_art and p.get_size()==Dust.HORSE_SIZE and cells>0 and varied_rows.size()>=3
			coverage.append(cells)
		hoof_art=hoof_art and coverage[2]>85 and coverage[2]>coverage[0]*2 and coverage[-1]<coverage[2]*.55
	check(hoof_art,"Horse billows use separate dense organic native silhouettes with expansion and sparse terminal dissolution")
	seed(1984);randf();var expected:=randf()
	seed(1984);randf()
	var emitter:=Dust.new()
	for i in 200:emitter.emit(Vector2(50,50),Vector2.RIGHT,.6,true,"test")
	check(randf()==expected and emitter.puffs.size()==Dust.LIMIT,"Private RNG leaves interaction randomness alone; hard live particle cap")
	var held:Dictionary=emitter.puffs[0].duplicate()
	emitter.advance(0.)
	check(emitter.puffs[0]==held,"Zero simulation time never advances a dust cloud")
	emitter.advance(1.)
	check(emitter.puffs.is_empty(),"Every cloud expires without persistent ground marks")

func center_point(g)->Vector2:
	for y in range(120,400,12):
		for x in range(340,1480,12):
			var c:=Vector2(x,y)
			var clear:=true
			for axis:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
				var p:=c+axis*(156. if axis==Vector2.RIGHT else 96.)
				if not g._actor_position_clear(p,22.) or not g._clear_path(p,c,22.):clear=false;break
			if clear:return c
	return Vector2.INF
func prepare(g,center:Vector2)->void:
	g.enemies.clear();g.player=center;g.hp=100;g.invulnerable=0.;g.guard=false;g.impulse=Vector2.ZERO;g.velocity=Vector2.ZERO
	g.dodge=0.;g.settings.godmode=false;g.settings.enemy_speed=1.;g.settings.enemy_attack=1.;g.settings.enemy_recovery=1.
	g.phase=g.Phase.FIGHT;g.settings.global_light=.54;g.settings.brightness=1.
	g.inventory.body.left_arm="torch";g.inventory.body.right_arm="sword";g.inventory.set_condition("torch",1.,false)
	g.painting.ground_dust.puffs.clear();g.painting.ground_dust.enabled=true
func actor(g,id:String,at:Vector2):
	var d=g.Devil.new();g._configure_enemy(d,id,7);d.pos=at;d.cooldown=0.;d.canid_warn_left=0.
	if id=="penitent":d.tactic="angry"
	g.enemies.append(d)
	return d
func tick(g,d)->void:
	g.painting.ground_dust.advance(DT)
	g._devil(d,DT)
	g.clock+=DT
func leap_case(g,id:String,center:Vector2)->void:
	prepare(g,center)
	var distance:=147. if id=="penitent" else float(Kind.canine_attack_profile(id,true).trigger)-2.
	var d=actor(g,id,center+Vector2.RIGHT*distance)
	tick(g,d)
	check(d.mode==("lunge" if id=="penitent" else "wind"),id+" commits the real original attack")
	# Sidestep the committed bearing. A genuine whiff leaves space for
	# the planted slide; the established direct-hit/guard test covers the
	# target body's legitimate obstruction of a forward slide.
	g.player=center+Vector2.DOWN*80.
	var original:Vector2=d.strike
	var seen_air:=false;var land:=Vector2.INF;var legal:=true;var no_early_dust:=true
	var speed:=0.;var furthest:=0.;var saw_slide:=false
	for i in 100:
		var air:bool=g._leap_airborne(d)
		if air:seen_air=true;no_early_dust=no_early_dust and g.painting.ground_dust.puffs.is_empty()
		tick(g,d)
		if air and not g._leap_airborne(d):
			land=d.pos;speed=d.landing_slide.length()
			check(g.painting.ground_dust.puffs.any(func(p):return p.kind=="landing"),id+" visible contact dust begins only at descent")
			await shot(g,id+"-touchdown")
		if land.is_finite():
			legal=legal and g._actor_position_clear(d.pos,d.radius) and d.pos.distance_to(g.player)>=d.radius+11.-.05
			furthest=maxf(furthest,(d.pos-land).dot(original))
			if d.landing_slide.length_squared()>.01:saw_slide=true
			if saw_slide and d.landing_slide.is_zero_approx():break
	check(seen_air and no_early_dust and land.is_finite() and speed>10. and speed<=Dust.SLIDE_CAP+.01,id+" real flight earns capped planted slide without airborne dust")
	check(saw_slide and furthest>1. and furthest<32. and legal and g.hp==100 and d.strike==original,id+" slight ground slip decelerates along commitment, no homing or repeated bite")
	print(id," planted slide entry ",speed," forward displacement ",furthest)
	# Put an actual thin wall immediately beyond a second real landing to
	# verify the new impulse is swept rather than tunnelling.
	prepare(g,center);d=actor(g,id,center+Vector2.RIGHT*distance);tick(g,d);g.player=center+Vector2.DOWN*80.
	for i in 100:
		tick(g,d)
		if d.landing_slide.length_squared()>4.:break
	var before:Vector2=d.pos
	var axis:Vector2=d.strike
	var wall:=Rect2(before+axis*(d.radius+2.)-Vector2(0,30),Vector2(3,60))
	if axis.x<0.:wall.position.x-=3.
	g.walls.append(wall)
	for i in 12:tick(g,d)
	check(d.landing_slide.is_zero_approx() and (d.pos-before).dot(axis)<2.1 and g.hp==100.,id+" introduced landing obstacle retires slide without another contact")
	g.walls.erase(wall)

func knockback(g,center:Vector2)->void:
	prepare(g,center)
	g.direction=Vector2.RIGHT
	g.inventory.body.left_arm="shield";g.inventory.body.right_arm="sword";g.inventory.set_condition("shield",1.,false)
	var d=actor(g,"small_demon",center+Vector2.RIGHT*45.)
	d.cooldown=60.
	var begin:Vector2=d.pos
	g._begin_bash();g._bash_contacts()
	check(d.velocity.length()>65. and d.hp==d.max_hp,"Actual native shield bash creates ordinary non-damaging knockback")
	for i in 8:tick(g,d)
	check(d.pos.distance_to(begin)>3. and g.painting.ground_dust.puffs.any(func(p):return p.kind=="knockback"),"Resolved enemy knockback scuffs actual ground, no impact-source particle without motion")
	await shot(g,"shield-knockback")
	g._cancel_bash()
	for i in 90:tick(g,d)
	check(g.painting.ground_dust.puffs.is_empty(),"Settled enemy no longer creates ground dust")

func arena_corridor(g)->Dictionary:
	# The generated outdoor center is intentionally open. Prove a corridor
	# long enough for a real accelerated gallop and a substantial coast.
	var area:Rect2=g.dungeon_bounds
	for axis:Vector2 in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
		for y in range(int(area.position.y+100),int(area.end.y-100),64):
			for x in range(int(area.position.x+100),int(area.end.x-100),64):
				var p:=Vector2(x,y)
				# The capture is of the horse rather than a legal route hidden
				# behind a tall tree. Hooves will reach this area after braking.
				var capture_area:=Rect2(p+axis*200.-Vector2(150.,150.),Vector2(300.,300.))
				if not area.encloses(capture_area):continue
				var clear:=true
				for rock:Vector3 in g.obstacles:
					if capture_area.has_point(Vector2(rock.x,rock.y)):clear=false;break
				if not clear:continue
				for n in range(0,541,12):
					if not g._mount_legal(p+axis*n,axis):clear=false;break
				if clear:return {"position":p,"axis":axis}
	return {}
func ride_tick(g,axis:Vector2)->void:
	g.painting.ground_dust.advance(DT);g._knight(DT,axis,false)
func buffers(g)->Array:
	g._process(0.);g.painting.queue_redraw()
	await frames(4)
	return [g.world_buffer.get_texture().get_image().get_data(),g.surface_buffer.get_texture().get_image().get_data(),g.lit.get_texture().get_image().get_data()]
func horse_arena(demo)->void:
	demo.run.horse_owned=true;demo.run.minutes=720.
	demo._enter_wilderness({"seed":421,"terrain":"plains","approach":Vector2.RIGHT,"return_position":Vector2(416,480),"return_zoom":1,"state":Wild.new_state()},"entry")
	await frames()
	var g=demo.stage;freeze(g);g.enemies.clear();g.mouse_in_window=false
	g.settings.godmode=false;g.settings.move_speed=1.;g.hp=100
	var site:=arena_corridor(g)
	check(not site.is_empty() and g.player_mounted() and absf(site.axis.x)>.5,"Actual generated combat arena has a clear side-on mounted acceleration/brake corridor")
	if site.is_empty():return
	var axis:Vector2=site.axis
	g.player=site.position;g.horse_drive.reset(axis);g.direction=axis
	g.painting.ground_dust.puffs.clear()
	for i in 60:ride_tick(g,axis)
	var prior:float=g.horse_drive.actual_speed
	var release:Vector2=g.player
	check(prior>Drive.TOP_SPEED*.58 and g.painting.ground_dust.puffs.is_empty(),"Galloping earns real speed; ordinary held input does not emit braking clouds")
	for i in 12:ride_tick(g,Vector2.ZERO)
	check(g.horse_drive.actual_speed>20. and g.horse_drive.actual_speed<prior and g.player.distance_to(release)>20. and g.painting.ground_dust.puffs.any(func(p):return p.kind=="horse"),"Releasing gallop coasts and produces hoof-origin dust on actual resolved travel")
	await shot(g,"mounted-braking-profile")
	if DisplayServer.get_name()!="headless":
		var live:=await buffers(g)
		g.painting.ground_dust.enabled=false
		var hidden:=await buffers(g)
		g.painting.ground_dust.enabled=true
		var repeat:=await buffers(g)
		check(live[0]!=hidden[0] and live[1]!=hidden[1] and live==repeat,"Actual native pigment and material receive deterministic visible braking clouds")
	var rock:Vector2=g.player+axis*45.
	g.obstacles.append(Vector3(rock.x,rock.y,12.))
	for i in 30:ride_tick(g,Vector2.ZERO)
	var stopped:Vector2=g.player
	for i in 60:ride_tick(g,Vector2.ZERO)
	check(g.horse_drive.speed<=.001 and g.player==stopped and g.painting.ground_dust.puffs.is_empty(),"Blocked horse retires earned momentum and all dust; no collision-through or stationary emitter")
	g.obstacles.pop_back()
	if DisplayServer.get_name()!="headless":
		var clean:=await buffers(g)
		g.painting.ground_dust.enabled=false
		var no_effect:=await buffers(g)
		g.painting.ground_dust.enabled=true
		check(clean==no_effect,"No-dust native pigment, material and lit buffers remain byte-identical across render toggle")

func local_site(stage)->Dictionary:
	var bounds:Rect2=stage._walking_bounds()
	for y in range(int(bounds.position.y+80),int(bounds.end.y-100),64):
		for x in range(int(bounds.position.x+80),int(bounds.end.x-100),64):
			var p:=Vector2(x,y)
			for axis:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
				var clear:=true
				for n in range(0,151,12):
					if not stage._scenery_clear(p+axis*n,p+axis*n,true,axis):clear=false;break
				if clear:return {"position":p,"axis":axis}
	return {}
func key(code:int,pressed:bool)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=pressed
	Input.parse_input_event(e);Input.flush_buffered_events()
func settlement(demo,place:String)->void:
	demo._open_surface(place,Vector2(630,550))
	await frames()
	var stage=demo.stage;stage.set_process(false)
	# Isolate the actual scenery and mounted-body route; pedestrians are
	# separately protected by the established settlement contact regression.
	stage.inhabitants.actors.clear()
	var site:=local_site(stage)
	check(not site.is_empty() and stage.uses_horse(),place+" has a real clear mounted street")
	if site.is_empty():return
	var axis:Vector2=site.axis
	stage.player=site.position;stage.facing=axis;stage._clear_settlement_momentum();stage._update_camera()
	var code:=KEY_D if axis.x>.5 else KEY_A if axis.x<-.5 else KEY_S if axis.y>.5 else KEY_W
	key(code,true)
	for i in 6:stage._process(DT)
	key(code,false)
	var before:Vector2=stage.player
	for i in 8:stage._process(DT)
	check(stage.player.distance_to(before)>10. and stage.settlement_mount_braking and not stage.settlement_dust.puffs.is_empty(),place+" actual released keyboard gallop has a brief local coast and dust")
	var zoom:float=stage.settlement_zoom
	stage.settlement_zoom=2.;stage._update_camera()
	await shot(stage,place+"-braking-close")
	stage.settlement_zoom=zoom;stage._update_camera()
	for i in 90:stage._process(DT)
	var settled:Vector2=stage.player
	check(stage.settlement_mount_velocity.is_zero_approx() and settled.distance_to(before)<86. and stage.settlement_dust.puffs.is_empty(),place+" local braking is finite and restrained")
	key(code,true)
	for i in 4:stage._process(DT)
	key(code,false)
	stage._process(DT)
	demo.pause_stage()
	var paused:Vector2=stage.player
	demo.resume_stage();stage.set_process(false);stage._process(DT)
	check(stage.player==paused and stage.settlement_mount_velocity.is_zero_approx(),place+" actual pause/resume clears stale coasting control")
	stage._clear_settlement_momentum()

func persistence(demo)->void:
	demo._enter_floor(0)
	await frames()
	var g=demo.stage;freeze(g)
	g.spawn_random("dog",true)
	var dog=g.enemies.filter(func(e):return e.creature=="dog").back()
	var actor_id:Variant=g.actor_by_id.find_key(dog)
	dog.mode="recover";dog.canid_leap=true;dog.timer=.15;dog.landing_time=0.;dog.landing_slide=Vector2(42,0);dog.leap_speed=30.
	check(demo.checkpoint(),"Actual live landed slide checkpoints with its committed physical state")
	demo._resume_slot(demo.run.slot);g=demo.stage;freeze(g)
	dog=g.actor_by_id[actor_id]
	check(dog.landing_slide==Vector2(42,0) and dog.leap_speed==30. and g.painting.ground_dust.puffs.is_empty(),"Slide momentum persists exactly, transient dust does not")
	var legacy:Dictionary=g.floor_state.duplicate(true)
	legacy.enemies[actor_id].erase("landing_slide");legacy.enemies[actor_id].erase("leap_speed")
	demo.run.floors[0]=legacy;demo._enter_floor(0,"resume");g=demo.stage;freeze(g)
	dog=g.actor_by_id[actor_id]
	check(dog.landing_slide.is_zero_approx() and dog.leap_speed==0.,"Older saved recovery defaults to neutral without invented slide")

func run()->void:
	art()
	change_scene_to_file("res://abbey.tscn");await frames()
	var g=current_scene;freeze(g)
	var center:=center_point(g)
	check(center.is_finite(),"Find real authored arena with open leap/impact clearance")
	if not center.is_finite():quit(1);return
	g.walls=g.walls.duplicate()
	for id:String in ["wolf","dog","penitent"]:await leap_case(g,id,center)
	await knockback(g,center)
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene;flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://momentum-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	await horse_arena(demo)
	await settlement(demo,"town")
	# Village A uses the actual standard rural terrain, not the testing D.
	await settlement(demo,"village")
	await persistence(demo)
	print("Ground momentum audit: ",checks," checks, ",failures," failures")
	quit(failures)
