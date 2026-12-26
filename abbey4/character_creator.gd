extends Control

signal back_requested
signal character_confirmed(profile: Dictionary)

const CATALOG_PATH := "res://data/character_creator.json"
const Studio=preload("res://heraldry_studio.gd")
const MenuTheme=preload("res://menu_theme.gd")
const Heraldry = preload("res://heraldry.gd")
const Rig=preload("res://wardrobe.gd")
# The production native art uses two logical screen pixels per texel.
const PREVIEW_HEADINGS:=[6,2,7] # North, South, North-east
const PREVIEW_CELL:=Vector2i(28,48)
const PREVIEW_FOOT:=Vector2i(14,44)
const CHOICES := {
	"skinTone": ["lightest", "medium", "darkest"],
	"hairstyle": ["short", "long", "bald", "tonsure"],
	"hairColor": ["brown", "blonde", "dark", "red", "gray", "white"],
	"beard": ["none", "short", "full"],
}
const SKIN := {"lightest": Color("c29c78"), "medium": Color("a07252"), "darkest": Color("735039")}
const HAIR := {
	"brown": Color("604737"), "blonde": Color("ae9362"), "dark": Color("29252a"),
	"red": Color("96513d"), "gray": Color("888782"), "white": Color("c0bdb0"),
}
# Hand-cut portrait-only hair plate on the existing six-screen-pixel grid.
# Off-center crown part, overlapping waves, asymmetric tips and five values
# retain clear brow/cheek negative space. No Wardrobe/game sprites are touched.
const LONG_HAIR := [
	"........233442321.........",
	".....1234445544321121.....",
	"...12344555443211223321...",
	"..1234555443211123332321..",
	".123455443321.12344323211.",
	".1234544321....12443322321",
	".234543321......1243322321",
	"12344321..........13332211",
	"2344321.............133221",
	"233321...............13321",
	".23321...............12321",
	".34421...............12321",
	".45431...............12321",
	"345321................1321",
	"244321................1221",
	"233321...............12321",
	".23321...............12321",
	".344321..............12321",
	".454321..............12321",
	"3454321.............123321",
	"2344321.............123321",
	"2334321.............123221",
	".233321.............133221",
	".344321............1233221",
	".454321............1233221",
	"3454321............123221.",
	"2344321............12321..",
	".2334321..........123211..",
	".233321...........12321...",
	"..34321...........1231.1..",
	"...32.21...........12.1...",
	"...2...............1......",
]
# Portrait-only medieval bowl cut: rounded, dense crown, combed-down
# clustered locks and a blunt brow-length fringe with slight uneven tips.
# Identical side profile/line for the tonsure; its crown exposes shaved skin.
const BOWL_HAIR := [
	"........2334433221........",
	".....1233445554433211.....",
	"....123445554443322221....",
	"...12445555444333222321...",
	"..1234555444322333343211..",
	".123455443332223333322211.",
	".123444432343233323333211.",
	".123443232343233323332211.",
	".123342232332232232332211.",
	".122332.............23211.",
	".12231..............23211.",
	".1221................2211.",
]
# Shaved crown aperture in the same native plate; an oval when seen from
# above the brow, leaving the full front fringe/side band intact.
const TONSURE_OPEN := [7,8,8,8,7,6,4]
const BOWL_HAIR_LIGHT := [.42,.59,.79,1.00,1.21]
const BOWL_HAIR_SHADE := [.34,.50,.66,.82,.98]
const LONG_HAIR_LIGHT := [.32,.53,.73,.96,1.18]
const LONG_HAIR_SHADE := [.30,.46,.60,.77,.94]
const FACE_WIDTHS := [3,6,8,9,10,10,11,11,11,11,11,11,11,11,10,10,10,10,10,9,9,9,8,8,7,6,5,3]
const INK := Color("eee5ce")
const QUIET := Color("c2baaa")
const GOLD := Color("d2ac70")
const WARNING := Color("e99573")
const PATRON_CATALOG := "res://data/patron_catalog.json"
const SEED_DIGITS:=10
const SEED_MAX:=2147483647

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
var _patron_info_scroll: ScrollContainer
var _patron_detail_scroll: ScrollContainer
var _cognomen_seen:Dictionary={}
var _seed_field:LineEdit
var _identity_title: Label
var _result: Label
var _continue: Button
var _portrait: Control
var _sprite_preview: TextureRect
var _sprite_rig: Rig
var _sprite_refresh_pending:=false
var _sprite_appearance:Dictionary={}
var _crest_view:=TextureRect.new()
var _crest_roll:Button
var _crest := ""
var _custom := {}
var _studio_button: Button
var studio: Control
var _patron_groups: Dictionary = {}
var _patron_records: Dictionary = {}
var _random_names: Dictionary = {}
var _patron: Dictionary = {}
var _patron_explicit := false
var _patron_name_key := ""
var _patron_button: Button
var _patron_roll: Button
var _patron_popup_roll: Button
var _patron_popup: PopupPanel
var _patron_search: LineEdit
var _patron_list: ItemList
var _patron_detail: Label
var _patron_choose: Button
var _patron_visible: Array = []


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
	if is_instance_valid(_patron_popup) and _patron_popup.visible:
		_patron_popup.hide()
		return true
	return false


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
	_load_patron_catalog()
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
	return MenuTheme.button(fill,edge)


func _build_ui() -> void:
	var colors:=MenuTheme.make(19)
	colors.set_color("font_color", "Label", INK)
	colors.set_color("font_color", "Button", INK)
	colors.set_color("font_color", "OptionButton", INK)
	for state in ["normal","focus","read_only"]:
		var well:=MenuTheme.pointed_compact(Color.TRANSPARENT if state=="focus" else Color("191715"),Color("513e30") if state!="focus" else GOLD)
		well.content_margin_left=10
		well.content_margin_right=10
		colors.set_stylebox(state,"LineEdit",well)
	colors.set_color("font_color","LineEdit",INK)
	colors.set_color("font_uneditable_color","LineEdit",QUIET)
	colors.set_stylebox("panel","PanelContainer",MenuTheme.window(2.))
	for control_type in ["Button", "OptionButton"]:
		var normal:=MenuTheme.pointed_button(MenuTheme.BUTTON,MenuTheme.EDGE)
		colors.set_stylebox("normal",control_type,normal)
		colors.set_stylebox("hover",control_type,MenuTheme.pointed_button(MenuTheme.HOVER,MenuTheme.GOLD))
		colors.set_stylebox("pressed", control_type, MenuTheme.pointed_button(Color("3c3123"), Color("d2ac70")))
	for state in ["normal","hover","pressed"]:
		var dropdown:=colors.get_stylebox(state,"OptionButton") as StyleBoxTexture
		dropdown.content_margin_left=11
		dropdown.content_margin_right=10
		dropdown.content_margin_top=5
		dropdown.content_margin_bottom=5
	theme = colors
	MenuTheme.attach(self)

	var backdrop := ColorRect.new()
	backdrop.color = Color("10100f")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := MarginContainer.new()
	add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top", "bottom", "left", "right"]:
		outer.add_theme_constant_override("margin_" + side, 38 if side in ["top","bottom"] else 55)
	var layout := _column(outer, 18)
	var header := HBoxContainer.new()
	layout.add_child(header)
	_identity_title = _label(header, "", 38, GOLD)
	_identity_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_identity_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_button(header, "Back without saving", func(): back_requested.emit())
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(columns)

	var identity := _section(columns, "")
	identity.add_theme_constant_override("separation", 12)
	var details := HBoxContainer.new()
	details.add_theme_constant_override("separation", 16)
	identity.add_child(details)
	var name_column := _column(details, 8)
	var cognomen_column := _column(details, 8)
	name_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cognomen_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Equal name and title fields; patronage now has its own full-width row.
	# Long cognomens remain readable without squeezing patron choices.
	name_column.size_flags_stretch_ratio=1.0
	cognomen_column.size_flags_stretch_ratio=1.0
	_label(name_column,"Name")
	var name_row:=HBoxContainer.new()
	name_column.add_child(name_row)
	_name_edit=_field(name_row,profile.get("name","John"),true)
	Studio.dice(name_row,"Roll name",_roll_name)
	_label(cognomen_column,"Cognomen")
	var cognomen_row:=HBoxContainer.new()
	cognomen_column.add_child(cognomen_row)
	_cognomen=_field(cognomen_row,profile.get("cognomen","The Brave"),false)
	Studio.dice(cognomen_row,"Roll cognomen",_roll_cognomen)
	_label(identity,"Patronage")
	var patron_row:=HBoxContainer.new()
	identity.add_child(patron_row)
	_patron_button=_button(patron_row,"Choose Patron Saint",_open_patron_selector)
	_patron_button.custom_minimum_size.x=0
	_patron_button.add_theme_font_size_override("font_size",17)
	_patron_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_patron_button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_patron_roll=Studio.dice(patron_row,"Roll patron saint",_roll_patron)
	_patron_info_scroll=ScrollContainer.new()
	_patron_info_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_patron_info_scroll.custom_minimum_size.y=88
	identity.add_child(_patron_info_scroll)
	_name_feedback=_label(_patron_info_scroll,"",17,QUIET,true)
	_name_feedback.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var arms:=HBoxContainer.new()
	arms.size_flags_vertical=SIZE_EXPAND_FILL
	arms.add_theme_constant_override("separation",24)
	identity.add_child(arms)
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",_panel_style(Color("100f0e"),Color("694638")))
	frame.custom_minimum_size=Vector2(222,170)
	arms.add_child(frame)
	_crest_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_crest_view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crest_view.texture_filter=TEXTURE_FILTER_NEAREST
	var inset:=MarginContainer.new()
	for edge in ["top","bottom","left","right"]: inset.add_theme_constant_override("margin_"+edge,12)
	frame.add_child(inset)
	inset.add_child(_crest_view)
	var tools:=_column(arms,12)
	tools.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tools.alignment=BoxContainer.ALIGNMENT_CENTER
	_label(tools,"Coat of Arms",23,GOLD)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	tools.add_child(actions)
	_studio_button=_button(actions,"Edit Crest",_open_studio.bind(false))
	_studio_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_crest_roll=Studio.dice(actions,"Roll coat of arms",_roll_crest)
	_crest = Heraldry.profile_id(profile)
	_custom = profile.get("arms",{}).duplicate(true)
	_refresh_arms()

	var appearance := _section(columns, "")
	var appearance_header:=HBoxContainer.new()
	appearance.add_child(appearance_header)
	var appearance_title:=_label(appearance_header,"Appearance",23,GOLD)
	appearance_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Studio.dice(appearance_header,"Roll appearance",_roll_appearance)
	var appearance_layout := HBoxContainer.new()
	appearance_layout.add_theme_constant_override("separation", 18)
	appearance.add_child(appearance_layout)
	var fields := _column(appearance_layout, 10)
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fields.alignment=BoxContainer.ALIGNMENT_CENTER
	_select(fields, "Skin tone", "skinTone", ["Light", "Medium", "Dark"])
	_select(fields, "Hairstyle", "hairstyle", ["Short", "Long", "Bald", "Tonsure"])
	_select(fields, "Hair color", "hairColor", ["Brown", "Blonde", "Dark", "Red", "Gray", "White"])
	_select(fields, "Beard", "beard", ["None", "Short", "Full"])
	var likeness:=_column(appearance_layout,8)
	_portrait = Control.new()
	_portrait.custom_minimum_size = Vector2(178, 212)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait.draw.connect(_draw_portrait)
	likeness.add_child(_portrait)
	var sprite_frame:=PanelContainer.new()
	sprite_frame.add_theme_stylebox_override("panel",_panel_style(Color("100f0e"),Color("694638")))
	sprite_frame.custom_minimum_size=Vector2(178,108)
	likeness.add_child(sprite_frame)
	_sprite_preview=TextureRect.new()
	_sprite_preview.texture_filter=Control.TEXTURE_FILTER_NEAREST
	_sprite_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_sprite_preview.stretch_mode=TextureRect.STRETCH_SCALE
	_sprite_preview.custom_minimum_size=Vector2(PREVIEW_CELL.x*3,PREVIEW_CELL.y)*2.
	_sprite_preview.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	_sprite_preview.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_sprite_preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sprite_frame.add_child(_sprite_preview)
	_result = _label(appearance, "", 17, GOLD, true)
	_result.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_continue = _button(appearance, "Continue  ·  Save character", _submit)
	_continue.custom_minimum_size.y=54
	_continue.add_theme_font_size_override("font_size",23)
	for state in ["normal","hover","pressed","focus"]:
		_continue.add_theme_color_override("font_"+state+"_color",Color("ebc98e"))
		if state=="focus": _continue.add_theme_stylebox_override(state,MenuTheme.pointed_focus())
		else: _continue.add_theme_stylebox_override(state,MenuTheme.pointed_button(Color("3c3123") if state=="normal" else (Color("4b3b26") if state=="hover" else Color("503e27")),GOLD))
	if _random_names.is_empty():
		_label(layout, "Name data is unavailable.", 16, QUIET)

	if expedition_setup:
		var seed_row:=HBoxContainer.new()
		seed_row.add_theme_constant_override("separation",12)
		identity.add_child(seed_row)
		_label(seed_row,"Seed",17)
		_seed_field=LineEdit.new()
		_seed_field.custom_minimum_size.y=36
		_seed_field.expand_to_text_length=false
		_seed_field.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		_seed_field.text_changed.connect(_seed_changed)
		_seed_field.focus_exited.connect(_finalize_seed)
		_seed_field.text_submitted.connect(func(_value:String):_finalize_seed())
		seed_row.add_child(_seed_field)
		# Exactly ten widest native digit advances, existing pointed field
		# padding and one two-pixel caret; no elastic empty text area.
		var seed_font:=_seed_field.get_theme_font("font")
		var seed_font_size:=_seed_field.get_theme_font_size("font_size")
		var digits_width:=0.
		for digit in "0123456789":
			digits_width=maxf(digits_width,seed_font.get_string_size(digit.repeat(SEED_DIGITS),HORIZONTAL_ALIGNMENT_LEFT,-1,seed_font_size).x)
		var seed_frame:=_seed_field.get_theme_stylebox("normal")
		var padded_width:=digits_width+seed_frame.get_margin(SIDE_LEFT)+seed_frame.get_margin(SIDE_RIGHT)+2.
		_seed_field.custom_minimum_size.x=ceilf(padded_width/2.)*2.
		_finalize_seed()

	_build_patron_selector(colors)
	_patron = profile.get("patron", {}).duplicate(true)
	_patron_explicit = bool(profile.get("patronExplicit", not _patron.is_empty()))
	_patron_name_key = _normalize(_name_edit.text)
	_name_edit.text_changed.connect(func(_value: String): _refresh_name())
	_name_edit.text_submitted.connect(func(_value: String): _submit())


func _label(parent: Control, words: String, size_px := 19, color := INK, wrap := false) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font",MenuTheme.FONT)
	label.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	label.add_theme_font_size_override("font_size", size_px)
	if size_px>=25: MenuTheme.heading(label,size_px)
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
	if not heading.is_empty():
		_label(column, heading, 23, GOLD)
	return column


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	for state in ["normal","hover","pressed"]:
		var box:=theme.get_stylebox(state,"Button").duplicate() as StyleBoxTexture
		box.content_margin_left=15
		box.content_margin_right=15
		box.content_margin_top=5
		box.content_margin_bottom=5
		button.add_theme_stylebox_override(state,box)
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
	var given:=_name_edit.text.strip_edges()
	var cognomen:=_cognomen.text.strip_edges()
	# The honorific and typographic lower-case article are display-only.
	# The recognized name and selected cognomen remain exactly as entered.
	if cognomen.begins_with("The "):cognomen="the "+cognomen.substr(4)
	_identity_title.text=("Sir %s %s" % [given,cognomen]).strip_edges() if not given.is_empty() else "Sir"


func _select(parent: Control, caption: String, key: String, labels: Array) -> void:
	_label(parent, caption)
	var control := OptionButton.new()
	for item in labels:
		control.add_item(item)
	var options: Array = CHOICES[key]
	var appearance: Dictionary = profile.get("appearance", {})
	var current = appearance.get(key, options[0])
	# A saved shaved character still loads as hairless in the game. If the
	# creator is reopened, show its surviving equivalent rather than turning
	# that character into a short-haired one without asking.
	if key == "hairstyle" and current == "shaved": current = "bald"
	control.select(maxi(0, options.find(current)))
	control.item_selected.connect(func(_choice: int): _refresh_appearance())
	_choices[key] = control
	parent.add_child(control)


func _appearance() -> Dictionary:
	var selected := {}
	for key in _choices:
		selected[key] = CHOICES[key][_choices[key].selected]
	return selected

func _roll_appearance() -> void:
	var before:=_appearance()
	while before==_appearance():
		for key in _choices:
			_choices[key].select(randi_range(0,CHOICES[key].size()-1))
	_refresh_appearance()

static func apply_features(look: Dictionary, selected: Dictionary, previous: Dictionary={}) -> void:
	if selected.is_empty(): return
	# Editing only the arms must preserve custom Sprite Studio colours.
	if selected.get("skinTone")!=previous.get("skinTone"):
		look.skin=maxi(0,CHOICES.skinTone.find(selected.skinTone))
	if selected.get("hairstyle")!=previous.get("hairstyle"):
		look.hair=selected.hairstyle not in ["bald","shaved"]
	if selected.get("beard")!=previous.get("beard"):
		look.beard=selected.beard!="none"
	if selected.get("hairColor")!=previous.get("hairColor"):
		look.hair_color=HAIR.get(selected.hairColor,HAIR.brown)
		look.beard_color=look.hair_color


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
		_refresh_identity_title()
	_result.text = ""
	_portrait.queue_redraw()
	if not _sprite_refresh_pending:
		_sprite_refresh_pending=true
		_refresh_sprite_preview.call_deferred()


# Exactly the same appearance mapping and modular renderer used when the
# confirmed character enters the expedition. Portrait-only cuts never
# pretend to add a different gameplay sprite. Use a detached plain tunic,
# without armor, accessories, crest, or a change to the player's inventory.
func _refresh_sprite_preview()->void:
	_sprite_refresh_pending=false
	var selected:=_appearance()
	if _sprite_appearance==selected:return
	_sprite_appearance=selected.duplicate(true)
	if _sprite_rig==null:_sprite_rig=Rig.new()
	_sprite_rig.look=Rig.DEFAULT.duplicate(true)
	apply_features(_sprite_rig.look,selected)
	_sprite_rig.equip({"under":"tunic"})
	var strip:=Image.create_empty(PREVIEW_CELL.x*3,PREVIEW_CELL.y,false,Image.FORMAT_RGBA8)
	for i in PREVIEW_HEADINGS.size():
		_sprite_rig.render("Idle",0,PREVIEW_HEADINGS[i])
		strip.blit_rect(_sprite_rig.pixels,Rect2i(Rig.ANCHOR-PREVIEW_FOOT,PREVIEW_CELL),Vector2i(i*PREVIEW_CELL.x,0))
	_sprite_preview.texture=ImageTexture.create_from_image(strip)


func _refresh_arms() -> void:
	_studio_button.text="Edit Crest"
	_crest_view.texture=Heraldry.presentation_icon(_crest)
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
	_portrait.draw_rect(Rect2(Vector2.ZERO,_portrait.size),Color("100f0e"))
	_portrait.draw_rect(Rect2(Vector2.ZERO,_portrait.size),Color("694638"),false,2.)
	# Frontispiece on the existing six-screen-pixel grid; the same native
	# pigment function can be audited without a GPU or a redrawn screenshot.
	var center:=(_portrait.size*.5).floor()
	for y in LONG_HAIR.size():
		for x in range(-13,13):
			var color := portrait_pigment(selected,x,y)
			if color.a > 0.:
				_portrait.draw_rect(Rect2(center+Vector2(x*6,(y-15)*6),Vector2(6,6)),color)


static func portrait_pigment(selected: Dictionary,x: int,y: int) -> Color:
	var skin: Color = SKIN[selected.skinTone]
	var hair: Color = HAIR[selected.hairColor]
	# Apply the authored long-hair plate over the untouched face and beard.
	# The plate describes individual directional value clusters, not noise.
	if selected.hairstyle=="long":
		var tone := int(LONG_HAIR[y].substr(x+13,1))
		if tone > 0:
			var intensity: float = LONG_HAIR_LIGHT[tone-1] if x<0 else LONG_HAIR_SHADE[tone-1]
			if tone in [2,3] and (x+y)%2==0: intensity-=.055
			return hair*Color(intensity,intensity,intensity,1)
	# The extra final row is exclusively for the two tapered hair tips.
	if y>=31: return Color.TRANSPARENT
	var d:=absi(2*x+1)/2
	var tonsure_shaved:bool=selected.hairstyle=="tonsure" and y<TONSURE_OPEN.size() and d<TONSURE_OPEN[y]
	if selected.hairstyle in ["short","tonsure"] and y<BOWL_HAIR.size() and not tonsure_shaved:
		var tone:=int(BOWL_HAIR[y].substr(x+13,1))
		if tone>0:
			var intensity:float=BOWL_HAIR_LIGHT[tone-1] if x<0 else BOWL_HAIR_SHADE[tone-1]
			return hair*Color(intensity,intensity,intensity,1)
	var w:int=FACE_WIDTHS[mini(y,27)]
	var dist:=w-d
	var ear:=y>=12 and y<=17 and d==11
	var beard:bool=selected.beard=="full" and y>=18 and d<=mini(9,31-y) and (y>22 or d>4)
	if not beard and not ear and (y>=28 or dist<=0): return Color.TRANSPARENT
	var c:=skin
	var t:=.89 if x<0 else .7
	if dist<=2 or y>=24: t-=.21
	if y<8 and dist>3: t+=.14
	if y in [10,11] and d>=1 and d<8: t=.46
	if y in [12,13,14] and d>=2 and d<=7: t=.32
	if y==13 and d in [3,4,5]: t=.13 if d==4 else .77
	if d in [5,6,7] and y in [15,16]: t+=.18
	if y in [17,18,19] and d>4: t-=.13
	if d<=1 and y>=12 and y<=18: t=1.13 if x<0 else .51
	if y==18 and d in [1,2]: t=.24
	if (y==21 and d<4) or (y==23 and d<3): t=.32
	if ear: t=.55 if y%3 else .35
	if selected.hairstyle=="shaved" and y<5: c=c.lerp(hair,.24)
	if tonsure_shaved: c=c.lerp(hair,.085)
	var stubble:bool=selected.beard!="none" and y>=18 and (y>=24 or (dist<=2 and y>=18) or (y==20 and d<5))
	if beard or stubble:
		c=hair
		t=(.82 if x<0 else .55)+.13*posmod(x*3+y/4,3)
		if y>19: t*=.75
	if (x+y)%2==0: t-=.06
	return c*Color(t,t,t,1)

func _add_patron(given: String, patron: Dictionary) -> void:
	# Historical calendar separately contains Pope Gregory I with "Pope"
	# parsed as a given name. Keep the actual identity under Gregory.
	if given == "Pope" and patron.get("id", "") == "W1513":
		given = "Gregory"
	var key := _normalize(given)
	var id := str(patron.get("id", ""))
	if key.is_empty() or id.is_empty() or str(patron.get("name", "")).is_empty():
		return
	if not _patron_records.has(id):
		_patron_records[id] = patron.duplicate(true)
	else:
		# The curated record has reviewed feast/patronage; retain catalog provenance.
		var merged: Dictionary = _patron_records[id]
		for field in ["name", "feast", "patronOf", "status", "recordType"]:
			if patron.has(field):
				merged[field] = patron[field]
	if not _patron_groups.has(key):
		_patron_groups[key] = []
	if not _patron_groups[key].has(id):
		_patron_groups[key].append(id)
	_random_names[key] = given


func _load_patron_catalog() -> void:
	var full: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATRON_CATALOG))
	if full is Array:
		for row: Dictionary in full:
			_add_patron(str(row.get("givenName", "")), row)
	# Keep established biblical and curated supplementary identities as well as
	# historical aliases. An explicit exceptional alias is not a global roll.
	for name_row: Dictionary in _data.get("saintNames", []):
		_add_patron(name_row.name, name_row.get("patron", {}))
	for name_row: Dictionary in _data.get("significantNames", []):
		_add_patron(name_row.name, name_row.get("patron", {}))
	for key in _rejected.keys():
		_random_names.erase(key)
	for key in _data.get("specialNameRules", {}).keys():
		_random_names.erase(key)


func _name_status() -> Dictionary:
	var key := _normalize(_name_edit.text.strip_edges())
	var special: Dictionary = _data.get("specialNameRules", {"jesus": "Choose a different name."})
	if special.has(key):
		return {"kind":"blocked", "message":special[key], "ids":[]}
	var alias: Dictionary = _aliases.get(key, {})
	if not _rejected.has(key) and alias.get("accepted", false):
		if alias.get("exception", false):
			var exceptional: Dictionary = alias.get("patron", {})
			var id := str(exceptional.get("id", ""))
			return {"kind":"recognized", "message":"Historical exception: Blessed John Thorne used Arthur as his religious name.", "ids":[id], "exception":exceptional}
		var canonical := str(alias.get("canonicalName", ""))
		var alias_ids: Array = _patron_groups.get(_normalize(canonical), []).duplicate()
		if not alias_ids.is_empty():
			return {"kind":"recognized", "message":"Recognized as %s." % canonical, "ids":alias_ids}
	if not _rejected.has(key) and _patron_groups.has(key):
		return {"kind":"recognized", "message":"Recognized Christian name.", "ids":_patron_groups[key]}
	return {"kind":"unknown", "message":"Choose any medieval patron." if not key.is_empty() else "Enter a name or choose any medieval patron.", "ids":_patron_records.keys()}


func _candidate(id: String, status: Dictionary) -> Dictionary:
	var exception: Dictionary = status.get("exception", {})
	if str(exception.get("id", "")) == id and not id.is_empty():
		return exception
	return _patron_records.get(id, {})


func _refresh_name() -> void:
	_refresh_identity_title()
	var status := _name_status()
	var key := _normalize(_name_edit.text)
	if status.kind != "blocked":
		var valid: bool = status.ids.has(str(_patron.get("id", "")))
		# A reopened legacy identity remains untouched. For subsequent changes
		# retain explicit selections when still eligible; automatic selections roll.
		if status.kind == "unknown":
			if key != _patron_name_key and (not _patron_explicit or not valid):
				_patron = {}
				_patron_explicit = false
		elif _patron.is_empty() or (key != _patron_name_key and (not _patron_explicit or not valid)):
			_patron = _candidate(str(status.ids.pick_random()), status).duplicate(true) if not status.ids.is_empty() else {}
			_patron_explicit = false
	_patron_name_key = key
	_update_patron_display(status)
	_result.text = ""


func _update_patron_display(status: Dictionary) -> void:
	_name_feedback.text = status.message if status.kind == "blocked" else _describe_patron(_patron)
	_name_feedback.add_theme_color_override("font_color", WARNING if status.kind == "blocked" else QUIET)
	_patron_info_scroll.scroll_vertical = 0
	_patron_button.disabled = status.kind == "blocked" or status.ids.is_empty()
	_patron_roll.disabled = _patron_button.disabled
	_patron_button.text = str(_patron.get("name", "Choose Patron Saint"))
	_patron_button.tooltip_text = _describe_patron(_patron)
	_continue.disabled = status.kind == "blocked" or _patron.is_empty() or _name_edit.text.strip_edges().is_empty()


func _describe_patron(patron: Dictionary) -> String:
	if patron.is_empty():
		return ""
	return str(patron.get("name", "")) + "\n" + _patron_details(patron)


func _patron_details(patron: Dictionary) -> String:
	if patron.is_empty():
		return ""
	var feast := str(patron.get("feast", "")).strip_edges()
	var patronage := str(patron.get("patronOf", "")).strip_edges()
	var result:="Feast: %s" % (feast if not feast.is_empty() else "Not recorded")
	if patronage.to_lower() not in ["","not recorded","unknown","none","null","<null>","-"]:
		result+="\nPatron of: "+patronage
	return result


func _pick_patron(status: Dictionary, avoid_id: String) -> Dictionary:
	var ids: Array = status.ids.duplicate()
	if ids.size() > 1:
		ids.erase(avoid_id)
	if ids.is_empty():
		return {}
	return _candidate(str(ids.pick_random()), status).duplicate(true)


func _roll_patron() -> void:
	var status := _name_status()
	var rolled := _pick_patron(status, str(_patron.get("id", "")))
	if rolled.is_empty():
		return
	_patron = rolled
	_patron_explicit = true
	_update_patron_display(status)
	_result.text = ""


func _roll_modal_patron() -> void:
	var status := _name_status()
	var avoid_id := str(_patron.get("id", ""))
	var selected := _patron_list.get_selected_items()
	if not selected.is_empty():
		avoid_id = str(_patron_visible[selected[0]].id)
	var rolled := _pick_patron(status, avoid_id)
	if rolled.is_empty():
		return
	# Roll from the whole eligible pool, not just a narrowed search.
	_patron_search.clear()
	_populate_patron_selector()
	for i in _patron_visible.size():
		if _patron_visible[i].id == rolled.id:
			_patron_list.select(i)
			_patron_list.ensure_current_is_visible()
			_preview_patron_selection(i)
			return


func _build_patron_selector(colors: Theme) -> void:
	_patron_popup = PopupPanel.new()
	colors.set_stylebox("panel","PopupPanel",MenuTheme.window(4.))
	_patron_popup.theme = colors
	add_child(_patron_popup)
	var panel := MarginContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:
		panel.add_theme_constant_override("margin_" + edge, 16)
	_patron_popup.add_child(panel)
	panel.theme=colors
	MenuTheme.attach(panel)
	var column := _column(panel, 8)
	_label(column, "Choose Patron Saint", 25, GOLD)
	_patron_search = _field(column, "", true)
	_patron_search.placeholder_text = "Search saints"
	_patron_search.text_changed.connect(func(_value: String): _populate_patron_selector())
	_patron_list = ItemList.new()
	_patron_list.add_theme_stylebox_override("panel", _panel_style(Color("10100f"), Color("644435")))
	_patron_list.add_theme_stylebox_override("selected", MenuTheme.pointed_compact(Color("403322"), GOLD))
	_patron_list.add_theme_stylebox_override("selected_focus", MenuTheme.pointed_compact(Color("403322"), GOLD))
	_patron_list.custom_minimum_size = Vector2(420, 230)
	_patron_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_patron_list.item_selected.connect(_preview_patron_selection)
	_patron_list.item_activated.connect(func(index: int): _select_patron(index))
	column.add_child(_patron_list)
	_patron_detail_scroll = ScrollContainer.new()
	_patron_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_patron_detail_scroll.custom_minimum_size.y = 100
	column.add_child(_patron_detail_scroll)
	_patron_detail = _label(_patron_detail_scroll, "", 17, QUIET, true)
	_patron_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	_patron_choose = _button(buttons, "Choose", func():
		var selection := _patron_list.get_selected_items()
		if not selection.is_empty():
			_select_patron(selection[0]))
	_patron_popup_roll = _button(buttons, "Roll", _roll_modal_patron)
	_button(buttons, "Cancel", func(): _patron_popup.hide())


func _open_patron_selector() -> void:
	_patron_search.clear()
	_populate_patron_selector()
	_patron_popup.popup_centered(Vector2i(550, 478))
	_patron_search.grab_focus()


func _populate_patron_selector() -> void:
	var status := _name_status()
	_patron_visible.clear()
	_patron_list.clear()
	var query := _normalize(_patron_search.text)
	for id: String in status.ids:
		var candidate := _candidate(id, status)
		if query.is_empty() or _normalize(str(candidate.get("name", ""))).contains(query) or _normalize(str(candidate.get("patronOf", ""))).contains(query):
			_patron_visible.append(candidate)
	_patron_visible.sort_custom(func(a: Dictionary,b: Dictionary): return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	var selected := -1
	for i in _patron_visible.size():
		var patron: Dictionary = _patron_visible[i]
		_patron_list.add_item(str(patron.name))
		_patron_list.set_item_tooltip(i, _describe_patron(patron))
		if patron.id == _patron.get("id", ""):
			selected = i
	if selected < 0 and not _patron_visible.is_empty():
		selected = 0
	_patron_choose.disabled = selected < 0
	_patron_popup_roll.disabled = status.ids.is_empty()
	if selected >= 0:
		_patron_list.select(selected)
		_patron_list.ensure_current_is_visible()
		_preview_patron_selection(selected)
	else:
		_patron_detail.text = "No matching patrons."


func _preview_patron_selection(index: int) -> void:
	_patron_detail.text = _describe_patron(_patron_visible[index])
	_patron_detail_scroll.scroll_vertical = 0
	_patron_choose.disabled = false


func _select_patron(index: int) -> void:
	_patron = _patron_visible[index].duplicate(true)
	_patron_explicit = true
	_patron_popup.hide()
	_update_patron_display(_name_status())


func _roll_name() -> void:
	if not _random_names.is_empty():
		_patron_explicit = false
		_patron = {}
		_name_edit.text = _random_names.values().pick_random()
		_refresh_name()


func _eligible_cognomens()->Array:
	var pool:Array=[]
	for value in _data.get("cognomens",{}).get("generic",[])+_appearance_cognomens(_appearance()):
		if not pool.has(value):pool.append(value)
	return pool


func _roll_cognomen() -> void:
	var pool:=_eligible_cognomens()
	if pool.is_empty():return
	var current:=_cognomen.text
	var available:=pool.filter(func(value):return not _cognomen_seen.has(value))
	# Keep a single deck across appearance changes; only eligible terms may
	# be drawn. Never repeat the displayed title, including at a cycle boundary.
	if pool.size()>1:available.erase(current)
	if available.is_empty():
		_cognomen_seen.clear()
		available=pool.duplicate()
		if pool.size()>1:available.erase(current)
	var chosen:String=available.pick_random()
	_cognomen_seen[chosen]=true
	_cognomen.text=chosen
	_refresh_identity_title()
	_result.text=""


static func _seed_digits(value:String)->String:
	var result:=""
	for ch in value:
		if ch.unicode_at(0)>=48 and ch.unicode_at(0)<=57:
			result+=ch
			if result.length()>=SEED_DIGITS:break
	return result


func _seed_changed(value:String)->void:
	var caret:=_seed_digits(value.left(_seed_field.caret_column)).length()
	seed_override=_seed_digits(value)
	if _seed_field.text!=seed_override:
		_seed_field.text=seed_override
		_seed_field.caret_column=mini(caret,seed_override.length())
	_result.text=""


func _finalize_seed()->void:
	# Leave an untouched field blank for a random seed. Pad only after
	# entry, avoiding insertion of zeros while the player is still typing.
	seed_override=_seed_digits(seed_override)
	if not seed_override.is_empty():seed_override=seed_override.lpad(SEED_DIGITS,"0")
	if is_instance_valid(_seed_field):
		_seed_field.text=seed_override
		_seed_field.caret_column=seed_override.length()


func _submit() -> void:
	if is_instance_valid(studio): return
	var status := _name_status()
	if status.kind != "blocked" and not _patron.is_empty() and not _name_edit.text.strip_edges().is_empty():
		_confirm(_patron)


func _confirm(patron: Dictionary) -> void:
	if expedition_setup:
		_finalize_seed()
		if not seed_override.is_empty() and seed_override.to_int()>SEED_MAX:
			_result.text="Seed must be between 0000000000 and 2147483647."
			return
	profile = {
		"name": _name_edit.text.strip_edges(),
		"cognomen": _cognomen.text,
		"appearance": _appearance(),
		"crest": _crest,
		"patron": patron.duplicate(true),
		"patronExplicit": _patron_explicit,
	}
	if not _custom.is_empty(): profile.arms=_custom.duplicate(true)
	_result.text = "Character ready. Patron saint %s." % patron.name if not patron.is_empty() else "Character ready without a patron saint."
	if is_inside_tree():get_tree().call_group("soundscape","play","quill",-18.)
	character_confirmed.emit(profile.duplicate(true))
