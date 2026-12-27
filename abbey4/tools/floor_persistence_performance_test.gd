extends SceneTree
# Actual generated expedition stages, not synthetic timing mocks.
const Layout=preload("res://expedition/layout.gd")
const Rig=preload("res://wardrobe.gd")
var failures:=0
var checks:=0
var baseline:bool="--baseline" in OS.get_cmdline_user_args()
var profile:bool=baseline or "--profile" in OS.get_cmdline_user_args()
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(msg)
func ms(started:int)->float:
	return snappedf(float(Time.get_ticks_usec()-started)/1000.,.01)
func radii(stage)->Array:
	var expected:Array=[]
	for d in stage.enemies:
		if d.hp>0. and not expected.has(int(d.radius)): expected.append(int(d.radius))
	if stage.follower_party!=null and not stage.follower_party.actors.is_empty() and not expected.has(13):
		expected.append(13)
	expected.sort()
	return expected
func freeze(stage)->void:
	stage.set_process(false)
	stage.set_physics_process(false)
func verify(stage)->void:
	var actual:Array=stage.grids.keys()
	actual.sort()
	var expected:Array=radii(stage)
	check(expected.all(func(r): return actual.has(r)), "Every live enemy and follower has its grid")
	if stage.is_boss_one() and not baseline:
		var boss=stage.boss_actor()
		check(boss!=null and boss.boss_one and boss.radius==58. and actual.has(58) and not actual.has(23),"Scaled authored Basilisk enters with its actual radius-58 grid and no orphan ordinary-species radius")
		if actual.has(58):
			var grid:AStarGrid2D=stage.grids[58]
			var allowed:Rect2=stage.dungeon_bounds.grow(-78.35)
			var legal:=true
			# The two formerly unresolved west-perimeter contacts were
			# incorrectly returned unchanged after a crate's outward push.
			# Check a filled band, including sub-cell positions, rather than
			# special-case those two exact sample coordinates.
			for y in range(340,413,4):
				var point:=Vector2(stage.dungeon_bounds.position.x,y)
				var resolved:Vector2=stage._resolve(point,58.35)
				var cell:=Vector2i(((point-grid.offset)/grid.cell_size).round())
				legal=legal and resolved!=point and resolved==resolved.clamp(allowed.position,allowed.end) and grid.is_point_solid(cell)
				for wall:Rect2 in stage.walls:
					legal=legal and resolved.distance_to(resolved.clamp(wall.position,wall.end))>=58.2
				for rock:Vector3 in stage.obstacles:
					legal=legal and resolved.distance_to(Vector2(rock.x,rock.y))>=rock.z+58.2
				for prop:Rect2 in stage.prop_collision:
					legal=legal and not prop.grow(58.2).has_point(resolved)
			check(legal,"Large-radius crate separation never returns an impossible outside-perimeter/collider world coordinate")
			var boss_cell:=Vector2i(((Vector2(boss.pos)-grid.offset)/grid.cell_size).round())
			check(not grid.is_point_solid(boss_cell) and stage._resolve(boss.pos,58.35).distance_to(boss.pos)<.11,"Boss's actual authored arena spawn is traversable for the full physical radius")
	if not baseline:
		check(actual==expected, "Only live encounter/follower radii are built")
		check(stage.exit_path_dirty, "Disabled debug route is deferred")
	var path_start:=Time.get_ticks_usec()
	var path:PackedVector2Array=stage.exit_path
	print("  first exit path access ms: ",ms(path_start))
	check(path.size()>2 and path[0]==stage.plan.entry and path[-1]==stage.plan.exit,"Explicit exit path read retains full route")
	check(not stage.exit_path_dirty, "Path read caches exact debug route")
	var oracle:=true
	for radius:int in actual:
		var grid:AStarGrid2D=stage.grids[radius]
		for y in range(0,grid.region.size.y,5):
			for x in range(0,grid.region.size.x,5):
				var cell:=Vector2i(x,y)
				var point:=grid.get_point_position(cell)
				if grid.is_point_solid(cell)!=(point.distance_to(stage._resolve(point,radius+.35))>.1):oracle=false
	check(oracle, "Navigation grids agree with full solver across sampled points")
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	var demo=flow.active
	demo.store.directory="user://floor-performance-test"
	demo.selected_profile={"name":"Martin","cognomen":"The Brave"}
	demo.seed_text="42"
	demo._start_run()
	demo.set_process(false)
	demo.tuning.values.show_exit_path=false
	# Fully cache the ten immutable plans before timing stage construction,
	# so background generation cannot compete with the main-thread sample.
	for index:int in range(Layout.FLOOR_COUNT):
		var started:=Time.get_ticks_usec()
		var accepted:Dictionary=demo.plan_cache.obtain(index)
		check(not accepted.is_empty(), "Layout generation succeeds for every floor")
		print("Layout ",index+1," ms: ",ms(started))
	for index:int in [0,4,8,9]:
		var entered:Array=[]
		for repeat in range(3 if profile else 1):
			var started:=Time.get_ticks_usec()
			demo._enter_floor(index,"resume")
			entered.append(ms(started))
			var stage=demo.stage
			freeze(stage)
			stage.settings.show_exit_path=false
			if repeat==0:
				print("Floor ",index+1," enemies ",stage.enemies.size()," radii ",stage.grids.keys())
				verify(stage)
				if profile:
					for unused:int in [13,18]:
						if stage.grids.has(unused):continue
						var route_start:=Time.get_ticks_usec()
						var unused_grid:AStarGrid2D=stage._navigation_grid(unused)
						print("  skipped radius ",unused," standalone cost ms: ",ms(route_start))
			await process_frame
		entered.sort()
		print("Floor ",index+1," warm stage entry ms: ",entered)
	# Cleared floor: dead persisted actors must never spawn or cause grid work.
	demo._enter_floor(0)
	var stage=demo.stage
	freeze(stage)
	for d in stage.enemies:
		d.hp=0.
	check(demo.checkpoint(),"Checkpoint cleared real bandit floor")
	demo._enter_floor(4)
	freeze(demo.stage)
	demo._enter_floor(0,"resume")
	stage=demo.stage
	freeze(stage)
	check(stage.enemies.is_empty(),"Cleared enemies do not reappear")
	if not baseline:
		check(stage.grids.is_empty(),"Cleared floor needs no enemy grids")
	# Admin can still introduce legacy and recovered species to empty floors.
	for id:String in ["penitent","dragon","small_demon","drake"]:
		var d=stage.Devil.new()
		stage._configure_enemy(d,id)
		check(stage.grids.has(int(d.radius)),"Admin radius prewarmed for "+id)
	# An otherwise empty floor still reserves the follower's route.
	var look:Dictionary=Rig.DEFAULT.duplicate()
	demo.run.followers=[{"id":"floor_follower","role":"knight","name":"Sir Test","body":"male","combat":true,"hp":100.,"look":look}]
	demo._enter_floor(4)
	freeze(demo.stage)
	demo._enter_floor(0,"resume")
	stage=demo.stage
	freeze(stage)
	check(stage.follower_party.actors.size()==1 and stage.grids.has(13),"Follower route exists on cleared floor")
	if not baseline:check(stage.grids.size()==1,"No orphan enemy radius beside follower grid")
	# Verify fresh binary and old text-format resume with real saved stage
	# records, including the killed bandits, claims, followers and gear.
	check(demo.checkpoint(),"Checkpoint cleared and accompanied floor")
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.floors[0].enemies==stage.floor_state.enemies and saved.floors[0].corpses==stage.floor_state.corpses,"Disk records retain exact defeated actors and claims")
	check(demo.store._write(demo.store._path(demo.run.slot),"run",saved)==OK,"Write legal legacy text-format slot")
	# Compare the parsed legacy record, rather than demanding binary float
	# precision from ConfigFile's text representation.
	var legacy_read:Dictionary=demo.store.load_slot(demo.run.slot)
	demo.tuning.values.show_exit_path=true
	demo._resume_slot(demo.run.slot)
	stage=demo.stage
	freeze(stage)
	var reloaded:Dictionary=demo.store.load_slot(demo.run.slot)
	check(stage.enemies.is_empty() and stage.follower_party.actors.size()==1,"Actual legacy resume retains cleared actors and follower")
	var essential:=true
	for key:String in ["enemies","corpses","opened","broken","prop_hits","marks","throwables","position"]:
		if reloaded.floors[0].get(key)!=legacy_read.floors[0].get(key):
			essential=false
			print("Legacy key differed on reload: ",key)
			if key!="marks":print("Read ",legacy_read.floors[0].get(key)," vs resumed ",reloaded.floors[0].get(key))
	if reloaded.inventory!=legacy_read.inventory:print("Legacy inventory changed: ",legacy_read.inventory," vs ",reloaded.inventory)
	check(essential and reloaded.inventory==legacy_read.inventory and reloaded.seed==saved.seed,"Legacy migration preserves complete essential floor and gear state")
	check(not stage.exit_path_dirty and stage.exit_path.size()>2,"Enabled debug route built and available on entry")
	print("Floor persistence performance: ",checks," checks, ",failures," failures")
	quit(failures)
