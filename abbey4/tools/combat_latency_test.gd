extends SceneTree

const Cut=preload("res://blade.gd")
var checks:=0
var failures:=0
var graphical:=false
var baseline_only:=false

func _initialize()->void:
	baseline_only="--baseline" in OS.get_cmdline_user_args()
	graphical=DisplayServer.get_name()!="headless"
	run.call_deferred()

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func ms(start:int)->float:
	return float(Time.get_ticks_usec()-start)/1000.

func frame_cost(game)->float:
	var start:=Time.get_ticks_usec()
	game._process(0.)
	await process_frame
	if graphical:
		await RenderingServer.frame_post_draw
		# A fixed readback fences real GPU execution in both comparisons.
		game.lit.get_texture().get_image()
	return ms(start)

func print_cost(label:String,value:float)->void:
	print(label,": ",snappedf(value,.001)," ms")

func prep(game,item:String,charged:bool=false,clear_enemies:=true)->void:
	game.player=Vector2(806,328)
	game.direction=Vector2.RIGHT
	game.hold_direction=game.direction
	game.velocity=Vector2.ZERO
	game.impulse=Vector2.ZERO
	game.hp=100
	game.dodge=0.
	game.dodge_queue=0.
	game.broken=0.
	game.stamina=100.
	game.invulnerable=0.
	game.swing=0.
	game.mace_hit_cooldown=0.
	game.swing_id+=1
	game.strike_condition_id=-1
	game.attack_linger_frames_left=0
	game.attack_pose_hold=false
	game.attack_queue=0.
	game.attack_held=false
	game.tap_left=0.
	game.released_after_tap=false
	game.queued_stab=false
	game.swing_alt=charged
	game.slash_index=0
	if clear_enemies: game.enemies.clear()
	game.inventory.body.right_arm=item
	game.inventory.body.left_arm="shield"
	game.inventory.set_condition(item,1.,false)
	game.inventory.set_condition("shield",1.,false)
	game.painting.touched.clear()
	game.painting.inner_touched.clear()
	game.painting.head_touched.clear()
	game.painting.sword_touched.clear()
	game.painting.traced_id=-1
	game.painting.sword_motion=null

func tap(game,button:=MOUSE_BUTTON_LEFT)->void:
	for pressing in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=button
		event.pressed=pressing
		game._input(event)

func find_enemy(game,charged:bool)->Vector2:
	# Find an actual visible head/sprite overlap at roughly midstroke.
	prep(game,"mace",charged)
	game.cut=4 if charged else 0
	game.swing_duration=Cut.attack_duration("mace",charged)
	game.swing=Cut.release_time("mace")*.64
	game.attack_pose_hold=true
	game.strike_condition_id=game.swing_id
	game.strike_condition_weapon="mace"
	var scene=game.painting
	var d=game.Devil.new()
	d.hp=8.
	d.max_hp=8.
	d.radius=13.
	var selected:=Vector2.INF
	var best_gap:=999
	for radius:float in [45.,55.,65.,75.,85.]:
		for side in range(-4,5):
			d.pos=game.player+Vector2.from_angle(side*PI/12.)*radius
			if not game._clear_path(game.player,d.pos): continue
			game.enemies.assign([d])
			scene.touched.clear()
			scene.inner_touched.clear()
			scene.head_touched.clear()
			scene.sword_motion_id=-1
			scene.sword_motion_frame=3
			scene.sword_motion=null
			scene.trace_headless()
			var rank:int=game._head_hit_rank(d)
			if rank<2147483647 and posmod(rank,1024)<145:
				var gap:=absi(posmod(rank,1024)-85)
				if gap<best_gap:
					best_gap=gap
					selected=d.pos
	return selected

func measure_strike(game,charged:bool,target:Vector2,lethal:bool)->void:
	prep(game,"mace",charged)
	var d=game.Devil.new()
	d.hp=.2 if lethal else 8.
	d.max_hp=8.
	d.pos=target
	d.radius=13.
	game.enemies.assign([d])
	tap(game)
	if charged: tap(game)
	var hit:=false
	var strike_ms:=0.
	var other_max:=0.
	for i in 100:
		var before_hp:float=d.hp
		var start:=Time.get_ticks_usec()
		game._knight(1./60.,Vector2.ZERO,false)
		var spent:=ms(start)
		if d.hp<before_hp:
			hit=true
			strike_ms=spent
			break
		other_max=maxf(other_max,spent)
	var label:="mace "+("charged" if charged else "normal")+" "+("lethal" if lethal else "nonlethal")
	check(hit,label+" physical hit not reached")
	print_cost(label+" collision+damage CPU",strike_ms)
	print_cost(label+" other max pose CPU",other_max)
	print_cost(label+" first post-impact frame",await frame_cost(game))
	check(game._mace_recoiling() and game.painting.mace_impact_swing==game.swing_id,label+" lost recoil")

func prepare_sword_pose(game)->void:
	prep(game,"sword")
	game.cut=Cut.attack_cut("sword",false,0)
	game.swing_duration=Cut.attack_duration("sword",false)
	game.swing=Cut.release_time("sword")*.64
	game.attack_pose_hold=true
	game.strike_condition_id=game.swing_id
	game.strike_condition_weapon="sword"
	game.strike_condition_factor=game.inventory.weapon_multiplier("sword")

func find_dense_sword_pack(game)->Array:
	# A deliberately dense cluster is a repeatable worst case for the exact
	# per-target contact path. Each separate sprite must still be found by the
	# real native sword raster and receive its own one-hit ledger entry.
	var offsets:Array[Vector2]=[]
	for i in 12:
		offsets.append(Vector2(float(i%4-2)*2.,float(floori(float(i)/4.)-1)*2.))
	for radius:float in [42.,50.,58.,66.,74.,82.,90.]:
		for side in range(-4,5):
			prepare_sword_pose(game)
			var center:Vector2=game.player+Vector2.from_angle(side*PI/12.)*radius
			for offset in offsets:
				var d=game.Devil.new()
				d.hp=8.;d.max_hp=8.;d.radius=13.
				d.pos=center+offset
				game.enemies.append(d)
			game.painting.trace_headless()
			if game.enemies.all(func(d):return game.painting.touched.get(d,-1)==game.swing_id):
				return offsets.map(func(offset):return center+offset)
	return []

func measure_multi_target(game,positions:Array)->void:
	if positions.size()!=12:
		check(false,"Could not construct twelve exact sword-contact targets")
		return
	for count:int in [1,4,8,12]:
		var values:Array[float]=[]
		var all_hit:=true
		for repetition in 5:
			prepare_sword_pose(game)
			for index in count:
				var d=game.Devil.new()
				d.hp=8.;d.max_hp=8.;d.radius=13.;d.pos=positions[index]
				game.enemies.append(d)
			var started:=Time.get_ticks_usec()
			game.painting.trace_headless()
			game._sweep()
			values.append(float(Time.get_ticks_usec()-started)/1000.)
			all_hit=all_hit and game.enemies.all(func(d):return d.hp<8.)
		values.sort()
		var median:=values[floori(float(values.size())*.5)]
		var p95:=values[mini(values.size()-1,ceili(float(values.size())*.95)-1)]
		print("Sword ",count,"-target exact trace+damage: median ",snappedf(median,.001)," ms; p95 ",snappedf(p95,.001)," ms; max ",snappedf(values[-1],.001)," ms")
		check(all_hit,"One sword stroke damages every target in the "+str(count)+"-target stress pack exactly once")

func timing_audit(game)->void:
	# The real input handler must accept the expanded boundary BEFORE
	# contact, with no change to the RMB shield-bash gesture.
	for rate:float in [1.,1.5]:
		game.settings.attack_speed=rate
		for item in ["sword","torch","mace","spear"]:
			prep(game,item)
			var original:float=game.inventory.condition_of(item)
			tap(game)
			var frames:=floori(.267*60./rate)
			for i in frames:
				game.tap_left=maxf(0.,game.tap_left-1./60.)
				game._knight(1./60.,Vector2.ZERO,false)
			tap(game)
			check(game.swing_alt and game.cut==Cut.attack_cut(item,true,game.slash_index),item+" missed expanded late conversion at "+str(rate))
			check(game.inventory.condition_of(item)==original,item+" paid durability before physical contact")
		# Late right-button clicks must not become a bash.
		prep(game,"sword")
		game.bash_tap_left=0.
		game.bash_queued=false
		game.bash_rmb_held=false
		game.bash_released=false
		tap(game,MOUSE_BUTTON_RIGHT)
		game.bash_tap_left=maxf(0.,game.bash_tap_left-.24/rate)
		tap(game,MOUSE_BUTTON_RIGHT)
		check(not game.bash_queued,"RMB window was unintentionally widened")
	game.settings.attack_speed=1.

func run()->void:
	if graphical: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("dungeon")
	await process_frame
	var game=flow.active
	game.set_process(false)
	game.set_physics_process(false)
	game.phase=game.Phase.FIGHT
	game.exploration=true
	game.mouse_in_window=false
	game.settings.attack_speed=1.
	game.settings.attack_linger_frames=6.
	game.settings.godmode=false
	game.crt=false
	game.enemies.clear()
	var eq=flow.equipment
	eq.open(game.inventory)
	await process_frame
	eq.close()
	await process_frame
	var cell_id:int=eq.grid_cells[0].get_instance_id()
	var refresh_start:=Time.get_ticks_usec()
	for i in 3: eq._refresh()
	print_cost("hidden inventory explicit refresh mean",ms(refresh_start)/3.)
	cell_id=eq.grid_cells[0].get_instance_id()
	var d=game.Devil.new()
	d.pos=game.player+Vector2(30,0)
	d.radius=13.
	for i in 3:
		prep(game,"sword")
		var before_frame:=await frame_cost(game)
		game.guard=false
		game.inventory.set_condition("chestplate",1.,false)
		var start:=Time.get_ticks_usec()
		game._receive(d)
		print_cost("incoming hit CPU",ms(start))
		print_cost("incoming baseline frame",before_frame)
		print_cost("incoming post-hit frame",await frame_cost(game))
		check(game.hp<100,"Incoming enemy hit lost HP damage")
	var rebuilt:bool=eq.grid_cells[0].get_instance_id()!=cell_id
	print("Hidden inventory cells rebuilt: ",rebuilt)
	if not baseline_only:
		check(not rebuilt,"Closed equipment rebuilt during hit")
		eq.open(game.inventory)
		# The pooled cells must be retained, but their wear data must reflect the authoritative gear.
		var current_wear:float=game.inventory.condition_of("chestplate")
		var chest_cell=eq.body_cells["chest"]
		check(eq.grid_cells[0].get_instance_id()==cell_id and current_wear<1. and chest_cell.item_id=="chestplate" and is_equal_approx(chest_cell.condition_fraction,current_wear) and chest_cell.details==game.inventory.item_tooltip("chestplate"),"Reopened inventory retains cells while synchronizing changed armor condition and tooltip")
		eq.close()
	game.painting.paving.remains.clear()
	# Long-running floors: leave thousands of already persisted pigment
	# marks in place before measuring another hit and material update.
	for i in 4300:
		game.painting.paving.remains.append({"rect":Rect2(620+posmod(i*13,420),180+posmod(i*19,280),4,4),"color":Color("64171b",.85)})
	game.painting.paving.queue_redraw()
	await frame_cost(game)
	var stable:=await frame_cost(game)
	var blood_start:=Time.get_ticks_usec()
	game.painting.bleed(game.player,1.,true)
	print_cost("blood append CPU",ms(blood_start))
	print_cost("4300-mark stable frame",stable)
	print_cost("4300-mark blood-hit frame",await frame_cost(game))
	game.painting.paving.remains.clear()
	game.painting.paving.queue_redraw()
	await frame_cost(game)
	for charged:bool in [false,true]:
		var target:=find_enemy(game,charged)
		check(target.is_finite(),"No physical target for latency probe")
		if target.is_finite():
			await measure_strike(game,charged,target,false)
			await measure_strike(game,charged,target,true)
	measure_multi_target(game,find_dense_sword_pack(game))
	if not baseline_only: timing_audit(game)
	# Exercise safety costs on a disposable seeded expedition, never slot
	# data from the user's actual save directory.
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://combat-latency-probe-"+str(Time.get_ticks_usec())
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	demo.set_process(false)
	stage.painting.paving.remains.clear()
	for i in 4300:
		stage.painting.paving.remains.append({"rect":Rect2(620+posmod(i*13,420),180+posmod(i*19,280),4,4),"color":Color("64171b",.85)})
	var prop:Dictionary={}
	for p:Dictionary in stage.plan.props:
		if p.breakable and stage.prop_active(p):
			prop=p
			break
	check(not prop.is_empty(),"No seeded breakable for checkpoint probe")
	if not prop.is_empty():
		var start:=Time.get_ticks_usec()
		stage.break_prop(prop,false)
		print_cost("destructible burst CPU",ms(start))
		start=Time.get_ticks_usec()
		stage.refresh_prop_collision()
		print_cost("destructible collision refresh",ms(start))
		start=Time.get_ticks_usec()
		check(demo.checkpoint(),"Destruction state checkpoint failed")
		print_cost("4300-mark synchronous checkpoint",ms(start))
		check(demo.store.load_slot(demo.run.slot).floors[0].broken.has(prop.id),"Destruction lost in saved run")
	print("Combat latency audit ",checks," checks; failures ",failures)
	quit(failures)
