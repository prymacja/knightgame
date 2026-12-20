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

class ItemCell extends Panel:
	const ART_SIZE := 128.0
	var destination: String
	var slot_index := -1
	var item_id := ""
	var quantity := 0
	var details := ""
	var drag_hidden := false

	func show_item(id: String, words: String, count := 0) -> void:
		item_id = id
		details = words
		quantity = count
		queue_redraw()

	func _draw() -> void:
		if item_id.is_empty() or drag_hidden:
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
				draw_texture_rect(TORCH_ICON,Rect2(32,11,64,105),false)
			"head":
				draw_rect(Rect2(28, 27, 72, 76), gold if reinforced else shadow)
				draw_rect(Rect2(36, 36, 56, 44), metal)
				draw_rect(Rect2(35, 54, 57, 10), Color("171a19"))
			"chest","outer","under":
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
var shade: ColorRect
var tooltip: PanelContainer
var tooltip_label: Label
var preview: ItemCell
var pressed_cell: ItemCell
var press_point := Vector2.ZERO
var pointer := Vector2.ZERO
var grid_cells: Array[ItemCell] = []
var directions: Label
var view_only := false
var supply_stacks := {}
var gold_label: Label
var protection_label: Label
var body_cells: Dictionary[String, ItemCell] = {}
var accessories_area: Panel
var backpack_area: Panel

func _ready() -> void:
	layer = 20
	hide()
	shade = ColorRect.new()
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

	_body_slot("under","Tunic",Vector2(19,80))
	_body_slot("outer","Surcoat",Vector2(255,80))
	_body_slot("head", "Head", Vector2(137, 91))
	_body_slot("chest", "Chest", Vector2(137, 214))
	_body_slot("right_arm", "Right arm", Vector2(19, 183))
	_body_slot("left_arm", "Left arm", Vector2(255, 183))
	protection_label = _label(window, "", Vector2(25, 389), MUTED, 15)
	_label(window, "Equipped accessories", Vector2(25, 423), GOLD, 18)
	accessories_area = _area(Vector2(25,456),Vector2(371,94))
	_label(window, "Backpack", Vector2(426, 91), GOLD, 20)
	backpack_area = _area(Vector2(424,125),Vector2(372,425))

	tooltip = PanelContainer.new()
	tooltip.theme = theme
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := _style(Color("0b0c0b"),EDGE)
	background.set_content_margin_all(9.)
	tooltip.add_theme_stylebox_override("panel",background)
	shade.add_child(tooltip)
	tooltip_label = Label.new()
	tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.add_child(tooltip_label)
	tooltip.hide()
	visibility_changed.connect(func():
		if not visible:
			_reset_drag()
			tooltip.hide()
	)

func open(gear: Gear, locked := false, supplies := {}) -> void:
	_reset_drag()
	view_only = locked
	supply_stacks = supplies.duplicate()
	directions.text = "Inventory is read-only." if locked else "Drag items between slots and the backpack."
	if inventory != gear:
		if inventory != null:
			inventory.changed.disconnect(_refresh)
		inventory = gear
		inventory.changed.connect(_refresh,CONNECT_DEFERRED)
	inventory.sync_provisions(supply_stacks)
	_refresh()
	pointer = shade.get_global_mouse_position()
	show()

func close() -> void:
	if visible:
		hide()
		closed.emit()

func _refresh() -> void:
	_reset_drag()
	tooltip.hide()
	gold_label.text = "Gold  %d" % inventory.gold
	protection_label.text = "Damage taken  %d%%" % roundi(inventory.damage_multiplier()*100)
	for slot in body_cells:
		_show_cell(body_cells[slot],inventory.body[slot])
	grid_cells.clear()
	_render_items(accessories_area,"accessories",inventory.accessories,5,1,60)
	_render_items(backpack_area,"backpack",inventory.backpack,5,6,62)

func _show_cell(cell: ItemCell, id: String) -> void:
	var count: int = supply_stacks.get(id,0)
	var words := ""
	if count > 0:
		words = "%s Ã—%d" % [id.capitalize(),count]
	elif not id.is_empty() and Gear.ITEMS.has(id):
		words = inventory.item_tooltip(id)
	cell.show_item(id,words,count)

func _render_items(area: Panel, destination: String, items: Array[String], columns: int, rows: int, side: int) -> void:
	var scroll_position := 0
	for child in area.get_children():
		if child is ScrollContainer:
			scroll_position = child.scroll_vertical
		area.remove_child(child)
		child.queue_free()
	var scroll := ScrollContainer.new()
	area.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	var grid := GridContainer.new()
	grid.columns = columns
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(grid)
	for index in maxi(columns*rows,items.size()):
		var cell := _cell(destination,side)
		cell.slot_index = index
		_show_cell(cell,items[index] if index<items.size() else "")
		grid.add_child(cell)
		grid_cells.append(cell)
	scroll.set_deferred("scroll_vertical",scroll_position)

func _body_slot(slot: String, heading: String, at: Vector2) -> void:
	_label(window,heading,at,GOLD,15)
	var cell := _cell(slot,78)
	cell.position = at+Vector2(20,23)
	window.add_child(cell)
	body_cells[slot] = cell

func _cell(destination: String, side: int) -> ItemCell:
	var cell := ItemCell.new()
	cell.destination = destination
	cell.custom_minimum_size = Vector2(side,side)
	cell.size = cell.custom_minimum_size
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cell.add_theme_stylebox_override("panel",_style(Color("0b0c0b"),Color("62583e")))
	cell.gui_input.connect(_press_cell.bind(cell))
	return cell

func _area(at: Vector2, extent: Vector2) -> Panel:
	var area := Panel.new()
	area.position = at
	area.size = extent
	area.mouse_filter = Control.MOUSE_FILTER_STOP
	area.add_theme_stylebox_override("panel",_style(Color("151612"),EDGE))
	window.add_child(area)
	return area

func _press_cell(event: InputEvent, cell: ItemCell) -> void:
	if view_only or cell.item_id.is_empty() or not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed_cell = cell
		press_point = cell.get_global_transform_with_canvas()*event.position
		cell.accept_event()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		pointer = event.position
	if not is_instance_valid(pressed_cell):
		return
	if event is InputEventMouseMotion:
		if not is_instance_valid(preview) and pointer.distance_to(press_point)>=4.:
			_begin_drag(pointer)
		if is_instance_valid(preview):
			preview.position = pointer-preview.size*.5
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if is_instance_valid(preview):
			var target := _cell_at(event.position)
			if is_instance_valid(target):
				inventory.move_to(pressed_cell.item_id,target.destination,target.slot_index)
			get_viewport().set_input_as_handled()
		_reset_drag()

func _begin_drag(pointer: Vector2) -> void:
	preview = ItemCell.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	shade.add_child(preview)
	preview.size = pressed_cell.size
	preview.position = pointer-preview.size*.5
	preview.show_item(pressed_cell.item_id,"",pressed_cell.quantity)
	pressed_cell.drag_hidden = true
	pressed_cell.queue_redraw()
	tooltip.hide()

func _reset_drag() -> void:
	if is_instance_valid(pressed_cell):
		pressed_cell.drag_hidden = false
		pressed_cell.queue_redraw()
	pressed_cell = null
	if is_instance_valid(preview):
		preview.hide()
		preview.queue_free()
		preview = null

func _cell_at(point: Vector2) -> ItemCell:
	for cell: ItemCell in body_cells.values():
		if cell.get_global_rect().has_point(point):
			return cell
	for cell in grid_cells:
		var scroller := cell.get_parent().get_parent() as ScrollContainer
		if scroller.get_global_rect().has_point(point) and cell.get_global_rect().has_point(point):
			return cell
	return null

func _process(_delta: float) -> void:
	if not visible or is_instance_valid(preview):
		return
	var cell := _cell_at(pointer)
	if not is_instance_valid(cell) or cell.details.is_empty():
		tooltip.hide()
		return
	if tooltip_label.text != cell.details:
		tooltip_label.text = cell.details
		tooltip.reset_size()
	tooltip.show()
	var limit := get_viewport().get_visible_rect().size-tooltip.get_combined_minimum_size()-Vector2(8,8)
	tooltip.position = (pointer+Vector2(14,18)).clamp(Vector2(8,8),limit.max(Vector2(8,8)))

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
