extends SceneTree
const Flight=preload("res://expedition/dungeon_flight.gd")
const Layout=preload("res://expedition/layout.gd")
const Bandits=preload("res://bandit_enemy.gd")
const Kind=preload("res://enemy_kind.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("knightgame-dungeon-flight")
func check(ok:bool,what:String)->void:
	checks+=1; print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frames(n:=2)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func button_for(node:Node,words:String)->Button:
	if node is Button and node.text==words:return node
	for child in node.get_children():
		var found:=button_for(child,words)
		if found!=null:return found
	return null
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.paused=false
	stage.hp=100;stage.injury=0.;stage.settings.global_light=0.;stage.settings.brightness=1.
	stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
func make_foe(stage,id:String,species:String,p:Vector2,seed_value:=0):
	var actor=stage.Devil.new();actor.pos=p;stage._configure_enemy(actor,species,seed_value,0)
	var src={"id":id,"position":p,"kind":"bandit" if species=="bandit" else "wild beast","sprite":species,"hp_scale":1.}
	if species=="bandit":src.bandit_seed=seed_value
	stage.floor_state.spawned_enemies.append(src);stage.actor_by_id[id]=actor;stage.enemy_source_by_id[id]=src;stage.enemies.append(actor)
	return actor
func clear_bandits(stage)->void:
	# Do not invent deaths for the rest of the generated roster in the audit.
	stage.enemies.clear()
func safe_near(stage,centre:Vector2,distance:float,radius:float)->Vector2:
	for i in 32:
		var p:Vector2=centre+Vector2.from_angle(i*TAU/32.)*distance
		if stage._resolve(p,radius).distance_to(p)<.1 and stage._clear_path(p,centre):return p
	return Vector2.INF
func mercy_seed(wanted:bool)->int:
	for i in 1000:
		if not Bandits.brave_seed(i) and (posmod(hash(Vector2i(i,0x4d657263)),2)==0)==wanted:return i
	return -1
func tick(stage,d,n:int)->void:
	for i in n:
		stage.tactical_plan_budget=1;stage._devil(d,1./60.)
		if d.hp<=0. or d.mode=="beg":break
func shot(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage._process(0.);await frames(3)
	DirAccess.make_dir_recursive_absolute(out)
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func eye_pixels(stage,centres:PackedVector2Array,image:Image)->Array[Color]:
	var colors:Array[Color]=[]
	for p:Vector2 in centres:
		var cell:=Vector2i(((p+stage.painting.position)*.5).floor())
		if cell.x>=0 and cell.y>=0 and cell.x<image.get_width() and cell.y<image.get_height():colors.append(image.get_pixelv(cell))
	return colors
func run()->void:
	# Check finite 50/50 hash classification without rerolling equipment.
	var count:=0
	for i in 600:count+=int(posmod(hash(Vector2i(i,0x4d657263)),2)==0)
	check(count>255 and count<345,"Stable approximately half mercy outcomes")
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	var play:=button_for(flow.tuning.main_page,"Play")
	check(play!=null,"Actual Play entry")
	flow.tuning.codex_store.directory="user://dungeon-flight-"+str(Time.get_ticks_usec())
	play.pressed.emit();await process_frame;await process_frame
	if not is_instance_valid(flow.play_slots):quit(failures+1);return
	flow.play_slots.choices[0].pressed.emit()
	var play_deadline:=Time.get_ticks_msec()+60000
	while not is_instance_valid(flow.active) and Time.get_ticks_msec()<play_deadline:await process_frame
	var demo=flow.active
	if not is_instance_valid(demo):quit(failures+1);return
	demo.seed_text="42";demo._start_run();await frames()
	demo._enter_floor(0)
	await frames()
	var stage=demo.stage;freeze(stage);clear_bandits(stage)
	check(demo.run.floors[0].dungeon_fauna_v1 and stage.floor_state.has("dungeon_fauna"),"New floor persists independent fauna roll")
	check(not stage.plan.enemies.is_empty() and stage.plan.enemies.filter(func(e):return e.sprite=="bandit").size()==3,"Bandit roster not replaced by wildlife")
	# Test deterministic additional sources on ten independent RNG streams
	# using the same real plan, avoiding repeated expensive procedural gen.
	var fauna_total:=0;var stable:=true;var wolves:=0
	for seed_value in 100:
		var a:=Flight.populate(stage.plan,seed_value,0)
		var b:=Flight.populate(stage.plan,seed_value,0)
		stable=stable and a==b
		for source:Dictionary in a:
			fauna_total+=1; wolves+=int(source.sprite=="wolf")
			stable=stable and Layout.inside_floor(stage.plan,source.position) and stage._resolve(source.position,Kind.clearance(source.sprite)).distance_to(source.position)<.2 and source.position.distance_to(stage.plan.entry)>210.
	check(stable and fauna_total>5 and fauna_total<60 and wolves<10,"Rare deterministic additive animals on safe physical sites: "+str(fauna_total)+", wolves "+str(wolves))
	# Supplicant seed is independent of outfit and bravery. Place a wounded
	# human at an actual approach while the knight blocks the entrance.
	stage.inventory.body.right_arm="torch";stage.inventory.set_condition("torch",1.)
	stage.player=stage.plan.entry
	var p:=safe_near(stage,stage.player,82.,20.)
	check(p.is_finite(),"Safe actor position near entry")
	if not p.is_finite():quit(failures+1);return
	var fleeing=make_foe(stage,"debug_foe_mercy_spare","bandit",p,mercy_seed(true))
	fleeing.hp=fleeing.max_hp*.15;fleeing.flight_state="panic"
	var grid:AStarGrid2D=stage._navigation_grid(int(fleeing.radius))
	stage.grids[int(fleeing.radius)]=grid
	# Gate guard blocks only the transient flight planner, not the shared grid.
	var gate:=Flight.gate_cell(stage,fleeing,grid)
	check(grid.is_in_boundsv(gate) and not grid.is_point_solid(gate),"Real gate approach is legal for the bandit's radius")
	var before_grid:=grid.is_point_solid(gate)
	check(not Flight.plan(stage,fleeing),"Player occupying stair approach prevents successful route")
	check(grid.is_point_solid(gate)==before_grid,"Actor path planner restores shared grid after temporary exclusion")
	tick(stage,fleeing,130)
	check(fleeing.mode=="beg" and fleeing.flight_cornered and fleeing.flight_mercy_offered,"Cornered coward reaches single deterministic begging state")
	var pose:=Bandits.pose(fleeing,0.)
	var rendered=Bandits.render(fleeing,0.)
	check(pose.clip=="Pray" and rendered.look.left_arm=="" and rendered.look.right_arm=="","Actual kneeling unarmed pose without deleting gear")
	demo._process(0.)
	await frames()
	var spare:=button_for(demo.dialog,"Spare") if is_instance_valid(demo.dialog) else null
	var kill:=button_for(demo.dialog,"Kill") if is_instance_valid(demo.dialog) else null
	check(spare!=null and kill!=null and demo.suspended and stage.paused,"Real mercy modal with both explicit choices and suspended simulation")
	if spare==null:quit(failures+1);return
	await shot(stage,"mercy-modal")
	spare.pressed.emit();await frames();stage.set_physics_process(false)
	check(fleeing.flight_state=="spared" and fleeing.mode=="flee" and not demo.suspended,"Spare dismisses modal and restores walking")
	var destination:Vector2=stage.plan.rooms[-1]
	stage.player=destination
	tick(stage,fleeing,600)
	check(fleeing.flight_state=="escaped" and fleeing.hp==0. and fleeing.mode=="escaped","Spared human reaches actual entry and leaves")
	stage.snapshot()
	check(stage.floor_state.enemies.debug_foe_mercy_spare.flight_state=="escaped" and not stage.floor_state.corpses.has("corpse_debug_foe_mercy_spare"),"Escape persists without fake corpse/loot")
	# Kill choice retains the human alive but kneeling and wholly inert.
	stage.player=stage.plan.entry
	var doomed=make_foe(stage,"debug_foe_mercy_kill","bandit",p,mercy_seed(true))
	doomed.hp=doomed.max_hp*.15;doomed.flight_state="panic"
	tick(stage,doomed,130);demo._process(0.);await frames()
	kill=button_for(demo.dialog,"Kill") if is_instance_valid(demo.dialog) else null
	check(kill!=null,"Second genuine mercy encounter")
	if kill!=null:kill.pressed.emit();await frames()
	var held:Vector2=doomed.pos
	tick(stage,doomed,90)
	check(doomed.mode=="helpless" and doomed.hp>0. and doomed.pos==held and Bandits.pose(doomed,0.).clip=="Pray","Kill choice leaves harmless kneeling target for next actual strike")
	await shot(stage,"mercy-helpless")
	# Other half fights while cornered, then leaves when route reopens.
	var fighter=make_foe(stage,"debug_foe_cornered","bandit",p,mercy_seed(false))
	fighter.hp=fighter.max_hp*.15;fighter.flight_state="panic"
	tick(stage,fighter,150)
	check(fighter.flight_cornered and fighter.mode!="beg" and fighter.mode in ["wind","recover","idle","walk","guard"],"Other cornered human fights instead of begging")
	# Floor departure removes an already proven stuck panic without corpse.
	stage.retire_cornered_on_departure()
	stage.snapshot()
	check(fighter.flight_state=="escaped" and not stage.floor_state.corpses.has("corpse_debug_foe_cornered"),"Actual departure retirement never creates reward")
	# A fresh wolf sees the knight without any light; a carried wick then
	# triggers one committed aggressive transition, not attack in the dark.
	clear_bandits(stage)
	stage.inventory.body.right_arm="";stage.inventory.body.left_arm=""
	stage.floor_state.lit_fixtures.clear();stage._sync_fixtures();demo.run.minutes=0.
	var at:Vector2=stage.plan.rooms[0]
	stage.player=at
	var found:=safe_near(stage,at,100.,20.)
	for room:Vector2 in stage.plan.rooms:
		if stage._resolve(room+Vector2(0,-100),20.).distance_to(room+Vector2(0,-100))<.1 and stage._clear_path(room,room+Vector2(0,-100)):
			stage.player=room;found=room+Vector2(0,-100);break
	check(found.is_finite(),"Visible unoccupied wild animal site")
	if not found.is_finite():quit(failures+1);return
	stage.inventory.body.right_arm=""
	var wolf=make_foe(stage,"debug_foe_wary","wolf",found)
	wolf.turn_heading=posmod(roundi(wolf.pos.direction_to(stage.player).angle()*8./TAU),8)
	var eyes:=Flight.eye_centres(stage,wolf)
	check(eyes.size()>=1 and eyes.size()<=2,"Exact pose registers one native texel per visible eye")
	var towards:int=wolf.turn_heading
	wolf.turn_heading=posmod(towards+4,8)
	check(Flight.eye_centres(stage,wolf).is_empty(),"No green glint on opposite-facing animal")
	wolf.turn_heading=towards
	if DisplayServer.get_name()!="headless":
		stage._process(0.);await frames(3)
		var mask:int=stage.light.get_shader_parameter("wary_eye_mask")
		var dark:=eye_pixels(stage,eyes,stage.lit.get_texture().get_image())
		stage.light.set_shader_parameter("wary_eye_mask",0)
		await frames(2)
		var control:=eye_pixels(stage,eyes,stage.lit.get_texture().get_image())
		var visible:=false
		for i in mini(dark.size(),control.size()):
			visible=visible or (dark[i].g>dark[i].r*2. and dark[i].g>control[i].g+.025)
		check(mask!=0 and visible,"Actual dungeon native framebuffer renders dark green eye on the actor slot")
		await shot(stage,"wolf-eye-dark")
	stage._devil(wolf,1./60.)
	check(wolf.flight_state=="dark" and not wolf.flight_lit and wolf.mode not in ["wind","lunge"],"Unlit visible wolf flees instead of attacking")
	stage.inventory.body.right_arm="torch";stage.inventory.set_condition("torch",1.)
	wolf.light_probe_wait=0.
	stage._devil(wolf,1./60.)
	check(wolf.flight_lit and wolf.flight_state=="" and not wolf.flight_cornered,"Direct carried light wakes aggression once")
	await shot(stage,"wolf-eye-illuminated")
	if DisplayServer.get_name()!="headless":
		var lit_pixels:=eye_pixels(stage,Flight.eye_centres(stage,wolf),stage.lit.get_texture().get_image())
		stage.light.set_shader_parameter("wary_eye_mask",0)
		await frames(2)
		var lit_control:=eye_pixels(stage,Flight.eye_centres(stage,wolf),stage.lit.get_texture().get_image())
		check(lit_pixels==lit_control,"Carried torch suppresses native green glint pixel-exactly")
	# Save/resume the real visited floor; retired actors do not return.
	stage.snapshot();check(demo.checkpoint(),"Live floor save")
	demo._enter_floor(1);await frames()
	demo._enter_floor(0,"resume");await frames()
	stage=demo.stage;freeze(stage)
	check(not stage.actor_by_id.has("debug_foe_mercy_spare") and not stage.actor_by_id.has("debug_foe_cornered") and not stage.floor_state.corpses.has("corpse_debug_foe_mercy_spare"),"Real floor exit and re-entry keep escaped IDs retired without corpses")
	check(stage.actor_by_id.has("debug_foe_mercy_kill") and stage.actor_by_id.debug_foe_mercy_kill.mode=="helpless","Helpless human remains kneeling after reload")
	print("Dungeon flight audit: ",checks," checks, ",failures," failures");quit(failures)
