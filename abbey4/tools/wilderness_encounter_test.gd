extends SceneTree

const Land=preload("res://expedition/wilderness_layout.gd")
const Trees=preload("res://expedition/wilderness_art.gd")
const Region=preload("res://world_region.gd")
const World=preload("res://world_view.gd")
var failures:=0
var checks:=0

func check(ok:bool,description:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",description)
	if not ok: failures+=1

func _initialize()->void:
	test.call_deferred()

func _press(keycode:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=keycode
	event.pressed=true
	root.push_input(event,true)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event,true)

func _freeze(stage)->void:
	stage.set_process(false)
	stage.set_physics_process(false)

# Exercise the exact production CanvasGroup shader in a native render target:
# duplicate casters must be idempotent and only the edge is feathered.
func _check_solar_union()->void:
	var vp:=SubViewport.new()
	vp.size=Vector2i(48,48)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var ground:=ColorRect.new()
	ground.size=Vector2(48,48)
	ground.color=Color(.8,.8,.8)
	vp.add_child(ground)
	var group:=CanvasGroup.new()
	group.fit_margin=4.
	group.clear_margin=4.
	var shade:=ShaderMaterial.new()
	shade.shader=preload("res://expedition/solar_shadow_union.gdshader")
	group.material=shade
	vp.add_child(group)
	var mask:=Node2D.new()
	group.add_child(mask)
	var rid:=mask.get_canvas_item()
	RenderingServer.canvas_item_add_rect(rid,Rect2(12,12,16,16),Color.WHITE)
	await process_frame
	await RenderingServer.frame_post_draw
	var once:=vp.get_texture().get_image()
	RenderingServer.canvas_item_add_rect(rid,Rect2(12,12,16,16),Color.WHITE)
	await process_frame
	await RenderingServer.frame_post_draw
	var twice:=vp.get_texture().get_image()
	var dark:=once.get_pixel(20,20).r
	var bright:=once.get_pixel(8,8).r
	var edge:=once.get_pixel(11,20).r
	check(absf(dark-bright*.68)<.02 and once.get_data()==twice.get_data(),"Exact production union draws duplicate caster only once")
	check(bright>edge and edge>dark and absf(once.get_pixel(9,20).r-bright)<.01,"Native one-texel feather shades only near the silhouette edge")
	vp.queue_free()

# Compare the real production viewport at every exposed native root edge,
# with the shared shadow group temporarily hidden and visible.
func _check_actual_root_contacts(stage,demo,out:String)->void:
	var original:Array=stage.plan.trees.duplicate(true)
	var old_player:Vector2=stage.player
	var old_time:float=demo.run.minutes
	var group:CanvasItem=stage.painting.outdoor_shadow_layer.get_parent()
	var shade:ShaderMaterial=group.material
	var site:Vector2=stage.plan.bounds.get_center()+Vector2(1.3,-95.7)
	for i in stage.plan.trees.size():
		stage.plan.trees[i].position=Vector2(-9000.-i*40.,-9000.)
	stage.player=site+Vector2(0.,170.)
	stage.direction=Vector2.RIGHT
	stage.mouse_in_window=false
	var total:=0
	var darkened:=0
	var fully_shaded:=0
	var interior_total:=0
	var interior_full:=0
	var marked_total:=0
	var marked_full:=0
	var marked_ratio_low:=1.
	var marked_ratio_high:=0.
	for species in 11:
		stage.plan.trees[0].species=species
		stage.plan.trees[0].position=site
		var art:=Trees.tree(species)
		var dest:=Trees.tree_rect(stage.plan.trees[0])
		var anchor_world:Vector2=dest.position+Vector2(art.anchor)*2.
		for minute:float in [420.,720.,1020.]:
			demo.run.minutes=minute
			stage._process(0.)
			stage.painting.queue_redraw()
			shade.set_shader_parameter("shadow_opacity",0.)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var unshaded:Image=stage.world_buffer.get_texture().get_image()
			var unshaded_lit:Image=stage.lit.get_texture().get_image()
			shade.set_shader_parameter("shadow_opacity",.32)
			stage.painting.queue_redraw()
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var shaded:Image=stage.world_buffer.get_texture().get_image()
			var shaded_lit:Image=stage.lit.get_texture().get_image()
			var count:=0
			var misses:=0
			for offset:Vector2 in art.root_edge_cells:
				var src:=Vector2i(Vector2(art.anchor)+offset)
				if Rect2i(Vector2i.ZERO,art.image.get_size()).has_point(src) and art.image.get_pixelv(src).a>.5:continue
				var world:=anchor_world+offset*2.+Vector2.ONE
				var at:=Vector2i((stage.world_buffer.canvas_transform*(world+stage.painting.position)).floor())
				if not Rect2i(Vector2i.ZERO,unshaded.get_size()).has_point(at):continue
				var base:=unshaded.get_pixelv(at).get_luminance()
				var reduced:=shaded.get_pixelv(at).get_luminance()
				if base<.08:continue
				count+=1
				total+=1
				var ratio:=reduced/base
				var lit_delta:=unshaded_lit.get_pixelv(at).get_luminance()-shaded_lit.get_pixelv(at).get_luminance()
				if ratio<.88 and lit_delta>.008:darkened+=1
				else:misses+=1
				if ratio<.78:fully_shaded+=1
			print("Actual root pixels species ",species,", minute ",minute,", samples ",count,", missed ",misses)
			# Audit the basal connector interior rather than just the
			# first transparent source edge. A native cell is interior
			# when the full cross-filter neighbourhood is in the hull.
			var hull:=Trees.root_connector_hull(art.root_hull,art.root_basal,stage.solar_vector())
			var low:=hull[0]
			var high:=hull[0]
			for point:Vector2 in hull:
				low=low.min(point)
				high=high.max(point)
			var probes:Dictionary={}
			for y in range(floori(low.y),ceili(high.y)+1):
				for x in range(floori(low.x),ceili(high.x)+1):
					var offset:=Vector2(x,y)
					var inside:=true
					for step:Vector2 in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
						inside=inside and Geometry2D.is_point_in_polygon(offset+step,hull)
					if inside:probes[Vector2i(offset)]=false
			# The user's four red-circled willow patches in the 4x
			# native crop are an explicit fixed regression, independent
			# of which cells the new hull claims to cover.
			if species==4 and minute==720.:
				for center:Vector2i in [Vector2i(-20,1),Vector2i(-9,2),Vector2i(10,2),Vector2i(26,1)]:
					for dx in range(-2,3):
						for dy in range(-1,2):probes[center+Vector2i(dx,dy)]=true
			for sample:Vector2i in probes:
				var src:=Vector2i(art.anchor)+sample
				if Rect2i(Vector2i.ZERO,art.image.get_size()).has_point(src) and art.image.get_pixelv(src).a>.5:continue
				var world:=anchor_world+Vector2(sample)*2.+Vector2.ONE
				var at:=Vector2i((stage.world_buffer.canvas_transform*(world+stage.painting.position)).floor())
				if not Rect2i(Vector2i.ZERO,unshaded.get_size()).has_point(at):continue
				var base:=unshaded.get_pixelv(at).get_luminance()
				if base<.08:continue
				var ratio:=shaded.get_pixelv(at).get_luminance()/base
				var lit_delta:=unshaded_lit.get_pixelv(at).get_luminance()-shaded_lit.get_pixelv(at).get_luminance()
				var full:=absf(ratio-.68)<.025 and lit_delta>.008
				interior_total+=1
				if full:interior_full+=1
				if probes[sample]:
					marked_total+=1
					marked_ratio_low=minf(marked_ratio_low,ratio)
					marked_ratio_high=maxf(marked_ratio_high,ratio)
					if full:marked_full+=1
			if species==4 and not out.is_empty():
				var suffix:=("morning" if minute<720. else ("evening" if minute>720. else "noon"))
				root.get_texture().get_image().save_png(out.path_join("willow_root_"+suffix+".png"))
				var center:=Vector2i((stage.world_buffer.canvas_transform*(anchor_world+stage.painting.position)).floor())
				var crop:=Rect2i(center-Vector2i(48,24),Vector2i(96,48)).intersection(Rect2i(Vector2i.ZERO,shaded_lit.get_size()))
				if crop.has_area():
					var detail:=shaded_lit.get_region(crop)
					detail.resize(crop.size.x*4,crop.size.y*4,Image.INTERPOLATE_NEAREST)
					detail.save_png(out.path_join("willow_root_detail_"+suffix+".png"))
	stage.plan.trees=original
	stage.player=old_player
	demo.run.minutes=old_time
	stage._process(0.)
	stage.painting.queue_redraw()
	check(total>600 and darkened==total,"Every sampled exposed actual viewport root-edge cell is visibly shaded across all eleven species and three sun angles")
	check(total>600 and fully_shaded==total,"Every sampled exposed actual viewport root-edge cell retains full masked contact core, not a feathery light slit")
	print("Raw root contact audit: ",total," cells, ",darkened," darkened including final lit pass, ",fully_shaded," full contact")
	check(interior_total>3000 and interior_full==interior_total,"Every sampled basal connector interior pixel is full-strength shade without holes across all species and three sun times")
	check(marked_total>=50 and marked_full==marked_total,"All exposed native cells in the user's four marked willow patches have full-strength shade")
	print("Raw root connector audit: ",interior_total," interior cells, ",interior_full," full strength; marked willow ",marked_full,"/",marked_total,", ratios ",marked_ratio_low,"..",marked_ratio_high)

func test()->void:
	if DisplayServer.get_name()!="headless":await _check_solar_union()
	var layout_good:=true
	var corridor_good:=true
	for seed_value in [1,42,1337,-72,8192]:
		for terrain in ["forest","plains","road"]:
			for heading in range(8):
				var data:Dictionary={"seed":seed_value,"terrain":terrain,"approach":Vector2.from_angle(heading*TAU/8.)}
				var plan:=Land.generate(data)
				layout_good=layout_good and plan==Land.generate(data) and plan.walls.is_empty() and plan.enemies.size()==1
				layout_good=layout_good and plan.trees.size()==({"forest":19,"road":11,"plains":4}[terrain]) and plan.rocks.size()==5 and plan.breakables.size()==2 and plan.props.size()==1 and plan.props[0].loot.is_empty()
				for tree:Dictionary in plan.trees:
					corridor_good=corridor_good and Geometry2D.get_closest_point_to_segment(tree.position,plan.entry,plan.enemies[0].position).distance_to(tree.position)>=float(tree.radius)+Land.CLEAR_CORRIDOR-.01
				for rock:Vector3 in plan.rocks:
					corridor_good=corridor_good and Geometry2D.get_closest_point_to_segment(Vector2(rock.x,rock.y),plan.entry,plan.enemies[0].position).distance_to(Vector2(rock.x,rock.y))>=rock.z+Land.CLEAR_CORRIDOR-.01
	check(layout_good,"120 deterministic terrain/seed/heading layouts have exact tree/stump counts, five rocks, two breakable rocks, one empty supply prop, no walls and one foe")
	check(corridor_good,"Every layout leaves the player's approach and retreat corridor clear")
	var paired:=true
	var shapes:=true
	for species in Trees.TREE_PATHS.size()+1:
		var full:=Trees.tree(species)
		var a:Image=full.texture.get_image()
		var m:Image=full.material.get_image()
		for y in a.get_height():
			for x in a.get_width():
				paired=paired and (a.get_pixel(x,y).a>.5)==(m.get_pixel(x,y).a>.5)
		paired=paired and full.size==Vector2(a.get_size())*2.
		var volume:=Trees.volume(species)
		var projected:=Trees.sun_shadow(species)
		shapes=shapes and volume.row[0]>2. and volume.bounds.size.x>12. and projected.size.x>12. and projected.size.y>8.
		var shadow_image:Image=projected.texture.get_image()
		shapes=shapes and shadow_image.get_used_rect().size.x*shadow_image.get_used_rect().size.y>15
	check(paired,"Full original silhouettes and categorical material masks match at native pixel pitch")
	var grounded:=true
	for species in Trees.TREE_PATHS.size()+1:
		var source:=Trees.tree(species)
		var art:Image=source.image
		var anchor:Vector2=source.anchor
		for minute:float in [420.,720.,1020.]:
			var cast:=Trees.sun_shadow(species,Trees.sun_slot(minute))
			var projected:Image=cast.texture.get_image()
			for x in art.get_width():
				if art.get_pixel(x,int(anchor.y)).a<.5:continue
				var sample:=Vector2i(Vector2(x-anchor.x,0.)-Vector2(cast.offset)*.5)
				var occupied:=false
				for dy in range(-1,2):
					for dx in range(-1,2):
						var at:=sample+Vector2i(dx,dy)
						if Rect2i(Vector2i.ZERO,projected.get_size()).has_point(at):
							occupied=occupied or projected.get_pixelv(at).a>.5
				grounded=grounded and occupied
	var hull_coverage:=true
	var filled_gaps:=true
	for species in Trees.TREE_PATHS.size()+1:
		var source:=Trees.tree(species)
		var total_new:=0
		for minute:float in [420.,720.,1020.]:
			var cast:=Trees.sun_shadow(species,Trees.sun_slot(minute))
			var projected:Image=cast.texture.get_image()
			var hull:=Trees.root_ground_hull(source.image,source.anchor,Trees.ROOT_FLARE_ROWS[species],cast.solar)
			var original:=Trees.image_shadow(source.image,source.anchor,cast.solar)
			var old_image:Image=original.texture.get_image()
			var count:=0
			for y in range(-Trees.ROOT_FLARE_ROWS[species]-2,Trees.ROOT_FLARE_ROWS[species]*3+2):
				for x in range(-source.image.get_width(),source.image.get_width()):
					if not Geometry2D.is_point_in_polygon(Vector2(x,y),hull):continue
					var at:=Vector2i(Vector2(x,y)-Vector2(cast.offset)*.5)
					hull_coverage=hull_coverage and Rect2i(Vector2i.ZERO,projected.get_size()).has_point(at) and projected.get_pixelv(at).a>.5
					var before:=Vector2i(Vector2(x,y)-Vector2(original.offset)*.5)
					if not Rect2i(Vector2i.ZERO,old_image.get_size()).has_point(before) or old_image.get_pixelv(before).a<.5:
						count+=1
			total_new+=count
		print("Root hull species ",species,", rows ",Trees.ROOT_FLARE_ROWS[species],", newly filled ground cells across 3 sun angles ",total_new)
		filled_gaps=filled_gaps and total_new>10
	check(hull_coverage,"All eleven root hulls are opaque in the same allocated projection at all three solar angles")
	check(filled_gaps,"Every species fills actual inter-root ground gaps compared with the original silhouette")
	var cardinal_contacts:=true
	for species in 11:
		var source:=Trees.tree(species)
		for solar:Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var hull:=Trees.root_ground_hull(source.image,source.anchor,Trees.ROOT_FLARE_ROWS[species],solar)
			var cast:=Trees.image_shadow(source.image,source.anchor,solar,0.,hull,source.root_contacts)
			var mask:Image=cast.texture.get_image()
			for edge:Vector2 in source.root_edge_cells:
				for side:Vector2 in [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
					var at:=Vector2i(edge+side-Vector2(cast.offset)*.5)
					cardinal_contacts=cardinal_contacts and Rect2i(Vector2i.ZERO,mask.get_size()).has_point(at) and mask.get_pixelv(at).a>.99
	check(cardinal_contacts,"Every native root edge and filter neighbour stays fully opaque under all four cardinal solar sweeps")
	check(grounded,"Every tree species retains root contact at dawn, noon and dusk")
	check(shapes,"All 11 silhouettes produce species-specific native sun shadows and multi-section trunk/canopy blockers")
	var dawn:=Trees.sun_vector(Trees.sun_slot(420.))
	var noon:=Trees.sun_vector(Trees.sun_slot(720.))
	var dusk:=Trees.sun_vector(Trees.sun_slot(1020.))
	check(dawn.x<-.5 and dusk.x>.5 and noon.length()<dawn.length() and noon.length()<dusk.length(),"Sun angles move east/west and cast longer shadows in morning/evening")
	check(Trees.sun_slot(0.)==Trees.sun_slot(720.) and Trees.sun_slot(1439.)==Trees.sun_slot(720.),"Night world encounters use daytime noon fallback")
	var same:=Trees.sun_shadow(0,Trees.sun_slot(420.))
	var afternoon:=Trees.sun_shadow(0,Trees.sun_slot(1020.))
	check(same.solar==dawn and afternoon.solar==dusk and same.offset!=afternoon.offset,"Tree projection follows time-dependent native solar direction")
	var cached:=Trees.solar_tree_bakes
	for minute:float in [0.,720.,1439.,720.,420.,1020.,0.]:
		Trees.sun_shadow(0,Trees.sun_slot(minute))
	check(Trees.solar_tree_bakes==cached,"Quick clock shifts between visited day/night angles reuse the exact same tree masks")
	var boundary:=Trees.boundary_marks(Land.BOUNDS,42)
	check(boundary.size()>500 and boundary==Trees.boundary_marks(Land.BOUNDS,42) and boundary.all(func(r):return r.size==Vector2(2,2) and (absf(r.position.x-Land.BOUNDS.position.x)<=2. or absf(r.position.x-Land.BOUNDS.end.x)<=2. or absf(r.position.y-Land.BOUNDS.position.y)<=2. or absf(r.position.y-Land.BOUNDS.end.y)<=2.)),"Chalk tattering cached on exact collision boundary at native pitch")
	var stump:=Trees.tree(Trees.STUMP)
	check(stump.size==Vector2(60,48) and Trees.tree_height(Trees.STUMP)==30.,"Native cut-oak stump uses its own short shadow height")
	var shape:=Trees.shadow_texture().get_image()
	check(shape.get_height()>=Trees.TREE_SHAPE_BASE+Trees.TREE_PATHS.size()+1 and shape.get_pixel(0,Trees.TREE_SHAPE_BASE).r>2.,"Encounter-specific canopy and trunk rows appended without modifying original shape table")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://wilderness-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo._travel("world")
	await process_frame
	var world=demo.stage
	var points:Dictionary={}
	for y in range(0,Region.SIZE.y,8):
		for x in range(0,Region.SIZE.x,8):
			var cell:=Vector2i(x,y)
			if not world.region.walkable(cell): continue
			var at:=Vector2(cell)*Region.PITCH
			var terrain:String=world.region.encounter_terrain(at)
			if not points.has(terrain): points[terrain]=at
	check(points.size()==3,"Real world terrain fields classify all three encounter variants")
	if points.size()!=3: quit(failures+1); return
	var original_floors:Dictionary=demo.run.floors.duplicate(true)
	var preview:=DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args()
	var out:=OS.get_environment("TEMP").path_join("knightgame-wilderness")
	if preview: DirAccess.make_dir_recursive_absolute(out)
	for terrain in ["forest","plains","road"]:
		world=demo.stage
		var at:Vector2=points[terrain]
		world.player=at
		world.facing=Vector2.RIGHT
		world.zoom=2
		demo.run.minutes=720.
		_press(KEY_V)
		await process_frame
		await process_frame
		check(demo.run.location=="encounter" and demo._in_encounter(),"Actual V input starts "+terrain+" encounter")
		if not demo._in_encounter(): quit(failures+1);return
		var stage=demo.stage
		_freeze(stage)
		check(stage.plan.terrain==terrain and stage.enemies.size()==1 and stage.plan.walls.is_empty(),"Single live terrain-specific hostile, no dungeon masonry")
		check(stage.dungeon_bounds==Land.BOUNDS and stage.roof_fissures.is_empty() and stage.ambient_light()>=.5 and stage.light.get_shader_parameter("outdoor_daylight")==1.,"Daylit outdoor bounds use neutral isolated sunlight shader")
		demo.run.minutes=0.
		stage._process(.01)
		check(stage.daylight()==1. and stage.ambient_light()>=.5 and stage.light.get_shader_parameter("outdoor_daylight")==1. and demo.run.minutes==0.,"Midnight world time remains unchanged while encounter stays daylit")
		demo.run.minutes=720.
		stage._process(.01)
		check(stage._clear_path(stage.plan.entry,stage.enemies[0].pos),"Real collision path to the foe is clear")
		check(stage.light.get_shader_parameter("wick")==Vector3.ZERO and stage.light.get_shader_parameter("actor_shadow_count")==0,"Wilderness disables player lamp emission and dynamic actor-light blockers")
		check(stage._resolve(Land.BOUNDS.position-Vector2(40,40),11.).distance_to(Land.BOUNDS.position)<.01,"Chalk perimeter matches the actual center collision clamp")
		demo.run.minutes=420.
		stage._process(.01)
		var morning_sun:Vector3=stage.light.get_shader_parameter("outdoor_sun")
		demo.run.minutes=1020.
		stage._process(.01)
		var evening_sun:Vector3=stage.light.get_shader_parameter("outdoor_sun")
		check(morning_sun.x>0. and evening_sun.x<0.,"Actual lighting shader uses same changing sun direction as native projections")
		demo.run.minutes=720.
		stage._process(.01)
		var tree:Dictionary=stage.plan.trees[0]
		var point:Vector2=tree.position
		check(stage._resolve(point,11.).distance_to(point)>=float(tree.radius)+10.9,"Tree's root is a real solid movement obstacle")
		check(Trees.tree_fade(tree,point-Vector2(0,40))>0 and Trees.tree_fade(tree,point+Vector2(0,20))==0,"Foreground tree coverage includes all native pixels")
		stage.player=point-Vector2(0,40)
		for _i in range(10): stage._update_cover(.05)
		var op:PackedFloat32Array=stage.light.get_shader_parameter("tree_opacity")
		var slot:int=stage.tree_slots[0]
		check(op[slot]>.15 and op[slot]<.8 and stage.painting.underpasses[0].render_target_update_mode==SubViewport.UPDATE_ALWAYS,"Real tree opacity and separate under-material buffer ease in")
		stage.player=point+Vector2(0,20)
		for _i in range(14):stage._update_cover(.05)
		op=stage.light.get_shader_parameter("tree_opacity")
		check(op[slot]>.99,"Whole tree returns smoothly to full opacity")
		var kind_rows:PackedInt32Array=stage.light.get_shader_parameter("solid_prop_kinds")
		var tree_slot:int=stage.tree_slots[0]
		check(kind_rows[tree_slot]==Trees.TREE_SHAPE_BASE+int(tree.species),"Actual light shader has tree's analytic trunk blocker")
		if DisplayServer.get_name()!="headless" and terrain=="forest":await _check_actual_root_contacts(stage,demo,out if preview else "")
		if preview and terrain in ["plains","forest"]:
			# Final artwork captures precede all scripted destruction,
			# eliminating test debris while keeping ordinary live actors.
			stage.player=stage.plan.bounds.get_center()
			stage.direction=Vector2.RIGHT
			stage.mouse_in_window=false
			stage.settings.distance=16.
			stage.zoom_distance=-1.
			stage._set_distance(1.)
			for minute:float in [420.,720.,1020.]:
				demo.run.minutes=minute
				stage._process(.01)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var period:="morning" if minute<720. else ("evening" if minute>720. else "noon")
				root.get_texture().get_image().save_png(out.path_join(terrain+"_clean_"+period+".png"))
			stage.settings.distance=36.
			stage.zoom_distance=-1.
			stage._set_distance(1.)
			demo.run.minutes=720.
			stage._process(.01)
			stage.painting.queue_redraw()
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join(terrain+"_clean_wide.png"))
			if terrain=="plains":
				stage.settings.distance=16.
				stage.zoom_distance=-1.
				stage._set_distance(1.)
				stage.player=Vector2(Land.BOUNDS.position.x+22.,Land.BOUNDS.get_center().y)
				stage._process(.01)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("plains_clean_chalk.png"))
			stage.player=stage.plan.bounds.get_center()
		var rubble:Dictionary=stage.plan.breakables[0]
		stage.break_rubble(rubble)
		check(stage.floor_state.broken.has(rubble.id) and stage.rocks[rubble.index].z<=0.,"Real breakable boulder loses collision and shadow")
		if terrain in ["forest","road"]:
			var stump_index:int=stage.plan.trees.size()-1
			var stump_record:Dictionary=stage.plan.trees[stump_index]
			var stump_slot:int=stage.tree_slots[stump_index]
			var heights:PackedFloat32Array=stage.light.get_shader_parameter("solid_prop_heights")
			check(stump_record.species==Trees.STUMP and heights[stump_slot]==Trees.STUMP_HEIGHT and stage._resolve(stump_record.position,11.).distance_to(stump_record.position)>=22.9,"Cut stump has low physical shadow and a solid root collider")
		var crate:Dictionary=stage.plan.props[0]
		check(stage.prop_active(crate) and stage.prop_slots.has(crate.id) and crate.loot.is_empty(),"Abandoned supply prop registers collision, shadow and no loot")
		check(stage.break_prop(crate) and not stage.prop_active(crate),"Supply prop can be shattered through the real destructible system")
		check(not stage.exit_reachable(),"Retreat unavailable while enemy remains alive")
		demo._leave_wilderness()
		check(demo._in_encounter(),"Direct attempt to leave before Calm is refused")
		if preview:
			stage.player=stage.plan.bounds.get_center()
			stage.direction=Vector2.RIGHT
			stage.settings.distance=16.
			stage.zoom_distance=-1.
			stage._set_distance(1.)
			stage.mouse_in_window=false
			stage._process(.01)
			stage.painting.queue_redraw()
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join(terrain+".png"))
			if terrain in ["forest","plains"]:
				# Capture morning/evening shadows at same camera and actor
				# location, with unchanged daylight and independent clock.
				var at_center:Vector2=stage.player
				for minute:float in [420.,1020.]:
					demo.run.minutes=minute
					stage._process(.01)
					stage.painting.queue_redraw()
					await process_frame
					await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(out.path_join(terrain+("_morning.png" if minute<720. else "_evening.png")))
					var entries:Array=stage.painting.outdoor_shadow_records
					var hero_shadow:=entries.any(func(r):return Vector2(r.foot).distance_to(stage.player)<3. and r.size.x>10. and r.size.y>8.)
					var foe_shadow:=entries.any(func(r):return Vector2(r.foot).distance_to(stage.enemies[0].pos)<3. and r.size.x>10. and r.size.y>8.)
					check(hero_shadow and foe_shadow and entries.all(func(r):return r.solar==stage.solar_vector()),"Actual hero/enemy native shadows use the same solar vector and floor layer")
				demo.run.minutes=720.
				stage.player=at_center
				stage._process(.01)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join(terrain+"_noon.png"))
				var before_lamp:Image=stage.lit.get_texture().get_image()
				if terrain=="plains":
					var player_start:Vector2=stage.player
					var foe=stage.enemies[0]
					var foe_start:Vector2=foe.pos
					var foe_mode:String=foe.mode
					var foe_stride:float=foe.stride
					var old_clock:float=stage.clock
					var cold_start:int=stage.painting.solar_bake_count
					var cold_usec:int=stage.painting.solar_bake_usec
					for repeat in 2:
						var previous:int=stage.painting.solar_bake_count
						var started:=Time.get_ticks_usec()
						for sample in 12:
							stage.clock=float(sample)*.08
							stage.player=player_start+Vector2(sample*2.,0.)
							stage.direction=Vector2.RIGHT
							stage.velocity=Vector2(50.,0.) if sample in range(4,8) else Vector2.ZERO
							stage.stride=float(sample)*.8
							foe.pos=foe_start+Vector2(-sample*2.,0.)
							foe.mode="walk" if sample in range(4,8) else "idle"
							foe.stride=float(sample)*.8
							stage.swing=stage.swing_duration*(1.-float(sample-8)/4.) if sample>=8 else 0.
							stage.cut=stage.Cut.THRUST
							stage.swing_alt=false
							stage._process(0.)
							stage.painting.queue_redraw()
							await process_frame
							await RenderingServer.frame_post_draw
						print("Solar actor ",("cold" if repeat==0 else "warm")," moving idle/walk/attack: frames 12, new projections ",stage.painting.solar_bake_count-previous,", wall ms ",float(Time.get_ticks_usec()-started)/1000.)
						if repeat==1:check(stage.painting.solar_bake_count-previous<=1,"Repeated moving idle/walk/attack poses reuse cached shadows without texture readback")
					print("Solar pose bakes ",stage.painting.solar_bake_count-cold_start," mean CPU us ",float(stage.painting.solar_bake_usec-cold_usec)/maxi(1,stage.painting.solar_bake_count-cold_start)," peak CPU us ",stage.painting.solar_bake_peak_usec," tree bakes ",Trees.solar_tree_bakes," tree peak CPU us ",Trees.solar_tree_peak_usec)
					stage.player=player_start
					foe.pos=foe_start
					foe.mode=foe_mode
					foe.stride=foe_stride
					stage.clock=old_clock
					stage.velocity=Vector2.ZERO
					stage.swing=0.
					stage._process(0.)
					stage.painting.queue_redraw()
					await process_frame
					await RenderingServer.frame_post_draw
					before_lamp=stage.lit.get_texture().get_image()
				var accessories:Array[String]=stage.inventory.accessories.duplicate()
				var old_condition:Dictionary=stage.inventory.condition.duplicate()
				stage.inventory.accessories.assign(["lantern"])
				stage.inventory.set_condition("lantern",1.,false)
				stage._process(0.)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				check(stage.light.get_shader_parameter("wick")==Vector3.ZERO and stage.light.get_shader_parameter("hand_lamp")==Vector4.ZERO and stage.light.get_shader_parameter("hero_lamp_count")==0 and stage.light.get_shader_parameter("extra_count")==0,"Actual equipped lantern emits no world or character light outdoors")
				var after_lamp:Image=stage.lit.get_texture().get_image()
				var center_pixel:=Vector2(before_lamp.get_size())*.5
				var changed:=0
				var sampled:=0
				# Away from the physical shadow/silhouette of newly equipped
				# lantern, actual scene lighting must remain unchanged.
				for y in range(20,before_lamp.get_height()-20,11):
					for x in range(20,before_lamp.get_width()-20,11):
						var p:=Vector2(x,y)
						if p.distance_to(center_pixel)<100.:continue
						sampled+=1
						if absf(before_lamp.get_pixel(x,y).get_luminance()-after_lamp.get_pixel(x,y).get_luminance())>.025:changed+=1
				check(sampled>300 and changed<sampled*.035,"Actual illuminated background stays stable when mounting a lantern")
				stage.inventory.accessories.assign(accessories)
				stage.inventory.condition=old_condition
				stage.player=Vector2(Land.BOUNDS.position.x+22.,Land.BOUNDS.get_center().y)
				stage._process(.01)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join(terrain+"_chalk.png"))
				stage.player=at_center
				if terrain=="forest":
					var target:Dictionary=stage.plan.trees[0]
					stage.player=Vector2(target.position)-Vector2(0.,36.)
					for _i in range(16):stage._update_cover(.05)
					stage._process(.01)
					stage.painting.queue_redraw()
					await process_frame
					await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(out.path_join("forest-faded.png"))
					var full_tags:Image=stage.surface_buffer.get_texture().get_image()
					var under_tags:Image=stage.painting.underpasses[1].get_texture().get_image()
					var hero_cells:=0
					var faded_cells:=0
					for y in full_tags.get_height():
						for x in full_tags.get_width():
							var tag:=full_tags.get_pixel(x,y)
							var code:=roundi(tag.b*255.)-20
							var index:=code+24*floori(roundi(tag.g*255.)/128.)
							if code>=0 and code<24 and index==stage.tree_slots[0]:
								faded_cells+=1
								var beneath:=under_tags.get_pixel(x,y).b
								if beneath>.375 and beneath<.475:hero_cells+=1
					check(faded_cells>100 and hero_cells>10,"Graphical pass retains whole tree owner and visible underlying hero without mixed tags")
		var foe=stage.enemies[0]
		var foe_id:String=stage.plan.enemies[0].id
		stage.player=foe.pos-Vector2(32.,0.)
		stage.direction=Vector2.RIGHT
		stage.cut=stage.Cut.THRUST
		stage.swing_id+=1
		stage.swing=.06
		foe.hp=.1
		if preview:
			# Graphical sword contact is submitted by the real rendered
			# mask before the next physics tick, unlike the CPU-only path.
			stage._process(.01)
			stage.painting.queue_redraw()
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
		stage._knight(1./60.,Vector2.ZERO,false)
		check(foe.hp<=0. and stage.is_calm(),"Actual weapon physics kills the lone enemy")
		var drops:Array=stage.dropped_loot()
		check(drops.size()==1 and not drops[0].loot.is_empty(),"Real enemy death always exposes a genuine collectible loot record")
		if drops.is_empty():quit(failures+1);return
		var drop:Dictionary=drops[0]
		stage.player=drop.position-Vector2(20,0)
		check(demo.checkpoint(),"Active encounter checkpoints outside dungeon floor ledger")
		demo._resume_slot(demo.run.slot)
		await process_frame
		stage=demo.stage
		_freeze(stage)
		check(demo._in_encounter() and stage.enemies.is_empty() and stage.dropped_loot().size()==1,"Resume restores encounter terrain and unclaimed enemy loot without resurrecting foe")
		check(stage.floor_state.broken.has(rubble.id) and stage.rocks[rubble.index].z<=0.,"Resume preserves broken boulder in its encounter state")
		drop=stage.dropped_loot()[0]
		stage.player=drop.position-Vector2(20,0)
		check(demo.open_cache(drop) and not demo.open_cache(drop),"Encounter loot uses ordinary collection and duplicate protection")
		stage.player=stage.plan.bounds.get_center()
		check(stage.player.distance_to(stage.plan.entry)>62. and stage.exit_reachable(),"Calm encounter enables immediate exit anywhere, not just at the approach")
		demo._interact()
		await process_frame
		check(demo.stage is World and demo.stage.player==at and demo.stage.zoom==2 and demo.stage.facing==Vector2.RIGHT,"Actual interaction returns to exact world coordinate, zoom and heading")
		check(demo.run.floors==original_floors and not demo.run.has("encounter"),"No dungeon floor IDs or anchors touched by wilderness encounter")
	print("Wilderness encounter audit: ",checks," checks, failures ",failures)
	quit(failures)
