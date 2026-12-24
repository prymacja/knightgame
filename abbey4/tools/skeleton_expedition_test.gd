extends SceneTree
const Bones=preload("res://skeleton_enemy.gd")
const Layout=preload("res://expedition/layout.gd")
const Corpse=preload("res://expedition/corpse_loot.gd")
const Gear=preload("res://equipment_data.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",what)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,name)
func coverage(model)->bool:
	return model.pixels.get_used_rect()==model.relief.get_used_rect() and model.pixels.get_used_rect().has_area()
func run()->void:
	var swords:=0
	var helmets:=0
	var full:=0
	var compatible:=true
	var seed_guard:=-1
	var seed_unshielded:=-1
	for value in 256:
		var data:=Bones.roll(value,4)
		compatible=compatible and data==Bones.roll(value,4) and data.look.skeleton
		swords+=int(data.weapon=="sword")
		helmets+=int(data.look.head!="")
		full+=int(data.look.chest!="")
		if seed_guard<0 and data.shield!="" and data.weapon=="sword" and data.look.chest=="":seed_guard=value
		if seed_unshielded<0 and data.shield=="":seed_unshielded=value
		for id in data.gear:
			compatible=compatible and Gear.ITEMS.has(id) and (not Gear.CONDITION_KIND.has(id) or data.condition.get(id,1.)<.50)
	check(compatible,"Deterministic compatible poor equipment")
	check(swords>160 and helmets>120 and full<22,"Poor distribution favors swords and helmets over plate")
	check(seed_guard>=0 and seed_unshielded>=0,"Shield-bearing and shieldless skeletons both possible")
	var loot:=Bones.fallen(42,7)
	check(loot==Bones.fallen(42,7) and loot.loot.gold>=20 and loot.loot.keys().size()>=2,"Fallen-warrior riches deterministic")
	for id in loot.loot:
		check(id=="gold" or Gear.ITEMS.has(id),"Real jewelry catalog ID")
	# The isolated test explicitly versions the existing rare remains spot.
	# In integrated main enemy_tiers_v2 is supplied by the actual generator.
	var found:={}
	for value in range(12):
		var plan:=Layout.generate(value,6,true,false,true,true,true,true,true)
		if plan.is_empty():continue
		if not plan.props.any(func(prop):return prop.kind=="explorer_remains"):continue
		plan.enemy_tiers_v2=true
		var state:Dictionary={"loot_rules_v2":true}
		Layout.apply_loot_rules(plan,state,value,6)
		for prop in plan.props:
			if prop.kind=="explorer_remains":
				found=prop
				break
		if not found.is_empty():break
	check(not found.is_empty() and found.has("fallen_warrior"),"Rare actual deep remains spot converts on new enemy tier")
	if not found.is_empty():
		check(found.loot.gold>=20 and found.loot_v2,"Fallen remains own richer deterministic ledger")
		var tex:=Bones.remains_texture(found.fallen_warrior)
		check(tex.get_image().get_used_rect().size.y<28,"Selected equipment and bones collapsed on native ground")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://skeleton-gauntlet-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(4)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	stage.enemies.clear()
	stage.actor_by_id.clear()
	stage.spawn_random("skeleton",true)
	check(stage.enemies.size()==1,"Actual expedition debug spawn")
	var d=stage.enemies[0]
	check(Bones.modular(d) and d.skeleton_data.look.skeleton,"Expedition uses modular skeleton not fixed sheet")
	Bones.setup(d,seed_guard,4)
	d.mode="dormant"
	d.strike=Vector2.LEFT
	var visible_pose:=Bones.pose(d,stage.clock,d.strike)
	check(visible_pose.clip=="Reanimate" and visible_pose.frame==0,"Dormant heap ready to assemble")
	stage._devil(d,.02)
	check(d.mode=="reanimate","Near knight triggers assembly")
	d.timer=.7
	var assembled= Bones.render(d,stage.clock,Vector2.LEFT)
	check(coverage(assembled),"Reassembly uses modular pigment and relief")
	stage._devil(d,.71)
	check(d.mode=="idle","Assembly finishes into idle")
	var profile:=Bones.profile(d)
	d.mode="recover";d.timer=.001
	stage._devil(d,.02)
	check(d.mode=="guard","Shield-equipped skeleton guards after attack")
	d.timer=.25
	check(stage._skeleton_blocks(d,d.pos+d.strike*10.) and not stage._skeleton_blocks(d,d.pos-d.strike*10.),"Only frontal shield guard absorbs hit")
	var amount:float=d.skeleton_data.condition[Bones.shield(d)]
	stage.apply_follower_hit(d,d.pos+d.strike*10.,-d.strike,"sword",0)
	check(d.skeleton_data.condition[Bones.shield(d)]<amount,"Actual shield condition pays guard")
	stage._bind_actor_shadows()
	var shapes:PackedInt32Array=stage.light.get_shader_parameter("actor_shadow_pose")
	check(shapes[0]<=-14,"Articulated bone-specific shadow, not cylinder")
	for h in 8:
		d.strike=Vector2.from_angle(h*TAU/8.)
		for mode in ["idle","walk","wind","recover","guard","reanimate"]:
			d.mode=mode;d.timer=.2
			var model=Bones.render(d,stage.clock,d.strike)
			check(coverage(model),"Modular actual pigment/spec %s/%d"%[mode,h])
	d.mode="guard";d.strike=stage.player.direction_to(d.pos)*-1.;d.timer=.25
	stage.inventory.add_to_backpack("torch")
	stage.inventory.body.left_arm="torch"
	stage.inventory.set_condition("torch",1.)
	stage.direction=stage.player.direction_to(d.pos)
	stage.settings.global_light=.45
	stage.settings.brightness=1.
	stage.paused=false
	stage._process(0.)
	await capture("skeleton-gauntlet-guard-finished.png")
	var gear_snapshot:Dictionary=d.skeleton_data.duplicate(true)
	var id:String=stage.actor_by_id.keys()[0]
	stage.snapshot()
	check(stage.floor_state.enemies[id].skeleton_data==gear_snapshot,"Exact outfit and abuse persisted in checkpoint")
	var source:Dictionary=stage.enemy_source_by_id[id].duplicate(true)
	source.skeleton_data=d.skeleton_data.duplicate(true)
	var drop:=Corpse.record(source,d.pos,Vector2.RIGHT,42,4)
	check(drop.loot==Bones.loot_from(gear_snapshot).loot and drop.condition==Bones.loot_from(gear_snapshot).condition,"Corpse loot only actual equipment and condition")
	Bones.setup(d,seed_unshielded,4)
	d.mode="guard";d.timer=.2;d.strike=Vector2.RIGHT
	check(not stage._skeleton_blocks(d,d.pos+Vector2.RIGHT*10.),"No magical invisible shield")
	if not found.is_empty():
		var prop:Dictionary=found.duplicate(true)
		prop.position=stage.player+Vector2(35.,5.)
		prop.id="test_fallen_warrior"
		stage.plan.props.append(prop)
		stage.painting.queue_redraw()
		stage._process(0.)
		await capture("skeleton-gauntlet-remains-finished.png")
	print("Skeleton expedition audit ",checks," checks, ",failures," failures")
	quit(failures)
