extends SceneTree
# Real Boss-1 transition, distinct authored Boss-2 plan, save/cache recipe,
# encounter health/gate and deterministic one-time physical reward.
const Layout=preload("res://expedition/layout.gd")
const BossOne=preload("res://expedition/boss_one_layout.gd")
const BossTwo=preload("res://expedition/boss_two_layout.gd")
const Cache=preload("res://expedition/floor_plan_cache.gd")
const CorpseLoot=preload("res://expedition/corpse_loot.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frames(n:=2)->void:
	for i in n:await process_frame
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.paused=false;stage.mouse_in_window=false
func shot(stage,name:String)->void:
	if DisplayServer.get_name()=="headless" or not "--preview" in OS.get_cmdline_user_args():return
	stage._process(0.)
	await frames(2);await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("chieftain-floor-"+name+".png"))==OK,"Actual encounter screenshot "+name)
func run()->void:
	var old:=Layout.generate(42,Layout.BOSS_FLOOR)
	var plan:=Layout.generate(42,Layout.BOSS_TWO_FLOOR)
	var legacy:=Layout.generate(42,Layout.BOSS_TWO_FLOOR,false,false,false,false,false,true,false,false,false,false,false,false)
	check(plan.custom_floor=="Boss-2" and plan.boss2_chieftain_v1 and plan==Layout.generate(-99,Layout.BOSS_TWO_FLOOR),"New Boss-2 authored independently of seed")
	var geometry_equal:=true
	for key in ["walls","rocks","floor_regions","outside","arches","rooms","doorways","route_alternates","entry","exit","camp","gates","bounds","has_regent","environment"]:
		geometry_equal=geometry_equal and old[key]==plan[key]
	check(geometry_equal and not plan.has_regent,"Exact Boss-1 architecture, materials and gate coordinates, no Regent")
	check(plan.enemies.size()==4 and plan.enemies.filter(func(e):return BossOne.OSSUARY.has_point(e.position)).size()==1 and plan.enemies[-1].id==Layout.CHIEFTAIN_ID and plan.enemies[-1].sprite=="dog_chieftain","Three southern sentries, isolated Chieftain duel without Basilisk or dragons")
	var distinct:=true
	var positions_equal:=true
	for key in ["enemies","props","fixtures","containers"]:
		var ids:Array=old[key].map(func(e):return e.id)
		distinct=distinct and plan[key].all(func(e):return not e.id in ids)
		if key!="enemies":positions_equal=positions_equal and plan[key].map(func(e):return e.position)==old[key].map(func(e):return e.position)
	check(distinct and positions_equal,"Copied props, fixture and chest placement with independent stable IDs")
	check(legacy.enemies.size()==9 and legacy.enemies[0].id==BossTwo.BOSS_ID and not legacy.has("boss2_chieftain_v1"),"Historical Idol recipe exact and available")
	var cache:=Cache.new()
	cache.reset_for_floors(42,{})
	cache.obtain(9);var first:Dictionary=cache.plans[9]
	cache.request(10)
	cache.reset_for_floors(42,{10:{"idol_room_initialized":true}})
	check(cache.obtain(10)==legacy and is_same(first,cache.plans[9]),"Historical Boss-2 invalidates only local prediction, including pending worker job")
	cache.reset_for_floors(42,{10:{"boss2_chieftain_v1":true}})
	check(cache.obtain(10)==plan and is_same(first,cache.plans[9]),"Explicit new recipe restores Chieftain without invalidating Boss-1")
	cache.close()
	var reward:=CorpseLoot.record(plan.enemies[-1],Layout.CHIEFTAIN_POSITION,Vector2.DOWN,42,10)
	check(reward.loot.gold==100 and reward.loot.halberd==1 and reward.loot.plain_shield==1 and reward.loot_v2 and reward.loot==CorpseLoot.record(plan.enemies[-1],Vector2.ZERO,Vector2.UP,-999,10).loot,"Distinct deterministic authored reward")
	var other:Dictionary=plan.enemies[-1].duplicate();other.id="debug_foe_0";other.erase("boss_chieftain")
	check(CorpseLoot.record(other,Vector2.ZERO,Vector2.DOWN,42,10).loot!=reward.loot and CorpseLoot.record(plan.enemies[-1],Vector2.ZERO,Vector2.DOWN,42,10,true).loot.is_empty(),"No boss loot on unrelated debug actor or reconstructed older body")
	if "--plan-only" in OS.get_cmdline_user_args():
		print("Chieftain floor audit: ",checks," checks, ",failures," failures");quit(failures);return
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://chieftain-floor-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await frames()
	demo._enter_floor(Layout.BOSS_FLOOR);await frames()
	var stage=demo.stage;freeze(stage)
	stage.player=stage.plan.exit
	var basilisk=stage.boss_actor()
	check(not stage.exit_unlocked() and demo._nearby()[1]=="locked_exit","Living Boss-1 still blocks descent")
	basilisk.hp=0.;stage._finish_enemy_death(basilisk,Vector2.RIGHT)
	demo._interact();await frames()
	stage=demo.stage;freeze(stage)
	var chief=stage.boss_actor()
	check(stage.is_chieftain_boss() and not stage.is_idol_boss() and stage.floor_title()=="Boss-2" and chief!=null and chief.creature=="dog_chieftain" and chief.pos==Layout.CHIEFTAIN_POSITION,"Actual descent creates only Chieftain at correct landmark")
	if chief==null or chief.creature!="dog_chieftain":quit(failures+1);return
	check(demo.run.floors[10].boss2_chieftain_v1 and not stage.floor_state.has("idol_room_initialized"),"Real visit persists new version flag")
	check(stage.floor_state.lit_fixtures.size()==3 and stage.light.get_shader_parameter("boss_brazier_mask")==7 and not stage.has_regent and not stage.boss_intro_active() and not demo.can_regenerate_floor(),"Copied arena's three authored triple braziers, no Basilisk reveal/regeneration")
	check(not stage.boss_room_contains(stage.player) and not stage.exit_unlocked(),"Boss-bar hidden at southern entry and actual gate remains locked")
	stage.boss_bar._process(1.)
	check(stage.boss_bar.opacity==0.,"No remote boss bar")
	var original_pos:Vector2=chief.pos
	stage._devil(chief,.2)
	check(chief.pos==original_pos and not stage.floor_state.get("chieftain_awake",false),"Chieftain sleeps before northern approach")
	stage.player=chief.pos+Vector2(0,120)
	stage.boss_bar._process(1.)
	check(stage.boss_bar.title=="Dog-Headed Chieftain" and stage.boss_bar.opacity>=.99 and stage.boss_bar.displayed_health==1. and not stage.boss_intro_active(),"Readable unobstructed arena approach and live boss-only bar")
	stage._devil(chief,1./60.)
	check(stage.floor_state.chieftain_awake,"Arena entry starts independent boss")
	await shot(stage,"approach")
	# Persist committed action metadata without mutating unrelated state.
	chief.hp=chief.max_hp*.68
	chief.chief_serial=3
	chief.chief_shield=.38
	chief.chief_guard_wait=.15
	chief.chief_dash_cooldown=.4
	chief.chief_move="stab"
	chief.chief_active_hit=true
	chief.mode="recover"
	chief.timer=.3
	chief.strike=Vector2.RIGHT
	var wounded:float=chief.hp
	check(demo.checkpoint(),"Checkpoint wounded Chieftain action and health")
	var slot:int=demo.run.slot
	demo._resume_slot(slot);await frames()
	stage=demo.stage;freeze(stage);chief=stage.boss_actor()
	check(chief!=null and is_equal_approx(chief.hp,wounded) and chief.chief_serial==3 and is_equal_approx(chief.chief_shield,.38) and chief.chief_move=="stab" and chief.chief_active_hit and chief.mode=="recover" and chief.strike==Vector2.RIGHT and stage.floor_state.chieftain_awake,"Restored exact wounded committed state and version")
	stage.boss_bar._process(1.)
	check(is_equal_approx(stage.boss_bar.displayed_health,chief.hp/chief.max_hp),"Boss bar reports actual restored proportion")
	stage.player=stage.plan.exit;demo._interact()
	check(not demo.run.finished and not stage.exit_unlocked() and demo._nearby()[1]=="locked_exit","Wounded boss cannot complete the descent")
	var sentry=stage.enemies.filter(func(e):return e!=chief)[0]
	sentry.hp=0.;stage._finish_enemy_death(sentry,Vector2.UP)
	check(not stage.exit_unlocked(),"Other enemy death cannot open the gate")
	chief.hp=0.;stage._finish_enemy_death(chief,Vector2.UP)
	stage._refresh_stair_gate()
	check(stage.exit_unlocked() and stage.stair_gate_state==1 and stage.enemies.any(func(e):return e.hp>0.),"Boss death opens the physical grille even with sentries alive")
	var drop:Dictionary=stage.floor_state.corpses["corpse_"+Layout.CHIEFTAIN_ID]
	check(drop.loot==reward.loot and drop.condition==reward.condition and drop.position==chief.pos,"Actual death persisted deterministic replacement reward at body")
	var gold:int=demo.inventory.gold
	stage.player=drop.position+Vector2(0,24)
	check(demo.open_cache(drop) and demo.inventory.gold==gold+100 and not demo.open_cache(drop),"Real reward transaction grants only once")
	stage.player=stage.plan.exit;demo._interact()
	check(demo.run.finished and demo.run.max_depth==11,"Terminal descent completes only on real Chieftain defeat")
	demo._resume_slot(slot);await frames()
	stage=demo.stage;freeze(stage)
	check(stage.boss_actor()==null and stage.exit_unlocked() and stage.floor_state.opened.has(drop.id) and demo.inventory.gold==gold+100 and not demo.open_cache(drop),"No duplicated boss or loot after slot resume")
	stage.player=stage.plan.entry;demo._interact();await frames()
	check(demo.stage.is_boss_one() and demo.stage.exit_unlocked() and demo.run.finished,"Return to original Boss-1 retains distinct defeated boss ledger")
	print("Chieftain floor audit: ",checks," checks, ",failures," failures")
	quit(failures)
