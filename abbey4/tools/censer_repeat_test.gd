extends SceneTree
# Actual held contextual input and per-cycle censer stamina/emission,
# recovery, remap, focus, equipment and persistence.
const Kind=preload("res://enemy_kind.gd")
const Blade=preload("res://blade.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Art=preload("res://censer_swing_art.gd")
const Swing=preload("res://censer_swing.gd")
const Bindings=preload("res://input_bindings.gd")
const Area=preload("res://sprite_test_area.gd")
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func click(stage,button:int,pressed:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=button;event.pressed=pressed;event.position=Vector2(840,360)
	stage._input(event)
func key(stage,code:int,pressed:bool)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.pressed=pressed
	stage._input(event)
func ticks(stage,n:int)->void:
	for i in n:stage._knight(1./60.,Vector2.ZERO,false)
func ready(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.resume_game()
	stage.exploration=true;stage.phase=stage.Phase.FIGHT;stage.settings.godmode=false
	stage.mouse_in_window=false;stage.direction=Vector2.RIGHT
	stage.hp=100;stage.stamina=100.;stage.stamina_cap=100.
	stage.swing=0.;stage.attack_queue=0.;stage.attack_held=false;stage.attack_pose_hold=false;stage.attack_linger_frames_left=0
	stage.censer_swing.clear();stage.attack_bindings_down.clear();stage.guard_bindings_down.clear()
	stage.guard=false;stage.shieldless_aim=false;stage.broken=0.;stage.dodge=0.;stage.velocity=Vector2.ZERO;stage.impulse=Vector2.ZERO
func capture(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage._process(0.);stage.painting.queue_redraw()
	await frames()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))==OK,"Actual capture "+name)
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://censer-repeat-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false);demo.run.minutes=720.
	var gear=demo.inventory
	for id:String in ["sword","shield","censer"]:
		if not gear.owns(id):gear.add_to_backpack(id)
	gear.add_to_backpack("incense",4)
	gear.load_censer("censer","incense")
	demo._enter_floor(0,"entry");await frames()
	var stage=demo.stage;ready(stage)
	stage.enemies.clear()
	for region:Rect2 in stage.plan.floor_regions:
		var center:=region.get_center()
		if [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP].all(func(a):return stage._clear_path(center,center+a*65.)):
			stage.player=center;break
	gear.body.right_arm="censer";gear.body.left_arm="shield"
	gear.toggle_censer()
	var emissions:Array=[]
	stage.censer_swing_emitted.connect(func(at,fuel):emissions.append([at,fuel]))
	# Hold primary; each new cycle gets fresh hit ledger and exactly one
	# world release. Physics advances via the real knight arbitration.
	ready(stage)
	gear.body.right_arm="censer";gear.body.left_arm="shield"
	stage.incense.field.clear()
	var before:int=emissions.size()
	var target=stage.Devil.new();target.pos=stage.player+Art.ground_world(Vector2.RIGHT,"right_arm",Art.RELEASE_FRAME);target.hp=20.;target.max_hp=20.;target.radius=10.
	stage.enemies.assign([target])
	click(stage,MOUSE_BUTTON_LEFT,true)
	for i in 300:
		ticks(stage,1)
		if emissions.size()>=before+3:break
	check(emissions.size()==before+3 and is_equal_approx(stage.stamina,100.-3.*Swing.STAMINA) and is_equal_approx(target.hp,20.-3.*Swing.DAMAGE) and stage.censer_swing.active(),"Held primary continuously repeats three separate stamina/contact/release cycles")
	check(stage.incense.field.pending.size()==3 and stage.incense.field.pending.all(func(p):return p.swing),"One actual spatial smoke birth per swing, no duplicate emissions")
	click(stage,MOUSE_BUTTON_LEFT,false)
	ticks(stage,160)
	check(emissions.size()==before+3 and not stage.censer_swing.active() and stage.censer_swing.bindings_down.is_empty(),"Release retires future cycles but finishes current recovery")
	ready(stage)
	gear.body.right_arm="sword";gear.body.left_arm="censer"
	before=emissions.size()
	click(stage,MOUSE_BUTTON_RIGHT,true)
	for i in 220:
		ticks(stage,1)
		if emissions.size()==before+1 and stage.censer_swing.active() and stage.censer_swing.time<Art.ACTIVE_FIRST*Art.FRAME_TIME:break
	check(stage.censer_swing.active() and stage.censer_swing.time<Art.ACTIVE_FIRST*Art.FRAME_TIME and emissions.size()==before+1,"Held secondary begins a fresh left-arm cycle only after full recovery")
	click(stage,MOUSE_BUTTON_RIGHT,false);ticks(stage,140)
	check(emissions.size()==before+2 and not stage.censer_swing.active(),"Release during next windup still completes that active swing, no subsequent one")
	# The other physical attack binding still performs ordinary sword.
	click(stage,MOUSE_BUTTON_LEFT,true);click(stage,MOUSE_BUTTON_LEFT,false)
	check(stage.attack_queue>0. and not stage.censer_swing.active(),"Weapon primary remains ordinary beside secondary censer")
	ready(stage)
	gear.body.right_arm="censer";gear.body.left_arm="shield"
	var previous_bindings:=Bindings.bindings().duplicate(true)
	var remapped:=previous_bindings.duplicate(true);remapped.attack=[[KEY_H,0],[KEY_J,0]]
	Bindings.load_saved(remapped)
	before=emissions.size()
	key(stage,KEY_H,true);key(stage,KEY_J,true)
	ticks(stage,50);key(stage,KEY_H,false)
	check(stage.censer_swing.bindings_down.size()==1,"Releasing one of two remapped physical tokens leaves logical hold")
	for i in 200:
		ticks(stage,1)
		if emissions.size()>=before+2:break
	key(stage,KEY_J,false);ticks(stage,140)
	check(emissions.size()==before+2 and not stage.censer_swing.active(),"Remapped alternate repeats until final physical release only")
	Bindings.load_saved(previous_bindings)
	ready(stage);before=emissions.size()
	click(stage,MOUSE_BUTTON_LEFT,true);ticks(stage,8)
	var frozen:float=stage.censer_swing.time
	stage.pause_game();stage._physics_process(.3)
	check(stage.censer_swing.time==frozen and stage.censer_swing.bindings_down.is_empty(),"Pause freezes committed swing and clears repeat latch")
	stage.resume_game();ticks(stage,180)
	check(emissions.size()==before+1 and not stage.censer_swing.active(),"Resume finishes old cycle but does not restart without new press")
	ready(stage);before=emissions.size()
	click(stage,MOUSE_BUTTON_LEFT,true);ticks(stage,8)
	stage._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(stage.censer_swing.bindings_down.is_empty(),"Focus loss clears repeat latch")
	stage.resume_game();ticks(stage,180)
	check(emissions.size()==before+1 and not stage.censer_swing.active(),"Focus resume cannot perpetually swing")
	ready(stage);before=emissions.size()
	click(stage,MOUSE_BUTTON_LEFT,true);ticks(stage,8)
	gear.body.right_arm=""
	ticks(stage,5)
	gear.body.right_arm="censer";ticks(stage,180)
	check(emissions.size()==before and not stage.censer_swing.active() and stage.censer_swing.bindings_down.is_empty(),"Stowing midwind cancels future cycles and no stale re-equip attack")
	click(stage,MOUSE_BUTTON_LEFT,false)
	ready(stage);stage.enemies.clear()
	gear.body.right_arm="censer";gear.body.left_arm="shield"
	before=emissions.size()
	gear.toggle_censer();click(stage,MOUSE_BUTTON_LEFT,true)
	ticks(stage,160)
	check(stage.censer_swing.active() and emissions.size()==before,"Unlit held censer still repeats physically but never emits")
	click(stage,MOUSE_BUTTON_LEFT,false);ticks(stage,140)
	gear.toggle_censer()
	# A contextual swap changes the physical button assignment; the
	# committed cycle may finish but the previous hold must not repeat.
	ready(stage);before=emissions.size()
	gear.body.right_arm="censer";gear.body.left_arm="shield"
	click(stage,MOUSE_BUTTON_LEFT,true);ticks(stage,8)
	gear.body.left_arm="sword"
	ticks(stage,180)
	check(emissions.size()==before+1 and not stage.censer_swing.active() and stage.censer_swing.bindings_down.is_empty(),"Other-hand equipment changes cancel old contextual repeat, preserving the committed swing")
	click(stage,MOUSE_BUTTON_LEFT,false)
	# Fatigue slows each new swing independently, including exhausted
	# repeated actions. The active motion remains the normal speed.
	ready(stage);before=emissions.size()
	gear.body.right_arm="censer";gear.body.left_arm="shield"
	stage.stamina=0.
	click(stage,MOUSE_BUTTON_LEFT,true)
	ticks(stage,12)
	check(stage.censer_swing.active() and stage.censer_swing.last_frame<Art.ACTIVE_FIRST and stage.stamina==0.,"Exhausted sustained attack still starts slow windup")
	var first_effort:float=stage.censer_swing.effort
	for i in 420:
		ticks(stage,1)
		if emissions.size()>=before+1 and stage.censer_swing.active() and stage.censer_swing.time<Art.ACTIVE_FIRST*Art.FRAME_TIME:break
	check(emissions.size()==before+1 and stage.censer_swing.active() and stage.censer_swing.effort==first_effort and stage.censer_swing.last_frame<Art.ACTIVE_FIRST,"Exhausted held action starts a second independently slow windup after full recovery")
	click(stage,MOUSE_BUTTON_LEFT,false);ticks(stage,420)
	check(emissions.size()==before+2 and not stage.censer_swing.active(),"Exhausted release finishes active second cycle without extra emission")
	# Detached Studio Test uses the same held-input continuation semantics.
	var rig:=Rig.new();rig.look.right_arm="censer";rig.look.left_arm="shield"
	var area:=Area.new();area.configure_preview(rig,"male",{})
	root.add_child(area);area.set_physics_process(false);await frames()
	click(area,MOUSE_BUTTON_LEFT,true)
	for i in 90:area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.preview_censer_time>=0. and area.preview_censer_time<.5 and area.pose_clip==Art.CLIPS[0],"Detached Test holds through full recovery into next censer cycle")
	click(area,MOUSE_BUTTON_LEFT,false)
	for i in 90:area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.preview_censer_time<0.,"Detached release finishes current swing without repeat")
	area.queue_free();await frames()
	ready(stage);stage.enemies.clear();gear.body.right_arm="censer";gear.body.left_arm="shield"
	click(stage,MOUSE_BUTTON_LEFT,true);ticks(stage,38)
	await capture(stage,"repeating-censer-actual")
	# A live held action is deliberately not saved/restarted as input.
	check(demo.checkpoint(),"Active repeat checkpoint succeeds without serialized input latch")
	demo._resume_slot(demo.run.slot);await frames()
	stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
	check(stage.censer_swing.bindings_down.is_empty() and not stage.censer_swing.active(),"Run reload never synthesizes another held attack")
	print("Censer repeat audit: ",checks," checks, ",failures," failures")
	quit(failures)
