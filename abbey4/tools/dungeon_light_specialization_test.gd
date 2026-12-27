extends SceneTree
# Original full shader and indoor-only specialization, same live
# materials/uniforms, same full native dimensions and visible lights.
const Burn=preload("res://burn_status.gd")
const Original=preload("res://lantern.gdshader")
const Indoor=preload("res://expedition/dungeon_light_shader.gd")
const Outdoor=preload("res://expedition/wilderness_light_shader.gd")
var failures:=0
var checks:=0
var old_shader:Shader
var new_shader:Shader
var output:String
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
	await RenderingServer.frame_post_draw
func freeze(stage,clear_actors:=true)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.paused=false;stage.mouse_in_window=false
	# World HUD cues are composited inside lit, *after* the actual
	# illumination shader. Their independent real-frame aim fade would
	# otherwise change a 36-pixel ring while only the scene is frozen.
	# Disable the cue nodes, rather than masking pixels in comparisons.
	stage.hud.set_process(false)
	for cue:Node2D in [stage.hud.reticle,stage.hud.markers,stage.hud.loot_cues]:cue.hide()
	if clear_actors:stage.enemies.clear()
	stage.settings.global_light=0.;stage.settings.brightness=1.;stage.settings.distance=16.;stage.clock=2.3;stage.direction=Vector2.RIGHT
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
func measure(stage)->Array[float]:
	var time:Array[float]=[]
	for i in 6:
		var start:=Time.get_ticks_usec()
		await process_frame;await RenderingServer.frame_post_draw
		stage.lit.get_texture().get_image()
		time.append(float(Time.get_ticks_usec()-start)*.001)
	return time
func capture(stage)->Array:
	await frames(3)
	return [stage.lit.get_texture().get_image(),stage.world_buffer.get_texture().get_image(),stage.surface_buffer.get_texture().get_image()]
func model(stage,kind:String,at:Vector2):
	var d=stage.Devil.new();stage._configure_enemy(d,kind);d.pos=stage._resolve(at,d.radius);d.mode="walk";d.stride=2.;stage.enemies.append(d);return d
func compare(stage,label:String,timing:=false)->PackedByteArray:
	stage._process(0.)
	await frames()
	var values:=params(stage.light);var all_equal:=true;var ref:Array=[]
	check(values.get("perspective",false) and values.get("local_wall_cover",false) and not values.get("outdoor_scene",false) and is_zero_approx(float(values.get("outdoor_daylight",0.))),"Actual projected indoor invariant: "+label)
	var before:Array[float]=[];var after:Array[float]=[]
	# The first old-old control and the adjacent new-new control must
	# both match, not only the last saved pair. Four timed swaps retain
	# the previous old-new-new-old ordering and balanced timing samples.
	var sequence:=[true,true,false,false,true]
	for index in sequence.size():
		var old:bool=sequence[index]
		apply(stage.light,old_shader if old else new_shader,values)
		var images:=await capture(stage)
		if ref.is_empty():ref=images
		var exact:Array[bool]=[]
		for i in 3:
			exact.append(images[i].get_data()==ref[i].get_data())
			all_equal=all_equal and exact[i]
			# Retain each permutation in full, even on failure.
			if index==0 or index==2:images[i].save_png(output.path_join(label+"-"+str(index)+"-"+("old" if old else "new")+"-"+str(i)+".png"))
		print("PERM ",label," ",index," old ",old," exact lit/pigment/material ",exact)
		if timing and index>0:
			var sample:=await measure(stage)
			if old:before.append_array(sample)
			else:after.append_array(sample)
	if timing:
		before.sort();after.sort()
		print("PAIRED ",label," median ",before[6],"/",after[6]," p95 ",before[11],"/",after[11])
	if label.contains("fade"):
		var material:Image=ref[2]
		var rgba:=material.get_data();var size:=material.get_size()
		var inset:=Vector2i(Vector2(size)*(1.-float(values.get("span",.5)))*.5)
		var fading:=0
		var passage:PackedFloat32Array=values.get("passage_opacity",PackedFloat32Array())
		var tree:PackedFloat32Array=values.get("tree_opacity",PackedFloat32Array())
		for y in range(inset.y,size.y-inset.y):
			for x in range(inset.x,size.x-inset.x):
				var base:=(y*size.x+x)*4
				var g:=int(rgba[base+1]);var b:=int(rgba[base+2])
				var span_id:=roundi(float(g)*32./255.)-27
				var tree_id:=b-20+24*floori(float(g)/128.)
				if label.begins_with("dungeon") and span_id>=0 and span_id<passage.size() and (b>237 or absf(float(b)/255.-.18)<.004) and passage[span_id]<.999:fading+=1
				elif label.begins_with("forest") and b>=20 and b<44 and tree_id>=28 and tree_id<tree.size() and tree[tree_id]<.999:fading+=1
		check(fading>20,"Actual visible foreground material invokes the second physical layer (%s: %d texels)"%[label,fading])
	if label.begins_with("diagonal"):
		var slot:int=stage.diagonal_walls.keys()[0]
		var rgba:PackedByteArray=ref[2].get_data();var size:Vector2i=ref[2].get_size()
		var inset:=Vector2i(Vector2(size)*(1.-float(values.get("span",.5)))*.5)
		var visible:=0
		for y in range(inset.y,size.y-inset.y):
			for x in range(inset.x,size.x-inset.x):
				var base:=(y*size.x+x)*4
				if rgba[base+2]>237 and roundi(float(rgba[base+1])*32./255.)-1==slot:visible+=1
		check(visible>20,"Actual visible diagonal projected material texels (%s): %d"%[label,visible])
	check(all_equal and values.size()>20 and ref[0].get_size()==Vector2i(1280,720) and ref[1].get_size()==ref[0].get_size() and ref[2].get_size()==ref[0].get_size(),"Three actual native buffers byte-identical across old-old-new-new-old: "+label)
	apply(stage.light,new_shader,values);await frames()
	return ref[0].get_data()
func run()->void:
	if DisplayServer.get_name()=="headless":quit(1);return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	old_shader=Original
	var source_hash:=Original.code.sha256_text()
	new_shader=Indoor.specialize(Original)
	check(new_shader!=Original and new_shader==Indoor.specialize(Original) and new_shader!=Outdoor.specialize(Original),"Independent cached indoor shader, no duplicate variants or mutation of original")
	var profile:bool="--profile" in OS.get_cmdline_user_args()
	output=OS.get_temp_dir().path_join("kg-dungeon-specialization");DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://game_flow.tscn");await frames();var flow=current_scene;flow.open_destination("expedition");await frames();var demo=flow.active
	demo.store.directory="user://dungeon-specialization-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false);demo._enter_floor(0,"entry");await frames()
	var stage=demo.stage;freeze(stage)
	check(stage.light.shader==new_shader,"Actual ordinary dungeon uses the cached indoor shader")
	stage.inventory.body.left_arm="torch";stage.inventory.set_condition("torch",1.);stage.player=stage.plan.rooms[0]
	model(stage,"penitent",stage.player+Vector2(70,0));model(stage,"drake",stage.player+Vector2(-80,-40));var small=model(stage,"small_demon",stage.player+Vector2(20,66));Burn.ignite(small)
	for y in range(-14,15,2):stage.painting.paving._mark(stage.player+Vector2(32.,50.+y),30.,2.,Color("64171b",.88))
	stage.painting.paving.queue_redraw()
	stage.throwables._shatter("water_bottle",stage.player+Vector2(-30,60));stage.throwables._shatter("flame_flask",stage.player+Vector2(75,45))
	stage.placed_lights=PackedVector2Array([stage.player+Vector2(105,30),stage.player+Vector2(-100,-45)])
	stage.throwables._shatter("poison_flask",stage.player+Vector2(30,-45))
	stage.incense.emit_burst(stage.player+Vector2(0,35),"incense")
	demo.run.minutes=720.;var day:=await compare(stage,"roof-actors-blood-water-fire",profile)
	var day_roof:float=stage.light.get_shader_parameter("roof_daylight")
	demo.run.minutes=0.;var night:=await compare(stage,"night-actors-blood-water-fire")
	check(day!=night and day_roof>0. and is_zero_approx(float(stage.light.get_shader_parameter("roof_daylight"))),"Real roof daylight and night are visibly distinct, not blank comparisons")
	var extra_count:int=stage.light.get_shader_parameter("extra_count")
	stage.light.set_shader_parameter("extra_count",0)
	await frames()
	check(extra_count>=2 and stage.lit.get_texture().get_image().get_data()!=night,"Actual additional lamps contribute to the wet night scene")
	stage._process(0.)
	# Actual projected passage receiver must use the under-pass and both
	# physical layer shading iterations.
	if stage.plan.arches.is_empty():check(false,"Seeded dungeon has an actual projected passage")
	else:
		var gap:Rect2=stage.plan.arches[0]
		stage.player=stage._resolve_player(gap.get_center())
		stage._update_cover(0.)
		var op:PackedFloat32Array=stage.light.get_shader_parameter("passage_opacity")
		check(op.size()>0 and op[0]<.999 and stage.painting.underpasses.size()>0,"Actual dungeon passage underpasses actively fade")
		await compare(stage,"dungeon-real-passage-fade",profile)

	stage.inventory.body.left_arm="";stage.inventory.body.right_arm="";stage.throwables.zones.clear();stage.enemies.clear()
	stage.placed_lights=PackedVector2Array()
	stage.floor_state.lit_fixtures.clear();stage._sync_fixtures()
	await compare(stage,"dark-touch")
	# The diagnostic touch uniform remains mutable even though the
	# production floor enables it. Prove the negative control through the
	# specialized shader with identical current scene uniforms.
	check(bool(stage.light.get_shader_parameter("dungeon_touch_enabled")),"Live dungeon touch enabled after no carried source")
	# Existing generated wall fixture and the no-carried-lamp light path.
	var fixture:Dictionary=stage.plan.fixtures[0]
	stage.light_fixture(fixture);stage.player=stage._resolve_player(fixture.position+Vector2(10,45));await compare(stage,"only-wall-fixture")
	# The real seed-42 upper floor contains a generated oriented wall.
	# Render both sides with an opposing light; do not compare a synthetic
	# collider or a diagonal wall that lies outside the visible crop.
	check(not stage.diagonal_walls.is_empty(),"Seeded actual floor contains an oriented masonry receiver")
	if not stage.diagonal_walls.is_empty():
		var slot:int=stage.diagonal_walls.keys()[0]
		var form:Vector4=stage.diagonal_walls[slot]
		var center:Vector2=stage.walls[slot].get_center()
		var across:=Vector2(-form.y,form.x)
		stage.inventory.body.left_arm="torch";stage.inventory.set_condition("torch",1.)
		stage.placed_lights=PackedVector2Array([center-across*56.,center+across*56.])
		stage.player=stage._resolve_player(center+across*80.);stage.direction=-across
		await compare(stage,"diagonal-near")
		stage.player=stage._resolve_player(center-across*80.);stage.direction=across
		await compare(stage,"diagonal-far")
	# A deeper dry floor has no roof fissure source; retain the exact
	# authored paving/weathered normals and the real skeleton/actor shadows.
	demo._enter_floor(4,"entry");await frames();stage=demo.stage;freeze(stage)
	check(stage.light.shader==new_shader and stage.roof_fissures.is_empty(),"Deeper dry floor uses the same indoor specialization without roof apertures")
	stage.player=stage.plan.rooms[0];stage.inventory.body.left_arm="lantern";stage.inventory.set_condition("lantern",1.)
	model(stage,"skeleton",stage.player+Vector2(68,0));model(stage,"bandit",stage.player+Vector2(-62,24))
	await compare(stage,"middle-dry-floor-lantern",profile)
	# Real 3x Basilisk receiver, shaft and boss-room fixtures after
	# leaving wilderness, with the original authored actors still alive.
	demo._enter_floor(9,"entry");await frames();stage=demo.stage;freeze(stage,false)
	stage.floor_state.boss_intro_seen=true;stage.boss_intro_elapsed=-1.;stage.player=stage._resolve_player(Vector2(580,-1440))
	stage.settings.distance=46.;stage.zoom_distance=-1.;stage._set_distance(1.)
	stage._update_roof_daylight();stage._process(0.)
	check(int(stage.light.get_shader_parameter("actor_shadow_large_mask"))!=0 and stage.is_boss_one(),"Actual boss render uses its native threefold registered receiver")
	await compare(stage,"boss-ossuary-light",profile)
	var wild=preload("res://expedition/wilderness_layout.gd")
	var encounter:Dictionary={"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(640,320),"return_zoom":1,"wildlife_pool_v2":true,"outdoor_props_v3":true,"state":wild.state()}
	demo._enter_wilderness(encounter,"entry");await frames();stage=demo.stage;freeze(stage)
	check(stage.light.shader==Outdoor.specialize(Original) and stage.light.shader!=new_shader,"Actual outdoor stage retains its independent existing shader resource")
	change_scene_to_file("res://abbey.tscn");await frames();stage=current_scene;freeze(stage)
	check(stage.light.shader==Original and Original.resource_path=="res://lantern.gdshader" and Original.code.sha256_text()==source_hash,"Actual flat arena and original full shader path/source remain unchanged")
	print("Dungeon specialization audit: ",checks," checks, ",failures," failures")
	quit(failures)
