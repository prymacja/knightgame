extends SceneTree

var failures := 0

func check(condition: bool, description: String) -> void:
	print("PASS " if condition else "FAIL ", description)
	if not condition:
		failures += 1

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow = current_scene
	if not is_instance_valid(flow):
		quit(1)
		return
	check(flow.active == null and flow.tuning.visible and flow.tuning.tabs.current_tab == 3,
		"startup shows Navigation without loading the dungeon")
	flow.tuning.navigate.emit("dungeon")
	await process_frame
	await process_frame
	var dungeon = flow.active
	check(flow.destination == "dungeon" and dungeon.enemies.size() == 2, "Navigation starts the demo dungeon")
	dungeon.pause_game()
	flow.tuning.show_pause()
	check(flow.tuning.pause_page.visible and not flow.tuning.settings_page.visible, "Pause opens the standard menu")
	flow.tuning.show_settings()
	check(flow.tuning.tabs.get_tab_count() == 4, "Settings has four tabs")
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
	dungeon._sweep()
	check(enemy.hp <= 0. and inventory.gold == 5, "A dungeon kill awards gold")
	dungeon.set_limitless(true)
	dungeon.phase = dungeon.Phase.FIGHT
	dungeon.wave = 2
	dungeon.enemies.clear()
	dungeon._physics_process(1. / 60.)
	check(dungeon.wave == 3 and dungeon.enemies.size() == 4 and dungeon.enemies[0].max_hp > 7.,
		"Limitless immediately starts a harder wave")

	flow.open_destination("world")
	var world = flow.active
	world._ask(world.landmarks[0])
	world._confirm()
	await process_frame
	await process_frame
	check(flow.destination == "dungeon", "Embark opens the demo dungeon")
	check(flow.active.inventory == inventory and inventory.gold == 5, "A new stage uses the same inventory and gold")
	flow.open_destination("world")
	world = flow.active
	world._ask(world.landmarks[1])
	world._confirm()
	await process_frame
	await process_frame
	check(flow.destination == "town", "Enter town opens the town map")
	var town = flow.active
	town._ask(town.landmarks[0])
	town._confirm()
	await process_frame
	await process_frame
	check(flow.destination == "shop", "The Armorer opens the shop")
	flow.active.buy_buttons["reinforced_helm"].pressed.emit()
	check(inventory.gold == 0 and "reinforced_helm" in inventory.backpack, "A shop purchase spends kill gold and fills the backpack")
	var equipment_key := InputEventKey.new()
	equipment_key.physical_keycode = KEY_E
	equipment_key.pressed = true
	root.push_input(equipment_key)
	check(flow.equipment.visible and not flow.active.can_process(), "E opens equipment and suspends the shop")
	flow.equipment.close()
	check(not flow.equipment.visible and flow.active.can_process(), "Closing equipment resumes the shop")
	flow.open_destination("creator")
	flow.active.character_confirmed.emit({"name": "John"})
	check(flow.character_profile.get("name") == "John", "Character selection reaches the session")
	flow.active.back_requested.emit()
	await process_frame
	await process_frame
	check(flow.active == null and flow.tuning.tabs.current_tab == 3, "Creator returns to Navigation")
	quit(failures)
