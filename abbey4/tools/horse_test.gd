extends SceneTree

const Art=preload("res://horse_art.gd")
const Bindings=preload("res://input_bindings.gd")
const Drive=preload("res://horse_drive.gd")
const Rig=preload("res://wardrobe.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const World=preload("res://world_view.gd")
const Cut=preload("res://blade.gd")
var checks:=0
var failures:=0
var out:String

func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func _initialize()->void:test.call_deferred()

func key(code:int,pressed:bool)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=pressed
	event.shift_pressed=pressed and code==KEY_SHIFT
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func freeze(stage)->void:
	stage.set_process(false)
	stage.set_physics_process(false)

func screenshot(stage,name:String)->void:
	stage._process(0.)
	if stage.get("painting")!=null:stage.painting.queue_redraw()
	else:stage.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))

func audit_atlas()->void:
	var base:Image=Art.COLOR.get_image()
	var material:Image=Art.MATERIAL.get_image()
	var fore:Image=Art.FORE.get_image()
	var extra:Image=Art.FORE_MATERIAL.get_image()
	check(base.get_size()==Vector2i(Art.CELL.x*8,Art.CELL.y*16) and base.get_size()==material.get_size() and base.get_size()==fore.get_size() and base.get_size()==extra.get_size(),"All four exact native atlas pages share registered sheets")
	var alpha_ok:=true
	var bounds_ok:=true
	var distinct:Dictionary={}
	var total:=0
	for f in 16:
		for h in 8:
			var state:=Art.pose(Vector2.from_angle(h*TAU/8.),f>=4,(f-4+.5)/12.,(f+.25)/2.)
			var rect:=Rect2i(state.region)
			var sample:=base.get_region(rect)
			var pix:=sample.get_used_rect()
			bounds_ok=bounds_ok and state.stirrups.size()==2 and state.stirrups[0].distance_to(state.stirrups[1])>=2. and pix.has_area() and pix.position.x>0 and pix.position.y>0 and pix.end.x<Art.CELL.x and pix.end.y<Art.CELL.y and absf(Vector2(state.rider).x)<=4. and Vector2(state.rider).y<=-14.
			if f>=4:distinct[hash(sample.get_data())]=true
			for y in range(pix.position.y,pix.end.y):
				for x in range(pix.position.x,pix.end.x):
					var cell:=rect.position+Vector2i(x,y)
					var b:=base.get_pixelv(cell).a>.5
					var m:=material.get_pixelv(cell).a>.5
					var a:=fore.get_pixelv(cell).a>.5
					var e:=extra.get_pixelv(cell).a>.5
					alpha_ok=alpha_ok and b==m and a==e and (not a or b)
					total+=int(b)
	check(alpha_ok and total>65000,"Registered spec/foreground alpha matches actual pigment ("+str(total)+" native texels)")
	check(bounds_ok and distinct.size()==96,"Eight headings and twelve unique gallop frames each retain generous transparent padding and fixed saddle registration")

func mounted_sheet()->void:
	var rig:=Rig.new()
	# Actual dye/plate/shield assets and exact production layer coordinates.
	rig.look.merge({"tunic":true,"surcoat":true,"chest":"chestplate","head":"helmet","right_arm":"sword","left_arm":"shield"},true)
	var cell:=Vector2i(116,96)
	var sheet:=Image.create_empty(cell.x*8,cell.y*4,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("494532"))
	var base:=Art.COLOR.get_image()
	var fore:=Art.FORE.get_image()
	var all_nonempty:=true
	for row in 4:
		for h in 8:
			var state:=Art.pose(Vector2.from_angle(h*TAU/8.),row>0,.25*row,0.)
			var at:=Vector2i(h*cell.x+cell.x/2,row*cell.y+72)
			rig.mounted_heading=h
			rig.mount_stirrups=state.stirrups
			var clip:="Idle" if row<2 else "Slash" if Cut.CLIPS.has("Slash") else Cut.CLIPS[0]
			if row==3:
				rig.look.right_arm="spear"
				clip="Jab"
			else:rig.look.right_arm="sword"
			rig.render(clip,0 if row<2 else 8,h,0.,Vector2.from_angle(h*TAU/8.))
			var pose:=base.get_region(Rect2i(state.region))
			var over:=fore.get_region(Rect2i(state.region))
			sheet.blend_rect(pose,Rect2i(Vector2i.ZERO,Art.CELL),at-Art.ANCHOR)
			var rider:=Vector2i(Vector2(state.rider)*.5)
			sheet.blend_rect(rig.pixels,Rect2i(Vector2i.ZERO,rig.pixels.get_size()),at+rider-Vector2i(rig.ANCHOR))
			if state.tall_neck:sheet.blend_rect(over,Rect2i(Vector2i.ZERO,Art.CELL),at-Art.ANCHOR)
			if rig.mounted_shield_box.has_area():
				sheet.blend_rect(rig.mounted_shield_pixels,Rect2i(Vector2i.ZERO,rig.mounted_shield_box.size),at+rider-Vector2i(rig.ANCHOR)+rig.mounted_shield_box.position)
			all_nonempty=all_nonempty and rig.pixels.get_used_rect().has_area()
	check(all_nonempty,"All mounted modular idle, gallop, sword and spear positions render at their saddle anchors")
	if "--preview" in OS.get_cmdline_user_args():
		sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
		sheet.save_png(out.path_join("mounted-native-audit.png"))

func drive_audit()->void:
	var drive:=Drive.new()
	drive.reset(Vector2.RIGHT)
	var first:=drive.advance(Vector2.RIGHT,1./60.).length()
	for i in 119:drive.advance(Vector2.RIGHT,1./60.)
	check(first<8. and is_equal_approx(drive.speed,Drive.TOP_SPEED),"Mounted combat starts slowly and reaches charge speed on a sustained straight line")
	drive.advance(Vector2.ZERO,.25)
	check(drive.speed>Drive.TOP_SPEED*.80,"Releasing movement preserves substantial coasting speed")
	var last:=drive.speed
	var prior:=drive.heading
	drive.advance(Vector2.LEFT,1./60.)
	check(drive.heading.dot(prior)>.95 and drive.speed<last,"Sharp reversal brakes and turns gradually rather than snapping momentum")
	drive.resolved(Vector2.ZERO,Vector2.ZERO,1./60.)
	check(drive.speed==0. and drive.actual_speed==0.,"Blocked momentum cannot multiply damage")
	check(Drive.attack_scale(0.)==1. and Drive.attack_scale(Drive.TOP_SPEED)>2. and Drive.attack_scale(150.)<Drive.attack_scale(250.),"Attack damage multiplier is monotonic with resolved speed")

func _party_records()->Array:
	var knight:=Rig.DEFAULT.duplicate(true)
	knight.tunic=true
	knight.right_arm="sword"
	knight.left_arm="plain_wooden_shield"
	return [{"id":"Anna","name":"Anna","role":"woman","body":"female","combat":false,"hp":100.,"price":5,"look":{"skin":0,"dress":Color("793b46")}},
		{"id":"Conrad","name":"Conrad","role":"elder","body":"elder","combat":false,"hp":100.,"price":5,"look":{"skin":0,"cloth":Color("67684a")}},
		{"id":"Sir Albert","name":"Sir Albert","role":"knight","body":"male","combat":true,"hp":100.,"price":5,"look":knight},
		{"id":"Sir John","name":"Sir John","role":"knight","body":"male","combat":true,"hp":100.,"price":5,"look":knight}]

func audit_contacts(stage)->void:
	var owner_at:Vector2=stage.player
	stage.player=Vector2(stage.plan.rooms[1])
	stage.horse_drive.speed=Drive.TOP_SPEED
	stage.horse_drive.actual_speed=Drive.TOP_SPEED
	stage.attack_pose_hold=true
	var tested:=0
	var success:=0
	for test_spec in [["sword",0,false],["sword",Cut.THRUST,false],["spear",Cut.THRUST,false],["spear",0,true],["mace",0,false],["mace",0,true],["halberd",0,false],["halberd",Cut.THRUST,true],["battle_axe",0,false],["battle_axe",0,true],["torch",0,false],["torch",Cut.THRUST,true]]:
		for left in [false,true]:
			var weapon:String=test_spec[0]
			stage.inventory.body.left_arm=weapon if left else "shield"
			stage.inventory.body.right_arm="shield" if left else weapon
			stage.inventory.set_condition(weapon,1.,false)
			var heading:=4 if left else 0
			var axis:=Vector2.from_angle(heading*TAU/8.)
			stage.direction=axis
			stage.hold_direction=axis
			stage.horse_drive.heading=axis
			stage.cut=int(test_spec[1])
			stage.swing_alt=bool(test_spec[2])
			stage.swing_id+=1
			stage.strike_condition_id=-1
			stage.mace_recoil_swing=-1
			stage.swing=Cut.release_time(weapon)*.64
			stage.painting.touched.clear()
			stage.painting.inner_touched.clear()
			stage.painting.sword_touched.clear()
			stage.painting.clear_head_contacts()
			stage.painting.sword_motion=null
			# Every target is a real existing enemy atlas/mask, not a synthetic
			# hit registration. Cover the plausible arc next to the mount.
			var enemies:Array=[]
			for depth:float in [34.,53.,75.,98.]:
				for lateral:float in [-22.,0.,22.]:
					var d=stage.Devil.new()
					d.pos=stage.player+axis*depth+axis.orthogonal()*lateral
					d.hp=100.
					enemies.append(d)
			stage.enemies.assign(enemies)
			stage.painting.trace_headless(true)
			var hits:int=stage.painting.touched.values().count(stage.swing_id)
			tested+=1
			if hits>0:success+=1
			else:print("No actual mounted mask contact: ",weapon," alt ",stage.swing_alt," left ",left)
	check(tested==24 and success==tested,"Real mounted weapon/creature masks overlap for every normal and special attack, both hands ("+str(success)+"/"+str(tested)+")")
	stage.enemies.clear()
	stage.painting.touched.clear()
	stage.painting.inner_touched.clear()
	stage.painting.sword_touched.clear()
	stage.painting.clear_head_contacts()
	stage.painting.sword_motion=null
	stage.painting.traced_id=-1
	stage.swing=0.
	stage.swing_alt=false
	stage.attack_pose_hold=false
	stage.player=owner_at

func audit_mounted_dodge(stage)->void:
	var dt:=1./60.
	var origin:Vector2=stage.player
	var stamina_before:float=stage.stamina
	stage.direction=Vector2.RIGHT
	stage.last_walk=Vector2.RIGHT
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	stage.horse_drive.reset(Vector2.RIGHT)
	var weak=stage.Devil.new()
	weak.hp=3.
	weak.pos=origin+Vector2.RIGHT*(Drive.RAM_FRONT+8.)
	stage.enemies.assign([weak])
	# Real binding (Space) passes through the production _input and queues
	# the ordinary dodge. No movement held: a jump must never become a charge.
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	var queued:bool=stage.dodge_queue>0.
	stage._knight(dt,stage._move_vector(),false)
	var jumped:bool=stage.dodge>0.
	for i in 180:
		if stage.dodge<=0.:break
		stage._knight(dt,stage._move_vector(),false)
	check(queued and jumped and stage.dodge<=0. and stage.player.distance_to(origin)<.02 and stage.horse_drive.actual_speed<.02 and weak.hp==3. and stage.player_attack_speed_multiplier()==1.,"Actual stationary mounted jump cannot launch a charge, ram, or multiply weapon damage")
	stage.enemies.clear()
	stage.player=origin
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.velocity=Vector2.ZERO
	var tuning:float=float(stage.settings.move_speed)
	# Earn speed with actual directional input and the complete production
	# knight movement, then request the opposite steering and a dodge.
	key(KEY_D,true)
	for i in 120:
		stage._knight(dt,stage._move_vector(),false)
		if stage.horse_drive.actual_speed>=Drive.TOP_SPEED*tuning*.90:break
	key(KEY_D,false)
	var prior_speed:float=stage.horse_drive.speed
	var prior_axis:Vector2=stage.horse_drive.heading
	var earned:bool=prior_speed>=Drive.RAM_THRESHOLD*tuning
	var behind=stage.Devil.new()
	behind.hp=3.
	behind.pos=stage.player-prior_axis*(Drive.RAM_FRONT+8.)
	stage.enemies.assign([behind])
	key(KEY_A,true)
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	queued=stage.dodge_queue>0.
	stage._knight(dt,stage._move_vector(),false)
	var first_braked:bool=stage.horse_drive.speed<prior_speed and stage.horse_drive.heading.dot(prior_axis)>.95
	jumped=stage.dodge>0.
	var bounded:=true
	for i in 180:
		if stage.dodge<=0.:break
		var speed_before:float=stage.horse_drive.speed
		var axis_before:Vector2=stage.horse_drive.heading
		stage._knight(dt,stage._move_vector(),false)
		bounded=bounded and stage.horse_drive.speed<=speed_before+Drive.ACCELERATION*tuning*dt+.05 and absf(angle_difference(axis_before.angle(),stage.horse_drive.heading.angle()))<=7.5*dt+.001 and stage.horse_drive.actual_speed<=stage.horse_drive.speed+.05
	key(KEY_A,false)
	var at_release:float=stage.horse_drive.speed
	stage._knight(dt,stage._move_vector(),false)
	check(earned and queued and jumped and first_braked and behind.hp==3.,"Actual reverse mounted dodge brakes and turns gradually, never instantly reverses into a rear ram")
	check(bounded and stage.dodge<=0. and stage.horse_drive.speed<=at_release+.05,"Throughout and after mounted dodge, speed and heading obey the normal charge envelope and release coasts")
	stage.enemies.clear()
	stage.player=origin
	stage.dodge=0.
	stage.dodge_queue=0.
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	stage.stamina=stamina_before

func _real_bash_tap()->void:
	for down in [true,false,true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_RIGHT
		event.pressed=down
		event.position=Vector2(850,360)
		event.global_position=event.position
		root.push_input(event,true)

func audit_mounted_bash(stage)->void:
	var dt:=1./60.
	var origin:Vector2=stage.player
	var stamina_before:float=stage.stamina
	var god_before:bool=stage.settings.godmode
	stage.settings.godmode=false
	stage.mouse_in_window=false
	stage.direction=Vector2.RIGHT
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm="shield"
	stage.inventory.set_condition("shield",1.,false)
	stage.barrier=stage.guard_capacity()
	stage.shield_lock=0.
	stage.broken=0.
	stage.stamina=100.
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	stage.parry=0.
	stage.painting.sparks.clear()
	# Shield direction is intentionally perpendicular to the horse itself.
	# A stationary rider can bash an adjacent target; the horse must neither
	# slide toward the shield reticle nor acquire charge damage/momentum.
	stage.horse_drive.reset(Vector2.UP)
	var target=stage.Devil.new()
	target.hp=20.
	target.pos=origin+Vector2.RIGHT*45.
	stage.enemies.assign([target])
	_real_bash_tap()
	var queued:bool=stage.bash_queued
	stage._knight(dt,stage._move_vector(),false)
	var paid_pose:bool=stage.shield_pose() and stage.bash_remaining>0. and is_equal_approx(stage.stamina,100.-stage.BASH_COST)
	for i in 30:
		if stage.bash_remaining<=0.:break
		stage._knight(dt,stage._move_vector(),false)
	check(queued and paid_pose and stage.bash_remaining<=0. and stage.player.distance_to(origin)<.02 and stage.horse_drive.heading.dot(Vector2.UP)>.999 and stage.horse_drive.speed<.02 and stage.player_attack_speed_multiplier()==1.,"Actual perpendicular stationary mounted double-RMB bashes without fake lunge, turning, instant charge or extra stamina cost")
	check(target.hp==20. and target.mode=="stagger" and target.velocity.x>0. and stage.parry>1. and stage.painting.sparks.size()==38,"Mounted stationary shield reticle pushes a real target without damage and emits its exact one contact-only spark/flash burst")
	stage.enemies.clear()
	stage.parry=0.
	stage.painting.sparks.clear()
	stage.player=origin
	stage.stamina=100.
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.velocity=Vector2.ZERO
	var tuning:float=float(stage.settings.move_speed)
	key(KEY_D,true)
	for i in 120:
		stage._knight(dt,stage._move_vector(),false)
		if stage.horse_drive.actual_speed>=Drive.TOP_SPEED*tuning*.90:break
	key(KEY_D,false)
	var speed_before:float=stage.horse_drive.speed
	var heading_before:Vector2=stage.horse_drive.heading
	var start:Vector2=stage.player
	var earned:=speed_before>=Drive.RAM_THRESHOLD*tuning
	var behind=stage.Devil.new()
	behind.hp=20.
	behind.pos=start-heading_before*(Drive.RAM_FRONT+8.)
	stage.enemies.assign([behind])
	stage.direction=Vector2.LEFT
	key(KEY_A,true)
	_real_bash_tap()
	queued=stage.bash_queued
	stage._knight(dt,stage._move_vector(),false)
	var maintained:bool=stage.bash_remaining>0. and stage.horse_drive.speed>speed_before-Drive.TURN_DECEL*tuning*dt-.09 and stage.horse_drive.speed<speed_before and stage.horse_drive.heading.dot(heading_before)>.95 and (Vector2(stage.player)-start).dot(heading_before)>0.
	var bounded:=true
	for i in 30:
		if stage.bash_remaining<=0.:break
		var old_speed:float=stage.horse_drive.speed
		var old_axis:Vector2=stage.horse_drive.heading
		var old_pos:Vector2=stage.player
		stage._knight(dt,stage._move_vector(),false)
		var displacement:Vector2=stage.player-old_pos
		bounded=bounded and stage.horse_drive.speed<=old_speed+Drive.ACCELERATION*tuning*dt+.05 and stage.horse_drive.speed>=old_speed-Drive.TURN_DECEL*tuning*dt-.05 and absf(angle_difference(old_axis.angle(),stage.horse_drive.heading.angle()))<=7.5*dt+.001 and (displacement.length()<.001 or displacement.normalized().dot(stage.horse_drive.heading)>.999)
	key(KEY_A,false)
	var release_speed:float=stage.horse_drive.speed
	check(earned and queued and maintained and bounded and stage.bash_remaining<=0. and release_speed>speed_before*.60 and behind.hp==20.,"Actual high-speed reverse shield bash continuously steers and brakes, cannot sideways-slide or rear-ram, and preserves earned momentum through recovery")
	stage._knight(dt,stage._move_vector(),false)
	check(stage.horse_drive.speed<=release_speed+.05 and stage.horse_drive.speed>=release_speed-Drive.COAST_DECEL*tuning*dt-.05 and stage.horse_drive.actual_speed>0.,"Releasing mounted bash steering enters ordinary coast without an end-of-action stop or implicit speed boost")
	stage.enemies.clear()
	stage.player=origin
	stage._cancel_bash()
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	stage.stamina=stamina_before
	stage.settings.godmode=god_before
	stage.parry=0.
	stage.painting.sparks.clear()

func _real_attack_tap()->void:
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=Vector2(850,360)
		event.global_position=event.position
		root.push_input(event,true)

func audit_mounted_weapon_momentum(stage)->void:
	var dt:=1./60.
	var origin:Vector2=stage.player
	var stamina_before:float=stage.stamina
	var hp_before:float=stage.hp
	var god_before:bool=stage.settings.godmode
	stage.settings.godmode=false
	stage.mouse_in_window=false
	stage.inventory.body.left_arm="shield"
	stage.enemies.clear()
	var correct:=true
	for weapon in ["sword","spear"]:
		stage.player=origin
		stage.horse_drive.reset(Vector2.UP)
		stage.direction=Vector2.RIGHT
		stage.stamina=100.
		stage.velocity=Vector2.ZERO
		stage.impulse=Vector2.ZERO
		stage.inventory.body.right_arm=weapon
		stage.inventory.set_condition(weapon,1.,false)
		var old_swing:int=stage.swing_id
		_real_attack_tap()
		var queued:bool=stage.attack_queue>0.
		var released:=false
		for i in 120:
			stage._knight(dt,stage._move_vector(),false)
			if stage.swing>0. and stage.swing<=Cut.release_time(weapon):released=true
			if released and stage.swing<=0. and stage.attack_linger_frames_left<=0:break
		correct=correct and queued and stage.swing_id==old_swing+1 and released and stage.player.distance_to(origin)<.02 and stage.impulse.length()<.02 and stage.horse_drive.actual_speed<.02 and stage.horse_drive.heading.dot(Vector2.UP)>.999
	check(correct,"Real stationary mounted sword slash and quick spear tap reach their ordinary release pose without sideways self-lunge or charge")
	stage.player=origin
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.stamina=100.
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	stage.direction=Vector2.UP
	stage.inventory.body.right_arm="sword"
	var tuning:float=float(stage.settings.move_speed)
	key(KEY_D,true)
	for i in 35:stage._knight(dt,stage._move_vector(),false)
	var before:Vector2=stage.player
	var old_id:int=stage.swing_id
	_real_attack_tap()
	var saw_release:=false
	var straight:=true
	for i in 60:
		var old_pos:Vector2=stage.player
		var old_speed:float=stage.horse_drive.speed
		stage._knight(dt,stage._move_vector(),false)
		if stage.swing>0. and stage.swing<=Cut.release_time("sword"):saw_release=true
		var moved:Vector2=stage.player-old_pos
		straight=straight and absf(moved.y)<.02 and stage.horse_drive.speed<=old_speed+Drive.ACCELERATION*tuning*dt+.05 and stage.impulse.length()<.02
		if saw_release and stage.swing<=0. and stage.attack_linger_frames_left<=0:break
	key(KEY_D,false)
	check(saw_release and stage.swing_id==old_id+1 and straight and stage.player.x>before.x and stage.horse_drive.actual_speed>Drive.RAM_THRESHOLD*tuning,"Real perpendicular sword attack during straight acceleration preserves the horse's earned directional momentum")
	# A genuine mace hit must still start native recoil and cooldown; it
	# must not shove the stationary horse backwards as an authored hand lunge.
	stage.player=origin
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.stamina=100.
	stage.direction=Vector2.RIGHT
	stage.inventory.body.right_arm="mace"
	stage.inventory.set_condition("mace",1.,false)
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	var targets:Array=[]
	for depth:float in [34.,53.,75.,98.]:
		for lateral:float in [-22.,0.,22.]:
			var d=stage.Devil.new()
			d.pos=origin+Vector2(depth,lateral)
			d.hp=20.
			targets.append(d)
	stage.enemies.assign(targets)
	_real_attack_tap()
	var recoiled:=false
	for i in 90:
		stage._knight(dt,stage._move_vector(),false)
		if stage._mace_recoiling():
			recoiled=true
			break
	check(recoiled and stage.mace_hit_cooldown>0. and targets.any(func(d):return d.hp<20.) and stage.player.distance_to(origin)<.02 and stage.impulse.length()<.02,"Actual mounted mace/creature contact keeps recoil animation, hit damage and cooldown but does not displace horse")
	stage.enemies.clear()
	stage.swing=0.
	stage.attack_linger_frames_left=0
	stage.attack_pose_hold=false
	stage.mace_hit_cooldown=0.
	stage.mace_recoil_swing=-1
	stage.painting.touched.clear()
	stage.painting.inner_touched.clear()
	stage.painting.sword_touched.clear()
	stage.painting.clear_head_contacts()
	stage.painting.sword_motion=null
	stage.painting.traced_id=-1
	stage.player=origin
	stage.horse_drive.reset(Vector2.UP)
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	stage.guard=false
	stage.invulnerable=0.
	var enemy=stage.Devil.new()
	enemy.pos=origin+Vector2.RIGHT*40.
	stage._receive(enemy)
	var hit:bool=stage.hp<hp_before and stage.impulse.x<0.
	stage._knight(dt,stage._move_vector(),false)
	check(hit and stage.player.x<origin.x-.5 and stage.horse_drive.actual_speed<.02 and stage.player_attack_speed_multiplier()==1.,"A legitimate incoming enemy hit still knocks the mounted player back without inventing ram or attack charge speed")
	stage.player=origin
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.velocity=Vector2.ZERO
	stage.impulse=Vector2.ZERO
	stage.stamina=stamina_before
	stage.hp=hp_before
	stage.injury=0.
	stage.invulnerable=0.
	stage.settings.godmode=god_before
	stage.inventory.body.right_arm="sword"

func test()->void:
	out=OS.get_environment("TEMP").path_join("knightgame-horse-review")
	if "--preview" in OS.get_cmdline_user_args():DirAccess.make_dir_recursive_absolute(out)
	audit_atlas()
	mounted_sheet()
	drive_audit()
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://horse-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	check(not demo.stage.uses_horse() and not demo.run.horse_owned,"New run is unmounted and does not buy automatically")
	demo.inventory.gold=Drive.PRICE-1
	demo._show_tavern()
	check(not demo._buy_horse() and demo.inventory.gold==Drive.PRICE-1,"Insufficient gold cannot buy a horse")
	demo.inventory.gold=Drive.PRICE+13
	var buttons:Array=demo.find_children("*","Button",true,false).filter(func(b):return b.text.begins_with("Horse "))
	check(buttons.size()==1,"Actual Town Tavern exposes a single purchase button")
	if buttons.size()==1:buttons[0].pressed.emit()
	await process_frame
	check(demo.stage.uses_horse() and demo.run.horse_owned and demo.inventory.gold==13 and not demo._buy_horse(),"Town button grants one permanently owned mount and deducts its exact price once")
	var purchased_coat:String=demo.run.get("horse_coat","")
	check(purchased_coat in Art.COATS and demo.stage.horse_coat==purchased_coat,"Purchase rolls one of five named coat palettes and immediately renders it in Town")
	demo.resume_stage()
	freeze(demo.stage)
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		demo.stage.facing=Vector2(1,1).normalized()
		await screenshot(demo.stage,"horse-town")
	check(demo.checkpoint(),"Mounted run checkpoints")
	demo._resume_slot(demo.run.slot)
	await process_frame
	check(demo.stage.uses_horse() and demo.run.horse_owned and demo.inventory.gold==13,"Mounted ownership and price survive actual save reopen")
	check(demo.run.horse_coat==purchased_coat and demo.stage.horse_coat==purchased_coat,"Reopening preserves the identical coat identity")
	demo._travel("world")
	await process_frame
	var world=demo.stage
	freeze(world)
	var before:Vector2=world.player
	key(KEY_D,true)
	world.set_horse_owned(false)
	world._process(.10)
	var on_foot:float=before.distance_to(world.player)
	world.player=before
	world.set_horse_owned(true)
	world._process(.10)
	var mounted:float=before.distance_to(world.player)
	key(KEY_D,false)
	check(on_foot>1. and mounted>on_foot*2.,"Actual overland input travels over twice as far while mounted (%.2f vs %.2f)"%[on_foot,mounted])
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():await screenshot(world,"horse-world")
	# The old-save case has no ownership field. Buy from a real village.
	var village:Dictionary=world.landmarks.filter(func(site):return site.kind=="village")[0]
	world.player=village.position
	demo.run.erase("horse_owned")
	demo._travel(village.destination)
	await process_frame
	check(not demo.stage.uses_horse() and demo.run.location=="village","Old save without field remains unmounted in a real Village")
	demo.inventory.gold=Drive.PRICE
	demo._show_tavern()
	check(demo._buy_horse() and demo.stage.uses_horse() and demo.inventory.gold==0,"Village Tavern grants the same permanent mount")
	demo.resume_stage()
	demo._travel("world")
	await process_frame
	world=demo.stage
	world.facing=Vector2.RIGHT
	var encounter:Dictionary={"seed":421,"terrain":"plains","approach":Vector2.RIGHT,"return_position":world.player,"return_zoom":world.zoom,"bandit_pool_v1":true,"state":preload("res://expedition/wilderness_floor.gd").new_state()}
	demo.run.followers=_party_records()
	demo._enter_wilderness(encounter,"entry")
	await process_frame
	var stage=demo.stage
	freeze(stage)
	var party=stage.follower_party
	check(party.actors.size()==4 and party.actors.all(func(a):return Drive.follower_clear(a.pos,stage.player,stage.mount_heading())),"Woman, elder and two knights spawn clear of the whole mounted horse silhouette")
	var woman=party.actors[0]
	woman.pos=stage.player+stage.mount_heading()*29.
	party.advance(1./60.)
	check(Drive.follower_clear(woman.pos,stage.player,stage.mount_heading()),"Mounted overlap resolution pushes a waiting noncombatant clear without changing their role")
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():await screenshot(stage,"horse-party")
	party.actors.clear()
	stage.enemies.clear()
	check(stage.player_mounted() and stage.horse_drive.speed<8. and stage.mount_rider_offset().y<0.,"Actual aboveground encounter initializes a mounted actor with elevated saddle anchor and no inherited world momentum")
	check(stage._mount_legal(stage.player,stage.horse_drive.heading),"Mounted entry capsule clears real generated scenery")
	# Capture the real default Q action before any of the damage fixtures stain
	# the ground; the profile direction makes the lowered grazing muzzle clear.
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		var saved_body:Dictionary=stage.inventory.body.duplicate(true)
		var saved_minutes:float=demo.run.minutes
		demo.run.minutes=720.
		stage.inventory.body.right_arm="sword"
		stage.inventory.body.left_arm="shield"
		stage.horse_drive.reset(Vector2.RIGHT)
		key(KEY_Q,true)
		key(KEY_Q,false)
		if stage.parked_horse:
			var side:Vector2=stage.parked_position.direction_to(stage.player)
			var clear_foot:Vector2=stage.parked_position+side*22.-Vector2.RIGHT*48.
			if stage._resolve_player(clear_foot).distance_to(clear_foot)<.1 and stage._clear_path(clear_foot,stage.parked_position,5.):stage.player=clear_foot
			stage.direction=stage.player.direction_to(stage.parked_position)
			await screenshot(stage,"horse-grazing-clean")
			key(KEY_Q,true)
			key(KEY_Q,false)
		stage.inventory.body=saved_body
		demo.run.minutes=saved_minutes
	audit_mounted_dodge(stage)
	audit_mounted_bash(stage)
	audit_mounted_weapon_momentum(stage)
	stage.horse_drive.reset(Vector2.RIGHT)
	var start:Vector2=stage.player
	for i in 64:
		stage.velocity=stage._movement_velocity(Vector2.RIGHT,122.,1./60.)
		stage.player=stage._resolve_player_motion(stage.player,stage.velocity/60.,1./60.)
	check(stage.player.distance_to(start)>120. and stage.horse_drive.actual_speed>Drive.RAM_THRESHOLD,"Production collision movement builds mount momentum along the empty approach")
	var hit=stage.Devil.new()
	hit.pos=stage.player+Vector2.RIGHT*(Drive.RAM_FRONT+8.)
	hit.hp=3.
	var elite=stage.Devil.new()
	elite.elite=true
	elite.pos=hit.pos
	elite.hp=3.
	stage.enemies.assign([hit,elite])
	var old:Vector2=stage.player
	stage.player=stage._resolve_player_motion(old,Vector2.RIGHT*6.,1./60.)
	var after:float=hit.hp
	stage.player=stage._resolve_player_motion(stage.player,Vector2.RIGHT*6.,1./60.)
	check(after<3. and after>=1.5 and hit.hp==after and elite.hp==3.,"Actual ram damages weak enemy once per pass but not an elite")
	stage.enemies.clear()
	var clear_at:Vector2=stage.plan.entry
	stage.player=clear_at
	stage.horse_drive.reset(Vector2.RIGHT)
	stage.horse_drive.speed=Drive.TOP_SPEED
	stage.obstacles.append(Vector3(clear_at.x+55.,clear_at.y,12.))
	stage.player=stage._resolve_player_motion(clear_at,Vector2.RIGHT*95.,.25)
	check(stage.player.x<clear_at.x+30. and stage._mount_legal(stage.player,Vector2.RIGHT) and stage.horse_drive.actual_speed<Drive.RAM_THRESHOLD,"A high-speed movement does not tunnel the horse's body through a real obstacle")
	stage.obstacles.pop_back()
	stage.player=stage.plan.bounds.get_center()
	var old_direction:Vector2=stage.direction
	stage.direction=Vector2.RIGHT
	stage.attack_pose_hold=true
	var weights:Array=[]
	# Exercise the exact _sweep damage pipeline with its registered contact ID.
	for speed:float in [0.,Drive.TOP_SPEED]:
		stage.horse_drive.actual_speed=speed
		stage.inventory.body.right_arm="sword"
		stage.inventory.body.left_arm="shield"
		stage.inventory.set_condition("sword",1.,false)
		stage.swing_id+=1
		stage.cut=0
		stage.strike_condition_id=-1
		var target=stage.Devil.new()
		target.hp=100.
		target.pos=stage.player+Vector2.RIGHT*40.
		stage.enemies.assign([target])
		stage.painting.touched[target]=stage.swing_id
		stage.painting.sword_touched[target]=Vector2i(stage.swing_id,1)
		stage._sweep()
		weights.append(100.-target.hp)
	check(weights[0]>0. and absf(float(weights[1])/float(weights[0])-Drive.attack_scale(Drive.TOP_SPEED,float(stage.settings.move_speed)))<.02,"Real sword contact pipeline multiplies damage by actual current speed")
	stage.enemies.clear()
	stage.attack_pose_hold=false
	stage.swing=0.
	stage.direction=old_direction
	# Production renderer with actual live material and sun, all directions.
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		demo.run.minutes=720.
		for h in 8:
			var axis:=Vector2.from_angle(h*TAU/8.)
			stage.horse_drive.reset(axis)
			stage.direction=axis
			stage.velocity=Vector2.ZERO
			stage.inventory.body.right_arm="sword"
			stage.inventory.body.left_arm="shield"
			await screenshot(stage,"horse-combat-idle-%d"%h)
			stage.horse_drive.actual_speed=Drive.TOP_SPEED
			stage.horse_drive.gait_phase=.40
			stage.velocity=axis*Drive.TOP_SPEED
			await screenshot(stage,"horse-combat-gallop-%d"%h)
		stage.horse_drive.heading=Vector2.RIGHT
		stage.direction=Vector2.RIGHT
		for weapon in ["sword","spear","mace","halberd","battle_axe","torch"]:
			stage.inventory.body.right_arm=weapon
			stage.swing_id+=1
			stage.strike_condition_id=-1
			stage.cut=Cut.THRUST if weapon in ["spear","halberd"] else 0
			stage.swing=Cut.release_time(weapon)*.64
			stage.attack_pose_hold=true
			await screenshot(stage,"horse-attack-"+weapon)
		stage.attack_pose_hold=false
		stage.swing=0.
	audit_contacts(stage)
	stage.horse_drive.stop()
	check(demo.checkpoint(),"Mounted encounter checkpoints")
	demo._resume_slot(demo.run.slot)
	await process_frame
	check(demo.stage.player_mounted() and demo.stage.horse_drive.speed<8.,"Reopening wilderness retains horse and deliberately starts momentum slow")
	stage=demo.stage
	freeze(stage)
	stage.enemies.clear()
	stage.settings.godmode=false
	stage.hp=100
	var damage_scale:float=stage.inventory.damage_multiplier()
	stage._apply_hit_damage(20.,Vector2.RIGHT,stage.Devil.new())
	check(stage.hp==100-roundi(20.*damage_scale*.5),"Mounted landed hit halves HP damage after armor")
	stage.hp=100
	stage.ignite_player()
	stage._advance_player_burn(1.)
	check(stage.hp==98,"Mounted burn pulse halves raw damage without applying armor")
	stage.burn_remaining=0.
	stage.hp=100
	stage.settings.godmode=true
	stage._apply_hit_damage(20.,Vector2.RIGHT,stage.Devil.new())
	check(stage.hp==100,"God Mode still protects mounted player")
	stage.settings.godmode=false
	# Use a clean, legal ground patch for the final presentation capture.
	stage.follower_party.actors.clear()
	var anchor:Vector2=stage.plan.entry
	if stage._mount_legal(anchor,Vector2.DOWN):
		stage.player=anchor
		stage.horse_drive.reset(Vector2.DOWN)
	stage.horse_drive.speed=240.
	stage.horse_drive.actual_speed=240.
	stage.velocity=stage.mount_heading()*240.
	# Exercise actual input while committed to a combat recovery.
	stage.swing=.2
	key(KEY_Q,true)
	key(KEY_Q,false)
	check(stage.player_mounted() and stage.swing==.2,"Q cannot cancel an active attack")
	stage.swing=0.
	stage.mace_hit_cooldown=.1
	key(KEY_Q,true)
	key(KEY_Q,false)
	check(stage.player_mounted() and stage.mace_hit_cooldown==.1,"Q cannot bypass a successful mace recovery")
	stage.mace_hit_cooldown=0.
	var first_dismount:Vector2=stage._dismount_location()
	var blocker=stage.Devil.new()
	blocker.pos=first_dismount
	stage.enemies.append(blocker)
	var alternate:Vector2=stage._dismount_location()
	check(alternate!=first_dismount and (alternate==stage.player or alternate.distance_to(blocker.pos)>=blocker.radius+11.),"Dismount chooses a free foot destination instead of an occupied enemy position")
	stage.enemies.clear()
	check(stage.mount_action_hint()=="Q to dismount","Mounted bottom-right action advertises the default key")
	key(KEY_Q,true)
	key(KEY_Q,false)
	check(not stage.player_mounted() and stage.parked_horse and demo.run.horse_owned and stage.horse_drive.speed==0. and stage.mount_rider_offset()==Vector2.ZERO,"Actual Q dismount leaves horse owned, parked and retires mounted momentum")
	check(stage.mount_action_hint()=="Q to Mount" and stage._parked_clearance(stage.player,stage.parked_position,stage.parked_heading)>=25.-.1,"Foot arrives at a reachable legal position outside the horse footprint")
	check(stage.horse_coat==demo.run.horse_coat and stage.visible_props(Art.rect(stage.parked_position)).any(func(p):return p[1].kind=="parked_horse" and p[1].pose.texture==Art.texture_for(stage.horse_coat,"horse_turn")),"Parked horse initially stands with raised head, retaining purchased coat")
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():await screenshot(stage,"horse-dismounted-upright")
	var initial_parked:Vector2=stage.parked_position
	stage._advance_parked_horse(stage.PARKED_GRAZE_DELAY-.1)
	stage.snapshot()
	check(stage.parked_graze_delay>0. and stage.parked_position==initial_parked and stage.floor_state.parked_horse.graze_delay>0. and stage.parked_pose().texture==Art.texture_for(stage.horse_coat,"horse_turn"),"The initial idle delay preserves position, upright pose and checkpoint time")
	stage._advance_parked_horse(.11)
	check(stage.parked_graze_delay==0. and stage.parked_position==initial_parked and stage.parked_pose().texture==Art.texture_for(stage.horse_coat,"horse_grazing"),"After three seconds, horse starts grazing without teleporting")
	stage.hp=100
	damage_scale=stage.inventory.damage_multiplier()
	stage._apply_hit_damage(20.,Vector2.RIGHT,stage.Devil.new())
	check(stage.hp==100-roundi(20.*damage_scale),"Dismounted landed hit restores ordinary foot damage")
	stage.hp=100
	stage.ignite_player()
	stage._advance_player_burn(1.)
	check(stage.hp==96,"Dismounted raw burn pulse restores ordinary foot damage")
	stage.burn_remaining=0.
	stage.hp=100
	stage.injury=0.
	stage.flash=0.
	stage.invulnerable=0.
	stage.inventory.body.right_arm="sword"
	stage.clock=2.
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():await screenshot(stage,"horse-dismounted")
	var collision_axis:Vector2=stage.parked_heading.orthogonal()
	var collision_start:Vector2=stage.parked_position+collision_axis*43.
	var collision_end:Vector2=stage.parked_position-collision_axis*43.
	# Long scripted enemy/contact movement cannot tunnel across the horse.
	var blocked:Vector2=stage._resolve_actor(collision_start,collision_end,13.)
	check(stage._parked_clearance(blocked,stage.parked_position,stage.parked_heading)>=26.99 and collision_axis.dot(blocked-stage.parked_position)>0.,"Living enemy movement stops at the parked horse capsule")
	var follower_blocked:Vector2=stage._resolve_actor(collision_start,collision_end,11.)
	check(stage._parked_clearance(follower_blocked,stage.parked_position,stage.parked_heading)>=24.99 and collision_axis.dot(follower_blocked-stage.parked_position)>0.,"Follower resolver cannot enter or cross the parked horse")
	var parked_at:Vector2=stage.parked_position
	var parked_axis:Vector2=stage.parked_heading
	var near_player:Vector2=stage.player
	stage.player=stage.player+Vector2(100,100)
	key(KEY_Q,true)
	key(KEY_Q,false)
	check(stage.parked_horse and not stage.player_mounted(),"Actual remote Q cannot teleport the horse or remount")
	# A broad visual follower clearance alone is too small for large foes.
	var large_foe=stage.Devil.new()
	large_foe.radius=20.
	large_foe.pos=parked_at+parked_axis.orthogonal()*30.
	stage.enemies.append(large_foe)
	check(Drive.follower_clear(large_foe.pos,parked_at,parked_axis) and not stage._parked_legal(parked_at,parked_axis),"Parked horse will not wander into a large living enemy outside the visual follower gap")
	stage.enemies.clear()
	var wander_ok:=true
	for i in 900:
		stage._advance_parked_horse(1./60.)
		wander_ok=wander_ok and stage._mount_legal(stage.parked_position,stage.parked_heading) and stage.parked_position.distance_to(parked_at)<=stage.PARKED_RADIUS+.1
	check(wander_ok and stage.parked_position.distance_to(parked_at)>1.,"Idle horse periodically walks short distances and remains on legal ground within its tether")
	parked_at=stage.parked_position
	parked_axis=stage.parked_heading
	# Restore a reachable near footprint after the horse has wandered.
	stage.player=parked_at+parked_axis.orthogonal()*30.
	if not stage.can_toggle_mount():stage.player=parked_at-parked_axis.orthogonal()*30.
	check(demo.checkpoint(),"Dismounted encounter checkpoints")
	demo._resume_slot(demo.run.slot)
	await process_frame
	stage=demo.stage
	freeze(stage)
	stage.enemies.clear()
	check(stage.parked_horse and not stage.player_mounted() and stage.parked_position.is_equal_approx(parked_at) and stage.parked_heading.is_equal_approx(parked_axis) and demo.run.horse_owned,"Reopening preserves parked horse position and heading and foot state")
	key(KEY_Q,true)
	key(KEY_Q,false)
	check(stage.player_mounted() and not stage.parked_horse and stage.player.is_equal_approx(parked_at) and stage.horse_drive.speed==0.,"Actual nearby Q remounts the horse at its position from rest")
	stage.follower_party.actors.clear()
	stage.injury=0.
	stage.flash=0.
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():await screenshot(stage,"horse-remounted")
	var old_bindings:=Bindings.bindings().duplicate(true)
	check(Bindings.set_slot("sneak",0,[KEY_J,0]).is_empty() and Bindings.set_slot("dismount",0,[KEY_SHIFT,0]).is_empty(),"Physical Shift is a supported horse action when Sneak is reassigned")
	key(KEY_SHIFT,true)
	key(KEY_SHIFT,false)
	check(stage.parked_horse and not stage.player_mounted(),"Actual remapped modifier press dismounts instead of being mistaken for a chord")
	key(KEY_SHIFT,true)
	key(KEY_SHIFT,false)
	check(stage.player_mounted() and not stage.parked_horse,"Actual remapped modifier press also remounts in reach")
	Bindings.load_saved(old_bindings)
	demo._enter_floor(0)
	await process_frame
	check(not demo.stage.player_mounted() and demo.run.horse_owned,"Dungeon independently uses on-foot movement, while horse ownership remains")
	var foot=demo.stage
	freeze(foot)
	foot.direction=Vector2.RIGHT
	foot.last_walk=Vector2.RIGHT
	foot.velocity=Vector2.ZERO
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	var foot_queued:bool=foot.dodge_queue>0.
	foot._knight(1./60.,foot._move_vector(),false)
	var expected:Vector2=foot.dash_dir*foot.jump_speed*minf(1.,foot.dodge/(1./60.))
	check(foot_queued and foot.dodge>0. and foot.velocity.is_equal_approx(expected),"Actual unmounted dungeon dodge still uses its original dash velocity")
	foot.dodge=0.
	foot.dodge_queue=0.
	foot.impulse=Vector2.ZERO
	foot.velocity=Vector2.ZERO
	foot.direction=Vector2.RIGHT
	foot.enemies.clear()
	foot.inventory.body.right_arm="sword"
	foot.inventory.body.left_arm="shield"
	foot.stamina=100.
	_real_attack_tap()
	var foot_lunge:=false
	for i in 60:
		foot._knight(1./60.,foot._move_vector(),false)
		if foot.impulse.x>1.:foot_lunge=true;break
	check(foot_lunge,"Actual unmounted sword release retains its authored ground lunge")
	print("Horse: ",checks," checks, ",failures," failures")
	quit(failures)
