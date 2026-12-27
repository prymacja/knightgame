extends SceneTree
# Original independent interaction traversal and status update are retained
# here as a strict behavioral oracle, not as the production fast path.
const Layout=preload("res://expedition/layout.gd")
const ChestKeys=preload("res://expedition/chest_keys.gd")
var checks:=0
var failures:=0
var rng:=RandomNumberGenerator.new()
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func reference_nearby(demo,loot_only:=false) -> Array:
	var stage=demo.stage
	# A reachable gate takes precedence over nearby props, even in Alert.
	var exit_at: Vector2 = stage.plan.exit
	if not demo._in_encounter() and not loot_only and stage.player.distance_to(exit_at) < 62. and stage._clear_path(stage.player, exit_at):
		return [exit_at, "down" if stage.exit_unlocked() else "locked_exit", {}]
	var choices:Array=[] if loot_only or demo._in_encounter() else [[stage.plan.entry,"up",{}]]
	# Ignition is an ordinary interaction even on Alert floors. A lit
	# hearth offers only the separate C camp action, and only when Calm.
	if not loot_only and not demo._in_encounter() and not stage.floor_state.fire:
		choices.append([stage._fire_position(),"camp",{}])
	for cache: Dictionary in stage.plan.containers:
		if not stage.floor_state.opened.has(cache.id) and (not loot_only or not ChestKeys.locked(stage.floor_state,cache,stage.prop_for_id(cache.id))):
			choices.append([cache.position, "loot", cache])
	# Admin-spawned chests can be searched directly just like the originals.
	for prop:Dictionary in stage.plan.get("props",[]):
		if prop.kind in ["chest","explorer_remains"] and not prop.has("cache_id") and not stage.floor_state.opened.has(prop.id) and stage.prop_active(prop) and (not loot_only or not ChestKeys.locked(stage.floor_state,prop)):
			choices.append([prop.position,"loot",prop])
	for drop:Dictionary in stage.dropped_loot():
		# A broken original cache is already listed above; other smashed
		# props leave their own persistent pick-up record.
		if not drop.has("cache_id"):
			choices.append([drop.position,"loot",drop])
	for fixture: Dictionary in stage.plan.fixtures:
		if not loot_only and not demo._in_encounter() and not stage.floor_state.lit_fixtures.has(fixture.id) and stage.fixture_active(fixture):
			choices.append([fixture.position, "fixture", fixture])
	var nearest: Array = []
	var distance := 62.
	for choice: Array in choices:
		var gap: float = stage.player.distance_to(choice[0])
		var id:String=choice[2].get("id","")
		if gap < distance and stage.interaction_clear(choice[0],id):
			nearest = choice
			distance = gap
	if nearest.is_empty() and not loot_only and demo._in_encounter() and stage.exit_reachable():
		return [stage.player,"encounter_exit",{}]
	return nearest

func reference_status(demo) -> void:
	var stage=demo.stage
	var run:Dictionary=demo.run
	if not demo._in_floor():
		return
	if not demo._in_encounter():
		if stage.is_calm():
			stage.floor_state.anchor = true
		for index in stage.plan.rooms.size():
			if stage.player.distance_to(stage.plan.rooms[index]) < 88.:
				stage.floor_state.surveyed[index] = true
		if stage.player.distance_to(stage.plan.exit) < 115. and stage._clear_path(stage.player, stage.plan.exit):
			stage.floor_state.discovered_exit = true
	var awake_hours: float = (run.minutes - run.last_rest) / 60.
	# Hunger is recorded but deliberately has no gameplay consequence yet.
	stage.stamina_cap = 100. if stage.god_mode() else maxf(52., 100. - maxf(0., awake_hours - demo.STAMINA_RESTED_HOURS) * 2.)
	stage.stamina = minf(stage.stamina, stage.stamina_cap)

func positions(stage)->Array[Vector2]:
	var result:Array[Vector2]=[]
	var targets:Array=[stage.plan.entry,stage.plan.exit,stage._fire_position()]
	for record in stage.plan.get("props",[])+stage.plan.get("containers",[])+stage.plan.get("fixtures",[])+stage.dropped_loot():
		targets.append(record.position)
	for at:Vector2 in targets:
		for distance in [0.,20.,61.99,62.,62.01,90.]:
			result.append(at+Vector2.RIGHT*distance)
	for i in 180:
		var area:=Layout.bounds_for(stage.plan)
		result.append(area.position+area.size*Vector2(rng.randf(),rng.randf()))
	return result

func ledger(stage)->Dictionary:
	return {"anchor":stage.floor_state.anchor,"surveyed":stage.floor_state.surveyed.duplicate(true),"discovered_exit":stage.floor_state.discovered_exit,"cap":stage.stamina_cap,"stamina":stage.stamina}

func restore_ledger(stage,data:Dictionary)->void:
	stage.floor_state.anchor=data.anchor
	stage.floor_state.surveyed=data.surveyed.duplicate(true)
	stage.floor_state.discovered_exit=data.discovered_exit
	stage.stamina_cap=data.cap
	stage.stamina=data.stamina

func timed(demo,points:Array[Vector2],old:bool)->float:
	var stage=demo.stage
	var begun:=Time.get_ticks_usec()
	for rep in 2:
		for p in points:
			stage.player=p
			if old:
				reference_nearby(demo);reference_nearby(demo,true)
			else:
				demo._nearby();demo._nearby(true)
	return (Time.get_ticks_usec()-begun)/1000.

func status_timed(demo,old:bool)->float:
	var begun:=Time.get_ticks_usec()
	for i in 2000:
		if old:reference_status(demo)
		else:demo._update_floor_status()
	return (Time.get_ticks_usec()-begun)/1000.

func verify_stage(demo,label:String)->void:
	var stage=demo.stage
	stage.set_process(false);stage.set_physics_process(false)
	var initial:Dictionary=stage.floor_state.duplicate(true)
	var initial_stamina:float=stage.stamina
	var initial_cap:float=stage.stamina_cap
	var initial_player:Vector2=stage.player
	# Exercise live selection with floor loot, broken props, opened
	# caches, player drops and a corpse, without mutating production saves.
	var points:=positions(stage)
	var exact:=true
	var nonempty:=0
	var witnesses:=0
	for phase in 2:
		if phase==1:
			var used:=0
			for prop:Dictionary in stage.plan.get("props",[]):
				if not prop.get("breakable",false) or prop.get("loot",{}).is_empty():continue
				stage.floor_state.broken[prop.id]=true
				used+=1
				if used>=3:break
			if not stage.plan.containers.is_empty():
				stage.floor_state.opened[stage.plan.containers[0].id]=true
			var loc:Vector2=stage.plan.entry+Vector2(45,28)
			stage.floor_state.get_or_add("player_drops",{})["audit-loose"]={"position":loc,"items":{"gold":3}}
			stage.floor_state.player_drops["audit-tie"]={"position":loc,"items":{"food":1}}
			stage.floor_state.corpses["audit-corpse"]={"id":"audit-corpse","position":loc+Vector2(10,0),"loot":{"food":1},"loot_v2":true}
			points=positions(stage)
		for p in points:
			stage.player=p
			for loot_only in [false,true]:
				var expected:=reference_nearby(demo,loot_only)
				var actual:Array=demo._nearby(loot_only)
				exact=exact and actual==expected
				witnesses+=1
				if not expected.is_empty():nonempty+=1
	check(exact and nonempty>0,label+" exact old/new interaction arrays, strict boundaries, tie ordering and changed loot ledgers ("+str(witnesses)+")")
	var oldtimes:Array[float]=[];var newtimes:Array[float]=[]
	if "--profile" in OS.get_cmdline_user_args():
		for repeat in 5:
			if repeat%2==0:
				oldtimes.append(timed(demo,points,true));newtimes.append(timed(demo,points,false))
			else:
				newtimes.append(timed(demo,points,false));oldtimes.append(timed(demo,points,true))
		oldtimes.sort();newtimes.sort();print("LOOKUP ",label," ",points.size()*4," calls, median before/after ms ",oldtimes[2]," / ",newtimes[2])
	if not demo._in_encounter():
		var ledger_exact:=true
		for p in points:
			stage.player=p
			var before:=ledger(stage)
			reference_status(demo)
			var expected:=ledger(stage)
			restore_ledger(stage,before)
			demo._update_floor_status()
			ledger_exact=ledger_exact and ledger(stage)==expected
		# Explicitly prove already-committed booleans stay exact too;
		# this is the common repeated timer path and its optimization.
		stage.floor_state.anchor=true;stage.floor_state.discovered_exit=true
		for i in stage.plan.rooms.size():stage.floor_state.surveyed[i]=true
		for p in [stage.plan.entry,stage.plan.exit]:
			stage.player=p
			var before:=ledger(stage)
			reference_status(demo)
			var expected:=ledger(stage)
			restore_ledger(stage,before);demo._update_floor_status()
			ledger_exact=ledger_exact and ledger(stage)==expected
		check(ledger_exact,label+" exact survey, exit discovery, anchor and stamina-cap state")
		if "--profile" in OS.get_cmdline_user_args():
			stage.player=stage.plan.exit
			stage.floor_state.anchor=true;stage.floor_state.discovered_exit=true
			for i in stage.plan.rooms.size():stage.floor_state.surveyed[i]=true
			oldtimes.clear();newtimes.clear()
			for repeat in 5:
				if repeat%2==0:
					oldtimes.append(status_timed(demo,true));newtimes.append(status_timed(demo,false))
				else:
					newtimes.append(status_timed(demo,false));oldtimes.append(status_timed(demo,true))
			oldtimes.sort();newtimes.sort();print("STATUS ",label," settled 2000 ticks, median before/after ms ",oldtimes[2]," / ",newtimes[2])
	stage.floor_state.clear();stage.floor_state.merge(initial,true)
	stage.player=initial_player;stage.stamina=initial_stamina;stage.stamina_cap=initial_cap

func run()->void:
	rng.seed=1234
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://interaction-lookup-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false)
	for depth in [0,4,8,9]:
		demo._enter_floor(depth);await frames()
		if not demo._in_floor():check(false,"Actual floor "+str(depth+1));quit(failures+1);return
		verify_stage(demo,"Floor "+str(depth+1))
	demo._open_surface("world");await frames()
	demo._start_wilderness();await frames()
	check(demo._in_encounter(),"Actual wilderness stage enters")
	if demo._in_encounter():verify_stage(demo,"Wilderness")
	print("Interaction lookup audit: ",checks," checks, ",failures," failures");quit(failures)
