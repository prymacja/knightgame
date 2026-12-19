extends "res://abbey.gd"

const Layout = preload("res://expedition/layout.gd")
const FIXTURE_RADII := {"candle": 82., "torch": 142., "brazier": 200., "campfire": 252.}
const CANDLE_WICKS := [16.,14.,10.]
const TORCH_MOUNT_LIFT := Vector2(0,24.)
const TORCH_WICK := Vector2(0,-29.)
const TORCH_FLAME_FRAME := Vector2(11,16)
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
const TORCH_FLAME = preload("res://art/wall_torch_flame.png")
const WALL_TORCH = preload("res://art/wall_torch.png")
const BRAZIER = preload("res://art/brazier_unlit.png")
const CHEST_ART = preload("res://art/loot_chest.png")
const CANDLES := [preload("res://art/candle_0.png"), preload("res://art/candle_1.png"), preload("res://art/candle_2.png")]
const WALL_FADE_SECONDS := .5
# One row per footprint, one sample per native horizontal texel.
var fade_map: Image
var fade_texture: ImageTexture
var face_sections: Array[FaceSection] = []

class FaceSection:
	var wall: int
	var left: float
	var right: float
	var phase := 0.
	var lit := false

var wall_phase := PackedFloat32Array()
var wall_join := PackedInt32Array()
var wall_tops := PackedFloat32Array()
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
	wall_phase.resize(walls.size())
	wall_tops.resize(walls.size())
	wall_join.resize(walls.size())
	for i in walls.size():
		var wall: Rect2 = walls[i]
		wall_phase[i] = _exposure(wall)
		wall_join[i] = _adjoining_face(wall)
		wall_tops[i] = wall.position.y
		if wall_join[i]>=0:
			wall_tops[i] = walls[wall_join[i]].end.y-wall_face_height()
	_build_face_sections()
	for shader: ShaderMaterial in [painting.material,painting.surfaces.material]:
		shader.set_shader_parameter("wall_join",wall_join)
		shader.set_shader_parameter("walls",light.get_shader_parameter("walls"))
		shader.set_shader_parameter("fade_map",fade_texture)
	light.set_shader_parameter("fade_map",fade_texture)
	light.set_shader_parameter("wall_tops",wall_tops)
	_update_cover(0.)
	_sync_exit_path()
	_sync_fixtures()

func wall_face_height() -> float:
	return 112.

func _adjoining_face(wall: Rect2) -> int:
	if wall.size.y<=wall.size.x:
		return -1
	# Carry the rim to the crown of the adjoining face. A free end
	# stops at its footprint so its projection cannot cover a doorway.
	for across: Rect2 in walls:
		if across.size.x<=across.size.y or across.position.y>wall.position.y or across.end.y<wall.position.y:
			continue
		if across.end.x>=wall.position.x and across.position.x<=wall.end.x:
			return walls.find(across)
	return -1

func _build_face_sections() -> void:
	fade_map = Image.create_empty(ceili(dungeon_bounds.end.x*.5),walls.size(),false,Image.FORMAT_R8)
	fade_texture = ImageTexture.create_from_image(fade_map)
	for i in walls.size():
		var wall: Rect2 = walls[i]
		if wall.size.x<wall.size.y:
			continue
		var left := wall.position.x
		while left<wall.end.x:
			# A short run between corners or openings is one face. Splitting
			# it at a texture boundary leaves a floating patch at the far end.
			var right := wall.end.x if wall.size.x<=2.*wall_face_height() else minf(left+64.,wall.end.x)
			# Keep a gate, torch or joined column inside one section.
			for feature: Dictionary in plan.gates+plan.fixtures:
				if feature.wall!=i:
					continue
				var half_width := 36. if feature.kind in ["entry","exit"] else 18.
				if absf(feature.sill.x-right)<half_width:
					right = minf(wall.end.x,feature.sill.x+half_width)
			for j in walls.size():
				if wall_join[j]==i and right>walls[j].position.x and right<walls[j].end.x:
					right = minf(wall.end.x,walls[j].end.x)
			var section := FaceSection.new()
			section.wall = i
			section.left = left
			section.right = right
			face_sections.append(section)
			left = right

func _touches_face(section: FaceSection, reach: float) -> bool:
	var wall: Rect2 = walls[section.wall]
	# The projected masonry obstructs the view only from the north.
	if player.y>=wall.end.y or settings.brightness<=0.:
		return false
	# At the threshold the light can still touch the end of the jamb.
	if player.y>=wall.position.y:
		var side := wall.position.x-.5 if player.x<wall.position.x else wall.end.x+.5
		var point := Vector2(side,player.y)
		# Once the jamb is visible, follow its continuous face only as
		# far as the lamp reaches. A doorway starts a separate footprint.
		var gap := absf(player.x-clampf(player.x,section.left,section.right))
		return gap<=reach and _clear_path(player,point)
	# A wall can cover lit paving well before the lamp reaches its base.
	# Probe the projected area on the player's side, including the end
	# of a section where a corner can hide the ray to the base.
	var base := wall.position.y-.5
	var top := wall.position.y-wall_face_height()
	var nearest_y := clampf(player.y,top,base)
	var nearest_x := clampf(player.x,section.left+.5,section.right-.5)
	var reach_squared := reach*reach
	var nearest := Vector2(nearest_x,nearest_y)
	if player.distance_squared_to(nearest)>reach_squared:
		return false
	if _clear_path(player,nearest):
		return true
	for x: float in [section.left+.5,(section.left+section.right)*.5,section.right-.5,nearest_x]:
		for y: float in [base,nearest_y,top]:
			var target := Vector2(x,y)
			if player.distance_squared_to(target)<=reach_squared and _clear_path(player,target):
				return true
	return false

func _update_face_fades(step: float) -> void:
	var changed := false
	var reach := 267. if inventory.has_torch_equipped() else 94.
	for section in face_sections:
		# Use the stable lamp envelope so a flicker cannot toggle a sconce.
		section.lit = _touches_face(section,reach+(8. if section.lit else 0.))
		var next := move_toward(section.phase,float(section.lit),step)
		if next==section.phase:
			continue
		section.phase = next
		var row := Rect2i(int(section.left*.5),section.wall,int((section.right-section.left)*.5),1)
		fade_map.fill_rect(row,Color(smoothstep(0.,1.,next),0,0))
		changed = true
	if changed:
		fade_texture.update(fade_map)

func _exposure(wall: Rect2) -> float:
	return smoothstep(0.,11.,player.y-wall.end.y)

func _update_cover(dt: float) -> void:
	super._update_cover(dt)
	var step := dt/WALL_FADE_SECONDS
	_update_face_fades(step)
	for i in wall_exposure.size():
		var wall: Rect2 = walls[i]
		wall_phase[i] = move_toward(wall_phase[i],_exposure(wall),step)
		wall_exposure[i] = smoothstep(0.,1.,wall_phase[i])
	light.set_shader_parameter("face_exposure",wall_exposure)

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
	var grounds := PackedVector3Array()
	for fixture: Dictionary in plan.fixtures:
		if not floor_state.lit_fixtures.has(fixture.id):
			continue
		var flame := _fixture_emitter(fixture)
		var ground := _fixture_ground(fixture)
		var rock: int = fixture.get("rock",-1)
		lamps.append(Vector4(flame.x,flame.y,FIXTURE_RADII[fixture.kind],ground.y-flame.y))
		grounds.append(Vector3(ground.x,ground.y,rock+walls.size() if rock>=0 else -1))
	if floor_state.fire:
		var ground := _fire_position()
		var flame := _camp_wick()-Vector2(0,5.)
		lamps.append(Vector4(flame.x,flame.y,FIXTURE_RADII.campfire,ground.y-flame.y))
		grounds.append(Vector3(ground.x,ground.y,-1))
	light.set_shader_parameter("fixture_count",lamps.size())
	lamps.resize(8)
	grounds.resize(8)
	light.set_shader_parameter("fixtures",lamps)
	light.set_shader_parameter("fixture_grounds",grounds)

func _fixture_foot(fixture: Dictionary) -> Vector2:
	return fixture.sill + Vector2(0,12)

func _fixture_ground(fixture: Dictionary) -> Vector2:
	if fixture.wall >= 0:
		return _fixture_foot(fixture)
	var middle := floori(float(fixture.count)*.5)
	var foot := _candle_foot(fixture,middle)
	var rock: int = fixture.get("rock",-1)
	if rock >= 0:
		var support: Vector3 = rocks[rock]
		return Vector2(foot.x,support.y)
	return foot

func _fixture_emitter(fixture: Dictionary) -> Vector2:
	# The bright core is shared by the rendered flame and the light's
	# screen position. A cluster uses one of its actual candle wicks.
	if fixture.wall < 0:
		var middle := floori(float(fixture.count)*.5)
		return _candle_wick(fixture,middle)-Vector2(0,4)
	return _wall_fixture_wick(fixture,_fixture_foot(fixture))-Vector2(0,5)

func _camp_wick() -> Vector2:
	return _fire_position()-Vector2(0,14)

func draw_wall_details(canvas: Node2D, wall: int) -> void:
	for gate: Dictionary in plan.gates:
		if gate.wall == wall:
			var foot: Vector2 = gate.sill
			var scale := Vector2(1.12,wall_face_height()/56.)
			var arch := PackedVector2Array([Vector2(-28, 0), Vector2(-28, -34), Vector2(-20, -44),
				Vector2(-10, -50), Vector2(10, -50), Vector2(20, -44), Vector2(28, -34), Vector2(28, 0)])
			for index in arch.size():
				arch[index] = foot+arch[index]*scale
			canvas.draw_colored_polygon(arch, Color("141412"))
			canvas.gate_surface(arch,foot.y,wall)
			canvas.draw_polyline(arch, Color("756148"), 6.)
			for x in [-16, -8, 0, 8, 16]:
				canvas.draw_line(foot+Vector2(x,-41)*scale, foot+Vector2(x,-2)*scale, Color("464039"), 3.)
			canvas.draw_line(foot+Vector2(-25,-13)*scale, foot+Vector2(25,-13)*scale, Color("62523d"), 6.)
			canvas.draw_rect(Rect2(foot+Vector2(-5,-25)*scale,Vector2(10,7)*scale), Color("9b784d"))

func draw_wall_mounts(canvas, wall: int) -> void:
	for fixture: Dictionary in plan.fixtures:
		if fixture.wall!=wall or fixture.kind not in ["candle","torch"]:
			continue
		var foot := _fixture_foot(fixture)
		var lit: bool = floor_state.lit_fixtures.has(fixture.id)
		if fixture.kind=="torch":
			_sprite(canvas,WALL_TORCH,foot+Vector2(0,1)-TORCH_MOUNT_LIFT,
				wall,Vector2.ONE,TORCH_MOUNT_LIFT.y,false,true)
			if lit:
				var wick := _wall_fixture_wick(fixture,foot)
				var frame := floori(clock*12.)%3
				var top := wick.snapped(Vector2(2,2))-Vector2(10.,30.)
				canvas.draw_prop_sprite(TORCH_FLAME,Rect2(top,TORCH_FLAME_FRAME*2.),wall,
					Vector2.ONE,Rect2(Vector2(frame*TORCH_FLAME_FRAME.x,0),TORCH_FLAME_FRAME),true,foot.y-wick.y,false,true)
			continue
		_sprite(canvas,CANDLES[0],foot-Vector2(0,3),wall,Vector2.ONE,3.,lit)
		if lit:
			_flame(canvas,_wall_fixture_wick(fixture,foot),6.,wall,foot.y)

func _sprite(canvas, texture: Texture2D, foot: Vector2, support := -1,
		brightness := Vector2.ONE, lift := 0., lit_candle := false, mounted := false) -> void:
	var size := texture.get_size()*2.
	var top := (foot-Vector2(size.x*.5,size.y)).snapped(Vector2(2,2))
	canvas.draw_prop_sprite(texture,Rect2(top,size),support,brightness,Rect2(),false,lift,lit_candle,mounted)

func _candle_foot(fixture: Dictionary, index: int) -> Vector2:
	var base: Vector2 = fixture.sill - Vector2(0,fixture.lift)
	var shift := Vector2((index-(fixture.count-1)*.5)*9.,index%2*2.)
	return (base+shift).snapped(Vector2(2,2))

func _candle_variant(fixture: Dictionary, index: int) -> int:
	return (index+fixture.count)%CANDLES.size()

func _candle_wick(fixture: Dictionary, index: int) -> Vector2:
	return _candle_foot(fixture,index)-Vector2(0,CANDLE_WICKS[_candle_variant(fixture,index)])

func _candles(canvas, fixture: Dictionary, flames: bool) -> void:
	var rock: int = fixture.get("rock",-1)
	var support := rock+walls.size() if rock>=0 else -1
	for i in fixture.count:
		var foot := _candle_foot(fixture,i)
		var ground_y: float = rocks[rock].y if rock>=0 else foot.y
		if flames:
			_flame(canvas,_candle_wick(fixture,i),6.,support,ground_y)
		else:
			_sprite(canvas,CANDLES[_candle_variant(fixture,i)],foot,support,Vector2.ONE,ground_y-foot.y,
				floor_state.lit_fixtures.has(fixture.id))

func _bowl_variant(fixture: Dictionary) -> bool:
	# Placement fixes the style across visits and existing saves.
	var key := Vector2i(fixture.sill)
	return posmod(hash(key),5) == 0

func visible_props(view: Rect2) -> Array:
	var result := []
	var area := view.grow(64.)
	for cache: Dictionary in plan.containers:
		if not floor_state.opened.has(cache.id) and area.has_point(cache.position):
			result.append([cache.position+Vector2(0,9),{"kind":"chest"}])
	for fixture: Dictionary in plan.fixtures:
		if area.has_point(fixture.sill) and not (fixture.wall>=0 and fixture.kind in ["candle","torch"]):
			result.append([_fixture_foot(fixture),{"kind":"fixture","fixture":fixture,
				"sort_position":_fixture_ground(fixture),
				"lit":floor_state.lit_fixtures.has(fixture.id)}])
	if area.has_point(_fire_position()):
		result.append([_fire_position(),{"kind":"camp","lit":floor_state.fire}])
	return result

func draw_prop(canvas, foot: Vector2, prop: Dictionary) -> void:
	match prop.kind:
		"chest":
			_sprite(canvas,CHEST_ART,foot)
		"camp":
			canvas.draw_camp_logs(foot)
		"fixture":
			var fixture: Dictionary = prop.fixture
			if fixture.wall < 0:
				_candles(canvas,fixture,false)
				return
			if _bowl_variant(fixture):
				_sprite(canvas,BRAZIER,foot+Vector2(0,2),fixture.wall)
			else:
				canvas.draw_brazier_body(foot,prop.lit,true,fixture.wall)

func _wall_fixture_wick(fixture: Dictionary, foot: Vector2) -> Vector2:
	match fixture.kind:
		"torch": return foot+TORCH_WICK-TORCH_MOUNT_LIFT
		"brazier": return foot-Vector2(0,19. if _bowl_variant(fixture) else 28.)
		_: return foot-Vector2(0,3.+CANDLE_WICKS[0])

func draw_prop_flame(canvas, foot: Vector2, prop: Dictionary) -> void:
	if prop.kind == "camp":
		_flame(canvas,_camp_wick(),26.,-1,foot.y)
		return
	var fixture: Dictionary = prop.fixture
	if fixture.wall < 0:
		_candles(canvas,fixture,true)
		return
	var wick := _wall_fixture_wick(fixture,foot)
	_flame(canvas,wick,20.,fixture.wall,foot.y)

func _flame(canvas, p: Vector2, height: float, support: int, ground_y: float) -> void:
	var sway := sin(clock * 10. + p.x) * height * .14
	var tip := p + Vector2(sway, -height * (1. + sin(clock * 13. + p.x) * .15))
	var points := PackedVector2Array([p+Vector2(-height*.27,0),tip,p+Vector2(height*.27,0)])
	canvas.draw_prop_flame(points,p,tip,support,ground_y)

func configure_paving(paving) -> void:
	paving.generated_bounds = dungeon_bounds
	paving.generated_seed = hash(Vector2i(expedition.run.seed, depth))

func draw_floor_path(canvas) -> void:
	if settings.show_exit_path and exit_path.size() > 1:
		canvas.draw_polyline(exit_path,Color("f62b22"),4.)
		RenderingServer.canvas_item_add_polyline(canvas.surface_canvas,exit_path,PackedColorArray([Color(0,0,.355)]),4.)

func interaction_prompt() -> Dictionary:
	return expedition.interaction_prompt()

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
