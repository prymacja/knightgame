extends Node

signal exit_requested

const Layout = preload("res://expedition/layout.gd")
const Store = preload("res://expedition/run_store.gd")
const FloorScene = preload("res://expedition/floor.tscn")
const Travel = preload("res://travel_view.gd")
const Creator = preload("res://character_creator.gd")
const Inventory = preload("res://equipment_data.gd")
const TORCH_MINUTES := 360.
const PARCHMENT := Color("ded3bb")
const STARTER := {"name": "John", "cognomen": "The Brave"}

var store := Store.new()
var inventory := Inventory.new()
var tuning
var run: Dictionary = {}
var selected_profile: Dictionary
var selected_slot := 1
var seed_text := ""
var stage: Node
var ui := CanvasLayer.new()
var dialog: CenterContainer
var content: VBoxContainer
var face := SystemFont.new()
var hud: Label
var hint: Label
var status := ""
var error_label: Label
var suspended := false
var save_elapsed := 0.
var hud_elapsed := 0.

func _ready() -> void:
	face.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
	ui.layer = 3
	add_child(ui)
	hud = Label.new()
	_style_label(hud)
	hud.position = Vector2(26, 96)
	hud.add_theme_color_override("font_shadow_color", Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(hud)
	hint = Label.new()
	_style_label(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -64
	hint.offset_bottom = -18
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	ui.add_child(hint)
	_show_slots()

func _show_slots() -> void:
	suspended = false
	status = ""
	_clear_stage()
	run = {}
	hud.hide()
	hint.hide()
	_panel("Playable Demo")
	for slot in range(1, Store.SLOTS + 1):
		var saved := store.load_slot(slot)
		if saved.is_empty():
			_button("Slot %d   ·   New expedition" % slot, _choose_knight.bind(slot))
		elif store.supported(saved):
			_button("Slot %d   ·   Resume %s   ·   Seed %s" % [slot, _identity(saved.profile), saved.seed], _resume_slot.bind(slot))
		else:
			_label("Slot %d   ·   Requires its original generation version" % slot)
	_button("Codex", _show_codex)
	_button("Developer Navigation", func(): exit_requested.emit())

func _choose_knight(slot: int) -> void:
	selected_slot = slot
	_panel("New Expedition")
	_label("Knight  %s" % _identity(selected_profile if not selected_profile.is_empty() else STARTER))
	var field := LineEdit.new()
	field.placeholder_text = "Seed override (optional)"
	field.max_length = 11
	field.text = seed_text
	field.text_changed.connect(func(value: String): seed_text = value)
	content.add_child(field)
	_button("Begin in Town", _start_run)
	_button("Create Knight", _show_creator)
	_button("Back", _show_slots)

func _show_creator() -> void:
	_hide_panel()
	var creator := Creator.new()
	creator.profile = selected_profile.duplicate(true)
	creator.back_requested.connect(_return_from_creator.bind(false))
	creator.character_confirmed.connect(func(profile: Dictionary):
		selected_profile = profile.duplicate(true)
		_return_from_creator(true)
	)
	stage = creator
	add_child(creator)

func _return_from_creator(confirmed: bool) -> void:
	_finish_creator.call_deferred(confirmed)

func _finish_creator(confirmed: bool) -> void:
	_clear_stage()
	_choose_knight(selected_slot)
	if confirmed:
		_message("Knight selected.")

func _start_run() -> void:
	var requested := seed_text.strip_edges()
	var number := requested.to_int()
	if not requested.is_empty() and (not requested.is_valid_int() or number < -2147483648 or number > 2147483647):
		_message("Enter a whole number between −2147483648 and 2147483647.")
		return
	var seed_value := (randi() & 0x7fffffff) if requested.is_empty() else number
	inventory = Inventory.new()
	run = store.new_run(selected_slot, seed_value, selected_profile if not selected_profile.is_empty() else STARTER)
	Store.restore_inventory(inventory, run.inventory)
	if not checkpoint():
		run = {}
		return
	_open_surface("town")

func _resume_slot(slot: int) -> void:
	var saved := store.load_slot(slot)
	if saved.is_empty() or not store.supported(saved):
		_show_slots()
		_message("This expedition could not be resumed.")
		return
	run = saved
	inventory = Inventory.new()
	Store.restore_inventory(inventory, run.inventory)
	if run.location == "floor":
		_enter_floor(run.depth, "resume")
	else:
		_open_surface(run.location, run.get("map_position", Vector2.INF))

func _show_codex() -> void:
	_panel("Codex")
	var records := store.codex()
	if records.is_empty():
		_label("No outcomes recorded.")
	for entry: Dictionary in records.slice(0, 7):
		_label("%s   ·   %s   ·   Floor %d   ·   Seed %d" % [
			_identity(entry.profile), entry.outcome, entry.depth, entry.seed])
	_button("Back", _show_slots)

func _identity(profile: Dictionary) -> String:
	return ("%s %s" % [profile.get("name", ""), profile.get("cognomen", "")]).strip_edges()

func _clear_stage() -> void:
	if is_instance_valid(stage):
		remove_child(stage)
		stage.queue_free()
		stage = null

func _open_surface(location: String, position := Vector2.INF) -> void:
	suspended = false
	status = ""
	_hide_panel()
	_clear_stage()
	var travel := Travel.new()
	travel.expedition_mode = true
	travel.configure(location, inventory)
	if position != Vector2.INF:
		travel.player = position
	travel.navigate.connect(_queue_travel)
	stage = travel
	run.location = location
	add_child(travel)
	_update_hud()
	checkpoint()

func _queue_travel(target: String) -> void:
	_travel.call_deferred(target)

func _travel(target: String) -> void:
	match target:
		"dungeon": _show_gate()
		"town":
			_open_surface("town", Vector2(416, 480) if run.location == "world" else Vector2(535, 330))
		"world": _open_surface("world", Vector2(806, 451))
		"supplies": _show_supplies()
		"tavern": _show_tavern()
		"shop": _open_surface("shop")

func _state(index: int) -> Dictionary:
	if not run.floors.has(index):
		run.floors[index] = {
			"enemies": {}, "opened": {}, "broken": {}, "discovered_exit": false,
			"anchor": false, "fire": false, "marks": [], "surveyed": {}, "mapped": {},
		}
	return run.floors[index]

func _enter_floor(index: int, arrival := "entry") -> void:
	if _in_floor() and stage.hp <= 0:
		_finish_death()
		return
	var plan := Layout.generate(run.seed, index)
	if plan.is_empty():
		_pause_stage()
		_panel("Floor unavailable")
		_label("Floor %d could not be generated for seed %d." % [index + 1, run.seed])
		_button("Return to Town", _return_to_town)
		return
	_hide_panel()
	_clear_stage()
	suspended = false
	status = ""
	var dungeon = FloorScene.instantiate()
	stage = dungeon
	run.location = "floor"
	run.depth = index
	run.max_depth = maxi(run.max_depth, index + 1)
	dungeon.configure(self, index, plan, _state(index), arrival)
	add_child(dungeon)
	_update_floor_status()
	_update_hud()
	checkpoint()

func _return_to_town() -> void:
	if _in_floor():
		stage.snapshot()
	_open_surface("town", Vector2(416, 480))

func _in_floor() -> bool:
	return is_instance_valid(stage) and stage.has_method("snapshot")

func _show_gate() -> void:
	_pause_stage()
	_panel("Monastery Gate")
	_button("Enter Floor 1", _enter_floor.bind(0, "entry"))
	for depth: int in run.floors:
		if run.floors[depth].anchor:
			_button("Travel to Floor %d Anchor" % (depth + 1), _enter_floor.bind(depth, "camp"))
	_button("Back", resume_stage)

func _show_supplies() -> void:
	_pause_stage()
	_panel("Provisioner")
	_label("Gold %d   ·   Food %d   ·   Torch %s   ·   Fuel %d" % [
		inventory.gold, run.food, "owned" if run.torch else "none", run.fuel])
	for item: String in Store.SUPPLIES:
		var price: int = Store.SUPPLIES[item]
		var button := _button("Buy %s   ·   %d gold" % [item.capitalize(), price], _buy_and_refresh.bind(item))
		button.disabled = (item == "torch" and run.torch > 0) or inventory.gold < price
	_button("Back", resume_stage)

func _buy_and_refresh(item: String) -> void:
	if buy_supply(item):
		checkpoint()
		_show_supplies()

func buy_supply(item: String) -> bool:
	if not Store.SUPPLIES.has(item):
		return false
	var price: int = Store.SUPPLIES[item]
	if inventory.gold < price or (item == "torch" and run.torch > 0):
		return false
	inventory.gold -= price
	run[item] += 1
	inventory.changed.emit()
	return true

func _show_tavern() -> void:
	_pause_stage()
	_panel("Tavern")
	_label("A bed restores health and stamina until the next dawn.")
	var bed := _button("Sleep   ·   2 gold", func():
		inventory.gold -= 2
		sleep_until_dawn()
		checkpoint()
		resume_stage()
	)
	bed.disabled = inventory.gold < 2
	_button("Back", resume_stage)

func _update_floor_status() -> void:
	if not _in_floor():
		return
	if stage.is_calm():
		stage.floor_state.anchor = true
	for index in stage.plan.rooms.size():
		if stage.player.distance_to(stage.plan.rooms[index]) < 88.:
			stage.floor_state.surveyed[index] = true
	if stage.player.distance_to(stage.plan.exit) < 115. and stage._clear_path(stage.player, stage.plan.exit):
		stage.floor_state.discovered_exit = true
	var awake_hours: float = (run.minutes - run.last_rest) / 60.
	var hungry_hours: float = (run.minutes - run.last_meal) / 60.
	stage.stamina_cap = maxf(52., 100. - maxf(0., awake_hours - 14.) * 2. - maxf(0., hungry_hours - 10.))
	stage.stamina = minf(stage.stamina, stage.stamina_cap)

func _nearby() -> Array:
	var choices: Array = [[stage.plan.entry, "up", {}], [stage.plan.exit, "down", {}],
		[stage.plan.camp, "camp", {}]]
	for cache: Dictionary in stage.plan.containers:
		if not stage.floor_state.opened.has(cache.id):
			choices.append([cache.position, "loot", cache])
	var nearest: Array = []
	var distance := 62.
	for choice: Array in choices:
		var gap: float = stage.player.distance_to(choice[0])
		if gap < distance and stage._clear_path(stage.player, choice[0]):
			nearest = choice
			distance = gap
	return nearest

func _interact() -> void:
	var spot := _nearby()
	if spot.is_empty():
		return
	match spot[1]:
		"up":
			stage.snapshot()
			if run.depth > 0:
				_enter_floor(run.depth - 1, "exit")
			else:
				_return_to_town()
		"down":
			stage.floor_state.discovered_exit = true
			stage.snapshot()
			if run.depth + 1 < Layout.FLOOR_COUNT:
				_enter_floor(run.depth + 1)
			else:
				run.finished = true
				status = "Descent complete. Return by stairs or from a cleared camp."
				checkpoint()
		"camp":
			if stage.is_calm():
				_show_camp()
			else:
				status = "Camp unavailable while threats remain."
		"loot": open_cache(spot[2])

func open_cache(cache: Dictionary) -> bool:
	if stage.floor_state.opened.has(cache.id):
		return false
	stage.floor_state.opened[cache.id] = true
	var rewards := PackedStringArray()
	for item: String in cache.loot:
		var amount: int = cache.loot[item]
		if item == "gold":
			inventory.award_gold(amount)
		else:
			run[item] += amount
		rewards.append("%d %s" % [amount, item])
	status = "Found " + ", ".join(rewards) + "."
	checkpoint()
	return true

func _show_camp() -> void:
	_pause_stage()
	_panel("Camp")
	_label("Calm   ·   Food %d   ·   Fuel %d" % [run.food, run.fuel])
	var fire := _button("Light Campfire   ·   1 fuel", func():
		light_camp()
		_show_camp()
	)
	fire.disabled = stage.floor_state.fire or run.fuel <= 0
	var meal := _button("Eat   ·   1 food", func():
		eat()
		_show_camp()
	)
	meal.disabled = run.food <= 0
	var sleep := _button("Sleep Until Dawn", func():
		sleep_until_dawn()
		checkpoint()
		resume_stage()
	)
	sleep.disabled = not stage.floor_state.fire
	if stage.floor_state.anchor:
		_button("Return to Town via Anchor", _return_to_town)
	_button("Continue", resume_stage)

func light_camp() -> bool:
	if not _in_floor() or not stage.is_calm() or stage.floor_state.fire or run.fuel <= 0:
		return false
	run.fuel -= 1
	stage.light_camp()
	checkpoint()
	return true

func eat() -> bool:
	if run.food <= 0:
		return false
	run.food -= 1
	run.last_meal = float(run.minutes) + 10.
	run.minutes = run.last_meal
	if _in_floor():
		run.burn = maxf(0., run.burn - 10.)
		stage.stamina = minf(100., stage.stamina + 25.)
	else:
		run.stamina = minf(100., run.stamina + 25.)
	checkpoint()
	return true

func light_torch() -> bool:
	if run.fuel <= 0 or run.torch == 0:
		return false
	run.fuel -= 1
	run.burn = TORCH_MINUTES
	status = "Torch lit."
	checkpoint()
	return true

func sleep_until_dawn() -> void:
	var next_dawn := floorf((run.minutes - Store.START_TIME) / 1440. + 1.) * 1440. + Store.START_TIME
	run.minutes = next_dawn
	run.last_rest = next_dawn
	run.burn = 0.
	run.hp = 100
	run.stamina = 100.
	if _in_floor():
		stage.hp = 100
		stage.stamina = 100.
		stage.stamina_cap = 100.
	status = "Rested until dawn."

func _process(delta: float) -> void:
	if run.is_empty():
		return
	if _in_floor() and stage.hp <= 0 and run.hp > 0:
		_finish_death()
		return
	if suspended or is_instance_valid(dialog):
		return
	var minutes := delta * 1440. / float(run.cycle_seconds)
	run.minutes += minutes
	if _in_floor():
		run.burn = maxf(0., run.burn - minutes)
		_update_floor_status()
	save_elapsed += delta
	hud_elapsed += delta
	if hud_elapsed >= .15:
		hud_elapsed = 0.
		if _in_floor():
			_survey_ground()
		_update_hud()
	if save_elapsed >= 12.:
		checkpoint()

func _survey_ground() -> void:
	var mapped: Dictionary = stage.floor_state.get_or_add("mapped", {})
	var cell_size := 32.
	var center := Vector2i(((stage.player - Layout.BOUNDS.position) / cell_size).floor())
	for row in range(-4, 5):
		for column in range(-4, 5):
			var cell := center + Vector2i(column, row)
			if mapped.has(cell):
				continue
			var point := Layout.BOUNDS.position + (Vector2(cell) + Vector2(.5, .5)) * cell_size
			if stage.player.distance_to(point) > 126. or not Layout.BOUNDS.has_point(point):
				continue
			if stage._resolve(point, 11.).distance_to(point) < .1 and stage._clear_path(stage.player, point):
				mapped[cell] = true

func _survey_map() -> Control:
	var sketch := Control.new()
	sketch.custom_minimum_size = Vector2(460, 254)
	var surveyed: Dictionary = stage.floor_state.get("mapped", {})
	var player_at: Vector2 = stage.player
	var stairs: Vector2 = stage.plan.exit
	var up: Vector2 = stage.plan.entry
	var camp: Vector2 = stage.plan.camp if stage.floor_state.anchor else Vector2.INF
	var discovered: bool = stage.floor_state.discovered_exit
	sketch.draw.connect(func():
		var scale_factor := minf(sketch.size.x / Layout.BOUNDS.size.x, sketch.size.y / Layout.BOUNDS.size.y)
		var extent := Layout.BOUNDS.size * scale_factor
		var offset := (sketch.size - extent) * .5
		sketch.draw_rect(Rect2(offset, extent), Color("101111"))
		for cell: Vector2i in surveyed:
			sketch.draw_rect(Rect2(offset + Vector2(cell) * 32. * scale_factor, Vector2.ONE * (32. * scale_factor + 1.)), Color("494736"))
		for feature: Array in [[up, true, Color("a99d79")], [stairs, discovered, Color("c49b58")], [camp, camp != Vector2.INF, Color("84926b")], [player_at, true, Color("eee3bf")]]:
			if feature[1]:
				sketch.draw_circle(offset + (feature[0] - Layout.BOUNDS.position) * scale_factor, 4., feature[2])
	)
	return sketch

func _update_hud() -> void:
	if run.is_empty():
		return
	var time := floori(run.minutes)
	var hour := floori(float(time % 1440) / 60.)
	var clock_text := "Day %d   %02d:%02d" % [floori(time / 1440.) + 1, hour, time % 60]
	hud.text = "%s   ·   %s   ·   Gold %d   ·   Seed %d" % [_identity(run.profile), clock_text, inventory.gold, run.seed]
	hud.position.y = 95. if _in_floor() else 92.
	hud.show()
	hint.show()
	if _in_floor():
		var spot := _nearby()
		var prompt := ""
		if not spot.is_empty():
			prompt = {"up": "F  Ascend", "down": "F  Descend" if run.depth + 1 < Layout.FLOOR_COUNT else "F  Mark Descent Complete",
				"camp": "F  Camp", "loot": "F  Search"}[spot[1]] + "   ·   "
		var torch := "%d min" % ceili(run.burn) if run.burn > 0. else "unlit"
		hint.text = "%s%s   ·   L  Light Torch   ·   Fuel %d   ·   M  Survey   ·   %s" % [
			prompt, "Calm" if stage.is_calm() else "Danger", run.fuel, torch]
		if stage.phase_time < 8.:
			hint.text += "\nWASD  Move   ·   Shift  Sneak   ·   LMB  Attack   ·   RMB  Guard   ·   Esc  Pause"
	else:
		hint.text = ""
	if not status.is_empty():
		hint.text += "\n" + status

func _show_survey() -> void:
	_pause_stage()
	_panel("Floor Survey")
	_label("%s   ·   Floor %d   ·   Seed %d" % [stage.plan.theme, run.depth + 1, run.seed])
	_label("Rooms surveyed %d / %d   ·   Exit %s   ·   Anchor %s" % [
		stage.floor_state.surveyed.size(), stage.plan.rooms.size(),
		"discovered" if stage.floor_state.discovered_exit else "undiscovered",
		"available" if stage.floor_state.anchor else "locked"])
	var signpost := "Exit" if stage.floor_state.discovered_exit else "Passage away from arrival"
	var target: Vector2 = stage.plan.exit if stage.floor_state.discovered_exit else stage.plan.rooms[2]
	var bearing: Vector2 = target - stage.player
	var compass := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	_label("%s   ·   %s   ·   %d units" % [signpost, compass[posmod(roundi(bearing.angle() * 4. / PI), 8)], roundi(bearing.length())])
	content.add_child(_survey_map())
	_label("White marks your position. Gold marks the discovered exit.")
	_label("Hold Shift to move quietly. Stairs are open in Danger.")
	_button("Back", resume_stage)

func checkpoint() -> bool:
	if run.is_empty():
		return true
	if _in_floor():
		_update_floor_status()
		stage.snapshot()
	elif is_instance_valid(stage) and stage is Control and "player" in stage:
		run.map_position = stage.player
	if run.hp <= 0:
		return _record_death()
	run.inventory = Store.export_inventory(inventory)
	var result := store.save_run(run)
	save_elapsed = 0.
	if result != OK:
		_message("Expedition could not be saved (%s)." % error_string(result))
	return result == OK

func _record_death() -> bool:
	var result := store.record_death(run)
	if result != OK:
		_message("Could not save the Codex outcome (%s)." % error_string(result))
	return result == OK

func _finish_death() -> void:
	_pause_stage()
	stage.snapshot()
	_panel("Game Over")
	_label("%s reached Floor %d." % [_identity(run.profile), run.max_depth])
	if _record_death():
		_button("Return to Expeditions", _show_slots)
	else:
		_button("Retry Saving Outcome", _finish_death)

func escape() -> void:
	if run.is_empty():
		if is_instance_valid(stage):
			stage.back_requested.emit()
		else:
			_show_slots()
	elif run.hp <= 0:
		return
	elif is_instance_valid(dialog):
		resume_stage()
	elif is_instance_valid(stage) and stage.has_method("dismiss_prompt") and stage.dismiss_prompt():
		return
	else:
		_show_pause()

func _show_pause() -> void:
	_pause_stage()
	_panel("Paused")
	_button("Continue", resume_stage)
	var clock := OptionButton.new()
	for seconds: int in [1200, 600, 120, 30]:
		clock.add_item("Day–night cycle   ·   %s" % ("%d min" % (seconds / 60) if seconds >= 60 else "30 sec"), seconds)
		if is_equal_approx(run.cycle_seconds, float(seconds)):
			clock.select(clock.item_count - 1)
	clock.item_selected.connect(func(index: int): run.cycle_seconds = float(clock.get_item_id(index)))
	content.add_child(clock)
	_button("Settings", func():
		_hide_panel()
		tuning.show_pause()
		tuning.show_settings()
	)
	_button("Suspend and Return", func():
		if checkpoint():
			_show_slots()
	)

func _pause_stage() -> void:
	suspended = true
	if _in_floor():
		stage.pause_game()
	elif is_instance_valid(stage):
		stage.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func resume_stage() -> void:
	_hide_panel()
	suspended = false
	if _in_floor():
		stage.resume_game()
	elif is_instance_valid(stage):
		stage.process_mode = Node.PROCESS_MODE_INHERIT

func equipment_allowed() -> bool:
	return not run.is_empty() and not suspended and run.hp > 0 and (not _in_floor() or stage.is_calm())

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or suspended or not _in_floor() or stage.hp <= 0:
		return
	match event.physical_keycode:
		KEY_F: _interact.call_deferred()
		KEY_M: _show_survey()
		KEY_L:
			if not light_torch():
				status = "Buy a torch and fuel from the provisioner."
		_: return
	get_viewport().set_input_as_handled()

func _hide_panel() -> void:
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.queue_free()
		dialog = null

func _panel(title: String) -> void:
	_hide_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialog = CenterContainer.new()
	ui.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var background := StyleBoxFlat.new()
	background.bg_color = Color("1b1b19")
	background.border_color = Color("746347")
	background.set_border_width_all(1)
	background.content_margin_left = 22
	background.content_margin_right = 22
	background.content_margin_top = 18
	background.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", background)
	panel.custom_minimum_size.x = 530
	dialog.add_child(panel)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	panel.add_child(content)
	var heading := _label(title)
	heading.add_theme_font_size_override("font_size", 26)
	error_label = _label("")
	error_label.modulate = Color("dfaa76")
	error_label.hide()

func _label(words: String) -> Label:
	var label := Label.new()
	_style_label(label)
	label.text = words
	content.add_child(label)
	return label

func _style_label(label: Label) -> void:
	label.add_theme_font_override("font", face)
	label.add_theme_color_override("font_color", PARCHMENT)

func _button(words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.add_theme_font_override("font", face)
	button.custom_minimum_size.y = 33
	button.pressed.connect(action)
	content.add_child(button)
	if not is_instance_valid(get_viewport().gui_get_focus_owner()):
		button.grab_focus()
	return button

func _message(words: String) -> void:
	status = words
	if is_instance_valid(dialog) and is_instance_valid(error_label):
		error_label.text = words
		error_label.show()
