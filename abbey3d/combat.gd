extends Node2D

const Painting = preload("res://painting.gd")
const Overlay = preload("res://overlay.gd")
const LANTERN = preload("res://lantern.gdshader")
const VIEW := Vector2(640, 360)
const PIXELS := Vector2(320,180)
const LIGHT_CELL := 2
const FIRES := [Vector2(390,236)]
const North = preload("res://north.gd")
const REGENT := North.REGENT
const BOUNDS := Rect2(52,-1924,1624,2434)
# Two breached partitions and the remaining waist-high sections of wall.
const WALLS := [
	Rect2(548,110,40,182),Rect2(548,408,40,146),
	Rect2(1124,110,40,120),Rect2(1124,344,40,210),
	Rect2(588,260,116,32),Rect2(1020,344,104,34),
	Rect2(244,302,156,32),Rect2(148,388,36,142),
	Rect2(1324,212,42,148),Rect2(1460,390,168,36),
	Rect2(800,446,124,32),
	Rect2(714,-424,36,580),Rect2(898,-424,36,580),
	Rect2(8,-424,706,34),Rect2(934,-424,786,34)
]
const ROCKS := [
	Vector3(178,226,39),Vector3(432,416,46),Vector3(482,192,21),
	Vector3(736,236,36),Vector3(680,432,47),Vector3(738,454,19),
	Vector3(1064,470,28),Vector3(1246,390,36),Vector3(1542,226,52),
	Vector3(1596,262,24),Vector3(1432,176,20)
]
const WAVES := [
	[Vector2(633,348), Vector2(1056,283)],
	[Vector2(497,354), Vector2(1188,296), Vector2(914,398)],
	[Vector2(648,192), Vector2(1068,202), Vector2(856,284)]
]
enum Phase { READY, FIGHT, REST, WON, DEAD }

class Devil:
	var pos: Vector2
	var velocity := Vector2.ZERO
	var facing := -1.0
	var hp := 3
	var elite := false
	var dragon := false
	var cantor := false
	var mark := Vector2.ZERO
	var mode := "idle"
	var timer := 0.0
	var stagger_time := .19
	var stride := 0.0
	var hurt := 0.0
	var strike := Vector2.ZERO
	var cooldown := 0.0
	var last_hit := -1
	var radius := 13.0
	var waypoint := Vector2.ZERO
	var repath := 0.0

	var bleed_distance := 0.

var tuning := preload("res://tuning.gd").new()
var settings: Dictionary
var last_walk := Vector2.ZERO
var queued_dir := Vector2.ZERO
var bleed_distance := 0.
const JUMP_TIME := .54
const ATTACK_COST := 5.
const MAX_ENEMIES := 12
var attack_held := false
var jump_speed := 0.
var painting
var hud
var light := ShaderMaterial.new()
# One world texel covers two game units in every camera preset.
var current_distance := -1
var view_size := VIEW
var world_buffer: SubViewport
var surface_buffer: SubViewport
var frame := SubViewport.new()
var display := TextureRect.new()
var camera := Vector2.ZERO
var player := Vector2(806, 328)
var direction := Vector2(0.52,-0.854)
var grids: Dictionary = {}
var exploration := false
var tube := ShaderMaterial.new()
var crt := true
var velocity := Vector2.ZERO
var impulse := Vector2.ZERO
var stride := 0.0
var hp := 100
var stamina := 100.0
var phase := Phase.READY
var wave := 0
var phase_time := 0.0
var enemies: Array[Devil] = []
var clock := 0.0
var flame_offset := Vector2.ZERO
var flame_power := 1.

func _flicker(rate:float,seed_value:int) -> float:
	var t:=clock*rate
	var k:=floori(t)
	var fraction:=smoothstep(0.,1.,t-k)
	var a:=float(hash(Vector2i(k,seed_value))%1024)/512.-1.
	var b:=float(hash(Vector2i(k+1,seed_value))%1024)/512.-1.
	return lerpf(a,b,fraction)

func _lantern() -> void:
	var swell:=_flicker(3.2,19)*.17+_flicker(8.7,53)*.09+_flicker(15.1,13)*.045
	flame_power=1.+swell
	flame_offset=Vector2(5.8*_flicker(4.4,29)+1.4*_flicker(10.3,36),-swell*16.+2.8*_flicker(6.,96)).limit_length(7.5)
	light.set_shader_parameter("wick",Vector3(flame_offset.x,flame_offset.y,flame_power))

var swing := 0.0
var swing_id := 0
const Cut = preload("res://blade.gd")
var cut := 0
var combo := false
var attack_queue := 0.0
var guard := false
var guard_age := 0.0
const SHIELD = preload("res://art/shield.png")
const SHIELD_SCALE := 2.
const SHIELD_ORIGIN := Vector2(28.5,-4.)
const WIND := .29
const BITE_WIND := .41
const CHANT := .65
const BLAST_RADIUS := 56.
const DOUBLE_TAP := .20
var tap_left := 0.
var released_after_tap := false
var queued_stab := false
var slash_index := 0
var swing_duration := .49
const REPAIR_DELAY := 3.2
const SHIELD_LOCK := 5.
const CHEST := Vector2(0,29)
var shield_runs: Array[Rect2] = []
var shield_lock := 0.
var barrier := 100.0
var barrier_shown := 100.0
var repair_wait := 0.0
var broken := 0.0
var dodge := 0.0
var dash_dir := Vector2.ZERO
var invulnerable := 0.0
var flash := 0.0
var injury := 0.0
var parry := 0.0
var freeze := 0.0
var paused := false
var cursor := Vector2(504, 275)
var pointer := Vector2.ZERO
var feedback := ""
var feedback_time := 0.0
var obstacles: Array[Vector3] = []
var combo_window := 0.0
var dodge_queue := 0.0
var eruption := Vector2.ZERO
var eruption_time := 0.0
var mouse_in_window := true
var aimed := false
var cover: Array[float] = []

func _update_cover(dt: float) -> void:
	# Blend both in space and time so walking past a corner or dashing
	# through the fade zone cannot switch an entire wall in a single frame.
	for i in cover.size():
		var gap: float
		var above: float
		var extent: float
		if i<WALLS.size():
			var wall: Rect2 = WALLS[i]
			gap = absf(player.x-wall.get_center().x)-wall.size.x*0.5
			above = wall.position.y-player.y
			extent = 62
		else:
			var rock: Vector3 = ROCKS[i-WALLS.size()]
			gap = absf(player.x-rock.x)-rock.z*0.83
			above = rock.y-player.y
			extent = rock.z*1.52
		var amount := (1.-smoothstep(4.,39.,gap))*smoothstep(-12.,10.,above)*(1.-smoothstep(extent-14.,extent+34.,above))
		cover[i] = lerpf(cover[i],1.-amount*.79,1.-exp(-dt*9.))

func _new_buffer() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(PIXELS)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE*0.5)
	return viewport

func _ready() -> void:
	pointer=get_local_mouse_position()
	_read_shield()
	cover.resize(WALLS.size()+ROCKS.size())
	cover.fill(1.)
	world_buffer = _new_buffer()
	surface_buffer = _new_buffer()
	painting = Painting.new()
	painting.game = self
	surface_buffer.add_child(painting.surfaces)
	world_buffer.add_child(painting)
	if painting.has_method("mount"):
		painting.mount(world_buffer,surface_buffer)
	frame.size = Vector2i(VIEW)
	frame.disable_3d = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(frame)
	display.size = VIEW
	display.texture = world_buffer.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.shader = LANTERN
	light.set_shader_parameter("material_map", surface_buffer.get_texture())
	display.material = light
	frame.add_child(display)
	hud = Overlay.new()
	hud.game = self
	hud.scale = Vector2.ONE*0.5
	frame.add_child(hud)
	var monitor := TextureRect.new()
	monitor.size = VIEW*2
	monitor.texture = frame.get_texture()
	monitor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	monitor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tube.shader = preload("res://tube.gdshader")
	monitor.material = tube
	add_child(monitor)
	tuning.game=self
	add_child(tuning)
	settings=tuning.values
	for rock in ROCKS:
		obstacles.append(rock)
	for p in FIRES:
		obstacles.append(Vector3(p.x, p.y, 10))
	var walls := PackedVector4Array()
	for wall in WALLS:
		walls.append(Vector4(wall.position.x,wall.position.y,wall.end.x,wall.end.y))
	light.set_shader_parameter("walls",walls)
	light.set_shader_parameter("rocks",PackedVector3Array(ROCKS))
	light.set_shader_parameter("fire", FIRES[0])
	North.bind_light(light)
	_build_routes()
	_spawn()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func _spawn() -> void:
	for source in WAVES[wave]:
		var d := Devil.new()
		d.pos = source
		# Keep a safe arrival lane if the knight moved to a spawn point between waves.
		if d.pos.distance_to(player) < 112:
			d.pos = Vector2(686,355) if player.x>848 else Vector2(1044,284)
		d.elite = wave == 2 and source.x == 856
		d.dragon = d.elite and painting.has_method("dragon_duel")
		d.cantor = (wave == 1 and source.x == 914) or (wave == 2 and source.x == 1068)
		if d.elite:
			d.hp = 7
			d.radius = 18
		d.pos = _resolve(d.pos,d.radius)
		d.facing = 1.0 if player.x > d.pos.x else -1.0
		d.stride = randf() * 5
		d.cooldown = 0.9 if d.cantor else 0.55
		enemies.append(d)

# Reserve a separate material tag per enemy, including debug spawns.
func actor_tag(d: Devil) -> float:
	return .59+.027*enemies.find(d)

func spawn_random() -> String:
	if enemies.size()>=MAX_ENEMIES:
		return "Enemy limit reached (%d)"%MAX_ENEMIES
	var kind := randi_range(0,2)
	var d := Devil.new()
	d.cantor = kind==1
	d.elite = kind==2
	d.dragon = d.elite
	if d.elite:
		d.hp=7
		d.radius=18.
	# Prefer a visible, unobstructed spot. Give the dragon room for its body.
	var start := randf()*TAU
	for i in 96:
		var ray := Vector2.from_angle(start+(i%32)*TAU/32.)
		var target := player+ray*(168.-floorf(i/32.)*26.)
		if absf(target.y-player.y+34.)>view_size.y*.5-29.:
			continue
		if _resolve(target,d.radius).distance_to(target)>.1 or not _clear_path(player,target):
			continue
		var clear := true
		for other in enemies:
			if target.distance_to(other.pos)<(76. if d.dragon or other.dragon else 40.):
				clear=false
				break
		if not clear:
			continue
		d.pos=target
		d.facing=-signf(ray.x)
		d.stride=randf()*5.
		d.cooldown=.85
		enemies.append(d)
		if phase!=Phase.FIGHT:
			phase=Phase.FIGHT
			phase_time=0.
		return "Spawned %s   ·   Enemies  %d"%[["Grinning Penitent","Cantor","Amphisbaena"][kind],enemies.size()]
	return "No room nearby. Move to a more open area."

func resume_game() -> void:
	paused=false
	tuning.visible=false
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN

func jump_height() -> float:
	var t := clampf(dodge/JUMP_TIME,0.,1.)
	return 8.*(1.-pow(2.*t-1.,4.))

func _set_distance() -> void:
	current_distance=roundi(settings.distance)
	var height := 120+6*current_distance
	var size := Vector2i(roundi(height*16./9.),height)
	view_size=Vector2(size)*2.
	world_buffer.size=size
	surface_buffer.size=size
	# Keep the world pixels close to integer multiples on a 1280x720 display.
	frame.size=Vector2i(VIEW if size.x==320 else VIEW*2.)
	display.size=Vector2(frame.size)
	hud.scale=Vector2(frame.size)/(VIEW*2.)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_ENTER:
		mouse_in_window = true
	elif what == NOTIFICATION_WM_MOUSE_EXIT:
		mouse_in_window = false
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and phase == Phase.FIGHT:
		paused = true
		attack_held = false
		attack_queue = 0.0
		tap_left = 0.
		queued_stab = false
		dodge_queue = 0.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer=event.position
	# Latch the two actions independently before a GUI handler can consume
	# either event. Resolve them together in the next physics step.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed:
			attack_held=false
			released_after_tap=true
		elif not paused and not attack_held:
			attack_held=true
			if released_after_tap and tap_left>0. and (attack_queue>0. or swing>.285):
				if attack_queue>0.:
					queued_stab=true
				else:
					cut=Cut.THRUST
					swing=minf(swing,.34)
				tap_left=0.
			else:
				attack_queue=maxf(.21,swing/settings.attack_speed+.04)
				queued_stab=false
				tap_left=DOUBLE_TAP/maxf(1.,settings.attack_speed)
			released_after_tap=false
	if event is InputEventKey and event.physical_keycode==KEY_SPACE and event.pressed and not event.echo and not paused:
		queued_dir=_move_vector()
		if queued_dir==Vector2.ZERO:
			queued_dir=last_walk if last_walk!=Vector2.ZERO else direction
		dodge_queue=.22

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative.length_squared()>1:
		aimed = true
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F3:
				if painting.has_method("dragon_duel"):
					resume_game()
					painting.dragon_duel()
			KEY_F2:
				crt = not crt
				tube.set_shader_parameter("enabled",crt)
			KEY_T:
				if not paused:
					if exploration:
						get_tree().reload_current_scene()
					else:
						exploration = true
						phase = Phase.FIGHT
						enemies.clear()
						hp = 100
						eruption_time = 0.0
						Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
			KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			KEY_ESCAPE:
				if phase in [Phase.WON, Phase.DEAD]:
					get_tree().quit()
					return
				paused = not paused
				attack_held=false
				attack_queue=0.
				tap_left=0.
				queued_stab=false
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_HIDDEN
			KEY_R:
				get_tree().reload_current_scene()
			KEY_Q:
				if paused:
					get_tree().quit()

func _aim_offset() -> Vector2:
	# Undo CRT curvature before aiming, independent of pixel snapping.
	var uv := pointer/(VIEW*2.)-Vector2.ONE*.5
	if crt:
		uv *= Vector2(1.026,1.034)+Vector2(uv.y*uv.y,uv.x*uv.x)*.125
	return uv*view_size

func _move_vector() -> Vector2:
	return Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	).normalized()

func _process(dt: float) -> void:
	tuning.visible=paused
	if not paused:
		clock += minf(dt, 0.05)
		_update_cover(minf(dt,0.05))
		if current_distance!=settings.distance:
			_set_distance()
		# Center the knight's body, including in corners and during a jump.
		camera=(player-Vector2(0,34.+jump_height())-view_size*.5).snapped(Vector2(2,2))
		painting.position=-camera
		painting.surfaces.position = painting.position
		if mouse_in_window:
			cursor = _aim_offset()+view_size*.5 - painting.position
		_lantern()
		light.set_shader_parameter("clock", clock)
		light.set_shader_parameter("cover",PackedFloat32Array(cover))
		light.set_shader_parameter("player", player)
		light.set_shader_parameter("flash", flash)
		light.set_shader_parameter("injury", injury)
		light.set_shader_parameter("parry", parry)
		light.set_shader_parameter("eruption", eruption)
		light.set_shader_parameter("eruption_time", eruption_time)
		var figures := PackedVector2Array()
		for d in enemies:
			figures.append(d.pos)
		while figures.size() < MAX_ENEMIES:
			figures.append(Vector2(-500,-500))
		light.set_shader_parameter("figures",figures)
		light.set_shader_parameter("camera", -painting.position)
		if painting.has_method("sync_world"):
			painting.sync_world(dt)
		painting.queue_redraw()
	hud.queue_redraw()
	hud.reticle.queue_redraw()

func _physics_process(dt: float) -> void:
	if paused:
		return
	tap_left = maxf(0.,tap_left-dt)
	if freeze > 0:
		freeze -= dt
		return
	phase_time += dt
	flash = move_toward(flash, 0, dt*7)
	parry = move_toward(parry, 0, dt*4)
	injury = move_toward(injury, 0, dt*2.7)
	eruption_time = maxf(0,eruption_time-dt)
	feedback_time = maxf(0, feedback_time-dt)
	painting.advance(dt)
	if phase in [Phase.WON, Phase.DEAD]:
		return
	var movement := _move_vector()
	if movement!=Vector2.ZERO and dodge<=0.:
		last_walk=movement
	var holding := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if (swing<=0 or dodge>0 or dodge_queue>0) and mouse_in_window and (aimed or phase != Phase.READY or holding or attack_queue > 0):
		var aim_offset := _aim_offset()
		if aim_offset.length()>9.:
			direction = aim_offset.normalized()
	if phase == Phase.READY:
		if movement == Vector2.ZERO and not holding and attack_queue <= 0 and dodge_queue <= 0:
			return
		phase = Phase.FIGHT
		phase_time = 0
	_knight(dt, movement, holding)
	if phase == Phase.REST and phase_time > 2.3:
		wave += 1
		_spawn()
		phase = Phase.FIGHT
		phase_time = 0
	if phase != Phase.FIGHT:
		return
	for d in enemies:
		_devil(d, dt)
		if phase == Phase.DEAD:
			return
	enemies = enemies.filter(func(d): return d.hp > 0 or d.timer > 0)
	if enemies.is_empty() and not exploration:
		phase = Phase.WON if wave == WAVES.size()-1 else Phase.REST
		phase_time = 0
		if phase == Phase.REST:
			hp = mini(100, hp+15)
			stamina = 100

func _push_box(pos: Vector2, wall: Rect2, radius: float) -> Vector2:
	var nearest := pos.clamp(wall.position,wall.end)
	var offset := pos-nearest
	if offset.length_squared() >= radius*radius:
		return pos
	if offset != Vector2.ZERO:
		return nearest + offset.normalized()*radius
	# A strong impulse can place a body just inside a corner.
	var edge := wall.grow(radius)
	var candidates := [Vector2(edge.position.x,pos.y),Vector2(edge.end.x,pos.y),Vector2(pos.x,edge.position.y),Vector2(pos.x,edge.end.y)]
	var best: Vector2 = candidates[0]
	for p in candidates:
		if pos.distance_squared_to(p)<pos.distance_squared_to(best):
			best = p
	return best

func _resolve(pos: Vector2, radius: float) -> Vector2:
	pos = pos.clamp(BOUNDS.position,BOUNDS.end)
	if pos.y< -480:
		return North.resolve(pos,radius)
	for outside in North.VOID:
		pos=_push_box(pos,outside,radius)
	for obstacle in obstacles:
		var center := Vector2(obstacle.x, obstacle.y)
		var delta := pos - center
		var clearance := radius + obstacle.z
		if delta.length_squared() < clearance*clearance:
			pos = center + (delta.normalized() if delta != Vector2.ZERO else Vector2.RIGHT)*clearance
	for wall in WALLS:
		pos = _push_box(pos,wall,radius)
	return pos.clamp(BOUNDS.position, BOUNDS.end)

func _clear_path(a: Vector2, b: Vector2, margin := 0.0) -> bool:
	if North.blocks(a,b,margin):
		return false
	for rock in obstacles:
		var p := Vector2(rock.x,rock.y)
		if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p) < rock.z+margin:
			return false
	var axis := b-a
	if absf(axis.x)<0.0001:
		axis.x = 0.0001
	if absf(axis.y)<0.0001:
		axis.y = 0.0001
	for wall in WALLS+North.VOID:
		var box: Rect2 = wall
		if not box.grow(margin+.01).intersects(Rect2(a,b-a).abs().grow(.01)):
			continue
		# A swept circle has rounded corners, just like _push_box. Using
		# a fully grown rectangle here trapped large actors at wall tips.
		for pad in [Vector2(margin,0),Vector2(0,margin)]:
			var start: Vector2 = (box.position-pad-a)/axis
			var end: Vector2 = (box.end+pad-a)/axis
			var lo := start.min(end)
			var hi := start.max(end)
			if maxf(0,maxf(lo.x,lo.y)) < minf(1,minf(hi.x,hi.y)):
				return false
		if margin>0:
			for corner in [box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
				if Geometry2D.get_closest_point_to_segment(corner,a,b).distance_to(corner)<margin:
					return false
	return true

func _build_routes() -> void:
	for radius in [13,18]:
		grids[radius] = _navigation_grid(radius)

func _navigation_grid(radius: int) -> AStarGrid2D:
	var routes := AStarGrid2D.new()
	# Anchor the grid on the boundary. The gap north of the large rock
	# only has two free units for the elite's centre.
	routes.cell_size = Vector2(8,8)
	routes.offset = BOUNDS.position
	routes.region = Rect2i(Vector2i.ZERO,Vector2i(BOUNDS.size/routes.cell_size)+Vector2i.ONE)
	routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	routes.update()
	for y in routes.region.size.y:
		for x in routes.region.size.x:
			var p := routes.get_point_position(Vector2i(x,y))
			var solid: bool = North.VOID[0].has_point(p) or North.VOID[1].has_point(p)
			routes.set_point_solid(Vector2i(x,y),solid or p.distance_to(_resolve(p,radius+.35))>.1)
	return routes

func _cell(p: Vector2,routes: AStarGrid2D) -> Vector2i:
	var cell := Vector2i(((p-routes.offset)/routes.cell_size).round())
	var nearest := cell
	var distance := INF
	for y in range(cell.y-3,cell.y+4):
		for x in range(cell.x-3,cell.x+4):
			var k := Vector2i(x,y)
			if routes.is_in_boundsv(k) and not routes.is_point_solid(k):
				var gap := p.distance_squared_to(routes.get_point_position(k))
				if gap < distance:
					nearest = k
					distance = gap
	return nearest

func _knight(dt: float, movement: Vector2, holding: bool) -> void:
	if settings.godmode:
		hp=100
		stamina=100.
	invulnerable = maxf(0,invulnerable-dt)
	broken = maxf(0,broken-dt)
	if dodge>0. and dodge<=dt:
		velocity=Vector2.ZERO
	dodge = maxf(0,dodge-dt)
	combo_window = maxf(0,combo_window-dt)
	shield_lock = maxf(0.,shield_lock-dt)
	repair_wait = maxf(0.,repair_wait-dt)
	if repair_wait <= 0.:
		barrier = minf(100.,barrier+dt*(25. if shield_lock>0. else 14.))
	barrier_shown = move_toward(barrier_shown,barrier,dt*205.)
	guard = holding and shield_lock <= 0. and swing <= 0 and broken <= 0. and barrier > 0.
	guard_age = guard_age + dt if guard else 0.0
	var launch: bool = dodge_queue>0 and stamina>=settings.jump_cost and dodge<=0 and broken<=0
	# A simultaneous click and jump may spend the last few stamina points.
	# Holding alone still requires the normal cost for each additional slash.
	var paired := launch and attack_queue>0.
	if launch:
		dodge = JUMP_TIME
		dodge_queue = 0
		dash_dir=queued_dir if queued_dir!=Vector2.ZERO else direction
		jump_speed=92.8*settings.jump_distance/JUMP_TIME
		impulse=Vector2.ZERO
		invulnerable = 0.19
		if not settings.godmode:
			stamina -= settings.jump_cost
	if (attack_queue>0 or attack_held) and swing<=0 and broken<=0 and (stamina>=ATTACK_COST or paired):
		if not settings.godmode:
			stamina=maxf(0.,stamina-ATTACK_COST)
		combo = not combo and combo_window > 0
		cut = Cut.THRUST if queued_stab and attack_queue>0. else slash_index
		swing_duration = .495 if not queued_stab else .37
		swing = swing_duration
		queued_stab = false
		combo_window = 0.74
		attack_queue = 0
		swing_id += 1
		guard = false
	attack_queue = maxf(0,attack_queue-dt)
	if attack_queue<=0:
		queued_stab=false
	dodge_queue = maxf(0,dodge_queue-dt)
	if dodge <= 0 and broken <= 0 and swing <= 0:
		stamina = minf(100,stamina+dt*(6 if guard else 30))
	var speed: float = 122.*settings.move_speed
	if guard:
		speed *= 0.46
	if swing > 0:
		speed *= 0.32
		var previous := swing
		swing = maxf(0,swing-dt*settings.attack_speed)
		if previous > 0.285 and swing <= 0.285:
			if cut!=Cut.THRUST:
				slash_index = (slash_index+1)%Cut.CLIPS.size()
			if dodge<=0:
				impulse += direction * (175. if cut==Cut.THRUST else 221.*float(settings.slash_step))
			flash = 0.48
		# The thrust only deals damage once the arm has extended.
		if swing <= (.214 if cut==Cut.THRUST else .285) and swing > .135:
			_sweep()
	velocity = velocity.move_toward(movement * speed, 1300*dt)
	if dodge > 0:
		velocity = dash_dir*jump_speed
		impulse = Vector2.ZERO
	impulse = impulse.move_toward(Vector2.ZERO, 1050*dt)
	var previous_pos := player
	player = _resolve(player + (velocity + impulse)*dt, 11)
	if hp<100 and dodge<=0.:
		bleed_distance=_trail(previous_pos,player,bleed_distance,1.-hp/100.)
	if guard:
		for enemy in enemies:
			if enemy.hp>0:
				_separate_from_guard(enemy)
	stride += velocity.length()*dt*0.095

func swing_phase() -> float:
	if swing>.285:
		return .285*(swing_duration-swing)/(swing_duration-.285)
	return .285+.715*(1.-swing/.285)

func _sweep() -> void:
	for d in enemies:
		var offset := d.pos-player
		if d.hp<=0 or d.last_hit==swing_id:
			continue
		var body := 30. if d.dragon else d.radius
		if cut==Cut.THRUST:
			var depth := offset.dot(direction)
			if depth<=0. or depth>105.+body or absf(offset.cross(direction))>body+3.:
				continue
		elif offset.length()>Cut.REACH+body or offset.normalized().dot(direction)<cos(Cut.HALF_ANGLE):
			continue
		if not _clear_path(player,d.pos):
			continue
		d.last_hit = swing_id
		d.hp -= 1
		d.hurt = 0.12
		var force: float = 304.*settings.stab_push if cut==Cut.THRUST else 165.*settings.slash_push
		d.velocity=(direction if cut==Cut.THRUST else offset.normalized())*force*(.55 if d.elite else 1.)
		if d.hp <= 0:
			d.mode = "dead"
			d.timer = 0.55
			painting.spill(d.pos,offset.normalized(),d.dragon)
		elif not d.elite or d.mode != "wind":
			d.mode = "stagger"
			d.timer = 0.19
			d.stagger_time = d.timer
		painting.burst(d.pos-Vector2(0,22), offset.normalized(), false)
		freeze = 0.065 if d.hp <= 0 else 0.044

# Read the exact silhouette once. The HUD uses the same scale and origin.
func _read_shield() -> void:
	var mask: Image = SHIELD.get_image()
	for y in mask.get_height():
		var start := -1
		for x in mask.get_width()+1:
			var solid := x<mask.get_width() and mask.get_pixel(x,y).a>.5
			if solid and start<0:
				start=x
			elif not solid and start>=0:
				shield_runs.append(Rect2((Vector2(start,y)-SHIELD_ORIGIN)*SHIELD_SCALE,Vector2(x-start,1)*SHIELD_SCALE))
				start=-1

func _contact_distance(ray: Vector2, radius: float) -> float:
	if not guard or ray.dot(direction)<=0.:
		return 0.
	var local := ray.rotated(PI*.5-direction.angle())
	if local.y<.00001:
		return 0.
	var outer := 0.
	# Ray exit against the rectangular pixel runs expanded by a circular
	# enemy body. Check straight sides and the four rounded corners.
	for run in shield_runs:
		var low := run.position
		var high := run.end
		var along := (high.y+radius)/local.y
		if along*local.x>=low.x and along*local.x<=high.x:
			outer=maxf(outer,along)
		if absf(local.x)>.00001:
			var across := ((high.x+radius) if local.x>0. else (low.x-radius))/local.x
			if across*local.y>=low.y and across*local.y<=high.y:
				outer=maxf(outer,across)
		for p in [low,high,Vector2(high.x,low.y),Vector2(low.x,high.y)]:
			var distance := absf(local.cross(p))
			if distance<radius:
				outer=maxf(outer,local.dot(p)+sqrt(radius*radius-distance*distance))
	return outer

func _separate_from_guard(d: Devil) -> void:
	var offset := d.pos-player
	if offset.length_squared()>80.*80. or not _clear_path(player,d.pos):
		return
	var ray := offset.normalized() if offset.length_squared()>.001 else direction
	var stand := _contact_distance(ray,d.radius)
	if stand<=offset.length():
		return
	var next := _resolve(player+ray*stand,d.radius)
	if _clear_path(d.pos,next,d.radius-.5) and _clear_path(player,next):
		d.pos = next
	else:
		# Slide against intervening scenery instead of crossing a partition.
		for i in 12:
			var step := _resolve(d.pos.move_toward(player+ray*stand,4.),d.radius)
			if not _clear_path(d.pos,step) or step.is_equal_approx(d.pos):
				break
			d.pos = step
	var shortfall := stand-(d.pos-player).dot(ray)
	if shortfall>.1:
		player = _resolve(player-ray*minf(4.,shortfall),11.)
	d.velocity -= ray*minf(0.,d.velocity.dot(ray))

func _approach(d: Devil) -> Vector2:
	if _clear_path(d.pos,player,d.radius):
		d.repath = 0.
		return d.pos.direction_to(player)
	if d.repath <= 0 or d.pos.distance_to(d.waypoint)<6:
		d.repath = 0.25
		var routes: AStarGrid2D = grids[int(d.radius)]
		var path := routes.get_point_path(_cell(d.pos,routes),_cell(player,routes),true)
		d.waypoint = player
		for point in path:
			if not _clear_path(d.pos,point,d.radius-1.0):
				if d.waypoint == player:
					d.waypoint = point
				break
			d.waypoint = point
		if path.size() < 2:
			d.waypoint = player
	return d.pos.direction_to(d.waypoint)

func _trail(start:Vector2, end:Vector2, distance:float, severity:float) -> float:
	distance+=start.distance_to(end)
	var spacing:=lerpf(58.,9.,sqrt(severity))
	if distance>=spacing:
		painting.bleed(end,severity,false)
		return 0.
	return distance

func _devil(d: Devil, dt: float) -> void:
	var pace:=1.
	if d.mode in ["wind","lunge","chant"]:
		pace=settings.enemy_attack
	elif d.mode=="recover":
		pace=1./settings.enemy_recovery
	d.timer = maxf(d.timer-dt*pace,0)
	d.cooldown = maxf(d.cooldown-dt/settings.enemy_recovery,0)
	d.repath -= dt
	d.hurt = maxf(d.hurt-dt,0)
	if d.hp <= 0:
		return
	var to_player := player-d.pos
	var dist := to_player.length()
	var shield_range := _contact_distance(-to_player.normalized(),d.radius)
	var reach := 86. if d.dragon else (61. if d.elite else 48.)
	var walk := Vector2.ZERO
	match d.mode:
		"idle", "walk":
			if absf(to_player.x)>2:
				d.facing = signf(to_player.x)
			if d.cantor and dist < 208 and _clear_path(d.pos,player):
				if d.cooldown <= 0:
					d.mode = "chant"
					d.timer = CHANT
					d.mark = player
				else:
					d.mode = "idle"
			elif not d.cantor and dist <= maxf(reach,shield_range+2.) and d.cooldown <= 0 and _clear_path(d.pos,player):
				d.mode = "wind"
				d.timer = BITE_WIND if d.elite else WIND
				d.strike = to_player.normalized()
			elif dist > maxf(76. if d.dragon else 24.,shield_range+.25) or not _clear_path(d.pos,player):
				d.mode = "walk"
				walk = _approach(d)*(52 + 6*wave)*settings.enemy_speed
				d.stride += dt*6*settings.enemy_speed
			else:
				d.mode = "idle"
		"chant":
			if d.timer <= 0:
				eruption = d.mark
				eruption_time = 0.34
				d.mode = "recover"
				d.timer = 0.47
				d.cooldown = 1.66
				if player.distance_to(d.mark) <= BLAST_RADIUS and _clear_path(d.mark,player):
					_receive(d)
		"wind":
			if d.timer <= 0:
				d.mode = "lunge"
				d.timer = 0.21
				d.velocity = d.strike*230
		"lunge":
			if d.timer < 0.135:
				d.mode = "recover"
				d.timer = 0.47
				d.cooldown = 1.12
				if dist <= (115. if d.dragon else 81.) and d.strike.dot(to_player.normalized()) > (.37 if d.dragon else .08) and _clear_path(player,d.pos):
					_receive(d)
		"stagger", "recover":
			if d.timer <= 0:
				d.mode = "idle"
	var separate := Vector2.ZERO
	for other in enemies:
		if other == d or other.hp <= 0:
			continue
		var offset := d.pos-other.pos
		separate += offset.normalized() * maxf(0, d.radius+other.radius+8-offset.length()) * 6
	d.velocity = d.velocity.move_toward(Vector2.ZERO,dt*720)
	var before := d.pos
	d.pos = _resolve(d.pos + (walk+d.velocity+separate)*dt,d.radius)
	var space := 60.0 if d.dragon else d.radius+11.
	if d.pos.distance_to(player) < space and _clear_path(player,d.pos):
		var away := player.direction_to(d.pos)
		var target := player + (away if away!=Vector2.ZERO else Vector2.RIGHT)*space
		if _clear_path(d.pos,target):
			d.pos = _resolve(target, d.radius)
	if guard:
		_separate_from_guard(d)

	var damage := 1.-d.hp/(7. if d.elite else 3.)
	if damage>0.:
		d.bleed_distance=_trail(before,d.pos,d.bleed_distance,damage)

func _receive(d: Devil) -> void:
	if invulnerable > 0 and not guard:
		return
	var toward := (d.pos-player).normalized()
	if _contact_distance(toward,d.radius)>0.:
		var perfect := guard_age <= 0.22
		barrier = maxf(0.,barrier-(8. if perfect else 34.))
		repair_wait = REPAIR_DELAY
		d.mode = "stagger"
		d.timer = 1.05 if perfect else 0.36
		d.stagger_time = d.timer
		d.velocity = toward*(220 if perfect else 110)
		impulse = -toward*55
		parry = 1 if perfect else 0.4
		feedback = "PARRY" if perfect else ""
		if barrier <= 0:
			shield_lock = SHIELD_LOCK
			guard_age = 0.
			repair_wait = 1.
			broken = .45
			guard = false
			feedback = "GUARD BROKEN"
		feedback_time = 0. if feedback.is_empty() else .58
		var to_local := PI*.5-direction.angle()
		var target := toward.rotated(to_local)*65.
		var impact := Vector2.ZERO
		for run in shield_runs:
			var point := target.clamp(run.position,run.end)
			if point.distance_squared_to(target)<impact.distance_squared_to(target):
				impact=point
		painting.burst(player-CHEST-Vector2(0,jump_height())+impact.rotated(-to_local),toward,true)
		freeze = 0.075
		return
	if settings.godmode or invulnerable>0.:
		return
	hp = maxi(0,hp-(28 if d.elite else 16))
	painting.bleed(player,1.-hp/100.,true)
	invulnerable = 0.62
	impulse = -toward*182
	injury = 1
	freeze = 0.07
	painting.burst(player-Vector2(0,25),-toward,false)
	if hp == 0:
		phase = Phase.DEAD
		phase_time = 0
