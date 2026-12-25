extends SceneTree

# Actual Dungeon Demo, native art and shadow binding; the two paw strikes
# use the same guarded/damage path as other animated enemy contacts.
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const DT:=1./60.
var checks:=0
var failures:=0
var game
var profile:=Kind.profile("bear")
var graphical:=false
var home:=Vector2(842,328)
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)
func fresh(distance:float,aim:=Vector2.RIGHT):
	game.enemies.clear()
	game.player=home
	game.hp=100
	game.guard=false
	game.guard_age=.40
	game.inventory.body.left_arm=""
	game.inventory.body.right_arm=""
	game.invulnerable=0.
	game.impulse=Vector2.ZERO
	game.velocity=Vector2.ZERO
	game.freeze=0.
	game.phase=game.Phase.FIGHT
	var d=game.Devil.new();game._configure_enemy(d,"bear")
	d.pos=home-aim*distance
	d.strike=aim
	d.cooldown=0.
	d.mode="idle"
	game.enemies.append(d)
	return d
func frame(d)->int:return floori(float(game.painting.creature_pose(d).phase)*12.)
func equip_guard(d)->float:
	game.inventory.body.left_arm="shield"
	game.inventory.body.right_arm="sword"
	game.inventory.set_condition("shield",1.,false)
	game.barrier=game.guard_capacity("shield")
	game.direction=game.player.direction_to(d.pos)
	game.guard=true
	game.guard_age=.4
	return game.barrier
func capture(name:String)->void:
	if not graphical:return
	game._process(0.)
	game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Demo capture "+name)
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	var atlas:Resource=load("res://art/bear_turn.tres")
	var cells:Array=atlas.get_meta("cells")
	var pivots:PackedVector2Array=atlas.get_meta("anchors")
	var color:Image=load("res://art/bear_turn.png").get_image()
	var mask:BitMap=load("res://art/bear_turn_hit_mask.res")
	var spec:Image=load("res://art/bear_turn_spec.png").get_image()
	for h in 8:
		var rest:Image=color.get_region(cells[h])
		var up:Image=color.get_region(cells[(20+4)*8+h])
		var first:Image=color.get_region(cells[(20+5)*8+h])
		var second:Image=color.get_region(cells[(20+9)*8+h])
		var last:Image=color.get_region(cells[31*8+h])
		check(up.get_data()!=rest.get_data() and up.get_used_rect().position.y<rest.get_used_rect().position.y and (up.get_used_rect().size.y>rest.get_used_rect().size.y+20 if h in [0,4] else up.get_used_rect().size.y>=rest.get_used_rect().size.y),"Reared native silhouette heading %d"%h)
		check(first.get_data()!=second.get_data() and last.get_data()==rest.get_data(),"Opposing paw contacts and exact neutral return heading %d"%h)
		var matched:=true
		for f in [4,5,7,9,10]:
			var region:Rect2i=cells[(20+f)*8+h]
			if pivots[(20+f)*8+h]!=Vector2(48,70):matched=false
			for y in region.size.y:
				for x in region.size.x:
					var p:=region.position+Vector2i(x,y)
					if color.get_pixelv(p).a!=spec.get_pixelv(p).a or (color.get_pixelv(p).a>.13)!=mask.get_bitv(p):matched=false
		check(matched,"Native raised body, two paws, matching material and hit mask heading %d"%h)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("dungeon")
	await process_frame
	await process_frame
	game=current_scene.active
	game.set_process(false);game.set_physics_process(false)
	game.paused=false;game.mouse_in_window=false
	game.settings.godmode=false
	game.settings.enemy_speed=1.;game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.
	game.settings.brightness=1.;game.settings.global_light=0.
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.accessories.clear()
	var d=fresh(float(profile.trigger)-.25)
	check(game._actor_position_clear(d.pos,d.radius) and game._clear_path(d.pos,game.player),"Real arena open approach")
	game._devil(d,DT)
	check(d.mode=="wind","Bear commits to rear-and-swipe attack")
	var hit_ticks:Array[int]=[]
	var hit_frames:Array[int]=[]
	var previous_hp:int=game.hp
	for tick in 115:
		# Run the actual full production clock, while controlling the
		# target's position to measure both possible landed contacts.
		game._combat_step(DT)
		game.player=home
		game.impulse=Vector2.ZERO
		game.velocity=Vector2.ZERO
		if game.hp!=previous_hp:
			hit_ticks.append(tick);hit_frames.append(frame(d));previous_hp=game.hp
		if hit_ticks.size()==2 and d.mode=="idle":break
	check(hit_ticks.size()==2 and hit_frames==[5,9],"Exactly two ordinary damage events at actual visible paw frames: %s %s"%[hit_ticks,hit_frames])
	check(hit_ticks.size()==2 and hit_ticks[1]-hit_ticks[0] in [39,40],"Quick .65s gap retains normal i-frame protection")
	check(game.hp==100-2*roundi(float(profile.damage)*game.inventory.damage_multiplier()),"Two swipes retain original total damage, ordinary armor path")
	check(not d.bear_followup,"Second paw is consumed exactly once")
	# First missed, second can hit independently; guard direction remains
	# effective and a shield stagger stops the rest of the committed move.
	d=fresh(float(profile.contact)-5.)
	d.mode="wind";d.timer=.001
	game.player=home+Vector2(100,0)
	game._devil(d,DT)
	check(d.mode=="recover" and d.bear_followup and game.hp==100,"First whiff does not erase the opposite-paw commitment")
	game.player=home;game.impulse=Vector2.ZERO
	var guard_before:=equip_guard(d)
	for tick in 42:game._devil(d,DT)
	check(game.hp==100 and game.barrier<guard_before and d.mode=="stagger" and not d.bear_followup,"Second stroke independently blocks and cancels into grounded recoil")
	var recoil:Dictionary=game.painting.creature_pose(d)
	check(recoil.clip=="Strike" and float(recoil.phase)>=10./12.,"Blocked upright bear descends without phantom followup")
	var blocked_barrier:float=game.barrier
	for tick in 30:game._devil(d,DT)
	check(is_equal_approx(game.barrier,blocked_barrier),"Blocked combo cannot deliver duplicate damage")
	# First contact shield interrupt cancels the queued stroke altogether.
	d=fresh(float(profile.contact)-6.)
	guard_before=equip_guard(d)
	d.mode="wind";d.timer=.001
	game._devil(d,DT)
	check(d.mode=="stagger" and not d.bear_followup and game.barrier<guard_before,"First shield block interrupts two-paw combo")
	blocked_barrier=game.barrier
	for i in 55:game._devil(d,DT)
	check(is_equal_approx(game.barrier,blocked_barrier) and game.hp==100,"Canceled second paw cannot hit later")
	# A target moving behind the committed bearing dodges both arcs.
	d=fresh(42.)
	d.mode="wind";d.timer=.001
	game.player=d.pos-Vector2(42,0)
	game._devil(d,DT)
	for i in 60:game._devil(d,DT)
	check(game.hp==100 and not d.bear_followup,"Rear target cannot be tracked by committed swipes")
	# Ordinary invulnerability is checked independently at the second paw.
	d=fresh(45.)
	d.mode="recover";d.bear_followup=true;d.timer=float(profile.recover)-float(profile.second_contact_delay)+.001
	game.invulnerable=1.
	game._devil(d,DT)
	check(game.hp==100 and not d.bear_followup,"Second contact never bypasses existing invulnerability")
	# Production renderer and shadow atlas must choose both native impact
	# frames and all eight headings from precisely the same timer.
	for h in 8:
		var aim:=Vector2.from_angle(h*TAU/8.)
		d=fresh(55.,aim)
		for f in [5,9]:
			d.mode="recover";d.timer=float(profile.recover) if f==5 else float(profile.recover)-float(profile.second_contact_delay)-.0001
			game._bind_actor_shadows()
			var pose:Dictionary=game.painting.enemy_shadow_pose(d)
			check(int(pose.frame)==20+f and int(pose.heading)==h,"Real native shadow bound to attack %d heading %d"%[f,h])
			if graphical and h in [1,2]:
				game.inventory.body.left_arm="torch"
				game.inventory.set_condition("torch",1.,false)
				game.settings.global_light=0.
				await capture("bear-double-contact-%d-%d.png"%[f,h])
	# Studio Test uses the same piecewise native attack clock and both
	# contact frames, including a complete return to quadrupedal posture.
	var rig:=Rig.new();rig.select_entity("bear")
	var preview:=Area.new();preview.configure_preview(rig,"bear",{})
	root.add_child(preview);await process_frame
	preview.set_physics_process(false)
	preview.request_enemy_action(rig.action())
	var frames:Array[int]=[]
	for tick in 105:
		preview.advance_preview(DT,Vector2.ZERO,false,false)
		if preview.pose_clip=="Strike" and preview.pose_frame not in frames:frames.append(preview.pose_frame)
	check(frames.size()==12 and frames.has(5) and frames.has(9) and preview.enemy_action.is_empty(),"Studio Test plays all rear, both contact paws and final recovery frames")
	preview.queue_free();await process_frame
	# Real expedition save/re-entry between the two strokes.
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://bear-double-regression"
	demo.seed_text="42";demo._start_run();demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false)
	var count:int=stage.enemies.size()
	stage.spawn_random("bear",true)
	check(stage.enemies.size()==count+1,"Real expedition debug bear spawns")
	if stage.enemies.size()==count+1:
		var bear=stage.enemies[-1]
		bear.mode="recover";bear.timer=.65;bear.bear_followup=true;bear.bear_rear_interrupted=false
		stage.snapshot()
		demo._enter_floor(1);await process_frame
		demo._enter_floor(0)
		stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		await process_frame
		var restored=stage.enemies.filter(func(e):return e.creature=="bear")
		print("Restored bears: ",restored.size()," queued=",restored[0].bear_followup if restored.size()>0 else false," timer=",restored[0].timer if restored.size()>0 else -1.)
		check(restored.size()==1 and restored[0].bear_followup and absf(float(restored[0].timer)-.65)<=DT+.001,"Pending second paw and timer survive real floor re-entry")
	print("Bear double attack audit: %d checks, %d failures"%[checks,failures])
	quit(failures>0)
