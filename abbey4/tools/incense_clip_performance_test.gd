extends SceneTree
const Field=preload("res://incense_field.gd")
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false);stage.enemies.clear();stage.paused=false;stage.mouse_in_window=false
	# The aim marker is independently animated inside the lit viewport,
	# after smoke compositing. Freeze/hide only these HUD cues so every
	# unmasked scene pixel remains part of the exact comparison.
	stage.hud.set_process(false)
	for cue:Node2D in [stage.hud.reticle,stage.hud.markers,stage.hud.loot_cues]:cue.hide()
	stage.settings.global_light=.65;stage.settings.brightness=1.;stage.settings.distance=16.;stage.clock=2.;stage.direction=Vector2.DOWN
func capture(stage,name:String)->Array:
	stage._process(0.);await frames();await RenderingServer.frame_post_draw
	var out:=[stage.lit.get_texture().get_image(),stage.world_buffer.get_texture().get_image(),stage.surface_buffer.get_texture().get_image()]
	# Save all original buffers per permutation, never overwrite a failed
	# intermediate capture. Keep the existing lit screenshot filename.
	out[0].save_png(OS.get_temp_dir().path_join("kg-incense-clip-"+name+".png"))
	out[1].save_png(OS.get_temp_dir().path_join("kg-incense-clip-"+name+"-pigment.png"))
	out[2].save_png(OS.get_temp_dir().path_join("kg-incense-clip-"+name+"-material.png"))
	return out
func clip_pair(stage,caption:String)->void:
	# Enumerate real tile coordinates around the entire physical floor.
	# The old 144-centre implementation is still exactly callable by
	# withholding the optional rectangle proof. No alternate geometry.
	var bounds:Rect2=stage.dungeon_bounds
	var first:=Field.cell(bounds.position)-Vector2i.ONE
	var last:=Field.cell(bounds.end)+Vector2i.ONE
	var tiles:Array[Vector2i]=[]
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):tiles.append(Vector2i(x,y))
	var slow=Field.new();slow._bind_geometry(stage.incense_walkable)
	var fast=Field.new();fast._bind_geometry(stage.incense_walkable);fast.set_rectangle_probe(stage.incense_rect_open)
	var before:Array[float]=[];var after:Array[float]=[];var identical:=true;var proofs:=0
	for trial in 5:
		var originals:Array=[];slow._clip_cache.clear();fast._clip_cache.clear()
		var start:=Time.get_ticks_usec()
		for tile:Vector2i in tiles:originals.append(slow._clip_rects(tile))
		var baseline:=float(Time.get_ticks_usec()-start)*.001
		start=Time.get_ticks_usec()
		var optimized:Array=[]
		for tile:Vector2i in tiles:optimized.append(fast._clip_rects(tile))
		var revised:=float(Time.get_ticks_usec()-start)*.001
		identical=identical and originals==optimized
		if trial==0:
			for tile:Vector2i in tiles:
				if stage.incense_rect_open(Rect2(Vector2(tile)*Field.CELL,Vector2.ONE*Field.CELL)):proofs+=1
		else:before.append(baseline);after.append(revised)
	before.sort();after.sort()
	print("CLIP ",caption," tiles ",tiles.size()," proven ",proofs," old/new median ms ",before[2],"/",after[2]," max ",before[-1],"/",after[-1])
	check(identical and proofs>100,"Every actual tile's native clipping runs exactly equal: "+caption)
func smoke_mesh_pair(stage,caption:String)->void:
	var fog=stage.incense
	var center:Vector2=stage._resolve_player(stage.plan.rooms[0]) if not stage.plan.get("rooms",[]).is_empty() else stage.player
	stage.player=center
	for i in 12:
		fog.field.emit(center,"incense",1.,true);fog.field.step(.8,stage.is_wilderness(),stage.incense_walkable)
	var snap:Dictionary=fog.field.snapshot()
	var before:Array[float]=[];var after:Array[float]=[]
	for trial in 6:
		fog.field.set_rectangle_probe(Callable());fog.field._clip_cache.clear()
		var start:=Time.get_ticks_usec();fog.field._build_mesh();var prior:=float(Time.get_ticks_usec()-start)*.001
		fog.field.set_rectangle_probe(stage.incense_rect_open);fog.field._clip_cache.clear()
		start=Time.get_ticks_usec();fog.field._build_mesh();var next:=float(Time.get_ticks_usec()-start)*.001
		if trial>0:before.append(prior);after.append(next)
	before.sort();after.sort()
	print("MESH ",caption," occupied ",fog.field.active_count()," cold clip median ms ",before[2],"/",after[2]," max ",before[-1],"/",after[-1])
	fog.field.set_rectangle_probe(Callable());fog.sync_view();fog.field._build_mesh()
	var old:Mesh=fog.field._mesh
	var old_arrays:Array=old.surface_get_arrays(0) if old!=null else []
	var image_before:Array=[];var control_before:Array=[]
	if graphical:
		image_before=await capture(stage,caption+"-before")
		control_before=await capture(stage,caption+"-before-control")
	fog.field.set_rectangle_probe(stage.incense_rect_open);fog.sync_view();fog.field._build_mesh()
	var new:Mesh=fog.field._mesh
	var new_arrays:Array=new.surface_get_arrays(0) if new!=null else []
	check(old!=null and new!=null and old_arrays==new_arrays and fog.field.snapshot()==snap,"Exact mesh arrays and persisted concentration: "+caption)
	if graphical:
		var image_after:Array=await capture(stage,caption+"-after")
		var control_after:Array=await capture(stage,caption+"-after-control")
		var identical:=true
		for i in 3:
			var reference:PackedByteArray=image_before[i].get_data()
			identical=identical and control_before[i].get_data()==reference and image_after[i].get_data()==reference and control_after[i].get_data()==reference
		fog.field.clear();fog.sync_view()
		var clear:Array=await capture(stage,caption+"-clear")
		check(identical and image_after[0].get_data()!=clear[0].get_data(),"Actual visible smoke lit/pigment/material images byte-identical across old-old/new-new controls: "+caption)
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene;flow.open_destination("expedition");await frames()
	var demo=flow.active;demo.store.directory="user://incense-clip-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames();demo.set_process(false)
	for depth:int in [0,4,9]:
		demo._enter_floor(depth,"entry");await frames();var stage=demo.stage;freeze(stage)
		clip_pair(stage,"floor-%d"%(depth+1));await smoke_mesh_pair(stage,"floor-%d"%(depth+1))
	var wilderness=preload("res://expedition/wilderness_layout.gd")
	var encounter:Dictionary={"seed":42,"terrain":"forest","approach":Vector2.RIGHT,"return_position":Vector2(640,320),"return_zoom":1,"wildlife_pool_v2":true,"outdoor_props_v3":true,"state":wilderness.state()}
	demo._enter_wilderness(encounter,"entry");await frames();var stage=demo.stage;freeze(stage)
	clip_pair(stage,"forest");await smoke_mesh_pair(stage,"forest")
	print("Incense clip performance: ",checks," checks, ",failures," failures")
	quit(failures)
