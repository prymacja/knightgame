extends CanvasLayer

const OPTIONS := [
	["move_speed","Movement speed",.5,2.,.05,1.2],
	["attack_speed","Attack speed",.5,2.,.05,1.4],
	["jump_speed","Jump speed",.5,2.,.05,1.15],
	["jump_distance","Jump distance",.6,1.6,.05,.85],
	["jump_cost","Jump stamina cost",5.,60.,1.,20.],
	["slash_step","Slash step",0.,2.,.05,.2],
	["enemy_speed","Movement speed",.35,2.5,.05,1.],
	["enemy_attack","Attack speed",.4,2.,.05,1.],
	["enemy_recovery","Recovery time",.25,2.5,.05,1.],
	["slash_push","Slash knockback",0.,2.,.05,1.],
	["stab_push","Stab knockback",0.,2.,.05,1.25],
	["distance","Camera distance",0.,100.,1.,40.],
	["wear","Wear",0.,2.,.05,1.],
	["saturation","Saturation",0.,2.,.05,1.],
	["brightness","Brightness",.1,2.5,.05,1.],
	["dithering","Dithering strength",0.,2.,.05,1.],
	["attack_linger_frames","Attack pose linger",0.,30.,1.,6.]
]
const WHITE := Color("eee5ce")
const GOLD := Color("d2ac70")
const VISUALS := ["distance", "wear", "saturation", "brightness", "dithering"]
const DESTINATIONS := [
	["Demo Dungeon", "dungeon"], ["Character Creator", "creator"],
	["World Map", "world"], ["Town Map", "town"], ["Shop view", "shop"],
	["Playable Demo", "expedition"]
]

signal resume_requested
signal navigate(destination: String)
var game
var values := {}
var sliders := {}
var status: Label
var tabs: TabContainer
var pause_page: VBoxContainer
var settings_page: VBoxContainer
var back_button: Button
var resume_button: Button
var admin_buttons: Array[Button] = []
var limitless_button: Button
var title: Label
var startup := false
var path := ProjectSettings.globalize_path("res://").path_join("../combat-tuning.json").simplify_path()

func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	return style

func _button(parent: Control, words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 31
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _page(parent: Control) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(page)
	return page

func _tab(words: String) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.name = words
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	tabs.add_child(margin)
	return _page(margin)

func _ready() -> void:
	layer = 20
	visible = false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	if not data is Dictionary:
		data = {}
	values.godmode = data.get("godmode", true) == true

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, .66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 620)
	panel.add_theme_stylebox_override("panel", _box(Color("111314"), Color("786444")))
	var style := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
	style.default_font = font
	style.default_font_size = 17
	style.set_color("font_color", "Label", WHITE)
	style.set_color("font_color", "Button", WHITE)
	style.set_stylebox("normal", "Button", _box(Color("222323"), Color("615748")))
	style.set_stylebox("hover", "Button", _box(Color("43382a"), GOLD))
	style.set_stylebox("pressed", "Button", _box(Color("634424"), GOLD))
	panel.theme = style
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var column := _page(margin)
	title = Label.new()
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	pause_page = _page(column)
	resume_button = _button(pause_page, "Continue", _resume)
	_button(pause_page, "Settings", show_settings)
	_button(pause_page, "Save", _save)
	_button(pause_page, "Quit", func(): get_tree().quit())

	settings_page = _page(column)
	tabs = TabContainer.new()
	tabs.use_hidden_tabs_for_min_size = true
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_page.add_child(tabs)
	var visuals := _tab("Visuals")
	var mechanics := _tab("Mechanics")
	for entry in OPTIONS:
		_add_slider(visuals if entry[0] in VISUALS else mechanics, entry, data)
	var admin := _tab("Admin Commands")
	var god := _button(admin, "God mode", func(): values.godmode = not values.godmode)
	god.toggle_mode = true
	god.set_pressed_no_signal(values.godmode)
	admin_buttons.append(_button(admin, "Spawn random enemy", func():
		if is_instance_valid(game):
			status.text = game.spawn_random()
	))
	limitless_button = _button(admin, "Limitless mode", func():
		if is_instance_valid(game):
			game.set_limitless(limitless_button.button_pressed)
			status.text = "Limitless mode enabled" if game.limitless else "Limitless mode disabled"
	)
	limitless_button.toggle_mode = true
	admin_buttons.append(limitless_button)
	var navigation := _tab("Navigation")
	for destination in DESTINATIONS:
		_button(navigation, destination[0], navigate.emit.bind(destination[1]))

	var actions := HBoxContainer.new()
	settings_page.add_child(actions)
	back_button = _button(actions, "Back", show_pause)
	_button(actions, "Reset defaults", func():
		for entry in OPTIONS:
			sliders[entry[0]].value = entry[5]
		values.godmode = true
		god.set_pressed_no_signal(true)
		status.text = "Defaults restored. Save to keep them."
	)
	_button(actions, "Save", _save)
	status = Label.new()
	column.add_child(status)

func _add_slider(parent: Control, entry: Array, data: Dictionary) -> void:
	var key: String = entry[0]
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = entry[1]
	if key.begins_with("enemy_"):
		label.text = "Enemy " + label.text.to_lower()
	label.custom_minimum_size.x = 225
	row.add_child(label)
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.min_value = entry[2]
	slider.max_value = entry[3]
	slider.step = entry[4]
	var saved = data.get(key, entry[5])
	slider.value = float(saved) if typeof(saved) in [TYPE_INT, TYPE_FLOAT] else entry[5]
	row.add_child(slider)
	sliders[key] = slider
	values[key] = slider.value
	var readout := Label.new()
	readout.custom_minimum_size.x = 53
	var fmt := "%.0f" if key in ["jump_cost", "distance", "attack_linger_frames"] else "%.2f×"
	readout.text = fmt % slider.value
	row.add_child(readout)
	slider.value_changed.connect(func(value: float):
		values[key] = value
		readout.text = fmt % value
		status.text = "Unsaved changes"
	)

func show_startup() -> void:
	startup = true
	title.text = "Lord’s Will"
	tabs.current_tab = 3
	show_settings(false)

func show_pause() -> void:
	startup = false
	title.text = "Paused"
	visible = true
	pause_page.show()
	settings_page.hide()
	resume_button.grab_focus()

func show_settings(reset_tab := true) -> void:
	visible = true
	pause_page.hide()
	settings_page.show()
	back_button.visible = not startup
	for button in admin_buttons:
		button.disabled = not is_instance_valid(game)
	limitless_button.set_pressed_no_signal(is_instance_valid(game) and game.limitless)
	if reset_tab:
		tabs.current_tab = 0

func escape() -> void:
	if startup:
		tabs.current_tab = 3
	elif settings_page.visible:
		show_pause()
	else:
		_resume()

func _resume() -> void:
	hide()
	resume_requested.emit()

func _save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		status.text = "Could not open combat-tuning.json"
		return
	file.store_string(JSON.stringify(values, "  ") + "\n")
	file.flush()
	status.text = "Saved to combat-tuning.json" if file.get_error() == OK else "Could not save settings"
	file.close()
