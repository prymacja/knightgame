extends SceneTree
# Independent two-call reference and current bounded shader loop.
# Optional --baseline=<historical file> verifies reconstructed bytes;
# optional --profile measures paired frozen frames without a CI threshold.
# Both shaders receive the exact same live stage uniforms.
const Burn=preload("res://burn_status.gd")
var failures:=0
var checks:=0
var old_shader:Shader
var new_shader:Shader
var output: String
# Historical two-call fragment kept as an independent test-only oracle.
const REFERENCE_FRAGMENT="""void fragment() {
	vec2 RES = 1./TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV*RES);
	vec2 uv = (px+.5)/RES;
	vec2 world = camera+px*2.+1.;
	// Far zoom shows more black pixels. Skip their relief, visibility
	// samples and specular work without discarding the injury overlay.
	vec2 lamp_gap=world-player+vec2(0.,24.);
	vec2 bone_gap=world-regent;
	bool near_bones=abs(bone_gap.x)<350. && bone_gap.y> -565. && bone_gap.y<138.;
	// Flat arena lights only keep a fragment out of the expensive dark-pixel
	// path when their finite falloff can reach it. A 512-unit conservative
	// bound includes the largest flickered hand-light range plus projected
	// wall/material receiver offsets. Expedition wall projection can fold a
	// distant screen pixel back toward the virtual eye, so retain its original
	// all-fragment treatment there.
	bool near_fixture=false;
	bool near_roof=false;
	// The conservative dark-pixel path is used only by the flat
	// renderer. Perspective receivers may fold toward the virtual eye.
	if (!perspective) {
		near_fixture=extra_count>0 && (outdoor_scene || outdoor_daylight>0.);
		if (extra_count>0 && !near_fixture) {
			for (int i=0;i<extra_count && !near_fixture;i++) {
				near_fixture=distance(world,extra_lamps[i])<512.;
			}
		}
		for (int i=0; i<fixture_count && !near_fixture; i++) {
			near_fixture=distance(world,fixtures[i].xy)<fixtures[i].z+64.;
		}
		for (int i=0;i<dynamic_fixture_count && !near_fixture;i++) {
			vec4 source=dynamic_fixture_lights[i];
			near_fixture=distance(world,source.xy-vec2(0.,source.z))<264.;
		}
		for(int i=0;i<throwable_fire_count && !near_fixture;i++) {
			if (throwable_fire_power[i]<=.00001) continue;
			vec4 source=throwable_fire_lights[i];
			near_fixture=distance(world,source.xy-vec2(0.,source.z))<424.;
		}
		// Roof openings remain visible at far zoom even outside the carried light.
		if (roof_daylight>0.) { for (int i=0;i<3 && i<roof_count && !near_roof;i++) {
			vec4 aperture=roof_fissures[i];
			vec2 gap=world-aperture.xy;
			near_roof=length(gap)<roof_light_radius+64. || gap.y<0.;
		} }
	}
	// Only the zoom crop and its filter border are displayed. The
	// perspective branch now skips all flat-renderer light-list work.
	if ((perspective && any(greaterThan(abs(uv-.5),vec2(span*.5)+3./RES))) ||
			(!perspective && global_light<=0. && !highlight_enemies && !show_exit_path && !near_fixture && !near_bones && !near_roof && dot(lamp_gap,lamp_gap)>420.*420. && distance(world,fire)>180.
			&& injury<=0. && eruption_time<=0. && !(aetherial_visible && aetherial_contour(surface_at(uv).b)))) {
		COLOR=vec4(0.,0.,0.,1.);
	} else {
		vec2 h=vec2(TEXTURE_PIXEL_SIZE.x,0.), v=vec2(0.,TEXTURE_PIXEL_SIZE.y);
		vec3 result=shade(texture(TEXTURE,uv).rgb,
			texture(TEXTURE,uv-h).rgb-texture(TEXTURE,uv+h).rgb,
			texture(TEXTURE,uv-v).rgb-texture(TEXTURE,uv+v).rgb,material_map,uv,TEXTURE_PIXEL_SIZE,world,lamp_gap);
		vec3 tag=surface_at(uv);
		int span_id=int(round(tag.g*32.))-1-FIRST_LINTEL;
		float cover_opacity=1.;
		if (perspective && span_id>=0 && span_id<5 && (tag.b>.93 || abs(tag.b-.18)<.004)) {
			cover_opacity=passage_opacity[span_id];
		}
		// Tree ownership is encoded exactly as solid props. The full
		// tree silhouette and the under-view are lit independently first.
		if (outdoor_scene || outdoor_daylight>0.) {
			int tree_tag=int(round(tag.b*255.))-20;
			int tree_index=tree_tag+24*int(floor(round(tag.g*255.)/128.));
			if (tree_tag>=0 && tree_tag<24 && tree_index>=28 && tree_index<solid_prop_count && tree_index<48) {
				cover_opacity=tree_opacity[tree_index];
			}
		}
		// SHARE the one under-surface shading branch: compatibility GL
		// drivers inline the entire lighting function at each call site.
		if (cover_opacity<.999) {
			vec3 below=shade(texture(under_color,uv).rgb,
				texture(under_color,uv-h).rgb-texture(under_color,uv+h).rgb,
				texture(under_color,uv-v).rgb-texture(under_color,uv+v).rgb,under_material,uv,TEXTURE_PIXEL_SIZE,world,lamp_gap);
			result=mix(below,result,cover_opacity);
		}
		COLOR=vec4(result,1.);
	}
}
"""
func reference_code(code:String)->String:
	var new_sig:="vec3 shade(vec3 paper, vec3 dx, vec3 dy, vec3 mat, vec3 mat_left, vec3 mat_right, vec3 mat_up, vec3 mat_down, vec2 uv, vec2 world, vec2 lamp_gap) {"
	var old_sig:="vec3 shade(vec3 paper, vec3 dx, vec3 dy, sampler2D tags, vec2 uv, vec2 pixel_size, vec2 world, vec2 lamp_gap) {\n\tvec3 mat = texture(tags,uv).rgb;"
	var new_depth:="float depth_at(vec3 adjacent, vec3 center, bool rock) {"
	var old_depth:="float depth_at(sampler2D tags,vec2 uv, vec3 center, bool rock) {\n\tvec3 adjacent = texture(tags,uv).rgb;"
	var contour:="if (aetherial_visible && aetherial_contour(mat.b)) return vec3(float(mat.b<.35));"
	assert(code.count(new_sig)==1 and code.count(new_depth)==1 and code.count(contour)==1)
	var old:=code.replace(new_sig,old_sig).replace(new_depth,old_depth)
	old=old.replace(contour,contour+"\n\tvec2 h = vec2(pixel_size.x,0.), v = vec2(0.,pixel_size.y);")
	old=old.replace("depth_at(mat_left,mat,rock)-depth_at(mat_right,mat,rock)","depth_at(tags,uv-h,mat,rock)-depth_at(tags,uv+h,mat,rock)")
	old=old.replace("depth_at(mat_up,mat,rock)-depth_at(mat_down,mat,rock)","depth_at(tags,uv-v,mat,rock)-depth_at(tags,uv+v,mat,rock)")
	assert(old.count("void fragment() {")==1)
	return old.left(old.find("void fragment() {"))+REFERENCE_FRAGMENT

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
	for field:Dictionary in material.shader.get_shader_uniform_list():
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
func compare(stage,label:String,timing:=false)->void:
	stage._process(0.)
	await frames()
	var values:=params(stage.light);var all_equal:=true;var ref:Array=[]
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
	check(all_equal and values.size()>20 and ref[0].get_size()==Vector2i(1280,720) and ref[1].get_size()==ref[0].get_size() and ref[2].get_size()==ref[0].get_size(),"Three actual native buffers byte-identical across old-old-new-new-old: "+label)
	apply(stage.light,new_shader,values);await frames()
func run()->void:
	if DisplayServer.get_name()=="headless":quit(1);return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED);Engine.max_fps=0
	var path:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--baseline="):path=arg.trim_prefix("--baseline=")
	new_shader=load("res://lantern.gdshader")
	var reference:=reference_code(new_shader.code)
	if not path.is_empty():
		check(reference==FileAccess.get_file_as_string(path),"Generated test-only oracle is byte-identical to the actual historical shader")
	old_shader=Shader.new();old_shader.code=reference
	var profile:bool="--profile" in OS.get_cmdline_user_args()
	output=OS.get_temp_dir().path_join("kg-transition-shader");DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://game_flow.tscn");await frames();var flow=current_scene;flow.open_destination("expedition");await frames();var demo=flow.active
	demo.store.directory="user://zero-lobes-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false);demo._enter_floor(0,"entry");await frames()
	var stage=demo.stage;freeze(stage)
	stage.inventory.body.left_arm="torch";stage.inventory.set_condition("torch",1.);stage.player=stage.plan.rooms[0]
	model(stage,"penitent",stage.player+Vector2(70,0));model(stage,"drake",stage.player+Vector2(-80,-40));var small=model(stage,"small_demon",stage.player+Vector2(20,66));Burn.ignite(small)
	for y in range(-14,15,2):stage.painting.paving._mark(stage.player+Vector2(32.,50.+y),30.,2.,Color("64171b",.88))
	stage.painting.paving.queue_redraw()
	stage.throwables._shatter("water_bottle",stage.player+Vector2(-30,60));stage.throwables._shatter("flame_flask",stage.player+Vector2(75,45))
	demo.run.minutes=720.;await compare(stage,"roof-actors-blood-water-fire",profile)
	demo.run.minutes=0.;await compare(stage,"night-actors-blood-water-fire")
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
	stage.floor_state.lit_fixtures.clear();stage._sync_fixtures();await compare(stage,"dark-touch")
	# Existing generated wall fixture and the no-carried-lamp light path.
	var fixture:Dictionary=stage.plan.fixtures[0]
	stage.light_fixture(fixture);stage.player=stage._resolve_player(fixture.position+Vector2(10,45));await compare(stage,"only-wall-fixture")
	var wild=preload("res://expedition/wilderness_layout.gd")
	var encounter:Dictionary={"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(640,320),"return_zoom":1,"wildlife_pool_v2":true,"outdoor_props_v3":true,"state":wild.state()}
	demo._enter_wilderness(encounter,"entry");await frames();stage=demo.stage;freeze(stage);stage.player=stage.plan.bounds.get_center();stage.inventory.body.left_arm="torch";stage.inventory.set_condition("torch",1.)
	model(stage,"wolf",stage.player+Vector2(75,0));model(stage,"bandit",stage.player+Vector2(-70,-30));demo.run.minutes=720.;await compare(stage,"forest-sun")
	demo.run.minutes=0.;await compare(stage,"forest-night-lamp")
	if not stage.plan.trees.is_empty():
		var tree:Dictionary=stage.plan.trees[0]
		stage.player=stage._resolve_player(tree.position-Vector2(0,38));stage._update_cover(1.)
		var op:PackedFloat32Array=stage.light.get_shader_parameter("tree_opacity")
		check(Array(op).any(func(v):return v<.999),"Actual forest tree underpasses actively fade")
		await compare(stage,"forest-night-fade",profile)
	# Real 3x Basilisk receiver, shaft and boss-room fixtures after
	# leaving wilderness, with the original authored actors still alive.
	demo._enter_floor(9,"entry");await frames();stage=demo.stage;freeze(stage,false)
	stage.floor_state.boss_intro_seen=true;stage.boss_intro_elapsed=-1.;stage.player=stage._resolve_player(Vector2(580,-1440))
	stage.settings.distance=46.;stage.zoom_distance=-1.;stage._set_distance(1.)
	stage._update_roof_daylight();stage._process(0.)
	check(int(stage.light.get_shader_parameter("actor_shadow_large_mask"))!=0 and stage.is_boss_one(),"Actual boss render uses its native threefold registered receiver")
	await compare(stage,"boss-ossuary-light")
	change_scene_to_file("res://abbey.tscn");await frames();stage=current_scene;freeze(stage);stage.player=Vector2(824,-850);model(stage,"penitent",stage.player+Vector2(80,0));await compare(stage,"flat-arena")
	print("Transition shade audit: ",checks," checks, ",failures," failures")
	quit(failures)
