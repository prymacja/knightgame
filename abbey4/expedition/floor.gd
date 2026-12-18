extends "res://abbey.gd"

const Layout = preload("res://expedition/layout.gd")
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
var torch_level := 0.
var marker_font := ThemeDB.fallback_font

func configure(host, floor_index: int, layout: Dictionary, state: Dictionary, arrival: String) -> void:
	expedition = host
	flow = host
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
	fires = [_fire_position()] if floor_state.fire else []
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
	_lantern()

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
		var sensing := 230. if torch_level > .5 else 172.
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
	painting.burst(rubble.position, direction, true)

func light_camp() -> void:
	floor_state.fire = true
	fires = [_fire_position()]
	light.set_shader_parameter("fire", fires[0])

func _lantern() -> void:
	super._lantern()
	var target := 1. if expedition.run.burn > 0. else 0.
	torch_level = move_toward(torch_level, target, .065)
	light.set_shader_parameter("torch_level", torch_level)

func configure_paving(paving) -> void:
	paving.generated_bounds = dungeon_bounds
	paving.generated_seed = hash(Vector2i(expedition.run.seed, depth))

func draw_floor_features(canvas: Node2D, view: Rect2) -> void:
	var markers: Array = [
		[plan.entry, "Upstairs" if depth > 0 else "Surface", Color("9b805b")],
		[plan.exit, "Downstairs" if depth + 1 < Layout.FLOOR_COUNT else "End of descent", Color("ab8a63")],
		[plan.camp, "Camp", Color("777a59")],
	]
	for cache: Dictionary in plan.containers:
		if not floor_state.opened.has(cache.id):
			markers.append([cache.position, cache.purpose, Color("81745a")])
	for rubble: Dictionary in plan.breakables:
		if not floor_state.broken.has(rubble.id):
			markers.append([rubble.position + Vector2(0, 23), "Loose rubble", Color("686757")])
	for marker: Array in markers:
		var p: Vector2 = marker[0]
		if not view.has_point(p):
			continue
		var box := Rect2(p - Vector2(17, 7), Vector2(34, 14))
		canvas.draw_rect(box, Color("302a24"))
		canvas.draw_rect(box, marker[2], false, 2.)
		for i in range(-10, 15, 7):
			canvas.draw_line(p + Vector2(i, -5), p + Vector2(i, 5), marker[2], 2.)
		if player.distance_to(p) < 108. and _clear_path(player, p):
			var label: String = marker[1]
			var width := marker_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			canvas.draw_string(marker_font, p - Vector2(width * .5, 14.), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, marker[2].lightened(.35))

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
