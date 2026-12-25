extends SceneTree
const L=preload("res://expedition/wilderness_layout.gd")
const S=preload("res://expedition/wilderness_props.gd")
const P=preload("res://expedition/wildlife_pool.gd")
const H=preload("res://expedition/wilderness_hives.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func plan_data(terrain:String,seed_value:int)->Dictionary:
	return {"seed":seed_value,"terrain":terrain,"approach":Vector2.from_angle(seed_value*TAU/8.),"wildlife_pool_v2":true,"wildlife_coats_v3":true,"regional_encounter_v5":true,"regional_props_v6":true,"regional_theme":P.regional_theme(seed_value,terrain),"outdoor_props_v3":true,"outdoor_props_v4":true,"outdoor_hives_v1":true,"state":L.state(),"return_position":Vector2.ZERO,"return_zoom":1}
func family_counts(plan:Dictionary)->Dictionary:
	var c={"wagon":0,"grain":0,"fallen":0,"stump":0,"boulder":0,"trees":0,"cut_stump":0,"supply":plan.props.size(),"hives":plan.hives.size()}
	for tree:Dictionary in plan.trees:
		if tree.species==L.STUMP:c.cut_stump+=1
		else:c.trees+=1
	for p:Dictionary in plan.scenery:
		var family:String=str(p.kind).split("_")[0]
		c[family]+=1
	return c
func run()->void:
	var fixtures:Dictionary={}
	var variants:Dictionary={}
	for terrain:String in ["road","plains","forest"]:
		var n:=600
		var c:Dictionary={}
		var any:Dictionary={}
		var valid:=true
		var distinct:=true
		var paths:=true
		var hives_ok:=true
		for seed_value in n:
			var data:=plan_data(terrain,seed_value)
			var a:=L.generate(data)
			var counts:=family_counts(a)
			for k:String in counts:
				c[k]=int(c.get(k,0))+int(counts[k])
				if counts[k]>0:any[k]=int(any.get(k,0))+1
			valid=valid and a.trees.size()<=20 and a.rocks.size()<=6 and a.breakables.size()==2 and a.scenery.size()<=S.MAX_SCENERY and a.props.size()<=1 and a.walls.is_empty() and a.containers.is_empty() and a.props.all(func(p):return p.kind in ["crate","barrel"] and p.loot.is_empty())
			valid=valid and ((counts.wagon==0 and counts.grain==0 and counts.supply==0 and counts.trees>=15 and counts.fallen>=1 and counts.stump>=1) if terrain=="forest" else counts.trees in range(2,6))
			if seed_value%29==0:
				distinct=distinct and a==L.generate(data)
			for p:Dictionary in a.scenery:
				if str(p.kind).begins_with("wagon"):variants[p.kind]=int(variants.get(p.kind,0))+1
				for cap:Dictionary in S.capsules(p):
					for e:Dictionary in a.enemies:
						paths=paths and S.segment_distance(cap,a.entry,e.position)>=float(cap.r)+L.CLEAR_CORRIDOR-.1
			for hive:Dictionary in a.hives:
				hives_ok=hives_ok and (hive.host=="tree" and a.trees[hive.host_index].species<L.STUMP or hive.host=="fallen" and str(a.scenery[hive.host_index].kind).begins_with("fallen_")) and H._ground_clear(a,hive.position,12.)
			if not fixtures.has(terrain) and (counts.wagon>0 and counts.grain>0 and counts.supply>0 if terrain=="road" else counts.boulder>=2 and counts.wagon==0 if terrain=="plains" else counts.fallen>=2 and counts.stump>=1 and counts.cut_stump>0):fixtures[terrain]=data
		print(terrain," total ",c," scene frequencies ",any)
		check(valid and distinct,terrain+" 600 deterministic actual plans comply with bounds, allowlist and empty supplies")
		check(paths and hives_ok,terrain+" all scenery preserves combat corridors and valid attached/accessible hives")
		match terrain:
			"road":check(any.wagon in range(390,481) and any.grain in range(245,356) and any.supply in range(340,441) and any.fallen<55 and any.stump<40 and any.cut_stump<40,"Roadside trade cargo common, forest objects very rare")
			"plains":check(any.wagon in range(5,35) and any.grain<50 and c.boulder>850 and any.fallen<125 and any.stump<100,"Plains larger boulders common, trade cargo very rare")
			"forest":check(not any.has("wagon") and not any.has("grain") and not any.has("supply") and c.fallen>1100 and c.stump>780 and c.trees>9500,"Forest natural timber dominates; no carts, cargo or furniture")
	check(variants.size()==4 and variants.wagon>variants.wagon_ruined and variants.wagon_ruined>variants.wagon_hay and variants.wagon_hay>variants.wagon_grain,"Weighted wagon versions preserve all existing silhouettes")
	check(fixtures.size()==3,"Representative natural fixtures exist in all regions")
	if fixtures.size()!=3:quit(failures+1);return
	change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
	current_scene.open_destination("expedition");await process_frame
	var demo=current_scene.active
	demo.store.directory="user://regional-props-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();await process_frame
	demo.set_process(false)
	var preview:=DisplayServer.get_name()!="headless"
	var out:=OS.get_temp_dir().path_join("knight-regional-props")
	DirAccess.make_dir_recursive_absolute(out)
	for terrain:String in ["road","plains","forest"]:
		var data:Dictionary=fixtures[terrain]
		demo.run.minutes=720.
		demo._enter_wilderness(data,"entry");await process_frame;await process_frame
		var stage=demo.stage
		stage.set_process(false);stage.set_physics_process(false)
		var saved:Dictionary=stage.plan.duplicate(true)
		check(stage.enemies.all(func(e):return stage._clear_path(stage.plan.entry,e.pos,e.radius)) and stage.plan.scenery==L.generate(data).scenery,terrain+" actual game loads same regional scenery and walkable paths")
		var registered:PackedInt32Array=stage.light.get_shader_parameter("solid_prop_kinds")
		var owner_ok:=true
		for i in stage.plan.scenery.size():owner_ok=owner_ok and registered[stage.SCENERY_FIRST_SLOT+i]>0
		for i in stage.plan.trees.size():owner_ok=owner_ok and registered[stage.tree_slots[i]]>0
		check(owner_ok,terrain+" actual native shadow owner slots remain valid")
		if preview:
			stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
			stage.player=stage._resolve(stage.plan.bounds.get_center(),11.)
			stage.mouse_in_window=false;stage._process(0.);stage.painting.queue_redraw()
			await process_frame;await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join(terrain+"-wide.png"))
			for i in mini(3,stage.plan.scenery.size()):
				var prop:Dictionary=stage.plan.scenery[i]
				stage.player=stage._resolve(prop.position+Vector2(0,68),11.);stage._process(0.);stage.painting.queue_redraw()
				await process_frame;await process_frame;await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join(terrain+"-"+prop.kind+".png"))
		if terrain=="road":
			var prop:Dictionary=stage.plan.props[0]
			check(prop.loot.is_empty() and stage.prop_active(prop) and stage.break_prop(prop) and not stage.prop_active(prop),"Actual rolled roadside cargo shatters with no additional loot")
		check(demo.checkpoint(),terrain+" checkpoint succeeds")
		demo._restore_location();await process_frame;await process_frame
		var resumed=demo.stage
		check(resumed.plan.trees==saved.trees and resumed.plan.rocks==saved.rocks and resumed.plan.scenery==saved.scenery and resumed.plan.hives==saved.hives and resumed.plan.props==saved.props and (terrain!="road" or resumed.floor_state.broken.has(saved.props[0].id)),terrain+" resume preserves exact scenery, hive hosts, cargo ID and break state")
	print("Regional props audit: ",checks," checks, ",failures," failures. Screenshots in ",out)
	quit(failures)
