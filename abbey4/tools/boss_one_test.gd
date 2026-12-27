extends SceneTree
const Layout=preload("res://expedition/layout.gd")
const Kind=preload("res://enemy_kind.gd")
const BossOne=preload("res://expedition/boss_one_layout.gd")
const CorpseLoot=preload("res://expedition/corpse_loot.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func button_for(node:Node,words:String)->Button:
	if node is Button and node.text==words:return node
	for child in node.get_children():
		var found:=button_for(child,words)
		if found!=null:return found
	return null

func wait_floor(demo)->bool:
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	return not demo.loading_floor and demo._in_floor()

func run_shot(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.paused=false
	stage._process(0.)
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var folder:=OS.get_temp_dir().path_join("knightgame-boss-one")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(name+".png"))

func _initialize()->void:
	var plan:=Layout.generate(42,Layout.BOSS_FLOOR,true,false,true,true,true)
	check(Layout.FLOOR_COUNT==11 and Layout.PROCEDURAL_FLOOR_COUNT==9 and plan.custom_floor=="Boss-1","authored tenth floor separate from nine procedural layers")
	check(plan==Layout.generate(-99,Layout.BOSS_FLOOR,false,true,false,false,false),"exact authored plan independent of seed and procedural flags")
	check(plan.walls.size()==Layout.WALL_LIMIT and plan.rocks.size()<=Layout.ROCK_LIMIT and plan.fixtures.size()<8,"shared renderer array capacities")
	for gate:Dictionary in plan.gates:
		check(Layout.exterior_gate(plan,gate.sill),"gate opens only onto exterior: "+gate.kind)
	var grid:=Layout.route_grid(plan)
	var occupied:=plan.duplicate()
	occupied.rocks=plan.rocks.duplicate()
	for spawn:Dictionary in plan.enemies:
		occupied.rocks.append(Vector3(spawn.position.x,spawn.position.y,58. if spawn.get("boss_one",false) else Kind.clearance(spawn.sprite)))
	check(Layout._prop_routes_ok(plan,grid,Layout.route_grid(occupied)),"enemies, all prop approaches and exit remain reachable with initial foes occupied")
	check(Layout._player_prop_routes_ok(plan,Layout.player_route_grid(plan)),"padded player routes to exit, props and camp")
	check(not Layout.inside_floor(plan,Vector2(300,0)) and Layout.inside_floor(plan,Vector2(824,0)),"old corridor footprint has real exterior, not rectangular fill")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	var play:=button_for(flow.tuning.main_page,"Play")
	check(play!=null and button_for(flow.tuning.main_page,"Dungeon Demo")==null,"only Play accesses the campaign")
	flow.tuning.codex_store.directory="user://boss1-test-"+str(Time.get_ticks_usec())
	play.pressed.emit();await process_frame;await process_frame
	if not is_instance_valid(flow.play_slots):quit(failures+1);return
	flow.play_slots.choices[0].pressed.emit()
	var play_deadline:=Time.get_ticks_msec()+60000
	while not is_instance_valid(flow.active) and Time.get_ticks_msec()<play_deadline:await process_frame
	var demo=flow.active
	if not is_instance_valid(demo):quit(failures+1);return
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.pause_stage()
	demo._open_settings(true)
	await process_frame
	var boss:=button_for(flow.tuning.tabs.get_child(flow.tuning.teleport_tab),"Boss-1")
	check(is_instance_valid(boss) and boss.is_visible_in_tree(),"visible Boss-1 Navigation button")
	if boss==null:quit(failures+1);return
	var scroll:ScrollContainer=boss.get_parent().get_parent()
	scroll.ensure_control_visible(boss)
	await process_frame
	check(scroll.get_global_rect().encloses(boss.get_global_rect()),"Boss-1 navigation scroll reachable")
	boss.pressed.emit()
	await process_frame
	await process_frame
	if not await wait_floor(demo):check(false,"Boss-1 load completed");quit(failures);return
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(demo.run.depth==9 and stage.floor_title()=="Boss-1" and stage.inventory==demo.inventory,"actual Navigation enters the shared persistent floor/inventory")
	check(stage.plan.custom_floor=="Boss-1" and not stage.has_regent and stage.enemies.size()==plan.enemies.size() and stage.prop_collision.size()==plan.props.size(),"real original ossuary, actors, and prop colliders instantiated")
	check(stage.light.get_shader_parameter("perspective")==true and stage.painting.tiles.generated_bounds==plan.bounds and stage.painting.tiles.floor_regions==plan.floor_regions,"standard volume walls, floor texture and footprint pipeline")
	check(stage.exit_path.size()>2 and stage._resolve(Vector2(300,0),11.).distance_to(Vector2(300,0))>100.,"actual path and void exclusion")
	var bone=stage.REGENT+Vector2(0,-100)
	check(stage._resolve(bone,11.).distance_to(bone)<.04 and stage.light.get_shader_parameter("regent")==Vector2(-9000,-9000),"Former Regent position is now walkable with no giant caster")
	check(stage._resolve(Vector2(60,-1000),11.).x>72.,"north chamber perimeter collision remains active")
	if DisplayServer.get_name()!="headless":
		flow.tuning._select_style("Default")
		stage.settings.global_light=.52
		stage.player=Vector2(375,330)
		stage.direction=Vector2.RIGHT
		await run_shot(stage,"boss1-south")
		stage.settings.distance=52.
		stage.zoom_distance=-1.
		stage.player=Vector2(560,-1330)
		stage.direction=Vector2.RIGHT
		await run_shot(stage,"boss1-ossuary")
		flow.tuning._select_style("Darkwood")
		stage._sync_style()
		check(stage.arena_style=="Darkwood" and stage.zoom.shader==flow.tuning.Styles.PRESETS.Darkwood[0],"actual shared Boss floor applies selected style")
		await run_shot(stage,"boss1-darkwood")
		flow.tuning._select_style("Default")
		stage.settings.global_light=0.
	stage.player=plan.entry
	# Direct floor entry starts at the southern gate and does not play an
	# introduction until the actual north region is entered.
	var basilisk=stage.boss_actor()
	check(basilisk!=null and basilisk.boss_one and not stage.boss_intro_active() and not stage.boss_encounter_seen() and not stage.exit_unlocked(),"Single authored boss and unopened north gate before first entry")
	check(stage.grids.has(58) and not stage.grids.has(23),"Actual boss route clearance prewarmed before first combat tick, with no ordinary Basilisk grid")
	var boss_grid:AStarGrid2D=stage.grids.get(58)
	var ordinary=stage.Devil.new()
	stage._configure_enemy(ordinary,"basilisk")
	check(boss_grid!=null and stage.grids.has(23) and stage.grids.get(58)==boss_grid and stage.grids[23]!=boss_grid,"Ordinary debug Basilisk independently prewarms radius 23 without replacing the boss grid")
	var p:=Kind.combat_profile(basilisk)
	var q:=Kind.combat_profile(ordinary)
	check(not ordinary.boss_one and ordinary.radius==23. and q==Kind.profile("basilisk"),"An ordinary Basilisk keeps its original species profile")
	check(p.speed>q.speed and p.wind<q.wind and p.recover<q.recover and p.cooldown<q.cooldown and basilisk.radius==p.radius and p.contact>q.contact,"Only boss moves and attacks faster with larger contact reach")
	check(stage.plan.fixtures.size()==7 and stage.floor_state.lit_fixtures.size()==3 and int(stage.light.get_shader_parameter("fixture_count"))==3,"Three arena braziers already lit; one of eight slots reserved for camp")
	# Triple output is a real fixture slot attribute, not three duplicate
	# lights or a global exposure override.
	check(int(stage.light.get_shader_parameter("boss_brazier_mask"))==7 and is_equal_approx(float(stage.light.get_shader_parameter("boss_brazier_power")),3.),"All three lit boss room braziers use exactly triple output")
	var arena_lamps:PackedVector4Array=stage.light.get_shader_parameter("fixtures")
	check(arena_lamps[0].z==BossOne.BRAZIER_RADIUS and arena_lamps[1].z==BossOne.BRAZIER_RADIUS and arena_lamps[2].z==BossOne.BRAZIER_RADIUS,"Special fixture reach uses the authored arena radius, without duplicate lamps")
	# The shadow-derived receiver page must cover every original native
	# pigment texel for all 400 poses, including the thin bill, flared
	# wings, tail and Fall frames.
	var boss_sheet:Dictionary=stage.painting._creature_sheet("basilisk")
	var receiver_texture:Texture2D=load("res://art/basilisk_boss_receiver.png")
	var receiver_image:=receiver_texture.get_image()
	var pigment_image:Image=boss_sheet.texture.get_image()
	if receiver_image!=null and pigment_image!=null:
		var receiver_bytes:=receiver_image.get_data()
		var pigment_bytes:=pigment_image.get_data()
		var alpha_matches:=receiver_image.get_size()==pigment_image.get_size() and receiver_bytes.size()==pigment_bytes.size()
		var max_height:=0
		if alpha_matches:
			for k in range(3,receiver_bytes.size(),4):
				if receiver_bytes[k]!=pigment_bytes[k]:
					alpha_matches=false;break
				if receiver_bytes[k]>0:max_height=maxi(max_height,receiver_bytes[k-3])
		check(alpha_matches and max_height>170 and float(max_height)*1.5<float(stage.light.get_shader_parameter("roof_light_height")),"Receiver page matches all native pose coverage and the shaft source is above the boss")
	stage.player=stage.plan.exit
	check(demo._nearby()[1]=="locked_exit" and demo.interaction_prompt().text=="Locked gate","Living boss blocks the reachable exit interaction")
	demo._interact()
	check(not demo.run.finished,"Living boss cannot complete the descent")
	# First legitimate arrival immediately freezes all game simulation.
	stage.player=Vector2(824,-470)
	stage.settings.distance=40.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	stage._process(0.)
	var before_view:Vector2=stage.view_size
	var before_player:Vector2=stage.player
	var before_hp:int=stage.hp
	var before_stamina:float=stage.stamina
	var before_mode:String=basilisk.mode
	var before_boss_hp:float=basilisk.hp
	var before_boss_pos:Vector2=basilisk.pos
	var before_clock:float=stage.clock
	stage._physics_process(1./60.)
	check(stage.boss_intro_active() and stage.boss_encounter_seen() and stage.boss_intro_elapsed>0. and stage.floor_state.boss_intro_seen,"Northern room entry commits the introduction")
	var saved_mid:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved_mid.floors[9].boss_intro_seen and saved_mid.floors[9].enemies[BossOne.BOSS_ID].mode==before_mode,"Initial checkpoint contains seen bit and ordinary combat mode, not a reveal attack")
	var old_elapsed:float=stage.boss_intro_elapsed
	stage.pause_game()
	stage._physics_process(1.)
	check(stage.boss_intro_elapsed==old_elapsed,"Pause freezes cinematic safely")
	var before_beat:int=stage.hud.organ_clock.beat_count
	var before_heart:float=stage.hud.organ_clock.heart_phase
	stage.hud._update_organ_vitals(.5)
	check(stage.hud.organ_clock.beat_count==before_beat and stage.hud.organ_clock.heart_phase==before_heart,"The new organ heartbeat also freezes during cinematic pause")

	stage.resume_game()
	# Exercise the actual focus-loss pause handler and its Continue button.
	demo.pause_on_focus_loss()
	var continue_button:=button_for(demo.dialog,"Continue")
	check(stage.paused and demo.suspended and continue_button!=null,"Focus loss opens the ordinary pause menu during the reveal")
	stage._physics_process(1.)
	check(stage.boss_intro_elapsed==old_elapsed,"Focus-loss menu holds the reveal clock")
	if continue_button!=null:continue_button.pressed.emit()
	check(not stage.paused and not demo.suspended,"Continue resumes the cinematic without a stuck pause")
	# Held attack/guard and a contextual interaction cannot arm work that
	# fires during the reveal. Actual physical events traverse normal input.
	for button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		for pressed in [true,false]:
			var mouse:=InputEventMouseButton.new()
			mouse.button_index=button_index;mouse.pressed=pressed;mouse.position=Vector2(640,360)
			Input.parse_input_event(mouse)
	var calendar:float=demo.run.minutes
	demo._interact()
	demo._process(.5)
	stage._combat_step(.5)
	check(not stage.attack_held and stage.attack_queue==0. and not stage.guard and stage.hp==before_hp and stage.player==before_player and demo.run.minutes==calendar,"Combat, interaction and calendar stay locked during cinematic input")
	for tick in 145:stage._physics_process(1./60.)
	stage._process(0.)
	check(stage.boss_intro_active() and stage.boss_intro_pose(basilisk).clip=="Strike" and stage.view_size.y<before_view.y,"Smooth pan reaches close view and the threatening native strike phase")
	check(stage.player==before_player and stage.hp==before_hp and stage.stamina==before_stamina and basilisk.mode==before_mode and basilisk.hp==before_boss_hp and basilisk.pos==before_boss_pos and stage.clock==before_clock,"Reveal changes no player position, health, stamina, enemy mode, location or combat clock")
	check(stage.light.get_shader_parameter("roof_count")==1 and stage.light.get_shader_parameter("roof_daylight")>.9 and stage.light.get_shader_parameter("actor_shadow_large_mask")==1<<stage.enemies.find(basilisk),"Authored shaft and exact scaled actor voxel caster bound")
	await run_shot(stage,"boss1-reveal")
	check(stage.boss_view_eye.x>basilisk.pos.x+70.,"Off-axis reveal eye projects the shaft across the boss rather than straight down")
	for tick in 60:
		if stage.boss_intro_elapsed<stage.BOSS_PAN+stage.BOSS_REVEAL+.70:stage._physics_process(1./60.)
	stage._process(0.)
	await run_shot(stage,"boss1-reveal-bite")
	while stage.boss_intro_active():stage._physics_process(1./60.)
	stage._process(0.)
	check(stage.view_size.is_equal_approx(before_view) and stage.camera.is_equal_approx(before_player-Vector2(0,34.)-before_view*.5) and stage.hp==before_hp,"Cinematic completes and restores gameplay camera exactly")
	stage.boss_bar._process(1.)
	check(stage.boss_bar.opacity>=.99 and stage.boss_bar.displayed_health==1. and stage.boss_bar.TITLE=="The Vile Snake-Cock","Boss bar fades in with the required title and real maximum health")
	# The new centered loot preview keeps its input coordinates; the boss
	# readout lifts above the preview instead of covering the item cells.
	var base_bar:Rect2=stage.boss_bar.bounds
	stage.hud.loot_preview_snapshot={"loot_id":"layout audit"}
	stage.hud.loot_preview_progress=1.
	stage.hud.loot_preview_items.resize(13)
	var centered:Dictionary=stage.hud._loot_preview_layout()
	stage.boss_bar._process(0.)
	check(not centered.is_empty() and centered.rect.get_center().x==640. and stage.boss_bar.bounds.end.y<centered.rect.position.y and stage.boss_bar.bounds.position.y<base_bar.position.y,"Boss bar lifts above the new centered multirow loot without covering cells")
	stage.hud._clear_loot_preview()
	stage.boss_bar._process(0.)
	check(stage.boss_bar.bounds==base_bar,"Boss bar restores native bottom position after loot disappears")

	basilisk.hp=basilisk.max_hp*.65
	stage.boss_bar._process(1.)
	var other=stage.actor_by_id["foe_boss1_amphisbaena"]
	other.hp=other.max_hp*.5
	stage.boss_bar._process(1.)
	check(is_equal_approx(stage.boss_bar.displayed_health,.65),"Boss bar tracks only that Basilisk")
	# Use the actual persisted checkpoint from the start of the reveal:
	# replaying the game from this save cannot replay or strand the camera.
	demo._resume_slot(demo.run.slot)
	await process_frame
	stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false)
	basilisk=stage.boss_actor()
	check(basilisk!=null and basilisk.hp==before_boss_hp and basilisk.mode==before_mode and stage.boss_encounter_seen() and not stage.boss_intro_active(),"Resume mid-reveal checkpoint gives normal living boss, no replay")
	stage._physics_process(1./60.)
	check(not stage.boss_intro_active(),"Repeated legitimate entry cannot restart cinematic")
	stage.hp=0
	demo._finish_death()
	check(demo.death_choice_active and stage.paused and not stage.boss_intro_active(),"Player death leads to ordinary Game Over after reveal")
	var revive:=button_for(demo.dialog,"Revive")
	check(revive!=null,"Actual temporary Revive option exists")
	if revive!=null:revive.pressed.emit()
	check(stage.hp==100 and not stage.paused and stage.boss_encounter_seen() and not stage.boss_intro_active() and basilisk.hp==before_boss_hp,"Actual revive resumes living boss with no intro replay or frozen camera")
	# Compare the live shared AI at the same unobstructed central-ossuary
	# position, then perform one real in-range unguarded boss attack.
	var original_enemies:Array=stage.enemies.duplicate()
	stage.settings.enemy_speed=1.;stage.settings.enemy_attack=1.;stage.settings.enemy_recovery=1.
	stage.settings.godmode=false
	var origin:=Vector2(890,-1070)
	stage.player=origin+Vector2(224,0)
	var distances:Array[float]=[]
	for foe in [ordinary,basilisk]:
		stage.enemies.assign([foe])
		foe.pos=origin;foe.mode="idle";foe.cooldown=8.;foe.timer=0.;foe.velocity=Vector2.ZERO;foe.hit_stun=0.;foe.ally_target=null
		stage.alerted_until[foe]=stage.clock+10.
		for tick in 18:stage._devil(foe,1./60.)
		distances.append(foe.pos.distance_to(origin))
	check(distances[0]>0. and distances[1]>distances[0]*1.3,"Actual boss ordinary-mode approach is faster than the unscaled species")
	stage.enemies.assign([basilisk])
	basilisk.pos=origin;basilisk.mode="idle";basilisk.cooldown=0.;basilisk.timer=0.;basilisk.velocity=Vector2.ZERO;basilisk.hit_stun=0.;basilisk.ally_target=null
	stage.player=origin+Vector2(174,0)
	stage.hp=100;stage.invulnerable=0.;stage.guard=false;stage.impulse=Vector2.ZERO
	stage._devil(basilisk,1./60.)
	check(basilisk.mode=="wind" and is_equal_approx(basilisk.timer,float(p.wind)),"Real enlarged boss AI commits its shorter readable windup")
	for tick in 60:
		if basilisk.mode=="wind":stage._devil(basilisk,1./60.)
	var hit_hp:int=stage.hp
	check(basilisk.mode=="recover" and hit_hp<100 and is_equal_approx(basilisk.timer,float(p.recover)),"Actual boss contact uses the shared damage rule once and shorter recovery")
	stage._devil(basilisk,1./60.)
	check(stage.hp==hit_hp,"Boss recovery cannot repeat contact damage")
	stage.enemies.assign(original_enemies)
	stage.hp=100;stage.impulse=Vector2.ZERO;stage.invulnerable=0.;stage.injury=0.
	# Verify scaled atlas anchor in idle and attack frames; direct contact
	# transform is the one the sword collision code also reads.
	stage.player=BossOne.BOSS_POSITION+Vector2(174,24)
	stage.settings.global_light=.0
	stage.inventory.body.right_arm="torch"
	stage.inventory.set_condition("torch",1.,false)
	stage.settings.distance=50.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	stage.direction=Vector2.LEFT
	basilisk.pos=BossOne.BOSS_POSITION;basilisk.mode="idle";basilisk.strike=Vector2.RIGHT
	stage.painting.mask_only=true
	stage.painting._draw_creature(basilisk)
	stage.painting.mask_only=false
	var data:Array=stage.painting.enemy_poses[basilisk]
	var transform:Transform2D=data[2].affine_inverse()
	var sheet:Dictionary=stage.painting._creature_sheet("basilisk")
	var pose:Dictionary=stage.painting.enemy_shadow_pose(basilisk)
	var anchor:Vector2=sheet.atlas.get_meta("anchors")[pose.frame*8+pose.heading]
	check(transform.get_scale().is_equal_approx(Vector2(6.,6.)) and (transform*(anchor+Vector2(data[4]))).distance_to(basilisk.pos)<2.,"Scaled native pose has the exact physical ground anchor and hit mask")
	stage._process(0.)
	var receiver_slot:int=stage.enemies.find(basilisk)
	var cell:Rect2i=sheet.atlas.get_meta("cells")[pose.frame*8+pose.heading]
	check((int(stage.light.get_shader_parameter("normal_sheets"))&(1<<receiver_slot))!=0 and stage.light.get_shader_parameter("boss_receiver_origin")==basilisk.pos.snapped(Vector2(2,2))-anchor*6. and stage.light.get_shader_parameter("boss_receiver_rect")==Vector4(cell.position.x,cell.position.y,cell.size.x,cell.size.y),"Scaled actor receives its original native normals and the correct pose-specific physical depth")
	stage.boss_bar._process(1.)
	await run_shot(stage,"boss1-idle")
	basilisk.mode="wind";basilisk.timer=float(p.wind)*.4
	await run_shot(stage,"boss1-flare")
	basilisk.mode="recover";basilisk.timer=float(p.recover)
	await run_shot(stage,"boss1-bite")
	# All fixture and camp slots can be filled without clipping the arena.
	for fixture:Dictionary in stage.plan.fixtures:stage.floor_state.lit_fixtures[fixture.id]=true
	stage.floor_state.fire=true;stage._sync_fixtures()
	check(stage.light.get_shader_parameter("fixture_count")==8 and stage.light.get_shader_parameter("campfire_fixture")==7,"All seven authored fixtures and camp are bound without dropping a light")
	check(int(stage.light.get_shader_parameter("boss_brazier_mask"))==0b01110000 and stage.light.get_shader_parameter("fixtures")[3].z==stage.FIXTURE_RADII.brazier,"Only the three arena braziers remain boosted when every normal fixture and camp is lit")
	stage.floor_state.fire=false
	stage.floor_state.lit_fixtures.erase("boss1_torch_west")
	stage._sync_fixtures()
	stage.player=stage.plan.entry
	var old_count:int=stage.plan.props.size()
	check(stage.spawn_destructibles().begins_with("Spawned 5") and stage.plan.props.size()==old_count+5 and stage.floor_state.spawned_props.size()==5,"actual Admin Spawn Destructibles adds five safe persisted props")
	var before_plan:Dictionary=stage.plan.duplicate(true)
	var dispersed:Dictionary=stage.plan.enemies[0]
	stage.actor_by_id[dispersed.id].hp=0.
	var source:Dictionary=stage.plan.enemies[-1]
	stage.actor_by_id[source.id].hp=0.
	var old_colliders:int=stage.prop_collision.size()
	check(stage.break_prop(stage.prop_for_id("boss1_crate")) and stage.prop_collision.size()==old_colliders-1 and not stage.prop_active(stage.prop_for_id("boss1_crate")),"shared destructible break removes actual collider")
	check(demo.open_cache(stage.plan.containers[0]) and stage.floor_state.opened.has("cache_boss1_west"),"shared chest looting grants actual rewards and opens chest")
	stage.light_fixture(stage.plan.fixtures[0])
	check(stage.floor_state.lit_fixtures.has("boss1_torch_west"),"shared torch fixture lights")
	var player_gold:int=demo.inventory.gold
	stage.player=plan.entry
	check(demo.checkpoint(),"Boss-1 checkpoint succeeds")
	demo._interact()
	await process_frame
	check(demo.run.depth==Layout.PROCEDURAL_FLOOR_COUNT-1 and not demo.run.finished,"normal ascent leads to floor nine")
	demo.stage.set_physics_process(false)
	demo.stage.player=demo.stage.plan.exit
	demo._interact()
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	check(demo.run.depth==Layout.BOSS_FLOOR and stage.plan==before_plan and demo.inventory.gold==player_gold,"normal descent returns to identical authored geometry and inventory")
	check(not stage.actor_by_id.has(source.id) and stage.floor_state.broken.has("boss1_crate") and stage.floor_state.opened.has("cache_boss1_west") and stage.floor_state.lit_fixtures.has("boss1_torch_west") and stage.floor_state.corpses.has("corpse_"+source.id) and not stage.floor_state.corpses.has("corpse_"+dispersed.id) and stage.floor_state.spawned_props.size()==5,"kills, loot record, broken/spawned props, opened chest and lit torches persist")
	stage.player=stage.plan.exit
	demo._interact()
	check(not demo.run.finished and not stage.exit_unlocked(),"Other enemy deaths do not unlock the boss gate")
	basilisk=stage.boss_actor()
	basilisk.hp=0.
	stage._finish_enemy_death(basilisk,Vector2.RIGHT)
	check(stage.exit_unlocked() and basilisk.mode=="dead" and basilisk.timer>0. and stage.enemies.any(func(e):return e.hp>0.),"Boss death opens the gate even with other enemies alive; authored fall animation remains")
	var corpse:Dictionary=stage.floor_state.corpses["corpse_"+BossOne.BOSS_ID]
	check(corpse.loot.gold==80 and corpse.loot.diamond==2 and corpse.loot.ruby==2 and corpse.loot.emerald==1 and corpse.loot.reinforced_helm==1 and corpse.loot_v2,"Boss has a high-value deterministic replacement corpse loot")
	var src:Dictionary=stage.enemy_source_by_id[BossOne.BOSS_ID]
	check(CorpseLoot.record(src,corpse.position,Vector2.UP,-999,9).loot==corpse.loot,"Reward contents independent of run seed and direction")
	var normal_src:=src.duplicate();normal_src.boss_one=false
	check(CorpseLoot.record(normal_src,corpse.position,Vector2.UP,-999,9).loot!=corpse.loot,"Ordinary Basilisk corpse never receives the boss reward")
	stage.player=corpse.position+Vector2(150,80)
	stage.settings.distance=50.;stage.zoom_distance=-1.
	basilisk.timer=.035
	stage._bind_actor_shadows()
	var dead_pose:Dictionary=stage.painting.enemy_shadow_pose(basilisk)
	check(dead_pose.frame>=42 and int(stage.light.get_shader_parameter("actor_shadow_large_mask"))&(1<<stage.enemies.find(basilisk))!=0,"Visible final Fall retains the native scaled physical shadow pose")
	await run_shot(stage,"boss1-fall")
	stage.player=corpse.position+Vector2(0,24)
	var gold_before:int=demo.inventory.gold
	check(demo.open_cache(corpse) and demo.inventory.gold==gold_before+80,"Existing loot transaction grants the boss currency and gems")
	check(not demo.open_cache(corpse) and demo.inventory.gold==gold_before+80,"Claimed reward cannot be duplicated")
	stage.player=stage.plan.exit
	await run_shot(stage,"boss1-open-gate")
	demo._interact()
	check(not demo.run.finished and demo.run.max_depth==11 and demo.run.depth==Layout.BOSS_TWO_FLOOR,"Defeated Boss-1 gate descends to the new authored stage")
	demo._enter_floor(Layout.BOSS_FLOOR,"exit")
	var slot:int=demo.run.slot
	demo._resume_slot(slot)
	await process_frame
	check(not demo.run.finished and demo.stage.plan.custom_floor=="Boss-1" and demo.stage.floor_state.broken.has("boss1_crate") and not demo.stage.actor_by_id.has(source.id),"Boss-1 chamber and changes survive save/reload")
	check(demo.stage.exit_unlocked() and not demo.stage.actor_by_id.has(BossOne.BOSS_ID) and demo.stage.boss_encounter_seen() and not demo.stage.boss_intro_active() and demo.stage.floor_state.opened.has(corpse.id) and demo.inventory.gold==gold_before+80,"Defeated and claimed boss remains dead, unlocked and non-repeating after save")
	# Save the actual legacy shape: slain actor, already-claimed ordinary
	# corpse loot and no introduction bit. Upgrading must not issue a reward.
	var legacy:Dictionary=demo.run.duplicate(true)
	legacy.floors[9].erase("boss_intro_seen")
	legacy.floors[9].corpses[corpse.id].loot={"raw_meat":1}
	legacy.floors[9].corpses[corpse.id].erase("loot_v2")
	legacy.floors[9].corpses[corpse.id].condition={}
	legacy.floors[9].opened[corpse.id]=true
	check(demo.store.save_run(legacy)==OK,"Saved legacy already-claimed boss corpse")
	demo._resume_slot(slot)
	await process_frame
	var old_corpse:Dictionary=demo.stage.floor_state.corpses[corpse.id]
	check(demo.stage.exit_unlocked() and not demo.stage.boss_intro_active() and old_corpse.loot=={"raw_meat":1} and demo.stage.floor_state.opened.has(corpse.id) and not demo.open_cache(old_corpse) and demo.inventory.gold==gold_before+80,"Legacy slain/claimed boss keeps original reward and never pays again")
	print("Boss-1: %d checks, %d failures"%[checks,failures])
	quit(failures)
