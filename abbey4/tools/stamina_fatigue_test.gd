extends SceneTree
# Production input and fixed-tick combat, measured independently at normal,
# half, intermediate and zero stamina. Optional actual rendered jump captures.
const DT:=1./60.
const Cut=preload("res://blade.gd")
var checks:=0
var failures:=0
var g
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func frames()->void:
	await process_frame
	await process_frame
func button(which:int,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=which
	e.pressed=down
	e.position=Vector2(850,360)
	e.global_position=e.position
	root.push_input(e,true)
func tap(which:int)->void:
	button(which,true)
	button(which,false)
func jump_key()->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=KEY_SPACE
		e.pressed=down
		root.push_input(e,true)
func reset(item:String,stamina:float)->void:
	g.pause_game()
	g.resume_game()
	g.set_process(false)
	g.set_physics_process(false)
	g.exploration=true
	g.phase=g.Phase.FIGHT
	g.settings.godmode=false
	g.settings.attack_speed=1.
	g.settings.attack_linger_frames=0.
	g.settings.jump_speed=1.
	g.settings.jump_distance=1.
	g.settings.jump_cost=12.
	g.mouse_in_window=false
	g.inventory.body.right_arm=item
	g.inventory.body.left_arm="shield"
	g.inventory.set_condition(item,1.,false)
	g.inventory.set_condition("shield",1.,false)
	g.inventory.accessories.clear()
	g.player=Vector2(806,328)
	g.velocity=Vector2.ZERO
	g.impulse=Vector2.ZERO
	g.direction=Vector2.RIGHT
	g.last_walk=Vector2.ZERO
	g.hp=100
	g.stamina=stamina
	g.stamina_cap=100.
	g.swing=0.
	g.mace_hit_cooldown=0.
	g.combo_window=0.
	g.attack_linger_frames_left=0
	g.attack_pose_hold=false
	g.dodge=0.
	g.jump_prepare=0.
	g.jump_landing=0.
	g.broken=0.
	g.barrier=g.guard_capacity()
	g.shield_lock=0.
	g.repair_wait=0.
	g.guard=false
	g.shieldless_aim=false
	g.freeze=0.
	g.invulnerable=0.
	g.enemies.clear()
func attack_measure(item:String,alt:bool,stamina:float)->Vector3i:
	reset(item,stamina)
	tap(MOUSE_BUTTON_LEFT)
	if alt:tap(MOUSE_BUTTON_LEFT)
	check(g.attack_queue>0. and g.queued_stab==alt,"Real attack gesture queued for %s alt=%s at %.1f"%[item,alt,stamina])
	g._knight(DT,Vector2.ZERO,false)
	check(g.swing>0. and g.swing_alt==alt and g.stamina>=0. and is_equal_approx(g.stamina,maxf(0.,stamina-Cut.attack_cost(item,alt))),"Correct action and clamped cost for %s alt=%s at %.1f"%[item,alt,stamina])
	var release:=Cut.release_time(item)
	var endpoint:=release*(.126/.285 if g.cut==Cut.THRUST else .1824/.285)
	var counts:=Vector3i.ZERO
	for tick in 360:
		if g.swing<=0.:break
		var previous:float=g.swing
		if previous>release:counts.x+=1
		elif previous>endpoint:counts.y+=1
		else:counts.z+=1
		g._knight(DT,Vector2.ZERO,false)
		if previous<=release and previous>endpoint and g.swing>=endpoint:
			check(is_equal_approx(previous-g.swing,DT),"Active stroke advances at original 60-Hz rate")
	check(g.swing<=0. and not g.attack_pose_hold,"Recovery completes even at zero stamina")
	return counts
func bash_measure(stamina:float)->Vector3i:
	reset("sword",stamina)
	tap(MOUSE_BUTTON_RIGHT)
	tap(MOUSE_BUTTON_RIGHT)
	check(g.bash_queued,"Real double-right-click queues bash")
	var origin:Vector2=g.player
	g._knight(DT,Vector2.ZERO,false)
	check(g.bash_remaining>0. and is_equal_approx(g.stamina,maxf(0.,stamina-g.BASH_COST)),"Bash accepted and cost clamped at %.1f"%stamina)
	var counts:=Vector3i.ZERO
	for tick in 140:
		if g.bash_remaining<=0.:break
		var elapsed:float=g.BASH_SECONDS-g.bash_remaining
		if elapsed<g.BASH_WINDUP:counts.x+=1
		elif elapsed<g.BASH_STEP_END:counts.y+=1
		else:counts.z+=1
		g._knight(DT,Vector2.ZERO,false)
	check(g.bash_remaining==0. and absf(g.player.distance_to(origin)-g.BASH_STEP_SPEED*(g.BASH_STEP_END-g.BASH_WINDUP))<.2,"Complete bash retains same physical step and no extra damage")
	return counts
func jump_measure(stamina:float)->Dictionary:
	reset("sword",stamina)
	jump_key()
	check(g.dodge_queue>0.,"Real Space queues jump")
	g._knight(DT,Vector2.ZERO,false)
	var counts:=Vector3i.ZERO
	var heights:=PackedFloat32Array()
	var start:Vector2=g.player
	var flight_origin:Vector2=g.player
	var landing:Vector2=g.player
	var flew:=false
	for tick in 240:
		if g.jump_prepare>0.:
			counts.x+=1
			check(g.jump_height()==0. and g.dodge==0.,"Tired jump preparation remains grounded")
		elif g.dodge>0.:
			if not flew:flight_origin=g.player
			flew=true
			counts.y+=1
			heights.append(g.jump_height())
			landing=g.player
		elif g.jump_landing>0.:
			counts.z+=1
			check(g.jump_height()==0. and g.dodge==0.,"Landing recovery remains grounded")
		else:break
		g._knight(DT,Vector2.ZERO,false)
	check(flew and g.dodge<=0. and not g.jump_grounded_busy(),"Jump completes at every stamina level")
	check(g.stamina>=0. and g.stamina<=maxf(0.,stamina-g.settings.jump_cost)+.51,"Jump charges one clamped cost")
	return {"counts":counts,"heights":heights,"distance":landing.distance_to(flight_origin),"prep_distance":flight_origin.distance_to(start)}
func capture(name:String)->void:
	g._process(DT)
	g.painting.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	if img!=null and not img.is_empty():img.save_png(OS.get_temp_dir().path_join("fatigue-"+name+".png"))
func _initialize()->void:
	run.call_deferred()
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("dungeon")
	await frames()
	g=flow.active
	var rates:=PackedFloat32Array()
	for value in [100.,75.,50.,40.,25.,10.,0.]:
		reset("sword",value)
		rates.append(g.effort_rate())
	check(rates[0]==1. and rates[1]==1. and rates[2]==1. and rates[3]>rates[4] and rates[4]>rates[5] and rates[5]>rates[6] and rates[6]>0.,"Effort-rate threshold and continuous progression to a nonzero floor")
	for weapon in ["sword","spear","mace","torch","halberd","battle_axe"]:
		for alt in [false,true]:
			var full:=attack_measure(weapon,alt,100.)
			var empty:=attack_measure(weapon,alt,0.)
			check(empty.x>full.x and empty.z>full.z and absi(empty.y-full.y)<=1,"Slow windup/recovery but equal active stroke: %s %s %s => %s"%[weapon,alt,full,empty])
	var full:=attack_measure("sword",false,100.)
	var half:=attack_measure("sword",false,50.)
	var mid:=attack_measure("sword",false,25.)
	var empty:=attack_measure("sword",false,0.)
	check(full==half and full.x<mid.x and mid.x<empty.x and full.z<mid.z and mid.z<empty.z,"Half stamina matches full; intermediate timing is monotonic")
	reset("mace",0.)
	tap(MOUSE_BUTTON_LEFT)
	g._knight(DT,Vector2.ZERO,false)
	tap(MOUSE_BUTTON_LEFT)
	check(g.swing_alt and g.stamina==0. and g.swing_duration==Cut.MACE_CHARGE_SECONDS,"In-progress normal mace converts to charged at zero stamina")
	var bash_full:=bash_measure(100.)
	var bash_zero:=bash_measure(0.)
	check(bash_zero.x>bash_full.x and bash_zero.z>bash_full.z and absi(bash_zero.y-bash_full.y)<=1,"Bash fatigue affects readiness and recovery, never contact time")
	var jump_full:=jump_measure(100.)
	var jump_mid:=jump_measure(25.)
	var jump_zero:=jump_measure(0.)
	check(jump_full.counts.x==0 and jump_full.counts.z==0 and jump_mid.counts.x>0 and jump_mid.counts.z>0 and jump_zero.counts.x>jump_mid.counts.x and jump_zero.counts.z>jump_mid.counts.z,"Only fatigue adds graded grounded jump preparation and landing")
	check(jump_full.heights==jump_mid.heights and jump_full.heights==jump_zero.heights and is_equal_approx(jump_full.distance,jump_zero.distance),"Identical flight ticks, trajectory, peak and horizontal distance at zero stamina")
	# Measure the real initial-to-final ground displacement, including
	# the first launch tick and the terminal fractional tick.
	reset("sword",100.)
	var takeoff:Vector2=g.player
	jump_key()
	g._knight(DT,Vector2.ZERO,false)
	var flight_ticks:=1
	while g.dodge>0. and flight_ticks<80:
		g._knight(DT,Vector2.ZERO,false)
		flight_ticks+=1
	check(absf(g.player.distance_to(takeoff)-92.8*1.25)<.2 and is_equal_approx(g.jump_duration,.54/1.1) and flight_ticks<=31,"Real unobstructed jump travels exactly 25% farther with a 10% faster flight clock")
	# Tired preparations brake into the ground stance, not sliding in a
	# stationary crouch while a directional key remains held.
	reset("sword",0.)
	g.velocity=Vector2.RIGHT*122.
	jump_key()
	for i in 12:g._knight(DT,Vector2.RIGHT,false)
	check(g.jump_prepare>0. and g.velocity.is_zero_approx(),"Grounded preparation plants feet even with movement held")
	while g.jump_prepare>0.:g._knight(DT,Vector2.RIGHT,false)
	while g.dodge>0.:g._knight(DT,Vector2.RIGHT,false)
	var planted:Vector2=g.player
	for i in 8:g._knight(DT,Vector2.RIGHT,false)
	check(g.jump_landing>0. and g.player.is_equal_approx(planted),"Landing brace does not glide while recovering")
	reset("sword",0.)
	g.settings.godmode=true
	tap(MOUSE_BUTTON_LEFT)
	jump_key()
	g._knight(DT,Vector2.ZERO,false)
	check(g.stamina==100. and g.attack_effort_rate==1. and g.jump_effort_rate==1. and g.dodge>0. and g.swing>0.,"God mode retains simultaneous full-speed jump and attack")
	# Independently audit all eight native joint turnarounds. The brace keeps
	# both feet planted, lowers the hip, and preserves normal hands/materials.
	var rig=preload("res://wardrobe.gd").new()
	rig.equip(g.inventory.body,g.inventory.accessories)
	for h in range(8):
		for clip in ["JumpBrace","JumpBraceGuard"]:
			rig.render(clip,0,h)
			var feet:Vector2=rig.j.stance
			var hip:Vector2=rig.j.hip
			rig.render(clip,4,h)
			check(rig.j.stance.is_equal_approx(feet) and rig.j.hip.y>hip.y+2. and not rig.j.jump and rig.primary=="sword" and rig.secondary=="shield", "Grounded crouch preserves planted feet, held gear and native height in heading %d %s"%[h,clip])
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		reset("sword",0.)
		g.settings.global_light=.6
		jump_key()
		g._knight(DT,Vector2.ZERO,false)
		for i in 23:g._knight(DT,Vector2.ZERO,false)
		await capture("jump-brace")
		check(g.painting.knight.last[0]=="JumpBrace","Actual visible grounded brace uses modular native pose")
		while g.jump_prepare>0.:g._knight(DT,Vector2.ZERO,false)
		for i in 15:g._knight(DT,Vector2.ZERO,false)
		await capture("jump-flight")
		check(g.painting.knight.last[0]=="Jump","Actual airborne frame retains original jump asset")
		while g.dodge>0.:g._knight(DT,Vector2.ZERO,false)
		await capture("jump-landing")
		check(g.painting.knight.last[0]=="JumpBrace","Actual landing uses native grounded recovery pose")
	print("Stamina fatigue audit: %d checks, failures %d"%[checks,failures])
	quit(failures)