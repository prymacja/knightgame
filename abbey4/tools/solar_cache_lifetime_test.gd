extends SceneTree
## Real wilderness renderer under cache pressure. Use actual native solar
## casts and actual first/last shadow submissions at a fixed clock/camera.
const Land=preload("res://expedition/wilderness_layout.gd")
const Trees=preload("res://expedition/wilderness_art.gd")
const Scenery=preload("res://expedition/wilderness_props.gd")
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",label)
func frames()->void:
	await process_frame
	await process_frame
	if graphical:await RenderingServer.frame_post_draw
func capture(stage)->Array:
	stage.painting.queue_redraw();await frames()
	if not graphical:return []
	return [stage.world_buffer.get_texture().get_image().get_data(),stage.surface_buffer.get_texture().get_image().get_data(),stage.lit.get_texture().get_image().get_data()]
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frames();current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://solar-lifetime-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	var data:Dictionary={"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"wildlife_pool_v2":true,"outdoor_props_v3":true,"outdoor_props_v4":true,"state":Land.state(),"return_position":Vector2.ZERO,"return_zoom":1}
	demo.run.minutes=720.;demo._enter_wilderness(data,"entry")
	var stage=demo.stage;stage.set_process(false);stage.set_physics_process(false);await frames()
	stage.player=stage.plan.bounds.get_center();stage.direction=Vector2.RIGHT;stage.mouse_in_window=false;stage.clock=2.;stage.settings.distance=16.;stage.zoom_distance=-1.;stage._set_distance(1.)
	# The HUD marker has its own process clock inside the lit viewport.
	# Keep it fully visible and fixed for full-buffer comparisons.
	stage.hud.set_process(false)
	stage.hud.sword_alpha=1.;stage.hud.guard_alpha=0.;stage.hud.reticle.modulate.a=0.
	stage.hud.markers.queue_redraw();stage.hud.reticle.queue_redraw()
	# One actual foe in camera, real atlas pose, plus hero and authored
	# scenery/tree shadows. No mutation between the paired renders.
	var d=stage.enemies[0];d.pos=stage.player+Vector2(-80.,30.);d.mode="idle";d.velocity=Vector2.ZERO
	stage._process(0.)
	var scene=stage.painting
	if graphical:
		var reference:=await capture(stage)
		var keys:Array=[]
		for r:Dictionary in scene.outdoor_shadow_records:
			if scene.solar_shadow_cache.has(r.key) and r.key not in keys:keys.append(r.key)
		check(keys.size()>=2,"Actual live shadow draw submits at least two distinct cached actor/prop poses")
		if keys.size()<2:quit(1);return
		var first_key=keys[0];var padding:Dictionary=scene.solar_shadow_cache[keys[-1]]
		var first_info:Dictionary=scene.solar_shadow_cache[first_key]
		var first_ref:WeakRef=weakref(first_info.texture)
		scene.solar_shadow_cache.clear();scene.solar_shadow_cache[first_key]=first_info;first_info={}
		# Saturate capacity with historical (non-submitted) entries. Their
		# art is actual native shadow texture but their keys cannot alias
		# any live resource. The earliest live entry is the eviction victim.
		for i in 219:scene.solar_shadow_cache["audit_history_%d"%i]=padding
		var before:int=scene.solar_bake_count
		var stressed:=await capture(stage)
		var after:int=scene.solar_bake_count
		check(scene.solar_shadow_cache.has(first_key) and first_ref.get_ref()!=null,"Already-submitted early shadow remains owned when a later cache miss arrives")
		check(stressed==reference,"Full native pigment, material and lit buffers byte-identical across cache pressure")
		await capture(stage)
		check(scene.solar_bake_count==after and after>before,"Next identical frame performs no avoidable repeat bakes")
		check(scene.solar_shadow_cache.size()==220,"Existing cache depth remains bounded")
		print("Solar pressure first-frame bakes ",after-before,"; repeated bakes ",scene.solar_bake_count-after)
		# Force eviction of every prior cache entry while its raw draw
		# commands are still submitted: the frame itself owns the masks.
		scene.solar_shadow_cache.clear();Trees._sun_shadows.clear();Scenery._shadows.clear()
		await frames()
		check(first_ref.get_ref()!=null,"Frame retains actual submitted texture through external cache eviction")
		var held:Array=[stage.world_buffer.get_texture().get_image().get_data(),stage.surface_buffer.get_texture().get_image().get_data(),stage.lit.get_texture().get_image().get_data()]
		check(held==reference,"No expired raw shadow RID changes the currently submitted frame")
		var rebuilt:=await capture(stage)
		check(first_ref.get_ref()==null and scene.outdoor_shadow_draw_refs.size()==scene.outdoor_shadow_records.size() and rebuilt==reference,"Next draw releases retired masks and replaces them with identical native casts")
		var dir:=OS.get_environment("SOLAR_CACHE_CAPTURE_DIR")
		if not dir.is_empty():
			DirAccess.make_dir_recursive_absolute(dir)
			for pair:Array in [["pigment",stage.world_buffer],["material",stage.surface_buffer],["lit",stage.lit]]:pair[1].get_texture().get_image().save_png(dir.path_join(pair[0]+".png"))
	# Tree/scenery static caches are shared across encounters/clock slots.
	# Fill them to capacity using distinct historical keys and native art;
	# a repeated active hit should survive one future-slot prewarm miss.
	var slot:int=stage.solar_slot()
	var current:=Trees.sun_shadow(0,slot)
	var old_tree:=Trees.sun_shadow(1,slot)
	Trees._sun_shadows.clear();Trees._sun_shadows[Vector2i(0,slot)]=current
	for i in 87:Trees._sun_shadows[Vector2i(100+i,slot)]=old_tree
	var tree_pixels:PackedByteArray=current.texture.get_image().get_data()
	Trees.sun_shadow(0,slot);Trees.sun_shadow(2,slot+1)
	var bakes:=Trees.solar_tree_bakes
	var rerender:=Trees.sun_shadow(0,slot)
	check(Trees.solar_tree_bakes==bakes and rerender.texture==current.texture and rerender.texture.get_image().get_data()==tree_pixels and Trees._sun_shadows.size()==88,"Active tree cast survives future-slot prewarm, no repeated raster")
	Trees._sun_shadows.clear()
	var p:Dictionary={"kind":"wagon","heading":0,"position":Vector2.ZERO}
	if Scenery.meta(p.kind).is_empty():p.kind=Scenery.names("wagon")[0]
	var shadow:=Scenery.solar_shadow(p,slot,Trees.sun_vector(slot))
	var alt:Dictionary=p.duplicate();alt.heading=1
	var old_prop:=Scenery.solar_shadow(alt,slot,Trees.sun_vector(slot))
	Scenery._shadows.clear();Scenery._shadows[Scenery.solar_key(p,slot)]=shadow
	for i in 95:Scenery._shadows["audit_history_%d"%i]=old_prop
	var prop_pixels:PackedByteArray=shadow.image.get_data()
	Scenery.solar_shadow(p,slot,Trees.sun_vector(slot));Scenery.solar_shadow(alt,slot+1,Trees.sun_vector(slot+1))
	var prop_bakes:=Scenery.solar_bakes
	var prop_again:=Scenery.solar_shadow(p,slot,Trees.sun_vector(slot))
	check(Scenery.solar_bakes==prop_bakes and prop_again.texture==shadow.texture and prop_again.image.get_data()==prop_pixels and Scenery._shadows.size()==96,"Active scenery cast survives next-slot prewarm, no repeated raster")
	Scenery._shadows.clear()
	print("Solar cache lifetime audit: ",checks," checks, ",failures," failures")
	quit(failures)
