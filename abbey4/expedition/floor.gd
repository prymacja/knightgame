extends "res://abbey.gd"

const Layout = preload("res://expedition/layout.gd")
const FIXTURE_RADII := {"candle": 82., "torch": 142., "brazier": 200., "campfire": 252.}
const FIXTURE_HEIGHTS := {"candle": 24., "torch": 36., "brazier": 30., "campfire": 24.}
const NO_ROCK := Vector3(-9000., -9000., 0.)
const ENEMY_STATE := ["pos", "hp", "mode", "timer", "velocity", "cooldown", "facing",
	"strike", "mark", "landing_phase", "landing_time", "stagger_time", "hit_stun"]

var plan: Dictionary
var floor_state: Dictionary
var expedition
var depth: int
var actor_by_id: Dictionary = {}
var alerted_until: Dictionary = {}
var rubble_swing := -1
const TORCH_LIT = preload("res://art/torch_lit.png")
const WALL_TORCH = preload("res://art/wall_torch.png")
const BRAZIER = preload("res://art/brazier_unlit.png")
const CHEST_ART = preload("res://art/loot_chest.png")
const CANDLES := [preload("res://art/candle_0.png"), preload("res://art/candle_1.png"), preload("res://art/candle_2.png")]
var wall_exposure := PackedFloat32Array()
var exit_path := PackedVector2Array()

func configure(host, floor_index: int, layout: Dictionary, state: Dictionary, arrival: String) -> void:
	expedition = host
	flow = host
	external_display = true
	inventory = host.inventory
	depth = floor_index
	plan = layout
	floor_state = state
	has_regent = false
	dungeon_bounds = Layout.BOUNDS
	voids = []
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
	match arrival:
		"exit": player = plan.exit
		"camp": player = plan.camp
		"resume": player = floor_state.get("position", plan.entry)
		_: player = plan.entry
	hp = host.run.hp
	stamina = host.run.stamina
	barrier = host.run.barrier
	barrier_shown = barrier
	shield_lock = host.run.shield_lock
	repair_wait = host.run.repair_wait
	exploration = true
	phase = Phase.FIGHT

func _ready() -> void:
	super._ready()
	painting.paving.remains.assign(floor_state.get("marks", []))
	painting.paving.queue_redraw()
	light.set_shader_parameter("local_wall_cover", true)
	wall_exposure.resize(walls.size())
	for i in walls.size():
		wall_exposure[i] = _exposure(walls[i])
	light.set_shader_parameter("face_exposure", wall_exposure)
	_sync_exit_path()
	_sync_fixtures()

func _exposure(wall: Rect2) -> float:
	return smoothstep(-16.,12.,player.y-wall.end.y)

func _update_cover(dt: float) -> void:
	super._update_cover(dt)
	for i in wall_exposure.size():
		wall_exposure[i] = lerpf(wall_exposure[i], _exposure(walls[i]), 1.-exp(-dt*7.))
	light.set_shader_parameter("face_exposure", wall_exposure)

func _sync_exit_path() -> void:
	var route: AStarGrid2D = grids[13]
	exit_path = route.get_point_path(_cell(plan.entry, route), _cell(plan.exit, route))
	if not exit_path.is_empty():
		exit_path.insert(0,plan.entry)
		exit_path.append(plan.exit)

func _lantern() -> void:
	super._lantern()
	var level := 1.0 if inventory.has_torch_equipped() else 0.0
	light.set_shader_parameter("carried_torch", level)

func _fire_position() -> Vector2:
	return plan.camp - Vector2(0, 25)

func _register_obstacles() -> void:
	obstacles.clear()
	for rock: Vector3 in rocks:
		if rock.z > 0.:
			obstacles.append(rock)

func _spawn() -> void:
	for source: Dictionary in plan.enemies:
		var record: Dictionary = floor_state.enemies.get(source.id, {})
		if record.get("hp", 1.) <= 0.:
			continue
		var foe := Devil.new()
		foe.pos = source.position
		foe.cantor = source.sprite == "cantor"
		foe.dragon = source.sprite == "dragon"
		foe.elite = foe.dragon
		foe.radius = 18. if foe.dragon else 13.
		foe.max_hp = 7. if foe.dragon else 3.
		foe.hp = foe.max_hp
		foe.cooldown = .9 if foe.cantor or foe.dragon else 0.
		for key: String in ENEMY_STATE:
			if record.has(key):
				foe.set(key, record[key])
		actor_by_id[source.id] = foe
		enemies.append(foe)

func god_mode() -> bool:
	return false

func _move_vector() -> Vector2:
	var move := super._move_vector()
	if Input.is_physical_key_pressed(KEY_SHIFT):
		move *= .52
	return move

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode in [KEY_T, KEY_R, KEY_F3, KEY_Q]:
		return
	super._unhandled_input(event)

func _devil(foe: Devil, dt: float) -> void:
	if foe.mode in ["idle", "walk"] and foe.hp > 0.:
		var sensing := 230.
		if Input.is_physical_key_pressed(KEY_SHIFT):
			sensing *= .63
		if player.distance_to(foe.pos) < sensing and _clear_path(foe.pos, player):
			alerted_until[foe] = clock + 3.2
		if clock >= alerted_until.get(foe, 0.) and foe.velocity.length_squared() < 4.:
			foe.mode = "idle"
			return
	super._devil(foe, dt)

func _sweep() -> void:
	super._sweep()
	if swing_id == rubble_swing:
		return
	for rubble: Dictionary in plan.breakables:
		if floor_state.broken.has(rubble.id):
			continue
		var offset: Vector2 = rubble.position - player
		var reach := Cut.STAB_REACH if cut == Cut.THRUST else Cut.REACH
		if offset.length() > reach + 9. or offset.length() < 1.:
			continue
		if cut == Cut.THRUST:
			if absf(offset.cross(direction)) > 13. or offset.dot(direction) <= 0.:
				continue
		elif offset.normalized().dot(direction) < cos(Cut.HALF_ANGLE):
			continue
		if not _clear_path(player, rubble.position - offset.normalized() * (rocks[rubble.index].z + 1.)):
			continue
		rubble_swing = swing_id
		break_rubble(rubble)
		break

func break_rubble(rubble: Dictionary) -> void:
	floor_state.broken[rubble.id] = true
	rocks[rubble.index] = NO_ROCK
	_register_obstacles()
	light.set_shader_parameter("rocks", PackedVector3Array(rocks))
	_build_routes()
	_sync_exit_path()
	painting.burst(rubble.position, direction, true)

func light_camp() -> void:
	floor_state.fire = true
	_sync_fixtures()

func light_fixture(fixture: Dictionary) -> void:
	floor_state.lit_fixtures[fixture.id] = true
	_sync_fixtures()

func _sync_fixtures() -> void:
	var lamps := PackedVector4Array()
	for fixture: Dictionary in plan.fixtures:
		if floor_state.lit_fixtures.has(fixture.id):
			var foot := _fixture_foot(fixture)
			lamps.append(Vector4(foot.x, foot.y, FIXTURE_RADII[fixture.kind], FIXTURE_HEIGHTS[fixture.kind]))
	if floor_state.fire:
		var p := _fire_position()
		lamps.append(Vector4(p.x, p.y, FIXTURE_RADII.campfire, FIXTURE_HEIGHTS.campfire))
	light.set_shader_parameter("fixture_count", lamps.size())
	lamps.resize(8)
	light.set_shader_parameter("fixtures", lamps)

func _fixture_foot(fixture: Dictionary) -> Vector2:
	return fixture.sill + Vector2(0, 12)

func draw_wall_details(canvas: Node2D, wall: int) -> void:
	for gate: Dictionary in plan.gates:
		if gate.wall == wall:
			var foot: Vector2 = gate.sill
			var arch := PackedVector2Array([Vector2(-28, 0), Vector2(-28, -34), Vector2(-20, -44),
				Vector2(-10, -50), Vector2(10, -50), Vector2(20, -44), Vector2(28, -34), Vector2(28, 0)])
			for index in arch.size():
				arch[index] += foot
			canvas.draw_colored_polygon(arch, Color("141412"))
			canvas.draw_polyline(arch, Color("756148"), 4.)
			for x in [-16, -8, 0, 8, 16]:
				canvas.draw_line(foot + Vector2(x, -41), foot + Vector2(x, -2), Color("464039"), 2.)
			canvas.draw_line(foot + Vector2(-25, -13), foot + Vector2(25, -13), Color("62523d"), 4.)
			canvas.draw_rect(Rect2(foot + Vector2(-5, -25), Vector2(10, 7)), Color("9b784d"))
	for fixture: Dictionary in plan.fixtures:
		if fixture.wall != wall:
			continue
		var at: Vector2 = fixture.sill
		match fixture.kind:
			"torch": _sprite(canvas,WALL_TORCH,at+Vector2(0.,13.),2.,Color(1.48,1.37,1.24))
			"brazier": _sprite(canvas,BRAZIER,at+Vector2(0.,14.),2.)
			_: _sprite(canvas,CANDLES[0],at+Vector2(0.,9.),2.)

func _sprite(canvas: Node2D, texture: Texture2D, foot: Vector2, scale_by: float, tint := Color.WHITE) -> void:
	var size := texture.get_size()*scale_by
	canvas.draw_texture_rect(texture,Rect2((foot-Vector2(size.x*.5,size.y)).snapped(Vector2(2,2)),size),false,tint)

func _candles(canvas: Node2D, fixture: Dictionary, flames: bool) -> void:
	var base: Vector2 = fixture.sill - Vector2(0,fixture.lift)
	for i in fixture.count:
		var variant: int = (i+fixture.count)%CANDLES.size()
		var foot := base+Vector2((i-(fixture.count-1)*.5)*12., i%2*4.)
		if flames:
			_flame(canvas,foot-Vector2(0,[24.,20.,14.][variant]),8.)
		else:
			_sprite(canvas,CANDLES[variant],foot,2.)

func draw_fixture_flames(canvas: Node2D, view: Rect2) -> void:
	for fixture: Dictionary in plan.fixtures:
		if not view.has_point(fixture.sill) or not floor_state.lit_fixtures.has(fixture.id):
			continue
		if fixture.wall < 0:
			_candles(canvas,fixture,true)
			continue
		if fixture.kind == "torch":
			var foot: Vector2 = fixture.sill+Vector2(0.,13.)
			var top := (foot-Vector2(19.,60.)).snapped(Vector2(2,2))
			canvas.draw_texture_rect_region(TORCH_LIT,Rect2(top,Vector2(38,24)),Rect2(0,0,19,12))
		var height := 9. if fixture.kind == "candle" else (14. if fixture.kind == "torch" else 20.)
		var p := _fixture_foot(fixture) - Vector2(0, FIXTURE_HEIGHTS[fixture.kind] - 1.)
		_flame(canvas,p,height)
	if floor_state.fire and view.has_point(_fire_position()):
		_flame(canvas,_fire_position()-Vector2(0,14),26.)

func _flame(canvas: Node2D, p: Vector2, height: float) -> void:
	var sway := sin(clock * 10. + p.x) * height * .14
	var tip := p + Vector2(sway, -height * (1. + sin(clock * 13. + p.x) * .15))
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-height * .27, 0), tip,
		p + Vector2(height * .27, 0)]), Color("f2994e"))
	canvas.draw_line(p, p.lerp(tip, .54), Color("ffcd82"), 2.)

func configure_paving(paving) -> void:
	paving.generated_bounds = dungeon_bounds
	paving.generated_seed = hash(Vector2i(expedition.run.seed, depth))

func draw_floor_features(canvas: Node2D, view: Rect2) -> void:
	if settings.show_exit_path and exit_path.size() > 1:
		canvas.draw_polyline(exit_path,Color("f62b22"),4.)
		RenderingServer.canvas_item_add_polyline(canvas.surface_canvas,exit_path,PackedColorArray([Color(0,0,.355)]),4.)
	for cache: Dictionary in plan.containers:
		if not floor_state.opened.has(cache.id) and view.has_point(cache.position):
			_sprite(canvas,CHEST_ART,cache.position+Vector2(0,9),2.)
	for fixture: Dictionary in plan.fixtures:
		if fixture.wall < 0 and fixture.lift == 0. and view.has_point(fixture.sill):
			_candles(canvas,fixture,false)
	if view.has_point(_fire_position()):
		var camp := _fire_position()
		canvas.draw_line(camp+Vector2(-15,-6),camp+Vector2(14,-20),Color("655044"),5.)
		canvas.draw_line(camp+Vector2(-12,-20),camp+Vector2(16,-6),Color("715847"),5.)

func draw_boulder_candles(canvas: Node2D, view: Rect2) -> void:
	for fixture: Dictionary in plan.fixtures:
		if fixture.wall < 0 and fixture.lift > 0. and view.has_point(fixture.sill):
			_candles(canvas,fixture,false)

func floor_title() -> String:
	return "Floor %d / %d" % [depth + 1, Layout.FLOOR_COUNT]

func is_calm() -> bool:
	for foe in enemies:
		if foe.hp > 0.:
			return false
	return true

func snapshot() -> void:
	floor_state.position = player
	for id: String in actor_by_id:
		var foe: Devil = actor_by_id[id]
		var status := {}
		for key: String in ENEMY_STATE:
			status[key] = foe.get(key)
		floor_state.enemies[id] = status
	floor_state.marks = painting.paving.remains.duplicate()
	expedition.run.hp = hp
	expedition.run.stamina = stamina
	expedition.run.barrier = barrier
	expedition.run.shield_lock = shield_lock
	expedition.run.repair_wait = repair_wait
