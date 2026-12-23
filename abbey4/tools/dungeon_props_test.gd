extends SceneTree

const Layout=preload("res://expedition/layout.gd")
const Art=preload("res://dungeon_prop_art.gd")
const Store=preload("res://expedition/run_store.gd")
const Rig=preload("res://wardrobe.gd")
var failures:=0
var latency:bool="--latency" in OS.get_cmdline_user_args()
func check(ok:bool,word:String)->void:
	print("PASS " if ok else "FAIL ",word)
	if not ok: failures+=1

# Independent original mask sampler, to ensure the byte-scan has precisely
# the same results for both hits and empty space across all nearby props.
func reference_overlap(scene,prop:Dictionary)->bool:
	if not scene.tracing: return false
	var sprite:=Art.dest(prop)
	var size:Vector2i=scene.knight.spark.get_size()
	var area:=sprite.intersection(Rect2(scene.trace_top,Vector2(size)*2.))
	if not area.has_area(): return false
	for y in range(floori(area.position.y*.5),ceili(area.end.y*.5)):
		for x in range(floori(area.position.x*.5),ceili(area.end.x*.5)):
			var point:=Vector2(x*2+1,y*2+1)
			var local:=Vector2i((point-scene.trace_top)*.5)
			if not Rect2i(Vector2i.ZERO,size).has_point(local): continue
			if scene.knight.spark.get_pixelv(local).a<=.13 and scene._sword_motion_zone(local)==Rig.SwordZone.NONE and not scene._mace_motion_hit(local): continue
			if Art.sample(prop,point).a>.5: return true
	return false

func _initialize()->void:
	run.call_deferred()

func run()->void:
	check(Art.load_atlases(),"Native albedo and normal/height atlases loaded")
	check(Art.pigment_image.get_size()==Vector2i(512,512) and Art.material_image.get_size()==Art.pigment_image.get_size()
		and Art.stack_image.get_size()==Vector2i(768,672) and Art.stack_material_image.get_size()==Art.stack_image.get_size()
		and Art.furniture_image.get_size()==Vector2i(768,768) and Art.furniture_material_image.get_size()==Art.furniture_image.get_size(),"Three paired native atlases aligned")
	var coverage:=0
	var mismatch:=0
	var distinct_normals:=0
	for kind in Art.KINDS:
		for heading in range(8):
			var prop:={"kind":kind,"heading":heading}
			var a:=Art.atlas_image(prop)
			var b:=Art.atlas_image(prop,true)
			var cell:=Art.cell(prop)
			var used:=0
			var normals:Dictionary={}
			for y in range(cell.position.y,cell.end.y):
				for x in range(cell.position.x,cell.end.x):
					var albedo:=a.get_pixel(x,y)
					var material:=b.get_pixel(x,y)
					if albedo.a!=material.a or albedo.a not in [0.,1.]: mismatch+=1
					if albedo.a<.5: continue
					used+=1
					normals[Vector2i(roundi(material.r*15.),roundi(material.g*15.))]=true
			if used>0: coverage+=1
			if normals.size()>=2: distinct_normals+=1
	check(coverage==Art.KINDS.size()*8 and mismatch==0 and distinct_normals==Art.KINDS.size()*8,"All legacy and new aligned silhouettes and distinct physical face normals")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://dungeon-props-regression-"+str(Time.get_ticks_usec()) if latency else "user://dungeon-props-regression"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	# Exercise the exact original saved-layout showcase. The new thematic
	# progression has its own live integration test.
	demo._state(0).progression=false
	demo._state(0).nine_floor_v1=false
	demo._state(0).irregular_v1=false
	demo._state(0).rare_chests_v2=false
	await process_frame
	demo._enter_floor(0)
	await process_frame
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	if latency:
		demo.set_process(false)
		var marks:Array=[]
		for i in 4300:
			marks.append({"rect":Rect2(620+posmod(i*13,420),180+posmod(i*19,280),4,4),"color":Color("64171b",.85)})
		stage.painting.paving.remains.assign(marks)
		stage.painting.paving.queue_redraw()
		for depth in range(1,8): demo.run.floors[depth]={"marks":marks.duplicate()}
		check(demo.checkpoint(),"Warm eight-floor populated save before contact")
		await process_frame
		if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	var props:Array=stage.plan.props
	var kinds:Dictionary={}
	for prop:Dictionary in props: kinds[prop.kind]=true
	check(props.size()>=27 and kinds.size()==23 and stage.prop_collision.size()==props.size(),"Game Demo first floor contains every kind and all physical props")
	var heights:PackedFloat32Array=stage.light.get_shader_parameter("solid_prop_heights")
	check(heights.size()==Art.MAX_PROPS and stage.light.get_shader_parameter("solid_prop_count")==props.size() and heights.count(0.)==Art.MAX_PROPS-props.size(),"All props registered as height-limited shadow blockers")
	var grid:AStarGrid2D=stage.player_grid()
	var start:Vector2i=stage._cell(stage.plan.entry,grid)
	check(not grid.get_id_path(start,stage._cell(stage.plan.exit,grid)).is_empty(),"Actual runtime path grid preserves exit")
	var blocked:=0
	var approach:=0
	for prop:Dictionary in props:
		var box:=Layout.prop_bounds(prop)
		var resolved:Vector2=stage._resolve(prop.position,11.)
		if not box.grow(10.9).has_point(resolved): blocked+=1
		else: print("Collision resolution inside ",prop.id," ",prop.position," -> ",resolved)
		var point:=Layout.prop_approach(grid,start,prop,stage.plan)
		if point.is_finite():
			stage.player=point
			if stage.prop_reachable(prop): approach+=1
			else: print("Unreachable ",prop.id," ",prop.kind," from ",point)
		else: print("No player-grid approach ",prop.id," ",prop.kind," at ",prop.position)
	check(blocked==props.size(),"All props repel the real player hitbox, including wall-snapped and elongated ones")
	check(approach==props.size(),"All props retain a reachable exposed interaction face (%d/%d)" % [approach,props.size()])
	var brazier:Dictionary={}
	for prop:Dictionary in props:
		if prop.kind=="brazier":
			brazier=prop
			break
	check(not brazier.is_empty() and not stage.break_prop(brazier) and stage.prop_active(brazier),"Brazier is physically solid and indestructible")
	var fixture:Dictionary={}
	for f:Dictionary in stage.plan.fixtures:
		if f.id==brazier.fixture_id: fixture=f
	stage.light_fixture(fixture)
	var grounds:PackedVector3Array=stage.light.get_shader_parameter("fixture_grounds")
	var support_ok:=false
	for entry in grounds:
		if int(entry.z)==Art.FIRST_OWNER+props.find(brazier): support_ok=true
	check(support_ok,"Brazier flame uses its own physical support ID")
	# Test actual sword sweeps against each family on the production floor;
	# search a safe approach and release pose, then execute real contact.
	stage.enemies.clear()
	stage.inventory.body.right_arm="sword"
	stage.inventory.body.left_arm="shield"
	stage.phase=stage.Phase.FIGHT
	stage.swing_duration=.495
	stage.attack_pose_hold=true
	stage.swing=.1824
	stage.cut=0
	var smashed:=0
	var first_drop:Dictionary={}
	for kind in Art.BASE_KINDS:
		if kind=="brazier": continue
		var target:Dictionary={}
		for prop:Dictionary in props:
			if prop.kind==kind and stage.prop_active(prop) and prop.breakable:
				target=prop
				break
		if target.is_empty(): continue
		var got:=false
		for heading in range(8):
			if got: break
			var direction:=Vector2.from_angle(heading*PI/4.)
			for distance in [38.,48.,58.,68.,78.]:
				var desired:Vector2=(target.position-direction*distance).snapped(Vector2(2,2))
				if stage._resolve_player(desired).distance_to(desired)>1.: continue
				stage.player=desired
				stage.direction=direction
				stage.hold_direction=direction
				if not stage.prop_reachable(target): continue
				stage.swing_id+=1
				stage.painting.trace_headless()
				if not stage.painting.overlaps_prop(target): continue
				check(props.all(func(p):return stage.painting.overlaps_prop(p)==reference_overlap(stage.painting,p)),"Byte contact equals original native mask for all floor props")
				var previous_count:int=stage.prop_collision.size()
				var hit_start:=Time.get_ticks_usec()
				stage._sweep()
				if latency:
					print("Actual prop hit ",kind," CPU ms: ",float(Time.get_ticks_usec()-hit_start)/1000.)
					var probe:=Time.get_ticks_usec()
					stage.snapshot()
					print("Snapshot alone ms: ",float(Time.get_ticks_usec()-probe)/1000.)
					probe=Time.get_ticks_usec()
					check(demo.store.save_run(demo.run,true)==OK,"Repeated exact checkpoint probe")
					print("Store alone ms: ",float(Time.get_ticks_usec()-probe)/1000.)
					var frame_start:=Time.get_ticks_usec()
					stage._process(0.)
					await process_frame
					if DisplayServer.get_name()!="headless":
						await RenderingServer.frame_post_draw
						stage.lit.get_texture().get_image()
					print("Actual prop post-hit frame ms: ",float(Time.get_ticks_usec()-frame_start)/1000.)
				got=stage.floor_state.broken.has(target.id)
				if got:
					check(stage.prop_collision.size()<previous_count and stage.light.get_shader_parameter("solid_prop_heights")[props.find(target)]==0.,"Real strike removes "+kind+" collision and shadow")
					var chunks:Array=stage.painting.chunks
					check(chunks.any(func(c):return c.get("debris",false) and c.has("fragment")),"Real "+kind+" burst samples sprite texture")
					check(chunks.all(func(c):return not c.get("debris",false) or (c.has("fragment_region") and c.fragment_region.size==Vector2(c.fragment_image.get_size()))),"Debris uses native atlas region, not new GPU texture")
					if first_drop.is_empty() and not target.loot.is_empty(): first_drop=target
					smashed+=1
					break
		check(got,"Real sword swing intersects "+kind+" native silhouette")
	check(smashed==7,"Every breakable family smashed through actual attack path")
	var routing_mismatch:=0
	for radius:int in stage.grids:
		var incremental:AStarGrid2D=stage.grids[radius]
		var rebuilt:AStarGrid2D=stage._navigation_grid(radius)
		for y in range(incremental.region.position.y,incremental.region.end.y):
			for x in range(incremental.region.position.x,incremental.region.end.x):
				var cell:=Vector2i(x,y)
				if incremental.is_point_solid(cell)!=rebuilt.is_point_solid(cell): routing_mismatch+=1
	check(routing_mismatch==0,"Local destruction route updates match full rebuild")
	var dropped:Array=stage.dropped_loot()
	check(not first_drop.is_empty() and dropped.any(func(p):return p.id==first_drop.id),"Destroyed container leaves persistent loot")
	var before_gold:int=demo.inventory.gold
	var before_food:int=demo.run.food
	var before_fuel:int=demo.run.fuel
	var before_potion:int=demo.run.potion
	var reward:Dictionary=demo.cache_rewards(first_drop)
	var expected_gold:int=reward.get("gold",0)
	for item in reward:
		if demo.inventory.ITEMS.has(item) and item!="torch" and demo.inventory.owns(item):
			expected_gold+=maxi(1,floori(float(demo.inventory.ITEMS[item].price)*.5))*int(reward[item])
	check(demo.open_cache(first_drop) and not demo.open_cache(first_drop),"Dropped loot can be collected once")
	check(demo.inventory.gold-before_gold==expected_gold and demo.run.food-before_food==reward.get("food",0) and demo.run.fuel-before_fuel==reward.get("fuel",0) and demo.run.potion-before_potion==reward.get("potion",0),"Loot awards exact base plus deterministic bonus and duplicate conversion")
	# Settle debris without generating a flesh spill.
	var settle_start:=Time.get_ticks_usec()
	for i in 100: stage.painting.advance(1./60.)
	if latency: print("100 debris physics frames ms: ",float(Time.get_ticks_usec()-settle_start)/1000.)
	check(stage.painting.chunks.is_empty() and not stage.painting.paving.remains.is_empty(),"Textured debris settles into persistent dry marks")
	if latency:
		var sample:Array=stage.painting.paving.remains.duplicate()
		var blood:Dictionary={"rect":Rect2(18,18,4,4),"color":Color("64171b",.85)}
		stage.painting.paving.remains.clear()
		stage.painting.paving.remains.append(blood)
		for n in 1100:
			stage.painting.paving.remains.append({"rect":Rect2(n*2,22,2,2),"color":Color.SADDLE_BROWN,"decorative":true})
		var compact:Array=stage.painting.snapshot_remains(true)
		check(compact.size()==769 and compact[0]==blood and stage.painting.paving.remains.size()==1101,"Save compaction retains blood and bounded fragments without altering live art")
		stage.painting.paving.remains.assign(sample)
	check(demo.checkpoint(),"Destroyed props and unclaimed drops checkpoint")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	var state:Dictionary=saved.floors[0]
	check(state.broken.has(first_drop.id) and state.opened.has(first_drop.id),"Destruction and collection saved by stable prop ID")
	demo._enter_floor(0,"resume")
	await process_frame
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	check(not stage.prop_active(first_drop) and stage.light.get_shader_parameter("solid_prop_heights")[props.find(first_drop)]==0.,"Resume does not resurrect smashed prop, shadow or hitbox")
	check(not stage.dropped_loot().any(func(p):return p.id==first_drop.id),"Loot does not duplicate on resume")
	print("Dungeon props runtime failures ",failures)
	quit(failures)
