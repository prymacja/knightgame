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
	["tube_strength","VHS / CRT strength",0.,1.,.01,1.],
	["wear","Wear",0.,2.,.05,1.],
	["saturation","Saturation",0.,2.,.05,1.],
	["brightness","Brightness",.1,2.5,.05,1.],
	["dithering","Dithering strength",0.,2.,.05,1.],
	["sword_tattering","Studio trail tattering",0.,1.,.05,0.],
	["attack_linger_frames","Attack pose linger",0.,30.,1.,6.]
]
const WHITE := Color("eee5ce")
const GOLD := Color("d2ac70")
const VISUALS := ["distance", "tube_strength", "wear", "saturation", "brightness", "dithering", "sword_tattering"]
const TELEPORTS := [
	["Character Creator", "creator"], ["World Map", "world"], ["Town", "town"],
	["Map editor", "map_editor"],
	["Armorer", "shop"], ["Provisioner", "supplies"], ["Tavern", "tavern"],
]

signal settings_closed
signal launch_requested(target: String)
signal resume_requested
signal navigate(destination: String)
var game
var values := {}
var sliders := {}
var status: Label
var tabs: TabContainer
var panel: PanelContainer
var main_page: VBoxContainer
var main_button: Button
var pause_page: VBoxContainer
var dungeon_exit_button: Button
var settings_page: VBoxContainer
var back_button: Button
var resume_button: Button
var cycle_picker:=OptionButton.new()
var admin_buttons: Array[Button] = []
var spawn_destructibles_button:Button
var limitless_button: Button
var title: Label
var startup := false
const Styles = preload("res://styles/catalog.gd")
const Gear = preload("res://equipment_data.gd")
var style_tab := -1
var style_buttons := {}
var style_note := Label.new()
var studio_host
var studio: Control
var teleport_tab := -1
var item_spawner_tab := -1
var spawn_search: LineEdit
var spawn_picker: OptionButton
var spawn_quantity: SpinBox
var spawn_button: Button
var spawn_note: Label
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
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 620)
	panel.add_theme_stylebox_override("panel", _box(Color("111314"), Color("786444")))
	var style := Theme.new()
	var font := preload("res://interface_font.tres")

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
	main_page = _page(column)
	main_page.alignment = BoxContainer.ALIGNMENT_CENTER
	main_button = _button(main_page, "Dungeon Demo", launch_requested.emit.bind("dungeon"))
	_button(main_page, "Game Demo", launch_requested.emit.bind("expedition"))
	_button(main_page, "Settings", show_settings)
	for button: Button in main_page.get_children():
		button.custom_minimum_size.y = 42

	pause_page = _page(column)
	resume_button = _button(pause_page, "Continue", _resume)
	_button(pause_page, "Settings", show_settings)
	_button(pause_page, "Save", _save)
	dungeon_exit_button = _button(pause_page, "Main Menu", launch_requested.emit.bind(""))
	_button(pause_page, "Quit Game", func(): get_tree().quit())

	settings_page = _page(column)
	tabs = TabContainer.new()
	tabs.use_hidden_tabs_for_min_size = true
	for state in ["selected","unselected","hovered"]:
		var tab_style:=_box(Color("302a22") if state=="selected" else Color("1b1b19"),Color("665842"))
		tab_style.content_margin_left=11
		tab_style.content_margin_right=11
		tab_style.content_margin_top=7
		tab_style.content_margin_bottom=7
		tabs.add_theme_stylebox_override("tab_"+state,tab_style)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_page.add_child(tabs)
	var visuals := _tab("Visuals")
	var mechanics := _tab("Mechanics")
	for entry in OPTIONS:
		_add_slider(visuals if entry[0] in VISUALS else mechanics, entry, data)
	var admin := _tab("Admin Commands")
	for seconds:int in [1200,600,120,30]:
		cycle_picker.add_item("Day–night cycle   |   %s" % ("%d min" % (seconds / 60) if seconds>=60 else "30 sec"),seconds)
	cycle_picker.item_selected.connect(func(index:int):
		if is_instance_valid(studio_host) and not studio_host.run.is_empty():
			studio_host.run.cycle_seconds=float(cycle_picker.get_item_id(index)))
	admin.add_child(cycle_picker)
	_add_slider(admin, ["global_light", "Global light", 0., 1., .05, 0.], data)
	var path_toggle := _admin_toggle(admin, "Show path to exit", "show_exit_path", data)
	var enemy_toggle := _admin_toggle(admin, "Highlight enemies", "highlight_enemies", data)
	var placer := _admin_toggle(admin,"Light-placer   [L]","light_placer",data)
	var randomizer := _admin_toggle(admin,"Guy randomizer   [R]","guy_randomizer",data)
	placer.tooltip_text="Place an invisible torch at your feet. Keeps the last eight on this floor."
	randomizer.tooltip_text="Replace your appearance and equipment. Replaced items go to your backpack."
	var god := _button(admin, "God mode", func(): values.godmode = not values.godmode)
	god.toggle_mode = true
	god.set_pressed_no_signal(values.godmode)
	admin_buttons.append(_button(admin, "Spawn random enemy", func():
		if is_instance_valid(game):
			status.text = game.spawn_random()
	))
	spawn_destructibles_button=_button(admin,"Spawn Destructibles",func():
		var floor:=_destructible_floor()
		if is_instance_valid(floor):
			status.text=floor.spawn_destructibles())
	spawn_destructibles_button.tooltip_text="Spawn five random breakable props in safe positions across the current Game Demo floor."
	admin_buttons.append(spawn_destructibles_button)
	limitless_button = _button(admin, "Limitless mode", func():
		if is_instance_valid(game):
			game.set_limitless(limitless_button.button_pressed)
			status.text = "Limitless mode enabled" if game.limitless else "Limitless mode disabled"
	)
	limitless_button.toggle_mode = true
	admin_buttons.append(limitless_button)
	_build_styles(data.get("style","Default"))
	var navigation := _tab("Navigation")
	teleport_tab = tabs.get_tab_count() - 1
	_button(navigation,"Sprite Studio",open_studio)
	_button(navigation,"Item Spawner",open_item_spawner)
	var locations := GridContainer.new()
	locations.columns = 2
	locations.add_theme_constant_override("h_separation", 12)
	locations.add_theme_constant_override("v_separation", 8)
	navigation.add_child(locations)
	for target in TELEPORTS:
		_button(locations, target[0], navigate.emit.bind(target[1])).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var floor_count: int = preload("res://expedition/layout.gd").FLOOR_COUNT
	for floor_index in range(1, floor_count + 1):
		_button(locations, "Floor %d" % floor_index, navigate.emit.bind("floor:" + str(floor_index))).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_item_spawner()
	show_teleports(false)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	settings_page.add_child(actions)
	back_button = _button(actions, "Back", close_settings)
	_button(actions, "Reset defaults", func():
		for entry in OPTIONS:
			sliders[entry[0]].value = entry[5]
		sliders.global_light.value = 0.
		path_toggle.set_pressed_no_signal(false)
		enemy_toggle.set_pressed_no_signal(false)
		placer.set_pressed_no_signal(false)
		randomizer.set_pressed_no_signal(false)
		values.light_placer=false
		values.guy_randomizer=false
		values.show_exit_path = false
		values.highlight_enemies = false
		_select_style("Default")
		values.godmode = true
		god.set_pressed_no_signal(true)
		status.text = "Defaults restored. Save to keep them."
	)
	_button(actions, "Save", _save)
	for button: Button in actions.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(158, 36)
	status = Label.new()
	column.add_child(status)

func _build_styles(saved: Variant) -> void:
	var page := _tab("Style")
	style_tab = tabs.get_tab_count()-1
	var heading := Label.new()
	heading.text = "Dungeon Demo"
	heading.add_theme_color_override("font_color",GOLD)
	page.add_child(heading)
	var group := ButtonGroup.new()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",7)
	for key: String in Styles.PRESETS:
		var button := _button(page if key=="Default" else grid,key,_select_style.bind(key))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 39
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size",15)
		button.toggle_mode = true
		button.button_group = group
		button.add_theme_stylebox_override("pressed",_box(Color("413425"),GOLD))
		button.add_theme_color_override("font_pressed_color",GOLD)
		var palette := Image.create_empty(54,16,false,Image.FORMAT_RGBA8)
		for i in 3:
			palette.fill_rect(Rect2i(i*18,0,17,16),Color(Styles.PRESETS[key][i+2]))
		button.icon = ImageTexture.create_from_image(palette)
		button.add_theme_constant_override("h_separation",10)
		style_buttons[key]=button
	page.add_child(grid)
	style_note.clip_text = true
	style_note.add_theme_font_size_override("font_size",16)
	page.add_child(style_note)
	_select_style(Styles.valid_name(saved))

func _select_style(key: String) -> void:
	values.style = key
	for name_key in style_buttons:
		style_buttons[name_key].set_pressed_no_signal(name_key==key)
	style_note.text = Styles.PRESETS[key][1]

func _admin_toggle(parent: Control, label: String, key: String, data: Dictionary) -> Button:
	values[key] = data.get(key, false) == true
	var button := _button(parent, label, func(): values[key] = not values[key])
	button.toggle_mode = true
	button.set_pressed_no_signal(values[key])
	return button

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
	if key in ["tube_strength","sword_tattering"]: fmt="%.0f%%"
	if key=="sword_tattering":
		slider.tooltip_text="Sprite Studio preview only. In gameplay, trail tattering reflects sword sharpness or mace condition automatically."
		label.tooltip_text=slider.tooltip_text
	var scale_factor:=100. if key in ["tube_strength","sword_tattering"] else 1.
	readout.text = fmt % (slider.value*scale_factor)
	row.add_child(readout)
	slider.value_changed.connect(func(value: float):
		values[key] = value
		readout.text = fmt % (value*scale_factor)
		status.text = "Unsaved changes"
	)

func _build_item_spawner() -> void:
	var page:=_tab("Item Spawner")
	item_spawner_tab=tabs.get_tab_count()-1
	var title_label:=Label.new()
	title_label.text="Inventory catalogue"
	title_label.add_theme_font_size_override("font_size",22)
	title_label.add_theme_color_override("font_color",GOLD)
	page.add_child(title_label)
	var explanation:=Label.new()
	explanation.text="Grant an item to the backpack of the active saved run."
	page.add_child(explanation)
	spawn_search=LineEdit.new()
	spawn_search.placeholder_text="Search item name or ID…"
	page.add_child(spawn_search)
	spawn_picker=OptionButton.new()
	spawn_picker.fit_to_longest_item=false
	spawn_picker.custom_minimum_size.y=34
	page.add_child(spawn_picker)
	var quantity_row:=HBoxContainer.new()
	var quantity_label:=Label.new()
	quantity_label.text="Quantity"
	quantity_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	quantity_row.add_child(quantity_label)
	spawn_quantity=SpinBox.new()
	spawn_quantity.min_value=1
	spawn_quantity.max_value=9999
	spawn_quantity.step=1
	spawn_quantity.value=1
	quantity_row.add_child(spawn_quantity)
	page.add_child(quantity_row)
	spawn_note=Label.new()
	spawn_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	spawn_note.custom_minimum_size.y=56
	spawn_note.add_theme_color_override("font_color",GOLD)
	page.add_child(spawn_note)
	spawn_button=_button(page,"Add item to backpack",_grant_spawn_choice)
	_button(page,"Back to Navigation",open_navigation)
	spawn_search.text_changed.connect(_populate_spawn_items)
	spawn_picker.item_selected.connect(func(_index): _update_spawn_choice())
	tabs.tab_changed.connect(func(index):
		if index==item_spawner_tab: _populate_spawn_items(spawn_search.text))
	_populate_spawn_items("")

func _populate_spawn_items(filter: String) -> void:
	var previous:=_spawn_item_id()
	spawn_picker.clear()
	var selected:=0
	var query:=filter.strip_edges().to_lower()
	for id: String in Gear.registered_ids():
		var words: String=Gear.item_info(id).label
		if not query.is_empty() and query not in words.to_lower() and query not in id.to_lower(): continue
		spawn_picker.add_item(words)
		var index:=spawn_picker.item_count-1
		spawn_picker.set_item_metadata(index,id)
		if id==previous: selected=index
	if spawn_picker.item_count>0: spawn_picker.select(selected)
	_update_spawn_choice()

func _spawn_item_id() -> String:
	if not is_instance_valid(spawn_picker) or spawn_picker.selected<0: return ""
	return str(spawn_picker.get_item_metadata(spawn_picker.selected))

func _spawn_host_available() -> bool:
	return is_instance_valid(studio_host) and studio_host.has_method("spawn_item") and not studio_host.run.is_empty() and studio_host.run.hp>0

func _update_spawn_choice() -> void:
	var id:=_spawn_item_id()
	var stack:=Gear.stackable(id)
	spawn_quantity.max_value=9999 if stack else 1
	spawn_quantity.editable=stack
	spawn_button.disabled=id.is_empty() or not _spawn_host_available()
	if id.is_empty():
		spawn_note.text="No matching items."
		return
	var info:Dictionary=Gear.item_info(id)
	spawn_note.text=info.description
	if not _spawn_host_available(): return
	var amount:int=0
	if id in Gear.PROVISIONS: amount=int(studio_host.run.get(id,0))
	elif id=="torch": amount=studio_host.inventory.torch_count()
	elif Gear.MATERIALS.has(id): amount=studio_host.inventory.material_count(id)
	else: amount=int(studio_host.inventory.owns(id))
	spawn_note.text+="\nIn inventory: %d"%amount
	if not stack and amount>0:
		spawn_note.text+="  ·  Unique equipment already owned"
		spawn_button.disabled=true
	elif id in Gear.LOCKED: spawn_note.text+="  ·  Equipment revision locked (can be carried)"

func _grant_spawn_choice() -> void:
	var id:=_spawn_item_id()
	if spawn_button.disabled or not _spawn_host_available(): return
	var quantity:=int(spawn_quantity.value)
	if studio_host.spawn_item(id,quantity):
		status.text="Added %d × %s"%[quantity,Gear.item_info(id).label]
	else: status.text="Item could not be added or saved."
	_update_spawn_choice()

func open_item_spawner() -> void:
	if not _spawn_host_available(): return
	show_settings(false)
	tabs.current_tab=item_spawner_tab
	_populate_spawn_items(spawn_search.text)

func show_teleports(available: bool) -> void:
	cycle_picker.visible=available and is_instance_valid(studio_host) and not studio_host.run.is_empty()
	if cycle_picker.visible:
		cycle_picker.select(cycle_picker.get_item_index(int(studio_host.run.cycle_seconds)))
	tabs.set_tab_hidden(teleport_tab, not available)
	tabs.set_tab_hidden(item_spawner_tab,not available)
	tabs.set_tab_hidden(style_tab, available)

func show_startup() -> void:
	startup = true
	visible = true
	panel.custom_minimum_size = Vector2(560, 330)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.text = "Lord's Will"
	status.text = ""
	main_page.show()
	pause_page.hide()
	settings_page.hide()
	main_button.grab_focus()

func show_pause() -> void:
	startup = false
	_restore_panel_size()
	title.text = "Paused"
	visible = true
	main_page.hide()
	pause_page.show()
	settings_page.hide()
	dungeon_exit_button.visible = launch_requested.has_connections()
	resume_button.grab_focus()

func _destructible_floor()->Node:
	# The expedition intentionally does not bind tuning.game (arena
	# admin commands must not accidentally apply to a saved run).
	if is_instance_valid(studio_host) and is_instance_valid(studio_host.stage) and studio_host.stage.has_method("spawn_destructibles"):
		return studio_host.stage
	if is_instance_valid(game) and game.has_method("spawn_destructibles"): return game
	return null

func show_settings(reset_tab := true) -> void:
	visible = true
	_restore_panel_size()
	title.text = "Settings"
	main_page.hide()
	pause_page.hide()
	settings_page.show()
	for button in admin_buttons:
		button.disabled = not is_instance_valid(game)
	spawn_destructibles_button.disabled=not is_instance_valid(_destructible_floor())
	limitless_button.set_pressed_no_signal(is_instance_valid(game) and game.limitless)
	if reset_tab:
		tabs.current_tab = 0

func _restore_panel_size() -> void:
	panel.custom_minimum_size = Vector2(700, 620)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_font_size_override("font_size", 28)

func open_navigation() -> void:
	show_settings()
	tabs.current_tab = teleport_tab

func close_settings() -> void:
	if startup:
		show_startup()
	elif is_instance_valid(game):
		show_pause()
	else:
		hide()
		settings_closed.emit()

func open_studio() -> void:
	if is_instance_valid(studio): return
	var editor:=preload("res://sprite_studio.gd").new()
	editor.model.set_sword_tattering(float(values.get("sword_tattering",0.)))
	studio=editor
	if is_instance_valid(studio_host):
		editor.model.equip(studio_host.inventory.body,studio_host.inventory.accessories)
		editor.model.lantern_lit=studio_host.inventory.is_lit("lantern")
		editor.model.look.merge(studio_host.inventory.appearance,true)
		editor.apply_loadout=studio_host.apply_studio
	editor.theme=panel.theme
	editor.closed.connect(close_studio)
	panel.hide()
	add_child(editor)

func close_studio() -> void:
	studio.queue_free()
	studio=null
	panel.show()

func escape() -> void:
	if is_instance_valid(studio):
		close_studio()
	elif settings_page.visible:
		close_settings()
	elif not startup:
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
