extends SceneTree
# Test the production scheduling after ordinary AI and exact registered
# sprite/caster frame selection. These one-shots never alter actor physics.
const Idle=preload("res://ambient_idle.gd")
const Kind=preload("res://enemy_kind.gd")
const Bandits=preload("res://bandit_enemy.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func configure(game,id:String):
	var d=game.Devil.new()
	d.pos=Vector2(810,320)
	game._configure_enemy(d,"bandit" if id=="cynocephalus" else id)
	if id=="cynocephalus":Bandits.apply_cynocephalus(d)
	return d
func clock_tick(d,dt:float,heading:=Vector2.RIGHT,near:=false)->void:
	var target:Vector2=d.pos+Vector2(40 if near else 280,0)
	Idle.advance(d,dt,d.pos,target,heading,target)
func force(d,clip:String,phase:float,heading:Vector2)->void:
	d.mode="idle"
	d.idle_action_clip=clip
	d.idle_action_phase=phase
	d.idle_action_heading=heading
	d.idle_action_wait=0.
func audit_scheduler(game)->void:
	var supported:=true
	var proper:=true
	var independent:=true
	var cancel:=true
	for id:String in Idle.OPTIONS.keys()+Kind.VARIANTS.keys():
		var d=configure(game,id)
		supported=supported and Idle.supported(d)
		# Crow has its own deliberately frequent two-to-six-second Peck.
		# Every other cosmetic action still uses the original 7–19 seconds.
		var crow:bool=id=="crow"
		var minimum:=2. if crow else 7.
		var maximum:=6. if crow else 19.
		var hp:float=d.hp
		var at:Vector2=d.pos
		var initial_velocity:Vector2=d.velocity
		var first:=false
		var count:=0
		seed(1982)
		var expected_rng:=randi()
		seed(1982)
		for n in 240:
			clock_tick(d,.1)
			if not d.idle_action_clip.is_empty():
				first=true;break
			count+=1
		var choice:String=d.idle_action_clip
		var duration:=float(Idle.OPTIONS[Idle.family(d)].get(choice,0.))
		proper=proper and first and count>=roundi(minimum*10.)-1 and count<=roundi(maximum*10.)+1 and duration>0. and d.idle_action_phase==0.
		if crow:proper=proper and choice=="Peck" and is_equal_approx(duration,1.15)
		independent=independent and randi()==expected_rng and d.hp==hp and d.pos==at and d.velocity==initial_velocity and d.mode=="idle"
		clock_tick(d,.1,Vector2.DOWN)
		proper=proper and absf(d.idle_action_phase-.1/duration)<.00001 and d.idle_action_heading==Vector2.RIGHT
		# Stop on the completion tick: test the full newly scheduled wait
		# rather than accidentally consuming part of it in this witness.
		for n in ceili(duration/.1)+1:
			if d.idle_action_clip.is_empty():break
			clock_tick(d,.1)
		proper=proper and d.idle_action_clip=="" and d.idle_action_wait>=minimum and d.idle_action_wait<=maximum
		for state:String in ["walk","wind","recover","stagger","dead"]:
			force(d,choice,.5,Vector2.RIGHT)
			d.mode=state
			clock_tick(d,.016)
			cancel=cancel and d.idle_action_clip=="" and d.mode==state and d.idle_action_wait==-1.
		for reason:String in ["near","movement","knockback","hurt","stun","burn","poison","warning","flee"]:
			force(d,choice,.5,Vector2.RIGHT)
			var before:Vector2=d.pos
			d.velocity=Vector2.ZERO;d.hurt=0.;d.hit_stun=0.;d.burn_remaining=0.;d.poison_remaining=0.;d.canid_pose="";d.tactic=""
			match reason:
				"movement":before+=Vector2.RIGHT*2.
				"knockback":d.velocity=Vector2.RIGHT*10.
				"hurt":d.hurt=.2
				"stun":d.hit_stun=.2
				"burn":d.burn_remaining=1.
				"poison":d.poison_remaining=1.
				"warning":d.canid_pose="Bow"
				"flee":d.tactic="flee"
			var target:Vector2=d.pos+Vector2(40 if reason=="near" else 280,0)
			Idle.advance(d,.016,before,target,Vector2.RIGHT,target)
			cancel=cancel and d.idle_action_clip=="" and d.idle_action_wait==-1.
	check(supported and proper,"Every supported species and coat plays a bounded random one-shot only after sustained idle, locks facing, and returns to idle")
	check(independent,"Purely cosmetic scheduling consumes no gameplay RNG, movement, mode or health")
	check(cancel,"Movement, attacks, threat, stun, wound, status, warning and flee interrupt immediately")
	var unsupported:=true
	for id:String in ["bandit","small_demon","penitent","cantor","dragon","drake","skeleton","bee_swarm","bat_swarm","giant_toad","giant_snake","king_cobra","winged_snake","two_legged_snake"]:
		var d=configure(game,id)
		unsupported=unsupported and not Idle.supported(d)
		clock_tick(d,99.)
		unsupported=unsupported and d.idle_action_clip==""
	check(unsupported,"Human bandits, toads, snakes, dragons, demons, skeletons and swarms receive no new idle actions")

func audit_art(game)->void:
	var models:Dictionary=game.SHADOW_VOXELS.get_meta("models")
	var exact:=true
	var total:=0
	for id:String in Idle.OPTIONS.keys()+Kind.VARIANTS.keys():
		if id=="cynocephalus":continue
		var d=configure(game,id)
		var family:=Kind.family(id)
		# Crow shipped Idle, Peck and Fly together. Its caster indices are
		# absolute in the original 34-pose caster; the new Fall has its own caster.
		var crow:=family=="crow"
		var model_id:=family if crow else family+"_idle"
		var shadow_start:=0 if crow else int(Idle.SHADOW_START[family])
		var sheet:Dictionary=game.painting._creature_sheet(id)
		if sheet.is_empty() or not models.has(model_id):
			check(false,id+" idle art and voxel model are registered");continue
		var clips:Dictionary=sheet.atlas.get_meta("clips")
		var required:Dictionary=Idle.OPTIONS[family]
		var count:=0
		for clip:String in required:
			if not clips.has(clip):
				exact=false;continue
			var span:Vector2i=clips[clip]
			count+=span.y
			for heading in 8:
				var axis:=Vector2.from_angle(heading*TAU/8.)
				# Audit every new bird action frame, and the original start,
				# middle and end witnesses for all other creatures as before.
				var frames_to_check:Array=range(span.y) if crow else [0,span.y/2,span.y-1]
				for f:int in frames_to_check:
					force(d,clip,(f+.4)/span.y,axis)
					game.enemies.assign([d])
					var pose:Dictionary=game.painting.creature_pose(d)
					var caster:Dictionary=game.painting.enemy_shadow_pose(d)
					game._bind_actor_shadows()
					var slots:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
					var axes:PackedVector4Array=game.light.get_shader_parameter("actor_shadow_axis")
					var expected:int=int(models[model_id].first)+span.x+f-shadow_start+1
					exact=exact and pose.clip==clip and pose.facing.is_equal_approx(axis) and caster.frame==span.x+f and caster.heading==heading and slots[0]==expected
					if crow:exact=exact and Vector2(axes[0].x,axes[0].y).is_equal_approx(axis)
					total+=1
		if crow:
			exact=exact and clips=={"Idle":Vector2i(0,6),"Peck":Vector2i(6,12),"Fly":Vector2i(18,16),"Fall":Vector2i(34,12)} and count==12 and models[model_id].bounds.size()==34 and models.crow_fall.bounds.size()==12
		else:exact=exact and models[model_id].bounds.size()==count
	check(exact and total>=552,"Actual pigment pose and local voxel IDs agree for every native direction and sampled action frame (%d)"%total)
	var cyno=configure(game,"cynocephalus")
	var cyno_ok:=true
	for clip:String in Idle.OPTIONS.cynocephalus:
		for heading in 8:
			force(cyno,clip,.5,Vector2.from_angle(heading*TAU/8.))
			var pose:Dictionary=Bandits.pose(cyno,0.)
			cyno_ok=cyno_ok and pose.clip==clip and pose.heading==heading
	check(cyno_ok,"Actual modular Cynocephalus bandit pose uses the head-only action and committed headings")
	check(Idle.OPTIONS.cynocephalus.keys()==["IdleYawn"],"Only the yawn is eligible for Cynocephalus scheduling")
	force(cyno,"IdleShake",.5,Vector2.DOWN)
	clock_tick(cyno,.1)
	check(cyno.idle_action_clip.is_empty() and not Idle.active(cyno) and Bandits.pose(cyno,0.).clip=="Idle","Removed action cannot survive into scheduling or pose selection")

func actual_floor()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	current_scene.open_destination("expedition")
	await frames()
	var demo=current_scene.active
	demo.store.directory="user://ambient-idle-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo._enter_floor(0);await frames()
	var game=demo.stage
	demo.set_process(false);game.set_process(false);game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.settings.godmode=true
	game.enemies.clear()
	game.actor_by_id.clear()
	game.player=game.plan.entry
	var points:Array=game.plan.rooms.filter(func(p):return Vector2(p).distance_to(game.player)>245. and game._actor_position_clear(p,14.))
	check(not points.is_empty(),"Actual dungeon has a legal point outside hostile sensing")
	if points.is_empty():return
	var d=configure(game,"wolf")
	d.pos=points[0];d.mode="idle";d.idle_action_wait=.001
	game.enemies.append(d)
	var at:Vector2=d.pos
	var hp:float=d.hp
	game._physics_process(1./60.)
	check(Idle.active(d) and d.pos==at and d.hp==hp and d.mode=="idle","Actual production dungeon ticks an unoccupied wolf's idle action without moving it")
	var phase:float=d.idle_action_phase
	game.paused=true;game._physics_process(.05);game.paused=false
	check(d.idle_action_phase==phase,"Pausing freezes the active idle action")
	game.player=d.pos+Vector2(38,0)
	game._physics_process(1./60.)
	check(not Idle.active(d) and d.idle_action_clip.is_empty(),"Actual approaching player immediately interrupts the cosmetic action")
	game.enemies.clear()
	game.player=game.plan.entry
	var cyno=configure(game,"cynocephalus")
	cyno.pos=at;cyno.mode="idle";cyno.idle_action_wait=.001
	game.enemies.append(cyno)
	game._physics_process(1./60.)
	check(Idle.active(cyno) and Bandits.pose(cyno,game.clock).clip==cyno.idle_action_clip and cyno.pos==at,"Actual dormant Cynocephalus bandit automatically selects the cosmetic head action")

func run()->void:
	change_scene_to_file("res://abbey.tscn")
	await frames()
	var game=current_scene
	game.set_process(false);game.set_physics_process(false)
	game.enemies.clear()
	audit_scheduler(game)
	if "--scheduler-only" not in OS.get_cmdline_user_args():audit_art(game)
	await actual_floor()
	print("Ambient idle audit: ",checks," checks, ",failures," failures")
	quit(failures)
