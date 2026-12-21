extends Control

signal back_requested
signal character_confirmed(profile: Dictionary)

const CATALOG_PATH := "res://data/character_creator.json"
const Studio=preload("res://heraldry_studio.gd")
const Heraldry=preload("res://heraldry.gd")
const CHOICES := {
	"skinTone": ["lightest", "medium", "darkest"],
	"hairstyle": ["short", "long", "bald", "shaved", "tonsure"],
	"hairColor": ["brown", "blonde", "dark", "red", "gray", "white"],
	"beard": ["none", "short", "full"],
}
const SKIN := {"lightest": Color("c29c78"), "medium": Color("a07252"), "darkest": Color("735039")}
const HAIR := {
	"brown": Color("604737"), "blonde": Color("ae9362"), "dark": Color("29252a"),
	"red": Color("96513d"), "gray": Color("888782"), "white": Color("c0bdb0"),
}
const INK := Color("eee5ce")
const QUIET := Color("c2baaa")
const GOLD := Color("d2ac70")
const WARNING := Color("e99573")
const UNKNOWN := "This name was not recognized. Continue without a patron saint?"

var profile: Dictionary = {}
var expedition_setup := false
var seed_override := ""
var _data: Dictionary = {}
var _names: Dictionary = {}
var _roster: Dictionary = {}
var _aliases: Dictionary = {}
var _rejected: Dictionary = {}
var _feature_names: Dictionary = {}
var _choices: Dictionary = {}
var _name_edit: LineEdit
var _cognomen: LineEdit
var _name_feedback: Label
var _cognomen_note: Label
var _identity_title: Label
var _unlocked: Label
var _result: Label
var _continue: Button
var _portrait: Control
var _crest_view:=TextureRect.new()
var _crest_roll:Button
var _crest:=""
var _custom:={}
var _studio_button:Button
var studio:Control
var _confirmation: ConfirmationDialog


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_catalog()
	_build_ui()
	_refresh_name()
	_refresh_appearance()


func dismiss_prompt() -> bool:
	if is_instance_valid(studio):
		studio.close()
		return true
	if not _confirmation.visible:
		return false
	_confirmation.hide()
	return true


func _load_catalog() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	if parsed is Dictionary:
		_data = parsed
	for row in _data.get("saintNames", []):
		_names[_normalize(row.name)] = row
	for row in _data.get("significantNames", []):
		_roster[_normalize(row.name)] = row
	for row in _data.get("aliases", []):
		_aliases[_normalize(row.input)] = row
	for value in _data.get("rejectedInputs", []):
		_rejected[_normalize(value)] = true
	for value in _data.get("cognomens", {}).get("feature", []):
		_feature_names[value] = true
	for group in _data.get("appearanceMap", {}).values():
		for values in group.values():
			for value in values:
				_feature_names[value] = true


func _normalize(value: String) -> String:
	var replacements: Dictionary = _data.get("normalizationMap", {})
	var key := ""
	for ch in value:
		var code: int = ch.unicode_at(0)
		if code >= 65 and code <= 90:
			key += ch.to_lower()
		elif (code >= 97 and code <= 122) or (code >= 48 and code <= 57):
			key += ch
		elif code > 127:
			key += replacements.get(ch, "")
	return key


func _panel_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	return style


func _build_ui() -> void:
	var colors := Theme.new()
	var face := preload("res://interface_font.tres")

	colors.default_font = face
	colors.default_font_size = 19
	colors.set_color("font_color", "Label", INK)
	colors.set_color("font_color", "Button", INK)
	colors.set_color("font_color", "OptionButton", INK)
	colors.set_stylebox("panel", "PanelContainer", _panel_style(Color("171716"), Color("625442")))
	for control_type in ["Button", "OptionButton"]:
		colors.set_stylebox("normal", control_type, _panel_style(Color("22211e"), Color("625442")))
		colors.set_stylebox("hover", control_type, _panel_style(Color("302a22"), Color("a18455")))
		colors.set_stylebox("pressed", control_type, _panel_style(Color("3c3123"), Color("d2ac70")))
	theme = colors

	var backdrop := ColorRect.new()
	backdrop.color = Color("10100f")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := MarginContainer.new()
	add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top", "bottom", "left", "right"]:
		outer.add_theme_constant_override("margin_" + side, 55)
	var layout := _column(outer, 18)
	var header := HBoxContainer.new()
	layout.add_child(header)
	var title := _label(header, "Character Creator", 32, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header, "Back", func(): back_requested.emit())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(columns)

	var identity := _section(columns, "Identity")
	_identity_title = _label(identity, "", 30, GOLD)
	_identity_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var rolls := HBoxContainer.new()
	identity.add_child(rolls)
	_button(rolls, "Roll Name", _roll_name).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(rolls, "Roll Cognomen", _roll_cognomen).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var details := HBoxContainer.new()
	details.add_theme_constant_override("separation", 16)
	identity.add_child(details)
	var name_column := _column(details, 8)
	var cognomen_column := _column(details, 8)
	name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cognomen_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(name_column, "Name")
	_name_edit = _field(name_column, profile.get("name", "John"), true)
	_name_feedback = _label(name_column, "", 17, QUIET, true)
	_name_feedback.custom_minimum_size.y = 70
	_label(cognomen_column, "Cognomen")
	_cognomen = _field(cognomen_column, profile.get("cognomen", "The Brave"), false)
	_cognomen_note = _label(cognomen_column, "Roll from generic and appearance-linked cognomens.", 17, QUIET, true)
	_cognomen_note.custom_minimum_size.y = 44
	_label(identity, "Coat of Arms", 23, GOLD)
	var arms:=HBoxContainer.new()
	identity.add_child(arms)
	_crest_view.custom_minimum_size=Vector2(112,128)
	_crest_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_crest_view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crest_view.texture_filter=TEXTURE_FILTER_NEAREST
	arms.add_child(_crest_view)
	var actions:=_column(arms,8)
	_studio_button=_button(actions,"Edit crest",_open_studio.bind(false))
	_crest_roll=_button(actions,"Roll arms",_roll_crest)
	_crest=Heraldry.profile_id(profile)
	_custom=profile.get("arms",{}).duplicate(true)
	_refresh_arms()
	_continue = _button(identity, "Continue", _submit)
	_result = _label(identity, "", 17, GOLD, true)

	var appearance := _section(columns, "Appearance")
	var appearance_layout := HBoxContainer.new()
	appearance_layout.add_theme_constant_override("separation", 18)
	appearance.add_child(appearance_layout)
	var fields := _column(appearance_layout, 8)
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_select(fields, "Skin tone", "skinTone", ["Light", "Medium", "Dark"])
	_select(fields, "Hairstyle", "hairstyle", ["Short", "Long", "Bald", "Shaved", "Tonsure"])
	_select(fields, "Hair color", "hairColor", ["Brown", "Blonde", "Dark", "Red", "Gray", "White"])
	_select(fields, "Beard", "beard", ["None", "Short", "Full"])
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(148, 180)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait.draw.connect(_draw_portrait)
	appearance_layout.add_child(_portrait)
	_label(appearance, "Unlocked cognomens", 19, GOLD)
	_unlocked = _label(appearance, "", 17, QUIET, true)
	if _roster.is_empty():
		_label(layout, "Name data is unavailable.", 16, QUIET)

	if expedition_setup:
		var seed_field := LineEdit.new()
		seed_field.placeholder_text = "World seed (optional)"
		seed_field.max_length = 11
		seed_field.text = seed_override
		seed_field.text_changed.connect(func(value: String): seed_override = value)
		identity.add_child(seed_field)

	_confirmation = ConfirmationDialog.new()
	_confirmation.theme = colors
	_confirmation.title = "Continue without a patron?"
	_confirmation.dialog_text = UNKNOWN
	_confirmation.ok_button_text = "Continue"
	_confirmation.confirmed.connect(func(): _confirm({}))
	add_child(_confirmation)
	_name_edit.text_changed.connect(func(_value: String): _refresh_name())
	_name_edit.text_submitted.connect(func(_value: String): _submit())


func _label(parent: Control, words: String, size_px := 19, color := INK, wrap := false) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _column(parent: Control, separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	parent.add_child(column)
	return column


func _section(parent: Control, heading: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var margin := MarginContainer.new()
	panel.add_child(margin)
	for side in ["top", "bottom", "left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	var column := _column(margin, 9)
	_label(column, heading, 23, GOLD)
	return column


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(103, 37)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _field(parent: Control, initial: String, editable: bool) -> LineEdit:
	var field := LineEdit.new()
	field.text = initial
	field.editable = editable
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field

func _refresh_identity_title() -> void:
	_identity_title.text = ("%s %s" % [_name_edit.text.strip_edges(), _cognomen.text]).strip_edges()


func _select(parent: Control, caption: String, key: String, labels: Array) -> void:
	_label(parent, caption)
	var control := OptionButton.new()
	for item in labels:
		control.add_item(item)
	var options: Array = CHOICES[key]
	var appearance: Dictionary = profile.get("appearance", {})
	control.select(maxi(0, options.find(appearance.get(key, options[0]))))
	control.item_selected.connect(func(_choice: int): _refresh_appearance())
	_choices[key] = control
	parent.add_child(control)


func _appearance() -> Dictionary:
	var selected := {}
	for key in _choices:
		selected[key] = CHOICES[key][_choices[key].selected]
	return selected


func _appearance_cognomens(selected: Dictionary) -> Array:
	var appearance_map: Dictionary = _data.get("appearanceMap", {})
	var terms: Dictionary = {}
	for dimension in ["skinTone", "hairstyle", "hairColor", "beard"]:
		if dimension == "hairColor" and selected.hairstyle in ["bald", "shaved"]:
			continue
		if dimension == "beard" and selected.beard == "none":
			continue
		var value: String = selected.hairColor if dimension == "beard" else selected[dimension]
		for term in appearance_map.get(dimension, {}).get(value, []):
			terms[term] = true
	return terms.keys()


func _refresh_appearance() -> void:
	var terms := _appearance_cognomens(_appearance())
	if _feature_names.has(_cognomen.text) and not terms.has(_cognomen.text):
		_cognomen.text = "The Brave"
		_cognomen_note.text = "The previous cognomen no longer matches the appearance."
		_refresh_identity_title()
	_unlocked.text = "None unlocked" if terms.is_empty() else ", ".join(terms)
	_result.text = ""
	_portrait.queue_redraw()


func _refresh_arms() -> void:
	_studio_button.text="Edit crest" if _crest!="" else "Heraldry Studio"
	_crest_view.texture=Heraldry.shield_icon(_crest)
	if _custom.has("png"):
		var img:=Image.new()
		if img.load_png_from_buffer(Marshalls.base64_to_raw(_custom.png))==OK:
			_crest_view.texture=ImageTexture.create_from_image(img)
	_studio_button.tooltip_text=str(_custom.get("project",{}).get("name","Design your arms"))

func _roll_crest() -> void:
	_custom=Studio.render_arms(Studio.random_project())
	_crest=Heraldry.register(_custom)
	_refresh_arms()
	_result.text="Choose Continue to save these arms."

func _open_studio(roll: bool) -> void:
	if is_instance_valid(studio): return
	studio=Studio.new()
	add_child(studio)
	studio.finished.connect(func(data: Dictionary,error: String):
		studio=null
		_result.text=error
		if not data.is_empty():
			_custom=data
			_crest=Heraldry.register(data)
			_result.text="Choose Continue to save these arms."
			_refresh_arms()
			_portrait.queue_redraw()
		_studio_button.grab_focus()
	)
	studio.open(_custom.get("project",Heraldry.starter(_crest)),roll,_custom)


func _draw_portrait() -> void:
	var selected := _appearance()
	var skin: Color = SKIN[selected.skinTone]
	var hair: Color = HAIR[selected.hairColor]
	_portrait.draw_rect(Rect2(Vector2.ZERO, _portrait.size), Color("100f0e"))
	_portrait.draw_rect(Rect2(36, 124, 76, 36), Color("45413b"))
	_portrait.draw_rect(Rect2(60, 109, 28, 29), skin.darkened(0.25))
	if selected.hairstyle == "long":
		_portrait.draw_rect(Rect2(38, 40, 72, 92), hair)
	_portrait.draw_rect(Rect2(48, 47, 52, 70), skin)
	_portrait.draw_rect(Rect2(42, 69, 64, 15), skin)
	_portrait.draw_rect(Rect2(54, 117, 40, 8), skin.darkened(0.11))
	match selected.hairstyle:
		"short", "long":
			_portrait.draw_rect(Rect2(46, 37, 56, 20), hair)
			_portrait.draw_rect(Rect2(46, 51, 8, 15), hair)
			_portrait.draw_rect(Rect2(94, 51, 8, 15), hair)
		"shaved":
			_portrait.draw_rect(Rect2(49, 45, 50, 7), skin.lerp(hair, 0.30))
		"tonsure":
			_portrait.draw_rect(Rect2(46, 51, 9, 17), hair)
			_portrait.draw_rect(Rect2(93, 51, 9, 17), hair)
			_portrait.draw_rect(Rect2(53, 46, 42, 6), hair)
	_portrait.draw_rect(Rect2(58, 76, 9, 4), Color("292523"))
	_portrait.draw_rect(Rect2(81, 76, 9, 4), Color("292523"))
	_portrait.draw_rect(Rect2(72, 87, 6, 9), skin.darkened(0.20))
	match selected.beard:
		"short":
			_portrait.draw_rect(Rect2(57, 107, 34, 15), hair)
		"full":
			_portrait.draw_rect(Rect2(50, 98, 48, 22), hair)
			_portrait.draw_rect(Rect2(57, 119, 34, 13), hair)
	_portrait.draw_rect(Rect2(67, 103, 14, 3), skin.darkened(0.34))


func _name_status() -> Dictionary:
	var key := _normalize(_name_edit.text.strip_edges())
	if key.is_empty():
		return {"kind": "empty", "message": "Enter a name to check for a patron saint."}
	var special: Dictionary = _data.get("specialNameRules", {"jesus": "Choose a different name."})
	if special.has(key):
		return {"kind": "blocked", "message": special[key]}
	if _rejected.has(key):
		return {"kind": "unknown", "message": UNKNOWN}
	var alias: Dictionary = _aliases.get(key, {})
	var direct: Dictionary = _names.get(key, {})
	var patron: Dictionary = {}
	var intro := "Recognized Christian name."
	if alias.get("accepted", false):
		if alias.get("exception", false):
			return {
				"kind": "recognized", "patron": alias.get("patron", {}),
				"message": "Historical exception. Blessed John Thorne used Arthur as his religious name.",
			}
		var canonical: String = alias.get("canonicalName", "")
		patron = _roster.get(_normalize(canonical), {}).get("patron", alias.get("patron", {}))
		intro = "Recognized as %s." % (canonical if not canonical.is_empty() else alias.get("targetLabel", _name_edit.text))
	elif not direct.is_empty():
		patron = _roster.get(key, {}).get("patron", direct.get("patron", {}))
	else:
		return {"kind": "unknown", "message": UNKNOWN}
	var message := intro
	if not patron.is_empty():
		message += " Patron saint %s." % patron.get("name", "")
		if not patron.get("feast", "").is_empty():
			message += " Feast day %s." % patron.feast
		if not patron.get("patronOf", "").is_empty():
			message += " Patron saint of %s." % patron.patronOf
	return {"kind": "recognized", "message": message, "patron": patron}


func _refresh_name() -> void:
	_refresh_identity_title()
	var status := _name_status()
	_name_feedback.text = status.message
	_name_feedback.add_theme_color_override("font_color", WARNING if status.kind in ["blocked", "unknown"] else QUIET)
	_continue.disabled = status.kind in ["empty", "blocked"]
	_result.text = ""


func _roll_name() -> void:
	if not _roster.is_empty():
		_name_edit.text = _roster.values().pick_random().name
		_refresh_name()


func _roll_cognomen() -> void:
	var terms := _appearance_cognomens(_appearance())
	var pool: Array = _data.get("cognomens", {}).get("generic", []).duplicate()
	for value in terms:
		if not pool.has(value):
			pool.append(value)
	if not pool.is_empty():
		_cognomen.text = pool.pick_random()
		_refresh_identity_title()
		_cognomen_note.text = "Matches the current appearance." if terms.has(_cognomen.text) else "Generic cognomen."
		_result.text = ""


func _submit() -> void:
	if is_instance_valid(studio): return
	var status := _name_status()
	match status.kind:
		"recognized":
			_confirm(status.get("patron", {}))
		"unknown":
			_confirmation.popup_centered(Vector2i(430, 128))


func _confirm(patron: Dictionary) -> void:
	if expedition_setup and not seed_override.strip_edges().is_empty():
		var seed_value := seed_override.strip_edges()
		if not seed_value.is_valid_int() or seed_value.to_int() < -2147483648 or seed_value.to_int() > 2147483647:
			_result.text = "Enter a whole-number seed from -2147483648 to 2147483647."
			return
	profile = {
		"name": _name_edit.text.strip_edges(),
		"cognomen": _cognomen.text,
		"appearance": _appearance(),
		"crest": _crest,
		"patron": patron.duplicate(true),
	}
	if not _custom.is_empty(): profile.arms=_custom.duplicate(true)
	_result.text = "Character ready. Patron saint %s." % patron.name if not patron.is_empty() else "Character ready without a patron saint."
	character_confirmed.emit(profile.duplicate(true))
