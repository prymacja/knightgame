extends "res://abbey.gd"

const TouchSense=preload("res://touch_sense.gd")
var touch_sense:TouchSense

const Layout = preload("res://expedition/layout.gd")
const BossOne=preload("res://expedition/boss_one_layout.gd")
const BossTwo=preload("res://expedition/boss_two_layout.gd")
const DungeonFlight=preload("res://expedition/dungeon_flight.gd")
const BossOneBar=preload("res://expedition/boss_one_bar.gd")
const LightFurniture=preload("res://expedition/dungeon_light_furniture.gd")
const FollowerParty=preload("res://expedition/follower_party.gd")
const CorpseLoot = preload("res://expedition/corpse_loot.gd")
const ChestKeys=preload("res://expedition/chest_keys.gd")
const Stinky=preload("res://stinky_status.gd")
const RoofFissures=preload("res://roof_fissures.gd")
const DungeonProps=preload("res://dungeon_prop_art.gd")
const PropShadowData=preload("res://prop_shadow_data.gd")
const FIXTURE_RADII := {"candle": 82., "torch": 142., "brazier": 200., "campfire": 360.}
const CAMP_POWER := 1.65
const CampFlame = preload("res://camp_flame.gd")
const CampCauldron = preload("res://camp_cauldron.gd")
const CAMP_FLAME_FPS := CampFlame.FPS
const CAMP_EMITTER_HEIGHT := 30.
const CANDLE_WICKS := [18.,14.,10.]
const EYE_HEIGHT := 224.
# Keep the eye inside the knight's collision radius even against a south wall.
const EYE_OFFSET := Vector2(0,8)
const PLAYER_CLEARANCE := 5.*LIGHT_CELL
const NORTHWARD_CLEARANCE := 10.*LIGHT_CELL
const TORCH_MOUNT_LIFT := Vector2(0,24.)
const TORCH_WICK := Vector2(0,-29.)
const TorchFlame = preload("res://torch_flame.gd")
const TORCH_FLAME_FRAME := Vector2(TorchFlame.CELL)
const NO_ROCK := Vector3(-9000., -9000., 0.)
const ENEMY_STATE := ["aetherial", "pos", "hp", "mode", "timer", "velocity", "cooldown", "facing", "turn_heading", "turn_wait", "charge_push",
	"strike", "recoil_facing", "wound_seed", "death_order", "mark", "landing_phase", "landing_time", "leap_speed", "landing_slide", "stagger_time", "hit_stun",
	"stride", "hurt", "waypoint", "repath", "bleed_distance",
	"tactic", "tactic_goal", "tactic_seed", "tactic_rethink", "tactic_facing"]
const FLIGHT_STATE:=["flight_state","flight_cornered","flight_mercy_offered","flight_lit"]
const ANIMAL_STATE := ["flee_failures","flee_last","flee_last_hp"]
const CHIEFTAIN_STATE:=["chief_move","chief_serial","chief_shield","chief_guard_wait","chief_dash_cooldown","chief_active_hit"]
const CANID_STATE := ["canid_warn_left","canid_warn_clip","canid_cower_left","canid_circle_time","canid_hunt_time","canid_leap_ready","canid_leap","canid_pose","canid_pose_phase"]

var plan: Dictionary
var roof_fissures:Array=[]
var floor_state: Dictionary
var expedition
var depth: int
var actor_by_id: Dictionary = {}
var enemy_source_by_id:Dictionary={}
var stream_rooms:=false
var pending_room_actors:Array[Devil]=[]
var room_stream_steps:Array[Vector2i]=[]
var room_stream_first_frame:=false
var room_pose_peak_usec:=0
var room_pose_warms:=0
# Reconstructed death sites do not add save data or interfere with loot.
var corpse_sites:Dictionary={}
var alerted_until: Dictionary = {}
var rubble_swing := -1
var prop_collision: Array[Rect2]=[]
var prop_slots:Dictionary={}
var prop_hit_swings:Dictionary={}
# Only native survey grid centres enter this transient floor-local cache.
# Contact validity is geometry-only; visibility also belongs to one exact
# player position. Both are discarded with any obstacle registration.
var survey_clearance:Dictionary={}
var survey_rays:Dictionary={}
var survey_origin:=Vector2.INF
const TORCH_FLAME = TorchFlame.ATLAS
const WALL_TORCH = preload("res://art/wall_torch.png")
const CANDLES := [preload("res://art/candle_0.png"), preload("res://art/candle_1.png"), preload("res://art/candle_2.png")]
# The route is debug-only. Preserve direct callers' path API without
# calculating a player grid during every disabled-overlay floor entry.
var exit_path := PackedVector2Array():
	get:
		if exit_path_dirty and not plan.is_empty(): _sync_exit_path()
		return exit_path
var exit_path_dirty:=false
# Transient presentation state only. It never writes to the run/save.
var camp_zoom_active:=false
var camp_pose_amount:=0.
var camp_praying:=false
var camp_pose_from:=Vector2.RIGHT
var camp_pose_toward:=Vector2.RIGHT
var camp_view_before:=Vector2.ZERO
var camp_center_before:=Vector2.ZERO
var camp_visual_clock:=0.

# The reveal clock is runtime-only; the stable seen bit is saved BEFORE
# the cinematic begins. Camera and animation overrides are pure
# presentation, so even a checkpoint halfway through stores ordinary AI.
const BOSS_PAN:=1.75
const BOSS_REVEAL:=.65
const BOSS_STRIKE:=1.40
const BOSS_RETURN:=1.35
const BOSS_TOTAL:=BOSS_PAN+BOSS_REVEAL+BOSS_STRIKE+BOSS_RETURN
var boss_intro_elapsed:=-1.
var boss_intro_origin:=Vector2.ZERO
var boss_intro_view:=Vector2.ZERO
var boss_intro_target:=Vector2.ZERO
var boss_view_eye:=Vector2.ZERO
var boss_bar:Node2D

func floor_seed()->int:return int(floor_state.get("layout_seed",expedition.run.seed))

func is_boss_one()->bool:return depth==Layout.BOSS_FLOOR and plan.get("custom_floor","")=="Boss-1"
func is_boss_two()->bool:return depth==Layout.BOSS_TWO_FLOOR and plan.get("custom_floor","")=="Boss-2"
func is_chieftain_boss()->bool:return is_boss_two() and bool(plan.get("boss2_chieftain_v1",false))
func is_idol_boss()->bool:return is_boss_two() and not is_chieftain_boss()
func boss_id()->String:
	if is_boss_one():return BossOne.BOSS_ID
	if is_chieftain_boss():return Layout.CHIEFTAIN_ID
	if is_idol_boss():return BossTwo.BOSS_ID
	return ""
func boss_actor():
	return actor_by_id.get(boss_id())
func boss_room_contains(at:Vector2)->bool:
	return ((is_boss_one() or is_chieftain_boss()) and BossOne.OSSUARY.grow(-20.).has_point(at)) or (is_idol_boss() and BossTwo.SANCTUM.grow(-20.).has_point(at))

func boss_intro_active()->bool:return boss_intro_elapsed>=0.
func boss_encounter_seen()->bool:return is_boss_two() or (is_boss_one() and bool(floor_state.get("boss_intro_seen",false)))
func exit_unlocked()->bool:
	if not is_boss_one() and not is_boss_two():return true
	var boss=boss_actor()
	if boss!=null:return boss.hp<=0.
	return float(floor_state.enemies.get(boss_id(),{}).get("hp",1.))<=0.

func _begin_boss_intro()->void:
	if not is_boss_one() or boss_intro_active() or boss_encounter_seen() or paused or hp<=0 or not boss_room_contains(player) or exit_unlocked():return
	var boss=boss_actor()
	if boss==null:return
	if zoom_distance<0.:_set_distance(0.)
	boss_intro_elapsed=0.
	boss_intro_origin=(player_combat_foot()-Vector2(0,34.)).snapped(Vector2(2,2))
	boss_intro_view=view_size
	# Slightly off-axis framing makes the projected shaft visibly
	# diagonal instead of looking straight down its axis. Keep the
	# complete tail and downward bill within the cinematic frame.
	boss_intro_target=boss.pos.snapped(Vector2(2,2))+Vector2(110.,-74.)
	boss_view_eye=player
	# Persist the seen bit even on exit, a manual save, or a paused reveal.
	floor_state.boss_intro_seen=true
	velocity=Vector2.ZERO
	impulse=Vector2.ZERO
	attack_bindings_down.clear()
	guard_bindings_down.clear()
	attack_held=false
	attack_queue=0.
	guard=false
	shieldless_aim=false
	_cancel_quick_loadout()
	censer_swing.cancel_hold()
	throwables.clear_aim()
	expedition.checkpoint()

func _finish_boss_intro()->void:
	if not boss_intro_active():return
	boss_intro_elapsed=-1.
	# Restore exact configured zoom (not a global settings edit).
	_set_distance(0.)
	boss_view_eye=player
	attack_bindings_down.clear()
	guard_bindings_down.clear()
	attack_held=false
	attack_queue=0.
	guard=false
	shieldless_aim=false
	invulnerable=maxf(invulnerable,.45)

func presentation_camera(center:Vector2)->Vector2:
	if not boss_intro_active():return center
	var t:=boss_intro_elapsed
	var amount:=smoothstep(0.,BOSS_PAN,t) if t<BOSS_PAN else 1.-smoothstep(BOSS_TOTAL-BOSS_RETURN,BOSS_TOTAL,t)
	var height:=maxf(620.,minf(680.,boss_intro_view.y*.86))
	var close_size:=boss_intro_view*height/maxf(1.,boss_intro_view.y)
	view_size=boss_intro_view.lerp(close_size,amount)
	var span:float=view_size.x/(VIEW.x*4.)
	zoom.set_shader_parameter("span",span)
	light.set_shader_parameter("span",span)
	var screen_center:=boss_intro_origin.lerp(boss_intro_target,amount).snapped(Vector2(2,2))
	boss_view_eye=(screen_center+Vector2(0,34.)).snapped(Vector2(2,2))
	return screen_center

func boss_intro_pose(foe)->Dictionary:
	if not boss_intro_active() or foe!=boss_actor():return {}
	var face:Vector2=foe.pos.direction_to(player)
	var begin:=BOSS_PAN+BOSS_REVEAL
	var finish:=begin+BOSS_STRIKE
	var strike_pose:=boss_intro_elapsed>=begin and boss_intro_elapsed<finish
	return {"clip":"Strike" if strike_pose else "Idle","phase":clampf((boss_intro_elapsed-begin)/BOSS_STRIKE,0.,.999999) if strike_pose else fposmod(boss_intro_elapsed/1.6,1.),"facing":face if face.length_squared()>.01 else Vector2.DOWN}



func configure(host, floor_index: int, layout: Dictionary, state: Dictionary, arrival: String, geometry_prepared:=false,progressive:=false) -> void:
	expedition = host
	flow = host
	external_display = true
	inventory = host.inventory
	depth = floor_index
	plan = layout
	floor_state = state
	stream_rooms=progressive and layout.get("safe_entry_v1",false) and not is_wilderness()
	if not geometry_prepared and floor_state.get("diagonal_masonry_v1",false):Layout.add_diagonal_partition(plan,floor_seed(),floor_index)
	diagonal_walls=plan.get("diagonal_walls",{})
	has_regent = plan.get("has_regent",false)
	dungeon_bounds = Layout.bounds_for(plan)
	if geometry_prepared:
		LightFurniture.initialize_prelit(plan,floor_state)
	else:
		LightFurniture.apply(plan,floor_state,floor_seed(),depth)
		if not is_wilderness() and host.has_method("_remember_floor_geometry"):host._remember_floor_geometry(depth,plan)
	roof_fissures=RoofFissures.places(plan,floor_seed(),depth,dungeon_bounds)
	if is_boss_one():
		# Single authored, persistent ossuary aperture. Use the same
		# volumetric shaft/receiver ray as ordinary daylight, independent of
		# calendar so the first cinematic works at night as well.
		roof_fissures=[{"position":BossOne.BOSS_POSITION,"radius":180.,"rise":-100.,"slant":75.,"seed":4421,"puddles":[]}]
	if is_boss_two():roof_fissures=[]
	voids = [] # Irregular floors enforce their mask explicitly; real perimeter walls bound movement.
	fires = []
	walls = plan.walls
	rocks = plan.rocks.duplicate()
	rocks.resize(Layout.ROCK_LIMIT)
	for i in rocks.size():
		if rocks[i] == null:
			rocks[i] = NO_ROCK
	for rubble: Dictionary in plan.breakables:
		if floor_state.broken.has(rubble.id):
			rocks[rubble.index] = NO_ROCK
	floor_state.get_or_add("lit_fixtures", {})
	if is_boss_one():
		for fixture:Dictionary in plan.fixtures:
			if fixture.get("arena",false):floor_state.lit_fixtures[fixture.id]=true
	if is_chieftain_boss() and not floor_state.get("chieftain_room_initialized",false):
		for fixture:Dictionary in plan.fixtures:
			if fixture.get("arena",false):floor_state.lit_fixtures[fixture.id]=true
		floor_state.chieftain_room_initialized=true
	if is_idol_boss() and not floor_state.get("idol_room_initialized",false):
		for fixture:Dictionary in plan.fixtures:
			floor_state.lit_fixtures[fixture.id]=true
		floor_state.idol_room_initialized=true
	floor_state.get_or_add("broken",{})
	floor_state.get_or_add("opened",{})
	floor_state.get_or_add("prop_hits",{})
	floor_state.get_or_add("spawned_props",[])
	floor_state.get_or_add("admin_spawn_serial",0)
	floor_state.get_or_add("corpses",{})
	floor_state.get_or_add("follower_bodies",{})
	floor_state.get_or_add("corpse_visual_serial",0)
	floor_state.get_or_add("spawned_enemies",[])
	floor_state.get_or_add("enemy_spawn_serial",0)
	# Persist the actual first-visit additive wildlife positions. Older
	# already-visited floor plans keep the precise original roster.
	if not is_wilderness() and floor_state.get("dungeon_fauna_v1",false) and floor_state.get("bandit_pool_v1",false) and floor_state.get("enemy_tiers_v2",false):
		if not floor_state.has("dungeon_fauna"):
			floor_state.dungeon_fauna=DungeonFlight.populate(plan,floor_seed(),depth)
		for source:Dictionary in floor_state.dungeon_fauna:
			if not plan.enemies.any(func(e):return e.id==source.id):plan.enemies.append(source.duplicate(true))
	corpse_sites.clear()
	# A claimed or empty loot record is still a known death location.
	for corpse:Dictionary in floor_state.corpses.values():
		if not EnemyKind.demon(str(corpse.get("sprite",""))) and corpse.get("kind")!="demon":
			_remember_death_site(str(corpse.get("source_enemy","")),corpse.position,true)
	for source:Dictionary in plan.enemies+floor_state.spawned_enemies:
		enemy_source_by_id[source.id]=source
		var old:Dictionary=floor_state.enemies.get(source.id,{})
		if not old.is_empty() and float(old.get("hp",1.))<=0. and old.get("flight_state","")!="escaped":
			# Saves from before this feature already granted kill gold.
			var axis:=Vector2(float(old.get("facing",1.)),0.)
			if source.sprite=="drake":
				var saved_axis:Vector2=old.get("recoil_facing",Vector2.ZERO)
				if saved_axis.length_squared()>.01: axis=saved_axis
			_remember_corpse(source,old.get("pos",source.position),axis,true)
	plan.props.append_array(floor_state.spawned_props)
	Layout.apply_loot_rules(plan,floor_state,floor_seed(),depth,not is_wilderness())
	if not is_wilderness():ChestKeys.prepare(plan,floor_state,floor_seed(),depth)
	match arrival:
		"exit": player = plan.exit
		"camp": player = plan.camp
		"resume": player = floor_state.get("position", plan.entry)
		_: player = plan.entry
	hp = host.run.hp
	BurnStatus.restore(self,host.run.get("burn_remaining",0.),host.run.get("burn_tick",1.))
	PoisonStatus.restore(self,host.run.get("poison_remaining",0.),host.run.get("poison_tick",1.))
	diseased=preload("res://disease_status.gd").restored(host.run.get("diseased",false))
	stamina = host.run.stamina
	barrier = clampf(float(host.run.barrier),0.,guard_capacity())
	barrier_shown = barrier
	shield_lock = host.run.shield_lock
	repair_wait = host.run.repair_wait
	exploration = true
	phase = Phase.DEAD if hp<=0 else Phase.FIGHT
	# An older run already fighting this actor should not have its combat
	# interrupted by a retroactive introduction.
	if is_boss_one() and not floor_state.has("boss_intro_seen"):
		var prior:Dictionary=floor_state.enemies.get(BossOne.BOSS_ID,{})
		if not prior.is_empty() and (float(prior.get("hp",14.))<14. or prior.get("mode","idle") in ["wind","lunge","recover","stagger"]):
			floor_state.boss_intro_seen=true

# Host calls this after configuring the floor and before it joins the tree.
func configure_followers(records:Array,entry:Vector2)->void:
	follower_party=FollowerParty.new()
	follower_party.configure(self,records,entry)

func lantern_shader()->Shader:
	# The wilderness subclass owns its independent roofless specialization
	# (or full fallback). Every actual generated indoor floor is projected.
	if is_wilderness():return LANTERN
	return preload("res://expedition/dungeon_light_shader.gd").specialize(LANTERN)

func _ready() -> void:
	super._ready()
	throwables.restore(floor_state.get("throwables",{}))
	rockets.restore(floor_state.get("rockets",[]))
	incense.restore(floor_state.get("incense",{}))
	painting.setup_passages()
	painting.paving.remains.assign(floor_state.get("marks", []))
	painting.paving.queue_redraw()
	light.set_shader_parameter("local_wall_cover", true)
	_bind_openings(plan.get("light_openings",[]))
	var arches := PackedVector4Array()
	for gap: Rect2 in plan.arches:
		arches.append(Vector4(gap.position.x,gap.position.y,gap.end.x,gap.end.y))
	var atlas := PackedVector2Array()
	for i in walls.size():
		var origin: Vector2 = painting.masonry.crops[i].position*2.-painting.masonry.bounds[i].position
		atlas.append(origin+Vector2(walls[i].position.x,walls[i].end.y))
	light.set_shader_parameter("wall_relief",painting.masonry.relief.get_texture())
	for shader: ShaderMaterial in [painting.material,painting.surfaces.material,light]:
		shader.set_shader_parameter("arches",arches)
		shader.set_shader_parameter("eye_height",EYE_HEIGHT)
		shader.set_shader_parameter("walls",light.get_shader_parameter("walls"))
		bind_diagonal_walls(shader)
		shader.set_shader_parameter("atlas",atlas)
		shader.set_shader_parameter("strip_y",painting.masonry.strip_y)
		shader.set_shader_parameter("strip_height",painting.masonry.strip_height)
		var stair_faces:=PackedVector4Array()
		var stair_atlas:=PackedVector2Array()
		for patch:Dictionary in painting.masonry.stair_patches:
			var gate:Dictionary=patch.gate
			var normal:Vector2=gate.normal
			var along:float=gate.sill.dot(Layout.gate_tangent(normal))
			stair_faces.append(Vector4(float(gate.wall),normal.x,normal.y,along))
			stair_atlas.append(patch.atlas)
		var stair_count:=stair_faces.size()
		stair_faces.resize(2);stair_atlas.resize(2)
		shader.set_shader_parameter("stair_face_count",stair_count)
		shader.set_shader_parameter("stair_faces",stair_faces)
		shader.set_shader_parameter("stair_atlas",stair_atlas)
	light.set_shader_parameter("perspective",true)
	if not is_wilderness():
		light.set_shader_parameter("dungeon_touch_enabled",true)
		touch_sense=TouchSense.new()
		touch_sense.setup(self)
	# Older runs may have last saved where a newly added prop stands.
	for box in prop_collision:
		if box.grow(11.).has_point(player):
			player=_resolve_player(player)
			break
	exit_path_dirty=true
	if settings.show_exit_path: _sync_exit_path()
	_sync_prop_shadows()
	_sync_fixtures()
	_bind_roof_fissures()
	if is_boss_one() or is_boss_two():
		boss_bar=BossOneBar.new()
		if is_chieftain_boss():boss_bar.title="Dog-Headed Chieftain"
		elif is_idol_boss():boss_bar.title="Idol"
		boss_bar.game=self
		frame.add_child(boss_bar)
	if follower_party!=null:
		follower_party.initialize()
		# Committed enemy target survives checkpoint using only the stable
		# roster ID and position, not the live actor object.
		for id:String in actor_by_id:
			var old:Dictionary=floor_state.enemies.get(id,{})
			var ally_id:String=old.get("ally_target_id","")
			if ally_id.is_empty():continue
			var foe:Devil=actor_by_id[id]
			foe.ally_target=follower_party.find_actor(ally_id)
			foe.ally_mark=old.get("ally_mark",foe.pos)
			if foe.ally_target==null and foe.mode in ["wind","lunge","chant"]:
				foe.mode="recover"
				foe.timer=.3
	if stream_rooms:_mark_first_room_drawn.call_deferred()

func _mark_first_room_drawn()->void:
	if not is_inside_tree():return
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	if is_inside_tree():room_stream_first_frame=true

const PASSAGE_FADE := 80.

func _update_cover(_dt: float) -> void:
	# Projected walls and boulders stay opaque. Only overhead spans fade.
	var opacity := PackedFloat32Array()
	var nearby := false
	for gap: Rect2 in plan.arches:
		var distance := player.distance_to(player.clamp(gap.position,gap.end))
		opacity.append(.5+.5*smoothstep(0.,PASSAGE_FADE,distance))
		nearby = nearby or distance<PASSAGE_FADE
	light.set_shader_parameter("passage_opacity",opacity)
	for under: SubViewport in painting.underpasses:
		under.render_target_update_mode = SubViewport.UPDATE_ALWAYS if nearby else SubViewport.UPDATE_DISABLED

func _player_box(wall: Rect2) -> Rect2:
	var north := 0. if wall.size.x>=wall.size.y else PLAYER_CLEARANCE
	return wall.grow_individual(PLAYER_CLEARANCE,north,PLAYER_CLEARANCE,NORTHWARD_CLEARANCE)

# A local 16-world-unit broad phase for the many fragment trajectories
# after a multi-target kill. Cache only the PROOF that an entire cell is
# clear of every expanded collider. The cache belongs to one effect tick,
# so a smashed prop or a debug edit can never leave a stale clearance.
# All near-wall, doorway, irregular void and outdoor scenery contacts still
# go through the same full resolver, in its original collision order.
const DEBRIS_CELL:=16.
func resolve_debris(goal:Vector2,clear_cells:Dictionary)->Vector2:
	if has_regent and goal.y<-480.:
		return _resolve(goal,2.)
	var key:=Vector2i((goal/DEBRIS_CELL).floor())
	if not clear_cells.has(key):
		clear_cells[key]=_debris_cell_clear(Rect2(Vector2(key)*DEBRIS_CELL,Vector2.ONE*DEBRIS_CELL))
	return goal if clear_cells[key] else _resolve(goal,2.)

func _debris_cell_clear(cell:Rect2)->bool:
	var safe_bounds:=dungeon_bounds.grow(-22.) if plan.has("custom_floor") else dungeon_bounds
	if not safe_bounds.encloses(cell):return false
	# One region must cover the entire sector. Boundary joins are deliberately
	# rejected even if their union happens to be safe.
	if plan.has("floor_regions") and not plan.floor_regions.any(func(region):return region.encloses(cell)):return false
	for wall:Rect2 in walls:
		if wall.grow(2.).intersects(cell,true):return false
	for outside:Rect2 in voids:
		if outside.grow(2.).intersects(cell,true):return false
	for rock:Vector3 in obstacles:
		var r:=rock.z+2.
		if Rect2(Vector2(rock.x-r,rock.y-r),Vector2.ONE*r*2.).intersects(cell,true):return false
	for box:Rect2 in prop_collision:
		if box.grow(2.).intersects(cell,true):return false
	return true

func _resolve(pos:Vector2,radius:float)->Vector2:
	var custom:=plan.has("custom_floor")
	var inside:=dungeon_bounds.grow(-20.-radius) if custom else dungeon_bounds
	if custom:pos=pos.clamp(inside.position,inside.end)
	pos=super._resolve(pos,radius)
	# Exact projected footprint AABBs (same as the route sampler and
	# shadow uniforms), independent of the taller sprite silhouette.
	for pass_index in 3:
		var changed:=false
		for box:Rect2 in prop_collision:
			var grown:=box.grow(radius)
			if not grown.has_point(pos): continue
			var edge:=grown.grow(.1)
			var candidates:=[Vector2(edge.position.x,pos.y),Vector2(edge.end.x,pos.y),Vector2(pos.x,edge.position.y),Vector2(pos.x,edge.end.y)]
			var best:=pos
			var distance:=INF
			# A wall-snapped crate has no traversable space on its back
			# side; choose a legal adjacent face instead of oscillating
			# between the crate and its host wall.
			for candidate:Vector2 in candidates:
				var clear:=super._resolve(candidate,radius)
				# A large body overlapping a wall-adjacent crate must not be
				# pushed through the perimeter by an otherwise nearer face.
				if custom and clear!=clear.clamp(inside.position,inside.end):continue
				if plan.has("floor_regions") and not Layout.inside_floor(plan,clear): continue
				if grown.has_point(clear): continue
				var cost:=pos.distance_squared_to(clear)
				if cost<distance:
					best=clear
					distance=cost
			if best!=pos:
				pos=best
				changed=true
		if not changed: break
	# A legacy saved position, or a test of the centre of two close
	# clustered boxes, can start inside overlapping *expanded* shapes.
	# Normal movement resolves above. If still trapped, choose the
	# nearest free native-grid sample, rather than leave an actor inside.
	if (custom and pos!=pos.clamp(inside.position,inside.end)) or prop_collision.any(func(box): return box.grow(radius).has_point(pos)):
		var origin:=pos.clamp(inside.position,inside.end) if custom else pos
		for distance in range(2,129,2):
			for heading in range(16):
				var candidate:=origin+Vector2.from_angle(heading*TAU/16.)*distance
				var clear:=super._resolve(candidate,radius)
				if custom and clear!=clear.clamp(inside.position,inside.end):continue
				if (not plan.has("floor_regions") or Layout.inside_floor(plan,clear)) and not prop_collision.any(func(box): return box.grow(radius).has_point(clear)):
					return clear
	if plan.has("floor_regions") and ((custom and pos!=pos.clamp(inside.position,inside.end)) or not Layout.inside_floor(plan,pos)):
		var best:Vector2=plan.entry
		var distance:=INF
		for region:Rect2 in plan.floor_regions:
			var safe:=region.grow(-radius-12.)
			if custom:safe=safe.intersection(inside)
			if not safe.has_area():continue
			var candidate:=super._resolve(pos.clamp(safe.position,safe.end),radius)
			if custom and candidate!=candidate.clamp(inside.position,inside.end):continue
			if not Layout.inside_floor(plan,candidate) or prop_collision.any(func(box):return box.grow(radius).has_point(candidate)):continue
			var cost:=pos.distance_squared_to(candidate)
			if cost<distance:best=candidate; distance=cost
		return best
	return pos

func _clear_path(a:Vector2,b:Vector2,margin:=0.0)->bool:
	if plan.has("floor_regions") and (not Layout.inside_floor(plan,a) or not Layout.inside_floor(plan,b)):return false
	if not super._clear_path(a,b,margin): return false
	var ray:=b-a
	var inv:=Vector2(1./(ray.x if absf(ray.x)>.0001 else .0001),1./(ray.y if absf(ray.y)>.0001 else .0001))
	var broad:=Rect2(a,b-a).abs().grow(.01)
	for raw:Rect2 in prop_collision:
		var box:=raw.grow(margin)
		if not box.grow(.01).intersects(broad): continue
		var t0:Vector2=(box.position-a)*inv
		var t1:Vector2=(box.end-a)*inv
		var lo:=t0.min(t1)
		var hi:=t0.max(t1)
		if maxf(0.,maxf(lo.x,lo.y))<minf(1.,minf(hi.x,hi.y)): return false
	return true

# The map uses exact existing solver/ray semantics, including asymmetric
# walls and fragile props. Keeping the two proofs apart allows moving
# players to reuse already-tested centres while stationary players avoid
# repeating unchanged blocked rays. This changes neither save nor fog rules.
func survey_cell_visible(point:Vector2)->bool:
	if not survey_clearance.has(point):
		survey_clearance[point]=Layout.inside_floor(plan,point) and _resolve(point,11.).distance_to(point)<.1
	if not survey_clearance[point]:return false
	if survey_origin!=player:
		survey_origin=player
		survey_rays.clear()
	if not survey_rays.has(point):survey_rays[point]=_clear_path(player,point)
	return survey_rays[point]

func _resolve_player(pos: Vector2) -> Vector2:
	# Leave the north edge of horizontal walls at the original clearance.
	# Pad the actual box before the round player collision for smooth corners.
	var physical := _resolve(pos,11.)
	var padded := physical
	for i in walls.size():
		if not diagonal_walls.has(i):padded=_push_box(padded,_player_box(walls[i]),11.)
	# Real obstacles take priority where a narrow gap cannot fit the buffer.
	var clear:=_resolve(padded,11.) if padded!=physical else physical
	# Staged figures are fixed in space; displace the player rather than
	# allowing their guard or footsteps to push the stone effigy.
	if is_idol_boss():
		for actor in enemies:
			if actor.hp<=0. or (actor.creature!="idol" and not actor.bandit_data.get("idol_worship",false)):continue
			var distance:float=actor.radius+11.
			var offset:Vector2=clear-actor.pos
			if offset.length_squared()<distance*distance:
				clear=_resolve(actor.pos+(offset.normalized() if not offset.is_zero_approx() else Vector2.DOWN)*distance,11.)
	return clear

func wall_eye() -> Vector2:
	return (boss_view_eye if boss_intro_active() else player).snapped(Vector2.ONE*LIGHT_CELL)+EYE_OFFSET

func project_wall(base: Vector2, height: float) -> Vector2:
	var eye := wall_eye()
	return eye+(base-eye)/(1.-height/EYE_HEIGHT)

func in_sight(point: Vector2) -> bool:
	return _walls_clear(boss_view_eye if boss_intro_active() else player,point)

func wall_face_height() -> float:
	return 112.

# Optional light-only openings leave the movement and combat geometry intact.
func _bind_openings(entries: Array) -> void:
	var spans := PackedVector4Array()
	var data := PackedVector2Array()
	for entry: Dictionary in entries:
		var id: int = entry.wall
		var span: Vector4 = entry.span
		if id<0 or id>=walls.size() or span.x>=span.y or span.z>=span.w:
			push_error("Invalid wall opening")
			continue
		if spans.size()>=8:
			push_error("Too many wall openings for the lantern shader")
			break
		spans.append(span)
		data.append(Vector2(id,clampf(entry.get("transmission",1.),0.,1.)))
	light.set_shader_parameter("opening_count",spans.size())
	spans.resize(8)
	data.resize(8)
	light.set_shader_parameter("openings",spans)
	light.set_shader_parameter("opening_data",data)

# Subtract the union of neighbouring solids from this south-facing edge.
# Merely touching at a corner has zero width and creates no projected join.
static func exposed_runs(box: Rect2, solids: Array) -> Array[Vector2]:
	var runs: Array[Vector2] = [Vector2(box.position.x,box.end.x)]
	for other: Rect2 in solids:
		if other.position.y>box.end.y or other.end.y<=box.end.y:
			continue
		var remaining: Array[Vector2] = []
		for run in runs:
			if other.position.x>=run.y or other.end.x<=run.x:
				remaining.append(run)
				continue
			if other.position.x>run.x:
				remaining.append(Vector2(run.x,other.position.x))
			if other.end.x<run.y:
				remaining.append(Vector2(other.end.x,run.y))
		runs = remaining
	return runs

func _build_routes() -> void:
	# _spawn configures each surviving enemy and builds its radius once.
	# Followers independently use the shared radius-13 routing grid.
	# A cleared, unaccompanied floor needs no navigation grids.
	if follower_party!=null and not follower_party.actors.is_empty() and not grids.has(13):
		grids[13]=_navigation_grid(13)

# Abbey's full solver is still authoritative at every potentially
# blocked sample. Cells outside all expanded obstacle bounds cannot
# move at all, so skip the expensive solver on open dungeon ground.
func _navigation_grid(radius: int) -> AStarGrid2D:
	var routes := AStarGrid2D.new()
	routes.cell_size = Vector2(8,8)
	routes.offset = dungeon_bounds.position
	routes.region = Rect2i(Vector2i.ZERO,Vector2i(dungeon_bounds.size/routes.cell_size)+Vector2i.ONE)
	routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	routes.update()
	var pad := float(radius)+.35
	var areas: Array[Rect2]=[]
	for wall: Rect2 in walls: areas.append(wall.grow(pad))
	if has_regent: areas.append(Rect2(REGENT+Vector2(-360,-160),Vector2(720,312)).grow(pad))
	# The exact exterior mask has already been decomposed into disjoint
	# rectangles. Stamp it in ranges, not by running the expensive full
	# collision solver for every node in the black void.
	for outside:Rect2 in plan.get("outside",[]):
		routes.fill_solid_region(Layout._grid_region(routes,outside),true)
	if plan.has("floor_regions"):
		routes.fill_solid_region(Rect2i(routes.region.end.x-1,0,1,routes.region.size.y),true)
		routes.fill_solid_region(Rect2i(0,routes.region.end.y-1,routes.region.size.x,1),true)
	for rock: Vector3 in obstacles:
		var extent:=Vector2.ONE*(rock.z+pad)
		areas.append(Rect2(Vector2(rock.x,rock.y)-extent,extent*2.))
	for box: Rect2 in prop_collision: areas.append(box.grow(pad))
	if plan.has("floor_regions") and not plan.has("custom_floor") and not has_regent:
		return _stamp_navigation_contacts(routes,pad,areas)
	var marked:=PackedByteArray()
	marked.resize(routes.region.size.x*routes.region.size.y)
	for area: Rect2 in areas:
		var first:=Vector2i(((area.position-routes.offset)/routes.cell_size).floor())
		var last:=Vector2i(((area.end-routes.offset)/routes.cell_size).ceil())
		for y in range(maxi(0,first.y),mini(routes.region.end.y-1,last.y)+1):
			for x in range(maxi(0,first.x),mini(routes.region.end.x-1,last.x)+1):
				var slot:=y*routes.region.size.x+x
				if marked[slot]!=0: continue
				marked[slot]=1
				var cell:=Vector2i(x,y)
				if routes.is_point_solid(cell):continue
				var point:=routes.get_point_position(cell)
				routes.set_point_solid(cell,_navigation_blocked(point,pad))
	return routes

# Exact local broad phase. Enumerate a wall/rock/prop only over its own
# expanded bounds instead of scanning every collider for every cell.
# Overlapping and sub-.1 contacts still invoke the full original oracle.
func _stamp_navigation_contacts(routes:AStarGrid2D,pad:float,areas:Array[Rect2])->AStarGrid2D:
	var width:=routes.region.size.x
	var count:=PackedByteArray()
	var borderline:=PackedByteArray()
	count.resize(width*routes.region.size.y)
	borderline.resize(count.size())
	for i in areas.size():
		var area:=areas[i]
		var first:=Vector2i(((area.position-routes.offset)/routes.cell_size).floor())
		var last:=Vector2i(((area.end-routes.offset)/routes.cell_size).ceil())
		var wall:=i<walls.size()
		var rock:=not wall and i<walls.size()+obstacles.size()
		var circle:=Vector3.ZERO
		if rock:circle=obstacles[i-walls.size()]
		for y in range(maxi(0,first.y),mini(routes.region.end.y-1,last.y)+1):
			for x in range(maxi(0,first.x),mini(routes.region.end.x-1,last.x)+1):
				var cell:=Vector2i(x,y)
				if routes.is_point_solid(cell):continue
				var point:=routes.get_point_position(cell)
				var gap:=0.
				if wall:gap=pad-wall_gap(point,i)
				elif rock:gap=pad+circle.z-point.distance_to(Vector2(circle.x,circle.y))
				elif not area.has_point(point):continue
				if (wall or rock) and gap<=0.:continue
				var slot:=y*width+x
				count[slot]+=1
				if (wall or rock) and gap<=.1:borderline[slot]=1
	for slot in count.size():
		if count[slot]==0:continue
		var cell:=Vector2i(slot%width,slot/width)
		if count[slot]==1 and borderline[slot]==0:
			routes.set_point_solid(cell,true)
		elif _navigation_blocked(routes.get_point_position(cell),pad):
			routes.set_point_solid(cell,true)
	return routes

func _navigation_blocked(point:Vector2,radius:float)->bool:
	# The authored perimeter's physical inset is a direct proof. A huge
	# body cannot legally occupy those cells, even where an overlapping
	# crate would make the iterative solver search for a distant free face.
	if plan.has("custom_floor"):
		var inside:=dungeon_bounds.grow(-20.-radius)
		if point.distance_to(point.clamp(inside.position,inside.end))>.1:return true
	if not plan.has("floor_regions"):return point.distance_to(_resolve(point,radius))>.1
	if not Layout.inside_floor(plan,point):return true
	if has_regent and North.resolve(point,radius).distance_squared_to(point)>.01:return true
	var hits:=0
	var borderline:=false
	for i in walls.size():
		var gap:=wall_gap(point,i)
		if gap>=radius:continue
		hits+=1
		borderline=borderline or radius-gap<=.1
	for rock:Vector3 in obstacles:
		var gap:=point.distance_to(Vector2(rock.x,rock.y))
		var limit:=radius+rock.z
		if gap>=limit:continue
		hits+=1
		borderline=borderline or limit-gap<=.1
	for box:Rect2 in prop_collision:
		if box.grow(radius).has_point(point):
			hits+=1
	# A single contact has the same displacement as the shared solver.
	# At touching/overlapping contacts preserve exact resolution semantics.
	if hits==0:return false
	if hits==1 and not borderline:return true
	return point.distance_to(_resolve(point,radius))>.1

func player_grid() -> AStarGrid2D:
	# Leave generation and enemy routing independent of player clearance.
	var boxes:Array[Rect2]=[]
	for i in walls.size():boxes.append(walls[i] if diagonal_walls.has(i) else _player_box(walls[i]))
	var live:Dictionary={"walls":boxes,"rocks":obstacles,"prop_boxes":prop_collision,"bounds":dungeon_bounds,"has_regent":has_regent}
	if plan.has("floor_regions"):live.floor_regions=plan.floor_regions
	if not diagonal_walls.is_empty():live.diagonal_walls=diagonal_walls
	return Layout.route_grid(live,Vector2.INF,11.)

func _sync_exit_path() -> void:
	exit_path_dirty=false
	var route := player_grid()
	var path:=route.get_point_path(_cell(plan.entry, route), _cell(plan.exit, route))
	if not path.is_empty():
		path.insert(0,plan.entry)
		path.append(plan.exit)
	exit_path=path

# Sparse indoor smoke obeys the generated floor footprint as well as
# its physical wall rectangles. Outdoor scenery is not a sealed room.
func incense_walkable(at:Vector2)->bool:
	return super.incense_walkable(at) and (is_wilderness() or Layout.inside_floor(plan,at))

func incense_rect_open(rect:Rect2)->bool:
	if not super.incense_rect_open(rect):return false
	if is_wilderness():return true
	var regions:Array=plan.get("floor_regions",[])
	if regions.is_empty():return Layout.bounds_for(plan).encloses(rect)
	# One containing region proves all centres. A tile spanning two legal
	# regions is merely ambiguous and uses the exact native fallback.
	for region:Rect2 in regions:
		if region.encloses(rect):return true
	return false

func incense_campaign_minutes()->float:
	return float(expedition.run.get("minutes",-1.)) if is_instance_valid(expedition) else -1.

func incense_cycle_seconds()->float:
	var cycle:float=float(expedition.run.get("cycle_seconds",inventory.CALENDAR_DAY_SECONDS)) if is_instance_valid(expedition) else inventory.CALENDAR_DAY_SECONDS
	return cycle if is_finite(cycle) and cycle>0. else inventory.CALENDAR_DAY_SECONDS

func censer_burn_days(_dt:float)->float:
	return 0. # Expedition advances this from the campaign calendar.

func lamp_fill_seconds()->float:
	var cycle:float=float(expedition.run.get("cycle_seconds",inventory.CALENDAR_DAY_SECONDS))
	return 2.*cycle if is_finite(cycle) and cycle>0. else inventory.LANTERN_SECONDS

func _lantern() -> void:
	super._lantern()
	var level := 1.0 if inventory.has_torch_equipped() else 0.0
	light.set_shader_parameter("carried_torch", level)
	# No fictional projected contact shadow from the player's old candle.
	# The shader wick phase stays available to independently placed lamps.
	if touch_sense!=null and level==0. and not censer_light_active():flame_power=0.

func _fire_position() -> Vector2:
	return plan.camp - Vector2(0, 25)

func camp_has_cook()->bool:
	return bool(floor_state.get("fire",false)) and expedition!=null and CampCauldron.has_cook(expedition.run.get("followers",[]))

func camp_nearby() -> bool:
	return player.distance_to(_fire_position())<=64. and in_sight(_fire_position())

func begin_camp_view() -> void:
	camp_view_before=view_size
	camp_center_before=camera+view_size*.5
	# The bonfire's visual clock already runs in ordinary gameplay;
	# entering close-up must never resample it from the combat clock.
	camp_pose_amount=0.
	camp_pose_from=direction.normalized() if direction.length_squared()>.01 else Vector2.RIGHT
	camp_pose_toward=player.direction_to(_fire_position()) if player.distance_to(_fire_position())>4. else camp_pose_from
	camp_zoom_active=true
	if follower_party!=null and is_calm():follower_party.setup_camp(_fire_position())

func set_camp_zoom(amount:float) -> void:
	if not camp_zoom_active: return
	camp_pose_amount=clampf(amount,0.,1.)
	var target:=((player-Vector2(0,26.)+_fire_position()-Vector2(0,20.))*.5).snapped(Vector2(2,2))
	var cooking:=camp_has_cook()
	var ideal_height:=0.
	if cooking:
		# Frame the complete tripod and the seated knight even at opposite
		# edges of the allowed interaction radius. A south-side player
		# must not lose their feet just to keep the taller apex on screen.
		var top_y:=minf(_fire_position().y+float(CampCauldron.APEX.y-3)*2.,player.y-56.)
		var bottom_y:=maxf(_fire_position().y+float(CampCauldron.FRONT_DEPTH+3)*2.,player.y+8.)
		ideal_height=bottom_y-top_y+16.
		target.y=(top_y+bottom_y)*.5
		target=target.snapped(Vector2(2,2))
	var center:=camp_center_before.lerp(target,amount).snapped(Vector2(2,2))
	# Keep both knight and fire in frame even at the closest existing preset.
	var close_width:=minf(camp_view_before.x,maxf(200.,camp_view_before.x*.58))
	if cooking:
		close_width=maxf(close_width,ideal_height*camp_view_before.x/maxf(camp_view_before.y,1.))
	view_size=camp_view_before.lerp(camp_view_before*(close_width/camp_view_before.x),amount)
	camera=center-view_size*.5
	painting.position=VIEW*2.-center
	painting.surfaces.position=painting.position
	var span:float=view_size.x/(VIEW.x*4.)
	zoom.set_shader_parameter("span",span)
	light.set_shader_parameter("span",span)
	light.set_shader_parameter("camera",-painting.position)
	painting.queue_redraw()

func end_camp_view() -> void:
	if not camp_zoom_active: return
	set_camp_zoom(0.)
	camp_pose_amount=0.
	camp_zoom_active=false
	camp_praying=false
	if follower_party!=null:follower_party.clear_camp()
	_lantern()
	painting.queue_redraw()

# This is a presentation-only pose. Aiming, equipment, physiology, and
# the recorded player coordinate remain untouched during the camp tween.
func camp_avatar_pose() -> Dictionary:
	var turn:=smoothstep(0.,.20,camp_pose_amount)
	var facing:=Vector2.from_angle(lerp_angle(camp_pose_from.angle(),camp_pose_toward.angle(),turn))
	if camp_praying:return {"clip":"Pray","phase":0.,"facing":facing}
	var sit:=smoothstep(.15,1.,camp_pose_amount)
	return {"clip":"Sit" if camp_pose_amount>=.999 else "SitDown","phase":0. if camp_pose_amount>=.999 else sit,"facing":facing}

func _bind_roof_fissures()->void:
	var geometry:=PackedVector4Array()
	var slants:=PackedFloat32Array()
	for fissure:Dictionary in roof_fissures:
		var offset:Vector2=RoofFissures.roof_offset(fissure)
		geometry.append(Vector4(fissure.position.x,fissure.position.y,fissure.radius,offset.y))
		slants.append(offset.x)
	while geometry.size()<RoofFissures.LIMIT:
		geometry.append(Vector4.ZERO)
		slants.append(0.)
	light.set_shader_parameter("roof_fissures",geometry)
	light.set_shader_parameter("roof_slants",slants)
	light.set_shader_parameter("roof_height",RoofFissures.ROOF_HEIGHT)
	light.set_shader_parameter("roof_count",roof_fissures.size())
	var pools:=PackedVector4Array()
	for pool:Dictionary in RoofFissures.puddles(roof_fissures):
		pools.append(Vector4(pool.position.x,pool.position.y,pool.extent.x,pool.extent.y))
	light.set_shader_parameter("roof_puddle_count",pools.size())
	pools.resize(RoofFissures.PUDDLE_LIMIT)
	light.set_shader_parameter("roof_puddles",pools)
	light.set_shader_parameter("roof_light_radius",620. if is_boss_one() else FIXTURE_RADII.campfire)
	light.set_shader_parameter("roof_light_height",370. if is_boss_one() else CAMP_EMITTER_HEIGHT)
	if is_boss_one():
		# A high enclosed ossuary has a source above even the 3x comb.
		# Extend the visible shaft's axis to the actual high aperture.
		light.set_shader_parameter("roof_source_offset",RoofFissures.roof_offset(roof_fissures[0])*370./RoofFissures.ROOF_HEIGHT)
		light.set_shader_parameter("roof_power_scale",2.3)
		light.set_shader_parameter("roof_scatter_strength",.14)
	_update_roof_daylight()

func _update_roof_daylight()->void:
	if is_boss_one():
		var exposure:=0.
		if boss_intro_active():
			exposure=smoothstep(BOSS_PAN*.65,BOSS_PAN+BOSS_REVEAL,boss_intro_elapsed)
		elif boss_encounter_seen() or exit_unlocked():exposure=1.
		light.set_shader_parameter("roof_daylight",exposure)
	elif not roof_fissures.is_empty():
		light.set_shader_parameter("roof_daylight",RoofFissures.daylight(float(expedition.run.minutes)))

var campaign_moved_seconds:=0.

func consume_campaign_movement_time()->float:
	var moved:=campaign_moved_seconds
	campaign_moved_seconds=0.
	return moved if not paused else 0.

func _physics_process(dt:float)->void:
	if not paused:
		_begin_boss_intro()
		if boss_intro_active():
			boss_intro_elapsed+=maxf(0.,dt)
			if boss_intro_elapsed>=BOSS_TOTAL or hp<=0. or exit_unlocked():_finish_boss_intro()
			# No game clocks, attacks, damage, particles, environmental
			# projectiles, movement or follower ticks during the reveal.
			campaign_moved_seconds=0.
			return
	var before:=player
	super._physics_process(dt)
	if paused:
		campaign_moved_seconds=0.
	elif hp>0 and not before.is_equal_approx(player):
		campaign_moved_seconds+=maxf(0.,dt)

func _advance_room_preparation()->void:
	if pending_room_actors.is_empty() or paused:return
	# The first actual rendered world frame is not delayed by optional work.
	if not room_stream_first_frame:return
	var ranks:=Layout.room_ranks(plan,player)
	var best:=0
	var best_rank:=Vector2(INF,INF)
	for i in pending_room_actors.size():
		var actor:Devil=pending_room_actors[i]
		var room:=Layout.room_index(plan,actor.pos)
		var rank:=Vector2(float(ranks.get(room,1000)),actor.pos.distance_squared_to(player))
		if rank.x<best_rank.x or (rank.x==best_rank.x and rank.y<best_rank.y):
			best=i;best_rank=rank
	var foe:Devil=pending_room_actors[best]
	# Let imported native art finish while the knight can already move.
	# Renderer/contact queries may still demand the exact resource sooner.
	if foe.hp>0. and not expedition.room_assets.ready_for(foe.creature):return
	if foe.hp>0.:
		# Separate an unprepared route from its first actual modular pose.
		# Even a remote bandit is a custom outfit, not an imported sheet;
		# its first visible material/pigment pair belongs in the room queue.
		var radius:=int(foe.radius)
		if not grids.has(radius):
			grids[radius]=_navigation_grid(radius)
			return
		if (foe.creature=="bandit" and foe.bandit_rig==null) or (Skeletons.modular(foe) and foe.skeleton_rig==null):
			var started:=Time.get_ticks_usec()
			if foe.creature=="bandit":Bandits.render(foe,clock)
			else:Skeletons.render(foe,clock,EnemyTactics.movement_facing(foe,_enemy_target_point(foe)-foe.pos))
			room_pose_peak_usec=maxi(room_pose_peak_usec,Time.get_ticks_usec()-started)
			room_pose_warms+=1
			return
		_prepare_enemy_resources(foe)
	pending_room_actors.remove_at(best)
	room_stream_steps.append(Vector2i(Layout.room_index(plan,foe.pos),int(best_rank.x)))

func _process(dt:float) -> void:
	# This real-delta clock runs uninterrupted across ordinary play and
	# the paused close-up. It freezes only in unrelated paused menus.
	# Never touch the combat clock, other fixture clocks or calendar.
	if not paused or camp_zoom_active:
		camp_visual_clock+=maxf(0.,dt)
		light.set_shader_parameter("campfire_clock",camp_visual_clock)
	_update_roof_daylight()
	_refresh_stair_gate()
	super._process(0. if boss_intro_active() else dt)
	_advance_room_preparation()
	_bind_dungeon_eye_shine()
	if touch_sense!=null:touch_sense.sync(self,not boss_intro_active() and not inventory.has_torch_equipped() and not censer_light_active())
	if paused and camp_zoom_active:
		painting.queue_redraw()


# Register only actual authored atlas eye texels. The lighting pass sees
# the original actor owner tag and its physical illumination, so neither
# a nearer wall/actor nor a brighter lamp leaves an X-ray green marker.
func _bind_dungeon_eye_shine()->void:
	var mask:=0
	var points:=PackedVector4Array()
	points.resize(MAX_ENEMIES)
	if not is_wilderness():
		for i in mini(enemies.size(),MAX_ENEMIES):
			var foe:Devil=enemies[i]
			var centres:=DungeonFlight.eye_centres(self,foe)
			if centres.is_empty():continue
			mask|=1<<i
			var second:Vector2=centres[1] if centres.size()>1 else Vector2(-1e6,-1e6)
			points[i]=Vector4(centres[0].x,centres[0].y,second.x,second.y)
	light.set_shader_parameter("wary_eye_mask",mask)
	if mask!=0:light.set_shader_parameter("wary_eye_points",points)
	if touch_sense!=null and touch_sense.overlay_material!=null:
		touch_sense.overlay_material.set_shader_parameter("wary_eye_mask",mask)
		if mask!=0:touch_sense.overlay_material.set_shader_parameter("wary_eye_points",points)

func prop_active(prop:Dictionary)->bool:
	# A searched intact chest remains a solid, empty container; a smashed
	# chest is still rubble, regardless of whether its loot was collected.
	return not floor_state.broken.has(prop.id) and (prop.kind in ["chest","explorer_remains"] or not floor_state.opened.has(prop.id))

func prop_visual(prop:Dictionary)->Dictionary:
	if prop.kind=="chest" and (floor_state.opened.has(prop.id) or ChestKeys.unlocked(floor_state,prop)) and not floor_state.broken.has(prop.id):
		var opened:=prop.duplicate()
		opened.lid_open=true
		return opened
	return prop

func _register_obstacles() -> void:
	survey_clearance.clear()
	survey_rays.clear()
	survey_origin=Vector2.INF
	obstacles.clear()
	for rock: Vector3 in rocks:
		if rock.z > 0.:
			obstacles.append(rock)
	prop_collision.clear()
	for prop:Dictionary in plan.get("props",[]):
		if prop_active(prop): prop_collision.append(Layout.prop_bounds(prop))

func _sync_prop_shadows()->void:
	var props:Array=plan.get("props",[])
	var alive:Dictionary={}
	for prop:Dictionary in props:
		if prop_active(prop): alive[prop.id]=true
	# Keep live owner slots stable, reclaim a slot only after its prop
	# disappears. Natural placements keep their original index whenever
	# possible, while spawned props can reuse released shadow slots.
	for id in prop_slots.keys():
		if not alive.has(id): prop_slots.erase(id)
	var occupied:Dictionary={}
	for slot in prop_slots.values(): occupied[slot]=true
	for index in props.size():
		var prop:Dictionary=props[index]
		if not prop_active(prop) or prop_slots.has(prop.id): continue
		var preferred:=index
		if preferred>=DungeonProps.MAX_PROPS or occupied.has(preferred):
			preferred=-1
			for i in DungeonProps.MAX_PROPS:
				if not occupied.has(i):
					preferred=i
					break
		if preferred<0: continue
		prop_slots[prop.id]=preferred
		occupied[preferred]=true
	var boxes:=PackedVector4Array()
	var heights:=PackedFloat32Array()
	var forms:=PackedVector4Array()
	var kinds:=PackedInt32Array()
	boxes.resize(DungeonProps.MAX_PROPS)
	heights.resize(DungeonProps.MAX_PROPS)
	forms.resize(DungeonProps.MAX_PROPS)
	kinds.resize(DungeonProps.MAX_PROPS)
	var count:=0
	for prop:Dictionary in props:
		if not prop_active(prop) or not prop_slots.has(prop.id): continue
		var slot:int=prop_slots[prop.id]
		var visual:=prop_visual(prop)
		var box:=Layout.prop_bounds(prop)
		# The raised lid overhangs its original footprint. Expand only the
		# shadow broad phase; the chest's floor collision does not change.
		if DungeonProps.is_open_chest(visual): box=box.grow(10.)
		elif DungeonProps.is_locked_chest(visual): box=box.grow(4.)
		boxes[slot]=Vector4(box.position.x,box.position.y,box.end.x,box.end.y)
		heights[slot]=DungeonProps.height(visual)
		var heading:=float(prop.heading)*PI/4.
		forms[slot]=Vector4(prop.position.x,prop.position.y,cos(heading),sin(heading))
		kinds[slot]=DungeonProps.shape_index(visual)
		count=maxi(count,slot+1)
	light.set_shader_parameter("prop_shape_data",PropShadowData.texture())
	light.set_shader_parameter("solid_prop_count",count)
	light.set_shader_parameter("solid_prop_boxes",boxes)
	light.set_shader_parameter("solid_prop_heights",heights)
	light.set_shader_parameter("solid_prop_forms",forms)
	light.set_shader_parameter("solid_prop_kinds",kinds)

func spawn_destructibles()->String:
	var active:Array=[]
	for prop:Dictionary in plan.props:
		if prop_active(prop): active.append(prop)
	if active.size()+5>DungeonProps.MAX_PROPS:
		return "Too many intact props. Smash some before spawning five more."
	var serial:int=floor_state.admin_spawn_serial
	var placement_plan:=plan.duplicate()
	placement_plan.rocks=obstacles.duplicate()
	var spawned:=Layout.spawn_destructibles(placement_plan,active,player,enemies,floor_seed(),depth,serial,5)
	if spawned.size()!=5: return "Not enough safe space for five destructibles."
	for prop:Dictionary in spawned:
		Layout.assign_revised_loot(prop,floor_seed(),depth,floor_state.get("round_shield_loot_v1",false),floor_state.get("polearm_loot_v1",false),is_wilderness())
	plan.props.append_array(spawned)
	floor_state.spawned_props.append_array(spawned)
	floor_state.admin_spawn_serial=serial+5
	refresh_prop_collision()
	if not expedition.checkpoint(): return "Spawned five destructibles; save failed."
	return "Spawned 5 destructibles across this floor."

func refresh_prop_collision()->void:
	var previous:=prop_collision.duplicate()
	_register_obstacles()
	_sync_prop_shadows()
	# Smashing a prop changes only the cells intersecting its old
	# expanded footprint. Rebuild such cells, not every route on the
	# entire floor during the strike animation.
	var changed:Array[Rect2]=[]
	for box:Rect2 in previous:
		if box not in prop_collision: changed.append(box)
	for box:Rect2 in prop_collision:
		if box not in previous: changed.append(box)
	_refresh_route_cells(changed)

func _refresh_route_cells(changed:Array[Rect2])->void:
	if grids.is_empty(): _build_routes()
	else:
		for radius:int in grids:
			var grid:AStarGrid2D=grids[radius]
			for box:Rect2 in changed:
				var area:=box.grow(float(radius)+1.)
				var first:=Vector2i(((area.position-grid.offset)/grid.cell_size).floor())
				var last:=Vector2i(((area.end-grid.offset)/grid.cell_size).ceil())
				for y in range(maxi(grid.region.position.y,first.y),mini(grid.region.end.y-1,last.y)+1):
					for x in range(maxi(grid.region.position.x,first.x),mini(grid.region.end.x-1,last.x)+1):
						var cell:=Vector2i(x,y)
						var point:=grid.get_point_position(cell)
						grid.set_point_solid(cell,_navigation_blocked(point,radius+.35))
	# Entry-to-exit overlay is debug-only. Rebuild on demand.
	exit_path_dirty=true

func prop_for_id(id:String)->Dictionary:
	for prop:Dictionary in plan.get("props",[]):
		if prop.id==id or prop.get("fixture_id","")==id: return prop
	return {}

func prop_reachable(prop:Dictionary)->bool:
	if not prop_active(prop): return _clear_path(player,prop.position)
	# Interaction and attack rays aim at the closest exposed face, not
	# the obstructed centre of their own collision box.
	var box:=Layout.prop_bounds(prop)
	var ray:Vector2=prop.position-player
	if ray.length_squared()<.001: return false
	var inv:=Vector2(1./(ray.x if absf(ray.x)>.0001 else .0001),1./(ray.y if absf(ray.y)>.0001 else .0001))
	var first:=((box.position-player)*inv).min((box.end-player)*inv)
	var t:=clampf(maxf(first.x,first.y)-.75/ray.length(),0.,1.)
	return _clear_path(player,player+ray*t)

func interaction_clear(at:Vector2,id:String="")->bool:
	if id!="":
		var prop:=prop_for_id(id)
		if not prop.is_empty(): return prop_reachable(prop)
	return _clear_path(player,at)

# Floor indices 0–2 are the upper three player-facing floors. The
# existing dead-actor ledger also identifies no-loot deaths. Only sites
# present at floor entry emit flies; a fresh death gains them on re-entry.
func _remember_death_site(enemy_id:String,at:Vector2,old:bool)->void:
	if is_wilderness() or depth<0 or depth>=3 or enemy_id.is_empty() or not at.is_finite():return
	if not corpse_sites.has(enemy_id):
		corpse_sites[enemy_id]={"position":at,"seed":posmod(hash([floor_seed(),depth,enemy_id]),65521),"returned":old}

func _remember_corpse(source:Dictionary,at:Vector2,axis:Vector2,legacy:=false)->void:
	# A disappearing hive cloud is neither a slain animal nor a corpse site.
	if source.get("sprite","") in ["bee_swarm","idol"]:return
	if not EnemyKind.demon(str(source.get("sprite",""))) and source.get("kind")!="demon":
		_remember_death_site(source.id,at,legacy)
	var id:String="corpse_"+source.id
	if floor_state.corpses.has(id): return
	var corpse:=CorpseLoot.record(source,at,axis,floor_seed(),depth,legacy)
	if not corpse.is_empty(): floor_state.corpses[id]=corpse

# Keep the persisted native fall orientation aligned with the actual pose.
func _drake_fall_axis(foe:Devil)->Vector2:
	if foe.recoil_facing.length_squared()>.01: return foe.recoil_facing
	if foe.strike.length_squared()>.01: return foe.strike # legacy/scripted dead actor
	var aim:=foe.pos.direction_to(player)
	return aim if aim.length_squared()>.01 else Vector2(foe.facing,0.)

func _enemy_killed(foe:Devil,axis:Vector2)->void:
	for id:String in actor_by_id:
		if actor_by_id[id]==foe:
			if foe.death_order<0 and painting.fallen_bodies.has(foe):
				foe.death_order=int(floor_state.corpse_visual_serial)
				floor_state.corpse_visual_serial=foe.death_order+1
			var fall_axis:=foe.recoil_facing if foe.recoil_facing.length_squared()>.01 else axis
			if foe.creature=="drake":
				fall_axis=_drake_fall_axis(foe)
				foe.recoil_facing=fall_axis.normalized()
			_remember_corpse(_death_source(id,foe),foe.pos,fall_axis)
			if foe.boss_one or foe.creature=="idol" or (is_chieftain_boss() and id==Layout.CHIEFTAIN_ID):expedition.checkpoint()
			return
	# The curated arena has no persisted map; debug actors registered in
	# this floor are handled above. Unregistered test actors retain base behavior.
	super._enemy_killed(foe,axis)

func _death_source(id:String,foe:Devil)->Dictionary:
	var source:Dictionary=enemy_source_by_id[id]
	if Skeletons.modular(foe):
		var skeletal_death:Dictionary=source.duplicate(true)
		skeletal_death.skeleton_data=foe.skeleton_data.duplicate(true)
		return skeletal_death
	if foe.creature!="bandit":return source
	var death:Dictionary=source.duplicate(true)
	death.bandit_data=foe.bandit_data.duplicate(true)
	return death

func spawn_random(sprite:="",at_player:=false)->String:
	var before:=enemies.size()
	var info:=super.spawn_random(sprite,at_player)
	if enemies.size()>before:
		var foe:Devil=enemies[-1]
		var id:String="debug_foe_%d"%int(floor_state.enemy_spawn_serial)
		floor_state.enemy_spawn_serial=int(floor_state.enemy_spawn_serial)+1
		var spawned_sprite:=_enemy_sprite(foe)
		var kind:="reanimated" if spawned_sprite=="skeleton" else ("bandit" if spawned_sprite=="bandit" else ("drake" if spawned_sprite=="drake" else ("demon" if spawned_sprite in ["small_demon","bat_swarm"] else ("dragon" if foe.dragon else ("cultist" if foe.cantor else "wild beast")))))
		var source:Dictionary={"id":id,"sprite":spawned_sprite,"position":foe.pos,"kind":kind}
		if spawned_sprite=="skeleton":
			source.skeleton_seed=hash(Vector4i(floor_seed(),depth,hash(id),0x736b65))
			source.skeleton_depth=depth
			Skeletons.setup(foe,int(source.skeleton_seed),depth)
		if spawned_sprite=="bandit":
			source.bandit_seed=foe.bandit_data.seed
			source.bandit_depth=0
		floor_state.spawned_enemies.append(source)
		enemy_source_by_id[id]=source
		actor_by_id[id]=foe
		if at_player and not expedition.checkpoint(): return "%s; save failed."%info
	return info

func loot_marker_records()->Array:
	# The marker is a discovery cue rather than a physical light. It is
	# never hidden by walls; pickup still requires a reachable path.
	var result:Array=dropped_loot()
	for prop:Dictionary in plan.get("props",[]):
		if prop.kind=="explorer_remains" and prop_active(prop) and not floor_state.opened.has(prop.id) and not prop.loot.is_empty():
			result.append(prop)
		elif ChestKeys.unlocked(floor_state,prop) and prop_active(prop) and not floor_state.opened.has(prop.id) and not prop.loot.is_empty():
			# Unlocking swings the lid open, exposing ordinary loot-preview
			# cells. Partial or full pickup uses the existing claim ledger.
			result.append(prop)
	return result

func loot_markers(view:Rect2)->Array:
	var result:Array=[]
	for drop:Dictionary in loot_marker_records():
		if view.has_point(drop.position):
			# Use the same physical wall/void sight test as the dungeon renderer,
			# not interaction range or whether the room happens to be lit.
			var rare:=false
			var taken:Dictionary=floor_state.get("loot_taken",{}).get(drop.id,{})
			var loose:Dictionary=floor_state.get("player_drops",{}).get(drop.id,{}).get("items",{})
			for gem:String in ["diamond","ruby","emerald"]:
				if loose.has(gem) or (drop.loot.has(gem) and (not taken.has(gem) or (not taken[gem] is bool and int(taken[gem])<int(drop.loot[gem])))):
					rare=true;break
			result.append({"id":drop.id,"position":drop.position,"rare":rare,"opacity":1. if in_sight(drop.position) else .25})
	return result

func dropped_loot()->Array:
	var result:=[]
	var recovered:=ChestKeys.recovery_drop(floor_state)
	if not recovered.is_empty():result.append(recovered)
	for prop:Dictionary in plan.get("props",[]):
		if floor_state.broken.has(prop.id) and not floor_state.opened.has(prop.id) and not prop.loot.is_empty():
			result.append(prop)
	for corpse:Dictionary in floor_state.corpses.values():
		if not floor_state.opened.has(corpse.id) and not corpse.loot.is_empty():
			result.append(corpse)
	# Dropped inventory is a separate, persistent ledger. When merged into
	# existing exposed loot it shares that marker until both sources empty.
	for id:String in floor_state.get("player_drops",{}):
		var drop:Dictionary=floor_state.player_drops[id]
		if drop.get("items",{}).is_empty():continue
		if result.any(func(record):return record.id==id):continue
		var prop:=prop_for_id(id)
		if not prop.is_empty() and (prop.kind=="explorer_remains" or ChestKeys.unlocked(floor_state,prop)) and prop_active(prop) and not floor_state.opened.has(id) and not prop.loot.is_empty():continue
		result.append({"id":id,"kind":"player_drop","position":drop.position,"loot":{},"loot_v2":true})
	return result

# The saved dead-enemy ledger already owns identity, anchor, facing and
# remaining equipment. Restore a presentation-only terminal pose, never an
# actor, contact mask, navigation grid, reward, cinematic or live light.
func _restore_final_body(source:Dictionary,record:Dictionary)->void:
	var sprite:String=str(source.get("sprite",""))
	if EnemyKind.demon(sprite) or sprite in ["bee_swarm","bat_swarm"]:return
	var at:Vector2=record.get("pos",source.position)
	if not at.is_finite():return
	var foe:=Devil.new()
	foe.boss_one=is_boss_one() and source.id==BossOne.BOSS_ID and sprite=="basilisk"
	var outfit_seed:Variant=source.get("skeleton_seed") if sprite=="skeleton" else source.get("bandit_seed",hash(Vector4i(floor_seed(),depth,hash(source.id),0x626e64)))
	var outfit_depth:int=int(source.get("skeleton_depth",depth)) if sprite=="skeleton" else int(source.get("bandit_depth",depth))
	_configure_enemy(foe,sprite,outfit_seed,outfit_depth,int(source.get("bandit_grade_cap",2)),false)
	foe.pos=at
	foe.mode="dead"
	foe.hp=0.
	foe.timer=0.
	foe.wound_seed=int(record.get("wound_seed",foe.wound_seed))
	foe.death_order=int(record.get("death_order",-1))
	if foe.death_order<0:foe.death_order=-1000000+painting.fallen_bodies.size()
	foe.facing=float(record.get("facing",1.))
	foe.recoil_facing=record.get("recoil_facing",Vector2.ZERO)
	if sprite!="idol" and (not foe.recoil_facing.is_finite() or foe.recoil_facing.length_squared()<.01):
		# Older saves may only have a directional loot record. Never aim
		# an already-dead creature toward the returning player.
		var loot:Dictionary=floor_state.corpses.get("corpse_"+str(source.id),{})
		if loot.has("heading"):foe.recoil_facing=Vector2.from_angle(float(loot.heading)*TAU/8.)
		else:foe.recoil_facing=Vector2(foe.facing,0.)
	if sprite=="bandit":
		if source.get("bandit_cynocephalus",false):Bandits.apply_cynocephalus(foe)
		if record.has("bandit_data"):foe.bandit_data.merge(record.bandit_data.duplicate(true),true)
	elif sprite=="skeleton" and record.has("skeleton_data"):
		foe.skeleton_data=record.skeleton_data.duplicate(true)
	painting.remember_fallen_body(foe)

# Ally remains belong to the actual floor where they died, not to the
# traveling follower roster. Only record a real death, not old dead hires
# or a new floor entry; the host checkpoint serializes plain dictionaries.
func remember_fallen_follower(actor)->void:
	var id:String=str(actor.record.get("id",""))
	if id.is_empty() or not actor.pos.is_finite() or floor_state.follower_bodies.has(id):return
	floor_state.follower_bodies[id]={"position":actor.pos,"heading":posmod(roundi(actor.facing.angle()*8./TAU),8),"body":str(actor.record.get("body","male")),"look":actor.rig.look.duplicate(true)}

func _spawn() -> void:
	for source: Dictionary in plan.enemies+floor_state.spawned_enemies:
		var record: Dictionary = floor_state.enemies.get(source.id, {})
		if record.get("flight_state","")=="escaped":continue
		if float(record.get("hp",1.))<=0.:
			_restore_final_body(source,record)
			continue
		var foe := Devil.new()
		foe.pos = source.position
		var outfit_seed:Variant=source.get("skeleton_seed") if source.sprite=="skeleton" else source.get("bandit_seed",hash(Vector4i(floor_seed(),depth,hash(source.id),0x626e64)))
		var outfit_depth:int=int(source.get("skeleton_depth",depth)) if source.sprite=="skeleton" else int(source.get("bandit_depth",depth))
		# Resolve the stable local instance before configuring its profile
		# and allocating the physical route grid, never prewarm radius 23
		# and overwrite it with an unprepared radius 58 afterward.
		foe.boss_one=is_boss_one() and source.id==BossOne.BOSS_ID and source.sprite=="basilisk"
		_configure_enemy(foe,source.sprite,outfit_seed,outfit_depth,int(source.get("bandit_grade_cap",2)),not stream_rooms)
		foe.aetherial=int(source.get("aetherial",0))
		foe.incidental_wildlife=foe.creature=="crow" or (bool(source.get("incidental_wildlife",false)) and EnemyKind.wildlife(foe.creature))
		if foe.creature=="bandit" and source.get("bandit_cynocephalus",false):Bandits.apply_cynocephalus(foe)
		foe.max_hp*=float(source.get("hp_scale",1.))
		foe.hp=foe.max_hp
		if Skeletons.modular(foe) and record.is_empty() and not str(source.id).begins_with("debug_"):foe.mode="dormant"
		for key: String in ENEMY_STATE:
			if record.has(key):
				foe.set(key, record[key])
		for key:String in FLIGHT_STATE:
			if record.has(key):foe.set(key,record[key])
		if EnemyKind.natural_animal(foe.creature):
			for key:String in ANIMAL_STATE:
				if record.has(key):foe.set(key,record[key])
		if foe.creature=="dog_chieftain":
			for key:String in CHIEFTAIN_STATE:
				if record.has(key):foe.set(key,record[key])
		if EnemyKind.canid(foe.creature):
			for key:String in CANID_STATE:
				if record.has(key):foe.set(key,record[key])
			# An old in-flight attack was a grounded bite, not a new leap.
			if not record.has("canid_leap") and foe.mode in ["wind","recover","stagger"]:
				foe.canid_leap=false;foe.canid_leap_ready=false;foe.canid_warn_left=0.
		if EnemyKind.health_retuned(foe.creature):
			foe.hp=EnemyKind.restored_health(foe.creature,record,foe.max_hp,float(source.get("hp_scale",1.)))
		if foe.creature=="skeleton":
			foe.hp=Skeletons.restored_health(record,foe.max_hp,float(source.get("hp_scale",1.)))
		if foe.creature=="giant_toad":
			foe.tongue_aim=record.get("tongue_aim",Vector2.INF)
			foe.tongue_end=record.get("tongue_end",Vector2.INF)
			foe.tongue_height=float(record.get("tongue_height",ToadTongue.TARGET_HEIGHT))
		if foe.creature=="bee_swarm":
			foe.bee_lifetime=clampf(float(record.get("bee_lifetime",BeeSwarm.LIFETIME)),0.,BeeSwarm.LIFETIME)
			foe.bee_stings=clampi(int(record.get("bee_stings",BeeSwarm.STINGS)),0,BeeSwarm.STINGS)
			BeeSwarm.normalize_tactics(foe)
		if foe.creature=="bear":
			foe.bear_followup=bool(record.get("bear_followup",false))
			foe.bear_rear_interrupted=bool(record.get("bear_rear_interrupted",false))
		if foe.creature=="bandit":
			if record.has("bandit_data"):foe.bandit_data.merge(record.bandit_data.duplicate(true),true)
			Bandits.normalize_morale(foe)
			if is_idol_boss() and source.get("idol_worship",false):
				var data:Dictionary=foe.bandit_data
				data.idol_worship=true
				data.look.merge({"tunic":false,"garment":"habit","habit_color":"white","cloth":Color("d9d4bf"),"hood":"hood_up","hood_color":Color("d9d4bf"),"head":"","coif_layer":"","padding_layer":"","mail_layer":"","chest":"","surcoat":false,"right_arm":"","left_arm":"","beard":false},true)
				data.gear=[]
				data.condition={}
				data.provisions={}
				data.weapon=""
				data.shield=""
				data.brave=true
				data.face=source.position.direction_to(BossTwo.BOSS_POSITION)
				foe.pos=source.position
				foe.mode="idle"
			if source.has("camp_site") and not record.has("bandit_data"):
				var data:Dictionary=foe.bandit_data
				data.camp_site=source.camp_site
				data.camp_id=source.camp_id
				data.camp_pose=source.camp_pose
				data.camp_wait=true
				data.face=foe.pos.direction_to(source.camp_site)
				foe.mode="idle"
				# Preserve shield bearers as such. Every free offhand can
				# draw a finite torch when the group is actually alarmed.
				var offhand: String="right_arm" if data.left else "left_arm"
				if str(data.look.get(offhand,"")).is_empty() or (source.get("camp_torchbearer",false) and data.look[offhand] not in ["torch","lantern"]):
					# A designated firekeeper cannot be a shield bearer: retain a
					# stowed shield as physical loot, not as phantom protection.
					if data.look[offhand]==data.shield:data.shield=""
					data.look[offhand]="torch"
					if not "torch" in data.gear:data.gear.append("torch")
					data.condition.torch=.65
		EnemyTactics.normalize_reptilian(foe)
		if Skeletons.modular(foe) and record.has("skeleton_data"):foe.skeleton_data.merge(record.skeleton_data.duplicate(true),true)
		BurnStatus.restore(foe,record.get("burn_remaining",0.),record.get("burn_tick",1.))
		PoisonStatus.restore(foe,record.get("poison_remaining",0.),record.get("poison_tick",1.))
		# Old saves lack the recoil vector. Recover the live facing once,
		# not an unrelated stored attack or a continuously turning recoil.
		if not foe.creature.is_empty() and foe.mode=="stagger" and foe.recoil_facing.length_squared()<.01:
			foe.recoil_facing=foe.pos.direction_to(player)
			if foe.recoil_facing.length_squared()<.01: foe.recoil_facing=Vector2(foe.facing,0.)
		# Existing saves could place the now-larger body by a wall or
		# one of the new brazier feet. Resolve only invalid positions.
		if foe.boss_one and not _actor_position_clear(foe.pos,foe.radius):
			foe.pos=_resolve(foe.pos,foe.radius)
		if is_idol_boss() and source.id==BossTwo.BOSS_ID:
			foe.pos=BossTwo.BOSS_POSITION
			foe.mode="idle"
			foe.velocity=Vector2.ZERO
		actor_by_id[source.id] = foe
		enemies.append(foe)
		if stream_rooms:pending_room_actors.append(foe)
	# Preserve overlap order as well as native cells when corpses share a
	# square. Old saves have no recorded sequence and use source order.
	painting.fallen_bodies.sort_custom(func(a,b):return a.death_order<b.death_order)

func god_mode() -> bool:
	# Share the live Admin Commands toggle with the arena. Never silently
	# override it just because the current floor belongs to a saved run.
	return super.god_mode()

func _move_vector() -> Vector2:
	var move := super._move_vector()
	if Bindings.held("sneak"):
		move *= .52
	return move

var loot_click_held:=false
var loot_click_token:Array=[]
var loot_click_mouse_button:=-1
var loot_cancelled_token:Array=[]

func collect_preview_item(id:String,item:String)->bool:
	return expedition.collect_preview_item(id,item)

func collect_preview_items(id:String,items:Array)->Array:
	return expedition.collect_preview_items(id,items)

func _notification(what:int)->void:
	if what in [NOTIFICATION_WM_MOUSE_EXIT,NOTIFICATION_APPLICATION_FOCUS_OUT] and is_instance_valid(hud):
		hud.loot_sweep_end()
		if loot_click_held:loot_cancelled_token=loot_click_token.duplicate()
		loot_click_held=false
		loot_click_token=[]
		loot_click_mouse_button=-1
	super._notification(what)

# Used only by the explicit saved expedition Revive transaction. The
# actor/world ledgers stay intact; retire only the dead hero's stale
# motion, input and contact samples so they cannot strike on revival.
func revive_after_death()->void:
	phase=Phase.FIGHT
	phase_time=0.
	health_recovery.reset()
	ease.reset()
	velocity=Vector2.ZERO
	impulse=Vector2.ZERO
	freeze=0.
	injury=0.
	flash=0.
	parry=0.
	dodge=0.
	jump_prepare=0.
	jump_prepare_total=0.
	jump_landing=0.
	jump_landing_total=0.
	swing=0.
	swing_id+=1
	attack_linger_frames_left=0
	attack_pose_hold=false
	combo=false
	combo_window=0.
	guard=false
	guard_age=0.
	shieldless_aim=false
	broken=0.
	mace_recoil_swing=-1
	mace_hit_cooldown=0.
	invulnerable=maxf(invulnerable,.62)
	censer_swing.clear()
	# Stop the unreleased animation but retain already released shots,
	# ground zones, and the spent inventory from the normal snapshot.
	throwables.clear_aim()
	throwables.timer=0.
	throwables.item=""
	throwables.released=false
	painting.tracing=false
	painting.traced_id=-1
	painting.touched.clear()
	painting.inner_touched.clear()
	painting.sword_touched.clear()
	painting.clear_head_contacts()
	painting.sword_motion=null
	painting.mace_impact_swing=-1
	painting.burn_visuals.states.erase(self)
	painting.poison_visuals.clear_actor(self)
	_bind_dynamic_fire_lights()
	painting.queue_redraw()

func pause_game()->void:
	if is_instance_valid(hud): hud.loot_sweep_end()
	# Pause may open Equipment while a physical loot button is held. Do
	# not keep owning its motion in menus; consume only the pending release.
	if loot_click_held:loot_cancelled_token=loot_click_token.duplicate()
	loot_click_held=false
	loot_click_token=[]
	loot_click_mouse_button=-1
	super.pause_game()

func _input(event:InputEvent)->void:
	if boss_intro_active() and not paused:return
	if AtEase.activity(event): ease.reset()
	if not loot_cancelled_token.is_empty() and not event.is_echo() and Bindings.token(event)==loot_cancelled_token:
		loot_cancelled_token=[]
		if not event.is_pressed():
			get_viewport().set_input_as_handled()
			return
	# Own the whole physical gesture, including release after loot disappears.
	if loot_click_held and event is InputEventMouseMotion and loot_click_mouse_button>0:
		pointer=event.position
		if not paused and mouse_in_window and is_instance_valid(hud): hud.loot_sweep_motion(pointer)
		get_viewport().set_input_as_handled()
		return
	if loot_click_held and not event.is_echo() and Bindings.token(event)==loot_click_token and not event.is_pressed():
		if event is InputEventMouse: pointer=event.position
		if is_instance_valid(hud):
			if loot_click_mouse_button>0 and not paused: hud.loot_sweep_motion(pointer)
			hud.loot_sweep_end()
		loot_click_held=false
		loot_click_token=[]
		loot_click_mouse_button=-1
		if attack_bindings_down.is_empty():
			attack_held=false
			released_after_tap=false
			tap_left=0.
		get_viewport().set_input_as_handled()
		return
	if Bindings.matches(event,"loot_pointer") and not event.is_echo() and event.is_pressed():
		if loot_click_held and Bindings.token(event)==loot_click_token:
			get_viewport().set_input_as_handled()
			return
		if not paused and is_instance_valid(hud) and hud.loot_sweep_begin(event.position if event is InputEventMouse else pointer):
			if event is InputEventMouse: pointer=event.position
			expedition.interaction_ctrl_stage=null
			loot_click_held=true
			loot_click_token=Bindings.token(event)
			loot_click_mouse_button=event.button_index if event is InputEventMouseButton else -1
			if attack_bindings_down.is_empty():
				attack_held=false
				released_after_tap=false
				tap_left=0.
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _unhandled_input(event: InputEvent) -> void:
	if boss_intro_active() and not paused:return
	if Bindings.matches(event,"restart"):
		if event.is_pressed() and not event.is_echo(): _admin_key(KEY_R)
		return
	if Bindings.matches(event,"explore") or Bindings.matches(event,"debug"):
		return
	super._unhandled_input(event)

func _combat_step(dt:float)->void:
	if not boss_intro_active():super._combat_step(dt)

# Retiring a fleeing actor is not a death. Keep its original ledger and
# gear, but never spawn a corpse/gold. The ordinary post-tick enemy-array
# filter removes the now-inactive actor without mutating its iteration.
func _retire_fleeing_foe(foe:Devil,persist_now:=false)->void:
	foe.flight_state="escaped"
	foe.mode="escaped"
	foe.hp=0.
	foe.timer=0.
	foe.velocity=Vector2.ZERO
	DungeonFlight.clear_route(foe)
	if foe.creature=="bandit":painting.release_bandit_masks(foe)
	if Skeletons.modular(foe):painting.release_skeleton_masks(foe)
	# No corpse is drawn for an escaped foe. Its stable equipment and
	# disposition remain in the floor ledger, not the live art rigs.
	foe.bandit_rig=null;foe.bandit_body=null;foe.skeleton_rig=null;foe.skeleton_body=null
	alerted_until.erase(foe)
	if persist_now:expedition.checkpoint.call_deferred()

func retire_cornered_on_departure()->void:
	if is_wilderness():return
	for foe:Devil in enemies:
		if foe.hp>0. and DungeonFlight.should_retire(foe):_retire_fleeing_foe(foe)

func pending_mercy()->Variant:
	if is_wilderness():return null
	for foe:Devil in enemies:
		if foe.hp>0. and foe.mode=="beg":return foe
	return null

func choose_mercy(foe:Devil,spare:bool)->void:
	if foe.hp<=0. or foe.mode!="beg":return
	foe.flight_state="spared" if spare else "helpless"
	foe.flight_cornered=false
	foe.flight_mercy_offered=true
	foe.mode="flee" if spare else "helpless"
	foe.velocity=Vector2.ZERO
	foe.ally_target=null
	DungeonFlight.clear_route(foe)

func _dungeon_flight_step(foe:Devil,dt:float)->bool:
	if is_wilderness() or foe.boss_one or foe.creature=="dog_chieftain" or foe.hp<=0. or EnemyKind.wildlife(foe.creature):return false
	if foe.mode in ["beg","helpless"]:
		foe.velocity=Vector2.ZERO
		foe.bandit_data.face=foe.pos.direction_to(player)
		foe.ally_target=null
		# Entering mercy initially snaps toward the knight, but an already
		# kneeling person is not a committed strike and must not jitter.
		EnemyFacing.advance(foe,dt,foe.bandit_data.face)
		return true
	var committed:=foe.mode in ["wind","lunge","recover","stagger","chant","guard"] and foe.timer>0.
	if committed:return false # no cancelling a committed swing or landing
	if DungeonFlight.wary(foe) and not foe.flight_lit:
		var sight:=foe.pos.distance_to(player)<=DungeonFlight.FEAR_DISTANCE and _clear_path(foe.pos,player)
		if sight and (foe.flight_state=="dark" or foe.flight_state==""):
			foe.light_probe_wait-=dt
			if foe.light_probe_wait<=0.:
				foe.light_probe_wait=.20
				foe.light_probe_value=EnemyTactics.player_light_at(self,foe.pos)
			if foe.light_probe_value>=DungeonFlight.DISCOVER_LIGHT:
				foe.flight_lit=true
				foe.flight_state=""
				foe.flight_cornered=false
				foe.tactic=""
				foe.mode="idle"
				foe.canid_cower_left=0.
				DungeonFlight.clear_route(foe)
				alerted_until[foe]=clock+3.2
			elif foe.flight_state=="":
				foe.flight_state="dark"
				foe.canid_cower_left=0.
				DungeonFlight.clear_route(foe)
		# A packmate's alert or a follower alone must not make an
		# undiscovered animal charge through the dark at the knight.
		if foe.flight_state=="" and not foe.flight_lit and not sight:
			foe.mode="idle"
			foe.canid_pose=""
			EnemyFacing.advance(foe,dt,player-foe.pos)
			return true
	if foe.flight_state=="" and ((foe.creature=="bandit" and Bandits.panics(foe)) or (EnemyTactics.can_flee(foe) and foe.tactic=="flee")):
		foe.flight_state="panic"
		DungeonFlight.clear_route(foe)
	if foe.flight_state not in ["panic","dark","spared"]:return false
	# Make the entrance an actual physical goal, with no route-to-goal
	# success when a corridor is sealed or the hero occupies its entry.
	if DungeonFlight.gate_reached(self,foe):
		_retire_fleeing_foe(foe,true)
		return true
	foe.flight_wait=maxf(0.,foe.flight_wait-dt)
	if foe.flight_wait<=0. and claim_tactical_plan():
		var stalled:bool=not foe.flight_cornered and not foe.flight_path.is_empty() and foe.flight_last.is_finite() and foe.flight_last.distance_to(foe.pos)<4.
		var reachable:=DungeonFlight.plan(self,foe)
		foe.flight_last=foe.pos
		if not reachable or stalled:
			foe.flight_failures+=1
		else:
			foe.flight_failures=0
			foe.flight_cornered=false
		if foe.flight_failures>=DungeonFlight.CORNER_PLANS:
			foe.flight_cornered=true
			if foe.flight_state=="panic" and DungeonFlight.can_beg(self,foe):
				foe.flight_mercy_offered=true
				if DungeonFlight.mercy_roll(foe):
					foe.mode="beg"
					foe.velocity=Vector2.ZERO
					foe.ally_target=null
					foe.bandit_data.face=foe.pos.direction_to(player)
					EnemyFacing.adopt(foe,foe.bandit_data.face)
					return true
	# A wounded, cornered actor fights with the real shared attack machine
	# until its route opens. A merely undiscovered animal cannot attack
	# before illumination, and a spared human is never hostile again.
	if foe.flight_cornered and foe.flight_state=="panic":
		foe.tactic="enraged" if foe.creature!="bandit" else ""
		if foe.mode=="flee":foe.mode="idle"
		alerted_until[foe]=clock+3.2
		return false
	foe.hurt=maxf(0.,foe.hurt-dt)
	foe.cooldown=maxf(0.,foe.cooldown-dt*EnemyTactics.cooldown_rate(foe)/settings.enemy_recovery)
	if foe.hit_stun>0.:
		foe.hit_stun=maxf(0.,foe.hit_stun-dt)
		_advance_enemy_walk(foe,dt,Vector2.ZERO)
		_separate_enemy_body(foe)
		# Escape's stunned branch is still a live simulation tick; keep the
		# shared discrete direction initialized and its cooldown advancing.
		EnemyFacing.advance(foe,dt,player-foe.pos)
		return true
	foe.ally_target=null
	foe.canid_pose=""
	foe.tactic="flee" if foe.creature!="bandit" else ""
	var axis:=DungeonFlight.route_direction(self,foe)
	foe.mode="walk" if axis.length_squared()>.001 else "idle"
	if axis.length_squared()>.001:
		foe.tactic_facing=axis
		if foe.creature=="bandit":foe.bandit_data.face=axis
		foe.stride+=dt*(8. if foe.creature=="bandit" else float(EnemyKind.profile(foe.creature).get("stride",6.)))*settings.enemy_speed
	else:
		foe.tactic_facing=Vector2.ZERO
		if foe.creature=="bandit":foe.bandit_data.face=foe.pos.direction_to(player)
	var previous:=_advance_enemy_walk(foe,dt,axis*DungeonFlight.movement_speed(self,foe))
	_separate_enemy_body(foe)
	_enemy_bleed_move(foe,previous)
	EnemyFacing.advance(foe,dt,player-foe.pos)
	if DungeonFlight.gate_reached(self,foe):_retire_fleeing_foe(foe,true)
	return true

# Camp calm overrides mundane pursuit but never damage/recoil or the
# ordinary active AI. The first lit sighting wakes this same fire's group;
# stowed weapons and carried emitters return before combat advances.
func _wake_camp_bandit(foe:Devil)->bool:
	if foe.creature!="bandit" or not foe.bandit_data.get("camp_wait",false):return false
	var attacked:=foe.mode!="idle" or foe.hp<foe.max_hp
	var sight:=EnemyTactics.player_has_light(self) and player.distance_to(foe.pos)<230. and _clear_path(foe.pos,player)
	if attacked or sight:
		for ally:Devil in enemies:
			if ally.creature!="bandit" or not ally.bandit_data.get("camp_wait",false) or ally.bandit_data.get("camp_id","")!=foe.bandit_data.get("camp_id",""):continue
			ally.bandit_data.camp_wait=false
			alerted_until[ally]=clock+3.2
		return false
	foe.velocity=Vector2.ZERO
	foe.mode="idle"
	return true

# Wary wolves must each have encountered the carried light before
# joining a combat pack. Wilderness keeps its original collective hunt.
func wolf_pack_requires_discovery()->bool:
	return not is_wilderness()

func _devil(foe: Devil, dt: float) -> void:
	if boss_intro_active():return
	if foe.hp<=0. or foe.mode=="dead":
		super._devil(foe,dt)
		return
	# The Chieftain has an independent bounded action machine. Gate the
	# authored boss's initial approach until the knight reaches the arena,
	# then leave committed strikes/dashes to that machine even on retreat.
	if foe.creature=="dog_chieftain":
		if is_chieftain_boss() and foe==boss_actor() and not floor_state.get("chieftain_awake",false):
			if not boss_room_contains(player):
				foe.velocity=Vector2.ZERO
				return
			floor_state.chieftain_awake=true
		super._devil(foe,dt)
		return
	if is_idol_boss() and (foe.creature=="idol" or foe.bandit_data.get("idol_worship",false)):
		foe.velocity=Vector2.ZERO
		foe.landing_slide=Vector2.ZERO
		foe.hit_stun=maxf(0.,foe.hit_stun-dt)
		foe.hurt=maxf(0.,foe.hurt-dt)
		if foe.hp>0.:foe.mode="idle"
		return
	if _wake_camp_bandit(foe):
		# A calm camp bypasses pursuit, not the presentation clock. Use
		# the hearth's bearing rather than a distant unseen knight.
		var hearth_axis:=foe.pos.direction_to(foe.bandit_data.camp_site)
		if not hearth_axis.is_zero_approx():foe.bandit_data.face=hearth_axis
		EnemyFacing.advance(foe,dt,hearth_axis)
		return
	# Bees always have a finite lifetime; floor sensing may not park
	# one out of sight and indefinitely suspend its dispersal clock.
	if BeeSwarm.untouchable(foe) or foe.creature=="crow":
		super._devil(foe,dt)
		return
	if not is_wilderness() and not EnemyKind.wildlife(foe.creature):
		EnemyTactics.update_wounded(foe,self)
		if _dungeon_flight_step(foe,dt):return
	if foe.mode in ["idle", "walk"] and foe.hp > 0.:
		var sensing := 370. if foe.boss_one else 230.
		if Bindings.held("sneak"):
			sensing *= .63
		# Light can reach a leaper outside ordinary sensing range, or
		# graze a corner unseen to the player's centre. Probe only a few
		# times a second and keep the committed angry/flee intent alive.
		var lit:=false
		if EnemyTactics.penitent(foe) and foe.tactic!="angry" and EnemyTactics.player_has_light(self) and player.distance_to(foe.pos)<EnemyTactics.light_range(self):
			foe.light_probe_wait-=dt
			if foe.light_probe_wait<=0.:
				foe.light_probe_wait=.24
				foe.light_probe_value=EnemyTactics.player_light_at(self,foe.pos)
			lit=foe.light_probe_value>EnemyTactics.SHADOW_THRESHOLD
		else:
			foe.light_probe_wait=0.
			foe.light_probe_value=0.
		if lit or (player.distance_to(foe.pos) < sensing and _clear_path(foe.pos, player)) or (follower_party!=null and follower_party.target_for_enemy(foe,230.)!=null):
			alerted_until[foe] = clock + 3.2
		if foe.creature=="bandit" or WolfPack.is_wolf(foe):
			# A nearby packmate or brigand who sees the party alerts companions.
			# Copy only a live deadline, never extend it recursively.
			for ally:Devil in enemies:
				if ally!=foe and ((foe.creature=="bandit" and ally.creature=="bandit") or (WolfPack.is_wolf(foe) and WolfPack.is_wolf(ally) and (is_wilderness() or ally.flight_lit))) and ally.hp>0. and ally.pos.distance_squared_to(foe.pos)<pow(WolfPack.NEIGHBOR if WolfPack.is_wolf(foe) else 160.,2) and _clear_path(ally.pos,foe.pos):
					alerted_until[foe]=maxf(float(alerted_until.get(foe,0.)),float(alerted_until.get(ally,0.)))
		if foe.tactic not in ["shadow","angry","flee","enraged"] and clock >= alerted_until.get(foe, 0.) and foe.velocity.length_squared() < 4.:
			if not (foe.creature=="giant_toad" and foe.mode=="walk" and EnemyKind.hop_landing_pending(foe.stride*1.5/TAU)):
				foe.mode = "idle"
				foe.canid_pose=""
				if EnemyKind.canid(foe.creature):
					foe.canid_warn_left=-1.;foe.canid_circle_time=0.;foe.canid_hunt_time=0.;foe.canid_leap_ready=true
				# Sleeping/sensing-limited actors use the same presentation clock.
				EnemyFacing.advance(foe,dt,_enemy_target_point(foe)-foe.pos)
				return
	super._devil(foe, dt)

func _sweep(mounted_contacts:Dictionary={}) -> void:
	super._sweep(mounted_contacts)
	if _mace_recoiling() or painting.traced_id!=swing_id: return
	var changed:=false
	var hit:=false
	# Sort only possible contacts, not the entire floor's prop set on every
	# active attack tick. The original nearest-first hit order is retained.
	var props:Array=[]
	for prop:Dictionary in plan.get("props",[]):
		if not prop.breakable or prop.get("locked",false) or not prop_active(prop) or prop_hit_swings.get(prop.id,-1)==swing_id:continue
		if player.distance_squared_to(prop.position)<=240.*240.:props.append(prop)
	props.sort_custom(func(a,b): return player.distance_squared_to(a.position)<player.distance_squared_to(b.position))
	for prop:Dictionary in props:
		if not painting.overlaps_prop(prop_visual(prop)) or not prop_reachable(prop): continue
		prop_hit_swings[prop.id]=swing_id
		hit=true
		var weapon:=_strike_weapon()
		var remaining:=0 if Cut.smashes(weapon) else maxi(0,prop_remaining_hits(prop)-1)
		if Cut.recoils(weapon):
			painting.impact_sparks(painting.prop_contact_point,direction,7 if weapon=="torch" else 9)
		floor_state.prop_hits[prop.id]=remaining
		if remaining==0:
			if break_prop(prop,false): changed=true
		else:
			_sfx("wood",-14.)
			painting.burst_prop(prop,direction,3)
	if hit:
		# A solid object costs a successful contact too, but never
		# expend weapon condition twice in the same multi-target swing.
		if strike_condition_id!=swing_id:
			strike_condition_id=swing_id
			strike_condition_weapon=inventory.weapon_item()
			strike_condition_factor=inventory.weapon_multiplier(strike_condition_weapon)
		if sharpness_wear_swing!=swing_id:
			sharpness_wear_swing=swing_id
			inventory.wear_weapon(strike_condition_weapon)
		if changed:
			refresh_prop_collision()
			expedition.status=""
		expedition.checkpoint()
	if swing_id==rubble_swing: return
	for rubble: Dictionary in plan.breakables:
		if floor_state.broken.has(rubble.id):
			continue
		var offset: Vector2 = rubble.position - player
		var radius: float=rocks[rubble.index].z
		if offset.length_squared()>pow(220.+radius,2) or not painting.overlaps_rock(rubble.position,radius):
			continue
		if not _clear_path(player, rubble.position - offset.normalized() * (rocks[rubble.index].z + 1.)):
			continue
		rubble_swing = swing_id
		if Cut.recoils(_strike_weapon()): painting.impact_sparks(painting.prop_contact_point,direction,7 if _strike_weapon()=="torch" else 9)
		break_rubble(rubble)
		break

func prop_remaining_hits(prop:Dictionary)->int:
	if not prop_active(prop): return 0
	return maxi(1,int(floor_state.prop_hits.get(prop.id,prop.get("max_hits",Layout.prop_max_hits(prop.kind)))))

func break_prop(prop:Dictionary,refresh:=true)->bool:
	if not prop.breakable or prop.get("locked",false) or not prop_active(prop): return false
	var visual:=prop_visual(prop)
	floor_state.broken[prop.id]=true
	var fixture_id:String=str(prop.get("fixture_id",""))
	# Extinguish the old emitter first, then release the finite burning
	# ground patch using the actual fire-flask persistence/effect path.
	if not fixture_id.is_empty() and floor_state.lit_fixtures.has(fixture_id):
		floor_state.lit_fixtures.erase(fixture_id)
		_sync_fixtures()
		if prop.kind in LightFurniture.BURNING_VESSELS:throwables._shatter("flame_flask",prop.position,true)
	_sfx("splinter")
	floor_state.prop_hits[prop.id]=0
	var count:=clampi(18+6*(int(prop.get("max_hits",Layout.prop_max_hits(prop.kind)))-1),18,64)
	painting.burst_prop(visual,direction,count)
	if refresh:
		refresh_prop_collision()
		expedition.checkpoint()
	return true

func break_rubble(rubble: Dictionary) -> void:
	_sfx("quake",-18.,1.32)
	floor_state.broken[rubble.id] = true
	var rock:Vector3=rocks[rubble.index]
	rocks[rubble.index] = NO_ROCK
	_register_obstacles()
	light.set_shader_parameter("rocks", PackedVector3Array(rocks))
	var extent:=Vector2.ONE*rock.z
	var changed:Array[Rect2]=[Rect2(Vector2(rock.x,rock.y)-extent,extent*2.)]
	_refresh_route_cells(changed)
	painting.burst(rubble.position, direction, true)

func light_camp() -> void:
	_sfx("ember")
	floor_state.fire = true
	_sync_fixtures()

func fixture_active(fixture:Dictionary)->bool:
	var prop_id:String=str(fixture.get("prop_id",""))
	if prop_id.is_empty():
		for prop:Dictionary in plan.props:
			if prop.get("fixture_id","")==fixture.id:prop_id=prop.id;break
	return prop_id.is_empty() or not floor_state.broken.has(prop_id)

func light_fixture(fixture: Dictionary) -> void:
	if not fixture_active(fixture):return
	_sfx("ember",-18.)
	floor_state.lit_fixtures[fixture.id] = true
	_sync_fixtures()

# A Flask lights the real fixture record, not another temporary light.
# Contact is the authored, wall-clipped fire mask on the fixture's actual
# ground support, never its interaction marker or projected high flame tip.
func _flask_reaches(patch:Dictionary,ground:Vector2)->bool:
	return throwables.contains(patch,ground) and throwables.first_wall(patch.position,ground)==Vector2.INF

func ignite_flask_fixtures(patch:Dictionary,checkpoint_now:=true)->void:
	if is_wilderness():return
	var changed:=false
	for fixture:Dictionary in plan.fixtures:
		if floor_state.lit_fixtures.has(fixture.id) or not fixture_active(fixture):continue
		var reached:=false
		if fixture.kind=="candle":
			for i in int(fixture.count):
				var ground:=_candle_foot(fixture,i)+Vector2(0.,fixture.lift)
				if fixture.get("rock",-1)>=0:ground.y=_fixture_ground(fixture).y
				if _flask_reaches(patch,ground):
					reached=true
					break
		else:reached=_flask_reaches(patch,_fixture_ground(fixture))
		if reached:
			floor_state.lit_fixtures[fixture.id]=true
			changed=true
	if not floor_state.fire and _flask_reaches(patch,_fire_position()):
		floor_state.fire=true
		changed=true
	if changed:
		_sync_fixtures()
		# The spent airborne unit has already been removed and the clipped
		# patch appended, so all newly lit fixtures and the zone persist
		# atomically in the ordinary expedition checkpoint. A broken
		# prop instead commits the same state after completing its strike.
		if checkpoint_now:expedition.checkpoint()

func _sync_fixtures() -> void:
	var lamps := PackedVector4Array()
	var grounds := PackedVector3Array()
	var boss_brazier_mask:=0
	var extra_power:=PackedFloat32Array()
	# Reserve one actual lamp slot for the high-output bonfire when lit.
	var limit:=7 if floor_state.fire else 8
	for fixture: Dictionary in plan.fixtures:
		if not floor_state.lit_fixtures.has(fixture.id) or not fixture_active(fixture):
			continue
		if lamps.size()>=limit: break
		var flame := _fixture_emitter(fixture)
		var ground := _fixture_ground(fixture)
		var rock: int = fixture.get("rock",-1)
		# Slot identity, not fixture art or a wider radius, grants the
		# explicit triple-output boss-room brazier profile.
		if (is_boss_one() or is_boss_two()) and fixture.kind=="brazier" and fixture.get("boss_room_brazier",false):boss_brazier_mask|=1<<lamps.size()
		lamps.append(Vector4(flame.x,flame.y,float(fixture.get("radius",FIXTURE_RADII.get(fixture.kind,142.))),ground.y-flame.y))
		var support: int = rock+walls.size() if rock>=0 else fixture.wall
		extra_power.append(maxf(0.,float(fixture.get("power",1.))-1.))
		if LightFurniture.has_prop(fixture.kind):
			var props:Array=plan.get("props",[])
			for i in props.size():
				if props[i].get("fixture_id","")==fixture.id:
					support=DungeonProps.FIRST_OWNER+int(prop_slots.get(props[i].id,i))
					break
		grounds.append(Vector3(ground.x,ground.y,support))
	var camp_index:=-1
	if floor_state.fire:
		var ground := _fire_position()
		var flame := ground-Vector2(0,CAMP_EMITTER_HEIGHT)
		camp_index=lamps.size()
		lamps.append(Vector4(flame.x,flame.y,FIXTURE_RADII.campfire,ground.y-flame.y))
		grounds.append(Vector3(ground.x,ground.y,-1))
		extra_power.append(0.)
	light.set_shader_parameter("fixture_count",lamps.size())
	light.set_shader_parameter("boss_brazier_mask",boss_brazier_mask)
	light.set_shader_parameter("boss_brazier_power",BossOne.BRAZIER_POWER)
	light.set_shader_parameter("campfire_fixture",camp_index)
	light.set_shader_parameter("campfire_power",CAMP_POWER)
	lamps.resize(8)
	grounds.resize(8)
	extra_power.resize(8)
	light.set_shader_parameter("fixture_extra_power",extra_power)
	light.set_shader_parameter("fixtures",lamps)
	light.set_shader_parameter("fixture_grounds",grounds)

func _fixture_foot(fixture: Dictionary) -> Vector2:
	return fixture.sill + Vector2(0,12) if fixture.kind=="torch" else fixture.sill

func _fixture_ground(fixture: Dictionary) -> Vector2:
	if fixture.kind in DungeonProps.LIGHT_KINDS:
		var c:=LightFurniture.centroid(fixture)
		return Vector2(c.x,c.y)
	if fixture.kind!="candle":
		return _fixture_foot(fixture)
	var middle := floori(float(fixture.count)*.5)
	var foot := _candle_foot(fixture,middle)
	var rock: int = fixture.get("rock",-1)
	if rock >= 0:
		var support: Vector3 = rocks[rock]
		return Vector2(foot.x,support.y)
	return foot

func _fixture_emitter(fixture: Dictionary) -> Vector2:
	if fixture.kind in DungeonProps.LIGHT_KINDS:
		var c:=LightFurniture.centroid(fixture)
		return Vector2(c.x,c.y-c.z-4.)
	if fixture.kind=="campfire":return _fixture_foot(fixture)-Vector2(0.,CAMP_EMITTER_HEIGHT)
	# The bright core is shared by the rendered flame and the light's
	# screen position. A cluster uses one of its actual candle wicks.
	if fixture.kind=="candle":
		var middle := floori(float(fixture.count)*.5)
		return _candle_wick(fixture,middle)-Vector2(0,4)
	return _fixture_wick(fixture,_fixture_foot(fixture))-Vector2(0,5)

func _camp_wick() -> Vector2:
	return _fire_position()-Vector2(0,4)

const STAIRWAYS_PATH:="res://art/dungeon_props/stone_stairways.png"
const STAIRWAYS_MATERIAL_PATH:="res://art/dungeon_props/stone_stairways_material.png"
const DESCENDING_TREADS_PATH:="res://art/dungeon_props/descending_stair_treads.png"
const DESCENDING_MATERIAL_PATH:="res://art/dungeon_props/descending_stair_treads_material.png"
var stairways_texture:Texture2D
var stairways_material:Texture2D
var stair_treads_texture:Texture2D
var stair_treads_material:Texture2D
var stair_gate_state:=-1

func side_stair_gates()->Array:
	return plan.gates.filter(func(gate:Dictionary):return Layout.gate_normal(gate)!=Vector2.DOWN)

func draw_wall_details(canvas: Node2D, wall: int) -> void:
	for gate: Dictionary in plan.gates:
		if gate.wall != wall or Layout.gate_normal(gate)!=Vector2.DOWN:continue
		draw_gate_art(canvas,gate,gate.sill)

func draw_gate_art(canvas:Node2D,gate:Dictionary,foot:Vector2)->void:
	var down:bool=gate.kind=="exit"
	var theme:=clampi(dungeon_environment_theme(),0,2)
	if stairways_texture==null:
		stairways_texture=load(STAIRWAYS_PATH)
		stairways_material=load(STAIRWAYS_MATERIAL_PATH)
	# Exact native wall-plane coordinates, whether baked into the south
	# face or in an independently registered side-face patch.
	var cell:=0 if not down else (2 if (is_boss_one() or is_boss_two()) and not exit_unlocked() else 1)
	var rect:=Rect2(foot-Vector2(36,112),Vector2(72,112))
	var src:=Rect2(float(cell)*36.,float(theme)*56.,36.,56.)
	canvas.draw_texture_rect_region(stairways_texture,rect,src)
	RenderingServer.canvas_item_add_texture_rect_region(canvas.surface_canvas,rect,stairways_material.get_rid(),src,Color(1.,(int(gate.wall)+1)/32.,1.))
	if (is_boss_one() or is_boss_two()) and down:stair_gate_state=0 if cell==2 else 1

func _refresh_stair_gate()->void:
	if (not is_boss_one() and not is_boss_two()) or stair_gate_state<0:return
	var opened:=int(exit_unlocked())
	if opened==stair_gate_state:return
	stair_gate_state=opened
	# Static masonry pages are baked once; refresh only on the boss
	# lock transition, not every frame or for any ordinary staircase.
	var masonry=painting.masonry
	masonry.colors.render_target_update_mode=SubViewport.UPDATE_ONCE
	masonry.relief.render_target_update_mode=SubViewport.UPDATE_ONCE
	masonry.queue_redraw()

func draw_descent_ground(canvas)->void:
	var theme:=clampi(dungeon_environment_theme(),0,2)
	for gate:Dictionary in plan.gates:
		if gate.kind!="exit" or not exit_unlocked():continue
		var foot:Vector2=gate.sill
		var normal:=Layout.gate_normal(gate)
		if (player-foot).dot(normal)<0. or not in_sight(gate.position):continue
		var angle:=normal.angle()-PI*.5
		var transform:=Transform2D(angle,foot)
		var rect:=Rect2(-36,0,72,40)
		if not Rect2(camera,view_size).grow(4.).intersects(transform*rect):continue
		if stair_treads_texture==null:
			stair_treads_texture=load(DESCENDING_TREADS_PATH)
			stair_treads_material=load(DESCENDING_MATERIAL_PATH)
		var src:=Rect2(0,float(theme)*20.,36.,20.)
		if normal==Vector2.DOWN:
			# Preserve the exact old south-facing draw coordinates.
			canvas.draw_texture_rect_region(stair_treads_texture,Rect2(foot+rect.position,rect.size),src)
			RenderingServer.canvas_item_add_texture_rect_region(canvas.surface_canvas,Rect2(foot+rect.position,rect.size),stair_treads_material.get_rid(),src,Color.WHITE)
		else:
			canvas.draw_set_transform_matrix(transform)
			RenderingServer.canvas_item_add_set_transform(canvas.surface_canvas,transform)
			canvas.draw_texture_rect_region(stair_treads_texture,rect,src)
			RenderingServer.canvas_item_add_texture_rect_region(canvas.surface_canvas,rect,stair_treads_material.get_rid(),src,Color.WHITE)
			canvas.draw_set_transform(Vector2.ZERO)
			RenderingServer.canvas_item_add_set_transform(canvas.surface_canvas,Transform2D.IDENTITY)

func projected_wick(fixture: Dictionary) -> Vector2:
	var foot := _fixture_foot(fixture)
	return project_wall(fixture.sill,foot.y-_fixture_wick(fixture,foot).y)

# Wall mounts are emitted in wall-index order, then original fixture order.
# Group fresh on each draw so script-authored/mutated plans and live tested
# fixtures need no invalidation or save format changes. The old nested scan
# visited every fixture for each wall, even when no torch was attached.
func _wall_mount_fixtures()->Array[Dictionary]:
	var by_wall:Dictionary={}
	for fixture:Dictionary in plan.fixtures:
		if fixture.kind!="torch":continue
		var wall:int=fixture.wall
		if wall<0 or wall>=walls.size() or player.y<=walls[wall].end.y:continue
		if not by_wall.has(wall):by_wall[wall]=[]
		by_wall[wall].append(fixture)
	var order:Array=by_wall.keys()
	order.sort()
	var result:Array[Dictionary]=[]
	for wall in order:
		result.append_array(by_wall[wall])
	return result

func draw_wall_mounts(canvas)->void:
	for fixture in _wall_mount_fixtures():
		_draw_wall_mount(canvas,fixture)

func _draw_wall_mount(canvas,fixture:Dictionary)->void:
	var wall:int=fixture.wall
	canvas.draw_mount(WALL_TORCH,fixture,TORCH_MOUNT_LIFT.y)
	if floor_state.lit_fixtures.has(fixture.id):
		var wick := projected_wick(fixture)
		var frame := TorchFlame.frame_at(clock)
		var top:=wick-Vector2(11.,30.)
		var core:=top+(Vector2(TorchFlame.CORE)+Vector2(.5,.5))*2.
		var lift:=TORCH_MOUNT_LIFT.y-TORCH_WICK.y
		canvas.draw_prop_sprite(TORCH_FLAME,Rect2(top,TORCH_FLAME_FRAME*2.),wall,
			Vector2.ONE,Rect2(Vector2(frame*TORCH_FLAME_FRAME.x,0),TORCH_FLAME_FRAME),true,
			lift,false,true)
		for spark in TorchFlame.mounted_sparks(clock,hash(fixture.id),core):
			canvas.draw_torch_spark(spark,wall,lift+core.y-spark.position.y,true)

func _sprite(canvas, texture: Texture2D, foot: Vector2, support := -1,
		brightness := Vector2.ONE, lift := 0., lit_candle := false) -> void:
	var size := texture.get_size()*2.
	var top := (foot-Vector2(size.x*.5,size.y)).snapped(Vector2(2,2))
	canvas.draw_prop_sprite(texture,Rect2(top,size),support,brightness,Rect2(),false,lift,lit_candle)

func _candle_foot(fixture: Dictionary, index: int) -> Vector2:
	var rock: int = fixture.get("rock",-1)
	if rock>=0:
		# The interaction sill is in FRONT of the collider; it is not
		# the top surface. Masonry's apex is at -.77*radius. Place each
		# candle lower on the visible upper facets, within their outline.
		var stone:Vector3=rocks[rock]
		var spacing:=minf(8.,stone.z*.51)
		var x:float=(index-(fixture.count-1)*.5)*spacing
		var y:float=-stone.z*.46+float(index%2)*2.
		return (Vector2(stone.x,stone.y)+Vector2(x,y)).snapped(Vector2(2,2))
	var base: Vector2 = fixture.sill - Vector2(0,fixture.lift)
	var shift := Vector2((index-(fixture.count-1)*.5)*9.,index%2*2.)
	return (base+shift).snapped(Vector2(2,2))

# Native, non-emissive wax textures. A small irregular collar beneath the
# candle and tapered drips extend down the lit facets. The same support ID
# and lighting rules are used as for the candle body.
var candle_wax_cache:Dictionary={}
func _candle_wax(variant:int)->Texture2D:
	if not candle_wax_cache.has(variant):
		var patterns: Array = [
			["..hl.","hlhls","lhhss",".l.s.","...s.","...d."],
			[".lh..","hlhls","lhlls",".l.s.",".s...","....."],
			["..hl.",".lhls","hhlss","l.s..","s.s..","..d.."]
		]
		var palette:Dictionary={"h":Color("d4c398"),"l":Color("b2a57d"),"s":Color("8b805e"),"d":Color("6d644c")}
		var art:=Image.create_empty(5,6,false,Image.FORMAT_RGBA8)
		for y in range(6):
			for x in range(5):
				var glyph:String=patterns[variant][y][x]
				if palette.has(glyph): art.set_pixel(x,y,palette[glyph])
		candle_wax_cache[variant]=ImageTexture.create_from_image(art)
	return candle_wax_cache[variant]

func _candle_variant(fixture: Dictionary, index: int) -> int:
	return (index+fixture.count)%CANDLES.size()

func _candle_wick(fixture: Dictionary, index: int) -> Vector2:
	return _candle_foot(fixture,index)-Vector2(0,CANDLE_WICKS[_candle_variant(fixture,index)])

func _candles(canvas, fixture: Dictionary, flames: bool) -> void:
	var rock: int = fixture.get("rock",-1)
	var support := rock+walls.size() if rock>=0 else -1
	if rock>=0 and not flames:
		for i in fixture.count:
			var foot:=_candle_foot(fixture,i)
			var wax:=_candle_wax(_candle_variant(fixture,i))
			var top:Vector2=(foot-Vector2(4,4)).snapped(Vector2(2,2))
			canvas.draw_prop_sprite(wax,Rect2(top,wax.get_size()*2.),support,
				Vector2.ONE,Rect2(),false,maxf(0.,rocks[rock].y-foot.y-4.))
	for i in fixture.count:
		var foot := _candle_foot(fixture,i)
		var ground_y: float = rocks[rock].y if rock>=0 else foot.y
		if flames:
			_flame(canvas,_candle_wick(fixture,i),6.,support,ground_y)
		else:
			_sprite(canvas,CANDLES[_candle_variant(fixture,i)],foot,support,Vector2.ONE,ground_y-foot.y,
				floor_state.lit_fixtures.has(fixture.id))

# Boulder candles draw as an attachment to the exact sorted host, never as
# separate floor objects. This keeps both color and material contact intact.
func draw_stone_mounts(canvas, rock:int)->void:
	for fixture:Dictionary in plan.fixtures:
		if fixture.kind!="candle" or int(fixture.get("rock",-1))!=rock: continue
		_candles(canvas,fixture,false)
		if floor_state.lit_fixtures.has(fixture.id):
			_candles(canvas,fixture,true)

func visible_props(view: Rect2) -> Array:
	var result := []
	var area := view.grow(150.)
	var props:Array=plan.get("props",[])
	for i in props.size():
		var prop:Dictionary=props[i]
		var foot:Vector2=prop.position
		if not area.has_point(foot): continue
		if prop_active(prop) and prop_slots.has(prop.id):
			var payload:Dictionary={"kind":"solid","prop":prop_visual(prop),"index":prop_slots[prop.id],"sort_position":foot}
			if LightFurniture.has_prop(prop.kind):
				for fixture:Dictionary in plan.fixtures:
					if fixture.id==prop.get("fixture_id",""):
						payload.fixture=fixture
						payload.lit=floor_state.lit_fixtures.has(fixture.id)
						break
			result.append([foot,payload])
		elif floor_state.broken.has(prop.id) and not floor_state.opened.has(prop.id) and not prop.loot.is_empty():
			result.append([foot,{"kind":"dropped_loot"}])
	# Death sites are unobtrusive ground traces, not bodies or loot.
	# Only returned-to sites have a separate, depth-sorted fly stream.
	for site:Dictionary in corpse_sites.values():
		var at:Vector2=site.position
		if not area.has_point(at):continue
		result.append([at,{"kind":"corpse_site"}])
		if site.returned:result.append([at,{"kind":"corpse_flies","seed":site.seed}])
	for fixture: Dictionary in plan.fixtures:
		if fixture.kind=="campfire":
			if not area.has_point(fixture.sill):continue
			var camp_at:Vector2=fixture.sill
			var cook:bool=fixture.get("cooking",false)
			result.append([camp_at,{"kind":"camp","lit":floor_state.lit_fixtures.has(fixture.id),"cooking":cook}])
			if cook:
				result.append([camp_at,{"kind":"camp_cauldron_rear","sort_position":camp_at+Vector2(CampCauldron.REAR_FOOT)*2.}])
				for right in [true,false]:
					var contact:=CampCauldron.RIGHT_FOOT if right else CampCauldron.LEFT_FOOT
					result.append([camp_at,{"kind":"camp_cauldron_front","right":right,"sort_position":camp_at+Vector2(contact)*2.}])
			continue
		if area.has_point(fixture.sill) and fixture.kind!="torch" and not LightFurniture.has_prop(fixture.kind) and int(fixture.get("rock",-1))<0:
			result.append([_fixture_foot(fixture),{"kind":"fixture","fixture":fixture,
				"sort_position":_fixture_ground(fixture),
				"lit":floor_state.lit_fixtures.has(fixture.id)}])
	var fire_at:=_fire_position()
	var cooking:=camp_has_cook()
	# Prefetch as before, and use the actual native cooking bounds so an
	# upper off-screen hearth never discards the visible tripod apex.
	if area.has_point(fire_at) or (cooking and CampCauldron.world_bounds(fire_at).intersects(view)):
		result.append([fire_at,{"kind":"camp","lit":floor_state.fire,"cooking":cooking}])
		if cooking:
			# All three rods have their own projected ground point, paint
			# depth, and material-height receiver. The bowl remains central.
			result.append([fire_at,{"kind":"camp_cauldron_rear","sort_position":fire_at+Vector2(CampCauldron.REAR_FOOT)*2.}])
			for right in [true,false]:
				var contact:=CampCauldron.RIGHT_FOOT if right else CampCauldron.LEFT_FOOT
				result.append([fire_at,{"kind":"camp_cauldron_front","right":right,"sort_position":fire_at+Vector2(contact)*2.}])
	return result

func draw_prop(canvas, foot:Vector2, data:Dictionary)->void:
	match data.kind:
		"solid": canvas.draw_solid_prop(data.prop,data.index)
		"dropped_loot": canvas.draw_loot_drop(foot)
		"corpse_site": canvas.draw_death_site(foot)
		"corpse_flies": canvas.draw_death_flies(foot,{"seed":data.seed,"elapsed":camp_visual_clock})
		"camp": canvas.draw_camp_ground(foot,data.get("lit",false))
		"camp_cauldron_rear": _draw_cauldron_piece(canvas,foot,CampCauldron.rear())
		"camp_cauldron_front": _draw_cauldron_piece(canvas,foot,CampCauldron.near(data.right))
		"fixture":
			_candles(canvas,data.fixture,false)

func _fixture_wick(fixture: Dictionary, foot: Vector2) -> Vector2:
	if fixture.kind=="torch":
		return foot+TORCH_WICK-TORCH_MOUNT_LIFT
	return foot-Vector2(0,31.)

func _draw_cauldron_piece(canvas,foot:Vector2,piece:Dictionary,flame:=false)->void:
	if piece.is_empty():return
	var texture:Texture2D=piece.texture
	var at:Vector2=(foot+Vector2(piece.offset)*2.).snapped(Vector2(2,2))
	var dest:=Rect2(at,texture.get_size()*2.)
	if not flame and canvas.has_method("draw_raised_prop_sprite"):
		var foot_y:=foot.y+float(piece.get("depth",0.))*2.
		canvas.draw_raised_prop_sprite(texture,dest,foot_y)
	else:
		canvas.draw_prop_sprite(texture,dest,-1,Vector2.ONE,Rect2(),flame,float(piece.lift))

func draw_prop_flame(canvas, foot: Vector2, prop: Dictionary) -> void:
	if prop.kind in ["camp","camp_flame"]:
		# Native turbulent volume; its hearth row aligns with the ground
		# decal. The deterministic bank selection has no short repeat.
		var t:float=camp_visual_clock
		var seed_value:=hash(Vector2i(foot))
		var cooking:bool=prop.get("cooking",false)
		if cooking:_draw_cauldron_piece(canvas,foot,CampCauldron.back())
		var top:Vector2=(foot-Vector2(CampFlame.HEARTH)*2.).snapped(Vector2(2,2))
		canvas.draw_prop_sprite(CampFlame.texture(),Rect2(top,Vector2(CampFlame.CELL)*2.),-1,Vector2.ONE,
			Rect2(CampFlame.source_at(t,seed_value)),true)
		if cooking:
			_draw_cauldron_piece(canvas,foot,CampCauldron.body(t))
			_draw_cauldron_piece(canvas,foot,CampCauldron.front_flame(t,seed_value),true)
		for spark in CampFlame.sparks(t,seed_value,foot):
			canvas.draw_torch_spark(spark,-1,maxf(0.,foot.y-spark.position.y))
		return
	var fixture: Dictionary = prop.fixture
	if fixture.kind=="candle":
		_candles(canvas,fixture,true)
		return
	if fixture.kind in DungeonProps.LIGHT_KINDS:
		for wick:Vector3 in LightFurniture.wicks(fixture):
			var at:=Vector2(wick.x,wick.y-wick.z).snapped(Vector2(2,2))
			if fixture.kind=="fire_basket":
				# Several irregularly flickering tongues, not a single candle.
				_flame(canvas,at+Vector2(-7.,2.),19.,-1,wick.y)
				_flame(canvas,at+Vector2(7.,0.),24.,-1,wick.y)
				_flame(canvas,at,33.,-1,wick.y)
			else:_flame(canvas,at,7.,-1,wick.y)
		return
	var wick := _fixture_wick(fixture,foot)
	_flame(canvas,wick,20.,-1,foot.y)

func _flame(canvas, p: Vector2, height: float, support: int, ground_y: float) -> void:
	var sway := sin(clock * 10. + p.x) * height * .14
	var tip := p + Vector2(sway, -height * (1. + sin(clock * 13. + p.x) * .15))
	var points := PackedVector2Array([p+Vector2(-height*.27,0),tip,p+Vector2(height*.27,0)])
	canvas.draw_prop_flame(points,p,tip,support,ground_y)

func configure_paving(paving) -> void:
	paving.generated_bounds = dungeon_bounds
	paving.generated_seed = 0x426f7373 if plan.has("custom_floor") else hash(Vector2i(floor_seed(), depth))
	paving.environment_theme=int(plan.get("environment",-1))
	paving.floor_regions=plan.get("floor_regions",[])
	paving.roof_fissures=roof_fissures

func dungeon_environment_theme() -> int:
	return int(plan.get("environment",-1))

func draw_floor_path(canvas) -> void:
	if settings.show_exit_path and exit_path_dirty: _sync_exit_path()
	if settings.show_exit_path and exit_path.size() > 1:
		canvas.draw_polyline(exit_path,Color("f62b22"),4.)
		RenderingServer.canvas_item_add_polyline(canvas.surface_canvas,exit_path,PackedColorArray([Color(0,0,.355)]),4.)

func interaction_prompt() -> Dictionary:
	return expedition.interaction_prompt()

func floor_title() -> String:
	return Layout.floor_label(depth) if depth>=Layout.BOSS_FLOOR else "Floor %d / %d" % [depth + 1, Layout.FLOOR_COUNT]

func is_calm() -> bool:
	for foe in enemies:
		if foe.hp > 0. and foe.creature!="crow":
			return false
	return true

func snapshot() -> void:
	floor_state.throwables=throwables.snapshot()
	if rockets.shots.is_empty():floor_state.erase("rockets")
	else:floor_state.rockets=rockets.snapshot()
	var fragrant:=incense.snapshot() if incense!=null else {}
	if fragrant.is_empty():floor_state.erase("incense")
	else:floor_state["incense"]=fragrant
	if follower_party!=null:follower_party.snapshot()
	floor_state.position = player
	for id: String in actor_by_id:
		var foe: Devil = actor_by_id[id]
		var status := {}
		for key: String in ENEMY_STATE:
			status[key] = foe.get(key)
		for key:String in FLIGHT_STATE:status[key]=foe.get(key)
		if EnemyKind.natural_animal(foe.creature):
			for key:String in ANIMAL_STATE:status[key]=foe.get(key)
		if foe.creature=="dog_chieftain":
			for key:String in CHIEFTAIN_STATE:status[key]=foe.get(key)
		if EnemyKind.canid(foe.creature):
			for key:String in CANID_STATE:status[key]=foe.get(key)
		if foe.creature=="giant_toad":
			status.tongue_aim=foe.tongue_aim
			status.tongue_end=foe.tongue_end
			status.tongue_height=foe.tongue_height
		if foe.creature=="bee_swarm":
			status.bee_lifetime=foe.bee_lifetime
			status.bee_stings=foe.bee_stings
		if foe.creature=="bear":
			status.bear_followup=foe.bear_followup
			status.bear_rear_interrupted=foe.bear_rear_interrupted
		if foe.creature=="bandit":status.bandit_data=foe.bandit_data.duplicate(true)
		if foe.creature=="skeleton":status.skeleton_max_hp=foe.max_hp
		if EnemyKind.health_retuned(foe.creature):status.balance_max_hp=foe.max_hp
		if Skeletons.modular(foe):status.skeleton_data=foe.skeleton_data.duplicate(true)
		status.burn_remaining=foe.burn_remaining
		status.burn_tick=foe.burn_tick
		status.poison_remaining=foe.poison_remaining
		status.poison_tick=foe.poison_tick
		if foe.ally_target!=null:
			status["ally_target_id"]=str(foe.ally_target.record.get("id",""))
			status["ally_mark"]=foe.ally_mark
		floor_state.enemies[id] = status
		if foe.hp<=0. and foe.flight_state!="escaped":
			# Also capture a scripted death not routed through combat.
			var axis:=_drake_fall_axis(foe) if foe.creature=="drake" else Vector2(foe.facing,0.)
			_remember_corpse(_death_source(id,foe),foe.pos,axis)
	floor_state.marks = painting.snapshot_remains(true)
	expedition.run.hp = hp
	expedition.run.burn_remaining=burn_remaining
	expedition.run.burn_tick=burn_tick
	expedition.run.poison_remaining=poison_remaining
	expedition.run.poison_tick=poison_tick
	expedition.run.diseased=diseased
	expedition.run.stamina = stamina
	expedition.run.barrier = barrier
	expedition.run.shield_lock = shield_lock
	expedition.run.repair_wait = repair_wait
