extends SceneTree
# Real generated floor, stable camera and actual post-light rendering,
# persistence, passive vs burst emission, and optional cost-aware routes.
const Field=preload("res://incense_field.gd")
const Runtime=preload("res://incense_runtime.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func capture(stage,name:String)->Array:
	stage._process(0.)
	await frames(3);await RenderingServer.frame_post_draw
	var result:=[stage.lit.get_texture().get_image(),stage.world_buffer.get_texture().get_image(),stage.surface_buffer.get_texture().get_image()]
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("kg-incense-"+name+".png"))
	return result
# Exact prior post-light shader, used only for the paired real-frame
# regression. Both materials see the same mesh, camera, light and clock.
func prior_material()->ShaderMaterial:
	var shader:=Shader.new()
	shader.code="""shader_type canvas_item;
render_mode unshaded;
uniform sampler2D lit_screen : hint_screen_texture, repeat_disable, filter_nearest;
void fragment() {
	vec3 under = texture(lit_screen, SCREEN_UV).rgb;
	float light_level = max(under.r, max(under.g, under.b));
	COLOR.a *= smoothstep(0.012, 0.145, light_level);
}"""
	var mat:=ShaderMaterial.new();mat.shader=shader
	return mat
func frame_profile()->Array[float]:
	var values:Array[float]=[]
	for i in 12:
		var start:=Time.get_ticks_usec()
		await process_frame;await RenderingServer.frame_post_draw
		if i>=3:values.append(float(Time.get_ticks_usec()-start)/1000.)
	values.sort()
	return [values[values.size()/2],values[-1]]
func lift_sum(base:Image,lit:Image)->float:
	var sum:=0.
	var a:=base.get_data();var b:=lit.get_data()
	for i in range(0,a.size(),4):
		sum+=float(int(b[i])+int(b[i+1])+int(b[i+2])-int(a[i])-int(a[i+1])-int(a[i+2]))
	return sum

func mass(field)->float:
	var sum:=0.
	for value:float in field.total.values():sum+=value
	return sum
func freeze(stage)->void:
	stage.set_process(false);stage.set_physics_process(false)
	stage.enemies.clear();stage.paused=false;stage.mouse_in_window=false
func local_mass(field,points:PackedVector2Array)->float:
	var sum:=0.
	for p in points:sum+=field.sample(p)
	return sum
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	current_scene.open_destination("expedition");await frames()
	var demo=current_scene.active
	demo.store.directory="user://incense-runtime-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	demo.set_process(false)
	var gear=demo.inventory
	for slot:String in ["right_arm","left_arm"]:
		if not gear.body[slot].is_empty():gear.move(gear.body[slot],"backpack")
	if gear.lantern_mounted():gear.move("lantern","backpack")
	if not gear.owns("censer"):gear.add_to_backpack("censer")
	gear.add_to_backpack("incense",1);gear.add_to_backpack("amber",1)
	gear.move("censer","right_arm")
	check(gear.load_censer("censer","incense") and not gear.censer_lit(),"Actual EQ load is initially unlit")
	demo._enter_floor(0,"entry");await frames()
	var stage=demo.stage;freeze(stage)
	var fog:Runtime=stage.incense
	fog.field.clear();fog.sync_view()
	check(fog.get_parent()==stage.lit and fog.get_index()>stage.display.get_index() and not fog.visible,"Mist layer is after lighting, before zoom and HUD; empty is hidden")
	fog.tick(2.1)
	check(not fog.field.has_live(),"Unlit held vessel creates no persistent cloud")
	check(gear.toggle_censer(),"Actual equipped incense charge ignites")
	fog.tick(2.)
	var passive:=mass(fog.field)
	check(passive>0. and passive<.2,"One passive emission is very sparse")
	var first:Vector2=stage.player
	stage.censer_swing_emitted.emit(first,"incense");fog.tick(.25)
	var burst:=mass(fog.field)
	check(burst>passive*10. and stage.incense_concentration(first,"incense")>0. and stage.incense_concentration(first,"amber")==0.,"Real swing signal deposits a stronger ingredient-specific world cloud")
	var prior:=fog.field.snapshot()
	var prior_clock:float=fog.visual_clock
	stage.paused=true;fog.tick(15.);stage.paused=false
	check(fog.visual_clock==prior_clock,"Paused menu freezes the visual-only swirl clock")
	check(fog.field.snapshot()==prior,"Paused menu neither emits nor ages smoke")
	gear.toggle_censer()
	stage.player+=Vector2(96,0)
	fog.tick(.25)
	check(stage.incense_concentration(first,"incense")>0. and mass(fog.field)<burst,"Switched-off moving player leaves existing cloud behind")
	stage.player=first
	check(stage.incense_walkable(stage.player) and not stage.incense_walkable(stage.dungeon_bounds.position-Vector2(20,20)),"Generated floor checks ground bounds")
	if not stage.walls.is_empty():check(not stage.incense_walkable(stage.walls[0].get_center()),"Actual masonry blocks field")
	check(gear.load_censer("censer","amber") and gear.toggle_censer(),"Different loaded resin retains independent identity")
	stage.censer_swing_emitted.emit(first,"amber");fog.tick(.25)
	check(stage.incense_concentration(first,"amber")>0. and stage.incense_concentration(first,"incense")>0.,"Mixed fuel cloud retains both concentrations")
	stage.snapshot()
	check(stage.floor_state.has("incense") and not stage.floor_state.incense.get("field",{}).is_empty(),"Ordinary floor checkpoint includes sparse live cloud")
	var saved:Dictionary=stage.floor_state.incense.duplicate(true)
	var saved_mass:=mass(fog.field)
	demo._enter_floor(0,"resume");await frames()
	stage=demo.stage;freeze(stage);fog=stage.incense
	check(fog.field.has_live() and absf(mass(fog.field)-saved_mass)<.1,"Actual floor re-entry restores same world concentration")
	demo.run.minutes+=60.*1440./demo.run.cycle_seconds # 0.05 day of campaign minutes = 60 equivalent seconds
	fog.restore(saved)
	check(fog.field.has_live() and mass(fog.field)<saved_mass,"Off-floor elapsed time ages stored clouds")
	demo.run.minutes+=1440.
	fog.restore(saved)
	check(not fog.field.has_live(),"Sleep/long absence retires old smoke")
	stage.snapshot()
	check(not stage.floor_state.has("incense"),"Empty field adds no permanent floor-state payload")
	# Weighted path query uses the exact same physical grid and restores
	# every original weight. No active enemy species is opted in yet.
	fog.field.clear()
	var grid:=AStarGrid2D.new()
	grid.region=Rect2i(0,0,31,17);grid.cell_size=Vector2(8,8);grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER;grid.update()
	grid.set_point_weight_scale(Vector2i(1,1),1.25)
	for i in 12:
		fog.field.emit(Vector2(120,64),"amber",1.,true);fog.field.step(.25,false)
	var a:=Vector2i(1,8);var b:=Vector2i(29,8)
	var normal:=grid.get_point_path(a,b)
	var avoid:=fog.avoidance_route(grid,a,b,"amber",14.)
	check(avoid.size()>=normal.size() and local_mass(fog.field,avoid)<local_mass(fog.field,normal)*.65,"Opt-in AStar route goes around concentrated smoke")
	check(grid.get_point_path(a,b)==normal and grid.get_point_weight_scale(Vector2i(1,1))==1.25 and grid.get_point_weight_scale(Vector2i(15,8))==1.,"No shared grid weight or ordinary route is changed")
	check(fog.avoidance_route(grid,a,b,"incense",14.)==normal,"Fuel-specific navigation ignores unrelated smoke")
	fog.field.clear()
	stage.player=stage.plan.rooms[0] if not stage.plan.rooms.is_empty() else stage.player
	stage.player=stage._resolve_player(stage.player)
	var center:Vector2=stage.player
	stage.settings.global_light=.65;stage.settings.brightness=1.
	stage.direction=Vector2.DOWN;stage.settings.distance=16.
	stage.clock=2.
	fog.sync_view()
	var clear_frame:Array=[]
	if DisplayServer.get_name()!="headless":clear_frame=await capture(stage,"before")
	for i in 15:
		stage.censer_swing_emitted.emit(center,"amber")
		for sub in 4:fog.tick(.25)
		if i==0 and DisplayServer.get_name()!="headless":
			fog.sync_view()
			var single:=await capture(stage,"single-swing")
			check(lift_sum(clear_frame[0],single[0])< -1000.,"A single actual swing already produces a visible mist")
	fog.sync_view()
	check(fog.field.active_count()>5 and Field.opacity(fog.field.sample(center))>.24 and fog.visible,"Repeated bursts accumulate a dense visible region on real floor")
	if DisplayServer.get_name()!="headless":
		var revised:ShaderMaterial=fog.material
		var frozen_field:Dictionary=fog.field.snapshot()
		var frozen_revision:int=fog.field.revision
		fog.material=prior_material()
		var baseline:=await capture(stage,"prior-smoke")
		var prior_timing:=await frame_profile()
		fog.material=revised
		var mist_frame:=await capture(stage,"after")
		var revised_timing:=await frame_profile()
		# Alternate a second pair after both shaders are warm, to expose
		# renderer cost without confounding first-use shader compilation.
		var prior_again:=prior_material();fog.material=prior_again
		await frames(3);await RenderingServer.frame_post_draw
		var prior_timing2:=await frame_profile()
		fog.material=revised
		await frames(3);await RenderingServer.frame_post_draw
		var revised_timing2:=await frame_profile()
		print("Alternate warmed prior/revised median,max ms ",prior_timing2," / ",revised_timing2)
		var prior_lift:=lift_sum(clear_frame[0],baseline[0]);var new_lift:=lift_sum(clear_frame[0],mist_frame[0])
		print("Actual same-field smoke luminance ratio ",new_lift/maxf(1.,prior_lift)," old/new frame median,max ms ",prior_timing," / ",revised_timing)
		check(prior_lift>0. and new_lift< -1000.,"Accumulated incense absorbs light on the same floor where pale fog added light")
		var mesh:Mesh=fog.field._mesh
		fog.visual_clock+=1.35;fog.sync_view()
		var shifted:=await capture(stage,"swirl-phase")
		var first_bytes:PackedByteArray=mist_frame[0].get_data();var shifted_bytes:PackedByteArray=shifted[0].get_data()
		var changed_swirl:=0;var dark_swirl:=0
		for k in range(0,first_bytes.size(),4):
			if first_bytes[k]!=shifted_bytes[k] or first_bytes[k+1]!=shifted_bytes[k+1] or first_bytes[k+2]!=shifted_bytes[k+2]:changed_swirl+=1
		var clear_bytes:PackedByteArray=clear_frame[0].get_data()
		for k in range(0,clear_bytes.size(),4):
			if clear_bytes[k]==0 and clear_bytes[k+1]==0 and clear_bytes[k+2]==0 and (shifted_bytes[k]!=0 or shifted_bytes[k+1]!=0 or shifted_bytes[k+2]!=0):dark_swirl+=1
		print("Visual-only swirl changed ",changed_swirl," native lit pixels; absolute black changes ",dark_swirl)
		check(changed_swirl>500 and dark_swirl==0 and fog.field.snapshot()==frozen_field and fog.field.revision==frozen_revision and fog.field._mesh==mesh,"Visible native cloud motion changes only opacity without simulation or mesh rebuild")
		check(shifted[1].get_data()==mist_frame[1].get_data() and shifted[2].get_data()==mist_frame[2].get_data(),"Animated overlay leaves actual pigment/material map bytes exact")
		check(mist_frame[0].get_data()!=clear_frame[0].get_data(),"Post-light mist visibly changes actual game image")
		check(mist_frame[1].get_data()==clear_frame[1].get_data() and mist_frame[2].get_data()==clear_frame[2].get_data(),"Incense does not modify native pigment, material, actor or lighting buffers")
		var sample_frame:Image=mist_frame[0];var raw:Image=clear_frame[0]
		var changed:=0;var brighter:=0;var darker:=0;var black_changes:=0
		for y in range(raw.get_height()):
			for x in range(raw.get_width()):
				var old:=raw.get_pixel(x,y);var new:=sample_frame.get_pixel(x,y)
				if old!=new:
					changed+=1
					if new.r>old.r or new.g>old.g or new.b>old.b:brighter+=1
					if new.r+new.g+new.b+0.006<old.r+old.g+old.b:darker+=1
					if old.r==0. and old.g==0. and old.b==0.:black_changes+=1
		print("Actual mist changed ",changed," pixels; darker ",darker,"; black changed ",black_changes)
		check(changed>100 and darker>100 and brighter==0 and black_changes==0,"Smoke darkens surfaces without increasing any channel or exposing black")
		# Actual default lighting with only the lit censer equipped, not
		# just the review control's brighter global illumination.
		stage.settings.global_light=0.
		await capture(stage,"default-light")
		stage.settings.global_light=.65
		fog.field.clear();fog.sync_view()
		var again:=await capture(stage,"cleared")
		check(again[0].get_data()==clear_frame[0].get_data(),"Empty field returns exact original lit image")
	else:fog.field.clear()
	# A fresh real wilderness encounter owns an independent field and
	# uses the outdoor decay rate, not the dungeon half-life.
	var wilderness=preload("res://expedition/wilderness_layout.gd")
	var outside:Dictionary={"seed":42,"terrain":"plains","approach":Vector2.RIGHT,"return_position":Vector2(640,320),"return_zoom":1,"wildlife_pool_v2":true,"outdoor_props_v3":true,"state":wilderness.state()}
	demo._enter_wilderness(outside,"entry");await frames()
	stage=demo.stage;freeze(stage);fog=stage.incense
	check(stage.is_wilderness() and not fog.field.has_live(),"New outdoor encounter never inherits dungeon smoke")
	stage.censer_swing_emitted.emit(stage.player,"amber")
	fog.tick(.25)
	var outside_mass:=mass(fog.field)
	if gear.censer_lit("censer"):gear.toggle_censer("censer")
	for i in 32:fog.tick(.25)
	check(outside_mass>1. and mass(fog.field)<outside_mass*.08,"Actual outdoor stage loses more than 92% of burst mass in eight seconds")
	print("Incense runtime: ",checks," checks, ",failures," failures")
	quit(failures)
