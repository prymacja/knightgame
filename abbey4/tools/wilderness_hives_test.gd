extends SceneTree
const Land=preload("res://expedition/wilderness_layout.gd")
const Hive=preload("res://expedition/wilderness_hives.gd")
const Scenery=preload("res://expedition/wilderness_props.gd")
const Trees=preload("res://expedition/wilderness_art.gd")
const Inventory=preload("res://equipment_data.gd")
const Icons=preload("res://item_icons.gd")
const Blade=preload("res://blade.gd")
const Bees=preload("res://bee_swarm.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()

func hit_hive(stage,hive:Dictionary)->bool:
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm=""
	stage.inventory.set_condition("sword",1.,false)
	stage.guard=false
	for h in 12:
		var axis:=Vector2.from_angle(h*TAU/12.)
		for distance:float in [30.,42.,54.,66.,78.,90.]:
			var origin:Vector2=hive.position-axis*distance
			if not stage._actor_position_clear(origin,11.) or not stage._clear_path(origin,hive.position):continue
			stage.player=origin
			stage.direction=origin.direction_to(hive.position);stage.hold_direction=stage.direction
			for phase:float in [.85,.70,.58,.46,.32,.20]:
				stage.swing_id+=1
				stage.swing_duration=Blade.attack_duration("sword",false)
				stage.swing=Blade.release_time("sword")*phase
				stage.attack_pose_hold=true;stage.swing_alt=false;stage.cut=0
				stage.strike_condition_id=stage.swing_id
				stage.strike_condition_weapon="sword"
				stage.strike_condition_factor=stage.inventory.weapon_multiplier("sword")
				stage.painting.trace_headless()
				if not Hive.overlaps(stage.painting,hive):continue
				stage._sweep()
				if not stage.hive_active(hive):
					stage.swing=0.;stage.attack_pose_hold=false;return true
	stage.swing=0.;stage.attack_pose_hold=false;return false

func capture(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.settings.distance=16.
	stage.zoom_distance=-1.
	stage._set_distance(1.)
	stage.mouse_in_window=false
	stage._process(0.)
	stage.painting.queue_redraw()
	for _i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var temp:=OS.get_environment("TEMP")
	if temp.is_empty():temp=OS.get_user_data_dir()
	root.get_texture().get_image().save_png(temp.path_join(name))

func run()->void:
	var art:=Hive.art()
	check(not art.is_empty(),"Hive paired native artwork loaded")
	if art.is_empty():quit(1);return
	var spec:Image=art.spec.get_image();var alpha:=true
	for y in art.image.get_height():
		for x in art.image.get_width():alpha=alpha and art.image.get_pixel(x,y).a==spec.get_pixel(x,y).a
	check(alpha and art.image.get_used_rect().has_area(),"Hive material alpha exact")
	var small:=Hive.art(true)
	var paired:=not small.is_empty()
	if paired:
		var m:Image=small.spec.get_image()
		for y in small.image.get_height():
			for x in small.image.get_width():paired=paired and small.image.get_pixel(x,y).a==m.get_pixel(x,y).a
	check(paired and small.used.size.x<art.used.size.x and small.used.size.y<art.used.size.y and small.used.size.x>=art.used.size.x*.5,"Standing hive is smaller at native pitch with exact paired material alpha")
	var icon:=Icons.new().icon("honeycomb")
	check(Inventory.MATERIALS.has("honeycomb") and Inventory.stackable("honeycomb") and icon!=null and icon.get_size()==Vector2(32,32),"Honeycomb is a native stackable crafting ingredient")
	var hosts:Dictionary={}
	var fixtures:Dictionary={}
	var total:=0
	var valid:=true
	for seed in 180:
		for terrain in ["forest","plains","road"]:
			var v:Dictionary={"seed":seed,"terrain":terrain,"approach":Vector2.RIGHT,"wildlife_pool_v2":true,"wildlife_coats_v3":true,"outdoor_props_v3":true,"outdoor_props_v4":true}
			var legacy:=Land.generate(v)
			v.outdoor_hives_v1=true
			var plan:=Land.generate(v)
			var hives:Array=plan.hives
			var old:=plan.duplicate();old.erase("hives")
			valid=valid and old==legacy and hives==Land.generate(v).hives and hives.size()<=2 and hives.size()+plan.enemies.size()<=12
			for hive:Dictionary in hives:
				total+=1
				hosts[hive.host]=int(hosts.get(hive.host,0))+1
				valid=valid and Hive._ground_clear(plan,hive.position,11.) and hive.loot=={"honeycomb":1}
				if hive.host=="tree":
					var host:Dictionary=plan.trees[hive.host_index]
					var t:=Trees.tree(int(host.species));var r:=Trees.tree_rect(host)
					var p:=Vector2i((hive.attach-r.position)*.5)
					valid=valid and Rect2i(Vector2i.ZERO,t.image.get_size()).has_point(p) and t.image.get_pixelv(p).a>.5
				else:
					var host:Dictionary=plan.scenery[hive.host_index]
					var r:=Scenery.rect(host);var a:=Scenery.atlas(host.kind)
					var p:=Vector2i((hive.attach-r.position)*.5)+Vector2i(Scenery.source(host).position)
					valid=valid and str(host.kind).begins_with("fallen_") and a.color.get_image().get_pixelv(p).a>.5
				var score:float=Vector2(hive.position).distance_squared_to(Rect2(plan.bounds).get_center())
				if not fixtures.has(hive.host) or score<float(fixtures[hive.host].score):fixtures[hive.host]={"encounter":v.duplicate(true),"id":hive.id,"score":score}
	check(valid,"All 540 versioned layouts preserve old geometry, real host attachment, open loot ground and enemy cap")
	check(hosts.has("tree") and hosts.has("fallen") and total<540,"Rare hives reach both standing and fallen hosts")
	print("Wild hive samples ",total," / 540; ",hosts)
	if fixtures.size()!=2:quit(failures+1);return
	change_scene_to_file("res://game_flow.tscn")
	await process_frame;await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://wild-hive-audit"
	demo.seed_text="42";demo._start_run();await process_frame
	for host in ["tree","fallen"]:
		var data:Dictionary=fixtures[host].encounter.duplicate(true)
		data.merge({"state":Land.state(),"return_position":Vector2.ZERO,"return_zoom":1},true)
		demo.run.minutes=720.
		demo._enter_wilderness(data,"entry")
		await process_frame
		var stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		var hive:Dictionary=stage.plan.hives.filter(func(h):return h.id==fixtures[host].id)[0]
		var count:int=stage.enemies.size()
		var points:=Hive.buzz_points(hive,0.)
		var moves:=Hive.buzz_points(hive,.75)!=points
		var on_grid:=true
		for p:Vector2 in points:on_grid=on_grid and p==p.snapped(Vector2.ONE*2.) and p.distance_to(Hive.rect(hive).get_center())<90.
		check(points.size()>=4 and points.size()<=7 and moves and on_grid and points==Hive.buzz_points(hive,0.),host+" passive buzzing uses bounded moving native pixels without extra actors")
		var own:=Hive.solar(hive,stage.solar_slot(),stage.solar_vector())
		check(not own.is_empty() and Hive.shadow_foot(hive)==Hive.rect(hive).position+Vector2(Hive.hive_art(hive).base)*2.,host+" reduced or original model retains matching shadow anchor")
		stage.player=stage._resolve(hive.position+Vector2(32,42),11.)
		stage.direction=Vector2.UP
		await capture(stage,"hive-"+host+"-before.png")
		if DisplayServer.get_name()!="headless":check(stage.painting.outdoor_shadow_records.any(func(r):return r.key is Array and r.key==["hive",hive.id] and r.foot==Hive.shadow_foot(hive)),host+" actual anchored model shadow")
		check(stage.hive_active(hive) and not stage.dropped_loot().any(func(r):return r.id==hive.id),host+" intact hive has no loot or bee")
		check(hit_hive(stage,hive),host+" genuine native weapon sweep destroys attached hive")
		check(stage.enemies.size()==count+1 and stage.enemies[-1].creature=="bee_swarm" and stage.enemies[-1].tactic=="angry" and not stage.hive_active(hive) and not stage.is_calm(),host+" creates one hostile bee cloud")
		if stage.hive_active(hive):continue
		check(stage._actor_position_clear(stage.enemies[-1].pos,stage.enemies[-1].radius),host+" spawned cloud is clear of solid scenery")
		check(stage.dropped_loot().any(func(r):return r.id==hive.id and r.loot=={"honeycomb":1}) and not stage.break_hive(hive),host+" one loot marker and no repeat release")
		stage.player=stage._resolve(hive.position+Vector2(32,38),11.)
		await capture(stage,"hive-"+host+"-released.png")
		if DisplayServer.get_name()!="headless":check(not stage.painting.outdoor_shadow_records.any(func(r):return r.key is Array and r.key==["hive",hive.id]),host+" destruction removes hive shadow")
		check(demo.checkpoint(),host+" checkpoint")
		demo._resume_slot(demo.run.slot);await process_frame
		stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
		check(stage.enemies.size()==count+1 and stage.actor_by_id["bees_"+hive.id].tactic=="angry" and not stage.hive_active(hive) and stage.dropped_loot().any(func(r):return r.id==hive.id),host+" re-entry preserves hive destruction, swarm and unclaimed honeycomb")
		var before:int=demo.inventory.materials.get("honeycomb",0)
		stage.player=stage._resolve(hive.position+Vector2(0,14),11.)
		check(demo.open_cache(hive) and demo.inventory.materials.get("honeycomb",0)==before+1 and not demo.open_cache(hive),host+" pickup grants exactly one honeycomb")
		var bee_id:String="bees_"+hive.id
		var bee=stage.actor_by_id[bee_id]
		# Save a partially spent threat; both counters are independent of
		# enemy HP/cooldown and must not reset when a run is resumed.
		bee.bee_lifetime=3.25;bee.bee_stings=2
		stage.inventory.add_to_backpack("beekeeper_hat")
		stage.inventory.move("beekeeper_hat","head")
		check(demo.checkpoint(),host+" partial lifetime checkpoint")
		var saved:Dictionary=demo.store.load_slot(demo.run.slot).encounter.state.enemies[bee_id]
		check(is_equal_approx(float(saved.bee_lifetime),3.25) and int(saved.bee_stings)==2,host+" serialized partial threat counters exact")
		demo._resume_slot(demo.run.slot)
		stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
		await process_frame
		bee=stage.actor_by_id[bee_id]
		check(is_equal_approx(bee.bee_lifetime,3.25) and bee.bee_stings==2,host+" re-entry preserves remaining pursuit and stings")
		bee.bee_lifetime=.035
		for i in 4:stage._devil(bee,1./60.)
		check(bee.mode==Bees.DISPERSE and bee.hp>0. and not stage.is_calm() and not stage.exit_reachable(),host+" fading is still present until finished")
		for i in 55:stage._devil(bee,1./60.)
		var saved_timer:float=bee.timer
		var saved_direction:Vector2=bee.strike
		check(demo.checkpoint(),host+" mid-fade checkpoint")
		var saved_fade:Dictionary=demo.store.load_slot(demo.run.slot).encounter.state.enemies[bee_id]
		check(saved_fade.mode==Bees.DISPERSE and is_equal_approx(float(saved_fade.timer),saved_timer) and saved_fade.strike==saved_direction,host+" serialized mid-fade state exact")
		demo._resume_slot(demo.run.slot)
		stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
		await process_frame
		bee=stage.actor_by_id[bee_id]
		check(bee.mode==Bees.DISPERSE and is_equal_approx(bee.timer,saved_timer) and bee.strike==saved_direction and bee.bee_stings==2,host+" exact partial fade and retreat survives resume")
		# Fading cloud cannot become a solid obstacle for a dismount.
		for other in stage.enemies:
			if other!=bee:other.hp=0.;other.mode="dead"
		check(stage._foot_actor_clear(bee.pos),host+" a dispersing cloud does not obstruct dismount placement")
		# Isolate the last remaining cloud in this disposable encounter.
		for other in stage.enemies:
			if other!=bee:other.hp=0.;other.mode="dead"
		if DisplayServer.get_name()!="headless":
			demo.run.minutes=720.;stage.injury=0.;stage.hp=100
			stage.player=stage._resolve(bee.pos-Vector2(48,0),11.)
			await capture(stage,"hive-"+host+"-dispersing.png")
			check(stage.painting.outdoor_shadow_records.any(func(r):return Vector2(r.foot).distance_to(bee.pos)<3. and r.has("opacity") and is_equal_approx(float(r.opacity),Bees.opacity(bee))),host+" actual outdoor native sun-shadow draw uses exact fade opacity")
		var before_gold:int=demo.inventory.gold
		for i in ceili(Bees.FADE_SECONDS*60.)+1:stage._devil(bee,1./60.)
		check(bee.hp==0. and bee.mode=="dead" and stage.is_calm() and stage.exit_reachable() and not stage.floor_state.corpses.has("corpse_"+bee_id) and demo.inventory.gold==before_gold,host+" natural dispersal ends combat without corpse or reward")
		if DisplayServer.get_name()!="headless":
			await capture(stage,"hive-"+host+"-dispersed.png")
			check(not stage.painting.enemy_poses.has(bee) and not stage.painting.outdoor_shadow_records.any(func(r):return r.has("opacity")),host+" no faded native actor or residual outdoor sun shadow")
		check(demo.checkpoint(),host+" final dispersed state checkpoint")
		demo._resume_slot(demo.run.slot);await process_frame
		stage=demo.stage;stage.set_physics_process(false);stage.set_process(false)
		check(not stage.actor_by_id.has(bee_id) and stage.is_calm() and not stage.floor_state.corpses.has("corpse_"+bee_id) and not stage.corpse_sites.has(bee_id),host+" no resurrected swarm, duplicate honeycomb or corpse scent on re-entry")
	demo._enter_floor(0,"entry");await process_frame
	var floor=demo.stage;floor.set_physics_process(false);floor.set_process(false)
	floor.spawn_random("bee_swarm",true)
	var cloud=floor.enemies[-1]
	var cloud_id:String=floor.actor_by_id.find_key(cloud)
	check(cloud.creature=="bee_swarm" and not cloud_id.is_empty(),"Upper-floor debug cloud registered")
	cloud.bee_lifetime=.001
	for i in ceili(Bees.FADE_SECONDS*60.)+3:floor._devil(cloud,1./60.)
	check(cloud.hp==0. and not floor.corpse_sites.has(cloud_id) and not floor.floor_state.corpses.has("corpse_"+cloud_id),"Upper-floor dispersal creates no Stinky death site or corpse")
	check(demo.checkpoint(),"Upper floor dispersed state checkpoint")
	demo._resume_slot(demo.run.slot);await process_frame
	floor=demo.stage;floor.set_physics_process(false);floor.set_process(false)
	check(not floor.actor_by_id.has(cloud_id) and not floor.corpse_sites.has(cloud_id) and not floor.floor_state.corpses.has("corpse_"+cloud_id),"Upper-floor resume does not reconstruct a corpse from dispersal ledger")
	print("Wilderness hive audit: ",checks," checks, ",failures," failures")
	quit(failures)
