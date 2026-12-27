extends SceneTree
# Basilisk uses the exact native serpentine pose and contact machinery.
const Kind=preload("res://enemy_kind.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const ID="basilisk"
const Layout=preload("res://expedition/layout.gd")
const STEM="res://art/basilisk_turn"
var checks:=0
var failures:=0
var game
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	game._process(0.)
	game.painting.queue_redraw()
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Game Flow screenshot "+name)
func image_rgba(path:String)->Image:
	var result:Image=(load(path) as Texture2D).get_image()
	if result.is_compressed():result.decompress()
	result.convert(Image.FORMAT_RGBA8)
	return result
func button_for(node:Node,words:String)->Button:
	if node is Button and node.text==words:return node
	for child in node.get_children():
		var found:=button_for(child,words)
		if found!=null:return found
	return null

# Independent reconstruction from the authored bill centre (not the runtime
# shield-contact helper). Drive real mouse aiming and held physical guard.
func aimed_bill(d,axis:Vector2,wind:float)->Vector2:
	var frame:=clampi(floori(8.*(1.-d.timer/wind)),0,8) if d.mode=="wind" else 0
	var extension:float=[0.,0.,0.,0.,0.,0.,.14,.67,1.][frame]
	var flare:=pow(sin(PI*frame/8.),2.)
	var angle:float=-.39*extension+.12*flare
	var forward:float=10.+17.*extension-5.*flare+5.*cos(angle)-.35*sin(angle)
	var height:float=42.+3.*flare-22.*extension+.35*cos(angle)+5.*sin(angle)
	return d.pos+axis*2.*forward-Vector2(0,2.*height)

func guard_input(down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_RIGHT;e.pressed=down
	e.button_mask=MOUSE_BUTTON_MASK_RIGHT if down else 0
	e.position=Vector2(640,360)
	Input.parse_input_event(e)

func guard_fixture(d,spawn:Vector2,axis:Vector2,range0:float,item:String,swapped:bool)->void:
	game.player=spawn+axis*range0;d.pos=spawn;d.mode="idle";d.cooldown=0.;d.timer=0.;d.velocity=Vector2.ZERO;d.hit_stun=0.;d.ally_target=null
	game.hp=100;game.invulnerable=0.;game.impulse=Vector2.ZERO;game.velocity=Vector2.ZERO;game.broken=0.;game.shield_lock=0.;game.repair_wait=10.;game.guard_age=0.;game.freeze=0.
	game.bash_queued=false;game.bash_remaining=0.;game.bash_tap_left=0.;game.swing=0.;game.attack_queue=0.;game.attack_held=false
	game.inventory.body.left_arm="sword" if swapped else item;game.inventory.body.right_arm=item if swapped else "sword"
	game.inventory.set_condition(item,1.,false);game.barrier=game.guard_capacity(item);game.barrier_shown=game.barrier
	game.painting.sparks.clear();game.parry=0.;game.mouse_in_window=true;game.aimed=true;game.guard=false

func aim_at(world:Vector2)->void:
	var chest:Vector2=game.player_combat_foot()-Vector2(0,34.)
	game.pointer=(Vector2(world-chest)/game.view_size+Vector2.ONE*.5)*(game.VIEW*2.)

func guard_audit(d,spawn:Vector2,profile:Dictionary)->void:
	var saved:Array=game.enemies.duplicate()
	game.enemies.assign([d])
	game._set_distance(1.)
	var wind:=float(profile.wind)
	# The old final-tick body ray misses a lateral bill as its moving tip
	# passes the knight. Both hands and both lateral sides, actual held input.
	for h in [0,4]:
		var axis:=Vector2.from_angle(h*TAU/8.)
		for swapped in [false,true]:
			guard_fixture(d,spawn,axis,56.,"buckler",swapped)
			guard_input(true)
			var held:=Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			for tick in ceili((wind+.18)*60.):
				aim_at(aimed_bill(d,axis,wind))
				game._combat_step(1./60.)
				if d.mode in ["stagger","recover"]:break
			var blocked:bool=held and d.mode=="stagger" and game.hp==100 and is_equal_approx(game.barrier,66.) and is_equal_approx(game.inventory.condition_of("buckler"),.928) and not game.painting.sparks.is_empty()
			check(blocked,"Real held buckler intercepts lateral moving bill / heading %d / swapped %s"%[h,swapped])
			var before:float=game.barrier
			var wear:float=game.inventory.condition_of("buckler")
			for tick in 9:game._combat_step(1./60.)
			check(game.hp==100 and is_equal_approx(game.barrier,before) and is_equal_approx(game.inventory.condition_of("buckler"),wear),"Intercept commits one contact, no late duplicate")
			if h==0 and not swapped:
				var prior_light:float=game.settings.global_light
				game.settings.global_light=.65
				await capture("kg-basilisk-guard-impact.png")
				game.settings.global_light=prior_light
			guard_input(false)
	# Stable planted front shield protects each material/hand across all headings.
	for item:String in ["buckler","wooden_shield","shield"]:
		var valid:=true
		for h in 8:
			var axis:=Vector2.from_angle(h*TAU/8.)
			guard_fixture(d,spawn,axis,87.,item,bool(h%2))
			guard_input(true)
			var cap:float=game.guard_capacity(item)
			for tick in ceili((wind+.18)*60.):
				aim_at(d.pos-Vector2(0,34.))
				game._combat_step(1./60.)
				if d.mode in ["stagger","recover"]:break
			valid=valid and d.mode=="stagger" and game.hp==100 and is_equal_approx(game.barrier,cap-34.)
			guard_input(false)
		check(valid,"Full committed windup blocks across all headings / "+item)
	# An opposite (rear) guard, an exhausted barrier, and permanent shield
	# break must not gain protection from the early collision path.
	for invalid in ["rear","depleted","broken"]:
		var axis:=Vector2.RIGHT
		guard_fixture(d,spawn,axis,70.,"shield",false)
		if invalid=="depleted":game.barrier=0.;game.shield_lock=5.
		if invalid=="broken":game.inventory.set_condition("shield",0.,false)
		guard_input(true)
		var before:float=game.barrier
		for tick in ceili((wind+.18)*60.):
			aim_at(game.player_combat_foot()-Vector2(0,34.)+axis*90. if invalid=="rear" else d.pos-Vector2(0,34.))
			game._combat_step(1./60.)
			if d.mode in ["stagger","recover"]:break
		check(game.hp<100 and is_equal_approx(game.barrier,before) and d.mode=="recover","No extra protection for "+invalid)
		guard_input(false)
	# A late physical press still receives the normal 8-point perfect parry,
	# not a separate free block. A partition prevents even a projected hit.
	guard_fixture(d,spawn,Vector2.RIGHT,56.,"buckler",false)
	for tick in ceili((wind+.18)*60.):
		if d.mode=="wind" and d.timer<.25 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):guard_input(true)
		aim_at(aimed_bill(d,Vector2.RIGHT,wind))
		game._combat_step(1./60.)
		if d.mode in ["stagger","recover"]:break
	check(game.hp==100 and is_equal_approx(game.barrier,92.) and is_equal_approx(game.inventory.condition_of("buckler"),.9784) and game.parry>.8,"Timed native interception uses ordinary perfect parry costs and flash")
	guard_input(false)
	guard_fixture(d,spawn,Vector2.RIGHT,87.,"shield",false)
	d.mode="wind";d.timer=.12;d.strike=Vector2.RIGHT
	game.walls.append(Rect2(spawn+Vector2(40.,-18.),Vector2(5.,36.)))
	guard_input(true)
	for tick in 9:
		aim_at(d.pos-Vector2(0,34.));game._combat_step(1./60.)
	check(game.hp==100 and is_equal_approx(game.barrier,100.) and game.painting.sparks.is_empty() and d.mode=="recover","Committed bill behind partition cannot block, spark or damage")
	guard_input(false);game.walls.pop_back()
	game.enemies.assign(saved)
	game.mouse_in_window=false;game.guard=false;game.inventory.body.left_arm="";game.inventory.body.right_arm=""

func run()->void:
	var plan:=Layout.generate(42,Layout.BOSS_FLOOR,true,false,true,true,true)
	check(plan.enemies.filter(func(e):return e.sprite==ID).size()==1,"Exactly one authored Basilisk in Boss-1")
	var other_floors_clear:=true
	for depth in Layout.PROCEDURAL_FLOOR_COUNT:
		var ordinary:=Layout.generate(42,depth,true,false,true,true,true)
		other_floors_clear=other_floors_clear and not ordinary.enemies.any(func(e):return e.sprite==ID)
	check(other_floors_clear,"Not added to ordinary dungeon rolls")
	check(Kind.known(ID) and ID in Kind.spawn_ids() and ID in Rig.ids() and Kind.family(ID)==ID,"Independent registered creature ID and native palette")
	var ink:=image_rgba(STEM+".png")
	var mat:=image_rgba(STEM+"_spec.png")
	var palette:=image_rgba(STEM+"_palette.png")
	var atlas:Resource=load(STEM+".tres")
	var cells:Array=atlas.get_meta("cells")
	var anchors:PackedVector2Array=atlas.get_meta("anchors")
	var spans:Dictionary=atlas.get_meta("clips")
	check(atlas.get_meta("directions")==8 and cells.size()==400 and anchors.size()==400 and spans=={"Idle":Vector2i(0,8),"Walk":Vector2i(8,12),"Strike":Vector2i(20,16),"Recoil":Vector2i(36,6),"Fall":Vector2i(42,8)},"Complete eight-heading authored phases")
	check(ink.get_size()==mat.get_size() and ink.get_size()==palette.get_size(),"Registered native pigment/material/palette dimensions")
	var ai:=ink.get_data();var am:=mat.get_data();var ap:=palette.get_data()
	var match_alpha:=true
	for i in range(3,ai.size(),4):
		if ai[i]!=am[i] or ai[i]!=ap[i]:match_alpha=false;break
	check(match_alpha,"All three native pages use identical coverage")
	var padded:=true
	for i in cells.size():
		var crop:=ink.get_region(cells[i]).get_used_rect()
		if crop.position!=Vector2i(2,2) or crop.end!=cells[i].size-Vector2i(2,2) or not anchors[i].is_finite():padded=false;break
	check(padded,"All 400 cells preserve exact native padding and pivots")
	var expected:=BitMap.new();expected.create_from_image_alpha(ink,.13)
	var mask:BitMap=load(STEM+"_hit_mask.res")
	check(mask.convert_to_image().get_data()==expected.convert_to_image().get_data(),"Native contact mask equals real sprite alpha")
	var preview:Resource=load(STEM+"_preview.res")
	check(preview!=null and preview.get_meta("cells").size()==64,"All Idle spawner thumbnails exist")
	# Compare the folded and flared wings directly from approved registered frames.
	for h in 8:
		var idle:Image=ink.get_region(cells[h]);var wind:Image=ink.get_region(cells[(20+5)*8+h]);var bite:Image=ink.get_region(cells[(20+8)*8+h])
		check(wind.get_data()!=idle.get_data() and bite.get_data()!=wind.get_data(),"Separate folded, flared wings and bite / heading "+str(h))
	var rig:=Rig.new();rig.select_entity(ID)
	check(rig.motions().has("Strike") and rig.action()=="Strike" and absf(rig.action_time()-1.68)<.001,"Detached Studio timing uses the real bite")
	var area:=Area.new();area.configure_preview(rig,ID,{})
	root.add_child(area);await process_frame
	area.set_physics_process(false)
	var start:Vector2=area.player
	for tick in 12:area.advance_preview(1./60.,Vector2.RIGHT,false,false)
	check(area.pose_clip=="Walk" and area.player.x>start.x,"Basilisk actually playable in Sprite Studio Test")
	area.request_enemy_action(rig.action())
	for tick in 10:area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.pose_clip=="Strike","Test action uses the feather flare clip")
	area.queue_free();await process_frame
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	var flow=current_scene
	var play:=button_for(flow.tuning.main_page,"Play")
	check(play!=null,"Campaign Play reachable")
	flow.tuning.codex_store.directory="user://basilisk-test-"+str(Time.get_ticks_usec())
	play.pressed.emit();await process_frame;await process_frame
	if not is_instance_valid(flow.play_slots):quit(failures+1);return
	flow.play_slots.choices[0].pressed.emit()
	var play_deadline:=Time.get_ticks_msec()+60000
	while not is_instance_valid(flow.active) and Time.get_ticks_msec()<play_deadline:await process_frame
	var demo=flow.active
	if not is_instance_valid(demo):quit(failures+1);return
	demo.seed_text="42";demo._start_run()
	await process_frame
	demo.pause_stage();demo._open_settings(true)
	await process_frame
	var boss:=button_for(flow.tuning.tabs.get_child(flow.tuning.teleport_tab),"Boss-1")
	check(boss!=null and boss.is_visible_in_tree(),"Boss-1 reachable in actual Navigation menu")
	if boss==null:quit(failures+1);return
	boss.pressed.emit()
	await process_frame;await process_frame
	var deadline:=Time.get_ticks_msec()+40000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:await process_frame
	if demo.loading_floor or not demo._in_floor():check(false,"Boss-1 load completed");quit(failures);return
	game=demo.stage
	game.set_process(false);game.set_physics_process(false)
	var id:="foe_boss1_basilisk"
	check(game.actor_by_id.has(id) and game.enemies.filter(func(e):return e.creature==ID).size()==1,"Exactly one live Basilisk spawned by campaign")
	if not game.actor_by_id.has(id):quit(failures+1);return
	var boss_actor=game.actor_by_id[id]
	var spawn:Vector2=boss_actor.pos
	check(boss_actor.boss_one and boss_actor.radius>float(Kind.profile(ID).radius),"Authored Basilisk alone has larger physical body")
	# Preserve the ordinary species guard and authored attack regression.
	# Boss-only tuning is exercised separately in boss_one_test.
	var actors:Array=game.enemies.duplicate()
	var d=game.Devil.new()
	d.pos=spawn
	game._configure_enemy(d,ID)
	game.enemies.assign([d])
	check(game._actor_position_clear(spawn,d.radius),"Authored spawn radius clear of walls and Regent")
	game.player=spawn+Vector2(0,87.)
	game.phase=game.Phase.FIGHT
	game.settings.godmode=false;game.settings.global_light=0.;game.settings.brightness=1.
	game.settings.enemy_attack=1.;game.settings.enemy_recovery=1.;game.settings.enemy_speed=1.
	game.mouse_in_window=false
	var outfit:Dictionary=game.inventory.body.duplicate(true)
	var accessories:Array=game.inventory.accessories.duplicate()
	for slot in game.inventory.body:game.inventory.body[slot]=""
	game.inventory.accessories.clear()
	var profile:=Kind.profile(ID)
	var contact:Vector2=game.player+Vector2(0,-87.0)
	check(game._actor_position_clear(contact,d.radius) and game._clear_path(contact,game.player),"Clear frontal combat site")
	d.pos=contact;d.strike=d.pos.direction_to(game.player);d.mode="idle";d.cooldown=0.
	game.guard=false;game.hp=100;game.invulnerable=0.;game.impulse=Vector2.ZERO
	game._devil(d,1./60.)
	check(d.mode=="wind","Real AI starts native strike")
	var expected_damage:=roundi(float(profile.damage)*game.inventory.damage_multiplier())
	for tick in ceili((float(profile.wind)+.12)*60.):
		if d.mode!="wind":break
		game._devil(d,1./60.)
	check(d.mode=="recover" and game.hp==100-expected_damage,"Real strike contact resolves exact ordinary damage once")
	var hp_after:int=game.hp;game._devil(d,1./60.)
	check(game.hp==hp_after,"Recovery cannot repeat damage")
	await guard_audit(d,spawn,profile)
	d.hp=d.max_hp;d.mode="wind";d.timer=float(profile.wind)*.29
	game._bind_actor_shadows()
	var pose:Dictionary=game.painting.enemy_shadow_pose(d)
	var model:Dictionary=game.SHADOW_VOXELS.get_meta("models").get(ID,{})
	var slots:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
	check(not model.is_empty() and model.bounds.size()==50 and slots[game.enemies.find(d)]==int(model.first)+int(pose.frame)+1,"Exact flared native geometry shadow binding")
	if DisplayServer.get_name()!="headless":
		flow.tuning._select_style("Default")
		game.settings.global_light=.65;game.settings.brightness=1.
		game.settings.distance=16.;game.zoom_distance=-1.;game._set_distance(1.)
		game.player=spawn+Vector2(100,45);game.phase=game.Phase.FIGHT
		game.hp=100;game.injury=0.;game.invulnerable=0.;game.impulse=Vector2.ZERO
		game.inventory.body.assign(outfit);game.inventory.accessories.assign(accessories)
		game.inventory.body.right_arm="sword"
		if not "lantern" in game.inventory.accessories:game.inventory.accessories.append("lantern")
		game.inventory.set_condition("lantern",1.,false)
		game.mouse_in_window=false
		d.pos=spawn;d.strike=Vector2.RIGHT;d.mode="idle";d.tactic_facing=Vector2.RIGHT
		game.direction=Vector2.LEFT
		await capture("kg-basilisk-idle.png")
		d.mode="wind";d.timer=float(profile.wind)*.29
		await capture("kg-basilisk-flare.png")
		d.mode="recover";d.timer=float(profile.recover);d.strike=Vector2.RIGHT
		await capture("kg-basilisk-bite.png")
	# Checkpoint the exact ID and confirm it is not duplicated on re-entry.
	game.enemies.assign(actors)
	boss_actor.hp=0.
	game.player=game.plan.entry
	check(demo.checkpoint(),"Basilisk death checkpoint saved")
	demo._interact()
	await process_frame
	check(demo.run.depth==8,"Boss-1 ascent reaches ninth floor")
	demo.stage.set_physics_process(false);demo.stage.player=demo.stage.plan.exit
	demo._interact()
	await process_frame
	check(demo.run.depth==9 and not demo.stage.actor_by_id.has(id),"Defeated Basilisk remains dead upon return")
	print("Basilisk audit: ",checks," checks, ",failures," failures")
	quit(failures)
