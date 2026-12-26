extends SceneTree

var failures := 0
var checks := 0
const CELL := 2.
const SHIELDS := ["buckler","wooden_shield","shield"]

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
	print("PASS " if condition else "FAIL ",label)

func _initialize() -> void:
	call_deferred("run")

func install_shield(game, item: String, switched := false) -> void:
	game.inventory.body.left_arm = "sword" if switched else item
	game.inventory.body.right_arm = item if switched else "sword"
	game.inventory.set_condition(item,1.,false)
	game.guard = true
	game.guard_age = .4
	game.barrier = game.guard_capacity()
	game.barrier_shown = game.barrier
	game.broken=0.
	game.shield_lock=0.
	game.repair_wait=0.
	game.hp=100
	game.invulnerable=0.
	game.impulse=Vector2.ZERO
	game.parry=0.

# Independent pixel-center oracle for the selected run mask. Rectangle
# edges and origin must map exactly to the original native alpha pixels.
func runs_match_alpha(game, item: String) -> bool:
	var image: Image=game.guard_texture(item).get_image()
	var origin: Vector2=game.guard_origin(item)
	var runs: Array[Rect2]=game.guard_runs()
	for y in image.get_height():
		for x in image.get_width():
			var physical:= (Vector2(x+.5,y+.5)-origin)*CELL
			var covered:=false
			for run in runs:
				if run.has_point(physical):
					covered=true
					break
			if covered!=(image.get_pixel(x,y).a>.5): return false
	for run in runs:
		if run.size.y!=CELL or not is_equal_approx(fmod(run.size.x,CELL),0.): return false
	return true

# Brute physical clearance: point samples of the swept circle centre
# against each native run, independent of the analytic ray intersection.
func brute_distance(game, ray: Vector2, radius: float) -> float:
	var local:=ray.rotated(PI*.5-game.direction.angle())
	if local.y<=0.: return 0.
	var runs: Array[Rect2]=game.guard_runs()
	for i in range(320,0,-1):
		var distance:=i*.25
		var point:=local*distance
		for run in runs:
			if point.distance_to(point.clamp(run.position,run.end))<=radius+.0001: return distance
	return 0.

func run() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("dungeon")
	await process_frame
	var g=flow.active
	g.set_process(false)
	g.set_physics_process(false)
	g.settings.godmode=false
	g.phase=g.Phase.FIGHT
	g.enemies.clear()
	# A clear test arena preserves the actual physics resolver and guard
	# code. Later cases restore real obstacles and enter a generated floor.
	g.has_regent=false
	g.walls=[]
	g.voids=[]
	g.obstacles.clear()
	g.dungeon_bounds=Rect2(0,0,1000,1000)
	g.player=Vector2(500,500)
	g.direction=Vector2.RIGHT
	var widths: Array[int]=[]
	var heights: Array[int]=[]
	var tips: Array[float]=[]
	for item in SHIELDS:
		install_shield(g,item)
		var mask: Image=g.guard_texture(item).get_image()
		widths.append(mask.get_used_rect().size.x)
		heights.append(mask.get_used_rect().size.y)
		tips.append(g._contact_distance(g.direction,0.))
		check(runs_match_alpha(g,item),"%s exact alpha-to-physical-run correspondence" % item)
	check(widths==[21,39,57] and heights==[10,17,24] and tips==[46.,52.,56.],"three native sizes and 46/52/56-unit tips")
	var orientations := 0
	var geometries := 0
	var contact_ok:=true
	var physical_ok:=true
	for item in SHIELDS:
		for swapped in [false,true]:
			install_shield(g,item,swapped)
			for heading in 8:
				g.direction=Vector2.from_angle(heading*TAU/8.)
				orientations+=1
				for deviation in [-1.2,-.8,-.4,0.,.4,.8,1.2]:
					var ray: Vector2=g.direction.rotated(deviation)
					for radius in [13.,18.]:
						var expected:=brute_distance(g,ray,radius)
						var actual: float=g._contact_distance(ray,radius)
						geometries+=1
						if absf(expected-actual)>.27: contact_ok=false
					var enemy=g.Devil.new()
					enemy.radius=13.
					var stand: float=g._contact_distance(ray,enemy.radius)
					if stand<=0: continue
					g.player=Vector2(500,500)
					enemy.pos=g.player+ray*stand*.65
					enemy.velocity=-ray*50.+ray.rotated(PI*.5)*21.
					g._separate_from_guard(enemy)
					if absf(enemy.pos.distance_to(g.player)-stand)>.02 or absf(enemy.velocity.dot(ray))>.02 or g.player.distance_to(Vector2(500,500))>.02: physical_ok=false
				var rear=g.Devil.new()
				rear.pos=g.player-g.direction*28.
				var prior:Vector2=rear.pos
				g._separate_from_guard(rear)
				if rear.pos!=prior or g._contact_distance(-g.direction,rear.radius)!=0.: physical_ok=false
	check(contact_ok,"%d sampled ray/body geometry cases match the native-mask oracle"%geometries)
	check(physical_ok,"%d hand/heading/shield combinations physically push enemies away, not behind"%orientations)
	# Physical walk-in contact with a live enemy, never through an obstacle.
	for item in SHIELDS:
		install_shield(g,item)
		g.direction=Vector2.RIGHT
		g.player=Vector2(500,500)
		var enemy=g.Devil.new()
		enemy.pos=Vector2(533,500)
		enemy.velocity=Vector2.ZERO
		g.enemies.assign([enemy])
		g._knight(1./60.,Vector2.RIGHT,true)
		var separation:float=g._contact_distance(g.player.direction_to(enemy.pos),enemy.radius)
		check(enemy.pos.distance_to(g.player)>=separation-.05 and enemy.pos.x>533.,"%s normal raised-guard physics moves a standing enemy"%item)
		g.enemies.clear()
		g.walls.assign([Rect2(560,400,20,200)])
		g.player=Vector2(500,500)
		enemy.pos=Vector2(536,500)
		g._separate_from_guard(enemy)
		check(enemy.pos.x<=547.1 and enemy.pos.x>=536. and g.player.x>=496. and g.player.x<=500.,"%s bounded correction against a solid wall"%item)
		g.player=Vector2(530,500)
		enemy.pos=Vector2(600,500)
		var prior:Vector2=enemy.pos
		g._separate_from_guard(enemy)
		check(enemy.pos==prior,"%s cannot push an enemy through a partition"%item)
		g.walls.clear()
	# Actual _receive and _knight share the guard mask, depletion and refill.
	var locked: Array[float]=[]
	var repair_times:Array[float]=[]
	var drains:Array[float]=[]
	for item in SHIELDS:
		install_shield(g,item)
		g.player=Vector2(500,500)
		g.direction=Vector2.RIGHT
		var enemy=g.Devil.new()
		enemy.pos=g.player+g.direction*50.
		var cap: float=g.guard_capacity()
		g.guard_age=.1
		g._receive(enemy)
		var perfect: bool=is_equal_approx(g.barrier,cap-8.) and g.hp==100 and g.parry>.8 and enemy.mode=="stagger"
		var expected_wear:=.018*(1.55/5. if item=="wooden_shield" else (1.2 if item=="buckler" else 1./5.))
		check(perfect and is_equal_approx(g.inventory.condition_of(item),1.-expected_wear),"%s timed parry drains 8 barrier plus correct wear"%item)
		g.guard_age=.4
		g._receive(enemy)
		check(is_equal_approx(g.barrier,cap-42.) and g.hp==100,"%s regular hit drains 34 barrier"%item)
		repair_times.append(g.repair_wait)
		var count:=1
		while g.guard and count<5:
			g.guard_age=.4
			g._receive(enemy)
			count+=1
		locked.append(g.shield_lock)
		drains.append(float(count))
		check(g.barrier==0. and not g.guard and g.hp==100,"%s depleted bar closes guard immediately"%item)
		var condition:float=g.inventory.condition_of(item)
		var duration:float=g.shield_lock
		g.impulse=Vector2.ZERO
		for tick in ceili((duration-.1)*60.):
			g._knight(1./60.,Vector2.ZERO,true)
		check(not g.guard,"%s cannot guard before lock expiry"%item)
		for tick in 9:
			g._knight(1./60.,Vector2.ZERO,true)
		check(g.guard and is_equal_approx(g.barrier,cap) and is_equal_approx(g.inventory.condition_of(item),condition),"%s guard recovers, permanent durability does not"%item)
	check(locked==[5.,3.,5.] and repair_times==[3.2,2.,3.2],"wooden barrier restores faster than iron/buckler")
	check(drains==[3.,2.,3.],"wood lets two sustained blocks break the pool, iron/buckler withstand three after a parry")
	# A permanent break disables the temporary guard even after its refill.
	install_shield(g,"wooden_shield")
	g.inventory.set_condition("wooden_shield",.01,false)
	var foe=g.Devil.new(); foe.pos=g.player+Vector2.RIGHT*34.
	g._receive(foe)
	for tick in 190: g._knight(1./60.,Vector2.ZERO,true)
	check(g.inventory.condition_of("wooden_shield")==0. and not g.guard and g.guard_capacity()==100. and g.shieldless_aim,"worn-out wooden shield uses shieldless behavior after bar recovery")
	# Equip conversion clamps down instead of filling the meter; no refill
	# when swapping back to a bigger shield. Check that the HUD normalizes.
	install_shield(g,"shield")
	g.barrier=100.; g.barrier_shown=100.
	g.inventory.body.left_arm="wooden_shield"
	g.inventory.set_condition("wooden_shield",1.,false)
	g._knight(0.,Vector2.ZERO,true)
	check(g.barrier==65. and g.barrier_shown==65.,"equipment change clamps the old barrier to wood capacity")
	g.hud._process(.1)
	check(g.hud.guard_display_item=="wooden_shield" and g.hud.guard_fill==1.,"wood HUD uses medium reticle at full capacity")
	g.barrier_shown=32.5
	g.hud._process(.1)
	check(g.hud.guard_fill==.5,"wood HUD depleted fill normalized by 65")
	g.inventory.body.left_arm="shield"
	g.inventory.set_condition("shield",1.,false)
	g._knight(0.,Vector2.ZERO,true)
	check(g.barrier==65.,"swapping to iron does not refill the barrier")
	# Generated Game Demo floors clamp legacy saved energy before display.
	flow.open_destination("expedition")
	var demo=flow.active
	demo.store.directory="user://wooden-guard-regression"
	demo.selected_profile={"name":"Guard audit"}
	demo.seed_text="42"
	demo._start_run()
	demo.inventory.body.left_arm="wooden_shield"
	demo.inventory.set_condition("wooden_shield",.76,false)
	demo.run.barrier=100.
	demo._enter_floor(0)
	var stage=demo.stage
	stage.set_physics_process(false)
	stage.set_process(false)
	check(stage.barrier==65. and stage.barrier_shown==65. and is_equal_approx(stage.inventory.condition_of("wooden_shield"),.76),"generated floor loads a legacy wooden shield with clamped barrier and preserved wear")
	stage.barrier=27.
	stage.snapshot()
	check(demo.checkpoint() and demo.store.load_slot(demo.run.slot).barrier==27.,"generated floor snapshots depleted wooden barrier")
	demo._enter_floor(1)
	check(demo.stage.barrier==27. and is_equal_approx(demo.stage.inventory.condition_of("wooden_shield"),.76),"floor transition preserves depleted energy and wear")
	print("Wooden guard audit: ",checks," checks; failures ",failures)
	quit(failures)
