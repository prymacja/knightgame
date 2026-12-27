extends SceneTree
const Wild=preload("res://expedition/wilderness_layout.gd")
const Art=preload("res://expedition/wilderness_art.gd")
const Original=preload("res://lantern.gdshader")
const Special=preload("res://expedition/wilderness_light_shader.gd")
const Indoor=preload("res://expedition/dungeon_light_shader.gd")
var checks:=0
var failures:=0
var output:=OS.get_temp_dir().path_join("kg-outdoor-light-specialization")
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.paused=false;stage.mouse_in_window=false
	stage.hud.set_process(false)
	for cue:Node2D in [stage.hud.reticle,stage.hud.markers,stage.hud.loot_cues]:cue.hide()
	stage.settings.global_light=0.;stage.settings.brightness=1.;stage.settings.distance=50.;stage.clock=2.3;stage.direction=Vector2.RIGHT
	stage.zoom_distance=-1.;stage._set_distance(1.)
func params(material:ShaderMaterial)->Dictionary:
	var result:Dictionary={}
	for field:Dictionary in Original.get_shader_uniform_list():
		var name:String=field.name;var value:Variant=material.get_shader_parameter(name)
		if value!=null:result[name]=value
	return result
func apply(material:ShaderMaterial,shader:Shader,values:Dictionary)->void:
	material.shader=shader
	for name:String in values:material.set_shader_parameter(name,values[name])
func capture(stage)->Array:
	await frames(3)
	return [stage.lit.get_texture().get_image(),stage.world_buffer.get_texture().get_image(),stage.surface_buffer.get_texture().get_image()]
func model(stage,kind:String,at:Vector2):
	var d=stage.Devil.new();stage._configure_enemy(d,kind);d.pos=stage._resolve(at,d.radius);d.mode="walk";d.stride=2.;stage.enemies.append(d);return d
func compare(stage,label:String)->PackedByteArray:
	stage._process(0.)
	await frames()
	var values:=params(stage.light);var all_equal:=true;var ref:Array=[]
	var sequence:=[Original,Original,Special.specialize(Original),Special.specialize(Original),Original]
	for index in sequence.size():
		apply(stage.light,sequence[index],values)
		var images:=await capture(stage)
		if ref.is_empty():ref=images
		var exact:Array[bool]=[]
		for i in 3:
			exact.append(images[i].get_data()==ref[i].get_data());all_equal=all_equal and exact[i]
			if index==0 or index==2:images[i].save_png(output.path_join(label+"-"+str(index)+"-"+str(i)+".png"))
		print("OUTDOOR ",label," permutation ",index," exact lit/pigment/material ",exact)
	# The actual material crop must contain the features under test;
	# comparing a blank or out-of-frame buffer cannot pass this witness.
	var rgba:PackedByteArray=ref[2].get_data()
	var size:Vector2i=ref[2].get_size()
	var span:float=values.get("span",.5)
	var inset:=Vector2i(Vector2(size)*(1.-span)*.5)
	var actor_pixels:=0;var water_pixels:=0;var prop_pixels:=0
	for y in range(inset.y,size.y-inset.y):
		for x in range(inset.x,size.x-inset.x):
			var b:=rgba[(y*size.x+x)*4+2]
			if b>=147 and b<=234:actor_pixels+=1
			if b==95:water_pixels+=1
			if b>=20 and b<=43:prop_pixels+=1
	check(actor_pixels>20 and water_pixels>20 and prop_pixels>20,"Actual visible native actor/water/scenery pixels: %s (%d/%d/%d)"%[label,actor_pixels,water_pixels,prop_pixels])
	check(values.get("outdoor_scene",false) and values.get("perspective",false) and values.get("local_wall_cover",false) and int(values.get("roof_count",-1))==0,"Exact comparison uses true outdoor/projected, roofless live uniforms: "+label)
	check(all_equal and values.size()>20,"Three actual buffers byte-identical across old-old-new-new-old: "+label)
	apply(stage.light,Special.specialize(Original),values);await frames()
	if label.ends_with("night-torch-extra"):
		stage.light.set_shader_parameter("extra_count",0)
		var disabled:Array=await capture(stage)
		check(int(values.get("extra_count",0))>=2 and disabled[0].get_data()!=ref[0].get_data(),"Actual visible extra lamps change the lit buffer: "+label)
		apply(stage.light,Special.specialize(Original),values);await frames()
	if label.contains("tree-fade"):
		var opacities:PackedFloat32Array=values.get("tree_opacity",PackedFloat32Array())
		check(Array(opacities).any(func(v):return v<.999),"Actual partial tree occlusion/underpass active: "+label)
	return ref[0].get_data()
func run()->void:
	var original_hash:=Original.code.sha256_text()
	var candidate:=Special.specialize(Original)
	check(candidate!=Original and candidate==Special.specialize(Original),"Single shared outdoor shader variant; original resource unchanged")
	if DisplayServer.get_name()!="headless":DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("expedition");await frames();var demo=current_scene.active
	demo.store.directory="user://outdoor-light-audit-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	for terrain:String in ["road","plains","forest"]:
		demo.run.minutes=720.;demo.run.horse_owned=true
		var encounter:Dictionary={"seed":282 if terrain=="forest" else 42,"terrain":terrain,"approach":Vector2.RIGHT,"return_position":Vector2(640,320),"return_zoom":1,"regional_encounter_v5":true,"regional_props_v6":true,"wide_arena_v7":true,"ambient_wildlife_v8":true,"wildlife_coats_v3":true,"outdoor_hives_v1":true,"serpent_groups_v9":true,"state":Wild.state()}
		demo._enter_wilderness(encounter,"entry");await frames();var stage=demo.stage;freeze(stage)
		check(stage.light.shader==candidate and stage.walls.all(func(w):return w.size==Vector2.ZERO and w.position.x < -8000.) and stage.roof_fissures.is_empty(),terrain+" uses specialized shader only with genuine zero-wall, roofless arena")
		if DisplayServer.get_name()=="headless":continue
		stage.player=stage.plan.bounds.get_center();stage.inventory.body.left_arm="torch";stage.inventory.set_condition("torch",1.);stage.inventory.body.right_arm="sword"
		stage.enemies.clear();model(stage,"wolf",stage.player+Vector2(75,0));var dog=model(stage,"dog_black",stage.player+Vector2(-70,-30));stage.ignite_enemy(dog);model(stage,"bandit",stage.player+Vector2(-30,60));model(stage,"winged_snake",stage.player+Vector2(25,-44))
		stage.throwables._shatter("water_bottle",stage.player+Vector2(-38,38));stage.throwables._shatter("flame_flask",stage.player+Vector2(75,45));stage.throwables._shatter("poison_flask",stage.player+Vector2(42,-30))
		stage.placed_lights=PackedVector2Array([stage.player+Vector2(105,30),stage.player+Vector2(-100,-45)])
		for y in range(-10,11,2):stage.painting.paving._mark(stage.player+Vector2(12.,44.+y),30.,2.,Color("64171b",.88))
		stage.painting.paving.queue_redraw();stage.incense.emit_burst(stage.player+Vector2(0,30),"incense")
		var day:=await compare(stage,terrain+"-day-actors-wet-fire-smoke")
		demo.run.minutes=0.;var night:=await compare(stage,terrain+"-night-torch-extra")
		check(day!=night,terrain+" actually changes illumination between day and night")
		if terrain=="forest" and not stage.plan.trees.is_empty():
			# Actual occluding front foliage, parked horse, no held lamp.
			stage.inventory.body.left_arm="";stage.inventory.body.right_arm="";stage.placed_lights=PackedVector2Array();stage.horse_present=false;stage.parked_horse=true
			var tree:Dictionary=stage.plan.trees[0]
			stage.player=stage._resolve_player(tree.position-Vector2(0,38));stage.parked_position=stage._resolve_player(stage.player+Vector2(64,0));stage._update_cover(1.)
			var dark:=await compare(stage,"forest-night-tree-fade-parked-horse")
			demo.run.minutes=1070.;var dusk:=await compare(stage,"forest-dusk-tree-fade-parked-horse")
			check(dark!=dusk,"Actual forest dusk differs visibly from deep night")
	demo._enter_floor(0,"entry");await frames();check(demo.stage.light.shader==Indoor.specialize(Original) and demo.stage.light.shader!=candidate,"Actual projected dungeon selects its independent approved specialization, not outdoor")
	change_scene_to_file("res://abbey.tscn");await frames();check(current_scene.light.shader==Original,"Actual flat arena retains original shader resource")
	check(Original.resource_path=="res://lantern.gdshader" and Original.code.sha256_text()==original_hash,"Original shader path and exact source unchanged throughout switches")
	print("Outdoor specialization audit: ",checks," checks, ",failures," failures");quit(failures)
