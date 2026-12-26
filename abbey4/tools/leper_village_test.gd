extends SceneTree

const Pop=preload("res://settlement_population.gd")
const World=preload("res://world_view.gd")
const Village=preload("res://village_view.gd")
const Tuning=preload("res://tuning.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
var contacts:=0
var graphical:=false

func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func _initialize()->void:run.call_deferred()
func contacted()->void:contacts+=1

func frame()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw

func capture(label:String)->void:
	if not graphical:return
	var path:=OS.get_temp_dir().path_join("village-d-"+label+".png")
	root.get_texture().get_image().save_png(path)
	print("Actual Village D capture: ",path)

func population_valid(pop:Pop,initial:=true)->bool:
	if pop.actors.size()!=20:return false
	var variants:Dictionary={}
	var distinct:Dictionary={}
	for a:Dictionary in pop.actors:
		if a.role!="leper" or a.body!="leper" or a.pose.is_empty() or a.has("offer_id"):return false
		if initial and a.approach_state!=Pop.APPROACHING:return false
		variants[a.look.variant]=true
		distinct[Vector2i(a.look.variant,a.look.missing_side if int(a.look.variant)<6 else 0)]=true
	return variants.size()==9 and distinct.size()==15

func geometry(pop:Pop,player:Vector2)->bool:
	for i in pop.actors.size():
		var a:Dictionary=pop.actors[i]
		if pop._blocked(a.position) or pop._resident_player_gap(a,a.position,player)<pop.player_contact_radius+pop._player_resident_radius(a)-.003:return false
		for j in range(i+1,pop.actors.size()):
			var b:Dictionary=pop.actors[j]
			if pop._gap(a.position,b.position)<pop._radius(a)+pop._radius(b)-.003:return false
	return true

func actor_fixture(at:Vector2,variant:=4)->Dictionary:
	return {"role":"leper","body":"leper","look":{"skin":0,"variant":variant,"missing_side":-1},"position":at,"home":at,"target":at,"heading":0,"wait":1.,"phase":0.,"walking":false,"at_ease":false,"speed":60. if variant<6 else 14.,"cache":{},"pose":{}}

func route_audit()->void:
	var pop:=Pop.new()
	pop.rng.seed=12356
	pop.area=Rect2(0,0,420,340)
	# A tall wall blocks the direct path; only the gap below it allows
	# navigation. The approach is persistent rather than random wander.
	pop.obstacles.assign([Rect2(175,0,70,260)])
	var actor:=actor_fixture(Vector2(90,80))
	pop.actors.assign([actor]);pop.leper_contacted.connect(contacted)
	var player:=Vector2(350,85)
	contacts=0;pop.begin_approach(actor,player)
	var valid:=true;var went_around:=false;var moving:=false
	for n in 1800:
		var before:Vector2=actor.position
		pop._update_actor(actor,1./60.,player)
		valid=valid and geometry(pop,player) and before.distance_to(actor.position)<=Pop.APPROACH_SPEED_LIMIT/60.+.001
		went_around=went_around or actor.position.y>=260.
		moving=moving or actor.position.distance_to(Vector2(90,80))>3.
		if actor.approach_state==Pop.APPROACH_CONTACTED:break
	check(valid and moving and went_around and actor.approach_state==Pop.APPROACH_CONTACTED and contacts>0,"Actual slow persistent approach routes around solid wall, stops at a physical player contact, never clips")
	# A later event can trigger the same action again; no global or
	# disease flag is required for activation and non-lepers are rejected.
	actor.position=Vector2(290,200);actor.home=actor.position
	player=Vector2(360,200);contacts=0
	check(pop.begin_approach(actor,player) and actor.approach_state==Pop.APPROACHING and not pop.begin_approach({"role":"man"},player),"Approach can be explicitly retriggered only on a leper")
	for n in 240:
		pop._update_actor(actor,1./60.,player)
		if actor.approach_state==Pop.APPROACH_CONTACTED:break
	check(actor.approach_state==Pop.APPROACH_CONTACTED and contacts>0,"Retrigger reaches the new player position and completes again")
	# The knight may stand in placeholder scenery, yet lepers cannot
	# transmit remotely through it.
	pop.obstacles.assign([Rect2(170,65,125,155)]);pop.approach_grid=null
	actor.position=Vector2(145,140);actor.home=actor.position
	player=Vector2(235,140);contacts=0;pop.begin_approach(actor,player)
	valid=true
	for n in 900:
		pop._update_actor(actor,1./60.,player)
		valid=valid and not pop._blocked(actor.position)
	check(contacts==0 and valid and actor.approach_state==Pop.APPROACHING,"Unreachable player inside a solid house does not acquire remote contact or permanently cancel Approach")

func stress(pop:Pop,player:Vector2,seconds:float,starting_positions:Array[Vector2]=[])->Dictionary:
	var initial:Array[Vector2]=starting_positions.duplicate()
	if initial.is_empty():
		for actor:Dictionary in pop.actors:initial.append(actor.position)
	var valid:=true
	var max_speed:=0.
	var peak_builds:=0
	var start_time:=Time.get_ticks_usec()
	for i in int(seconds*30.):
		var before:Array[Vector2]=[]
		for actor:Dictionary in pop.actors:before.append(actor.position)
		var pursuing:Array[Dictionary]=pop.actors.filter(func(a):return a.get("approach_state","")==Pop.APPROACHING)
		pop.advance(1./30.,player)
		var okay:=geometry(pop,player)
		if valid and not okay:
			print("First geometry violation at frame ",i,"; player ",player)
			for a:Dictionary in pop.actors:
				if pop._blocked(a.position) or pop._resident_player_gap(a,a.position,player)<pop.player_contact_radius+pop._player_resident_radius(a)-.003:print(" invalid actor ",a.look.variant," at ",a.position," action ",a.approach_state," gap ",pop._resident_player_gap(a,a.position,player))
			for j in pop.actors.size():
				for k in range(j+1,pop.actors.size()):
					if pop._gap(pop.actors[j].position,pop.actors[k].position)<pop._radius(pop.actors[j])+pop._radius(pop.actors[k])-.003:print(" invalid pair ",j," ",k)
		valid=valid and okay
		peak_builds=maxi(peak_builds,pop.last_build_count)
		for actor:Dictionary in pursuing:
			var index:=pop.actors.find(actor)
			max_speed=maxf(max_speed,actor.position.distance_to(before[index])*30.)
		if pop.actors.all(func(a):return a.get("approach_state","")==Pop.APPROACH_CONTACTED):break
	var moved:=0
	var completed:=0
	for i in pop.actors.size():
		if pop.actors[i].position.distance_to(initial[i])>15.:moved+=1
		if pop.actors[i].approach_state==Pop.APPROACH_CONTACTED:completed+=1
	if completed<20:
		for actor:Dictionary in pop.actors:
			if actor.approach_state!=Pop.APPROACH_CONTACTED:print("Pending variant ",actor.look.variant," at ",actor.position," path ",actor.approach_path," walking ",actor.walking," player gap ",pop._resident_player_gap(actor,actor.position,player))
	print("Approach crowd: ",completed," / 20 contacted; ",moved," moved; speed peak ",max_speed,"; budget peak ",peak_builds,"; ",(Time.get_ticks_usec()-start_time)/1000.,"ms")
	return {"valid":valid,"moved":moved,"completed":completed,"max_speed":max_speed,"peak_builds":peak_builds}

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	check(World.village_label(Village.LEPER_TEST_ID)=="Village D" and World.village_site("east").destination=="village:east" and ["Village D","village:east"] in Tuning.TELEPORTS,"Stable real eastern POI is Village D and Navigation includes its ID")
	route_audit()
	change_scene_to_file("res://game_flow.tscn")
	await frame()
	var flow=current_scene
	flow.open_destination("expedition")
	await frame()
	var demo=flow.active
	demo.store.directory="user://leper-village-test-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frame()
	demo.set_process(false)
	check(demo.stage.inhabitants.actors.size()==35 and demo.stage.inhabitants.actors.filter(func(a):return a.role=="leper").size()==1 and not demo.hire_offers.is_empty(),"Town contains 35 residents, rare leper and hiring offers")
	# Existing party membership is saved and displayed as usual, not
	# conflated with the test-only population of local residents.
	# Inspect the clean D population first, then bring an existing
	# companion on a subsequent Navigation visit.
	var offer:Dictionary=demo.hire_offers.filter(func(a):return a.role!="knight")[0].duplicate(true)
	var retained:Array=demo.run.followers.duplicate(true)
	demo._open_surface("world")
	await frame()
	var world=demo.stage
	world.set_process(false)
	var site:Dictionary=world.landmarks.filter(func(a):return a.get("id","")==Village.LEPER_TEST_ID)[0]
	world.player=world.region.valid_arrival(site.position+Vector2(4,4))
	var world_return:Vector2=world.player
	world._update_camera()
	# Exercise the real world-stage entry action, not a local fake view.
	world._enter_landmark(site)
	await frame()
	var village=demo.stage
	village.set_process(false)
	check(village is Village and village.is_leper_testing() and village.village_label=="Village D" and demo.run.village_id==Village.LEPER_TEST_ID and demo.run.village_world_return==world_return,"World entry opens correct Village D and retains real arrival")
	check(population_valid(village.inhabitants) and demo.hire_offers.is_empty() and demo.run.followers==retained and village.party==retained,"Only 20 local lepers, all fifteen appearance-side combinations, all initially Approaching; no hires, party untouched")
	village._populate_settlement(6427,true)
	var before_inventory:=Store.export_inventory(demo.inventory).duplicate(true)
	var original_player:Vector2=village.player
	await capture("entry")
	# Test active approach around actual village scenery, not just a
	# blank sprite stage. Capture at normal view mid-pursuit.
	var pop:Pop=village.inhabitants
	var initial:Array[Vector2]=[]
	for a:Dictionary in pop.actors:initial.append(a.position)
	var warm_valid:=true
	var warm_speed:=0.
	var warm_builds:=0
	for n in 300:
		var before:Array[Vector2]=[]
		var pursuing:Array[Dictionary]=pop.actors.filter(func(a):return a.get("approach_state","")==Pop.APPROACHING)
		for a:Dictionary in pop.actors:before.append(a.position)
		village._process(1./30.)
		warm_valid=warm_valid and geometry(pop,original_player)
		warm_builds=maxi(warm_builds,pop.last_build_count)
		for a:Dictionary in pursuing:
			warm_speed=maxf(warm_speed,a.position.distance_to(before[pop.actors.find(a)])*30.)
	await frame();capture("approach")
	# Count movement from real entry, including the ten seconds spent
	# capturing the approach. A leper that already touched the player during
	# the preview must not be falsely classed as stationary during stress.
	var result:=stress(pop,original_player,145.,initial)
	check(warm_valid and result.valid and result.moved==20 and maxf(warm_speed,result.max_speed)<=Pop.APPROACH_SPEED_LIMIT+.01 and maxi(warm_builds,result.peak_builds)<=Pop.FRAME_BUDGET,"Real Village D 20-member pursuit stays in bounds, out of scenery and crowd/player overlaps, slow and budgeted")
	check(result.completed==20,"All twenty approaching lepers eventually make actual contact without a crowd deadlock")
	var seeds_valid:=true
	for seed_value:int in [25,131,492,908]:
		var sample:=Pop.new()
		sample.populate(false,village.inhabitants.area,village._settlement_obstacles(),original_player,seed_value,[],true)
		var outcome:=stress(sample,original_player,145.)
		seeds_valid=seeds_valid and outcome.valid and outcome.completed==20 and outcome.moved==20
	check(seeds_valid,"Four additional deterministic Village D crowds converge fully without overlap or deadlock")
	await frame()
	check(village.diseased and demo.run.diseased and demo.store.load_slot(demo.run.slot).diseased and Store.export_inventory(demo.inventory)==before_inventory,"Real physical contact acquires and checkpoints disease, not damage or gear changes")
	village.queue_redraw();await frame();capture("contact")
	demo._show_tavern()
	await frame()
	check(demo.hire_offers.is_empty() and not demo.dialog.find_children("*","Button",true,false).any(func(b):return b.text=="Hire followers"),"Village D Tavern exposes no invented hireable people, other services remain available")
	demo.resume_stage();village.set_process(false)
	var saved_at:Vector2=village.player
	check(demo.checkpoint(),"Checkpoint D identity and local position")
	demo._resume_slot(demo.run.slot)
	await frame()
	village=demo.stage;village.set_process(false)
	check(village.is_leper_testing() and village.player==saved_at and population_valid(village.inhabitants) and demo.hire_offers.is_empty() and demo.run.followers==retained,"Save/re-entry restores D identity and new varied Approaching population without altering party")
	demo._travel("world")
	await frame()
	check(demo.stage is World and demo.stage.player==world_return,"Village D exit returns to precise saved overland arrival")
	var follower:=Roster.recruit(demo.run,offer)
	check(not follower.is_empty(),"Fixture can use ordinary saved follower ownership")
	retained=demo.run.followers.duplicate(true)
	# Explicit real navigation jump uses the same ID, never a previous
	# Village's stale return coordinates.
	demo.run.village_id="west"
	demo.teleport("village:east")
	await frame()
	village=demo.stage;village.set_process(false)
	check(village.is_leper_testing() and population_valid(village.inhabitants) and demo.run.village_world_return==site.position and village.party==retained and demo.run.followers==retained,"Navigation jumps to Village D with its own world-return point and preserves existing party")
	demo.run.village_id="west";demo._open_surface("village")
	await frame()
	check(not demo.stage.is_leper_testing() and demo.stage.inhabitants.actors.size()==20 and demo.stage.inhabitants.actors.filter(func(a):return a.role=="leper").size()==1 and demo.hire_offers.size()==5 and demo.run.followers==retained,"Ordinary Village C retains population mix, five hire offers and party")
	print("Village D leper approach audit: ",checks," checks, ",failures," failures")
	quit(failures)
