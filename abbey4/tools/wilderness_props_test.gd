extends SceneTree
const S=preload("res://expedition/wilderness_props.gd")
const L=preload("res://expedition/wilderness_layout.gd")
const Trees=preload("res://expedition/wilderness_art.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var variants:Array=[]
	for family in ["fallen","wagon","stump","boulder","grain"]:
		var ids:=S.names(family)
		check(ids.size()=={"fallen":10,"wagon":4,"stump":5,"boulder":4,"grain":1}[family],family+" complete model registry")
		variants.append_array(ids)
	var poses:=0
	for id:String in variants:
		var info:=S.atlas(id)
		if info.is_empty():check(false,id+" atlas");continue
		var m:Dictionary=info.meta
		var color:Image=info.color.get_image()
		var spec:Image=info.spec.get_image()
		var ok:=true
		var all_hashes:Dictionary={}
		for heading in m.directions:
			var p:Dictionary={"position":Vector2(800,100),"heading":heading,"kind":id}
			var r:=Rect2i(S.source(p))
			var c:=color.get_region(r);var s:=spec.get_region(r)
			var used:=c.get_used_rect()
			ok=ok and used.has_area() and used.position.x>0 and used.position.y>0 and used.end.x<c.get_width() and used.end.y<c.get_height()
			for y in c.get_height():
				for x in c.get_width():
					ok=ok and is_equal_approx(c.get_pixel(x,y).a,s.get_pixel(x,y).a)
			all_hashes[hash(c.get_data())]=true
			var caps:=S.capsules(p)
			ok=ok and S.root(p)==p.position and not caps.is_empty()
			var cloud:=S.solar_shadow(p,12,Trees.sun_vector(12))
			ok=ok and cloud.image.get_used_rect().has_area()
			var a:Vector2=caps[0].a
			var b:Vector2=caps[0].b
			ok=ok and S.segment_distance(caps[0],a,b)<.01
			poses+=1
		check(ok and all_hashes.size()==m.directions,id+" aligned pigment/material, pivot, distinct headings, geometric shadow")
		var volume:=S.night_volume({"kind":id,"position":Vector2.ZERO,"heading":0})
		check(volume.row[0]>0 and volume.row[0]<=32,id+" bounded night geometry")
	check(poses==121+int(S.meta("grain_sacks").directions),"Complete native prop views")
	var counts:Dictionary={}
	var layout_ok:=true
	for seed in 64:
		for terrain in ["forest","plains","road"]:
			var data:Dictionary={"seed":seed,"terrain":terrain,"approach":Vector2.from_angle(seed*TAU/8.),"wildlife_pool_v2":true}
			var legacy:=L.generate(data)
			data.outdoor_props_v3=true
			var prior:=L.generate(data)
			layout_ok=layout_ok and prior.scenery.all(func(p):return p.kind not in ["grain_sacks","wagon_hay","wagon_grain"])
			data.outdoor_props_v4=true
			var plan:=L.generate(data)
			var props:Array=plan.scenery
			plan.erase("scenery")
			layout_ok=layout_ok and plan==legacy and props==L.generate(data).scenery and props.size()<=6 and props.size()>0
			for i in props.size():
				var p:Dictionary=props[i]
				counts[p.kind]=true
				for cap:Dictionary in S.capsules(p):
					for foe:Dictionary in plan.enemies:
						layout_ok=layout_ok and S.segment_distance(cap,plan.entry,foe.position)>=float(cap.r)+L.CLEAR_CORRIDOR-.1
	check(layout_ok,"192 deterministic layouts preserve old placements and direct combat corridors")
	check(counts.size()==variants.size(),"Across seeds every new prop variant appears")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://scenery-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	var preview:=DisplayServer.get_name()!="headless"
	var temp:=OS.get_environment("TEMP")
	var out:=(temp if not temp.is_empty() else OS.get_user_data_dir()).path_join("kg-props-preview")
	if preview:DirAccess.make_dir_recursive_absolute(out)
	var fixtures:Array=[{"terrain":"forest","seed":42},{"terrain":"plains","seed":42},{"terrain":"road","seed":42}]
	# Capture each cargo asset in a naturally generated, not hand-placed, road encounter.
	for kind in ["grain_sacks","wagon_hay","wagon_grain"]:
		for seed in 64:
			var candidate:=L.generate({"seed":seed,"terrain":"road","approach":Vector2.RIGHT,"wildlife_pool_v2":true,"outdoor_props_v3":true,"outdoor_props_v4":true})
			if candidate.scenery.any(func(p):return p.kind==kind):
				fixtures.append({"terrain":"road","seed":seed})
				break
	check(fixtures.size()==6,"All three cargo variants appear in generated road fixtures")
	for fixture:Dictionary in fixtures:
		var terrain:String=fixture.terrain
		var data:Dictionary={"seed":fixture.seed,"terrain":terrain,"approach":Vector2.RIGHT,"wildlife_pool_v2":true,"outdoor_props_v3":true,"outdoor_props_v4":true,"state":L.state(),"return_position":Vector2.ZERO,"return_zoom":1}
		demo.run.minutes=720.
		demo._enter_wilderness(data,"entry")
		await process_frame
		var stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		var scenery:Array=stage.plan.scenery
		check(not scenery.is_empty() and not stage.scenery_capsules.is_empty(),terrain+" real generated scenery")
		var ok:=true
		for c:Dictionary in stage.scenery_capsules:
			var at:Vector2=(c.a+c.b)*.5
			var resolved:Vector2=stage._resolve(at,11.)
			ok=ok and stage.scenery_capsules.all(func(other):return S.distance_to(other,resolved)>=float(other.r)+10.98)
			ok=ok and not stage._clear_path(at-Vector2(20,0),at+Vector2(20,0),11.)
		check(ok,terrain+" movement and segment collision")
		check(stage.enemies.all(func(e):return stage._clear_path(stage.plan.entry,e.pos,e.radius)),terrain+" clear real enemy spawn paths")
		var base:Image=Trees.shadow_texture().get_image()
		var extended:Image=stage.scenery_shadow_data.get_image()
		check(extended.get_height()==base.get_height()+scenery.size() and extended.get_region(Rect2i(Vector2i.ZERO,base.get_size())).get_data()==base.get_data(),terrain+" original lighting rows byte identical")
		var registered:PackedInt32Array=stage.light.get_shader_parameter("solid_prop_kinds")
		var valid_rows:=true
		for j in scenery.size():valid_rows=valid_rows and registered[stage.SCENERY_FIRST_SLOT+j]==base.get_height()+j
		check(valid_rows,terrain+" new owner slots bind real night blockers")
		if preview:
			stage.settings.distance=16.
			stage.zoom_distance=-1.
			stage._set_distance(1.)
			stage.mouse_in_window=false
			for i in scenery.size():
				var p:Dictionary=scenery[i]
				stage.player=stage._resolve(p.position+Vector2(0,68),11.)
				stage._process(0.)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var root_pos:=S.root(p)
				check(stage.painting.outdoor_shadow_records.any(func(r):return r.key is Array and r.key==["outdoor_scenery",p.kind,p.heading] and r.foot==root_pos),terrain+" "+p.kind+" production shadow aligned")
				root.get_texture().get_image().save_png(out.path_join(terrain+"_"+str(fixture.seed)+"_"+p.kind+".png"))
		var saved:=scenery.duplicate(true)
		check(demo.checkpoint(),"Checkpoint "+terrain)
		demo._resume_slot(demo.run.slot)
		await process_frame
		check(demo.stage.plan.scenery==saved,terrain+" exact scenery regenerated on resume")
	print("Wilderness props audit: ",checks," checks, ",failures," failures")
	quit(failures)
