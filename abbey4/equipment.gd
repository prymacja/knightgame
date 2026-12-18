extends CanvasLayer

signal closed

const Gear = preload("res://equipment_data.gd")
const KNIGHT = preload("res://art/iron.png")
const TORCH_ICON = preload("res://art/torch_lit.png")
const ATLAS = preload("res://art/iron.tres")
const WHITE := Color("eee5ce")
const GOLD := Color("d2ac70")
const MUTED := Color("b0a78f")
const EDGE := Color("786444")

class DropArea extends Panel:
	var inventory: Gear
	var destination: String
	var read_only := false

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return not read_only and data is String and inventory != null and inventory.can_move(data, destination)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if not read_only:
			inventory.move(data, destination)

class ItemCell extends DropArea:
	const ART_SIZE := 128.0
	var item_id := ""
	var quantity := 0

	func show_item(id: String) -> void:
		item_id = id
		tooltip_text = "" if id.is_empty() else inventory.item_tooltip(id)
		queue_redraw()

	func _get_drag_data(_at: Vector2) -> Variant:
		if read_only or item_id.is_empty() or quantity > 0:
			return null
		var preview := ItemCell.new()
		preview.item_id = item_id
		preview.size = size
		preview.position = -size * .5
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_drag_preview(preview)
		return item_id

	func show_supply(id: String, count: int) -> void:
		item_id = id
		quantity = count
		tooltip_text = "%s ×%d" % [id.capitalize(), count]
		queue_redraw()

	func _draw() -> void:
		if item_id.is_empty():
			return
		var scale_factor := size / ART_SIZE
		draw_set_transform(Vector2.ZERO, 0., scale_factor)
		var gold := Color("bd9b60")
		var metal := Color("a6b0ae")
		var shadow := Color("586264")
		var reinforced := item_id.begins_with("reinforced_")
		if quantity > 0:
			match item_id:
				"food":
					draw_rect(Rect2(24, 48, 80, 40), Color("786441"))
					draw_rect(Rect2(30, 42, 68, 34), Color("b18f58"))
					for x in [45, 59, 73]:
						draw_line(Vector2(x, 48), Vector2(x - 9, 62), Color("58462f"), 5)
				"torch":
					draw_line(Vector2(50, 93), Vector2(70, 38), Color("896149"), 12)
					draw_rect(Rect2(58, 25, 27, 24), Color("b18050"))
				"fuel":
					draw_line(Vector2(32, 73), Vector2(92, 48), Color("765842"), 15)
					draw_line(Vector2(38, 89), Vector2(101, 69), Color("a28462"), 13)
			draw_set_transform(Vector2.ZERO)
			draw_string(get_theme_default_font(), Vector2(6, size.y - 6), "%d" % quantity,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, gold)
			return
		var slot: String = Gear.ITEMS[item_id].slot
		match slot:
			"hand":
				draw_texture_rect(TORCH_ICON,Rect2(34,12,60,98),false)
			"head":
				draw_rect(Rect2(28, 27, 72, 76), gold if reinforced else shadow)
				draw_rect(Rect2(36, 36, 56, 44), metal)
				draw_rect(Rect2(35, 54, 57, 10), Color("171a19"))
			"chest":
				draw_colored_polygon(PackedVector2Array([Vector2(20, 33), Vector2(45, 28), Vector2(64, 41), Vector2(83, 28), Vector2(108, 33), Vector2(94, 103), Vector2(34, 103)]), gold if reinforced else metal)
				draw_rect(Rect2(48, 68, 32, 24), shadow)
			"right_arm":
				draw_line(Vector2(36, 94), Vector2(95, 29), metal, 13)
				draw_line(Vector2(32, 72), Vector2(58, 97), gold, 8)
				draw_line(Vector2(39, 88), Vector2(27, 101), gold, 8)
			"left_arm":
				draw_colored_polygon(PackedVector2Array([Vector2(26, 34), Vector2(102, 34), Vector2(93, 79), Vector2(64, 108), Vector2(35, 79)]), shadow)
				draw_line(Vector2(64, 39), Vector2(64, 91), metal, 9)
			"accessories":
				draw_arc(Vector2(64, 69), 27, 0., TAU, 28, gold, 10, true)
				draw_rect(Rect2(52, 33, 24, 17), Color("924e36"))

var inventory: Gear
var window: Panel
var directions: Label
var view_only := false
var supply_stacks := {}
var gold_label: Label
var protection_label: Label
var body_cells: Dictionary[String, ItemCell] = {}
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
	var font := preload("res://interface_font.tres")

	theme.default_font = font
	theme.default_font_size = 16
	window.theme = theme

	_label(window, "Equipment", Vector2(26, 19), WHITE, 28)
	directions = _label(window, "Drag items between slots and the backpack.", Vector2(26, 59), MUTED, 15)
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

	_body_slot("head", "Head", Vector2(137, 91))
	_body_slot("chest", "Chest", Vector2(137, 214))
	_body_slot("right_arm", "Right arm", Vector2(19, 183))
	_body_slot("left_arm", "Left arm", Vector2(255, 183))
	protection_label = _label(window, "", Vector2(25, 389), MUTED, 15)
	_label(window, "Equipped accessories", Vector2(25, 423), GOLD, 18)
	accessories_area = _area("accessories", Vector2(25, 456), Vector2(371, 94))
	_label(window, "Backpack", Vector2(426, 91), GOLD, 20)
	backpack_area = _area("backpack", Vector2(424, 125), Vector2(372, 425))

func open(gear: Gear, locked := false, supplies := {}) -> void:
	view_only = locked
	supply_stacks = supplies.duplicate()
	directions.text = "Inventory is read-only while the floor is Alert." if locked else "Drag items between slots and the backpack."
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
	for slot in body_cells:
		var cell := body_cells[slot]
		cell.inventory = inventory
		cell.read_only = view_only
		cell.show_item(inventory.body[slot])
	_render_items(accessories_area, inventory.accessories, 5, 1, 60)
	_render_items(backpack_area, inventory.backpack, 5, 6, 62, supply_stacks)

func _render_items(area: DropArea, items: Array[String], columns: int, rows: int, side: int, stacks := {}) -> void:
	area.inventory = inventory
	area.read_only = view_only
	for child in area.get_children():
		area.remove_child(child)
		child.queue_free()
	var scroll := ScrollContainer.new()
	area.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	var grid := GridContainer.new()
	grid.columns = columns
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(grid)
	var stocked: Array = stacks.keys().filter(func(id): return stacks[id] > 0)
	for index in maxi(columns * rows, items.size() + stocked.size()):
		var cell := _cell(area.destination, side)
		cell.inventory = inventory
		cell.read_only = view_only
		var supply_index := index - items.size()
		if supply_index >= 0 and supply_index < stocked.size():
			var id: String = stocked[supply_index]
			cell.show_supply(id, stacks[id])
		else:
			cell.show_item(items[index] if index < items.size() else "")
		grid.add_child(cell)

func _body_slot(slot: String, heading: String, at: Vector2) -> void:
	_label(window, heading, at, GOLD, 15)
	var cell := _cell(slot, 78)
	cell.position = at + Vector2(20, 23)
	window.add_child(cell)
	body_cells[slot] = cell

func _cell(destination: String, side: int) -> ItemCell:
	var cell := ItemCell.new()
	cell.destination = destination
	cell.custom_minimum_size = Vector2(side, side)
	cell.size = cell.custom_minimum_size
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cell.add_theme_stylebox_override("panel", _style(Color("0b0c0b"), Color("62583e")))
	return cell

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
