extends SceneTree
const Burn=preload("res://burn_status.gd")
const Tactics=preload("res://enemy_tactics.gd")
const Cut=preload("res://blade.gd")
const Bandits=preload("res://bandit_enemy.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)
func _initialize()->void:
	run.call_deferred()
func foe(g,kind:String,at:Vector2):
	var d=g.Devil.new()
	g._configure_enemy(d,kind)
	d.pos=at
	d.cooldown=0.
	g.enemies.append(d)
	return d
func reset(g)->void:
	g.enemies.clear()
	g.hp=100
	Burn.clear(g)
	g.phase=g.Phase.FIGHT
	g.freeze=0.
	g.invulnerable=0.
	g.guard=false
	g.settings.godmode=false
	g.settings.enemy_speed=1.
	g.settings.enemy_attack=1.
	g.settings.enemy_recovery=1.
	g.settings.brightness=1.
	g.inventory.body.right_arm="torch"
	g.inventory.body.left_arm=""
	g.inventory.set_condition("torch",1.,false)
	g.player=Vector2(820,340)
	g.direction=Vector2.RIGHT
	g.hold_direction=Vector2.RIGHT
	g.swing=0.
	g.attack_pose_hold=false
func run()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_process(false)
	g.set_physics_process(false)
	reset(g)
	# The opacity is a mathematical continuous 50% -> 75% -> 50% cycle,
	# independent of damage cadence. Denser bounded channels remain phased.
	check(is_equal_approx(Burn.overlay_alpha(0.),.5) and is_equal_approx(Burn.overlay_alpha(Burn.OVERLAY_PERIOD*.5),.75) and is_equal_approx(Burn.overlay_alpha(Burn.OVERLAY_PERIOD),.5),"Burn overlay spans exactly 50 to 75 to 50 percent")
	var minimum:=1.
	var maximum:=0.
	var total:=0
	for t in range(120):
		var time:=float(t)*.011
		minimum=minf(minimum,Burn.overlay_alpha(time))
		maximum=maxf(maximum,Burn.overlay_alpha(time))
		for channel in Burn.channel_count(false,false):
			if not Burn.burst_at(time,917,channel).is_empty():total+=1
	check(minimum>=.5 and maximum<=.75 and maximum>.749,"Continuous overlay stays bounded at both endpoints")
	check(total>360 and Burn.channel_count(true,false)==3 and Burn.channel_count(false,true)==7 and Burn.SPARK_BUDGET==96,"Denser stratified flame births stay bounded with size-specific budgets")
	# Timing, refresh, old save migration and precise restore.
	check(g.ignite_player(),"Fresh player burns")
	check(Burn.advance(g,.99)==0,"No premature tick")
	check(not g.ignite_player(),"Refresh does not create second source")
	check(Burn.advance(g,.01)==1,"Refresh preserves one-second cadence")
	check(Burn.advance(g,10.)==3 and not Burn.active(g),"Finite refresh expiry and no extra ticks")
	Burn.restore(g,2.4,.15)
	check(Burn.advance(g,.149)==0 and Burn.advance(g,.001)==1,"Restored tick phase")
	Burn.restore(g,null,null)
	check(not Burn.active(g),"Legacy missing timers extinguished")
	g.inventory.body.padding="gambeson"
	g.inventory.body.mail="chainmail"
	var condition:Dictionary=g.inventory.condition.duplicate()
	g.invulnerable=100.
	g.guard=true
	g.ignite_player()
	g._advance_player_burn(.9)
	check(g.hp==100,"No damage before pulse")
	g._advance_player_burn(.1)
	check(g.hp==96 and g.inventory.condition==condition,"Raw burn bypasses armor and guard without wear")
	g.settings.godmode=true
	g._advance_player_burn(1.)
	check(g.hp==96,"God Mode prevents burn damage")
	g.settings.godmode=false
	g.hp=2
	g._advance_player_burn(1.)
	check(g.hp==0 and g.phase==g.Phase.DEAD and not Burn.active(g),"Player burn death clears status")
	reset(g)
	var a=foe(g,"penitent",g.player+Vector2(47,0))
	var b=foe(g,"penitent",g.player+Vector2(61,1))
	g.enemies.reverse() # Far actor first in registry, contact order controls recoil.
	check(g._clear_path(g.player,a.pos) and g._clear_path(g.player,b.pos),"Actual arena clear sweep")
	g.swing_id+=1
	g.swing=.15
	g.cut=0
	g.painting.touched[a]=g.swing_id
	g.painting.touched[b]=g.swing_id
	g.painting.head_touched[a]=Vector2i(g.swing_id,1)
	g.painting.head_touched[b]=Vector2i(g.swing_id,4)
	g._sweep()
	check(Burn.active(a) and not Burn.active(b),"Only first registered torch contact burns")
	check(a.hp<a.max_hp and b.hp==b.max_hp and g._mace_recoiling(),"Real hit/recoil single target")
	var old:float=a.hp
	g._advance_enemy_burn(a,1.)
	check(is_equal_approx(a.hp,old-Burn.ENEMY_DAMAGE),"Enemy burn pulse is direct health loss")
	a.hp=.1
	g._advance_enemy_burn(a,1.)
	check(a.mode=="dead" and not Burn.active(a),"Burn kill preserves normal death and clears status")
	g._advance_enemy_burn(a,4.)
	check(a.mode=="dead" and not Burn.active(a),"No repeated death pulse")
	# Controlled room using actual Abbey collision and AStar implementation.
	reset(g)
	g.has_regent=false
	g.dungeon_bounds=Rect2(0,0,620,560)
	g.walls.assign([Rect2(205,95,85,40)])
	g.voids=[]
	g.obstacles.clear()
	g.grids.clear()
	g.player=Vector2(150,185)
	# The centre ray grazes below this obstructing wall; the 13-unit
	# leaping body cannot pass. It must not latch anger or pounce.
	g.player=Vector2(196,151)
	var grazing=foe(g,"penitent",Vector2(303,142))
	check(g._clear_path(grazing.pos,g.player) and not g._clear_path(grazing.pos,g.player,grazing.radius),"Falsifier has clear centre ray but blocked swept body")
	g._devil(grazing,1./60.)
	check(grazing.tactic!="angry" and grazing.mode!="lunge","Leaper cannot enter anger or pounce through a blocked body path")
	g.enemies.clear()
	g.player=Vector2(150,185)
	var d=foe(g,"penitent",Vector2(310,185))
	var exposed:=Tactics.player_light_at(g,d.pos)
	check(exposed>Tactics.SHADOW_THRESHOLD,"Real held light reaches leaper")
	var begin:Vector2=d.pos
	var start_time:=Time.get_ticks_usec()
	g._devil(d,1./60.)
	var planning_usec:=Time.get_ticks_usec()-start_time
	print("Penitent goal ",d.tactic_goal," start ",begin," exposed ",exposed," planning usec ",planning_usec)
	check(d.tactic=="shadow" and d.mode=="walk" and d.tactic_goal.is_finite(),"Leaper chooses a shelter route")
	if d.tactic_goal.is_finite():
		check(Tactics.player_light_at(g,d.tactic_goal)<exposed,"Candidate is demonstrably deeper in actual shadow")
		check(not g._clear_path(g.player,d.tactic_goal),"Real wall occlusion, not simply light falloff")
		check(absf(d.tactic_goal.y-begin.y)>absf(d.tactic_goal.x-begin.x),"Prefers perpendicular shelter")
	for i in 180:
		g._devil(d,1./60.)
		check(g._resolve(d.pos,d.radius).distance_to(d.pos)<.5,"Tactical route collision-safe")
	check(Tactics.player_light_at(g,d.pos)<exposed,"Leaper moves into deeper shadow")
	g.player=Vector2(180,188)
	d.pos=Vector2(264,188)
	d.mode="idle"
	d.cooldown=0.
	d.hit_stun=0.
	g._devil(d,1./60.)
	check(d.tactic=="angry" and d.mode=="lunge","Clean leap range commits angry pounce")
	d.mode="idle"
	d.cooldown=0.
	d.pos=Vector2(335,188)
	g._devil(d,1./60.)
	check(d.tactic=="angry" and d.mode=="walk","Angry persists beyond immediate light exposure")
	g.enemies.clear()
	g.player=Vector2(200,280)
	var cantor=foe(g,"cantor",Vector2(275,280))
	var previous:Vector2=cantor.pos
	g._devil(cantor,.25)
	check(cantor.tactic=="kite" and cantor.pos.distance_to(g.player)>previous.distance_to(g.player),"Magician retreats from close range")
	check(cantor.pos.distance_to(previous)<=8.1,"Magician retreats at intentionally slow 32 units/sec")
	cantor.pos=Vector2(365,280)
	cantor.mode="idle"
	cantor.cooldown=0.
	g._devil(cantor,.01)
	check(cantor.mode=="chant","Magician casts at safe distance")
	for kind in ["dragon","drake"]:
		g.enemies.clear()
		var dragon=foe(g,kind,Vector2(270,280))
		dragon.tactic_seed=1
		dragon.hp=dragon.max_hp*.2
		g._devil(dragon,.1)
		check(dragon.tactic=="" and dragon.mode in ["wind","lunge"] and dragon.pos.distance_to(g.player)<=70.,kind+" continues attacking at the former escape threshold")
		g.enemies.clear()
		dragon=foe(g,kind,Vector2(270,280))
		dragon.tactic_seed=10
		dragon.hp=dragon.max_hp*.2
		g._devil(dragon,.01)
		check(dragon.tactic=="" and Tactics.attack_rate(dragon)==1. and Tactics.cooldown_rate(dragon)==1.,kind+" no wounded rate changes")
		check(dragon.mode in ["wind","lunge"],kind+" remains aggressive")
	g.enemies.clear()
	actual_torch_contacts(g)
	bandit_live_alpha(g)
	g.enemies.clear()
	Burn.clear(g)
	g.ignite_player()
	for i in 12:
		var actor=foe(g,"small_demon",Vector2(100+i*30,300))
		g.ignite_enemy(actor)
	g._bind_dynamic_fire_lights()
	check(g.light.get_shader_parameter("dynamic_fixture_count")==13,"All burning actors receive lights without eviction")
	var lights:PackedVector4Array=g.light.get_shader_parameter("dynamic_fixture_lights")
	check(lights.size()==25 and lights[12].w==12.,"Fixed complete source budget and stable actor IDs")
	check(g.claim_tactical_plan(),"Manual planning is unrestricted outside a physics batch")
	g.tactical_plan_budget=1
	check(g.claim_tactical_plan() and not g.claim_tactical_plan(),"Only one expensive plan allowed per physics tick")
	g.tactical_plan_budget=-1
	await save_roundtrip()
	if "--preview" in OS.get_cmdline_user_args():
		await preview()
	print("Burn and enemy tactics: ",checks," checks; failures ",failures)
	quit(failures)

# Actual registered atlas overlap, not a manually populated touched list.
# Test both the native sweep head and the existing direct jab hurtbox.
func actual_torch_contacts(g)->void:
	g.player=Vector2(310,300)
	g.direction=Vector2.RIGHT
	g.hold_direction=Vector2.RIGHT
	for cut in [0,Cut.THRUST]:
		g.enemies.clear()
		g.inventory.body.right_arm="torch"
		g.inventory.body.left_arm=""
		g.inventory.set_condition("torch",1.,false)
		g.attack_pose_hold=true
		g.cut=cut
		g.swing_alt=cut==Cut.THRUST
		g.swing_id+=1
		g.strike_condition_id=-1
		g.mace_recoil_swing=-1
		g.swing=Cut.release_time("torch")*.64
		g.painting.touched.clear()
		g.painting.inner_touched.clear()
		g.painting.sword_touched.clear()
		g.painting.clear_head_contacts()
		g.painting.sword_motion=null
		for depth:float in [34.,53.,75.,98.]:
			for lateral:float in [-22.,0.,22.]:
				foe(g,"penitent",g.player+Vector2(depth,lateral))
		g.enemies.reverse()
		g.painting.trace_headless(true)
		var candidates:Array=g.enemies.filter(func(e):return g.painting.touched.get(e,-1)==g.swing_id)
		check(candidates.size()>=2,"Real native contact registers multiple candidates on torch "+str(cut))
		if candidates.is_empty():continue
		candidates.sort_custom(func(a,b):
			var first:int=g._head_hit_rank(a)
			var second:int=g._head_hit_rank(b)
			return first<second or (first==second and g.player.distance_squared_to(a.pos)<g.player.distance_squared_to(b.pos)))
		g._sweep()
		var burned:Array=g.enemies.filter(func(e):return Burn.active(e))
		check(burned.size()==1 and burned[0]==candidates[0],"Actual registered torch contact ignites earliest target only: "+str(cut))
		check(g._mace_recoiling(),"Actual torch hit recoils: "+str(cut))
	g.swing=0.
	g.attack_pose_hold=false
	g.swing_alt=false
	g.enemies.clear()
	g.painting.touched.clear()
	g.painting.clear_head_contacts()

func bandit_live_alpha(g)->void:
	var bandit=foe(g,"bandit",Vector2(400.,300.))
	bandit.bandit_data.face=Vector2.LEFT
	bandit.mode="idle"
	var rig=Bandits.render(bandit,g.clock)
	var initial:Image=rig.pixels.duplicate()
	var stale:=BitMap.new()
	stale.create_from_image_alpha(initial,.5)
	g.painting.masks[rig.art]=stale
	bandit.bandit_data.face=Vector2(1.,-1.).normalized()
	bandit.mode="walk"
	bandit.stride=1.3
	rig=Bandits.render(bandit,g.clock+.23)
	check(rig.pixels.get_data()!=initial.get_data() and g.painting.masks.has(rig.art),"Bandit reuses its visible texture identity after actual directional pose changes")
	var cell:=Rect2(Vector2.ZERO,rig.art.get_size())
	g.painting.mask_only=true
	g.painting._pose(bandit.pos+Vector2(0,2.*(cell.size.y-rig.ANCHOR.y)),rig.art,cell,rig.ANCHOR.x,2.,1.,Color.WHITE,1.,0.,g.actor_tag(bandit),rig.spec)
	g.painting.mask_only=false
	var top:Vector2=bandit.pos.snapped(Vector2(2,2))-Vector2(rig.ANCHOR)*2.
	var valid:=0
	var disagrees:=0
	for x:float in [-2.,-1.5,-1.,-.5,0.,.5,1.,1.5,2.]:
		for y:float in [.28,.38,.48,.58,.68,.78]:
			var site:Vector2=g.painting.burn_visuals._site(g.painting,bandit,bandit.pos,Vector2(x,y),false)
			if not site.is_finite():continue
			var pixel:=Vector2i(((site-top)*.5).floor())
			check(rig.pixels.get_pixelv(pixel).a>.5,"Burn site is opaque in current live native bandit art")
			if not stale.get_bitv(pixel):disagrees+=1
			valid+=1
	check(valid>20 and disagrees>0,"Live sites include pixels absent from stale prior-pose mask ("+str(disagrees)+")")
	g.painting.release_bandit_masks(bandit)
	g.enemies.clear()

func save_roundtrip()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://burn-enemy-tactics-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	var id:String=game.actor_by_id.keys()[0]
	var actor=game.actor_by_id[id]
	game.ignite_player()
	game.ignite_enemy(actor)
	Burn.advance(game,.27)
	Burn.advance(actor,.63)
	actor.tactic="angry"
	actor.tactic_seed=734
	game.snapshot()
	demo._enter_floor(0,"resume")
	var restored=demo.stage
	restored.set_process(false)
	restored.set_physics_process(false)
	await process_frame
	var saved_actor=restored.actor_by_id[id]
	print("Restored player burn ",restored.burn_remaining,"/",restored.burn_tick," enemy ",saved_actor.burn_remaining,"/",saved_actor.burn_tick)
	check(is_equal_approx(restored.burn_remaining,3.73) and is_equal_approx(restored.burn_tick,.73),"Actual expedition floor recreation restores player burn phase")
	check(is_equal_approx(saved_actor.burn_remaining,3.37) and is_equal_approx(saved_actor.burn_tick,.37),"Actual expedition floor recreation restores enemy burn phase")
	check(saved_actor.tactic=="angry" and saved_actor.tactic_seed==734,"Actual enemy intent and one-time roll survive floor recreation")
	await camp_rest_burn(demo)
	await mounted_burn(demo)

func _wait_camp(demo,exists:bool)->bool:
	var deadline:=Time.get_ticks_msec()+10000
	while Time.get_ticks_msec()<deadline:
		var present:=is_instance_valid(demo.surface_camp)
		if exists and present and not demo.surface_camp.transitioning:return true
		if not exists and not present:return true
		await process_frame
	return false

func camp_rest_burn(demo)->void:
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	# The real camp requires a calm floor. Mark the isolated regression's
	# original actors defeated so disk reload cannot resurrect a live burn
	# from the separate save-roundtrip fixture.
	for actor in stage.actor_by_id.values():
		actor.hp=0.
		actor.mode="dead"
		Burn.clear(actor)
	stage.enemies.clear()
	stage.player=stage.plan.camp
	stage.light_camp()
	stage.hp=67
	stage.stamina=41.
	demo.run.minutes=21.*60.
	Burn.restore(stage,2.38,.42)
	stage._bind_dynamic_fire_lights()
	check(stage.light.get_shader_parameter("dynamic_fixture_count")==1,"Burning player presents actual dynamic light before rest")
	demo._start_dungeon_camp()
	if not await _wait_camp(demo,true):
		check(false,"Actual lit, calm dungeon camp opened")
		return
	check(demo.suspended and stage.paused and demo.surface_camp.dungeon_stage==stage,"Actual lit, calm dungeon camp entered and pauses combat")
	var hp:int=stage.hp
	var stamina:float=stage.stamina
	var cap:float=stage.stamina_cap
	var minute:float=demo.run.minutes
	var last_rest:float=demo.run.last_rest
	var expected_wake:float=demo.camp_sleep_plan().wake
	var remaining:float=demo.run.burn_remaining
	var tick:float=demo.run.burn_tick
	check(is_equal_approx(remaining,2.38) and is_equal_approx(tick,.42),"Camp entry checkpoints live partial burn phase")
	stage.painting.burn_visuals.sparks.append({"position":stage.player-Vector2(0,40),"velocity":Vector2.ZERO,"age":0.,"life":.85,"ground_y":stage.player.y})
	var old_dir:String=demo.store.directory
	var blocked_path:=old_dir.path_join("burn-rest-not-a-directory")
	var disposable:=FileAccess.open(blocked_path,FileAccess.WRITE)
	if disposable!=null:disposable.store_8(1);disposable.close()
	check(disposable!=null,"Isolated failure-path checkpoint fixture is a file")
	demo.store.directory=blocked_path
	demo.surface_camp.request_rest()
	check(await _wait_camp(demo,true),"Failed checkpoint returns to actual seated camp for retry")
	check(demo.run.minutes==minute and demo.run.last_rest==last_rest and stage.hp==hp and stage.stamina==stamina and stage.stamina_cap==cap,"Failed rest rolls back time and exact stage physiology")
	check(stage.burn_remaining==remaining and stage.burn_tick==tick and demo.run.burn_remaining==remaining and demo.run.burn_tick==tick,"Failed rest restores exact live and run burn timers")
	check(stage.light.get_shader_parameter("dynamic_fixture_count")==1 and not stage.painting.burn_visuals.sparks.is_empty(),"Failed rest restores emitting light and preserves transient sparks")
	demo.store.directory=old_dir
	demo.surface_camp.request_rest()
	check(await _wait_camp(demo,false),"Successful retry completes the actual rest fade and exits camp")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.get("burn_remaining",-1.)==0. and saved.get("burn_tick",-1.)==Burn.PULSE_INTERVAL,"Actual overnight checkpoint extinguishes persisted player burn")
	check(stage.burn_remaining==0. and stage.burn_tick==Burn.PULSE_INTERVAL and demo.run.burn_remaining==0. and stage.hp==100,"Successful overnight rest extinguishes live burn and restores health")
	check(saved.minutes==expected_wake and saved.last_rest==saved.minutes,"Actual overnight retry saves computed recovery wake time")
	check(stage.light.get_shader_parameter("dynamic_fixture_count")==0 and stage.painting.burn_visuals.sparks.is_empty(),"Paused camp fade removes previous burning light and embers immediately")
	# Reload from the on-disk successful checkpoint, not merely from the
	# currently live status. Reinstantiation must never reignite the hero.
	demo.run=saved
	demo._enter_floor(0,"resume")
	var reloaded=demo.stage
	reloaded.set_process(false)
	reloaded.set_physics_process(false)
	check(reloaded.burn_remaining==0. and reloaded.burn_tick==Burn.PULSE_INTERVAL and reloaded.hp==100,"Disk reload after sleeping stays extinguished at full health")
	if "--preview" in OS.get_cmdline_user_args():
		reloaded._process(0.)
		await process_frame
		await RenderingServer.frame_post_draw
		var material:Image=reloaded.surface_buffer.get_texture().get_image()
		var flame_pixels:=0
		for y in material.get_height():
			for x in material.get_width():
				if absf(material.get_pixel(x,y).b-Burn.MATERIAL_TAG)<.006:flame_pixels+=1
		check(flame_pixels==0,"Actual post-rest reload shows no combustion-tagged pixels")

func mounted_burn(demo)->void:
	# Hold the host calendar as well as the stage clocks so restored lit
	# buffers compare the same actual sun and exposure, even standalone.
	var host_processing:bool=demo.is_processing()
	demo.set_process(false)
	demo.run.horse_owned=true
	var encounter:Dictionary={"seed":421,"terrain":"plains","approach":Vector2.RIGHT,"return_position":Vector2.ZERO,"return_zoom":1.,"bandit_pool_v1":true,"state":preload("res://expedition/wilderness_floor.gd").new_state()}
	demo._enter_wilderness(encounter,"entry")
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.enemies.clear()
	stage.horse_drive.heading=Vector2.RIGHT
	stage.direction=Vector2.RIGHT
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm="shield"
	stage.ignite_player(20.)
	var foot:Vector2=stage.player_combat_foot()
	check(stage.player_mounted() and stage.mount_rider_offset()!=Vector2.ZERO,"Actual wilderness combat rider has nonzero offset")
	check(foot==stage.player-Vector2(0.,stage.jump_height())+stage.mount_rider_offset(),"Player combat foot contains rider offset exactly once")
	stage._bind_dynamic_fire_lights()
	var lights:PackedVector4Array=stage.light.get_shader_parameter("dynamic_fixture_lights")
	check(is_equal_approx(lights[0].z,Burn.EMITTER_HEIGHT+stage.jump_height()-stage.mount_rider_offset().y),"Mounted burn light height follows actual rider above the horse")
	if "--preview" in OS.get_cmdline_user_args():
		for i in 5:
			stage._process(.05)
			await process_frame
			await RenderingServer.frame_post_draw
		var visual:Dictionary=stage.painting.burn_visuals.states.get(stage,{})
		check(visual.get("presented_foot",Vector2.INF)==stage.player_combat_foot(),"Actual mounted burn drawing uses presented rider foot exactly once")
		var path:=ProjectSettings.globalize_path("res://.godot/burning-mounted-game.png")
		check(root.get_texture().get_image().save_png(path)==OK,"Captured actual mounted burning player")
		var bare_ok:=await mounted_hue_proof(stage,"bare-right")
		# Exercise the independent equine tag with the current combined
		# covering atlas and the near-head shield foreground as well.
		stage.horse_coat="grey"
		stage.inventory.horse_gear.assign({"caparison":"heraldic_caparison","armor":"horse_armor"})
		stage.inventory.appearance.crest="keep"
		stage.horse_drive.heading=Vector2(-1,1).normalized()
		stage.direction=stage.horse_drive.heading
		var covered_ok:=await mounted_hue_proof(stage,"barded-southwest")
		# Mirror the foreground overlap with the opposite real shield hand
		# on a bare coat to isolate the compact shield path from barding.
		stage.inventory.horse_gear.assign({"caparison":"","armor":""})
		stage.inventory.body.right_arm="shield"
		stage.inventory.body.left_arm="sword"
		stage.horse_drive.heading=Vector2(1,1).normalized()
		stage.direction=stage.horse_drive.heading
		var mirrored_ok:=await mounted_hue_proof(stage,"bare-southeast")
		check(bare_ok and covered_ok and mirrored_ok,"Mounted burn tints only equipped rider; actual horse pixels stay unchanged")
	demo.set_process(host_processing)

# Material ownership is the authoritative discriminator. Horses have
# their own outdoor receiver (48–52), distinct from hero .375–.475.
# Neither an overlapping rider nor its foreground shield should count as
# horse; a real burning tongue may replace a native pixel only with its
# explicit combustion material, never by changing the horse's pigment.
func mounted_hue_metrics(plain:Image,tags:Image,fire:Image,fire_tags:Image,horse:Image,horse_top:Vector2i)->Dictionary:
	const Horse=preload("res://horse_art.gd")
	var minimum:=roundi(Horse.OUTDOOR_MATERIAL_TAG*255.)
	var totals:={"horse":0,"horse_registered":0,"horse_covered":0,"horse_changed":0,"horse_wrong_material":0,
		"rider":0,"rider_covered":0,"rider_tinted":0,"rider_wrong_material":0,"background":0,"background_changed":0,"background_wrong_material":0,"first_horse":Vector2i(-1,-1)}
	var source_bounds:=Rect2i(Vector2i.ZERO,horse.get_size())
	for y in tags.get_height():
		for x in tags.get_width():
			var at:=Vector2i(x,y)
			var tag:=tags.get_pixelv(at)
			var now:=fire_tags.get_pixelv(at)
			var before:=plain.get_pixelv(at)
			var after:=fire.get_pixelv(at)
			var code:=roundi(tag.b*255.)
			var flame:=absf(now.b-Burn.MATERIAL_TAG)<.006 and absf(tag.b-Burn.MATERIAL_TAG)>=.006
			if code>=minimum and code<=minimum+4:
				totals.horse+=1
				var local:=at-horse_top
				if source_bounds.has_point(local) and horse.get_pixelv(local).a>.95:totals.horse_registered+=1
				if flame:totals.horse_covered+=1;continue
				if now!=tag:totals.horse_wrong_material+=1
				if before!=after:totals.horse_changed+=1
				if totals.first_horse.x<0:totals.first_horse=at
			elif tag.b>.375 and tag.b<.475:
				totals.rider+=1
				if flame:totals.rider_covered+=1;continue
				if now!=tag:totals.rider_wrong_material+=1
				var expected:=before.lerp(Burn.OVERLAY_COLOR,.75)
				if Vector3(after.r-expected.r,after.g-expected.g,after.b-expected.b).length()<.09:totals.rider_tinted+=1
			else:
				if flame:continue
				totals.background+=1
				if now!=tag:totals.background_wrong_material+=1
				if before!=after:totals.background_changed+=1
	return totals

func mounted_hue_proof(stage,label:String)->bool:
	const Horse=preload("res://horse_art.gd")
	stage.clock=Burn.OVERLAY_PERIOD*.5
	stage.mounted_idle.reset()
	Burn.clear(stage)
	stage.painting.burn_visuals.states.clear()
	stage.painting.burn_visuals.sparks.clear()
	await render_frame(stage)
	var plain:Image=stage.world_buffer.get_texture().get_image()
	var tags:Image=stage.surface_buffer.get_texture().get_image()
	var lit:Image=stage.lit.get_texture().get_image()
	var state:Dictionary=stage.horse_pose()
	var horse:Image=state.texture.get_image().get_region(Rect2i(state.region))
	var horse_top:=Vector2i(((Horse.rect(stage.player-Vector2(0.,stage.jump_height())).position+stage.painting.position)*.5).floor())
	var shield_count:=0;var shield_owned:=0
	var knight=stage.painting.knight
	if knight.mounted_shield_box.has_area():
		var shield:Image=knight.mounted_shield_pixels
		var shield_top:=Vector2i(((knight.mounted_shield_rect(stage.player_combat_foot()).position+stage.painting.position)*.5).floor())
		for y in shield.get_height():
			for x in shield.get_width():
				if shield.get_pixel(x,y).a<.99:continue
				var at:=shield_top+Vector2i(x,y)
				if not Rect2i(Vector2i.ZERO,tags.get_size()).has_point(at):continue
				shield_count+=1
				var tag:=tags.get_pixelv(at)
				if tag.b>.375 and tag.b<.475:shield_owned+=1
	var shield_ok:=shield_count==0 if label=="bare-right" else shield_count>40 and shield_owned==shield_count
	stage.ignite_player(20.)
	await render_frame(stage)
	var fire:Image=stage.world_buffer.get_texture().get_image()
	var fire_tags:Image=stage.surface_buffer.get_texture().get_image()
	var sample:=mounted_hue_metrics(plain,tags,fire,fire_tags,horse,horse_top)
	var horse_visible:int=sample.horse-sample.horse_covered
	var rider_visible:int=sample.rider-sample.rider_covered
	# Negative control: tint a genuine visible horse cell while keeping
	# its real material ownership. The same proof must reject that leak.
	var catches_leak:=false
	if sample.first_horse.x>=0:
		var injected:=fire.duplicate() as Image
		var at:Vector2i=sample.first_horse
		injected.set_pixelv(at,plain.get_pixelv(at).lerp(Burn.OVERLAY_COLOR,.75))
		var bad:=mounted_hue_metrics(plain,tags,injected,fire_tags,horse,horse_top)
		catches_leak=bad.horse_changed>sample.horse_changed
	var out:=ProjectSettings.globalize_path("res://.godot/burning-mounted-"+label)
	plain.save_png(out+"-plain-pigment.png");tags.save_png(out+"-plain-material.png");lit.save_png(out+"-plain-lit.png")
	fire.save_png(out+"-fire-pigment.png");fire_tags.save_png(out+"-fire-material.png")
	root.get_texture().get_image().save_png(out+"-game.png")
	# Return to the exact frozen scene. Any stale burn source, pigment,
	# material or lighting change must be visible in the paired buffers.
	Burn.clear(stage);stage.painting.burn_visuals.states.clear();stage.painting.burn_visuals.sparks.clear()
	await render_frame(stage)
	var restored:bool=plain.get_data()==stage.world_buffer.get_texture().get_image().get_data() and tags.get_data()==stage.surface_buffer.get_texture().get_image().get_data() and lit.get_data()==stage.lit.get_texture().get_image().get_data()
	print("Mounted ",label," actual unchanged horse ",horse_visible-sample.horse_changed," / ",horse_visible," (registered ",sample.horse_registered," / ",sample.horse,"; combustion covered ",sample.horse_covered,"; wrong material ",sample.horse_wrong_material,") tinted rider ",sample.rider_tinted," / ",rider_visible," background changes ",sample.background_changed," / ",sample.background," material errors ",sample.rider_wrong_material+sample.background_wrong_material," shield owner ",shield_owned," / ",shield_count," negative control ",catches_leak," exact restored buffers ",restored)
	return horse_visible>250 and sample.horse_registered==sample.horse and sample.horse_changed==0 and sample.horse_wrong_material==0 and rider_visible>100 and float(sample.rider_tinted)/float(rider_visible)>.88 and sample.rider_wrong_material==0 and sample.background_changed==0 and sample.background_wrong_material==0 and catches_leak and restored and shield_ok


# Read the actual paired SceneTree viewports, without synthetic art. Compare
# the exact same animated pose and clock under an inactive/active burn.
func render_frame(g)->void:
	g._process(0.)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw

# Hold the exact authored animated pose and clock constant. A transient
# physical hurt timer must affect neither pigment nor material; actual
# status-overlay tests below still prove that burn colours are present.
func no_hurt_flash_proof(g)->void:
	var no_flash:=true
	var visible:=true
	for specimen:Array in [["basilisk",true],["giant_snake",true],["drake",true],["dragon",true],["penitent",true],["cantor",true],["penitent",false],["cantor",false]]:
		g.enemies.clear()
		g.painting.directional=specimen[1]
		var actor=foe(g,specimen[0],g.player+Vector2(67,-28))
		actor.mode="idle";actor.hurt=0.
		g.clock=.71
		await render_frame(g)
		var plain:Image=g.world_buffer.get_texture().get_image()
		var material:Image=g.surface_buffer.get_texture().get_image()
		var tag:float=g.actor_tag(actor)
		var owned:=0
		# Decoding only the byte-sized blue owner channel is sufficient;
		# it ensures an actually visible silhouette, not two empty frames.
		var bytes:=material.get_data()
		var step:=4 if material.get_format()==Image.FORMAT_RGBA8 else 3
		var low:=ceili((tag-.004)*255.)
		var high:=ceili((tag+.021)*255.)
		for index in range(2,bytes.size(),step):
			if int(bytes[index])>=low and int(bytes[index])<high:owned+=1
		visible=visible and owned>50
		actor.hurt=.12
		await render_frame(g)
		var exact:bool=plain.get_data()==g.world_buffer.get_texture().get_image().get_data() and material.get_data()==g.surface_buffer.get_texture().get_image().get_data()
		print("Hurt flash native paired proof ",specimen," visible pixels ",owned," exact=",exact)
		no_flash=no_flash and exact
	g.enemies.clear()
	g.painting.directional=true
	check(no_flash and visible,"All actual visible enemy pigment/material buffers ignore the transient physical hurt timer")

func tint_proof(g,actors:Array,time:float,label:String)->void:
	g.clock=time
	Burn.clear(g)
	for d in g.enemies:Burn.clear(d)
	g.painting.burn_visuals.states.clear()
	g.painting.burn_visuals.sparks.clear()
	await render_frame(g)
	var plain:Image=g.world_buffer.get_texture().get_image()
	var plain_mat:Image=g.surface_buffer.get_texture().get_image()
	g.ignite_player(20.)
	for d in actors:g.ignite_enemy(d,20.)
	await render_frame(g)
	var fire:Image=g.world_buffer.get_texture().get_image()
	var fire_mat:Image=g.surface_buffer.get_texture().get_image()
	var totals:PackedInt32Array=PackedInt32Array()
	var matches:PackedInt32Array=PackedInt32Array()
	totals.resize(actors.size()+1)
	matches.resize(totals.size())
	var background:=0
	var changed_background:=0
	var alpha:=Burn.overlay_alpha(time)
	for y in plain.get_height():
		for x in plain.get_width():
			var pos:=Vector2i(x,y)
			var tag:Color=plain_mat.get_pixelv(pos)
			if fire_mat.get_pixelv(pos)!=tag:continue # Flame tongue covers this cell now.
			var before:=plain.get_pixelv(pos)
			var after:=fire.get_pixelv(pos)
			var slot:=-1
			if tag.b>.375 and tag.b<.475:slot=0
			else:
				for i in actors.size():
					var base:float=g.actor_tag(actors[i])
					if tag.b>=base-.004 and tag.b<base+.021:slot=i+1;break
			if slot>=0:
				totals[slot]+=1
				var expected:=before.lerp(Burn.OVERLAY_COLOR,alpha)
				if Vector3(after.r-expected.r,after.g-expected.g,after.b-expected.b).length()<.09:matches[slot]+=1
			else:
				background+=1
				if before!=after:changed_background+=1
	print("Actual pigment alpha ",alpha," actor matches ",matches," / ",totals," background changes ",changed_background," / ",background)
	var exact:=true
	for i in totals.size():exact=exact and totals[i]>25 and float(matches[i])/float(totals[i])>.88
	check(exact,"Orange hue matches actual hero and every enemy silhouette at "+label)
	check(changed_background<20,"Unrelated native background and unburned actor unchanged at "+label)
	check(root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://.godot/burning-"+label+".png"))==OK,"Captured actual orange pulse frame "+label)

func preview()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_physics_process(false)
	g.set_process(false)
	reset(g)
	g.settings.global_light=.13
	g.inventory.body.right_arm="sword"
	g.inventory.body.left_arm="shield"
	g.player=Vector2(820,340)
	g.direction=Vector2.DOWN
	await no_hurt_flash_proof(g)
	g.ignite_player(20.)
	var d=foe(g,"penitent",Vector2(916,345))
	var drake=foe(g,"drake",Vector2(956,269))
	var bandit=foe(g,"bandit",Vector2(817,260))
	bandit.mode="walk"
	bandit.stride=1.3
	foe(g,"small_demon",Vector2(742,305))
	await tint_proof(g,[d,drake,bandit],0.,"low-opacity-game")
	await tint_proof(g,[d,drake,bandit],Burn.OVERLAY_PERIOD*.5,"high-opacity-game")
	g.camera=g.player-g.view_size*.5
	g.clock=1.
	for i in 10:
		g._process(.05)
		g.painting.burn_visuals.advance(.05,g)
		await process_frame
		await RenderingServer.frame_post_draw
	var map:Image=g.surface_buffer.get_texture().get_image()
	var tagged:=0
	for y in map.get_height():
		for x in map.get_width():
			if absf(map.get_pixel(x,y).b-Burn.MATERIAL_TAG)<.006:tagged+=1
	check(tagged>30,"Actual shader material buffer has native fire pixels")
	check(g.painting.burn_visuals.sparks.size()>0 and g.painting.burn_visuals.sparks.size()<=Burn.SPARK_BUDGET,"Actual visible world-space sparks emitted within budget")
	var most:=0
	for actor in g.painting.burn_visuals.states:
		most=maxi(most,g.painting.burn_visuals.states[actor].get("presented_sites",[]).size())
	check(most>=3,"Three or more distinct flame outbursts visibly attached at once")
	print("Visible fire material pixels ",tagged," sparks ",g.painting.burn_visuals.sparks.size())
	var path:=ProjectSettings.globalize_path("res://.godot/burning-enemies-game.png")
	check(root.get_texture().get_image().save_png(path)==OK,"Actual in-game capture saved")
	print("Finished actual in-game capture: ",path)

	# Reuse the same actual light compositor and compare one free-standing
	# radiating source against a static 200-radius brazier at identical
	# height, position and tick. No actors/fixtures alter the sampled patch.
	Burn.clear(g)
	for actor in g.enemies:Burn.clear(actor)
	g.enemies.clear()
	g.painting.burn_visuals.sparks.clear()
	g._process(0.)
	await process_frame
	await RenderingServer.frame_post_draw
	var source:Vector2=g.player+Vector2(70,-24)
	var lamps:=PackedVector4Array([Vector4(source.x,source.y-Burn.EMITTER_HEIGHT,Burn.BRAZIER_RADIUS,Burn.EMITTER_HEIGHT)])
	var grounds:=PackedVector3Array([Vector3(source.x,source.y,-1.)])
	lamps.resize(8)
	grounds.resize(8)
	g.light.set_shader_parameter("fixtures",lamps)
	g.light.set_shader_parameter("fixture_grounds",grounds)
	g.light.set_shader_parameter("fixture_count",1)
	g.light.set_shader_parameter("campfire_fixture",-1)
	await process_frame
	await RenderingServer.frame_post_draw
	var stationary:Image=g.lit.get_texture().get_image()
	var moving:=PackedVector4Array([Vector4(source.x,source.y,Burn.EMITTER_HEIGHT,0.)])
	moving.resize(25)
	g.light.set_shader_parameter("fixture_count",0)
	g.light.set_shader_parameter("dynamic_fixture_count",1)
	g.light.set_shader_parameter("dynamic_fixture_lights",moving)
	await process_frame
	await RenderingServer.frame_post_draw
	var mobile:Image=g.lit.get_texture().get_image()
	check(stationary.get_data()==mobile.get_data(),"Dynamic burning source exactly matches brazier light in actual compositor")
	g.light.set_shader_parameter("dynamic_fixture_count",0)
	await process_frame
	await RenderingServer.frame_post_draw
	var dark:Image=g.lit.get_texture().get_image()
	check(dark.get_data()!=mobile.get_data(),"Actual dynamic fixture visibly brightens environment")
