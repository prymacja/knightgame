extends SceneTree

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

func _generation() -> void:
	var valid := true
	var deterministic := true
	var alternate := false
	var populations := {}
	var signatures := {}
	for seed_value in [0, 1, 2, 3, 5, 11, 42, 1337, 8192, -15, 2147483647, -2147483648]:
		for depth in Layout.FLOOR_COUNT:
			var plan := Layout.generate(seed_value, depth)
			if plan.is_empty():
				valid = false
				print("Invalid seed ", seed_value, " depth ", depth)
				continue
			deterministic = deterministic and plan == Layout.generate(seed_value, depth)
			if depth == 0:
				populations[plan.theme] = true
				signatures[str(plan.walls)] = true
				var routes := Layout.route_grid(plan, plan.route_alternates[0])
				alternate = alternate or not routes.get_id_path(Layout.cell_at(plan.entry), Layout.cell_at(plan.exit)).is_empty()
	check(valid, "48 layouts pass route, obstacle and spawn-clearance validation")
	check(deterministic, "generated geometry, spawns and loot reproduce for the same seed")
	check(signatures.size() == 12 and populations.size() == 3, "seeds vary geometry and monastery populations")
	check(alternate, "at least one seed retains a route after an alternate door is blocked")

func _walk(game, target: Vector2) -> bool:
	var grid := Layout.route_grid(game.plan)
	var path := grid.get_point_path(Layout.cell_at(game.player), Layout.cell_at(target))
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
	demo.store.directory = DIRECTORY
	var slot := 2
	if "resume" in args:
		demo._resume_slot(slot)
		await process_frame
		check(demo.run.location == "floor" and demo.run.depth == 0, "fresh process resumes the saved floor")
		check(demo.stage.floor_state.broken.size() == 1 and demo.stage.floor_state.opened.size() == 1, "destroyed rubble and opened cache survive process restart")
		check(demo.stage.enemies.size() + 1 == demo.stage.plan.enemies.size(), "killed enemy does not respawn")
		demo.stage.hp = 0
		demo._process(0.)
		check(demo.store.load_slot(slot).is_empty(), "death removes the suspended slot")
		check(demo.store.codex().filter(func(entry): return entry.id == demo.run.id).size() == 1, "death records exactly one Codex outcome")
		var unrelated: Dictionary = demo.store.new_run(3, 73, {"name": "Martin"})
		demo.store.save_run(unrelated)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(demo.store.directory.path_join("run_3.cfg")))
		check(demo.store.load_slot(3).is_empty() and not demo.store.codex().any(func(entry): return entry.id == unrelated.id), "external save deletion leaves no Codex outcome")
		demo._record_death()
		check(demo.store.codex().filter(func(entry): return entry.id == demo.run.id).size() == 1, "death recording is idempotent")
		quit(failures)
		return
	demo._choose_knight(slot)
	demo.selected_profile = {"name": "Martin", "cognomen": "The Quiet"}
	demo.seed_text = "42"
	demo._start_run()
	check(demo.run.location == "town" and demo.run.seed == 42 and demo.run.profile.name == "Martin", "start a seeded expedition with the selected knight")
	check(demo.buy_supply("food") and demo.buy_supply("torch") and demo.buy_supply("fuel") and demo.buy_supply("fuel"), "purchase food, torch and fuel")
	check(demo.inventory.gold == 9 and not demo.buy_supply("torch"), "shop charges prices and keeps one torch")
	demo.stage.player = Vector2(382, 505)
	demo.stage._ask(demo.stage.landmarks[3])
	demo.stage._confirm()
	await process_frame
	await process_frame
	demo.stage.player = Vector2(2410, 336)
	demo.stage._process(0.)
	demo.stage._ask(demo.stage.landmarks[0])
	demo.stage._confirm()
	await process_frame
	await process_frame
	check(demo.run.location == "world" and is_instance_valid(demo.dialog), "fixed world map opens the expedition gate")
	demo._enter_floor(0)
	await process_frame
	var dungeon = demo.stage
	check(_walk(dungeon, dungeon.plan.exit) and dungeon.enemies.all(func(foe): return foe.hp == foe.max_hp), "knight movement follows a connected route without attacking")
	check(dungeon.rocks.size() == 11 and dungeon.walls.size() == 15 and not dungeon.has_regent, "generated floor supplies registered shader footprints")
	check(demo.light_torch() and demo.run.burn > 0. and demo.run.fuel == 1, "torch consumes fuel")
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
	check(demo.stage.is_calm() and demo.stage.floor_state.anchor, "visited safe storage floor unlocks a Calm anchor")
	check(demo.light_camp() and demo.eat() and demo.run.fuel == 0, "camp and meal consume supplies")
	demo.stage.hp = 34
	var before: float = demo.run.minutes
	demo.sleep_until_dawn()
	check(demo.stage.hp == 100 and demo.run.minutes > before and fmod(demo.run.minutes, 1440.) == Store.START_TIME, "sleep restores health and reaches dawn")
	demo._return_to_town()
	check(demo.run.location == "town" and demo.buy_supply("fuel"), "town return and restock work")
	demo._enter_floor(1, "camp")
	check(demo.stage.player == demo.stage.plan.camp and demo.stage.floor_state.fire, "anchor returns to the saved campfire")
	demo.stage.player = demo.stage.plan.exit
	demo._interact()
	demo.stage.player = demo.stage.plan.exit
	demo._interact()
	demo.stage.player = demo.stage.plan.exit
	demo._interact()
	check(demo.run.depth == 3 and demo.run.finished and demo.run.max_depth == 4, "all four floors are traversable without clearing every floor")
	demo._enter_floor(0)
	check(demo.stage.floor_state.broken.has(rubble.id) and demo.stage.floor_state.opened.has(cache.id) and demo.stage.enemies.size() + 1 == demo.stage.plan.enemies.size(), "revisited floor restores kills, opened caches and destruction")
	var run_id: String = demo.run.id
	demo.escape()
	for control in demo.content.get_children():
		if control is Button and control.text == "Suspend and Return":
			control.pressed.emit()
			break
	check(demo.run.is_empty() and demo.store.load_slot(slot).id == run_id, "Suspend and Return writes a resumable save")
	quit(failures)
