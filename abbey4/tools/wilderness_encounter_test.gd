extends SceneTree
const PickerInput=preload("res://tools/encounter_picker_input.gd")

const Land=preload("res://expedition/wilderness_layout.gd")
const Wildlife=preload("res://expedition/wildlife_pool.gd")
const Blade=preload("res://blade.gd")
const Trees=preload("res://expedition/wilderness_art.gd")
const Calendar=preload("res://expedition/run_calendar.gd")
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

func _mask_at(img:Image,origin:Vector2i,cell:Vector2i)->bool:
	var at:=cell-origin
	return Rect2i(Vector2i.ZERO,img.get_size()).has_point(at) and img.get_pixelv(at).a>.5

# Independent reference: source contour and the original shifted cast,
# never the final repaired mask. Includes a one-column enclosed stitch.
func _expected_root_links(art:Dictionary,flare:int,solar:Vector2)->Dictionary:
	var raw_cast:=Trees.image_shadow(art.image,art.anchor,solar)
	var raw:Image=raw_cast.texture.get_image()
	var start:=Vector2i(Vector2(raw_cast.offset)*.5+Trees.TREE_CAST_SHIFT)
	var bottom:Dictionary={}
	for p:Vector2 in art.root_basal:
		var x:=int(p.x)
		bottom[x]=maxi(bottom.get(x,-10000),int(p.y))
	var expected:Dictionary={}
	for x:int in bottom:
		var edge:int=bottom[x]
		var finish:=mini(edge+flare,ceili(float(flare+3)*.5)+int(Trees.TREE_CAST_SHIFT.y))
		for y in range(edge+1,finish+1):
			if not _mask_at(raw,start,Vector2i(x,y)):continue
			for row in range(edge+1,y):expected[Vector2i(x,row)]=true
			break
	for cell:Vector2i in expected.keys():
		if expected.has(cell+Vector2i(2,0)):expected[cell+Vector2i.RIGHT]=true
	return expected
# Compare the actual projected mask to the real production viewport.
# Test the interior of the *irregular cast*, not a convex footprint that
# forces sunlight-facing gaps between branches to become solid shade.
func _check_actual_root_contacts(stage,demo,out:String)->void:
	var original:Array=stage.plan.trees.duplicate(true)
	var old_hives:Array=stage.plan.get("hives",[]).duplicate(true)
	if stage.plan.has("hives"):stage.plan.hives=[]
	var old_scenery:Array=stage.plan.get("scenery",[]).duplicate(true)
	for prop:Dictionary in stage.plan.get("scenery",[]):prop.position=Vector2(-12000.,-12000.)
	var old_player:Vector2=stage.player
	var old_time:float=demo.run.minutes
	# This is an isolated one-tree shadow fixture. The new outdoor packs
	# can cast legitimate additional shadows across the probe's formerly
	# sunlit ground. Preserve their live records but park their sprites
	# outside the test camera for both control and shaded captures.
	var old_foe_positions:Array[Vector2]=[]
	for foe in stage.enemies:
		old_foe_positions.append(foe.pos)
		foe.pos=Vector2(-9000.-40.*old_foe_positions.size(),-9000.)
	var group:CanvasItem=stage.painting.outdoor_shadow_layer.get_parent()
	var prior_shadow_visibility:=group.visible
	# The draw callback owns the daylight-scaled opacity, so hide the
	# production layer for the control capture instead of overriding its uniform.
	var site:Vector2=stage.plan.bounds.get_center()+Vector2(1.3,-95.7)
	for i in stage.plan.trees.size():
		stage.plan.trees[i].position=Vector2(-9000.-i*40.,-9000.)
	stage.player=site+Vector2(0.,170.)
	stage.direction=Vector2.RIGHT
	stage.mouse_in_window=false
	var core_total:=0
	var core_full:=0
	var lit_confirmed:=0
	var bad_samples:=0
	var clear_total:=0
	var clear_unchanged:=0
	var link_total:=0
	var link_dark:=0
	var marked_total:=0
	var marked_dark:=0
	for species in 11:
		stage.plan.trees[0].species=species
		stage.plan.trees[0].position=site
		var art:=Trees.tree(species)
		var dest:=Trees.tree_rect(stage.plan.trees[0])
		var anchor_world:Vector2=dest.position+Vector2(art.anchor)*2.
		var flare:int=Trees.ROOT_FLARE_ROWS[species]
		for minute:float in [420.,720.,1020.]:
			# Keep the original geometric/lighting fixture at the exact
			# same *solar* phase in a seasonal campaign. This preserves
			# the original strong lit-buffer and shade thresholds.
			var campaign_minute:=Calendar.at_solar_minute(0.,minute)
			demo.run.minutes=campaign_minute
			stage._process(0.)
			stage.painting.queue_redraw()
			group.hide()
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var unshaded:Image=stage.world_buffer.get_texture().get_image()
			var unshaded_lit:Image=stage.lit.get_texture().get_image()
			var surface:Image=stage.surface_buffer.get_texture().get_image()
			# In this isolated tree fixture, the categorical ground material
			# is constant and dominates the camera. Sample that actual encoded
			# color rather than hard-coding renderer color-space conversions.
			var ground_counts:Dictionary={}
			var ground_code:=""
			var ground_count:=0
			for sy in range(8,surface.get_height()-8,16):
				for sx in range(8,surface.get_width()-8,16):
					var key:=surface.get_pixel(sx,sy).to_html(false)
					ground_counts[key]=ground_counts.get(key,0)+1
					if int(ground_counts[key])>ground_count:
						ground_count=ground_counts[key]
						ground_code=key
			group.show()
			stage.painting.queue_redraw()
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var shaded:Image=stage.world_buffer.get_texture().get_image()
			var shaded_lit:Image=stage.lit.get_texture().get_image()
			var expected_ratio:=1.-.32*float(stage.daylight())
			var cast:=Trees.sun_shadow(species,Trees.sun_slot(campaign_minute))
			var mask:Image=cast.texture.get_image()
			var origin:=Vector2i(Vector2(cast.offset)*.5)
			var links:=_expected_root_links(art,flare,stage.solar_vector())
			for y in range(-flare-3,flare+7):
				for x in range(-art.image.get_width()/2,art.image.get_width()/2):
					var sample:=Vector2i(x,y)
					var src:=Vector2i(art.anchor)+sample
					if Rect2i(Vector2i.ZERO,art.image.get_size()).has_point(src) and art.image.get_pixelv(src).a>.5:continue
					var core:=true
					var clear:=true
					for step:Vector2i in [Vector2i.ZERO,Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
						var covered:=_mask_at(mask,origin,sample+step)
						core=core and covered
						clear=clear and not covered
					var is_link:=links.has(sample)
					if not core and not clear and not is_link:continue
					var world:=anchor_world+Vector2(sample)*2.+Vector2.ONE
					var at:=Vector2i((stage.world_buffer.canvas_transform*(world+stage.painting.position)).floor())
					if not Rect2i(Vector2i.ZERO,unshaded.get_size()).has_point(at):continue
					# The shadow group is a ground layer: exclude real overdraw
					# from scenery or actors using the categorical grass tag.
					if surface.get_pixelv(at).to_html(false)!=ground_code:continue
					var base:=unshaded.get_pixelv(at).get_luminance()
					if base<.08:continue
					var ratio:=shaded.get_pixelv(at).get_luminance()/base
					var lit_delta:=unshaded_lit.get_pixelv(at).get_luminance()-shaded_lit.get_pixelv(at).get_luminance()
					if is_link:
						link_total+=1
						var dark:=ratio<1.-(1.-expected_ratio)*.65 and lit_delta>.008
						if dark:link_dark+=1
						# Four actual probes under separated willow root tips.
						if species==4 and minute==720. and sample in [Vector2i(-24,-3),Vector2i(-11,-3),Vector2i(11,-3),Vector2i(26,-3)]:
							marked_total+=1
							if dark:marked_dark+=1
					if core:
						core_total+=1
						if absf(ratio-expected_ratio)<.025:core_full+=1
						else:
							if bad_samples<12:print("Core sample discrepancy ",species,"/",minute," ",sample," ratio ",ratio," delta ",lit_delta)
							bad_samples+=1
						if lit_delta>.008:lit_confirmed+=1
					elif clear:
						clear_total+=1
						if absf(ratio-1.)<.012:clear_unchanged+=1
			if not out.is_empty():
				var suffix:=("morning" if minute<720. else ("evening" if minute>720. else "noon"))
				if species==4:root.get_texture().get_image().save_png(out.path_join("willow_root_"+suffix+".png"))
				var center:=Vector2i((stage.world_buffer.canvas_transform*(anchor_world+stage.painting.position)).floor())
				var crop:=Rect2i(center-Vector2i(48,24),Vector2i(96,48)).intersection(Rect2i(Vector2i.ZERO,shaded_lit.get_size()))
				if crop.has_area():
					var detail:=shaded_lit.get_region(crop)
					detail.resize(crop.size.x*4,crop.size.y*4,Image.INTERPOLATE_NEAREST)
					detail.save_png(out.path_join("root_%02d_%s.png"%[species,suffix]))
	group.visible=prior_shadow_visibility
	stage.plan.trees=original
	if stage.plan.has("hives"):stage.plan.hives=old_hives
	if stage.plan.has("scenery"):stage.plan.scenery=old_scenery
	for i in old_foe_positions.size():stage.enemies[i].pos=old_foe_positions[i]
	stage.player=old_player
	demo.run.minutes=old_time
	stage._process(0.)
	stage.painting.queue_redraw()
	check(core_total>3000 and core_full==core_total and lit_confirmed==core_total,"Actual interior cells of the smaller tree shadow retain the production daylight-scaled shade across all species and three sun times")
	check(clear_total>3000 and clear_unchanged==clear_total,"Ground outside the compact mask remains sunlit")
	check(link_total>200 and link_dark==link_total,"Every independently identified root-to-cast gap is dark in the actual game pixels")
	check(marked_total==4 and marked_dark==4,"All four exposed willow root-tip gap probes are shaded")
	print("Actual root-to-cast links: ",link_dark,"/",link_total," shade; four willow probes ",marked_dark,"/",marked_total)
	print("Actual irregular cast: ",core_full,"/",core_total," full shade; ",lit_confirmed," lit-buffer confirmations; ",clear_unchanged,"/",clear_total," clear cells remain lit")
# Low animals and flying clouds do not occupy the old human/demon
# contact height. Find an actual native sword mask contact rather than
# forcing the old single-species 32-unit thrust to hit every silhouette.
func finish_native_contact(stage,foe)->bool:
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm=""
	stage.inventory.set_condition("sword",1.,false)
	stage.guard=false
	foe.hp=.1
	for h in 8:
		var axis:=Vector2.from_angle(h*TAU/8.)
		for distance:float in [30.,42.,54.,66.,78.,90.]:
			var origin:Vector2=foe.pos-axis*distance
			if not stage._actor_position_clear(origin,11.) or not stage._clear_path(origin,foe.pos):continue
			stage.player=origin
			stage.direction=axis;stage.hold_direction=axis
			for phase:float in [.85,.7,.58,.46,.32,.20]:
				stage.swing_id+=1
				stage.swing_duration=Blade.attack_duration("sword",false)
				stage.swing=Blade.release_time("sword")*phase
				stage.attack_pose_hold=true;stage.swing_alt=false;stage.cut=0
				stage.strike_condition_id=stage.swing_id
				stage.strike_condition_weapon="sword"
				stage.strike_condition_factor=stage.inventory.weapon_multiplier("sword")
				stage.painting.trace_headless()
				if stage.painting.touched.get(foe,-1)!=stage.swing_id:continue
				stage._sweep()
				if foe.hp<=0.:
					stage.swing=0.;stage.attack_pose_hold=false;return true
	stage.swing=0.;stage.attack_pose_hold=false;return false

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
	# Audit the forest cover transition at native pitch across three seeds.
	# No jumps from the forest pigment to a full-strength meadow pixel.
	var soft:=true
	var variation:=true
	var largest_jump:=0.
	for seed_value:int in [42,-72,8192]:
		var field:=Trees.forest_field(seed_value)
		var low:=1.
		var high:=0.
		for y in range(-176,177,4):
			for x in range(-288,289,4):
				var at:=Vector2(x*2,y*2)
				var w:=Trees.forest_grass_mix(field,at)
				var dx:=absf(w-Trees.forest_grass_mix(field,at+Vector2(2,0)))
				var dy:=absf(w-Trees.forest_grass_mix(field,at+Vector2(0,2)))
				largest_jump=maxf(largest_jump,maxf(dx,dy))
				soft=soft and w>=.039 and w<=.441 and dx<.06 and dy<.06
				low=minf(low,w)
				high=maxf(high,w)
		variation=variation and high-low>.15
	check(soft and variation,"Forest grass density is coherent, softly blended, varied, and never replaces the base pigment with full grass pixels")
	print("Largest native neighbour forest blend change: ",largest_jump)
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
	var all_shifted:=true
	var contact_preserved:=true
	var compact:=true
	var added_peak:=0
	var all_linked:=true
	var total_links:=0
	for species in Trees.TREE_PATHS.size()+1:
		var source:=Trees.tree(species)
		var art:Image=source.image
		var anchor:Vector2=source.anchor
		for solar:Vector2 in [Trees.sun_vector(Trees.sun_slot(420.)),Trees.sun_vector(Trees.sun_slot(720.)),Trees.sun_vector(Trees.sun_slot(1020.)),Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			var cast:=Trees.tree_cast(art,anchor,solar,source.root_basal,Trees.ROOT_FLARE_ROWS[species])
			var pure:=Trees.image_shadow(art,anchor,solar)
			var mask:Image=cast.texture.get_image()
			var raw:Image=pure.texture.get_image()
			var origin:=Vector2i(Vector2(cast.offset)*.5)
			var shifted:=Vector2i(Vector2(pure.offset)*.5+Trees.TREE_CAST_SHIFT)
			var support:Dictionary={}
			var links:=_expected_root_links(source,Trees.ROOT_FLARE_ROWS[species],solar)
			for point:Vector2 in source.root_basal:
				var p:=Vector2i(point)
				support[p]=true
				support[Vector2i((point+solar.normalized()*1.5).round())]=true
				contact_preserved=contact_preserved and _mask_at(mask,origin,p)
			for p:Vector2i in links:
				all_linked=all_linked and _mask_at(mask,origin,p)
				support[p]=true
				total_links+=1
			for y in raw.get_height():
				for x in raw.get_width():
					if raw.get_pixel(x,y).a>.5:all_shifted=all_shifted and _mask_at(mask,origin,shifted+Vector2i(x,y))
			var extra:=0
			for y in mask.get_height():
				for x in mask.get_width():
					if mask.get_pixel(x,y).a<.5:continue
					var p:=origin+Vector2i(x,y)
					if _mask_at(raw,shifted,p) or support.has(p):continue
					extra+=1
					compact=compact and absi(p.y-int(Trees.TREE_CAST_SHIFT.y))<=Trees.ROOT_FLARE_ROWS[species]+3
					for direction:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
						var a:=p+direction
						var b:=p+direction*2
						compact=compact and (_mask_at(raw,shifted,a) or support.has(a) or _mask_at(raw,shifted,b) or support.has(b))
			added_peak=maxi(added_peak,extra)
			# Tiny pinhole repairs are bounded; the bulk of the earlier
			# shadow is translated, not expanded with a polygon.
			compact=compact and extra<=maxi(20,int(source.root_basal.size()*.60))
	check(all_shifted,"Every species and seven directions preserve the complete original directional cast shifted by three native pixels")
	check(contact_preserved,"Exact irregular basal root cells stay attached across all sun directions")
	check(compact,"Only bounded pinholes are filled apart from the exact per-column root links and short sweeps")
	check(all_linked and total_links>600,"All independent source-to-cast gap pixels are opaque across eleven trees and seven directions")
	print("Independent root-to-cast links: ",total_links)
	print("Maximum local pinhole additions: ",added_peak," native pixels")
	check(shapes,"All 11 silhouettes produce species-specific native sun shadows and multi-section trunk/canopy blockers")
	var dawn:=Trees.sun_vector(Trees.sun_slot(420.))
	var noon:=Trees.sun_vector(Trees.sun_slot(720.))
	var dusk:=Trees.sun_vector(Trees.sun_slot(1020.))
	check(dawn.x<-.5 and dusk.x>.5 and noon.length()<dawn.length() and noon.length()<dusk.length(),"Sun angles move east/west and cast longer shadows in morning/evening")
	check(Trees.sun_slot(0.)==Trees.sun_slot(720.) and Trees.sun_slot(1439.)==Trees.sun_slot(720.),"Unused solar projection slots fall back to noon in complete darkness")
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
		PickerInput.click(root,demo)
		await PickerInput.wait_for_encounter(demo)
		await process_frame
		await process_frame
		check(demo.run.location=="encounter" and demo._in_encounter(),"Actual V input starts "+terrain+" encounter")
		if not demo._in_encounter(): quit(failures+1);return
		var stage=demo.stage
		_freeze(stage)
		check(stage.plan.terrain==terrain and stage.enemies.size()==stage.plan.enemies.size() and stage.enemies.size() in range(1,13) and stage.plan.enemies.all(func(e):return Wildlife.allowed_encounter_sprite(e.sprite)) and stage.plan.walls.is_empty(),"Complete versioned wildlife/bandit encounter, no dungeon masonry")
		check(stage.dungeon_bounds==Land.WIDE_BOUNDS and stage.roof_fissures.is_empty() and stage.ambient_light()>=.5 and stage.light.get_shader_parameter("outdoor_daylight")==1.,"Daylit outdoor bounds use neutral isolated sunlight shader")
		demo.run.minutes=0.
		stage._process(.01)
		check(stage.daylight()==0. and stage.ambient_light()>0. and stage.light.get_shader_parameter("outdoor_daylight")==0. and stage.light.get_shader_parameter("outdoor_scene") and demo.run.minutes==0.,"Midnight encounter uses moon fill and no sun")
		demo.run.minutes=720.
		stage._process(.01)
		check(stage.enemies.all(func(e):return stage._clear_path(stage.plan.entry,e.pos,e.radius)),"Real collision paths to all encounter foes are clear")
		check(stage.light.get_shader_parameter("wick")==Vector3.ZERO and stage.light.get_shader_parameter("actor_shadow_count")==0,"Full daylight disables player lamp emission and dynamic actor-light blockers")
		check(stage._resolve(stage.dungeon_bounds.position-Vector2(40,40),11.).distance_to(stage.dungeon_bounds.position)<.01,"Chalk perimeter matches the actual center collision clamp")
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
				stage.player=Vector2(stage.dungeon_bounds.position.x+22.,stage.dungeon_bounds.get_center().y)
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
			check((stump_record.species==Trees.STUMP and heights[stump_slot]==Trees.STUMP_HEIGHT and stage._resolve(stump_record.position,11.).distance_to(stump_record.position)>=22.9) if Land.regional_obstacle_roll(stage.wilderness.seed,terrain).cut_stump else stage.plan.trees.all(func(t):return t.species!=Trees.STUMP),"Cut stump follows regional roll; when present has low shadow and solid root")
		if not stage.plan.props.is_empty():
			var crate:Dictionary=stage.plan.props[0]
			check(stage.prop_active(crate) and stage.prop_slots.has(crate.id) and crate.loot.is_empty(),"Abandoned supply prop registers collision, shadow and no loot")
			check(stage.break_prop(crate) and not stage.prop_active(crate),"Supply prop can be shattered through the real destructible system")
		else:
			check(not Land.regional_obstacle_roll(stage.wilderness.seed,terrain).supply,"Absent supply agrees with regional roll")
			check(stage.plan.props.is_empty(),"No indoor furniture in the absent supply slot")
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
				stage.player=Vector2(stage.dungeon_bounds.position.x+22.,stage.dungeon_bounds.get_center().y)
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
		var initial_foes:int=stage.enemies.size()
		var initial_hostiles:int=stage.enemies.filter(func(e):return not e.incidental_wildlife).size()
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
		if foe.hp>0.:finish_native_contact(stage,foe)
		check(foe.hp<=0. and stage.is_calm()==(initial_hostiles==1),"Actual weapon physics kills the first enemy and only calms a solo fight")
		# Exercise the common kill hook for the rest, preserving the real
		# weapon contact proof above and independent per-actor loot ledger.
		for other in stage.enemies:
			if other.hp>0.:other.hp=0.;stage._finish_enemy_death(other,Vector2.RIGHT)
		var drops:Array=stage.dropped_loot()
		var loot_before:Array=drops.duplicate(true)
		check(stage.is_calm() and stage.floor_state.corpses.size()==initial_foes and drops.all(func(d):return not d.loot.is_empty()),"All deaths are independently recorded; only genuine nonempty loot creates markers")
		if not drops.is_empty():stage.player=drops[0].position-Vector2(20,0)
		check(demo.checkpoint(),"Active encounter checkpoints outside dungeon floor ledger")
		demo._resume_slot(demo.run.slot)
		await process_frame
		stage=demo.stage
		_freeze(stage)
		check(demo._in_encounter() and stage.enemies.is_empty() and stage.dropped_loot()==loot_before,"Resume restores encounter terrain and exact unclaimed loot without resurrecting any foe")
		check(stage.floor_state.broken.has(rubble.id) and stage.rocks[rubble.index].z<=0.,"Resume preserves broken boulder in its encounter state")
		if not loot_before.is_empty():
			var drop:Dictionary=stage.dropped_loot()[0]
			stage.player=drop.position-Vector2(20,0)
			check(demo.open_cache(drop) and not demo.open_cache(drop),"Encounter loot uses ordinary collection and duplicate protection")
		else:check(stage.dropped_loot().is_empty(),"Empty animal loot stays empty after re-entry")
		# A larger group leaves several legitimate loot markers. The normal
		# nearby-loot preference must be respected; choose another clear
		# interior site rather than expecting retreat to take priority.
		var retreat:=Vector2.INF
		var center:Vector2=stage.plan.bounds.get_center()
		for x in range(-150,151,30):
			for y in range(-150,151,30):
				var candidate:=center+Vector2(x,y)
				if candidate.distance_to(stage.plan.entry)>62. and stage._actor_position_clear(candidate,11.) and stage.dropped_loot().all(func(d):return d.position.distance_to(candidate)>64.):retreat=candidate;break
			if retreat.is_finite():break
		check(retreat.is_finite() and stage.exit_reachable(),"Calm encounter enables immediate exit anywhere, not just at the approach")
		if not retreat.is_finite():quit(failures+1);return
		stage.player=retreat
		demo._interact()
		await process_frame
		await process_frame
		PickerInput.click(root,demo,"Exit to Map")
		await process_frame
		check(demo.stage is World and demo.stage.player==at and demo.stage.zoom==2 and demo.stage.facing==Vector2.RIGHT,"Actual interaction returns to exact world coordinate, zoom and heading")
		if not demo.stage is World:quit(failures+1);return
		check(demo.run.floors==original_floors and not demo.run.has("encounter"),"No dungeon floor IDs or anchors touched by wilderness encounter")
	print("Wilderness encounter audit: ",checks," checks, failures ",failures)
	quit(failures)
