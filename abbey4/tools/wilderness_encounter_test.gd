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

func test()->void:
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
	check(shapes,"All 11 silhouettes produce species-specific native sun shadows and multi-section trunk/canopy blockers")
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
		check(stage.dungeon_bounds==Land.BOUNDS and stage.roof_fissures.is_empty() and stage.ambient_light()>.9 and stage.light.get_shader_parameter("outdoor_daylight")==1.,"Daylit outdoor bounds use isolated sunlight shader")
		demo.run.minutes=0.
		stage._process(.01)
		check(stage.daylight()==1. and stage.ambient_light()>.9 and stage.light.get_shader_parameter("outdoor_daylight")==1. and demo.run.minutes==0.,"Midnight world time remains unchanged while encounter stays daylit")
		demo.run.minutes=720.
		stage._process(.01)
		check(stage._clear_path(stage.plan.entry,stage.enemies[0].pos),"Real collision path to the foe is clear")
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
			if terrain=="forest":
				# Same location and framing, with only time and actual held
				# light changed. Encounter daylight remains fixed.
				demo.run.minutes=0.
				stage._process(.01)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("forest-midnight-world.png"))
				var accessories:Array[String]=stage.inventory.accessories.duplicate()
				var old_condition:Dictionary=stage.inventory.condition.duplicate()
				stage.inventory.accessories.assign(["lantern"])
				stage.inventory.set_condition("lantern",1.,false)
				stage._process(.01)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("forest-midnight-world-lamp.png"))
				stage.inventory.accessories.assign(accessories)
				stage.inventory.condition=old_condition
				demo.run.minutes=720.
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
				var stump_record:Dictionary=stage.plan.trees[-1]
				stage.player=Vector2(stump_record.position)-Vector2(45.,-8.)
				stage._process(.01)
				stage.painting.queue_redraw()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("stump.png"))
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