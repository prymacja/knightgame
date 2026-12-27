extends SceneTree
const PickerInput=preload("res://tools/encounter_picker_input.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Pool=preload("res://expedition/wildlife_pool.gd")
const Kind=preload("res://enemy_kind.gd")
const World=preload("res://world_view.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",what)
func valid_roster(plan:Dictionary,mode:String)->bool:
	var foes:Array=Pool.primary_foes(plan)
	if (mode=="strong" and foes.size()!=1) or (mode=="medium" and not foes.size() in range(2,6)) or (mode=="swarm" and not foes.size() in range(4,13)):return false
	var ids:Dictionary={}
	for d:Dictionary in foes:
		if d.sprite not in Pool.ALLOWED or ids.has(d.id):return false
		ids[d.id]=true
		if d.sprite=="bandit" and (mode!="medium" or d.bandit_grade_cap!=0 or d.hp_scale>.70):return false
		if mode=="strong" and d.sprite not in ["bear","dragon","drake"]:return false
		if mode!="strong" and d.sprite in ["bear","dragon","drake"]:return false
		if mode=="swarm" and Kind.family(d.sprite) not in ["giant_rat","dog","giant_toad","bat_swarm"]:return false
	return true
func clear_formation(plan:Dictionary)->bool:
	var foes:Array=plan.enemies
	for i in foes.size():
		var f:Dictionary=foes[i]
		var r:=Pool.radius(f.sprite)
		if not plan.bounds.grow(-r).has_point(f.position) or f.position.distance_to(plan.entry)<180.:return false
		for j in range(i+1,foes.size()):
			if f.position.distance_to(foes[j].position)<r+Pool.radius(foes[j].sprite)+7.:return false
		for tree:Dictionary in plan.trees:
			if tree.position.distance_to(f.position)<float(tree.radius)+r+31.9 or Geometry2D.get_closest_point_to_segment(tree.position,plan.entry,f.position).distance_to(tree.position)<float(tree.radius)+Land.CLEAR_CORRIDOR-.01:return false
		for rock:Vector3 in plan.rocks:
			var p:=Vector2(rock.x,rock.y)
			if p.distance_to(f.position)<rock.z+r+31.9 or Geometry2D.get_closest_point_to_segment(p,plan.entry,f.position).distance_to(p)<rock.z+Land.CLEAR_CORRIDOR-.01:return false
	return true
func find_seed(terrain:String,mode:String,theme:String,count:=0)->int:
	for seed_value in range(1,10000):
		var roster:=Pool.generate(seed_value,terrain,mode)
		if roster.theme==theme and (count==0 or roster.foes.size()==count):return seed_value
	return -1
func press(code:int)->void:
	var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=true;root.push_input(e,true)
	e=e.duplicate();e.pressed=false;root.push_input(e,true)
func screenshot(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.player=stage.plan.bounds.get_center()
	stage.direction=Vector2.RIGHT;stage.mouse_in_window=false
	stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
	stage._process(0.);stage.painting.queue_redraw()
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual in-game capture "+name)
func run()->void:
	var deterministic:=true;var valid:=true;var clearance:=true;var scenery:=true
	var maximum:=0;var seen:Dictionary={};var themes:Dictionary={};var modes:Dictionary={};var samples:=0
	# Vary terrain and heading independently, including negative seeds.
	for seed_value in range(-40,80):
		for terrain in ["forest","road","plains"]:
			for h in 8:
				var mode:=Pool.difficulty(seed_value)
				var data:Dictionary={"seed":seed_value,"terrain":terrain,"approach":Vector2.from_angle(h*TAU/8.),"wildlife_pool_v2":true,"difficulty":mode}
				var plan:=Land.generate(data);samples+=1
				deterministic=deterministic and plan==Land.generate(data)
				valid=valid and valid_roster(plan,mode) and plan.encounter_difficulty==mode
				clearance=clearance and clear_formation(plan)
				scenery=scenery and plan.trees.size()==({"forest":19,"road":11,"plains":4}[terrain]) and plan.rocks.size()==5 and plan.props.size()==1 and plan.walls.is_empty()
				maximum=maxi(maximum,plan.enemies.size());themes[plan.encounter_theme]=true;modes[mode]=true
				for d:Dictionary in plan.enemies:seen[d.sprite]=true
	check(deterministic,"Seed, terrain, heading and saved difficulty reproduce every roster/position/obstacle")
	check(valid and modes.size()==3,"Only allowed wildlife or weak bandits in all three composition tiers")
	check(clearance,"All spawn footprints and approach paths clear of scenery and one another")
	check(scenery,"Original tree/stump, rock and supply counts survive pack placement")
	check(maximum==12 and themes.has("brigands_dogs") and themes.has("wolves") and themes.has("boars") and themes.has("snakes") and seen.has("bear") and seen.has("dragon") and seen.has("drake") and seen.has("king_cobra"),"All requested composition patterns reachable, up to 12 actors")
	print("Wildlife pool samples ",samples,"; max=",maximum," themes=",themes.keys()," species=",seen.keys())
	var legacy:Dictionary={"seed":42,"terrain":"road","approach":Vector2.RIGHT,"bandit_pool_v1":true}
	check(Land.generate(legacy).enemies.size()==1 and Land.generate(legacy).enemies[0].id=="foe_wilderness_42" and Land.generate(legacy).enemies[0].sprite=="bandit","Legacy active encounters retain the same shape, ID and species")
	change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
	current_scene.open_destination("expedition");await process_frame
	var demo=current_scene.active
	demo.store.directory="user://wildlife-pool-audit"
	demo.seed_text="42";demo._start_run();await process_frame
	demo._travel("world");await process_frame
	var world=demo.stage;var at:Vector2=world.player
	var floors:Dictionary=demo.run.floors.duplicate(true)
	demo.run.minutes=720.;press(KEY_V);await process_frame;await process_frame
	PickerInput.click(root,demo)
	await PickerInput.wait_for_encounter(demo)
	await process_frame;await process_frame
	check(demo._in_encounter() and demo.run.encounter.wildlife_pool_v2 and demo.run.encounter.difficulty in Pool.MODES,"Real World Map V input records the encounter version and random difficulty")
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false)
	check(valid_roster(stage.plan,demo.run.encounter.difficulty) and stage.enemies.size()==stage.plan.enemies.size(),"Actual entry instantiates the chosen complete roster")
	# Explicit reproduced themes exercise group and solo entry without
	# depending on which difficulty seed the real V input happened to select.
	for setup:Array in [["forest","medium","wolves",0],["road","medium","brigands_dogs",0],["plains","swarm","rats",12],["forest","strong","bear",1],["plains","strong","dragon",1]]:
		var seed_value:=find_seed(setup[0],setup[1],setup[2],setup[3]);check(seed_value>0,"Find reproducible "+setup[2]+" encounter")
		var encounter:Dictionary={"seed":seed_value,"terrain":setup[0],"approach":Vector2.RIGHT,"return_position":at,"return_zoom":1,"difficulty":setup[1],"wildlife_pool_v2":true,"bandit_pool_v1":true,"state":Land.state()}
		demo._enter_wilderness(encounter,"entry")
		stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
		await process_frame
		var valid_entry:bool=stage.enemies.size()==stage.plan.enemies.size() and stage.plan.encounter_theme==setup[2]
		for i in stage.enemies.size():
			var d=stage.enemies[i];var spec:Dictionary=stage.plan.enemies[i]
			valid_entry=valid_entry and stage.actor_by_id.get(spec.id)==d and stage._enemy_sprite(d)==spec.sprite and stage._actor_position_clear(d.pos,d.radius) and stage._clear_path(stage.plan.entry,d.pos,d.radius)
			# The roster's historical factor is unchanged, but base HP was
			# deliberately rebalanced to 35 for every ordinary bandit.
			# Test the exact applied factor rather than accepting any lower HP.
			var expected_hp:float=float(Kind.profile(spec.sprite).get("hp",7.))*float(spec.hp_scale)
			valid_entry=valid_entry and is_equal_approx(d.max_hp,expected_hp) and is_equal_approx(d.hp,expected_hp)
			if d.creature=="bandit":
				valid_entry=valid_entry and d.bandit_data.grade==0 and spec.bandit_grade_cap==0 and spec.hp_scale>=.55 and spec.hp_scale<=.70 and is_equal_approx(d.max_hp,35.*spec.hp_scale) and d.bandit_data.look.padding_layer=="" and d.bandit_data.look.mail_layer=="" and d.bandit_data.look.chest==""
		check(valid_entry,"Real "+setup[2]+" encounter has exact clear live actors and correct weak bandit equipment")
		await screenshot(stage,"wildlife-"+str(setup[2])+"-actual.png")
		# Snapshot after exactly one kill. This deliberately uses the actual
		# registered enemy death path (same as ordinary damage or poison).
		var first_id:String=stage.plan.enemies[0].id;var size_before:int=stage.enemies.size();var d=stage.enemies[0]
		d.hp=0.;stage._finish_enemy_death(d,Vector2.RIGHT)
		check(stage.is_calm()==(size_before==1) and stage.floor_state.corpses.has("corpse_"+first_id),"Calm only after last enemy; independent kill ledger "+setup[2])
		var saved_plan:Dictionary=stage.plan.duplicate(true)
		var saved_corpses:Dictionary=stage.floor_state.corpses.duplicate(true)
		check(demo.checkpoint(),"Checkpoint "+setup[2]+" partial encounter")
		demo._resume_slot(demo.run.slot)
		stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
		await process_frame
		check(demo.run.encounter.difficulty==setup[1] and stage.plan.enemies==saved_plan.enemies and stage.enemies.size()==size_before-1 and stage.floor_state.corpses==saved_corpses and not stage.actor_by_id.has(first_id),"Resume preserves exact identities, dead actor and loot "+setup[2])
		for other in stage.enemies:other.hp=0.;stage._finish_enemy_death(other,Vector2.RIGHT)
		check(stage.is_calm() and stage.exit_reachable() and stage.floor_state.corpses.size()==size_before,"All independently defeated enemies unlock retreat "+setup[2])
	check(demo.run.floors==floors,"Wilderness roster and saves never change dungeon floor ledgers")
	print("Wildlife pool audit: ",checks," checks, ",failures," failures");quit(failures)
