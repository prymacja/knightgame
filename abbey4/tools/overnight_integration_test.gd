extends SceneTree
# Integrated entry-point audit for the overnight feature set. Domain tests
# exercise each feature more exhaustively; this deliberately crosses the
# same real inventory, run store, surface and combat scenes in one run.
const Drive=preload("res://horse_drive.gd")
const Region=preload("res://world_region.gd")
const Burn=preload("res://burn_status.gd")
const World=preload("res://world_view.gd")
const Wildlife=preload("res://expedition/wildlife_pool.gd")
const Kind=preload("res://enemy_kind.gd")
var checks:=0
var failures:=0
var capture_dir:=""

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok:failures+=1

func frames(count:=2)->void:
	for i in count:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw

func freeze(stage)->void:
	stage.set_process(false)
	stage.set_physics_process(false)
	if "hud" in stage and is_instance_valid(stage.hud):stage.hud.set_process(false)

func capture(name:String)->void:
	if capture_dir.is_empty():return
	await frames()
	check(root.get_texture().get_image().save_png(capture_dir.path_join(name+".png"))==OK,"Captured actual integrated gameplay: "+name)

func actual_tavern_button(demo)->Button:
	for child in demo.content.get_children():
		if child is Button and child.text.begins_with("Horse"):
			return child
	return null

func run()->void:
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		var temp_root:=OS.get_environment("TEMP")
		if temp_root.is_empty():temp_root=OS.get_temp_dir()
		capture_dir=temp_root.path_join("overnight-integration")
		DirAccess.make_dir_recursive_absolute(capture_dir)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://overnight-integration-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo.selected_profile={"name":"John","cognomen":"The Brave","crest":"cross","appearance":{"skinTone":"lightest","hairstyle":"short","hairColor":"brown","beard":"none"}}
	demo._choose_knight(1)
	await frames()
	demo._start_run()
	await frames()
	demo.set_process(false)
	check(demo.stage.mode=="town" and not demo.run.get("horse_owned",false),"Fresh ordinary expedition begins unmounted in Town")
	demo.inventory.gold=Drive.PRICE+100
	var before_gold:int=demo.inventory.gold
	demo._show_tavern()
	await frames()
	var purchase:=actual_tavern_button(demo)
	check(purchase!=null and not purchase.disabled,"The actual Tavern contains an affordable horse purchase")
	if purchase==null:quit(failures+1);return
	purchase.pressed.emit()
	await frames()
	check(demo.run.get("horse_owned",false) and demo.inventory.gold==before_gold-Drive.PRICE and demo.stage.horse_owned,"Purchase updates actual mounted Town and debits exactly once")
	check(actual_tavern_button(demo)==null and not demo._buy_horse(),"Owned horse cannot be bought again")
	await capture("town-horse-purchased")
	demo._show_hire_menu()
	var candidate:Dictionary={}
	for offer:Dictionary in demo.hire_offers:
		if offer.role=="woman":candidate=offer;break
	check(not candidate.is_empty() and demo._hire_offer(str(candidate.get("id",""))),"Actual hire transaction recruits an eligible peasant woman")
	check(demo.run.followers.size()==1 and demo.run.followers[0].role=="woman","Eligible cook is a persistent follower, not a fabricated flag")
	demo.resume_stage()
	await capture("town-mounted-after-recruitment")
	var inventory=demo.inventory
	inventory.add_to_backpack("mace")
	inventory.add_to_backpack("torch")
	inventory.add_to_backpack("wooden_shield")
	if inventory.body.right_arm!="sword":inventory.move("sword","right_arm")
	inventory.move("wooden_shield","left_arm")
	check(demo.save_quick_loadout(0),"Save sword and shield preset to the actual expedition inventory")
	check(inventory.move("mace","right_arm") and inventory.move("torch","left_arm"),"Configure different torch-and-mace weapon set")
	check(demo.save_quick_loadout(9) and inventory.apply_loadout(0),"Save alternate set while retaining both real items and current conditions")
	demo._enter_floor(0) # Direct developer fixture; ordinary travel uses the monastery approach.
	await frames(3)
	var stage=demo.stage
	freeze(stage)
	check(demo._in_floor() and not stage.is_wilderness() and not stage.player_mounted() and demo.run.horse_owned,"Purchased horse does not enter the dungeon or disappear from ownership")
	# The guaranteed three brigands are separate from the additive, versioned
	# dungeon fauna stream. Check the actual actors and the precise saved
	# source identities, not simply that at least one bandit exists.
	var authored:Array=stage.plan.enemies.filter(func(e):return not str(e.id).begins_with("foe_dungeon_fauna_"))
	var fauna:Array=stage.plan.enemies.filter(func(e):return str(e.id).begins_with("foe_dungeon_fauna_"))
	var saved_fauna:Array=stage.floor_state.get("dungeon_fauna",[])
	var exact_roster:bool=authored.size()==3 and authored.all(func(e):return e.sprite=="bandit") and fauna==saved_fauna and fauna.size()<=2 and stage.enemies.size()==3+fauna.size() and stage.actor_by_id.size()==stage.enemies.size()
	for source:Dictionary in fauna:
		exact_roster=exact_roster and Kind.family(source.sprite) in ["wolf","giant_rat"]
	for source:Dictionary in stage.plan.enemies:
		var actor=stage.actor_by_id.get(source.id)
		exact_roster=exact_roster and actor!=null and stage.enemies.has(actor) and stage._enemy_sprite(actor)==source.sprite and is_equal_approx(actor.max_hp,float(Kind.profile(source.sprite).hp)*source.hp_scale)
	check(exact_roster,"New upper dungeon has exactly three bandits and its independently saved optional wildlife")
	check(demo.run.floors[0].get("bandit_pool_v1",false) and demo.run.floors[0].get("dungeon_fauna_v1",false) and stage.floor_state.has("dungeon_fauna"),"The generated bandit and fauna populations carry their saved version flags")
	if authored.is_empty():quit(failures+1);return
	var target=stage.actor_by_id.get(authored[0].id)
	if target==null:quit(failures+1);return
	var target_id:String=authored[0].id
	var original_sources:Array=stage.plan.enemies.duplicate(true)
	var bandit_health:float=target.hp
	check(stage.ignite_enemy(target) and Burn.active(target),"Status system can ignite an actual equipped human bandit")
	stage._advance_enemy_burn(target,1.)
	check(is_equal_approx(target.hp,bandit_health-Burn.PLAYER_DAMAGE),"Burn pulse uses the human damage scale against bandit gear")
	stage._bind_dynamic_fire_lights()
	check(int(stage.light.get_shader_parameter("dynamic_fixture_count"))>0,"Bandit burning status uses the real dynamic light ledger")
	check(not stage.enemies.any(func(e):return e!=target and Burn.active(e)),"Igniting one actor cannot ignite its neighbors")
	stage.light_camp()
	check(stage.camp_has_cook(),"Lit dungeon hearth detects the recruited cook through persistent party state")
	stage.player=stage.plan.camp+Vector2(28,38)
	stage._process(0.)
	stage.painting.queue_redraw()
	await capture("dungeon-cook-camp")
	# Checkpoint the living bandit mid-burn: preserve both the saved party
	# and the new combat status while inactive mounts stay off the floor.
	check(demo.checkpoint(),"Integrated run checkpoint succeeds with a horse, cook, two loadouts and a burning bandit")
	var saved_slot:int=demo.run.slot
	demo._resume_slot(saved_slot)
	await frames(3)
	stage=demo.stage
	freeze(stage)
	inventory=demo.inventory
	check(demo.run.horse_owned and demo.run.followers.size()==1 and inventory.loadouts.has(0) and inventory.loadouts.has(9),"Save/resume preserves ownership, follower and both presets together")
	check(stage.camp_has_cook() and not stage.player_mounted(),"Reload preserves cooking eligibility and dungeon-only dismount")
	var resumed=stage.actor_by_id.get(target_id)
	check(resumed!=null and resumed.creature=="bandit" and Burn.active(resumed) and stage.plan.enemies==original_sources and stage.floor_state.get("dungeon_fauna",[])==saved_fauna,"The same burning bandit resumes its status and both rosters persist exactly")
	demo._travel("world")
	await frames(3)
	var world=demo.stage
	check(world is World and world.horse_owned,"Return to the actual World Map retains the horse")
	var road:=Vector2.INF
	for y in range(0,Region.SIZE.y,8):
		for x in range(0,Region.SIZE.x,8):
			var cell:=Vector2i(x,y)
			if not world.region.walkable(cell):continue
			var at:=Vector2(cell)*Region.PITCH
			if world.region.encounter_terrain(at)=="road":road=at;break
		if road!=Vector2.INF:break
	check(road!=Vector2.INF,"Find actual road combat terrain from the map's authored fields")
	if road==Vector2.INF:quit(failures+1);return
	world.player=road
	world.facing=Vector2.RIGHT
	demo._start_wilderness()
	await frames(3)
	stage=demo.stage
	freeze(stage)
	check(demo._in_encounter() and stage.player_mounted() and stage.horse_pose().rider.y<0.,"Actual road combat mounts the rider and uses the native saddle anchor")
	check(demo.run.encounter.wildlife_pool_v2 and stage.enemies.size()==stage.plan.enemies.size() and stage.plan.enemies.all(func(e):return Wildlife.allowed_encounter_sprite(e.sprite)),"New mounted road encounter uses the saved themed wildlife/bandit pool")
	check(stage._request_quick_loadout(9),"Mounted combat accepts the stored alternate loadout")
	stage._advance_quick_loadout(.25)
	check(stage.pending_loadout==9 and inventory.body.right_arm=="sword","The delayed switch does not immediately equip a weapon on horseback")
	stage._advance_quick_loadout(.25)
	check(stage.pending_loadout<0 and inventory.body.right_arm=="mace" and inventory.body.left_arm=="torch" and stage.player_mounted(),"Mounted loadout commits atomically without dismounting")
	stage._process(0.)
	stage.painting.queue_redraw()
	await capture("road-mounted-encounter-and-loadout")
	# Exercise the exact same-tick boundary through production physics, not
	# by manually choosing an order for the two helpers. READY avoids unrelated
	# enemy attacks while the mounted rider waits for the pending loadout.
	stage.settings.godmode=false
	stage.phase=stage.Phase.READY
	stage.freeze=0.
	stage.hp=100
	var rider_hp:int=stage.hp
	check(stage._request_quick_loadout(0),"Mounted rider can begin another deliberate gear change")
	stage.ignite_player()
	stage.burn_tick=.5
	var precommit_ok:=true
	for tick in range(29):
		stage._physics_process(1./60.)
		precommit_ok=precommit_ok and stage.hp==rider_hp and stage.pending_loadout==0 and inventory.body.right_arm=="mace"
	stage._physics_process(1./60.)
	check(precommit_ok and stage.hp==rider_hp-roundi(Burn.PLAYER_DAMAGE*.5) and stage.pending_loadout<0 and inventory.body.right_arm=="mace" and stage.player_mounted(),"A simultaneous burn pulse interrupts the mounted gear change in production physics without losing gear")
	print("Overnight integration audit: ",checks," checks, failures ",failures)
	quit(failures)
