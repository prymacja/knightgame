extends SceneTree
# Existing game-start and wilderness path, actual remappable attack binding
# edges and normal mounted damage pipeline; no test-only combat state.
const Drive=preload("res://horse_drive.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Floor=preload("res://expedition/wilderness_floor.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
func attack(down:bool,at:=Vector2(640,360))->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
	event.position=at;event.global_position=at
	root.push_input(event,true)
func ticks(stage,steps:int,movement:=Vector2.ZERO)->void:
	for n in steps:stage._knight(1./60.,movement,false)
func dummy(stage,at:Vector2):
	var d=stage.Devil.new();d.pos=at;d.hp=50.;d.max_hp=50.
	return d
func snap(stage,name:String)->void:
	stage._process(0.);stage.painting.queue_redraw()
	await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))
func run()->void:
	var drive:=Drive.new();drive.reset(Vector2.RIGHT)
	var regular_first:=drive.advance(Vector2.RIGHT,1./60.).length()
	for i in 200:drive.advance(Vector2.RIGHT,1./60.)
	var regular_top:=drive.speed
	drive.reset(Vector2.RIGHT)
	var armored_first:=drive.advance(Vector2.RIGHT,1./60.,1.,false,true).length()
	for i in 200:drive.advance(Vector2.RIGHT,1./60.,1.,false,true)
	check(is_equal_approx(armored_first,regular_first*Drive.ARMOR_ACCEL_FACTOR) and is_equal_approx(drive.speed,regular_top*Drive.ARMOR_SPEED_FACTOR),"Armored acceleration and top speed reduced; normal momentum preserved")
	check(Drive.ram_damage(Drive.TOP_SPEED*Drive.ARMOR_SPEED_FACTOR,1.,true)>Drive.ram_damage(Drive.TOP_SPEED),"Heavy barding increases ram damage even at its lower maximum speed")
	var all_cone:=true
	for i in 72:
		var h:=Vector2.from_angle(i*TAU/72.)
		for j in 72:
			var a:=Floor.constrained_charge_axis(h,Vector2.from_angle(j*TAU/72.))
			all_cone=all_cone and absf(angle_difference(h.angle(),a.angle()))<=Floor.CHARGE_HALF_ANGLE+.0001 and is_equal_approx(a.length(),1.)
	check(all_cone,"All 5,184 heading/aim combinations stay within the physical cone")
	check(Floor.charge_gap(Vector2(90,5),Vector2.ZERO,Vector2.ZERO,Vector2.RIGHT)<=6.,"Stationary forward contact")
	check(Floor.charge_gap(Vector2(75,0),Vector2.ZERO,Vector2(100,0),Vector2.RIGHT)==0.,"Swept translational contact cannot tunnel")
	check(Floor.charge_gap(Vector2(-40,0),Vector2.ZERO,Vector2.ZERO,Vector2.RIGHT)>40.,"No rearward stabbing")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://mounted-charge-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await process_frame
	demo.set_process(false);demo.run.horse_owned=true
	demo.run.minutes=720.
	var encounter={"seed":421,"terrain":"plains","approach":Vector2.RIGHT,"return_position":Vector2(416,480),"return_zoom":1,"state":Floor.new_state()}
	demo._enter_wilderness(encounter,"entry");await process_frame
	var stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
	stage.enemies.clear()
	stage.settings.godmode=false
	stage.settings.distance=16.
	stage.mouse_in_window=false
	stage.hp=100;stage.stamina=100.;stage.phase=stage.Phase.FIGHT
	var origin:Vector2=stage.plan.rooms[1]
	var heading:=Vector2.RIGHT
	var found:=false
	for room:Variant in stage.plan.rooms:
		for h in 8:
			var axis:=Vector2.from_angle(h*TAU/8.)
			if stage._mount_legal(Vector2(room),axis) and stage._clear_path(Vector2(room),Vector2(room)+axis*165.,3.) and stage._mount_legal(Vector2(room)+axis*65.,axis):
				origin=Vector2(room);heading=axis;found=true;break
		if found:break
	check(found and stage.player_mounted(),"Real outdoor arena has a clear mounted charge corridor")
	if not found:quit(1);return
	var gear=stage.inventory
	if gear.has_method("horse_armored"):
		check(stage._mounted_hp_damage(80.)==40,"Ordinary mounted HP protection remains 50%")
		gear.add_to_backpack("horse_armor")
		check(gear.move("horse_armor","armor") and stage._mounted_hp_damage(80.)==10,"Actual equipped horse armor multiplies incoming HP damage by a further 0.25")
		stage.horse_present=false
		check(stage._mounted_hp_damage(80.)==80,"Horse armor does not protect a dismounted rider")
		stage.horse_present=true
		gear.move("horse_armor","backpack")
	else:
		check(false,"Missing persistent horse armor equipment integration")
	for weapon:String in ["spear","halberd"]:
		for left:bool in [false,true]:
			stage.player=origin;stage.horse_drive.reset(heading)
			stage.hp=100;stage.stamina=100.;stage.velocity=Vector2.ZERO;stage.impulse=Vector2.ZERO
			stage.direction=heading
			gear.body.left_arm=weapon if left else "shield"
			gear.body.right_arm="shield" if left else weapon
			gear.set_condition(weapon,1.,false)
			var victim=dummy(stage,origin+heading*85.)
			var rear=dummy(stage,origin-heading*75.)
			var side=dummy(stage,origin+heading.orthogonal()*85.)
			stage.enemies.assign([victim,rear,side])
			attack(true)
			check(not stage.can_toggle_mount(),"Pending held polearm locks mounting before first physics tick")
			ticks(stage,2)
			check(stage.mounted_charge_active() and stage.swing==0. and stage.attack_queue==0. and victim.hp==50.,"Held "+weapon+" begins deliberate windup without ordinary swing")
			ticks(stage,18)
			var damage:float=50.-victim.hp
			check(damage>0. and rear.hp==50. and side.hp==50. and stage.mounted_charge_active() and stage.player.distance_to(origin)<.02,"Held "+weapon+" only strikes the forward corridor on the actual mounted contact path")
			var count:int=stage.swing_id
			ticks(stage,80)
			check(is_equal_approx(victim.hp,50.-damage) and stage.swing_id==count and stage.horse_drive.actual_speed<.02,"Continuous stance never damages the same stationary target every tick")
			victim.pos=origin-heading*150.;ticks(stage,1);victim.pos=origin+heading*85.;ticks(stage,1)
			check(victim.hp<50.-damage and stage.swing_id==count+1,"Leaving the corridor rearms contact on a subsequent pass")
			check(not stage.can_toggle_mount(),"Dismount cannot interrupt charge while button remains held")
			# Native rendering uses the forward jab hold without a lingering slash ribbon.
			stage.painting.trace_headless(true)
			check(stage.painting.knight.j.clip=="Jab" and stage.painting.knight.j.frame>=7 and not stage.painting.tracing,"Exact forward posed polearm; no ordinary strike trail")
			if DisplayServer.get_name()!="headless":
				# Actual clean views of the persistent pose with both horse
				# equipment layers, without synthetic hit-test targets over it.
				var foes:Array=stage.enemies.duplicate()
				stage.enemies.clear()
				if not gear.owns("horse_caparison"):gear.add_to_backpack("horse_caparison")
				gear.move("horse_caparison","caparison")
				gear.move("horse_armor","armor")
				for h in [0,1,2,3,4,5,6,7]:
					stage.horse_drive.reset(Vector2.from_angle(h*TAU/8.))
					stage.direction=stage.horse_drive.heading
					stage.charge_axis=stage.direction
					await snap(stage,"mounted-charge-%s-%s-%d"%[weapon,"left" if left else "right",h])
				gear.move("horse_caparison","backpack")
				gear.move("horse_armor","backpack")
				stage.enemies.assign(foes)
			attack(false)
			check(not stage.mounted_charge_active() and stage.charge_hits.is_empty() and stage.charge_weapon=="","Release immediately unlocks charge and clears contacts")
			stage.enemies.clear()
	# A target initially outside the stationary point reaches the swept
	# contact as the horse advances; no ram occurs before the pole hits.
	stage.player=origin;stage.horse_drive.reset(heading)
	stage.stamina=100.;stage.direction=heading;gear.body.right_arm="spear";gear.body.left_arm="shield";gear.set_condition("spear",1.,false)
	# The actual widened corridor includes the target radius plus its
	# interpolation tolerance. Start eight units beyond that full envelope,
	# but close enough for the subsequent real resolved movement to cross.
	var moving_target=dummy(stage,origin)
	var tolerance:float=moving_target.radius+Floor.CHARGE_RADIUS+Floor.CHARGE_SAMPLE_PAD
	moving_target.pos=origin+heading*(Floor.CHARGE_REACH+tolerance+8.)
	check(Floor.charge_gap(moving_target.pos,origin,origin,heading)>tolerance,"Moving witness begins beyond the complete widened stationary corridor")
	stage.enemies.assign([moving_target])
	attack(true);ticks(stage,18)
	check(moving_target.hp==50.,"Target initially outside the point cannot take a stationary hit")
	var condition:float=gear.condition_of("spear")
	var previous_id:int=stage.swing_id
	stage.horse_drive.speed=Drive.TOP_SPEED
	ticks(stage,7,heading)
	check(stage.player.distance_to(origin)>28. and moving_target.hp<50. and stage.swing_id==previous_id+1 and gear.condition_of("spear")<condition,"Actual high-speed forward pass contacts the target once and spends weapon condition")
	attack(false);stage.enemies.clear()
	# The actual collision/path code blocks a charge line through scenery.
	stage.player=origin;stage.horse_drive.reset(heading);stage.stamina=100.
	var blocked=dummy(stage,origin+heading*85.);stage.enemies.assign([blocked])
	var rock:=origin+heading*67.
	stage.obstacles.append(Vector3(rock.x,rock.y,9.))
	attack(true);ticks(stage,30)
	check(blocked.hp==50. and stage.mounted_charge_active(),"Real scenery blocks the persistent charge hitbox")
	attack(false);stage.obstacles.pop_back();stage.enemies.clear()
	# At zero stamina it still lowers to the committed contact pose, but
	# the startup is slower than the full-stamina windup.
	stage.stamina=0.;stage.horse_drive.reset(heading)
	attack(true);ticks(stage,11)
	check(stage.mounted_charge_active() and stage.charge_wind>0. and stage.charge_wind_total>stage.CHARGE_WINDUP,"Exhaustion slows the polearm windup without forbidding the action")
	ticks(stage,90)
	check(stage.mounted_charge_active() and stage.charge_wind==0.,"Exhausted rider still reaches the charge contact pose")
	attack(false);stage.stamina=100.
	# Near a native direction boundary, only the weapon's exact aim may
	# turn relative to the horse; the rider's seated body cannot jump bins.
	stage.horse_drive.reset(Vector2.from_angle(deg_to_rad(20.)))
	stage.direction=Vector2.from_angle(deg_to_rad(35.))
	attack(true);ticks(stage,20)
	stage.direction=stage.constrained_charge_axis(stage.horse_drive.heading,Vector2.from_angle(deg_to_rad(39.)))
	stage.painting.trace_headless(true)
	check(stage.painting.knight.mounted_heading==stage.horse_pose().side and stage.painting.knight.j.side==stage.horse_pose().side*2,"Rider torso remains registered to the horse at aim bin boundary")
	attack(false)
	# Programmatic replacement while held must not transform charge
	# into a sword swing, even without ordinary equipment-menu pause.
	gear.body.right_arm="spear";gear.body.left_arm="shield"
	attack(true);ticks(stage,15);gear.body.right_arm="sword"
	ticks(stage,1)
	check(not stage.mounted_charge_active() and not stage.attack_held and stage.swing==0.,"Replacing a charged polearm cannot trigger a sword swing from the old binding")
	attack(false)
	# Short taps retain the already approved individual mounted strikes;
	# only the sustained hold replaces the normal repeating attack.
	stage.horse_drive.reset(heading);stage.player=origin;gear.body.right_arm="spear";gear.body.left_arm="shield"
	attack(true);attack(false);ticks(stage,1)
	check(not stage.mounted_charge_active() and stage.swing>0. and stage.cut==stage.Cut.THRUST,"A quick mounted spear tap retains the ordinary single jab")
	ticks(stage,120)
	check(not stage.mounted_charge_active() and stage.swing==0. and stage.attack_queue==0.,"Released tap finishes without repeating a held charge")
	gear.body.right_arm="halberd"
	attack(true);attack(false);ticks(stage,1)
	check(stage.swing>0. and stage.cut!=stage.Cut.THRUST,"A quick mounted halberd tap retains its normal slash")
	ticks(stage,120)
	gear.body.right_arm="spear"
	attack(true);attack(false);attack(true);attack(false);ticks(stage,1)
	check(stage.swing>0. and stage.cut!=stage.Cut.THRUST and stage.swing_alt,"Two quick mounted spear taps still select the alternate sweep")
	ticks(stage,120)
	# The same actual physical binding retains the classic on-foot jab.
	stage.horse_present=false
	attack(true);attack(false)
	check(stage.attack_queue>0.,"Unmounted spear still queues its ordinary strike")
	ticks(stage,1)
	check(stage.swing>0. and stage.cut==stage.Cut.THRUST,"Unmounted spear uses original thrust timing")
	print("Mounted charge audit: ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
