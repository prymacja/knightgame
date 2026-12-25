extends SceneTree
# Actual expedition native mask strikes, ordinary hare loot and
# physical censer strikes; the rare killer keeps ordinary HP damage.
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
func actor_id(stage,foe)->String:
	for id:String in stage.actor_by_id:
		if stage.actor_by_id[id]==foe:return id
	return ""
func equip(stage,weapon:String,left:bool)->void:
	stage.inventory.body.right_arm="shield" if left else weapon
	stage.inventory.body.left_arm=weapon if left else "shield"
	stage.inventory.set_condition(weapon,.02,false)
	stage.guard=false
	stage.mace_hit_cooldown=0.
func clear_traces(stage)->void:
	stage.painting.touched.clear();stage.painting.inner_touched.clear();stage.painting.sword_touched.clear()
	stage.painting.clear_head_contacts();stage.painting.sword_motion=null;stage.painting.traced_id=-1
# Search genuine native contact against a real full-health target at its
# original ground anchor; never insert a synthetic touched flag.
func native_hit(stage,foe,weapon:String,alternate:bool)->bool:
	var before:float=foe.hp
	for h in 8:
		var ray:=Vector2.from_angle(h*TAU/8.)
		for distance:float in [18.,24.,30.,36.,42.,48.,54.,66.,78.,90.,102.]:
			var at:Vector2=foe.pos-ray*distance
			if not stage._actor_position_clear(at,11.) or not stage._clear_path(at,foe.pos):continue
			stage.player=at
			stage.direction=ray;stage.hold_direction=ray
			for phase:float in [.90,.85,.7,.58,.46,.32,.20,.12]:
				clear_traces(stage)
				stage.swing_id+=1
				stage.swing_duration=Blade.attack_duration(weapon,alternate)
				stage.swing=Blade.release_time(weapon)*phase
				stage.attack_pose_hold=true;stage.swing_alt=alternate;stage.cut=Blade.attack_cut(weapon,alternate,0)
				stage.strike_condition_id=stage.swing_id
				stage.strike_condition_weapon=weapon
				stage.strike_condition_factor=stage.inventory.weapon_multiplier(weapon)
				stage.painting.trace_headless()
				if stage.painting.touched.get(foe,-1)!=stage.swing_id:continue
				stage._sweep()
				stage.swing=0.;stage.attack_pose_hold=false
				clear_traces(stage)
				return foe.hp<before
	stage.swing=0.;stage.attack_pose_hold=false
	clear_traces(stage)
	return false
func spawn_hare(stage,kind:="hare"):
	stage.enemies.clear()
	stage.player=stage.plan.bounds.get_center()
	stage.spawn_random(kind,true)
	if stage.enemies.is_empty():return null
	return stage.enemies[-1]
func loot_ok(stage,foe)->bool:
	var id:=actor_id(stage,foe)
	return not id.is_empty() and stage.floor_state.corpses.has("corpse_"+id) and stage.floor_state.corpses["corpse_"+id].loot.get("raw_meat",0)>0

func capture(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage._process(0.);stage.painting.queue_redraw()
	await frames()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))==OK,"Actual capture "+name)
func run()->void:
	check(Kind.weapon_strike_damage("hare",.7,.35)==.7 and Kind.weapon_strike_damage("hare",.7,.35,true)==.35 and Kind.weapon_strike_damage("killer_hare",9.5,.35)==.35 and Kind.weapon_strike_damage("doe",3.5,.35)==.35 and Kind.profile("hare").hp==.7,"Pure hunting rule affects only ordinary hare and unblocked strike")
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://hare-censer-repeat-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false);demo.run.minutes=720.
	var gear=demo.inventory
	for id:String in ["sword","spear","mace","halberd","battle_axe","torch","shield","censer"]:
		if not gear.owns(id):gear.add_to_backpack(id)
	var encounter:Dictionary={"seed":68,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(812,512),"return_zoom":1,"regional_encounter_v5":true,"regional_props_v6":true,"wide_arena_v7":true,"ambient_wildlife_v8":true,"regional_theme":"bear","difficulty":"strong","wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_hives_v1":true,"state":Land.state()}
	demo._enter_wilderness(encounter,"entry");await frames()
	var stage=demo.stage;ready(stage)
	var natural:Array=stage.enemies.filter(func(e):return e.creature=="hare")
	check(natural.size()==1 and natural[0].incidental_wildlife,"Actual seeded natural ordinary hare")
	if natural.is_empty():quit(failures+1);return
	var hare=natural[0]
	stage.enemies.assign([hare])
	equip(stage,"sword",false)
	check(native_hit(stage,hare,"sword",false) and hare.hp<=0. and loot_ok(stage,hare),"Full-health naturally generated hare dies from actual worn sword contact and drops raw meat")
	await capture(stage,"hare-one-hit-natural-loot")
	var natural_id:=actor_id(stage,hare)
	var all_hunts:=true
	var total:=0
	for weapon:String in ["sword","spear","mace","halberd","battle_axe","torch"]:
		for left in [false,true]:
			for alternate in [false,true]:
				ready(stage);equip(stage,weapon,left)
				var foe=spawn_hare(stage)
				if foe==null:all_hunts=false;continue
				var full:float=foe.hp
				var hit:=native_hit(stage,foe,weapon,alternate)
				var one_hit:bool=full==Kind.profile("hare").hp and hit and foe.hp<=0. and foe.mode=="dead" and loot_ok(stage,foe)
				check(one_hit,"%s %s %s real full-health hare contact + loot"%[weapon,"left" if left else "right","alternate" if alternate else "primary"])
				all_hunts=all_hunts and one_hit
				total+=1
	check(all_hunts and total==24,"All six usable attack weapons, both hands and both strike modes kill on first contact")
	ready(stage);equip(stage,"sword",false)
	var killer=spawn_hare(stage,"killer_hare")
	check(killer!=null and native_hit(stage,killer,"sword",false) and killer.hp>0. and killer.hp<Kind.profile("killer_hare").hp and not stage.floor_state.corpses.has("corpse_"+actor_id(stage,killer)),"Real native strike does not one-shot the Killer White Hare")
	check(demo.checkpoint(),"Actual hare kill ledger checkpoint")
	demo._resume_slot(demo.run.slot);await frames()
	stage=demo.stage;ready(stage)
	check(not stage.actor_by_id.has(natural_id) and stage.floor_state.corpses.has("corpse_"+natural_id) and stage.floor_state.corpses["corpse_"+natural_id].loot.get("raw_meat",0)>0,"Natural hunt remains dead with raw meat after actual save/reload")
	# Dungeon actual censer rules and world emission listener.
	demo._enter_floor(0,"entry");await frames()
	stage=demo.stage;ready(stage)
	gear=stage.inventory
	stage.enemies.clear()
	for region:Rect2 in stage.plan.floor_regions:
		var center:=region.get_center()
		if [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP].all(func(a):return stage._clear_path(center,center+a*65.)):
			stage.player=center;break
	gear.add_to_backpack("incense",4)
	gear.load_censer("censer","incense")
	gear.toggle_censer()
	var emissions:Array=[]
	stage.censer_swing_emitted.connect(func(at,fuel):emissions.append([at,fuel]))
	for left in [false,true]:
		ready(stage)
		gear.body.left_arm="censer" if left else "shield"
		gear.body.right_arm="shield" if left else "censer"
		var hand:="left_arm" if left else "right_arm"
		var id_before:int=stage.floor_state.enemy_spawn_serial
		stage.spawn_random("hare",true)
		var foe=stage.enemies[-1]
		foe.pos=stage.player+Art.ground_world(Vector2.RIGHT,hand,Art.RELEASE_FRAME)
		var before:int=emissions.size()
		click(stage,MOUSE_BUTTON_LEFT,true);click(stage,MOUSE_BUTTON_LEFT,false)
		ticks(stage,90)
		check(foe.hp<=0. and foe.mode=="dead" and actor_id(stage,foe)=="debug_foe_%d"%id_before and stage.floor_state.corpses.has("corpse_"+actor_id(stage,foe)) and emissions.size()==before+1,"Physical censer single strike kills ordinary hare "+hand)
		stage.enemies.clear()
	print("Hare one-hit audit: ",checks," checks, ",failures," failures")
	quit(failures)
