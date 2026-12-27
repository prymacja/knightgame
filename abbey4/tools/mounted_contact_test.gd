extends SceneTree
# Actual mounted arena, real native polearm poses and enemy types;
# independent swept contact witness, stronger bounded knockback, HUD.
const Floor=preload("res://expedition/wilderness_floor.gd")
const Drive=preload("res://horse_drive.gd")
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func click_attack(down:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
	event.position=Vector2(640,360);event.global_position=event.position
	root.push_input(event,true)
func ticks(stage,steps:int,movement:=Vector2.ZERO)->void:
	for i in steps:stage._knight(1./60.,movement,false)
func target(stage,kind:String,at:Vector2):
	var foe=stage.Devil.new()
	stage._configure_enemy(foe,kind)
	foe.pos=at;foe.hp=30.;foe.max_hp=30.;foe.mode="idle"
	stage.enemies.append(foe)
	return foe
func prepare(stage,origin:Vector2,heading:Vector2,weapon:String,left:=false)->void:
	stage.cancel_mounted_charge()
	stage.attack_held=false;stage.swing=0.;stage.attack_queue=0.;stage.attack_pose_hold=false;stage.attack_linger_frames_left=0
	stage.player=origin;stage.horse_drive.reset(heading)
	stage.direction=heading;stage.velocity=Vector2.ZERO;stage.impulse=Vector2.ZERO;stage.stamina=100.;stage.hp=100
	stage.inventory.body.right_arm="shield" if left else weapon
	stage.inventory.body.left_arm=weapon if left else "shield"
	stage.inventory.set_condition(weapon,1.,false)
	stage.inventory.set_condition("shield",1.,false)
	stage.enemies.clear()
func capture(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
	stage._process(0.);stage.painting.queue_redraw()
	await frames()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))==OK,"Actual capture "+name)
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://mounted-contact-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false);demo.run.horse_owned=true;demo.run.minutes=720.
	var encounter:Dictionary={"seed":421,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(416,480),"return_zoom":1,"state":Floor.new_state(),"regional_props_v6":true,"wide_arena_v7":true}
	demo._enter_wilderness(encounter,"entry");await frames()
	var stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
	stage.settings.godmode=false;stage.mouse_in_window=false
	var origin:Vector2=stage.plan.bounds.get_center()
	check(stage.player_mounted() and stage._mount_legal(origin,Vector2.RIGHT),"Actual wide forest mounted ground clear")
	# The original centered ±6 corridor missed the offhand edges, even
	# though a native polearm was visibly held in that direction.
	var all_edges:=true
	var min_push:=INF
	var poses:=true
	for item:String in ["spear","halberd"]:
		for left:bool in [false,true]:
			for h:int in 8:
				var axis:=Vector2.from_angle(h*TAU/8.)
				prepare(stage,origin,axis,item,left)
				var kind:="wolf" if h%2==0 else "dog"
				var profile:Dictionary=stage.EnemyKind.profile(kind)
				var lateral:float=float(profile.radius)+10.
				var side:=axis.orthogonal()*(1. if not left else -1.)
				var foe=target(stage,kind,origin+axis*82.+side*lateral)
				var rear=target(stage,"small_demon",origin-axis*65.)
				var far=target(stage,"giant_rat",origin+axis*82.+side*60.)
				var old_gap:float=Geometry2D.get_closest_point_to_segment(foe.pos,origin+axis*48.,origin+axis*108.).distance_to(foe.pos)
				click_attack(true);ticks(stage,18)
				all_edges=all_edges and old_gap>foe.radius+6. and foe.hp<30. and rear.hp==30. and far.hp==30.
				min_push=minf(min_push,foe.velocity.length())
				stage.painting.trace_headless(true)
				var model=stage.painting.knight
				poses=poses and model.j.clip=="Jab" and model.j.frame==8 and model.rendered_aim.dot(axis)>.999 and model.mirror==left and not stage.painting.tracing
				var prior_hp:float=foe.hp
				ticks(stage,20)
				all_edges=all_edges and foe.hp==prior_hp
				click_attack(false)
	check(all_edges,"32 native both-hand/weapon/heading edge contacts previously missed, with rear/lateral negatives and no stationary duplicate")
	check(poses,"Every expanded physical contact retains the actual authored centered rider/thrust pose, no attack ribbon")
	check(min_push>=520.,"Both polearms visibly stronger forward impulse on accepted contacts")
	# A turn between two individually missing aimed lines can contact
	# through its actual swept intermediate angle.
	prepare(stage,origin,Vector2.RIGHT,"spear")
	click_attack(true);ticks(stage,18)
	var prior:=Vector2.from_angle(deg_to_rad(-20.))
	var final:=Vector2.from_angle(deg_to_rad(20.))
	stage.charge_axis=final
	var swept=target(stage,"dog",origin+Vector2.RIGHT*107.)
	check(Floor.charge_gap(swept.pos,origin,origin,prior)>swept.radius+Floor.CHARGE_RADIUS+Floor.CHARGE_SAMPLE_PAD and Floor.charge_gap(swept.pos,origin,origin,final)>swept.radius+Floor.CHARGE_RADIUS+Floor.CHARGE_SAMPLE_PAD,"Both endpoint aimed capsules miss the intermediate-angle target")
	stage._charge_contacts(origin,origin,prior)
	check(swept.hp<30. and swept.velocity.x>0.,"Real in-between aim sweep contacts instead of tunneling on fast turn")
	click_attack(false)
	# Valid witness before moving past a small obstacle: final center ray
	# is blocked, but the earlier swept point physically reaches the foe.
	prepare(stage,origin,Vector2.RIGHT,"halberd")
	click_attack(true);ticks(stage,18)
	var foe=target(stage,"wolf",origin+Vector2(85,0))
	var final_pos:=origin+Vector2(0,40)
	var rock:=origin+Vector2(42,20)
	stage.obstacles.append(Vector3(rock.x,rock.y,8.))
	check(stage._clear_path(origin,foe.pos) and not stage._clear_path(final_pos,foe.pos),"Earlier swept witness clear; final-center ray demonstrably blocked by real rock")
	stage.player=final_pos
	stage._charge_contacts(origin,final_pos,Vector2.RIGHT)
	check(foe.hp<30.,"Shared actual damage pipeline uses valid swept witness, not unrelated final center")
	click_attack(false);stage.obstacles.pop_back()
	prepare(stage,origin,Vector2.RIGHT,"halberd")
	click_attack(true);ticks(stage,18)
	foe=target(stage,"wolf",origin+Vector2(85,0))
	rock=origin+Vector2(55,0)
	stage.obstacles.append(Vector3(rock.x,rock.y,12.))
	stage._charge_contacts(origin,origin,Vector2.RIGHT)
	check(foe.hp==30. and not stage.charge_hits.has(foe),"No enlarged hit through a fully blocking rock")
	click_attack(false);stage.obstacles.pop_back()
	# Previously ordinary committed attacks never received spear impulse.
	# Now the mounted attack visibly shoves them without replacing the
	# enemy attack timing, and a nearby obstacle stops the complete body.
	prepare(stage,origin,Vector2.RIGHT,"spear")
	click_attack(true);ticks(stage,18)
	foe=target(stage,"small_demon",origin+Vector2(82,0));foe.mode="wind";foe.timer=.2
	stage._charge_contacts(origin,origin,Vector2.RIGHT)
	check(foe.hp<30. and foe.mode=="wind" and foe.timer==.2 and foe.charge_push and foe.velocity.x>=520.,"Committed enemy is visibly pushed without cancelling its pending attack timer")
	var blocked_center:Vector2=foe.pos+Vector2(43,0)
	stage.obstacles.append(Vector3(blocked_center.x,blocked_center.y,10.))
	var valid:=true
	var first:Vector2=foe.pos
	for i in 30:
		stage._advance_enemy_walk(foe,1./60.,Vector2.ZERO)
		valid=valid and stage._actor_position_clear(foe.pos,foe.radius)
	check(valid and foe.pos.x>first.x+8. and foe.pos.x<blocked_center.x-foe.radius and not foe.charge_push,"Stronger shove travels visibly, stops at obstacle, and releases swept state")
	click_attack(false);stage.obstacles.pop_back()
	# A configured zero knockback multiplier still disables the impulse;
	# only the normal charge strength changes, not independent tuning.
	prepare(stage,origin,Vector2.RIGHT,"spear")
	click_attack(true);ticks(stage,18)
	foe=target(stage,"wolf",origin+Vector2(82,0))
	var push_setting:float=stage.settings.stab_push
	stage.settings.stab_push=0.
	stage._charge_contacts(origin,origin,Vector2.RIGHT)
	check(foe.hp<30. and foe.velocity==Vector2.ZERO and not foe.charge_push,"Charge respects independent zero thrust-push tuning")
	stage.settings.stab_push=push_setting
	click_attack(false)
	# Rats now die on any genuine strike, so use dogs with the same radius
	# to stress wounded rather than only lethal targets: the twelve real
	# actor impulses share collision and separation without per-foe art.
	prepare(stage,origin,Vector2.RIGHT,"halberd")
	click_attack(true);ticks(stage,18)
	for i in 12:
		target(stage,"dog",origin+Vector2(45.+float(i%4)*19.,float(i/4-1)*16.))
	stage._charge_contacts(origin,origin,Vector2.RIGHT)
	var pushes:int=stage.enemies.filter(func(e):return e.charge_push).size()
	var timings:Array[float]=[]
	var all_clear:=true
	for i in 36:
		var started:=Time.get_ticks_usec()
		for enemy in stage.enemies:
			stage._advance_enemy_walk(enemy,1./60.,Vector2.ZERO)
			all_clear=all_clear and stage._actor_position_clear(enemy.pos,enemy.radius)
		timings.append(float(Time.get_ticks_usec()-started)/1000.)
	timings.sort()
	print("12 nonlethal charge shove CPU p95 %.3f ms max %.3f ms"%[timings[ceili(timings.size()*.95)-1],timings[-1]])
	check(pushes==12 and all_clear,"All twelve nonlethal hit impulses resolve safely in the actual forest arena")
	click_attack(false)
	# Actual Calm stage: healthy metal or broken shieldless shape, both aliases and
	# both hand placements, without turning a worn shield into a guard.
	var shield_ok:=true
	for item:String in ["shield","plain_shield"]:
		for left in [false,true]:
			prepare(stage,origin,Vector2.RIGHT,"spear",not left)
			stage.inventory.body.left_arm=item if left else "spear"
			stage.inventory.body.right_arm="spear" if left else item
			stage.inventory.set_condition(item,1.,false)
			stage.barrier=100.;stage.barrier_shown=100.;stage.shield_lock=0.;stage.broken=0.
			stage._knight(1./60.,Vector2.ZERO,true);stage.hud._process(.2)
			shield_ok=shield_ok and stage.is_calm() and stage.guard and stage.hud.guard_display_item==item and not stage.hud.weak_display and stage.guard_texture(item)==stage.SHIELD and stage.hud.guard_fill>.99
			stage.inventory.set_condition(item,0.,false)
			stage._knight(1./60.,Vector2.ZERO,true);stage.hud._process(.2)
			shield_ok=shield_ok and not stage.guard and stage.shieldless_aim and stage.hud.guard_display_item=="" and stage.hud.weak_display and stage.hud.guard_fill==1. and stage.inventory.guard_speed_factor()==.80
			stage.inventory.set_condition(item,1.,false)
	check(shield_ok,"Calm metal shield correct full native arc for either alias/hand; exhausted item shows shieldless aim and has no guard")
	prepare(stage,origin,Vector2.RIGHT,"spear")
	stage.painting.paving.remains.clear()
	stage.painting.paving.queue_redraw()
	stage.painting.chunks.clear()
	stage.painting.sparks.clear()
	stage._knight(1./60.,Vector2.ZERO,false);stage.hud._process(.2)
	check(stage.hud.sword_alpha==1. and not stage.mounted_charge_active(),"Ordinary mounted aiming retains round weapon marker")
	await capture(stage,"mounted-charge-marker-before")
	click_attack(true);ticks(stage,1);stage.hud._process(.01)
	check(stage.mounted_charge_active() and stage.hud.sword_alpha==0.,"Round weapon marker immediately hidden through held charge windup")
	ticks(stage,18);stage.hud._process(.2)
	check(stage.mounted_charge_active() and stage.hud.sword_alpha==0. and stage.hud.guard_alpha==0.,"Full charge has no round marker or spurious shield arc")
	await capture(stage,"mounted-charge-marker-after")
	click_attack(false);ticks(stage,1);stage.hud._process(.2)
	check(stage.hud.sword_alpha==1. and not stage.mounted_charge_active(),"Release restores normal aiming marker")
	stage._knight(1./60.,Vector2.ZERO,true);stage.hud._process(.2)
	await capture(stage,"mounted-calm-metal-guard")
	stage.inventory.set_condition("shield",0.,false)
	stage._knight(1./60.,Vector2.ZERO,true);stage.hud._process(.2)
	await capture(stage,"mounted-calm-broken-metal-guard")
	print("Mounted contact audit: ",checks," checks, ",failures," failures")
	quit(failures)
