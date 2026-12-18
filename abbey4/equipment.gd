extends CanvasLayer

signal closed

const Gear = preload("res://equipment_data.gd")
const KNIGHT = preload("res://art/iron.png")
const ATLAS = preload("res://art/iron.tres")
const WHITE := Color("eee5ce")
const GOLD := Color("d2ac70")
const MUTED := Color("b0a78f")
const EDGE := Color("786444")

class DropArea extends Panel:
	var inventory: Gear
	var destination: String

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is String and inventory != null and inventory.can_move(data, destination)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		inventory.move(data, destination)

class ItemButton extends Button:
	var item_id: String
	var area: DropArea

	func _get_drag_data(_at: Vector2) -> Variant:
		if item_id.is_empty():
			return null
		var preview := Button.new()
		preview.text = text
		preview.custom_minimum_size = size
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_drag_preview(preview)
		return item_id

	func _can_drop_data(at: Vector2, data: Variant) -> bool:
		return area._can_drop_data(at, data)

	func _drop_data(at: Vector2, data: Variant) -> void:
		area._drop_data(at, data)

var inventory: Gear
var window: Panel
var gold_label: Label
var protection_label: Label
var slots: Dictionary[String, DropArea] = {}
var slot_buttons: Dictionary[String, ItemButton] = {}
var accessories_area: DropArea
var backpack_area: DropArea

func _ready() -> void:
	layer = 20
	hide()
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.70)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	window = Panel.new()
	shade.add_child(window)
	window.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	window.offset_left = -411
	window.offset_top = -288
	window.offset_right = 411
	window.offset_bottom = 288
	window.add_theme_stylebox_override("panel", _style(Color("111314"), EDGE))
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
	theme.default_font = font
	theme.default_font_size = 16
	window.theme = theme

	_label(window, "Equipment", Vector2(26, 19), WHITE, 28)
	_label(window, "Drag items between slots and the backpack.", Vector2(26, 59), MUTED, 15)
	gold_label = _label(window, "", Vector2(490, 26), GOLD)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.position = Vector2(698, 21)
	close_button.size = Vector2(98, 32)
	close_button.pressed.connect(close)
	window.add_child(close_button)

	var figure := TextureRect.new()
	var art := AtlasTexture.new()
	art.atlas = KNIGHT
	var idle: Vector2i = ATLAS.get_meta("clips")["Idle"]
	var side := roundi(float(ATLAS.get_meta("directions")["Idle"]) * 0.25)
	art.region = Rect2(ATLAS.get_meta("cells")[idle.x + side])
	figure.texture = art
	figure.position = Vector2(128, 83)
	figure.size = Vector2(140, 276)
	figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figure.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	figure.modulate = Color(0.85, 0.79, 0.67, 0.55)
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(figure)

	_body_slot("head", "Head", Vector2(137, 104))
	_body_slot("chest", "Chest", Vector2(137, 202))
	_body_slot("right_arm", "Right arm", Vector2(19, 183))
	_body_slot("left_arm", "Left arm", Vector2(255, 183))
	protection_label = _label(window, "", Vector2(25, 389), MUTED, 15)
	_label(window, "Equipped accessories", Vector2(25, 423), GOLD, 18)
	accessories_area = _area("accessories", Vector2(25, 456), Vector2(371, 94))
	_label(window, "Backpack", Vector2(426, 91), GOLD, 20)
	backpack_area = _area("backpack", Vector2(424, 125), Vector2(372, 425))

func open(gear: Gear) -> void:
	if inventory != gear:
		if inventory != null:
			inventory.changed.disconnect(_refresh)
		inventory = gear
		inventory.changed.connect(_refresh, CONNECT_DEFERRED)
	_refresh()
	show()

func close() -> void:
	if visible:
		hide()
		closed.emit()

func _refresh() -> void:
	gold_label.text = "Gold  %d" % inventory.gold
	protection_label.text = "Damage taken  %d%%" % roundi(inventory.damage_multiplier() * 100)
	for slot in slots:
		var area := slots[slot]
		area.inventory = inventory
		var button := slot_buttons[slot]
		button.item_id = inventory.body[slot]
		button.text = inventory.item_label(button.item_id)
		button.tooltip_text = inventory.item_description(button.item_id)
	_render_items(accessories_area, inventory.accessories, "Drop an accessory here")
	_render_items(backpack_area, inventory.backpack, "Drop inventory items here")

func _render_items(area: DropArea, items: Array[String], hint: String) -> void:
	area.inventory = inventory
	for child in area.get_children():
		area.remove_child(child)
		child.queue_free()
	if items.is_empty():
		_label(area, hint, Vector2(10, 10), MUTED, 14)
		return
	var scroll := ScrollContainer.new()
	area.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(grid)
	for id in items:
		var button := _item_button(area)
		button.item_id = id
		button.text = inventory.item_label(id)
		button.tooltip_text = inventory.item_description(id)
		button.custom_minimum_size = Vector2(166, 35)
		grid.add_child(button)

func _body_slot(slot: String, heading: String, at: Vector2) -> void:
	var area := _area(slot, at, Vector2(118, 72))
	_label(area, heading, Vector2(8, 4), GOLD, 14)
	var button := _item_button(area)
	button.position = Vector2(4, 25)
	button.size = Vector2(110, 42)
	area.add_child(button)
	slots[slot] = area
	slot_buttons[slot] = button

func _item_button(area: DropArea) -> ItemButton:
	var button := ItemButton.new()
	button.area = area
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_stylebox_override("normal", _style(Color("242622"), Color("62583e")))
	button.add_theme_stylebox_override("hover", _style(Color("382f20"), GOLD))
	return button

func _area(destination: String, at: Vector2, extent: Vector2) -> DropArea:
	var area := DropArea.new()
	area.destination = destination
	area.position = at
	area.size = extent
	area.mouse_filter = Control.MOUSE_FILTER_STOP
	area.add_theme_stylebox_override("panel", _style(Color("151612"), EDGE))
	window.add_child(area)
	return area

func _label(parent: Control, words: String, at: Vector2, color: Color, font_size := 17) -> Label:
	var label := Label.new()
	label.text = words
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	return style
