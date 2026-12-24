extends SceneTree

const Store = preload("res://expedition/run_store.gd")
const Gear = preload("res://equipment_data.gd")
var checks := 0
var failures := 0

func check(ok: bool, words: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(words)

func frames() -> void:
	await process_frame
	await process_frame

func point(node: Control) -> Vector2:
	return node.get_global_transform_with_canvas() * (node.size * 0.5)

func click(at: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.position = at
	press.global_position = at
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or "--preview" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(OS.get_environment("TEMP").path_join("item-spawner-quantity-" + name + ".png"))

func motion(at: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event, true)

func drag_out(cell: Control, at: Vector2) -> void:
	var start := point(cell)
	motion(start)
	var press := InputEventMouseButton.new()
	press.position = start
	press.global_position = start
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	motion(at, true)
	var release := press.duplicate() as InputEventMouseButton
	release.position = at
	release.global_position = at
	release.pressed = false
	root.push_input(release, true)

func ctrl(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_CTRL
	event.physical_keycode = KEY_CTRL
	event.pressed = pressed
	event.ctrl_pressed = pressed
	event.location = KEY_LOCATION_LEFT
	root.push_input(event, true)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow = current_scene
	flow.open_destination("expedition")
	await frames()
	var demo = flow.active
	demo.store.directory = "user://item-spawner-quantity-" + str(Time.get_ticks_usec())
	demo.seed_text = "42"
	demo._start_run()
	await frames()
	demo.inventory.add_gear_copy("mace",2)
	check(demo.can_spawn_item("mace",1), "An existing physical spare still allows one more unique item per click")
	demo.pause_stage()
	demo._open_settings(true)
	var tuning = flow.tuning
	tuning.open_item_spawner()
	await frames()
	await capture("spawner")
	var gold_before: int = demo.inventory.gold
	var gold_cell: Button = tuning.spawn_cells.gold
	ctrl(true)
	await process_frame
	click(point(gold_cell))
	await frames()
	ctrl(false)
	check(demo.inventory.gold == gold_before + 10, "Ctrl-click grants ten gold in one spawner click")
	var amber_before: int = demo.inventory.material_count("amber")
	var amber_cell: Button = tuning.spawn_cells.amber
	var spawner_scroll: ScrollContainer = amber_cell.get_parent().get_parent()
	spawner_scroll.ensure_control_visible(amber_cell)
	await frames()
	ctrl(true)
	await process_frame
	click(point(amber_cell))
	await frames()
	ctrl(false)
	check(demo.inventory.material_count("amber") == amber_before + 10, "Ctrl-click grants ten material units in one spawner click")
	var axes_before: int = demo.inventory.gear_copy_count("halberd")
	var halberd_cell: Button = tuning.spawn_cells.halberd
	spawner_scroll = halberd_cell.get_parent().get_parent()
	spawner_scroll.ensure_control_visible(halberd_cell)
	await frames()
	ctrl(true)
	await process_frame
	click(point(halberd_cell))
	await frames()
	ctrl(false)
	check(demo.inventory.gear_copy_count("halberd") == axes_before + 1 and not halberd_cell.disabled, "Ctrl-click adds one unique item and leaves its spawner cell available")
	ctrl(true)
	await process_frame
	click(point(halberd_cell))
	await frames()
	ctrl(false)
	check(demo.inventory.gear_copy_count("halberd")==axes_before+2 and not halberd_cell.disabled, "A second Ctrl-click adds one more physical copy, not ten")
	check(not demo.spawn_item("halberd",10) and demo.spawn_item("halberd",1) and demo.inventory.gear_copy_count("halberd")==axes_before+3, "Direct spawner rejects non-stack bulk but accepts another single unique item")
	var gold_scroll: ScrollContainer = gold_cell.get_parent().get_parent()
	gold_scroll.ensure_control_visible(gold_cell)
	await frames()
	click(point(gold_cell))
	await frames()
	check(demo.inventory.gold == gold_before + 11, "Unmodified click retains the single-unit grant")
	demo.inventory.gold = Gear.MAX_STACK-5
	ctrl(true)
	await process_frame
	check(not gold_cell.disabled and demo.can_spawn_item("gold",10), "Gold remains available above the generic item-stack limit")
	ctrl(false)
	check(not gold_cell.disabled, "Releasing Ctrl restores the available single-unit grant")
	demo.inventory.gold = Gear.MAX_STACK
	tuning._update_spawn_cells()
	check(not gold_cell.disabled and gold_cell.modulate.is_equal_approx(Color.WHITE), "Gold never inherits the item-stack grey-out")
	demo.inventory.materials["amber"] = Gear.MAX_STACK
	demo.inventory.sync_materials()
	tuning._update_spawn_cells()
	check(amber_cell.disabled and amber_cell.modulate.is_equal_approx(Color("777777")), "A capped material stack greys out its spawner cell")
	await capture("spawner_limited")
	demo.inventory.gold = gold_before + 11
	demo.inventory.materials["amber"] = amber_before + 10
	demo.inventory.sync_materials()
	tuning._update_spawn_cells()
	tuning.hide()
	flow.equipment.open(demo.inventory, false, demo.supplies(), {"counts":demo.supplies,"surface_discard":demo.discard_surface_inventory_item})
	await frames()
	var panel = flow.equipment
	var last_accessory
	for cell in panel.grid_cells:
		if cell.destination == "accessories" and cell.slot_index == 13:
			last_accessory = cell
	check(is_instance_valid(last_accessory), "Last accessory slot exists")
	if is_instance_valid(last_accessory):
		var slot_right: float = last_accessory.get_global_rect().end.x
		demo.inventory.gold = 10000
		panel._refresh()
		await frames()
		var font: Font = panel.gold_label.get_theme_font("font")
		var font_size: int = panel.gold_label.get_theme_font_size("font_size")
		var five_digit_width: float = font.get_string_size(panel.gold_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var five_digit_right: float = panel.gold_label.get_global_rect().end.x
		demo.inventory.gold = 100000
		panel._refresh()
		await frames()
		var six_digit_width: float = font.get_string_size(panel.gold_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var six_digit_right: float = panel.gold_label.get_global_rect().end.x
		check(is_equal_approx(five_digit_right, slot_right) and is_equal_approx(six_digit_right, slot_right), "Gold amount right edge aligns with the last accessory slot")
		check(six_digit_width > five_digit_width, "Longer gold amounts expand left from the fixed right edge")
		await capture("equipment")
		var halberd_copy: Control
		for cell in panel.grid_cells:
			if cell.item_id == "halberd":
				halberd_copy = cell
				break
		var before_halberds: int = demo.inventory.gear_copy_count("halberd")
		if is_instance_valid(halberd_copy):
			var backpack: ScrollContainer = halberd_copy.get_parent().get_parent()
			backpack.ensure_control_visible(halberd_copy)
			await frames()
			var outside := Vector2(panel.window.get_global_rect().end.x + 18.0, panel.window.get_global_rect().get_center().y)
			drag_out(halberd_copy, outside)
			await frames()
		check(before_halberds>0 and demo.inventory.gear_copy_count("halberd")==before_halberds-1, "Dragging one unique item outside Equipment on Town Map deletes only that copy")
	panel.hide()
	for pair in [["world", "amber"], ["village", "bandage"]]:
		demo.resume_stage()
		demo._open_surface(pair[0])
		demo.inventory.add_to_backpack(pair[1])
		demo.pause_stage()
		flow.equipment.open(demo.inventory, false, demo.supplies(), {"counts":demo.supplies,"surface_discard":demo.discard_surface_inventory_item})
		await frames()
		var item_cell: Control
		for cell in flow.equipment.grid_cells:
			if cell.item_id == pair[1]:
				item_cell = cell
				break
		var before_count: int = demo.inventory.material_count(pair[1])
		if is_instance_valid(item_cell):
			var outside := Vector2(flow.equipment.window.get_global_rect().end.x + 18.0, flow.equipment.window.get_global_rect().get_center().y)
			drag_out(item_cell, outside)
			await frames()
		check(before_count > 0 and demo.inventory.material_count(pair[1]) == 0, "Dragging a material outside Equipment on " + String(pair[0]) + " deletes its stack")
		flow.equipment.hide()
	print("Item spawner quantity, Gold alignment and surface discard: ", checks, " checks, failures ", failures)
	quit(failures)
