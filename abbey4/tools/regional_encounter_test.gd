extends SceneTree
const PickerInput=preload("res://tools/encounter_picker_input.gd")
# Real World Map classification, weighted and chosen rosters, actual V
# input, modal cancellation/button selection, and persistable combat.
const Region=preload("res://world_region.gd")
const World=preload("res://world_view.gd")
const Pool=preload("res://expedition/wildlife_pool.gd")
const Layout=preload("res://expedition/wilderness_layout.gd")
const Kind=preload("res://enemy_kind.gd")
const Bindings=preload("res://input_bindings.gd")
var checks:=0
var failures:=0
var out:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func settle(n:=3)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func key(code:int)->void:
	var press:=InputEventKey.new()
	press.physical_keycode=code
	press.pressed=true
	press.shift_pressed=code==KEY_SHIFT
	root.push_input(press,true)
	var release:=press.duplicate()
	release.pressed=false
	release.shift_pressed=false
	root.push_input(release,true)
func click_button(demo,label:String)->bool:
	var hit:=PickerInput.click(root,demo,label)
	await PickerInput.wait_for_encounter(demo)
	await settle(5)
	return hit
func screenshot(label:String)->void:
	if DisplayServer.get_name()!="headless":
		await settle()
		root.get_texture().get_image().save_png(out.path_join(label+".png"))

func check_roster(roster:Dictionary,terrain:String)->bool:
	var seen:Dictionary={}
	var mode:String=roster.difficulty
	var snakes:int=roster.foes.filter(func(foe):return foe.sprite in Pool.SNAKES).size()
	var dragons:int=roster.foes.filter(func(foe):return foe.sprite in ["dragon","drake"]).size()
	var mixed:bool=terrain=="forest" and dragons==1 and snakes==2 and roster.foes.size()==3
	var valid_count:bool=(roster.foes.size()==1 or mixed) if mode=="strong" else roster.foes.size() in range(2,6) if mode=="medium" else roster.foes.size() in range(4,13)
	if not valid_count or dragons>1 or snakes>(2 if dragons==1 else 3):return false
	for foe:Dictionary in roster.foes:
		if seen.has(foe.id) or foe.sprite not in Pool.ALLOWED:return false
		seen[foe.id]=true
		var family:=Kind.family(foe.sprite)
		if terrain=="road" and family not in ["bandit","dog","wolf","giant_rat","bear"]:return false
		if terrain=="forest" and family in ["bandit","giant_rat"]:return false
		if terrain!="forest" and foe.sprite=="tranes":return false
		if terrain=="plains" and foe.sprite in ["king_cobra","winged_snake","two_legged_snake","dragon","drake"]:return false
		if foe.sprite=="bandit" and (foe.bandit_grade_cap!=0 or foe.hp_scale>.70):return false
	return roster.theme in Pool.regional_choices(terrain,true) and Pool.REGIONAL_MODES[roster.theme]==mode

func check_clear_group(plan:Dictionary)->bool:
	var foes:=Pool.primary_foes(plan)
	for i in foes.size():
		var f:Dictionary=foes[i]
		var radius:=Pool.radius(f.sprite)
		if not plan.bounds.grow(-radius).has_point(f.position) or f.position.distance_to(plan.entry)<180.:return false
		for j in range(i+1,foes.size()):
			if f.position.distance_to(foes[j].position)<radius+Pool.radius(foes[j].sprite)+7.:return false
		for tree:Dictionary in plan.trees:
			if Geometry2D.get_closest_point_to_segment(tree.position,plan.entry,f.position).distance_to(tree.position)<float(tree.radius)+Layout.CLEAR_CORRIDOR-.01:return false
		for rock:Vector3 in plan.rocks:
			var point:=Vector2(rock.x,rock.y)
			if Geometry2D.get_closest_point_to_segment(point,plan.entry,f.position).distance_to(point)<rock.z+Layout.CLEAR_CORRIDOR-.01:return false
	return true

func audit_serpent_groups()->void:
	var exact:=true
	var valid:=true
	var counts:Dictionary={}
	var capped:=0
	var samples:=0
	for terrain:String in ["road","plains","forest"]:
		for seed_value in range(-8000,8000):
			# Every random family uses the same weight stream. Explicit
			# families additionally exercise all four serpent species and
			# both dragons independent of their rare regional probability.
			var candidates:Array=[""] if terrain=="road" else (["","snakes"] if terrain=="plains" else ["","snakes","dragon","drake"])
			for chosen:String in candidates:
				var roster:=Pool.generate_regional(seed_value,terrain,chosen)
				var old:=Pool.generate_regional(seed_value,terrain,chosen,true,false)
				samples+=1
				valid=valid and check_roster(roster,terrain) and roster.theme==old.theme and roster.difficulty==old.difficulty
				var count:int=roster.foes.size()
				if roster.theme=="snakes":
					var limit:=mini(3,old.foes.size())
					exact=exact and roster.foes==old.foes.slice(0,limit) and count==limit and count in [2,3]
					if old.foes.size()==4:capped+=1
				elif terrain=="forest" and roster.theme in ["dragon","drake"]:
					exact=exact and old.foes.size()==1 and roster.foes[0]==old.foes[0] and count in [1,3]
					if count==3:valid=valid and roster.foes[1].sprite in Pool.SNAKES and roster.foes[2].sprite in Pool.SNAKES
				else:exact=exact and roster==old
				if not chosen.is_empty():
					var key:="%s_%s_%d"%[terrain,chosen,count]
					counts[key]=int(counts.get(key,0))+1
	print("Serpent v9 ",samples," paired family rosters; capped historical four-member packs ",capped," counts ",counts)
	check(valid and exact and capped>9000,"Fresh random and chosen rosters cap combined snake families without changing other groups, theme weights, retained identities or health")
	var varied:=true
	for terrain:String in ["plains","forest"]:
		var two:int=counts.get(terrain+"_snakes_2",0)
		var three:int=counts.get(terrain+"_snakes_3",0)
		varied=varied and two in range(4800,5901) and three in range(10100,11201)
	for dragon:String in ["dragon","drake"]:
		var solo:int=counts.get("forest_"+dragon+"_1",0)
		var mixed:int=counts.get("forest_"+dragon+"_3",0)
		varied=varied and solo in range(7600,8401) and mixed in range(7600,8401)
	check(varied,"Two/three-member packs and solo/mixed forest dragon groups retain their intended seeded frequencies")
	var clear:=true
	for seed_value in range(-48,48):
		for fixture:Array in [["plains","snakes"],["forest","snakes"],["forest","dragon"],["forest","drake"]]:
			var data:Dictionary={"seed":seed_value,"terrain":fixture[0],"approach":Vector2.from_angle(seed_value*TAU/8.),"regional_encounter_v5":true,"regional_theme":fixture[1],"regional_props_v6":true,"wide_arena_v7":true,"ambient_wildlife_v8":true,"serpent_groups_v9":true,"wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_hives_v1":true}
			var plan:=Layout.generate(data)
			var expected:=Pool.generate_regional(seed_value,fixture[0],fixture[1])
			clear=clear and check_clear_group(plan) and plan==Layout.generate(data) and Pool.primary_foes(plan).size()==expected.foes.size()
	check(clear,"384 new versioned arena plans retain full deterministic groups and physically clear approach paths")

func audit_pools()->void:
	var road:Dictionary={}
	var plains:Dictionary={}
	var forest:Dictionary={}
	var chosen_ok:=true
	var composition_ok:=true
	var forest_snakes:Dictionary={}
	for terrain:String in ["road","plains","forest"]:
		var counts:Dictionary=road if terrain=="road" else plains if terrain=="plains" else forest
		for seed_value in range(-20000,20000):
			var choice:=Pool.regional_theme(seed_value,terrain)
			counts[choice]=int(counts.get(choice,0))+1
			if seed_value%43==0:composition_ok=composition_ok and check_roster(Pool.generate_regional(seed_value,terrain),terrain)
		for theme:String in Pool.regional_choices(terrain):
			for seed_value in range(-22,80):
				var selected:=Pool.generate_regional(seed_value,terrain,theme)
				chosen_ok=chosen_ok and selected.theme==theme and check_roster(selected,terrain) and selected==Pool.generate_regional(seed_value,terrain,theme)
				if terrain=="forest" and theme=="snakes":
					for foe:Dictionary in selected.foes:forest_snakes[foe.sprite]=true
	print("Regional auto draw counts: road ",road," plains ",plains," forest ",forest)
	check(road.keys().size()==5 and (road.bandits+road.brigands_dogs)>33000 and road.rats in range(1760,2241) and road.bear<1200 and road.wolves<3200,"Road 40,000 seeds: overwhelming bandits and dogs, near 5% rats, rare wolves and bear")
	check(plains.bandits+plains.brigands_dogs<3600 and plains.snakes>7000 and plains.rats in range(3650,4351) and not plains.has("dragon") and not plains.has("drake"),"Plains 40,000 seeds: open-land wildlife, giant snakes, 10% rats and rare bandits")
	check(not forest.has("bandits") and not forest.has("brigands_dogs") and not forest.has("rats") and forest.snakes>plains.snakes and forest.dragon+forest.drake<2000,"Forest 40,000 seeds: no rats/bandits, more snakes and rare dragons")
	check(chosen_ok and composition_ok and forest_snakes.keys().size()==4,"Every selectable family reproduces stable IDs, count tier and HP; forest snakes include four registered species")
	# Existing v2 seed and explicit legacy rosters must not change.
	var old:=Layout.generate({"seed":42,"terrain":"road","approach":Vector2.RIGHT,"bandit_pool_v1":true})
	check(old.enemies.size()==1 and old.enemies[0].sprite=="bandit" and not old.has("encounter_theme"),"Historical singleton preserved")
	var v2:=Layout.generate({"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"wildlife_pool_v2":true,"difficulty":"swarm"})
	check(v2.encounter_theme in Pool.SWARMS.forest and v2.encounter_difficulty=="swarm","Historical v2 difficulty-first tables still generate")

func audit_map(region)->Dictionary:
	var points:Dictionary={}
	var center:=Vector2(Region.SIZE)*Region.PITCH*.5
	var exact:=true
	var shoulders:=0
	var cobble:=0
	var water:=0
	var samples:=0
	for y in range(1,Region.SIZE.y,5):
		for x in range(1,Region.SIZE.x,5):
			var cell:=Vector2i(x,y)
			if not region.walkable(cell):continue
			var at:=Vector2(cell)*Region.PITCH
			var speed:float=region.travel_multiplier(at)
			var terrain:String=region.encounter_terrain(at)
			var biome:Color=region.biome_field.get_pixelv(cell)
			var expected:="road" if speed>Region.ROUGH_SPEED else "forest" if biome.r+biome.g>.55 else "plains"
			exact=exact and terrain==expected and terrain==region.encounter_terrain(at)
			if region.navigation.get_pixelv(cell).g<.5 and region.navigation.get_pixelv(cell).b<.5 and x>50 and x<Region.SIZE.x-50 and y>50 and y<Region.SIZE.y-50 and (not points.has(terrain) or at.distance_squared_to(center)<Vector2(points[terrain]).distance_squared_to(center)):
				points[terrain]=at
			if terrain=="road" and region._road_speed(cell)==Region.ROUGH_SPEED:
				shoulders+=1
				if not points.has("shoulder") or at.distance_squared_to(center)<Vector2(points.shoulder).distance_squared_to(center):points["shoulder"]=at
			if terrain=="road" and speed>Region.PATH_SPEED:
				cobble+=1
			if maxf(region.navigation.get_pixelv(cell).g,region.navigation.get_pixelv(cell).b)>.5 and region.decks.get_pixelv(cell).r<.5:
				water+=1
				exact=exact and terrain!="road"
			samples+=1
	print("Native map classification samples ",samples," shoulder ",shoulders," cobble ",cobble," off-deck water ",water)
	check(exact and points.has("road") and points.has("plains") and points.has("forest") and shoulders>0 and cobble>0 and water>0,"Every sampled native playable region agrees with exact travel gain, including feather, cobble and off-deck water")
	return points

func actual_choices(demo,terrain:String,at:Vector2,choice:String,label:String,desired_count:=0)->void:
	var world=demo.stage
	world.player=at
	world.facing=Vector2.RIGHT
	world.zoom=2
	world._update_camera()
	# Find a known witness through the same actual encounter seed as
	# _start_wilderness; the subsequent V input/click remain real.
	if desired_count>0:
		for candidate_serial in range(int(demo.run.encounter_serial),int(demo.run.encounter_serial)+1000):
			var seed_value:=hash(Vector4i(demo.run.seed,candidate_serial,roundi(at.x),roundi(at.y)))
			if label=="Random encounter" and Pool.regional_theme(seed_value,terrain,"",true)!=choice:continue
			var fresh:=Pool.generate_regional(seed_value,terrain,choice,true,true,true)
			var old:=Pool.generate_regional(seed_value,terrain,choice,true,false)
			if fresh.foes.size()!=desired_count or (choice=="snakes" and old.foes.size()!=4):continue
			demo.run.encounter_serial=candidate_serial
			break
	var before_serial:int=demo.run.get("encounter_serial",0)
	var time:float=demo.run.minutes
	key(KEY_V)
	await settle()
	var expected:Array=["Random encounter"]
	for theme:String in Pool.regional_choices(terrain,true):
		expected.append("Giant snakes" if terrain=="plains" and theme=="snakes" else Pool.REGIONAL_LABELS[theme])
	expected.append("Back")
	var actual:Array=[]
	var visible:=true
	if is_instance_valid(demo.dialog):
		for node in demo.dialog.find_children("*","Button",true,false):
			actual.append(node.text)
			visible=visible and root.get_visible_rect().encloses(node.get_global_rect())
	check(demo.stage==world and demo.suspended and not demo.run.has("encounter") and actual==expected and visible and demo.run.encounter_serial==before_serial,terrain+" V directly offers only the local family buttons within viewport")
	await screenshot(terrain+"-encounter-menu")
	if terrain=="road":
		# Opening and cancelling does not spend the encounter seed or move
		# the player/clock, and can open again through real V.
		demo._process(.5)
		key(KEY_ESCAPE);await settle()
		check(demo.stage==world and not demo.suspended and not is_instance_valid(demo.dialog) and world.player==at and demo.run.encounter_serial==before_serial and is_equal_approx(float(demo.run.minutes),time), "Escape cancels V choices without starting, passing time or spending a seed")
		key(KEY_V);await settle()
	if not await click_button(demo,label):
		check(false,terrain+" direct selected button reachable")
		return
	check(demo._in_encounter() and demo.run.encounter.regional_encounter_v5 and demo.run.encounter.regional_props_v6 and demo.run.encounter.serpent_groups_v9 and demo.run.encounter.tranes_v11 and demo.run.encounter.regional_theme==choice and demo.run.encounter.difficulty==Pool.REGIONAL_MODES[choice] and demo.run.encounter.return_position==at and demo.run.encounter.return_zoom==2,terrain+" actual clicked choice enters requested persisted composition")
	if not demo._in_encounter():return
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false)
	var saved_plan:Dictionary=stage.plan.duplicate(true)
	var roster={"difficulty":stage.plan.encounter_difficulty,"theme":stage.plan.encounter_theme,"foes":Pool.primary_foes(stage.plan)}
	check(stage.floor_title()=={"road":"Roadside","plains":"Plains","forest":"Wilderness"}[terrain] and stage.hud.location_title().is_empty() and stage.enemies.size()==stage.plan.enemies.size() and check_roster(roster,terrain) and (desired_count==0 or roster.foes.size()==desired_count) and stage.enemies.all(func(e):return stage._clear_path(stage.plan.entry,e.pos,e.radius)),terrain+" matching regional identity, hidden combat title and full group with physical approach paths")
	if DisplayServer.get_name()!="headless" and desired_count>0:
		# For QA frame only, walk the viewpoint into the actual clear
		# middle rather than leave the group beyond the entry camera edge.
		var old_player:Vector2=stage.player
		var at_center:Vector2=stage.plan.bounds.get_center()-Vector2(70,0)
		if stage._actor_position_clear(at_center,11.):
			stage.player=at_center
			stage.mouse_in_window=false
			stage._process(0.);stage.painting.queue_redraw()
		await screenshot(terrain+"-"+choice+"-"+str(desired_count)+"-arena")
		stage.player=old_player
		stage._process(0.)
	else:await screenshot(terrain+"-"+choice+"-arena")
	if terrain=="forest":
		var first=stage.enemies[0]
		first.hp=0.;stage._finish_enemy_death(first,Vector2.RIGHT)
		check(demo.checkpoint(),"Regional explicit encounter checkpoint")
		demo._restore_location();await settle()
		stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		check(stage.plan.enemies==saved_plan.enemies and stage.enemies.size()==saved_plan.enemies.size()-1 and demo.run.encounter.regional_theme==choice,"Regional selected composition and kill ledger survive reopening")
	for foe in stage.enemies:foe.hp=0.;stage._finish_enemy_death(foe,Vector2.RIGHT)
	demo._leave_wilderness();await settle()
	check(demo.stage.player==at and demo.stage.zoom==2 and demo.stage.facing==Vector2.RIGHT and not demo.run.has("encounter"),terrain+" victory returns exact map position, heading and zoom")

func audit_legacy_reentry(demo,at:Vector2)->void:
	var seed_value:=0
	while Pool.generate_regional(seed_value,"forest","snakes",true,false).foes.size()!=4:seed_value+=1
	var data:Dictionary={"seed":seed_value,"terrain":"forest","approach":Vector2.RIGHT,"return_position":at,"return_zoom":2,"difficulty":"medium","regional_theme":"snakes","regional_encounter_v5":true,"regional_props_v6":true,"wide_arena_v7":true,"wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_hives_v1":true,"state":Layout.state()}
	var legacy_plan:=Layout.generate(data)
	var fresh_data:=data.duplicate(true);fresh_data.serpent_groups_v9=true
	var fresh_plan:=Layout.generate(fresh_data)
	check(Pool.primary_foes(legacy_plan).size()==4 and Pool.primary_foes(fresh_plan).size()==3,"Legacy v5 saved plan retains all four snakes; the same new seed has three")
	demo._enter_wilderness(data,"entry");await settle()
	var stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
	var first=stage.enemies[0];first.hp=0.;stage._finish_enemy_death(first,Vector2.RIGHT)
	var saved_plan:Dictionary=stage.plan.duplicate(true)
	var saved_corpses:Dictionary=stage.floor_state.corpses.duplicate(true)
	check(demo.checkpoint(),"Checkpoint a legacy four-serpent encounter after one kill")
	demo._restore_location();await settle()
	stage=demo.stage;stage.set_process(false);stage.set_physics_process(false)
	check(not demo.run.encounter.has("serpent_groups_v9") and stage.plan.enemies==saved_plan.enemies and stage.enemies.size()==3 and stage.floor_state.corpses==saved_corpses,"Existing saved encounter reproduces all surviving old identities and corpse loot")
	for foe in stage.enemies:foe.hp=0.;stage._finish_enemy_death(foe,Vector2.RIGHT)
	demo._leave_wilderness();await settle()

func run()->void:
	out=OS.get_temp_dir().path_join("knight-regional-encounters")
	DirAccess.make_dir_recursive_absolute(out)
	audit_pools()
	audit_serpent_groups()
	Bindings.reset()
	change_scene_to_file("res://game_flow.tscn");await settle()
	current_scene.open_destination("expedition");await settle()
	var demo=current_scene.active
	demo.store.directory="user://regional-test-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();demo.set_process(false);await settle()
	demo._open_surface("world");await settle()
	demo.run.minutes=720.
	var points:=audit_map(demo.stage.region)
	var floors:Dictionary=demo.run.floors.duplicate(true)
	var depth:int=demo.run.depth
	demo.stage.player=points.road
	var serial_before:int=demo.run.encounter_serial
	var remap_ok:=Bindings.set_slot("encounter",0,[KEY_SHIFT,0]).is_empty()
	key(KEY_SHIFT);await settle()
	var opened:bool=is_instance_valid(demo.dialog) and demo.suspended
	await click_button(demo,"Back")
	check(remap_ok and opened and demo.stage is World and not demo.suspended and not is_instance_valid(demo.dialog) and demo.run.encounter_serial==serial_before,"Remapped physical Shift opens choices; actual Back click cancels without spending seed")
	Bindings.reset()
	await actual_choices(demo,"road",points.shoulder,"rats","Rats")
	if demo.stage is World:
		await actual_choices(demo,"plains",points.plains,"snakes","Giant snakes",3)
	if demo.stage is World:
		await actual_choices(demo,"forest",points.forest,"snakes","Snakes",3)
	if demo.stage is World:
		await actual_choices(demo,"forest",points.forest,"tranes","Tranes",2)
	if demo.stage is World:
		await actual_choices(demo,"forest",points.forest,"dragon","Amphisbaena",3)
	if demo.stage is World:
		await actual_choices(demo,"forest",points.forest,"drake","Drake",1)
	if demo.stage is World:
		await actual_choices(demo,"forest",points.forest,"snakes","Random encounter",3)
	if demo.stage is World:
		await audit_legacy_reentry(demo,points.forest)
	check(demo.run.floors==floors and demo.run.depth==depth,"All selected battles preserve original dungeon ledger and depth")
	if demo.stage is World:
		demo.stage.player=points.road
		var serial:int=demo.run.encounter_serial
		var seed_value:int=hash(Vector4i(demo.run.seed,serial,roundi(demo.stage.player.x),roundi(demo.stage.player.y)))
		var expected:=Pool.regional_theme(seed_value,"road")
		demo._start_wilderness();await settle()
		check(demo._in_encounter() and demo.run.encounter.regional_theme==expected,"Original automatic start uses seeded regional weight selection directly")
	print("Regional encounter audit: ",checks," checks, ",failures," failures. Screenshots in ",out)
	quit(failures)
