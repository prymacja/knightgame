extends SceneTree

var failures := 0

func check(condition: bool, description: String) -> void:
	print("PASS " if condition else "FAIL ", description)
	if not condition:
		failures += 1

# The headless fixed-fps runner can advance hundreds of simulation frames
# while a real worker thread is still generating. Wait for wall-clock time.
func _wait_for_floor(demo) -> bool:
	var deadline:=Time.get_ticks_msec()+10000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:
		await process_frame
	return not demo.loading_floor and demo._in_floor()

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow = current_scene
	if not is_instance_valid(flow):
		quit(1)
		return
	var launcher: Array = flow.tuning.main_page.get_children()
	check(flow.active == null and flow.tuning.main_page.visible
		and launcher.map(func(button): return button.text) == ["Play", "Codex", "Settings"],
		"startup offers Play, Codex and Settings only")
	launcher[2].pressed.emit()
	check(flow.tuning.settings_page.visible and flow.tuning.tabs.is_tab_hidden(flow.tuning.teleport_tab),
		"startup Settings has no run teleport")
	flow.tuning.tabs.current_tab = flow.tuning.style_tab
	flow.tuning.style_buttons["Darkwood"].pressed.emit()
	check(flow.tuning.values.style=="Darkwood" and flow.tuning.style_buttons.size()==11,
		"Style offers Default and ten dungeon previews")
	flow.tuning.escape()
	check(flow.tuning.main_page.visible, "settings Back returns to the launcher")
	flow.open_destination("dungeon") # Developer-only retained combat test fixture.
	await process_frame
	await process_frame
	var dungeon = flow.active
	check(flow.destination == "dungeon" and dungeon.enemies.size() == 2, "Dungeon Demo starts the curated arena")
	dungeon._sync_style()
	check(dungeon.arena_style=="Darkwood","launcher style reaches Dungeon Demo")
	dungeon.pause_game()
	flow.tuning.show_pause()
	check(flow.tuning.pause_page.visible and not flow.tuning.settings_page.visible, "Pause opens the standard menu")
	flow.tuning.show_settings()
	check(not flow.tuning.tabs.is_tab_hidden(flow.tuning.teleport_tab) and not flow.tuning.expedition_navigation_controls[0].visible, "Dungeon Demo Navigation offers only the enemy spawner")
	await process_frame
	await process_frame
	var tab_rect: Rect2 = flow.tuning.tabs.get_global_rect()
	for tab in [1, 2, flow.tuning.style_tab]:
		flow.tuning.tabs.current_tab = tab
		await process_frame
		await process_frame
		check(flow.tuning.tabs.get_global_rect() == tab_rect, "Settings tab %d keeps the tab strip in place" % tab)
	flow.tuning.escape()
	check(flow.tuning.pause_page.visible and dungeon.paused, "Back returns to Pause")
	flow.tuning.escape()
	check(not dungeon.paused, "Continue resumes the dungeon")

	var inventory = flow.inventory
	inventory.move("sword", "backpack")
	inventory.move("shield", "backpack")
	dungeon.attack_queue = 1.
	dungeon._knight(1. / 60., Vector2.ZERO, true)
	check(dungeon.swing == 0. and not dungeon.guard, "Unequipped weapons prevent attacks and guard")
	inventory.move("sword", "right_arm")
	inventory.move("shield", "left_arm")
	inventory.move("helmet", "backpack")
	inventory.move("chestplate", "backpack")
	dungeon.settings.godmode = false
	var enemy = dungeon.enemies[0]
	enemy.pos = dungeon.player + Vector2(32., 0.)
	dungeon.guard = false
	dungeon._receive(enemy)
	check(dungeon.hp == 76, "Missing armor increases incoming damage")
	dungeon.direction = Vector2.RIGHT
	dungeon.cut = dungeon.Cut.THRUST
	dungeon.swing_id += 1
	enemy.hp = 1.
	dungeon.swing = .06
	dungeon._knight(1. / 60., Vector2.ZERO, false)
	check(enemy.hp <= 0. and inventory.gold == 5, "An enemy entering the fading thrust takes damage and awards gold")
	dungeon._knight(1. / 60., Vector2.ZERO, false)
	check(inventory.gold == 5, "The lingering trail awards kill gold only once")
	dungeon.set_limitless(true)
	dungeon.phase = dungeon.Phase.FIGHT
	dungeon.wave = 2
	dungeon.enemies.clear()
	dungeon._physics_process(1. / 60.)
	check(dungeon.wave == 3 and dungeon.enemies.size() == 4 and dungeon.enemies[0].max_hp > 7.,
		"Limitless immediately starts a harder wave")

	dungeon.pause_game()
	flow.tuning.show_pause()
	flow.tuning.dungeon_exit_button.pressed.emit()
	await process_frame
	await process_frame
	check(flow.active == null and flow.tuning.main_page.visible, "Dungeon Demo returns to the launcher")

	flow.tuning.codex_store.directory="user://launcher-regression-"+str(Time.get_ticks_usec())
	launcher[0].pressed.emit()
	await process_frame
	await process_frame
	var shell=flow.play_slots
	check(is_instance_valid(shell) and flow.active==null,"Game Demo opens the saved run slots")
	if not is_instance_valid(shell):quit(failures+1);return
	shell.choices[0].pressed.emit()
	var deadline:=Time.get_ticks_msec()+60000
	while not is_instance_valid(flow.active) and Time.get_ticks_msec()<deadline:await process_frame
	var demo=flow.active
	if not is_instance_valid(demo):quit(failures+1);return
	flow.tuning.values.godmode=false
	demo.seed_text = "42"
	demo._start_run()
	var run_id: String = demo.run.id
	check(demo.inventory != inventory and demo.inventory.gold == 10 and demo.inventory.body.head == "nasal",
		"the Game Demo begins with its own inventory and gold")
	demo.pause_stage()
	demo._open_settings(true)
	check(flow.tuning.tabs.current_tab == flow.tuning.teleport_tab
		and not flow.tuning.tabs.is_tab_hidden(flow.tuning.teleport_tab), "Navigation is available in an active Game Demo")
	flow.tuning.navigate.emit("floor:2")
	await process_frame
	await process_frame
	if not await _wait_for_floor(demo):
		check(false,"Navigation floor load completed within ten real seconds")
		quit(failures)
		return
	check(demo.run.depth == 1 and demo.run.id == run_id and not flow.tuning.visible, "Navigation teleports to Floor 2 in the current run")
	demo.stage._sync_style()
	check(not flow.tuning.tabs.is_tab_hidden(flow.tuning.style_tab) and demo.stage.arena_style=="Darkwood" and flow.tuning.tabs.get_tab_title(flow.tuning.style_tab)=="Visuals",
		"Play applies the selected style from Visuals")
	var past_position: Vector2 = demo.stage.player + Vector2(23., 0.)
	demo.stage.player = past_position
	demo.stage.hp = 63
	demo.inventory.award_gold(9)
	flow.tuning.navigate.emit("shop")
	await process_frame
	await process_frame
	check(demo.stage.mode == "town" and demo.surface_service=="armorer" and demo.inventory.gold == 19, "Navigation opens the Armorer with current run gold")
	demo.armorer_buttons["reinforced_helm"].pressed.emit()
	flow.tuning.navigate.emit("floor:2")
	await process_frame
	await process_frame
	if not await _wait_for_floor(demo):
		check(false,"Navigation floor load completed within ten real seconds")
		quit(failures)
		return
	check(demo.stage.player == past_position and demo.stage.hp == 63 and "reinforced_helm" in demo.inventory.backpack,
		"teleporting back preserves floor position, health and purchases")

	flow.tuning.navigate.emit("creator")
	await process_frame
	await process_frame
	demo.stage._name_edit.text = "Aldred"
	demo.stage._refresh_name()
	check(demo.stage._identity_title.text.begins_with("Sir Aldred "), "the Creator shows the live name")
	demo.stage.character_confirmed.emit({"name": "John"})
	await process_frame
	await process_frame
	check(demo.run.profile.name == "John" and demo.run.id == run_id and demo.stage.player == past_position,
		"teleported Creator updates the current run and returns to the same floor")
	for target in ["world", "town", "supplies", "tavern"]:
		flow.tuning.navigate.emit(target)
		await process_frame
		await process_frame
		check(demo.run.location == ("world" if target == "world" else "town") and demo.run.id == run_id,
			"Navigation opens " + target + " in the current run")
	quit(failures)
