extends CanvasLayer

const MenuTheme=preload("res://menu_theme.gd")
const Bindings=preload("res://input_bindings.gd")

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
	["mouse_sensitivity","Gameplay mouse sensitivity",.5,2.,.05,1.],
	["tube_strength","VHS / CRT strength",0.,1.,.01,1.],
	["wear","Wear",0.,2.,.05,1.],
	["saturation","Saturation",0.,2.,.05,1.],
	["brightness","Brightness",.1,2.5,.05,1.],
	["dithering","Dithering strength",0.,2.,.05,1.],
	["sword_tattering","Studio trail tattering",0.,1.,.05,0.],
	["attack_linger_frames","Attack pose linger",0.,30.,1.,6.]
]
const DEFAULT_GOD_MODE := false
const WHITE := Color("eee5ce")
const GOLD := Color("d2ac70")
const VISUALS := ["distance", "mouse_sensitivity", "tube_strength", "saturation", "brightness", "dithering"]
const HIDDEN_SETTINGS:=["wear","sword_tattering"]
const TELEPORTS := [
	["Character Creator", "creator"], ["World Map", "world"], ["Town", "town"],
	["Village D", "village:east"],
	["World Map editor", "map_editor"],
	["Town editor", "settlement_editor:town"], ["Village editor", "settlement_editor:village"],
]

signal settings_closed
signal launch_requested(target: String)
signal resume_requested
signal navigate(destination: String)
var game
var values := {}
var control_buttons:Dictionary={}
var controls_tab_index:=-1
var control_hint:Label
var binding_action:=""
var binding_slot:=-1
var binding_release:Array=[]
var sliders := {}
var status: Label
var tabs: TabContainer
var panel: PanelContainer
var main_page: VBoxContainer
var codex_page:VBoxContainer
var codex_rows:VBoxContainer
var codex_store:=preload("res://expedition/run_store.gd").new()
var main_button: Button
var pause_page: VBoxContainer
var dungeon_exit_button: Button
var settings_page: VBoxContainer
var back_button: Button
var settings_actions:HBoxContainer
var dungeon_navigation_button:Button
var expedition_navigation_controls:Array[Control]=[]
var expedition_navigation_available:=false
var resume_button: Button
var cycle_picker:=OptionButton.new()
var admin_buttons: Array[Button] = []
var vitals_debug_toggle:CheckButton
var vitals_debug_sliders:Dictionary={}
var vitals_debug_readouts:Dictionary={}
var spawn_destructibles_button:Button
var regenerate_level_button:Button
var god_button:Button
var limitless_button: Button
var title: Label
var startup := false
var startup_tapestries: Array[TextureRect] = []
var startup_wall: ColorRect
var startup_scene_clock:=0.
const MenuLight=preload("res://menu_backdrop.gdshader")
const MenuStone=preload("res://art/dungeon_props/depth_floor_0.png")
const Styles = preload("res://styles/catalog.gd")
const Gear = preload("res://equipment_data.gd")
var style_tab := -1
var style_buttons := {}
var style_note := Label.new()
var studio_host
var studio: Control
var studio_setup:Dictionary={}
var studio_test:Control
var studio_input_stage:Node
var studio_input_flags:=Vector2i.ZERO
var teleport_tab := -1
var item_spawner_page:VBoxContainer
var item_spawner_button:Button
var enemy_spawner_page:VBoxContainer
var enemy_spawner_button:Button
var enemy_spawn_cells:Dictionary={}
var enemy_spawner_grid:GridContainer
const EnemySpawnCell=preload("res://enemy_spawn_cell.gd")
var spawn_grid:GridContainer
var spawn_cells:Dictionary={}
var spawner_ctrl_down := false
var spawn_tooltip:PanelContainer
var spawn_tooltip_label:Label
var _spawn_art:RefCounted
var spawn_art:RefCounted:
	get:
		if _spawn_art==null:_spawn_art=load("res://item_icons.gd").new()
		return _spawn_art
var spawn_dye_panel:PanelContainer
var spawn_dye_grid:GridContainer
var spawn_dye_title:Label
var spawn_dye_preview:TextureRect
var spawn_dye_add:Button
var spawn_dye_id:=""
var spawn_dye_value:Variant=null
var path := ProjectSettings.globalize_path("res://").path_join("../combat-tuning.json").simplify_path()

func _box(fill: Color, border: Color) -> StyleBoxFlat:
	return MenuTheme.button(fill,border)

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

func _settings_padding(parent:Control,words:String="")->VBoxContainer:
	var margin:=MarginContainer.new()
	if not words.is_empty():margin.name=words
	margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+side,24)
	parent.add_child(margin)
	var page:=_page(margin)
	page.add_theme_constant_override("separation",14)
	return page

func _tab(words:String)->VBoxContainer:
	return _settings_padding(tabs,words)

func _ready() -> void:
	layer = 20
	visible = false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	if not data is Dictionary:
		data = {}
	values.godmode = data.get("godmode", DEFAULT_GOD_MODE) == true
	Bindings.load_saved(data.get("bindings",{}))
	values.bindings=Bindings.bindings().duplicate(true)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, .66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_build_startup_tapestries(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 620)
	panel.add_theme_stylebox_override("panel",MenuTheme.window(2.))
	var style:=MenuTheme.make(17)
	panel.theme=style
	center.add_child(panel)
	MenuTheme.attach(panel)
	var margin := MarginContainer.new()
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var column := _page(margin)
	title = Label.new()
	title.add_theme_color_override("font_color", GOLD)
	MenuTheme.heading(title,30)
	column.add_child(title)
	main_page = _page(column)
	main_page.visibility_changed.connect(_refresh_startup_tapestries)
	main_page.alignment = BoxContainer.ALIGNMENT_CENTER
	main_button = _button(main_page, "Play", launch_requested.emit.bind("expedition"))
	# Keep Play gently gilded even without pointer hover or keyboard focus.
	main_button.add_theme_stylebox_override("normal",MenuTheme.pointed_button(Color("3b3426"),Color("937b50")))
	main_button.add_theme_stylebox_override("hover",MenuTheme.pointed_button(Color("49402e"),GOLD))
	_button(main_page,"Codex",show_codex)
	_button(main_page, "Settings", show_settings)
	for button: Button in main_page.get_children():
		button.custom_minimum_size.y = 46
		MenuTheme.heading(button,30)
		button.custom_minimum_size.y=50

	codex_page=_page(column)
	var codex_scroll:=ScrollContainer.new()
	codex_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	codex_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	codex_page.add_child(codex_scroll)
	codex_rows=_page(codex_scroll)
	codex_rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(codex_page,"Back",show_startup)
	codex_page.hide()

	pause_page = _page(column)
	resume_button = _button(pause_page, "Continue", _resume)
	_button(pause_page, "Settings", show_settings)
	dungeon_navigation_button=_button(pause_page,"Navigation",open_navigation)
	_button(pause_page, "Save", _save)
	dungeon_exit_button = _button(pause_page, "Main Menu", launch_requested.emit.bind(""))
	_button(pause_page, "Quit Game", func(): get_tree().quit())

	settings_page = _page(column)
	tabs = TabContainer.new()
	tabs.use_hidden_tabs_for_min_size = true
	tabs.get_tab_bar().clip_tabs=false
	for state in ["selected","unselected","hovered"]:
		var tab_style:=MenuTheme.pointed_compact(Color("302a22") if state=="selected" else (MenuTheme.HOVER if state=="hovered" else Color("1b1b19")),MenuTheme.GOLD if state!="unselected" else Color("665842"))
		tab_style.content_margin_left=8
		tab_style.content_margin_right=8
		tab_style.content_margin_top=7
		tab_style.content_margin_bottom=7
		tabs.add_theme_stylebox_override("tab_"+state,tab_style)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_page.add_child(tabs)
	var visual_tab := _tab("Visuals")
	style_tab=tabs.get_tab_count()-1
	# All visual controls and styles stay together, without growing other tabs.
	var visual_scroll:=ScrollContainer.new()
	visual_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	visual_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	visual_tab.add_child(visual_scroll)
	var visuals:=_page(visual_scroll)
	visuals.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	visuals.add_theme_constant_override("separation",14)
	var mechanics := _tab("Mechanics")
	for entry in OPTIONS:
		if entry[0] in HIDDEN_SETTINGS:
			# Preserve existing saved values and defaults without exposing sliders.
			var saved=data.get(entry[0],entry[5])
			values[entry[0]]=clampf(snappedf(float(saved),entry[4]),entry[2],entry[3]) if typeof(saved) in [TYPE_INT,TYPE_FLOAT] else entry[5]
		else:_add_slider(visuals if entry[0] in VISUALS else mechanics, entry, data)
	var controls:=_tab("Controls")
	controls_tab_index=tabs.get_tab_count()-1
	_build_controls(controls)
	tabs.tab_changed.connect(func(index:int):
		if index!=controls_tab_index: _cancel_binding())
	var admin_tab := _tab("Admin Commands")
	var admin_scroll:=ScrollContainer.new()
	admin_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	admin_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	admin_tab.add_child(admin_scroll)
	var admin:=_page(admin_scroll)
	admin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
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
	god_button = _button(admin, "God mode", func(): values.godmode = god_button.button_pressed)
	god_button.toggle_mode = true
	god_button.set_pressed_no_signal(values.godmode)
	spawn_destructibles_button=_button(admin,"Spawn Destructibles",func():
		var floor:=_destructible_floor()
		if is_instance_valid(floor):
			status.text=floor.spawn_destructibles())
	spawn_destructibles_button.tooltip_text="Spawn five random breakable props in safe positions across the current dungeon floor."
	admin_buttons.append(spawn_destructibles_button)
	regenerate_level_button=_button(admin,"Regenerate level",func():
		if is_instance_valid(studio_host) and studio_host.can_regenerate_floor():
			if not studio_host.regenerate_floor():status.text="Floor could not be regenerated")
	regenerate_level_button.tooltip_text="Regenerate this procedural floor with a new seed, including enemies, props and loot."
	admin_buttons.append(regenerate_level_button)
	limitless_button = _button(admin, "Limitless mode", func():
		if is_instance_valid(game):
			game.set_limitless(limitless_button.button_pressed)
			status.text = "Limitless mode enabled" if game.limitless else "Limitless mode disabled"
	)
	limitless_button.toggle_mode = true
	admin_buttons.append(limitless_button)
	_build_vitals_debug(admin)
	_build_styles(visuals,data.get("style","Default"))
	var navigation := _tab("Navigation")
	teleport_tab = tabs.get_tab_count() - 1
	expedition_navigation_controls.append(_button(navigation,"Sprite Studio",open_studio))
	item_spawner_button=_button(navigation,"Item Spawner",open_item_spawner)
	expedition_navigation_controls.append(item_spawner_button)
	enemy_spawner_button=_button(navigation,"Enemy Spawner",open_enemy_spawner)
	# Fit the expanded navigation at the game's native viewport and keep
	# every destination reachable on smaller displays and larger UI themes.
	var navigation_scroll:=ScrollContainer.new()
	navigation_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	navigation_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	navigation.add_child(navigation_scroll)
	expedition_navigation_controls.append(navigation_scroll)
	var navigation_sections:=VBoxContainer.new()
	navigation_sections.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	navigation_sections.add_theme_constant_override("separation",8)
	navigation_scroll.add_child(navigation_sections)
	var locations := GridContainer.new()
	locations.columns = 3
	locations.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	locations.add_theme_constant_override("h_separation", 12)
	locations.add_theme_constant_override("v_separation", 8)
	navigation_sections.add_child(locations)
	for target in TELEPORTS:
		_button(locations, target[0], navigate.emit.bind(target[1])).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var floor_count: int = preload("res://expedition/layout_rules.gd").PROCEDURAL_FLOOR_COUNT
	for tier in ["Upper monastery","Middle catacombs","Deep cavern"]:
		var title_label:=Label.new()
		title_label.text=tier
		title_label.add_theme_color_override("font_color",GOLD)
		navigation_sections.add_child(title_label)
		var floor_grid:=GridContainer.new()
		floor_grid.columns=3
		floor_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		floor_grid.add_theme_constant_override("h_separation",12)
		navigation_sections.add_child(floor_grid)
		var tier_index:int=["Upper monastery","Middle catacombs","Deep cavern"].find(tier)
		for floor_index in range(tier_index*3+1,mini(floor_count,tier_index*3+3)+1):
			_button(floor_grid,"Floor %d"%floor_index,navigate.emit.bind("floor:"+str(floor_index))).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(navigation_sections,"Boss-1",navigate.emit.bind("floor:"+str(floor_count+1))).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(navigation_sections,"Boss-2",navigate.emit.bind("floor:"+str(floor_count+2))).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_build_item_spawner()
	_build_enemy_spawner()
	show_teleports(false)

	var actions := HBoxContainer.new()
	settings_actions=actions
	actions.add_theme_constant_override("separation", 14)
	settings_page.add_child(actions)
	back_button = _button(actions, "Back", close_settings)
	_button(actions, "Reset defaults", func():
		_reset_controls()
		for entry in OPTIONS:
			if sliders.has(entry[0]):sliders[entry[0]].value=entry[5]
			else:values[entry[0]]=entry[5]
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
		values.godmode = DEFAULT_GOD_MODE
		god_button.set_pressed_no_signal(DEFAULT_GOD_MODE)
		status.text = "Defaults restored. Save to keep them."
	)
	_button(actions, "Save", _save)
	for button: Button in actions.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(158, 36)
	status = Label.new()
	column.add_child(status)
	tabs.tab_changed.connect(_update_settings_footer)
	_update_settings_footer(tabs.current_tab)

# These are original native-grid tapestries, not enlarged background art.
# At 2x nearest they use the same two logical pixels per texel as inventory icons.
func _build_startup_tapestries(parent: Control) -> void:
	startup_wall=ColorRect.new()
	startup_wall.name="TitleStoneWall"
	startup_wall.mouse_filter=Control.MOUSE_FILTER_IGNORE
	startup_wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	startup_wall.material=_menu_light(false,0.)
	parent.add_child(startup_wall)
	startup_wall.hide()
	for i in 2:
		var hanging := TextureRect.new()
		hanging.name = "MillefleurLeft" if i == 0 else "MillefleurRight"
		var texture_path := "res://art/menu/millefleur_%s.png" % ("left" if i == 0 else "right")
		if ResourceLoader.exists(texture_path): hanging.texture = load(texture_path)
		hanging.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hanging.material=_menu_light(true,float(i)*2.1)
		hanging.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hanging.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hanging.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(hanging)
		hanging.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		var center_x := -440. if i == 0 else 440.
		hanging.offset_left = center_x - 104.
		hanging.offset_right = center_x + 104.
		hanging.offset_top = -252.
		hanging.offset_bottom = 252.
		hanging.hide()
		startup_tapestries.append(hanging)

func _menu_light(banner:bool,phase:float)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=MenuLight
	mat.set_shader_parameter("stone",MenuStone)
	mat.set_shader_parameter("banner",banner)
	mat.set_shader_parameter("phase",phase)
	return mat

func _refresh_startup_tapestries() -> void:
	if startup_wall!=null:startup_wall.visible=startup and main_page.visible
	for hanging in startup_tapestries:
		hanging.visible = startup and main_page.visible

func _build_styles(page:VBoxContainer,saved: Variant) -> void:
	var heading := Label.new()
	heading.text = "Styles"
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
		button.add_theme_stylebox_override("pressed",MenuTheme.pointed_button(Color("413425"),GOLD))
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

func _build_controls(parent:VBoxContainer)->void:
	var head:=HBoxContainer.new()
	parent.add_child(head)
	var title:=Label.new()
	title.text="Action"
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(title)
	for words in ["Primary","Alternate"]:
		var label:=Label.new()
		label.text=words
		label.custom_minimum_size.x=152
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(label)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y=284
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list:=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",4)
	scroll.add_child(list)
	for action:Array in Bindings.ACTIONS:
		var id:String=action[0]
		var row:=HBoxContainer.new()
		list.add_child(row)
		var label:=Label.new()
		label.text=action[1]
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var buttons:Array[Button]=[]
		for slot in 2:
			var button:=_button(row,"",_start_binding.bind(id,slot))
			button.custom_minimum_size=Vector2(146,32)
			buttons.append(button)
		control_buttons[id]=buttons
	var fixed:=Label.new()
	fixed.text="Menu / inventory click-drag: Left mouse  |  Item context: Right mouse"
	fixed.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	list.add_child(fixed)
	control_hint=Label.new()
	control_hint.custom_minimum_size.y=30
	control_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(control_hint)
	_button(parent,"Reset controls",_reset_controls)
	_refresh_controls()

func _refresh_controls()->void:
	for id:String in control_buttons:
		for slot in 2:
			var button:Button=control_buttons[id][slot]
			button.text="Press input..." if id==binding_action and slot==binding_slot else Bindings.describe(Bindings.bindings()[id][slot])

func _start_binding(id:String,slot:int)->void:
	binding_action=id
	binding_slot=slot
	control_hint.text="Press a key or mouse button. Esc cancels; Backspace clears."
	_refresh_controls()

func _cancel_binding(message:="")->void:
	binding_action=""
	binding_slot=-1
	if is_instance_valid(control_hint): control_hint.text=message
	_refresh_controls()

func _reset_controls()->void:
	Bindings.reset()
	values.bindings=Bindings.bindings().duplicate(true)
	_cancel_binding()
	if is_instance_valid(status): status.text="Unsaved changes"

func _notification(what:int)->void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		spawner_ctrl_down = false
		if is_instance_valid(item_spawner_page) and item_spawner_page.visible:
			_update_spawn_cells()

func _input(event:InputEvent)->void:
	if event is InputEventKey and event.physical_keycode == KEY_CTRL:
		spawner_ctrl_down = event.pressed
		if is_instance_valid(item_spawner_page) and item_spawner_page.visible:
			_update_spawn_cells()
	if not binding_release.is_empty() and not event.is_pressed() and Bindings.collides(Bindings.token(event),binding_release):
		binding_release=[]
		get_viewport().set_input_as_handled()
		return
	if binding_action.is_empty() or not visible or not is_instance_valid(tabs) or tabs.current_tab!=controls_tab_index:
		return
	if not (event is InputEventKey or event is InputEventMouseButton): return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo(): return
	var pair:=Bindings.token(event)
	if pair.is_empty(): return
	binding_release=pair
	if event is InputEventKey and event.physical_keycode==KEY_ESCAPE:
		_cancel_binding()
		return
	if event is InputEventKey and event.physical_keycode in [KEY_BACKSPACE,KEY_DELETE]:
		pair=[]
	var issue:=Bindings.set_slot(binding_action,binding_slot,pair)
	if not issue.is_empty():
		control_hint.text=issue+" Choose another input, or Esc to cancel."
		return
	values.bindings=Bindings.bindings().duplicate(true)
	_cancel_binding()
	status.text="Unsaved changes"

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
	if key=="mouse_sensitivity": get_tree().root.get_node("GamePointer").set_sensitivity(slider.value)
	var readout := Label.new()
	readout.custom_minimum_size.x = 53
	var fmt := "%.0f" if key in ["jump_cost", "distance", "attack_linger_frames"] else "%.2f×"
	if key in ["tube_strength","sword_tattering"]: fmt="%.0f%%"
	if key=="mouse_sensitivity":
		fmt="%.2fx"
		slider.tooltip_text="Combat and Sprite Studio Test pointer speed. Menus and world travel use the normal desktop mouse; 1.00x keeps native motion everywhere."
		label.tooltip_text=slider.tooltip_text
	if key=="sword_tattering":
		slider.tooltip_text="Sprite Studio preview only. In gameplay, trail tattering reflects sword sharpness or mace condition automatically."
		label.tooltip_text=slider.tooltip_text
	var scale_factor:=100. if key in ["tube_strength","sword_tattering"] else 1.
	readout.text = fmt % (slider.value*scale_factor)
	row.add_child(readout)
	slider.value_changed.connect(func(value: float):
		values[key] = value
		if key=="mouse_sensitivity": get_tree().root.get_node("GamePointer").set_sensitivity(value)
		readout.text = fmt % (value*scale_factor)
		status.text = "Unsaved changes"
	)

func _build_item_spawner() -> void:
	item_spawner_page=_page(settings_page)
	var page:=_settings_padding(item_spawner_page)
	item_spawner_page.hide()
	var scroller:=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	page.add_child(scroller)
	spawn_grid=GridContainer.new()
	spawn_grid.columns=7
	spawn_grid.add_theme_constant_override("h_separation",6)
	spawn_grid.add_theme_constant_override("v_separation",6)
	scroller.add_child(spawn_grid)
	_button(page,"Back to Navigation",open_navigation)
	spawn_tooltip=PanelContainer.new()
	spawn_tooltip.theme=panel.theme
	spawn_tooltip.add_theme_stylebox_override("panel",MenuTheme.button(Color("161611"),Color("a68a59")))
	spawn_tooltip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	spawn_tooltip.z_index=100
	spawn_tooltip_label=Label.new()
	spawn_tooltip_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	spawn_tooltip.add_child(spawn_tooltip_label)
	add_child(spawn_tooltip)
	spawn_tooltip.hide()
	spawn_dye_panel=PanelContainer.new()
	spawn_dye_panel.theme=panel.theme
	spawn_dye_panel.add_theme_stylebox_override("panel",MenuTheme.window(10.))
	spawn_dye_panel.z_index=99
	add_child(spawn_dye_panel)
	var colors:=VBoxContainer.new()
	colors.custom_minimum_size.x=168.
	colors.add_theme_constant_override("separation",10)
	spawn_dye_panel.add_child(colors)
	spawn_dye_title=Label.new()
	spawn_dye_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	spawn_dye_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	spawn_dye_title.add_theme_color_override("font_color",GOLD)
	colors.add_child(spawn_dye_title)
	spawn_dye_preview=TextureRect.new()
	spawn_dye_preview.custom_minimum_size=Vector2(64,64)
	spawn_dye_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	spawn_dye_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spawn_dye_preview.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	colors.add_child(spawn_dye_preview)
	spawn_dye_grid=GridContainer.new()
	spawn_dye_grid.columns=4
	spawn_dye_grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	colors.add_child(spawn_dye_grid)
	spawn_dye_add=_button(colors,"Add",_grant_dyed_item)
	spawn_dye_panel.hide()
	item_spawner_page.visibility_changed.connect(func():
		if not item_spawner_page.is_visible_in_tree():_close_spawn_dyes())
	_update_spawn_cells()

func _ensure_item_spawn_cells()->void:
	if not spawn_cells.is_empty():return
	for id:String in Gear.spawn_ids():
		var cell:=Button.new()
		cell.custom_minimum_size=Vector2(76,66)
		cell.set_meta("spawn_id",id)
		cell.icon=spawn_art.icon(id)
		cell.expand_icon=true
		cell.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		cell.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		cell.pressed.connect(_grant_spawn_choice.bind(id))
		cell.gui_input.connect(_spawn_color_click.bind(cell,id))
		spawn_grid.add_child(cell)
		spawn_cells[id]=cell

func _close_spawn_dyes()->void:
	if is_instance_valid(spawn_dye_panel):spawn_dye_panel.hide()
	if is_instance_valid(panel) and panel.get_parent() is CenterContainer:panel.get_parent().offset_right=0.
	spawn_dye_id=""
	spawn_dye_value=null

func _spawn_color_click(event:InputEvent,cell:Button,id:String)->void:
	if not event is InputEventMouseButton or not event.pressed:return
	if event.button_index==MOUSE_BUTTON_LEFT and cell.disabled and not spawn_dye_id.is_empty() and spawn_dye_id!=id:_close_spawn_dyes();return
	if event.button_index!=MOUSE_BUTTON_RIGHT:return
	cell.accept_event()
	_close_spawn_dyes()
	if not _spawn_host_available() or not studio_host.can_spawn_item(id,1):return
	var choices:=Gear.Dyes.choices(id)
	if choices.is_empty():return
	spawn_dye_id=id
	spawn_dye_title.text=Gear.item_info(id).label
	for child in spawn_dye_grid.get_children():
		spawn_dye_grid.remove_child(child);child.queue_free()
	for choice:Dictionary in choices:
		var swatch:=Button.new()
		swatch.custom_minimum_size=Vector2(34,32)
		swatch.tooltip_text=choice.name
		swatch.toggle_mode=true
		var group:ButtonGroup=spawn_dye_grid.get_child(0).button_group if spawn_dye_grid.get_child_count()>0 else ButtonGroup.new()
		swatch.button_group=group
		for state:String in ["normal","hover","pressed","hover_pressed","focus"]:
			var skin:=MenuTheme.pointed_compact(choice.swatch,GOLD if state!="normal" else choice.swatch.darkened(.25))
			skin.set_content_margin_all(0.)
			swatch.add_theme_stylebox_override(state,skin)
		swatch.pressed.connect(func():_select_spawn_dye(choice.value))
		spawn_dye_grid.add_child(swatch)
	spawn_dye_grid.get_child(0).set_pressed_no_signal(true)
	_select_spawn_dye(choices[0].value)
	spawn_dye_panel.reset_size()
	spawn_dye_panel.show()
	_position_spawn_dyes()

func _select_spawn_dye(value:Variant)->void:
	spawn_dye_value=value
	spawn_dye_preview.texture=spawn_art.icon_variant(spawn_dye_id,value)

func _position_spawn_dyes()->void:
	if not spawn_dye_panel.visible:return
	var extent:=spawn_dye_panel.get_combined_minimum_size()
	spawn_dye_panel.size=extent
	var view:=get_viewport().get_visible_rect().size
	var main:=panel.get_global_rect()
	# Shift the centered spawner only as much as required at narrow
	# viewports; preserve its grid and ordinary centered location on close.
	var unshifted_right:=view.x*.5+main.size.x*.5
	var shift:=clampf(unshifted_right+6.+extent.x+8.-view.x,0.,maxf(0.,(view.x-main.size.x)*.5-8.))
	if panel.get_parent() is CenterContainer:panel.get_parent().offset_right=-shift*2.
	spawn_dye_panel.position=Vector2(minf(main.end.x+6.,view.x-extent.x-8.),clampf(main.position.y+50.,8.,maxf(8.,view.y-extent.y-8.)))

func _grant_dyed_item()->void:
	if spawn_dye_id.is_empty() or not _spawn_host_available():return
	var id:=spawn_dye_id
	var value:Variant=spawn_dye_value
	_close_spawn_dyes()
	studio_host.spawn_item(id,1,value)
	_update_spawn_cells()

func _build_enemy_spawner()->void:
	enemy_spawner_page=_page(settings_page)
	var page:=_settings_padding(enemy_spawner_page)
	enemy_spawner_page.hide()
	var scroller:=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	page.add_child(scroller)
	var grid:=GridContainer.new()
	grid.columns=3
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	scroller.add_child(grid)
	enemy_spawner_grid=grid
	# Catalog artwork is needed only on the first actual spawner visit.
	_button(page,"Back to Navigation",open_navigation)

func _ensure_enemy_spawn_cells(ids:Array)->void:
	for id:String in ids:
		if enemy_spawn_cells.has(id):continue
		var cell:=EnemySpawnCell.new()
		cell.configure(id)
		# A warm neutral panel makes the nearly black demon readable
		# without changing its authored pigment or native sprite scale.
		var card:=MenuTheme.pointed_button(Color("373632"),Color("615748"))
		cell.add_theme_stylebox_override("normal",card)
		cell.add_theme_stylebox_override("hover",MenuTheme.pointed_button(Color("494037"),MenuTheme.GOLD))
		cell.pressed.connect(_spawn_enemy_choice.bind(id))
		enemy_spawner_grid.add_child(cell)
		enemy_spawn_cells[id]=cell

func _enemy_spawn_stage()->Node:
	if is_instance_valid(game) and game.has_method("spawn_random") and game.hp>0: return game
	if _spawn_host_available() and studio_host._in_floor():
		var floor:Node=studio_host.stage
		if is_instance_valid(floor) and floor.has_method("spawn_random") and floor.hp>0: return floor
	return null

func _update_enemy_spawn_cells()->void:
	var stage:=_enemy_spawn_stage()
	var available:=is_instance_valid(stage)
	enemy_spawner_button.disabled=not available
	for cell:Button in enemy_spawn_cells.values():
		cell.disabled=not available or stage.enemies.size()>=stage.MAX_ENEMIES

func _spawn_enemy_choice(id:String)->void:
	var stage:=_enemy_spawn_stage()
	if not is_instance_valid(stage): return
	stage.spawn_random(id,true)
	_update_enemy_spawn_cells()

func open_enemy_spawner()->void:
	if not is_instance_valid(_enemy_spawn_stage()): return
	_ensure_enemy_spawn_cells(EnemySpawnCell.ids())
	show_settings(false)
	tabs.hide()
	enemy_spawner_page.show()
	title.text="Enemy Spawner"
	_update_settings_footer(tabs.current_tab)
	_update_enemy_spawn_cells()

func _spawn_host_available() -> bool:
	return is_instance_valid(studio_host) and studio_host.has_method("spawn_item") and not studio_host.run.is_empty() and studio_host.run.hp>0

func _update_spawn_cells() -> void:
	if spawn_cells.is_empty():return
	var host_available:=_spawn_host_available()
	spawn_art.configure(studio_host.inventory.appearance if host_available else {})
	for id:String in spawn_cells:
		var cell:Button=spawn_cells[id]
		cell.icon=spawn_art.icon(id)
		var quantity:=10 if spawner_ctrl_down and (id=="gold" or Gear.stackable(id)) else 1
		cell.disabled=not host_available or not studio_host.can_spawn_item(id,quantity)
		cell.modulate=Color("777777") if cell.disabled else Color.WHITE

# The game has its own pointer; use its viewport position rather than
# creating an OS-tooltip popup above the reticle. Scrolled-off cells are
# never hoverable. The tooltip only contains the exact catalogue name.
func _process(_delta:float)->void:
	if startup_wall!=null and startup_wall.is_visible_in_tree():
		startup_scene_clock+=_delta
		startup_wall.material.set_shader_parameter("clock",startup_scene_clock)
		for hanging in startup_tapestries:
			hanging.material.set_shader_parameter("clock",startup_scene_clock)
	if not is_instance_valid(spawn_tooltip):return
	if is_instance_valid(spawn_dye_panel) and spawn_dye_panel.visible:_position_spawn_dyes()
	if not visible or not item_spawner_page.is_visible_in_tree():
		spawn_tooltip.hide()
		return
	var pointer=get_node_or_null("/root/GamePointer")
	var at:Vector2=pointer.pointer_position if is_instance_valid(pointer) else get_viewport().get_mouse_position()
	var cell:=_spawn_cell_at(at)
	if not is_instance_valid(cell):
		spawn_tooltip.hide()
		return
	var label:String=Gear.item_info(str(cell.get_meta("spawn_id"))).label
	if spawn_tooltip_label.text!=label:
		spawn_tooltip_label.text=label
		spawn_tooltip.reset_size()
	spawn_tooltip.show()
	var limit:=get_viewport().get_visible_rect().size-spawn_tooltip.get_combined_minimum_size()-Vector2(8,8)
	spawn_tooltip.position=(at+Vector2(14,18)).clamp(Vector2(8,8),limit.max(Vector2(8,8)))

func _spawn_cell_at(point:Vector2)->Button:
	return MenuTheme.regular_grid_child_at(spawn_grid,spawn_grid.get_parent() as ScrollContainer,point) as Button

func _grant_spawn_choice(id:String) -> void:
	_close_spawn_dyes()
	if not _spawn_host_available(): return
	var quantity:=10 if spawner_ctrl_down and (id=="gold" or Gear.stackable(id)) else 1
	studio_host.spawn_item(id,quantity)
	_update_spawn_cells()

func open_item_spawner() -> void:
	_close_spawn_dyes()
	if not _spawn_host_available(): return
	# Configure before the first icon build, so the active crest and cloth
	# do not invalidate and repaint the dynamic subset immediately after.
	spawn_art.configure(studio_host.inventory.appearance)
	_ensure_item_spawn_cells()
	show_settings(false)
	tabs.hide()
	item_spawner_page.show()
	title.text="Item Spawner"
	_update_settings_footer(tabs.current_tab)
	_update_spawn_cells()

func show_teleports(available: bool) -> void:
	expedition_navigation_available=available
	cycle_picker.visible=available and is_instance_valid(studio_host) and not studio_host.run.is_empty()
	if cycle_picker.visible:
		cycle_picker.select(cycle_picker.get_item_index(int(studio_host.run.cycle_seconds)))
	_update_navigation()
	if not available and item_spawner_page.visible:
		item_spawner_page.hide()
		tabs.show()
	if not is_instance_valid(_enemy_spawn_stage()) and enemy_spawner_page.visible:
		enemy_spawner_page.hide()
		tabs.show()

func _update_navigation()->void:
	var arena_available:=is_instance_valid(game)
	tabs.set_tab_hidden(teleport_tab,not expedition_navigation_available and not arena_available)
	for control:Control in expedition_navigation_controls:
		control.visible=expedition_navigation_available
	enemy_spawner_button.visible=expedition_navigation_available or arena_available
	if is_instance_valid(dungeon_navigation_button):
		dungeon_navigation_button.visible=arena_available

func _update_settings_footer(index:int)->void:
	var navigation_like:=item_spawner_page.visible or enemy_spawner_page.visible or index==teleport_tab
	# Navigation has no action buttons, but its scrollable content takes
	# the space they would occupy rather than shrinking the framed window.
	settings_actions.visible=not navigation_like
	status.visible=not navigation_like
	var separation:int=(status.get_parent() as BoxContainer).get_theme_constant("separation")+settings_page.get_theme_constant("separation")
	var footer_height:float=settings_actions.get_combined_minimum_size().y+status.get_combined_minimum_size().y+separation
	var content_height:float=tabs.get_minimum_size().y+footer_height
	tabs.custom_minimum_size.y=content_height if navigation_like else 0.
	item_spawner_page.custom_minimum_size.y=content_height
	enemy_spawner_page.custom_minimum_size.y=content_height

func show_startup() -> void:
	startup = true
	visible = true
	panel.custom_minimum_size = Vector2(560, 290)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	MenuTheme.heading(title,44)
	title.text = "Lord's Will"
	status.text = ""
	status.hide()
	main_page.show()
	codex_page.hide()
	_refresh_startup_tapestries()
	pause_page.hide()
	settings_page.hide()
	main_button.grab_focus()

func show_codex()->void:
	if not startup: return
	visible=true
	panel.custom_minimum_size=Vector2(720,460)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	MenuTheme.heading(title,30)
	title.text="Codex"
	status.text=""
	status.hide()
	main_page.hide()
	pause_page.hide()
	settings_page.hide()
	for child in codex_rows.get_children():
		codex_rows.remove_child(child)
		child.queue_free()
	var records:=codex_store.codex()
	if records.is_empty():
		var empty:=Label.new()
		empty.text="No outcomes recorded."
		codex_rows.add_child(empty)
	for entry:Dictionary in records:
		var profile:Dictionary=entry.get("profile",{})
		var identity:=("%s %s"%[profile.get("name",""),profile.get("cognomen","")]).strip_edges()
		var row:=Label.new()
		row.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		row.text="%s\n%s   |   Floor %d   |   Seed %d"%[identity,entry.get("outcome",""),entry.get("depth",0),entry.get("seed",0)]
		codex_rows.add_child(row)
	codex_page.show()
	codex_page.get_child(-1).grab_focus()

func show_pause() -> void:
	startup = false
	_restore_panel_size()
	title.text = "Paused"
	status.show()
	visible = true
	main_page.hide()
	codex_page.hide()
	pause_page.show()
	settings_page.hide()
	_update_navigation()
	dungeon_exit_button.visible = launch_requested.has_connections()
	resume_button.grab_focus()

func _vitals_stage()->Node:
	if is_instance_valid(game) and game.has_method("player_mounted"):return game
	if is_instance_valid(studio_host) and is_instance_valid(studio_host.stage) and studio_host.stage.has_method("player_mounted"):return studio_host.stage
	return null

func _build_vitals_debug(parent:Control)->void:
	vitals_debug_toggle=CheckButton.new()
	vitals_debug_toggle.text="Preview organ HUD values"
	vitals_debug_toggle.tooltip_text="Test the HUD without altering combat values or the expedition save. Turn off to restore live readings."
	parent.add_child(vitals_debug_toggle)
	vitals_debug_toggle.toggled.connect(func(enabled:bool):
		var stage:=_vitals_stage()
		if is_instance_valid(stage):stage.hud.enable_debug_vitals(enabled)
		_refresh_vitals_debug())
	for key in ["health","stamina","sanity","sinfulness"]:
		var row:=HBoxContainer.new()
		parent.add_child(row)
		var label:=Label.new()
		label.text=key.capitalize()+" (preview)"
		label.custom_minimum_size.x=225.
		row.add_child(label)
		var slider:=HSlider.new()
		slider.min_value=0.;slider.max_value=100.;slider.step=1.
		slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		vitals_debug_sliders[key]=slider
		row.add_child(slider)
		var readout:=Label.new()
		readout.custom_minimum_size.x=53.
		row.add_child(readout)
		vitals_debug_readouts[key]=readout
		slider.value_changed.connect(func(value:float):
			var stage:=_vitals_stage()
			if is_instance_valid(stage):stage.hud.set_debug_vital(key,value*.01)
			readout.text="%d%%"%roundi(value))
	_refresh_vitals_debug()

func _refresh_vitals_debug()->void:
	if not is_instance_valid(vitals_debug_toggle):return
	var stage:=_vitals_stage()
	var valid:bool=is_instance_valid(stage) and stage.hp>0
	var enabled:bool=valid and not stage.hud.debug_vitals.is_empty()
	vitals_debug_toggle.disabled=not valid
	vitals_debug_toggle.set_pressed_no_signal(enabled)
	var values:Dictionary=stage.hud.displayed_vitals() if valid else {"health":1.,"stamina":1.,"sanity":1.,"sinfulness":0.}
	for key in vitals_debug_sliders:
		var slider:HSlider=vitals_debug_sliders[key]
		slider.editable=enabled
		slider.set_value_no_signal(float(values[key])*100.)
		vitals_debug_readouts[key].text="%d%%"%roundi(slider.value)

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
	codex_page.hide()
	pause_page.hide()
	settings_page.show()
	item_spawner_page.hide()
	enemy_spawner_page.hide()
	tabs.show()
	_update_navigation()
	for button in admin_buttons:
		button.disabled = not is_instance_valid(game)
	spawn_destructibles_button.disabled=not is_instance_valid(_destructible_floor())
	regenerate_level_button.disabled=not is_instance_valid(studio_host) or not studio_host.can_regenerate_floor()
	_update_enemy_spawn_cells()
	limitless_button.visible=is_instance_valid(game) # Developer-only arena fixture.
	limitless_button.set_pressed_no_signal(is_instance_valid(game) and game.limitless)
	god_button.set_pressed_no_signal(values.godmode)
	_refresh_vitals_debug()
	if reset_tab:
		tabs.current_tab = 0
	_update_settings_footer(tabs.current_tab)

func _restore_panel_size() -> void:
	panel.custom_minimum_size = Vector2(700, 620)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	MenuTheme.heading(title,30)

func open_navigation() -> void:
	show_settings()
	tabs.current_tab = teleport_tab

func close_settings() -> void:
	if item_spawner_page.visible or enemy_spawner_page.visible:
		open_navigation()
		return
	if startup:
		show_startup()
	elif is_instance_valid(game):
		show_pause()
	else:
		hide()
		settings_closed.emit()

func open_studio() -> void:
	if is_instance_valid(studio): return
	var editor=load("res://sprite_studio.gd").new()
	editor.model.set_sword_tattering(float(values.get("sword_tattering",0.)))
	studio=editor
	# Only read a detached preview of the current gear. No live equip or
	# checkpoint callback can be reached from this panel or its test area.
	var source
	if is_instance_valid(studio_host) and "inventory" in studio_host:
		source=studio_host.inventory
		studio_input_stage=studio_host.stage
	elif is_instance_valid(game) and "inventory" in game:
		source=game.inventory
		studio_input_stage=game
	if not studio_setup.is_empty():
		editor.restore_detached_setup(studio_setup)
	elif source!=null:
		editor.model.equip(source.body.duplicate(true))
		# Keep a genuinely held lamp’s own switch, but never inherit a
		# backpack-mounted lamp or block a new handheld light choice.
		editor.model.lantern_lit=source.is_lit("lantern") if "lantern" in source.body.values() else true
		editor.model.look.merge(source.appearance.duplicate(true),true)
		editor.strip_preview_accessories()
	if is_instance_valid(studio_input_stage):
		studio_input_flags=Vector2i(int(studio_input_stage.is_processing_input()),int(studio_input_stage.is_processing_unhandled_input()))
		studio_input_stage.set_process_input(false)
		studio_input_stage.set_process_unhandled_input(false)
	editor.theme=panel.theme
	editor.closed.connect(close_studio)
	editor.test_requested.connect(open_studio_test)
	editor.return_requested.connect(return_studio_game)
	panel.hide()
	add_child(editor)

func open_studio_test()->void:
	if not is_instance_valid(studio) or is_instance_valid(studio_test): return
	var area=load("res://sprite_test_area.gd").new()
	area.configure_preview(studio.active_preview_model(),studio.body_type,values)
	area.return_to_studio.connect(close_studio_test)
	area.return_to_game.connect(return_studio_game)
	studio.hide()
	studio.set_process(false)
	studio_test=area
	add_child(area)

func close_studio_test()->void:
	if not is_instance_valid(studio_test): return
	studio_test.set_physics_process(false)
	studio_test.set_process_unhandled_input(false)
	studio_test.hide()
	studio_test.queue_free()
	studio_test=null
	if is_instance_valid(studio):
		studio.show()
		studio.set_process(true)

func close_studio() -> void:
	close_studio_test()
	if is_instance_valid(studio):
		studio_setup=studio.detached_setup()
		studio.hide()
		studio.queue_free()
	studio=null
	if is_instance_valid(studio_input_stage):
		studio_input_stage.set_process_input(bool(studio_input_flags.x))
		studio_input_stage.set_process_unhandled_input(bool(studio_input_flags.y))
	studio_input_stage=null
	panel.show()

func return_studio_game()->void:
	close_studio()
	if startup: show_startup()
	else: _resume()

func escape() -> void:
	if is_instance_valid(studio_test):
		close_studio_test()
	elif is_instance_valid(studio):
		close_studio()
	elif codex_page.visible:
		show_startup()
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
