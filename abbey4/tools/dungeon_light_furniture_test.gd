extends SceneTree
const Layout=preload("res://expedition/layout.gd")
const Lights=preload("res://expedition/dungeon_light_furniture.gd")
const Art=preload("res://dungeon_prop_art.gd")
const Kind=preload("res://enemy_kind.gd")
const Roof=preload("res://roof_fissures.gd")
const Bandits=preload("res://bandit_enemy.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)
func _initialize()->void:run.call_deferred()

func _validate_plan(seed:int,depth:int)->void:
	var plan:=Layout.generate(seed,depth,true,false,true,true,true,true,true,true,true)
	if plan.is_empty():check(false,"missing source plan");return
	var untouched:=plan.duplicate(true)
	var legacy:=plan.duplicate(true)
	Lights.apply(legacy,{},seed,depth)
	check(legacy==untouched,"No changes to legacy generated plan")
	var state:Dictionary={"dungeon_lights_camps_v1":true}
	Lights.apply(plan,state,seed,depth)
	var replay:=untouched.duplicate(true)
	Lights.apply(replay,state,seed,depth)
	check(plan==replay,"Replayed private plan identical")
	check(plan.fixtures.size()<8 and plan.fixtures.size()>(1 if depth<3 else 0),"Fixed shader slot ceiling")
	var camps:Array=plan.fixtures.filter(func(lamp):return lamp.kind=="campfire")
	if depth<3:
		check(camps.size()>=2,"Two extra hearths on upper floor "+str([seed,depth,camps.size()]))
		var bandits:Array=plan.enemies.filter(func(e):return e.has("camp_site"))
		check(bandits.size()>=2,"Bandits gathered near camp "+str([seed,depth,bandits.size()]))
		for source:Dictionary in bandits:
			check(source.camp_site.distance_to(source.position)>45. and source.camp_site.distance_to(source.position)<83.,"Camp bandit ground anchor")
		check(plan.fixtures.size()>=6,"Upper floor dense fixtures")
		check(camps.any(func(c):return c.cooking),"Upper floor includes cooking hearth")
		check(bandits.any(func(e):return e.camp_pose=="SitLute"),"At least one seated lute performer")
	elif depth<6:check(plan.fixtures.size()<=4 and camps.is_empty(),"Middle sparse fixtures")
	else:check(plan.fixtures.size()<=2 and camps.is_empty(),"Deep sparse fixtures")
	var occupancy:=plan.duplicate()
	occupancy.rocks=plan.rocks.duplicate()
	for spawn:Dictionary in plan.enemies:occupancy.rocks.append(Vector3(spawn.position.x,spawn.position.y,Kind.clearance(spawn.sprite)))
	check(Layout._prop_routes_ok(plan,Layout.route_grid(plan),Layout.route_grid(occupancy)),"All routes with actor occupancy")
	check(Layout._player_prop_routes_ok(plan,Layout.player_route_grid(plan)),"Actual player padded navigation")
	check(Roof.places(plan,seed,depth,Layout.bounds_for(plan)).size()==(3-depth if depth<3 else 0),"Fissures fade with depth")
	print("seed ",seed," depth ",depth+1," fixtures ",plan.fixtures.map(func(l):return l.kind)," camp bandits ",plan.enemies.filter(func(e):return e.has("camp_site")).size())

func shot(stage,name:String)->void:
	if DisplayServer.get_name()=="headless":return
	stage.paused=false;stage._process(0.)
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var folder:=OS.get_temp_dir().path_join("knightgame-light-furniture")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join(name+".png"))

func run()->void:
	if not "--runtime-only" in OS.get_cmdline_user_args():
		var seeds:Array=[42,7,130,991]+(range(20) if "--stress" in OS.get_cmdline_user_args() else [])
		for seed:int in seeds:
			for d in Layout.PROCEDURAL_FLOOR_COUNT:_validate_plan(seed,d)
		check(Art.load_atlases(),"fixture native paired atlases load")
		for kind:String in Art.LIGHT_KINDS:
			for h in 8:
				var prop:={"kind":kind,"heading":h}
				var cell:=Art.cell(prop)
				var ink:=Art.atlas_image(prop).get_region(cell)
				var material:=Art.atlas_image(prop,true).get_region(cell)
				var different:=0
				for y in ink.get_height():
					for x in ink.get_width():
						if ink.get_pixel(x,y).a!=material.get_pixel(x,y).a:different+=1
				check(different==0 and ink.get_used_rect().has_area(),"Fixture pigment/material exact "+kind+str(h))
	if "--matrix-only" in OS.get_cmdline_user_args():
		print("Dungeon light furniture audit: ",checks," checks, ",failures," failures");quit(failures);return
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo=current_scene.active
	demo.store.directory="user://light_furniture_"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	await process_frame
	var stage=demo.stage
	if not demo._in_floor():check(false,"actual entry");quit(failures);return
	stage.set_physics_process(false);stage.set_process(false);demo.set_process(false)
	check(stage.plan.get("dungeon_lights_camps_v1",false),"Runtime default selects new light plan")
	var camps:Array=stage.plan.fixtures.filter(func(f):return f.kind=="campfire")
	check(camps.size()==2,"Runtime bandit camp fixtures")
	var camp_foes:Array=[]
	for foe in stage.enemies:
		if foe.creature=="bandit" and foe.bandit_data.get("camp_wait",false):camp_foes.append(foe)
	check(camp_foes.size()>=2,"Calm bandits spawned in native rest pose")
	if not camp_foes.is_empty():
		var brigand=camp_foes[0]
		var at:Vector2=brigand.bandit_data.camp_site
		stage.player=stage._resolve_player(at+Vector2(70,80))
		stage.inventory.body.right_arm="";stage.inventory.body.left_arm=""
		stage._process(0.)
		check(Bandits.light_item(brigand).is_empty() and stage._wake_camp_bandit(brigand),"Calm bandits stay at fires in darkness")
		var pose:=Bandits.pose(brigand,0.)
		check(pose.clip in ["Sit","SitLute","Idle"],"Camp uses existing authentic native poses")
		await shot(stage,"bandit-camp")
		stage.inventory.body.right_arm="torch";stage.inventory.set_condition("torch",1.)
		stage.player=stage._resolve_player(brigand.pos+Vector2(26.,0.))
		stage._process(0.)
		check(not stage._wake_camp_bandit(brigand) and not brigand.bandit_data.camp_wait,"Lit direct encounter wakes fire group")
		var same_id:String=brigand.bandit_data.camp_id
		for other in camp_foes:
			if other.bandit_data.camp_id==same_id:
				check(not other.bandit_data.camp_wait,"Campsite alarm reaches companions")
		check(camp_foes.any(func(b):return b.bandit_data.camp_id==same_id and Bandits.light_item(b)!=""),"Alarm reveals at least one real finite carried light")
		await shot(stage,"bandit-awake")
	for fixture:Dictionary in stage.plan.fixtures:
		if fixture.kind in Art.LIGHT_KINDS:
			stage.player=stage._resolve_player(Vector2(fixture.position)+Vector2(46,45))
			stage.throwables._shatter("flame_flask",stage._fixture_ground(fixture))
			check(stage.floor_state.lit_fixtures.has(fixture.id),"Flask ignites all real "+fixture.kind+" wicks at once")
			stage.throwables.zones.clear()
			await shot(stage,fixture.kind)
	stage.floor_state.fire=true
	for fixture:Dictionary in stage.plan.fixtures:stage.floor_state.lit_fixtures[fixture.id]=true
	stage._sync_fixtures()
	check(int(stage.light.get_shader_parameter("fixture_count"))==stage.plan.fixtures.size()+1,"Every lit fixture plus player camp bound")
	var powers:PackedFloat32Array=stage.light.get_shader_parameter("fixture_extra_power")
	for i in stage.plan.fixtures.size():
		var fixture:Dictionary=stage.plan.fixtures[i]
		check(absf(powers[i]-maxf(0.,float(fixture.get("power",1.))-1.))<.001,"Proportional power "+fixture.kind)
	var props:Array=stage.plan.props.filter(func(p):return p.kind in Lights.BURNING_VESSELS)
	check(not props.is_empty(),"Fire vessel available on upper level")
	if not props.is_empty():
		var vessel:Dictionary=props[0]
		var lamp:Dictionary=stage.plan.fixtures.filter(func(f):return f.id==vessel.fixture_id)[0]
		var old_count:int=int(stage.light.get_shader_parameter("fixture_count"))
		check(stage.break_prop(vessel),"Destroy real fire vessel")
		check(not stage.fixture_active(lamp) and not stage.floor_state.lit_fixtures.has(lamp.id),"Broken fire vessel does not emit fixed light")
		check(int(stage.light.get_shader_parameter("fixture_count"))==old_count-1,"Fixed slot freed on vessel destruction")
		check(stage.throwables.zones.any(func(zone):return zone.id=="flame_flask" and zone.position==vessel.position),"Persistent spilled flame patch")
		stage.player=stage._resolve_player(vessel.position+Vector2(45,52))
		await shot(stage,"spilled-fire")
		stage.snapshot();demo.checkpoint();demo._enter_floor(0,"resume")
		await process_frame
		check(demo.stage.floor_state.broken.has(vessel.id) and not demo.stage.fixture_active(lamp),"Destroyed fixture remains destroyed after reload")
	print("Dungeon light furniture audit: ",checks," checks, ",failures," failures")
	quit(failures)
