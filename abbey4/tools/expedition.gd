extends SceneTree

const Floor = preload("res://expedition/floor.gd")
const Layout = preload("res://expedition/layout.gd")
const Store = preload("res://expedition/run_store.gd")
const DIRECTORY := "user://expedition-regression"
var failures := 0

func check(condition: bool, words: String) -> void:
	print("PASS " if condition else "FAIL ", words)
	if not condition:
		failures += 1

func _initialize() -> void:
	call_deferred("_test")

func _clearance(game) -> void:
	var saved: Array = game.walls
	var rocks: Array = game.obstacles
	var saved_diagonals:Dictionary=game.diagonal_walls
	var saved_voids:Array=game.voids
	var saved_props:Array=game.prop_collision
	var regions:Array=game.plan.get("floor_regions",[])
	# Synthetic one-wall witness: never let the current procedural void,
	# props or registered diagonal slot affect this precise stop test.
	game.plan.erase("floor_regions")
	game.diagonal_walls={}
	game.voids=[] as Array[Rect2]
	game.prop_collision=[] as Array[Rect2]
	game.obstacles=[] as Array[Vector3]
	var wall:=Rect2(400,100,200,20)
	game.walls=[wall]
	check(game._resolve_player(Vector2(500,98)).y==89. and game._resolve_player(Vector2(500,122)).y==151.,
		"north approach keeps the old stop and the south face gains ten pixels")
	check(game._resolve_player(Vector2(399,110)).x==379. and game._resolve_player(Vector2(601,110)).x==621.,
		"both ends keep five pixels of additional space")
	game.walls=[Rect2(400,100,20,200)]
	check(game._resolve_player(Vector2(410,99)).y==79. and game._resolve_player(Vector2(410,301)).y==331.
		and game._resolve_player(Vector2(399,200)).x==379. and game._resolve_player(Vector2(421,200)).x==441.,
		"vertical walls use the same ten pixels from below and five from the sides")
	game.walls=saved
	game.obstacles=rocks
	game.diagonal_walls=saved_diagonals
	game.voids=saved_voids
	game.prop_collision=saved_props
	if not regions.is_empty():game.plan.floor_regions=regions

func _generation() -> void:
	var valid := true
	var exposure_ok := true
	var arches_ok := true
	var deterministic := true
	var wall_features := true
	var existing_seeds := true
	var alternate := false
	var populations := {}
	var signatures := {}
	for seed_value in [0, 1, 2, 3, 5, 11, 42, 1337, 8192, -15, 2147483647, -2147483648]:
		for depth in Layout.LEGACY_FLOOR_COUNT:
			var plan := Layout.generate(seed_value, depth)
			if plan.is_empty():
				valid = false
				print("Invalid seed ", seed_value, " depth ", depth)
				continue
			for gap: Rect2 in plan.arches:
				arches_ok = arches_ok and plan.doorways.any(func(p): return gap.has_point(p))
				for solid: Rect2 in plan.walls:
					arches_ok = arches_ok and not gap.intersects(solid)
			arches_ok = arches_ok and plan.arches.size()==plan.doorways.size()
			for wall: Rect2 in plan.walls:
				var runs := Floor.exposed_runs(wall,plan.walls)
				for x in range(int(wall.position.x)+1,int(wall.end.x),2):
					var below := Vector2(x,wall.end.y+.25)
					var solid := false
					for neighbour: Rect2 in plan.walls:
						if neighbour.has_point(below):
							solid = true
							break
					var exposed := false
					for run in runs:
						if x>=run.x and x<run.y:
							exposed = true
							break
					exposure_ok = exposure_ok and exposed!=solid
			deterministic = deterministic and plan == Layout.generate(seed_value, depth)
			for attempt in 16:
				var prior := Layout._layout(Layout._roll(seed_value, depth, 1, attempt))
				Layout._populate(prior, seed_value, depth, attempt)
				if Layout._valid(prior):
					existing_seeds = existing_seeds and prior.walls == plan.walls and prior.enemies == plan.enemies and prior.containers == plan.containers
					break
			for feature: Dictionary in plan.gates + plan.fixtures:
				if feature.wall < 0:
					wall_features = wall_features and (feature.kind=="brazier" or (feature.kind=="candle" and feature.count>=1))
					if feature.id.begins_with("wall_light_"):
						wall_features = wall_features and Layout._clear(feature.sill,10.,plan.walls,plan.rocks)
					continue
				wall_features = wall_features and feature.kind in ["entry","exit","torch"]
				var wall: Rect2 = plan.walls[feature.wall]
				wall_features = wall_features and is_equal_approx(feature.sill.y,wall.end.y) and feature.position.y > wall.end.y
			if depth == 0:
				populations[plan.theme] = true
				signatures[str(plan.walls)] = true
				var routes := Layout.route_grid(plan, plan.route_alternates[0])
				alternate = alternate or not routes.get_id_path(Layout.cell_at(plan.entry), Layout.cell_at(plan.exit)).is_empty()
	var edge := Rect2(-100,-20,200,20)
	var joins := [Rect2(-80,-10,50,40),Rect2(-60,0,60,30),Rect2(5,0,20,20),Rect2(100,0,20,20)]
	var expected := [Vector2(-100,-80),Vector2(0,5),Vector2(25,100)]
	check(Floor.exposed_runs(edge,joins)==expected,"overlapping joins preserve a narrow gap and a corner touch")
	joins.reverse()
	check(Floor.exposed_runs(edge,joins)==expected,"wall exposure is independent of neighbour order")
	check(exposure_ok,"south edge visibility matches collision occupancy across all generated layouts")
	check(arches_ok,"arches span the generated passages without covering wall footprints")
	check(valid, "48 layouts pass route, obstacle and spawn-clearance validation")
	check(existing_seeds, "wall features preserve original geometry, foes and caches for tested seeds")
	check(wall_features, "only stairs and torches attach to masonry, candles and braziers have clear ground")
	check(deterministic, "generated geometry, spawns and loot reproduce for the same seed")
	check(signatures.size() == 12 and populations.size() == 3, "seeds vary geometry and monastery populations")
	check(alternate, "at least one seed retains a route after an alternate door is blocked")

func _walk(game, target: Vector2) -> bool:
	var grid: AStarGrid2D = game.player_grid()
	var path := grid.get_point_path(game._cell(game.player,grid),game._cell(target,grid))
	if path.is_empty():
		return false
	for point in path:
		var steps := 0
		while game.player.distance_to(point) > 2.8 and steps < 40:
			game._knight(1. / 60., game.player.direction_to(point), false)
			steps += 1
		if steps == 40:
			return false
	return game.player.distance_to(target) < 30.

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)

func _test() -> void:
	var args := OS.get_cmdline_user_args()
	if "generate" in args:
		_generation()
		quit(failures)
		return
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow = current_scene
	flow.open_destination("expedition")
	var demo = flow.active
	flow.tuning.values.godmode=false
	demo.store.directory = DIRECTORY
	var slot := 2
	if "resume" in args:
		demo._resume_slot(slot)
		await process_frame
		check(demo.run.location == "floor" and demo.run.depth == 0, "fresh process resumes the saved floor")
		check(demo.stage.floor_state.broken.size() == 1 and demo.stage.floor_state.opened.size() == 1, "destroyed rubble and opened cache survive process restart")
		check(demo.stage.enemies.size() + 1 == demo.stage.plan.enemies.size(), "killed enemy does not respawn")
		check(demo.stage.floor_state.lit_fixtures.size() == 1, "lit fixture survives process restart")
		demo.stage.hp = 0
		demo._process(0.)
		var dead_run:Dictionary=demo.run.duplicate(true)
		demo.death_exit_button.pressed.emit()
		check(demo.store.load_slot(slot).is_empty(), "explicit death exit removes the suspended slot")
		check(demo.store.codex().filter(func(entry): return entry.id == dead_run.id).size() == 1, "explicit death exit records exactly one Codex outcome")
		var unrelated: Dictionary = demo.store.new_run(3, 73, {"name": "Martin"})
		demo.store.save_run(unrelated)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(demo.store.directory.path_join("run_3.cfg")))
		check(demo.store.load_slot(3).is_empty() and not demo.store.codex().any(func(entry): return entry.id == unrelated.id), "external save deletion leaves no Codex outcome")
		demo.store.record_death(dead_run)
		check(demo.store.codex().filter(func(entry): return entry.id == dead_run.id).size() == 1, "death recording is idempotent")
		quit(failures)
		return
	demo._choose_knight(slot)
	check(is_instance_valid(demo.stage) and demo.stage.expedition_setup and demo.dialog == null, "selecting a new slot opens Character Creator immediately")
	demo.stage.seed_override = "42"
	demo.stage._name_edit.text = "Martin"
	demo.stage._confirm({})
	await process_frame
	await process_frame
	demo.stage.skip_button.pressed.emit()
	await process_frame
	await process_frame
	check(demo.run.location == "town" and demo.run.seed == 42 and demo.run.profile.name == "Martin", "start a seeded expedition with the selected knight")
	check(demo.inventory.torch_count()==1 and demo.inventory.body.outer=="plain_surcoat" and demo.inventory.gold==10 and demo.run.food==1, "start with the new plain surcoat, one torch, one ration and ten gold")
	demo.inventory.award_gold(10) # Dedicated shopping fixture.
	check(demo.buy_supply("food") and demo.buy_supply("torch") and demo.buy_supply("fuel") and demo.buy_supply("fuel"), "purchase food, torch and fuel")
	check(demo.inventory.gold == 9 and demo.inventory.torch_count()==2, "shop charges the correct provision prices")
	check(not demo.hud.visible and not demo.stage.show_instructions, "map and readout help start hidden")
	press(KEY_F3)
	check(demo.hud.visible and demo.stage.show_instructions, "F3 enables the map and player readouts")
	press(KEY_F3)
	demo._show_supplies()
	press(KEY_E)
	var backpack = flow.equipment.backpack_area.get_child(0).get_child(0)
	var cells: Array = backpack.get_children()
	check(flow.equipment.visible and cells.any(func(cell): return cell.item_id == "torch" and cell.quantity == 2)
		and cells.any(func(cell): return cell.item_id == "food" and cell.quantity == 2)
		and cells.any(func(cell): return cell.item_id == "fuel" and cell.quantity == 2),
		"Provisioner purchases are visible as backpack stacks")
	press(KEY_E)
	demo._leave_supplies()
	demo._travel("shop")
	check(demo.armorer_buttons["reinforced_helm"].text == "5 gold", "Armorer labels use readable prices")
	demo.armorer_buttons["reinforced_helm"].pressed.emit()
	press(KEY_E)
	backpack = flow.equipment.backpack_area.get_child(0).get_child(0)
	check(backpack.get_children().any(func(cell): return cell.item_id == "reinforced_helm"), "Armorer purchase appears in expedition equipment")
	press(KEY_E)
	demo._travel("town")
	demo.stage.player = Vector2(382, 505)
	demo.stage._enter_landmark(demo.stage.landmarks[3])
	await process_frame
	await process_frame
	demo.stage.player = demo.stage.landmarks[0].position
	demo.stage._process(0.)
	# The original fixture-count/save round-trip specifically uses a legacy floor.
	demo._state(0).dungeon_lights_camps_v1=false
	demo.stage._enter_landmark(demo.stage.landmarks[0])
	await process_frame
	await process_frame
	var approach_ok:bool=demo.run.location=="monastery" and not demo._in_floor()
	if approach_ok:
		demo.stage.player=demo.stage.landmarks[0].position
		demo.stage._enter_landmark(demo.stage.landmarks[0])
		await process_frame
		await process_frame
	var load_deadline:=Time.get_ticks_msec()+60000
	while demo.loading_floor and Time.get_ticks_msec()<load_deadline:
		await process_frame
	check(approach_ok and demo.run.location=="floor" and demo.run.depth==0 and demo.dialog==null,"Embark enters monastery, and its entrance descends to floor 1")
	demo._interact()
	check(demo.run.location=="monastery" and demo.stage.player==demo.stage.landmarks[0].position,"Ascending from floor 1 returns to the monastery doorway")
	demo._travel("dungeon_entry")
	await process_frame
	var dungeon = demo.stage
	check(_walk(dungeon, dungeon.plan.exit) and dungeon.enemies.all(func(foe): return foe.hp == foe.max_hp), "knight movement follows a connected route without attacking")
	check(dungeon.rocks.size() == 11 and dungeon.walls.size() == 15 and not dungeon.has_regent, "generated floor supplies registered shader footprints")
	press(KEY_E)
	check(flow.equipment.visible and not flow.equipment.view_only,
		"Alert inventory can be edited")
	press(KEY_E)
	_clearance(dungeon)
	var gate: Dictionary = dungeon.plan.gates[0]
	var old_player: Vector2 = dungeon.player
	var gate_normal:Vector2=Layout.gate_normal(gate)
	dungeon.player = gate.sill+gate_normal*14.
	check(dungeon.in_sight(gate.sill+gate_normal) and not dungeon.in_sight(gate.sill-gate_normal*40.),
		"the gate blocks the view beyond its threshold")
	dungeon.player = old_player
	var fixture: Dictionary = dungeon.plan.fixtures[0]
	check(dungeon.light.get_shader_parameter("fixture_count") == 0 and not demo.inventory.has_torch_equipped(),
		"fixtures start unlit and the player carries no lit wick")
	check(demo.light_fixture(fixture) and demo.run.fuel == 2 and dungeon.floor_state.lit_fixtures.has(fixture.id),
		"ordinary dungeon fixture can be lit by touch without consuming fuel")
	check(demo.inventory.move("torch", "left_arm") and demo.inventory.has_torch_equipped()
		and demo.inventory.move("torch", "right_arm") and demo.inventory.body.left_arm=="sword"
		and demo.inventory.move("torch", "left_arm") and demo.inventory.body.right_arm=="sword",
		"the torch equips in either hand with the sword, swapping both hands atomically")
	dungeon.direction = Vector2.RIGHT
	dungeon._knight(1. / 60., Vector2.ZERO, true)
	var attacker = dungeon.enemies[0]
	var old_pos: Vector2 = attacker.pos
	attacker.pos = dungeon.player + Vector2(30., 0.)
	var health: int = dungeon.hp
	var shield: float = dungeon.barrier
	check(dungeon.guard and dungeon.guard_runs() == dungeon.weak_guard_runs and not dungeon.shield_pose(), "sword and torch use a smaller reticle without a shield pose")
	# Current generated upper-floor bandits have weapon-specific base force.
	# Independently calculate the expected 25% leakage from that base.
	var leakage:=roundi(dungeon._enemy_attack_damage(attacker)*.25*demo.inventory.damage_multiplier())
	dungeon._receive(attacker)
	check(dungeon.hp == health-leakage and not dungeon.guard and dungeon.shield_lock > 4.9 and dungeon.barrier == shield,
		"the weak guard absorbs 75% once and enters recovery without damaging the stored shield")
	dungeon._knight(1. / 60., Vector2.ZERO, true)
	check(not dungeon.guard, "holding guard cannot reset single-block recovery")
	attacker.pos = old_pos
	check(demo.run.fuel == 2 and dungeon.floor_state.lit_fixtures.has(fixture.id) and dungeon.floor_state.lit_fixtures.size()==1,
		"equipping the torch leaves the tactile-lit fixture intact without consuming fuel")
	var cache: Dictionary = dungeon.plan.containers[0]
	check(demo.open_cache(cache) and not demo.open_cache(cache), "a cache pays once")
	var rubble: Dictionary = dungeon.plan.breakables[0]
	dungeon.break_rubble(rubble)
	check(dungeon.rocks[rubble.index].z == 0. and dungeon.floor_state.broken.has(rubble.id), "breakable rubble removes collision and light blocker")
	var enemy = dungeon.enemies[0]
	enemy.hp = 0.
	dungeon.player = dungeon.plan.exit
	demo._interact()
	await process_frame
	check(demo.run.depth == 1 and not demo.run.floors[0].anchor, "occupied stairs work without clearing or awarding an anchor")
	for foe in demo.stage.enemies: foe.hp=0.
	demo._update_floor_status()
	check(demo.stage.is_calm() and demo.stage.floor_state.anchor, "cleared second floor unlocks a Calm anchor")
	check(demo.light_camp() and demo.eat() and demo.run.fuel >= 2, "torch lights camp and food supports recovery")
	demo.stage.hp = 34
	var before: float = demo.run.minutes
	demo.sleep_until_dawn()
	check(demo.stage.hp == 100 and demo.run.minutes == (floorf(before/1440.)+1.)*1440.+480., "sleep restores health and reaches 08:00 the following day")
	demo._return_to_town()
	check(demo.run.location == "town" and demo.buy_supply("fuel"), "town return and restock work")
	demo._enter_floor(1, "camp")
	check(demo.stage.player == demo.stage.plan.camp and demo.stage.floor_state.fire, "anchor returns to the saved campfire")
	for step in range(1,Layout.BOSS_FLOOR):
		demo.stage.player=demo.stage.plan.exit
		demo._interact()
	check(demo.run.depth==Layout.BOSS_FLOOR and not demo.run.finished and demo.run.max_depth==Layout.BOSS_FLOOR+1,"All nine ordinary floors descend without requiring a clear")
	demo.stage.player=demo.stage.plan.exit
	demo._interact()
	check(not demo.run.finished and not demo.stage.exit_unlocked(),"The terminal gate stays locked while the Basilisk lives")
	demo.stage.boss_actor().hp=0.
	demo.stage.snapshot()
	demo._interact()
	check(not demo.run.finished and demo.run.depth==Layout.BOSS_TWO_FLOOR,"Only persisted Basilisk defeat permits entry to Boss-2")
	demo.stage.player=demo.stage.plan.exit
	demo.stage.boss_actor().hp=0.
	demo.stage.snapshot()
	demo._interact()
	check(demo.run.finished and demo.stage.exit_unlocked(),"Only persisted Chieftain defeat completes the final descent")
	demo._enter_floor(0)
	check(demo.stage.floor_state.broken.has(rubble.id) and demo.stage.floor_state.opened.has(cache.id) and demo.stage.enemies.size() + 1 == demo.stage.plan.enemies.size(), "revisited floor restores kills, opened caches and destruction")
	var run_id: String = demo.run.id
	demo.escape()
	demo._open_settings(false)
	var picker:OptionButton=flow.tuning.cycle_picker
	check(picker.visible and picker.get_selected_id()==int(demo.run.cycle_seconds),"Admin cycle reflects current run")
	picker.item_selected.emit(picker.get_item_index(120))
	check(demo.run.cycle_seconds==120.,"Admin cycle updates run")
	flow.tuning.close_settings()
	for control in demo.content.get_children():
		if control is Button and control.text == "Save and quit":
			control.pressed.emit()
			break
	check(demo.run.is_empty() and demo.store.load_slot(slot).id == run_id, "Save and quit writes a resumable save")
	quit(failures)
