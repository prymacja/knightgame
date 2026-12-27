extends SceneTree
# Exercise real new-run entry, legacy migration boundaries, art and physical
# registrations, and floor round-trips without creating any enemies or saves
# outside this isolated test directory.
const Layout=preload("res://expedition/layout.gd")
const Art=preload("res://dungeon_prop_art.gd")
const Paving=preload("res://paving.gd")
const Masonry=preload("res://masonry.gd")
const ShapeData=preload("res://prop_shadow_data.gd")
var failures:=0
var checks:=0
func check(ok:bool, message:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",message)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()

func run()->void:
	check(Art.load_atlases(),"Eight-direction deep prop atlas loaded")
	check(Art.depth_pigment_image.get_size()==Vector2i(512,192) and Art.depth_material_image.get_size()==Vector2i(512,192),"Aligned 3×8 cells at 64 native pixels")
	var art_ok:=true
	for kind:String in Art.DEPTH_KINDS:
		var headings:Dictionary={}
		for facing in range(8):
			var p:Dictionary={"kind":kind,"heading":facing,"position":Vector2.ZERO}
			var row:=Art.shape_index(p)
			if row<24 or row>=ShapeData.ROWS.size(): art_ok=false
			var rect:=Art.cell(p)
			var pigment:=Art.atlas_image(p).get_region(rect)
			var relief:=Art.atlas_image(p,true).get_region(rect)
			headings[pigment.get_data()]=true
			var used:=0
			for y in range(rect.size.y):
				for x in range(rect.size.x):
					var a:=pigment.get_pixel(x,y)
					var b:=relief.get_pixel(x,y)
					if a.a!=b.a or a.a not in [0.,1.]: art_ok=false
					if a.a>0.:
						used+=1
						if b.b*128.>Art.height(p)+.6: art_ok=false
			if used<25 or pigment.get_used_rect().position.x<1 or pigment.get_used_rect().end.x>63: art_ok=false
			if Art.dest(p).size!=Vector2(128,128): art_ok=false
		if headings.size()!=8: art_ok=false
	check(art_ok,"All 24 native art/material cells nonempty, aligned, distinct, correctly anchored and physically height-bounded")
	var tile_ok:=true
	for i in range(3):
		var expected_size:=Vector2(512,512) if i<2 else Vector2(128,128)
		if Paving.DEPTH_TILES[i].get_size()!=expected_size or Paving.DEPTH_MATERIALS[i].get_size()!=expected_size: tile_ok=false
		var art:Image=Paving.DEPTH_TILES[i].get_image()
		if art.is_compressed(): art.decompress()
		for j in range(i):
			var previous:Image=Paving.DEPTH_TILES[j].get_image()
			if previous.is_compressed(): previous.decompress()
			if art.get_data()==previous.get_data(): tile_ok=false
	check(tile_ok,"Three distinct repeatable native floor pigment/material tiles")
	var registration_ok:=true
	var face:=Rect2(-50,124,810,112)
	var strip:=Rect2(0,0,1024,256)
	for theme in range(3):
		var raw:Image=Paving.DEPTH_MATERIALS[theme].get_image()
		if raw.is_compressed(): raw.decompress()
		var registered:=Masonry.registered_wall_tile(theme).get_image()
		var period:=Vector2i(raw.get_width(),Masonry.THEMED_STRIP_TEXELS)
		if registered.get_size()!=period:registration_ok=false
		var offset:=Vector2i(0,raw.get_height()-period.y)
		var pixels:=0
		for region:Dictionary in Masonry.tiled_face_regions(face,period):
			var dest:Rect2=region.dest
			var src:Rect2=region.source
			if dest.size!=src.size*2. or not face.encloses(dest): registration_ok=false
			for y in range(int(src.size.y)):
				for x in range(int(src.size.x)):
					var p:=Vector2i(src.position)+Vector2i(x,y)
					var world:=Vector2i(dest.position)+Vector2i(x,y)*2
					var expected:=Vector2i(posmod(world.x,period.x*2)/2,posmod(world.y-int(face.end.y),period.y*2)/2)
					if p!=expected: registration_ok=false
					var c:=registered.get_pixelv(p)
					var old_pixel:=raw.get_pixelv(p+offset)
					if absi(roundi(c.b*255.)-(240+roundi(old_pixel.b*15.)))>0 or c.g!=1.: registration_ok=false
					if absi(roundi(c.r*255.)-clampi(roundi((128-p.y-.5)*2./128.*255.),0,255))>0: registration_ok=false
					pixels+=1
		if pixels!=int(face.get_area()*.25): registration_ok=false
		var strip_regions:=Masonry.tiled_face_regions(strip,period)
		if strip_regions.size()!=1024/(period.x*2) or strip_regions[0].source!=Rect2(0,0,period.x,period.y): registration_ok=false
	check(registration_ok,"Wall face crops use exact native floor samples, with aligned elevation/owner/mortar data and full-height side repeat")
	# Stable IDs and actor/wall geometry of new vs old; only prop stream
	# differs, plus removed wooden caches in lower environments.
	var generation_ok:=true
	var rare_count:=0
	var selected_seed:=42
	for seed_value:int in [0,1,7,17,42,99,12345]:
		for depth in range(Layout.LEGACY_FLOOR_COUNT):
			var old:=Layout.generate(seed_value,depth)
			var plan:=Layout.generate(seed_value,depth,true)
			if plan.is_empty() or old.is_empty() or not plan.get("progression",false):
				generation_ok=false; continue
			for field in ["walls","enemies","rooms","rocks","breakables","entry","exit","camp","gates"]:
				if plan[field]!=old[field]:
					print("Changed field ",field," seed ",seed_value," depth ",depth)
					generation_ok=false
			if plan.environment!=maxi(0,depth-1): generation_ok=false
			var found:Dictionary={}
			for prop:Dictionary in plan.props:
				found[prop.kind]=true
				if depth<2 and prop.kind in ["urn","sarcophagus","upright_sarcophagus"]+Layout.DEPTH_KINDS: generation_ok=false
				if depth==2 and prop.kind not in ["urn","sarcophagus","brazier"]: generation_ok=false
				if depth==3 and prop.kind not in Layout.DEPTH_KINDS+["brazier"]: generation_ok=false
			if depth==3:
				if not found.has("mineral_deposit") or not found.has("spider_cocoon") or plan.props.size()>10 or not plan.containers.is_empty(): generation_ok=false
				if found.has("explorer_remains"):
					rare_count+=1
					selected_seed=seed_value
			if depth==2 and (not found.has("urn") or not found.has("sarcophagus") or not plan.containers.is_empty()): generation_ok=false
			var grid:=Layout.player_route_grid(plan)
			if not Layout._player_prop_routes_ok(plan,grid):
				print("Route fault seed ",seed_value," depth ",depth)
				generation_ok=false
	check(generation_ok,"28 new plans use only thematic objects, no upright coffin; wall, rock, gate, enemy and route geometry remain valid")
	var legacy_coffins:=Layout.generate(selected_seed,2,true,true)
	var revised_coffins:=Layout.generate(selected_seed,2,true)
	check(legacy_coffins.props.any(func(prop):return prop.kind=="upright_sarcophagus") and not revised_coffins.props.any(func(prop):return prop.kind=="upright_sarcophagus"),"Original themed layout regenerates standing coffins, new plans do not")
	check(not Layout.DESTRUCTIBLES.has("upright_sarcophagus") and Art.shape_index({"kind":"upright_sarcophagus","heading":0})>=0,"Random admin pool excludes standing coffin while authored art remains registered")
	check(rare_count>0 and rare_count<7,"Explorer remains appear only occasionally (%d/7 seeds)"%rare_count)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://progression-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text=str(selected_seed)
	demo._start_run()
	await process_frame
	# Legacy visited floor state is not reinterpreted, while unexplored floors
	# of the same campaign use progression. This models an actual old save.
	demo._state(0).erase("progression")
	demo._state(0).erase("nine_floor_v1")
	demo._state(0).erase("irregular_v1")
	demo._state(0).erase("loot_rules_v2")
	demo._state(0).erase("rare_chests_v2")
	check(demo._progression_mask()==(1<<Layout.FLOOR_COUNT)-2,"Old visited floor excluded, every unvisited floor flagged")
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	var old:=Layout.generate(selected_seed,0)
	Layout.apply_loot_rules(old,stage.floor_state.duplicate(true),selected_seed,0)
	check(stage.plan==old and stage.painting.tiles.environment_theme==-1,"Legacy floor preserves exact old geometry and art; unexposed loot gets revised rules")
	var cache:Dictionary=stage.plan.containers[0]
	check(demo.open_cache(cache) and stage.floor_state.opened.has(cache.id),"Legacy chest remains interactive")
	# Exercise the saved pre-nine-floor themed variant independently.
	demo._state(2).erase("nine_floor_v1")
	demo._state(2).erase("irregular_v1")
	for flag in ["dungeon_fauna_v1","diagonal_masonry_v1","dungeon_lights_camps_v1"]:demo._state(2).erase(flag)
	demo._enter_floor(2)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.plan.get("progression",false) and stage.painting.tiles.environment_theme==1 and stage.floor_state.progression,"Actual middle floor has persisted catacomb theme")
	check(stage.painting.masonry.environment_theme==1 and stage.painting.masonry.wall_pigment==Paving.DEPTH_TILES[1] and stage.painting.masonry.strip_height==256.,"Live catacomb walls bind the same pigment page and complete strip as floor")
	check(stage.light.get_shader_parameter("strip_height")==256. and stage.painting.material.get_shader_parameter("strip_height")==256. and stage.painting.surfaces.material.get_shader_parameter("strip_height")==256.,"Every projected wall shader receives the native strip period")
	check(stage.floor_state.coffin_pool_v2 and not stage.plan.props.any(func(prop):return prop.kind=="upright_sarcophagus"),"Newly visited middle floor persists revised coffin pool")
	# Model an earlier themed saved floor to prove cache invalidation and
	# floor ID compatibility even when revisiting it from a new deeper plan.
	stage.floor_state.erase("coffin_pool_v2")
	stage.floor_state.erase("diagonal_masonry_v1")
	stage.floor_state.erase("dungeon_lights_camps_v1")
	demo._state(3).erase("nine_floor_v1")
	demo._state(3).erase("irregular_v1")
	demo._enter_floor(3)
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.painting.tiles.environment_theme==2 and stage.floor_state.progression,"Actual deepest playable floor uses native scree material")
	check(stage.painting.masonry.wall_pigment==Paving.DEPTH_TILES[2] and stage.painting.masonry.wall_material==Masonry.registered_wall_tile(2),"Live cavern wall registers native scree pigment and paired bevel map")
	var corpse:Dictionary={}
	var deposit:Dictionary={}
	var cocoon:Dictionary={}
	for p:Dictionary in stage.plan.props:
		if p.kind=="explorer_remains": corpse=p
		if p.kind=="mineral_deposit" and (deposit.is_empty() or not p.loot.is_empty()): deposit=p
		if p.kind=="spider_cocoon": cocoon=p
	check(not corpse.is_empty() and not deposit.is_empty() and not cocoon.is_empty() and cocoon.loot.is_empty(),"Live floor contains explorer, mineral deposit and empty silk cocoon")
	if not corpse.is_empty():
		var shadow_index:int=stage.prop_slots[corpse.id]
		var shape_ids:PackedInt32Array=stage.light.get_shader_parameter("solid_prop_kinds")
		check(shape_ids[shadow_index]==26 and not stage.break_prop(corpse),"Explorer remains match shape table and are not destructible")
		var approach_grid:=Layout.player_route_grid(stage.plan)
		var approach:=Layout.prop_approach(approach_grid,Layout.cell_at(stage.plan.entry),corpse,stage.plan)
		var old_position:Vector2=stage.player
		if approach.is_finite(): stage.player=approach
		check(stage.loot_markers(Layout.BOUNDS).any(func(m):return m.position==corpse.position),"Unsearched explorer receives the same post-light loot marker")
		check(demo.open_cache(corpse) and not demo.open_cache(corpse) and stage.prop_active(corpse),"Explorer may be searched once and remains visible")
		check(not stage.loot_markers(Layout.BOUNDS).any(func(m):return m.position==corpse.position),"Searched explorer retains its sprite but no loot marker")
		stage.player=old_position
	if not deposit.is_empty():
		check(stage.prop_remaining_hits(deposit)==2 and stage.break_prop(deposit),"Mineral deposit has two-hit durability, can be destroyed")
		check(not stage.prop_slots.has(deposit.id) and not stage.prop_active(deposit),"Broken deposit removes collision and shadow")
		check(stage.dropped_loot().any(func(p):return p.id==deposit.id)==(not deposit.loot.is_empty()),"Destroyed deposit produces a drop only when its saved roll is nonempty")
		if stage.dropped_loot().any(func(p):return p.id==deposit.id):
			check(demo.open_cache(deposit) and not demo.open_cache(deposit),"Mineral loot collected once")
	demo._enter_floor(0,"resume")
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.floor_state.opened.has(cache.id) and stage.plan==old,"Old visited floor generation and opened cache survive round trip")
	demo._enter_floor(3,"resume")
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	if not corpse.is_empty():
		var restored:Dictionary=stage.prop_for_id(corpse.id)
		check(stage.floor_state.opened.has(corpse.id) and stage.prop_active(restored) and not demo.open_cache(restored),"Searched explorer remains and claim survive floor round trip")
	if not deposit.is_empty():
		var restored:Dictionary=stage.prop_for_id(deposit.id)
		check(stage.floor_state.opened.has(deposit.id)==(not deposit.loot.is_empty()) and not stage.prop_active(restored) and not demo.open_cache(restored),"Broken mineral and any claim survive floor round trip")
	demo._enter_floor(2,"resume")
	await process_frame
	stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	Layout.apply_loot_rules(legacy_coffins,stage.floor_state.duplicate(true),selected_seed,2)
	check(demo._legacy_coffin_mask()&(1<<2)!=0 and stage.plan==legacy_coffins and stage.plan.props.any(func(prop):return prop.kind=="upright_sarcophagus"),"Earlier themed floor regenerates exact legacy object IDs, despite cache previously containing the new floor")
	check(demo.checkpoint(),"Themed run checkpoint succeeds")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.floors[3].progression and saved.floors[3].coffin_pool_v2 and not saved.floors[0].has("progression") and not saved.floors[2].has("coffin_pool_v2"),"On-disk record distinguishes original legacy, earlier themed and revised themed floors")
	print("Dungeon progression audit: ",checks," checks, ",failures," failures")
	quit(failures)
