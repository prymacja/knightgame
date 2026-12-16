extends Node2D
# Same interface as the painted world. Both outputs are rendered from
# the actual 3D surfaces, including rig deformation and depth testing.
var game
var surfaces := Node2D.new()
var stage := preload("res://stage.gd").new()
var cameras: Array[Camera3D] = []

func mount(pigment: SubViewport, materials: SubViewport) -> void:
	var space := World3D.new()
	for viewport in [pigment,materials]:
		viewport.disable_3d = false
		viewport.world_3d = space
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 12.
		camera.far = 150.
		camera.environment = Environment.new()
		camera.environment.background_mode = Environment.BG_COLOR
		camera.environment.background_color = Color.BLACK
		camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
		viewport.add_child(camera)
		camera.current = true
		cameras.append(camera)
	stage.game = game
	# At 45 degrees this exactly offsets the foreshortening of the ground.
	stage.scale = Vector3(1.,sqrt(2.),sqrt(2.))
	pigment.add_child(stage)

# Jump straight to a fresh encounter without replacing the normal three waves.
func dragon_duel() -> void:
	get_tree().set_meta("amphisbaena",true)
	get_tree().reload_current_scene.call_deferred()

func _ready() -> void:
	if get_tree().has_meta("amphisbaena"):
		get_tree().remove_meta("amphisbaena")
		_start_duel.call_deferred()

func _start_duel() -> void:
	game.player = Vector2(1402,322)
	game.direction = Vector2.RIGHT
	game.enemies.clear()
	game.wave = 2
	game._spawn()
	var beast = game.enemies.back()
	game.enemies.clear()
	game.enemies.append(beast)
	beast.pos = Vector2(1546,328)
	beast.cooldown = 1.45
	game.phase = game.Phase.FIGHT
	game.cursor = Vector2(1546,310)

func sync_world(dt: float) -> void:
	var center: Vector2 = -position+game.view_size*.5
	var track := Vector3(center.x,0,center.y*sqrt(2.))/30.
	for i in 2:
		var camera := cameras[i]
		camera.size = game.view_size.y/30.
		camera.position = track+Vector3(0,1,1)*(32. if i==0 else 76.)
		camera.look_at(track)
	stage.sync_world(dt)

func bleed(at:Vector2, severity:float, hit:bool) -> void:
	stage.nave.paving.bleed(at,severity,hit)
	stage.nave.paint_floor.render_target_update_mode=SubViewport.UPDATE_ONCE

func spill(at: Vector2, axis: Vector2, large: bool) -> void:
	stage.nave.spill(at,axis,large)

func burst(at: Vector2, axis: Vector2, gold: bool) -> void:
	stage.burst(at,axis,gold)

func _draw() -> void:
	# Same diegetic health ticks as in 2D. They pass through the lantern
	# so a wounded creature cannot be tracked in an unlit room.
	for d in game.enemies:
		var limit := 7 if d.elite else 3
		if d.hp<=0 or d.hp>=limit or not game._clear_path(game.player,d.pos):
			continue
		var width := 34 if d.elite else 23
		var p := Vector2(d.pos.x-width*.5,d.pos.y+6)
		draw_rect(Rect2(p-Vector2(1,1),Vector2(width+2,5)),Color("130f0a"))
		draw_rect(Rect2(p,Vector2(width*float(d.hp)/limit,2)),Color("d04835"))

func afterimage(at: Vector2, facing: Vector2) -> void:
	stage.afterimage(at,facing)

func advance(dt: float) -> void:
	stage.advance(dt)
