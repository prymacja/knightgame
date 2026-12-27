extends CanvasLayer

const MenuTheme=preload("res://menu_theme.gd")

signal closed
signal item_selected(id:String)

const Gear = preload("res://equipment_data.gd")
var item_art := preload("res://item_icons.gd").new()
const WHITE := Color("eee5ce")
const GOLD := Color("d2ac70")
const MUTED := Color("b0a78f")
const EDGE := Color("786444")
const CELL_SIDE:=68
const CELL_GAP:=6
# Contextual right actions wait briefly in either area, so a second
# press can equip/stow them without first changing their state.
const RIGHT_ACTION_WINDOW:=.30
const RIGHT_ACTIONS:={"lantern":"lantern","hood_up":"cowl","hood_down":"cowl","cape":"cape","censer":"censer","cloak_up":"cloak","cloak_down":"cloak","horse_caparison":"horse_caparison"}
# Fixed native viewport around the ground pivot; a held item never changes
# the paper doll's position or pixel size.
const FIGURE_CROP:=Rect2i(0,0,288,324)
const FIGURE_ZOOM:=2.
const FIGURE_FOOT:=Vector2(276,397)

class ItemCell extends Panel:
	var destination: String
	var column: String = ""
	var slot_index := -1
	var item_id := ""
	var quantity := 0
	var condition_fraction:=-1.
	var details := ""
	var detail_supply_count:=-1
	var detail_lit:=true
	var detail_censer_fuel:=""
	var drag_hidden := false
	var icon: Texture2D

	func show_item(id: String, words: String, count := 0) -> void:
		item_id = id
		details = words
		quantity = count
		queue_redraw()

	func icon_rect() -> Rect2:
		if not icon: return Rect2()
		var extent:=icon.get_size()
		# The atlas remains native 32 px; nearest filtering at the actual
		# slot size keeps the illustration large rather than jumping 1×/2×.
		var zoom:=maxf(0.,(minf(size.x,size.y)-4.)/maxf(extent.x,extent.y))
		var dimensions:Vector2=(extent*zoom).floor()
		return Rect2(((size-dimensions)*.5).round(),dimensions)

	func _draw() -> void:
		if item_id.is_empty() or drag_hidden:
			return
		if icon:
			draw_texture_rect(icon,icon_rect(),false)
		if condition_fraction>=0.:
			var bar:=Rect2(Vector2(5,size.y-5),Vector2(size.x-10,2))
			draw_rect(bar,Color("44392e"))
			draw_rect(Rect2(bar.position,Vector2(bar.size.x*condition_fraction,2)),Color("c2ab71") if condition_fraction>.35 else Color("ad6652"))
		if quantity>0:
			MenuTheme.draw_slot_quantity(self,get_theme_default_font(),quantity_origin(),str(quantity))

	func quantity_origin() -> Vector2:
		return MenuTheme.slot_quantity_origin(Rect2(Vector2.ZERO,size),get_theme_default_font(),str(quantity))

	func quantity_font_size() -> int:
		return MenuTheme.SLOT_QUANTITY_SIZE

# Camp-only overlay over the actual equipment panel; selected squares are
# holes in a single 50%-opaque shadow, with a one-pixel gold rim. Scrolling
# repositions clipped holes automatically; no duplicated inventory widgets.
class SelectionShade extends Control:
	var holes:Array[Rect2]=[]
	func _draw()->void:
		var blocks:Array[Rect2]=[Rect2(Vector2.ZERO,size)]
		for hole:Rect2 in holes:
			var next:Array[Rect2]=[]
			for block:Rect2 in blocks:
				var part:=block.intersection(hole)
				if not part.has_area():next.append(block);continue
				for strip:Rect2 in [Rect2(block.position,Vector2(block.size.x,part.position.y-block.position.y)),Rect2(Vector2(block.position.x,part.end.y),Vector2(block.size.x,block.end.y-part.end.y)),Rect2(Vector2(block.position.x,part.position.y),Vector2(part.position.x-block.position.x,part.size.y)),Rect2(Vector2(part.end.x,part.position.y),Vector2(block.end.x-part.end.x,part.size.y))]:
					if strip.has_area():next.append(strip)
			blocks=next
		for block:Rect2 in blocks:draw_rect(block,Color(0,0,0,.5))
		for hole:Rect2 in holes:draw_rect(hole.grow(-1),Color("d2ac70"),false,2.)

var selection_ids:Array=[]
var selection_set:Dictionary={}
var selection_mode:=false
var selection_shade:SelectionShade
var inventory: Gear
var knight := preload("res://wardrobe.gd").new()
var figure := TextureRect.new()
var figure_mask:Image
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
var heading_label:Label
var view_only := false
var supply_stacks := {}
var supply_actions:Dictionary={}
var gold_label: Label
var accessories_heading:Label
var protection_label: Label
var body_cells: Dictionary[String, ItemCell] = {}
var accessories_area: Panel
var backpack_area: Panel
var column_areas:Dictionary={}
var column_empty_cells:Dictionary={}
var refresh_pending:=false
var cape_palette:PanelContainer
var dye_target:="cape"
var dye_item_id:=""
var horse_panel:Panel
var horse_cells:Dictionary[String,ItemCell]={}
var pending_right_action:Dictionary={}
var right_action_remaining:=0.
const CapeDyes=preload("res://natural_cloth.gd")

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
	window.offset_left = -550
	window.offset_top = -352
	window.offset_right = 550
	window.offset_bottom = 352
	window.add_theme_stylebox_override("panel",MenuTheme.window(2.))
	var theme:=MenuTheme.make(16)
	window.theme=theme
	MenuTheme.attach(window)

	heading_label=_label(window, "Equipment", Vector2(26, 19), WHITE, 28)
	MenuTheme.heading(heading_label,30)
	directions = _label(window, "Inventory is read-only.", Vector2(26, 59), MUTED, 15)
	directions.hide()
	gold_label = _label(window, "", Vector2(25, 518), GOLD, 18)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.position = Vector2(976, 21)
	close_button.size = Vector2(98, 32)
	close_button.pressed.connect(close)
	window.add_child(close_button)

	horse_panel=Panel.new()
	shade.add_child(horse_panel)
	horse_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	horse_panel.offset_left=-608.
	horse_panel.offset_right=-504.
	horse_panel.offset_top=-106.
	horse_panel.offset_bottom=86.
	horse_panel.theme=theme
	horse_panel.add_theme_stylebox_override("panel",MenuTheme.window(2.))
	var horse_heading:=_label(horse_panel,"Horse",Vector2(18,15),GOLD,18)
	horse_heading.size.x=CELL_SIDE
	horse_heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for i:int in Gear.HORSE_SLOTS.size():
		var slot:String=Gear.HORSE_SLOTS[i]
		var horse_cell:=_cell(slot,CELL_SIDE)
		horse_cell.position=Vector2(18,40+i*CELL_SIDE)
		horse_panel.add_child(horse_cell)
		horse_cells[slot]=horse_cell
	horse_panel.hide()

	figure.position = FIGURE_FOOT-(Vector2(knight.ANCHOR*2)-Vector2(FIGURE_CROP.position))*FIGURE_ZOOM
	figure.size = Vector2(FIGURE_CROP.size)*FIGURE_ZOOM
	figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figure.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	figure.modulate = Color.WHITE
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(figure)

	# Anatomical right arm is on the viewer's left, as in the old paper doll.
	# Both stacked equipment columns are independent of these two hands;
	# the actual knight art remains visible between the columns.
	_body_slot("right_arm", "Right arm", Vector2(30, 218))
	_body_slot("left_arm", "Left arm", Vector2(466, 218))
	_body_column("head","Head",Vector2(145,72),["hood","coif_layer","head"])
	_body_column("body","Body",Vector2(355,72),["under","padding","mail_layer","chest","outer","cape"])
	protection_label = _label(window, "", Vector2(25, 490), MUTED, 15)
	accessories_heading=_label(window, "Accessories", Vector2(25, 518), GOLD, 18)
	accessories_area = _area(Vector2(25,545),Vector2(544,148))
	_label(window, "Backpack", Vector2(590, 75), GOLD, 20)
	backpack_area = _area(Vector2(590,100),Vector2(484,598))

	tooltip = PanelContainer.new()
	tooltip.theme = theme
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Camp's selection shade dims the window, not the name of the item
	# currently being inspected. Keep the tooltip above that shade.
	tooltip.z_index = 8
	var background := _style(Color("0b0c0b"),EDGE)
	background.set_content_margin_all(9.)
	tooltip.add_theme_stylebox_override("panel",background)
	shade.add_child(tooltip)
	tooltip_label = Label.new()
	tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.add_child(tooltip_label)
	tooltip.hide()
	cape_palette=PanelContainer.new()
	cape_palette.add_theme_stylebox_override("panel",MenuTheme.window(6.))
	cape_palette.theme=theme
	shade.add_child(cape_palette)
	var dye_row:=HBoxContainer.new()
	cape_palette.add_child(dye_row)
	_populate_dye_palette(false)
	cape_palette.hide()
	visibility_changed.connect(func():
		if not visible:
			_clear_right_action()
			_reset_drag()
			tooltip.hide()
			cape_palette.hide()
	)

func open(gear: Gear, locked := false, supplies := {}, actions:Dictionary={},horse_owned:=false) -> void:
	_clear_right_action()
	selection_mode=false
	heading_label.text="Equipment"
	heading_label.z_index=0
	selection_ids.clear()
	selection_set.clear()
	if is_instance_valid(selection_shade): selection_shade.hide()
	_reset_drag()
	view_only = locked
	horse_panel.visible=horse_owned
	# Center the two attached panels as a single composition, keeping the
	# existing paper doll and grid geometry intact.
	window.offset_left=-504. if horse_owned else -550.
	window.offset_right=596. if horse_owned else 550.
	supply_stacks = supplies.duplicate()
	supply_actions=actions
	directions.visible = locked
	if inventory != gear:
		if inventory != null:
			inventory.changed.disconnect(_refresh)
		inventory = gear
		inventory.changed.connect(_refresh,CONNECT_DEFERRED)
	inventory.sync_provisions(supply_stacks)
	# Rebuild once on open from the authoritative current inventory.
	# Durability changes while closed must not reconstruct hidden Controls.
	show()
	_refresh()
	pointer = shade.get_global_mouse_position()

func open_selection(gear:Gear,supplies:Dictionary,eligible:Array,heading:="Equipment")->void:
	open(gear,true,supplies)
	selection_mode=true
	heading_label.text=heading
	heading_label.z_index=6
	selection_ids=eligible.duplicate()
	for id in selection_ids:selection_set[id]=true
	directions.hide()
	if not is_instance_valid(selection_shade):
		selection_shade=SelectionShade.new()
		selection_shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
		selection_shade.z_index=5
		window.add_child(selection_shade)
		selection_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	selection_shade.show()
	_update_selection_shade()

func _update_selection_shade()->void:
	if not selection_mode or not is_instance_valid(selection_shade):return
	var holes:Array[Rect2]=[]
	for cell:ItemCell in body_cells.values()+_visible_grid_cells():
		if not cell.is_visible_in_tree() or not selection_set.has(cell.item_id):continue
		var transform:=window.get_global_transform_with_canvas().affine_inverse()*cell.get_global_transform_with_canvas()
		var at:=Rect2(transform*Vector2.ZERO,transform*cell.size-transform*Vector2.ZERO)
		if cell.destination in ["backpack","accessories"]:
			var scroller:=cell.get_parent().get_parent() as ScrollContainer
			var scroll_transform:=window.get_global_transform_with_canvas().affine_inverse()*scroller.get_global_transform_with_canvas()
			at=at.intersection(Rect2(scroll_transform*Vector2.ZERO,scroll_transform*scroller.size-scroll_transform*Vector2.ZERO))
		if at.has_area():holes.append(at)
	if selection_shade.holes!=holes:
		selection_shade.holes=holes
		selection_shade.queue_redraw()

func _use_supply(action:String) -> bool:
	if view_only or not supply_actions.has(action): return false
	var use:Callable=supply_actions[action]
	if use.call():
		if supply_actions.has("counts"):
			var counts:Callable=supply_actions.counts
			supply_stacks=counts.call()
		inventory.sync_provisions(supply_stacks)
		_refresh()
		return true
	return false

func close() -> void:
	if visible:
		# A final single click followed by closing EQ still counts as a
		# single action, not a discarded click or a delayed gameplay action.
		_finish_right_action()
		hide()
		closed.emit()

func _refresh() -> void:
	if not visible:
		return
	# Defer changed-signal rebuilding as soon as a press owns a cell, not
	# just once a drag preview exists. A delayed right action may update
	# inventory during the left press before its first mouse motion.
	if is_instance_valid(pressed_cell):
		refresh_pending=true
		return
	_reset_drag()
	tooltip.hide()
	inventory.normalize_wear_layers()
	knight.look = knight.DEFAULT.duplicate()
	knight.look.merge(inventory.appearance,true)
	knight.equip(inventory.body,inventory.accessories)
	knight.lantern_lit=inventory.is_lit("lantern")
	item_art.configure(knight.look)
	if knight.render("Idle",0,2):
		var art := AtlasTexture.new()
		var figure_pixels:=knight.fine_pixels()
		art.atlas = ImageTexture.create_from_image(figure_pixels)
		art.region = Rect2(FIGURE_CROP)
		figure_mask=figure_pixels.get_region(FIGURE_CROP)
		figure.texture = art
	gold_label.text = "Gold  %d" % inventory.gold
	protection_label.text = "Damage taken  %d%%" % roundi(inventory.damage_multiplier()*100)
	for slot in body_cells:
		_show_cell(body_cells[slot],inventory.body.get(slot,""))
	if horse_panel.visible:
		for slot:String in horse_cells:_show_cell(horse_cells[slot],inventory.item_at(slot))
	for column:String in column_areas: _layout_column(column)
	grid_cells.clear()
	_render_items(accessories_area,"accessories",inventory.accessories,7,2,CELL_SIDE)
	_render_items(backpack_area,"backpack",inventory.backpack,6,8,CELL_SIDE)
	_align_gold_label.call_deferred()

func _align_gold_label() -> void:
	var last_accessory: ItemCell
	for cell: ItemCell in grid_cells:
		if cell.destination == "accessories" and cell.slot_index == 13:
			last_accessory = cell
			break
	if not is_instance_valid(last_accessory):
		return
	var cell_to_window := window.get_global_transform_with_canvas().affine_inverse() * last_accessory.get_global_transform_with_canvas()
	var right_edge := (cell_to_window * Vector2(last_accessory.size.x, 0.0)).x
	var label_height:=gold_label.get_combined_minimum_size().y
	gold_label.size = Vector2(right_edge - gold_label.position.x, label_height)
	# Center the shared heading in the clear gap between the maximum
	# six-layer stack and the first accessory row, irrespective of gear.
	var column_bottom:float=column_areas.body.position.y+Gear.BODY_LAYERS.size()*CELL_SIDE
	var first_row:float=(cell_to_window*Vector2.ZERO).y-CELL_SIDE-CELL_GAP
	gold_label.position.y=roundf((column_bottom+first_row-label_height)*.5)
	accessories_heading.position.y=gold_label.position.y

func _show_cell(cell: ItemCell, id: String) -> void:
	var base:=Gear.catalog_id(id)
	var supply_count:int=supply_stacks.get(id,0)
	var count:=inventory.material_count(id) if Gear.MATERIALS.has(id) else supply_count
	if id=="torch":count=inventory.torch_count()
	var fraction:float=inventory.condition_of(id) if Gear.CONDITION_KIND.has(base) else -1.
	var lit:bool=inventory.copy_lit(id) if base=="lantern" else inventory.censer_lit(id) if base=="censer" else true
	var fuel:String=inventory.censer_fuel(id) if base=="censer" else ""
	if base=="censer":fraction=inventory.censer_remaining(id) if not fuel.is_empty() else -1.
	var icon:Texture2D=item_art.icon_variant(base,inventory.item_color(id),lit)
	# The exact physical ID, counts, wear, wick, and resolved dyed icon
	# account for all dynamic tooltip and slot data. Do not format the
	# static technical description or redraw an unchanged cell.
	if cell.item_id==id and cell.quantity==count and cell.condition_fraction==fraction and cell.icon==icon and cell.detail_supply_count==supply_count and cell.detail_lit==lit and cell.detail_censer_fuel==fuel:return
	var words:=""
	if Gear.MATERIALS.has(id):
		words=inventory.item_tooltip(id)
	elif supply_count>0:
		words="%s ×%d" % [inventory.item_label(id),supply_count]
	elif not id.is_empty() and Gear.ITEMS.has(base):
		words=inventory.item_tooltip(id)
	cell.detail_supply_count=supply_count
	cell.detail_lit=lit
	cell.detail_censer_fuel=fuel
	cell.condition_fraction=fraction
	cell.icon=icon
	cell.show_item(id,words,count)

func _render_items(area: Panel, destination: String, items: Array[String], columns: int, rows: int, side: int) -> void:
	# Keep real Control identities and scroll containers stable across
	# equipment or currency changes. Grow/shrink only at the bag boundary.
	var scroll:ScrollContainer=area.get_child(0) as ScrollContainer if area.get_child_count()>0 else null
	var grid:GridContainer
	if not is_instance_valid(scroll):
		scroll=ScrollContainer.new()
		area.add_child(scroll)
		scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,3)
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.mouse_filter=Control.MOUSE_FILTER_PASS
		grid=GridContainer.new()
		grid.columns=columns
		grid.add_theme_constant_override("h_separation",CELL_GAP)
		grid.add_theme_constant_override("v_separation",CELL_GAP)
		grid.mouse_filter=Control.MOUSE_FILTER_PASS
		scroll.add_child(grid)
	else:grid=scroll.get_child(0) as GridContainer
	var scroll_position:=scroll.scroll_vertical
	var previous_count:=grid.get_child_count()
	# Keep a visible empty destination even when the spawner has filled
	# every existing row. New rows remain inside the scrollable backpack.
	var reserve:=1 if destination=="backpack" else 0
	var cell_count:=maxi(columns*rows,ceili(float(items.size()+reserve)/columns)*columns)
	while grid.get_child_count()>cell_count:
		var retired:=grid.get_child(grid.get_child_count()-1)
		grid.remove_child(retired)
		retired.queue_free()
	for index in cell_count:
		var cell:ItemCell
		if index<grid.get_child_count():cell=grid.get_child(index) as ItemCell
		else:
			cell=_cell(destination,side)
			cell.slot_index=index
			grid.add_child(cell)
		_show_cell(cell,items[index] if index<items.size() else "")
		grid_cells.append(cell)
	if previous_count!=cell_count:scroll.set_deferred("scroll_vertical",scroll_position)

func _body_slot(slot: String, heading: String, at: Vector2) -> void:
	var label:=_label(window,heading,at,GOLD,15)
	label.size.x=CELL_SIDE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var cell := _cell(slot,CELL_SIDE)
	cell.position = at+Vector2(0,27)
	window.add_child(cell)
	body_cells[slot] = cell

func _body_column(column:String,heading:String,at:Vector2,slots:Array) -> void:
	var label:=_label(window,heading,at,GOLD,18)
	label.size.x=CELL_SIDE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var area:=Control.new()
	area.position=at+Vector2(0,29)
	area.size=Vector2(CELL_SIDE,slots.size()*CELL_SIDE)
	area.mouse_filter=Control.MOUSE_FILTER_IGNORE
	window.add_child(area)
	column_areas[column]=area
	for slot:String in slots:
		var cell:=_cell(slot,CELL_SIDE)
		cell.column=column
		area.add_child(cell)
		cell.hide()
		body_cells[slot]=cell
	var empty:=_cell(column,CELL_SIDE)
	empty.column=column
	area.add_child(empty)
	empty.hide()
	column_empty_cells[column]=empty

func _layout_column(column:String) -> void:
	# Persistent cell objects keep the press/drag source stable. Only occupied
	# layers get a square, visually outer-to-inner. A single extra
	# blank is offered when another compatible layer could actually fit.
	for cell:ItemCell in body_cells.values():
		if cell.column==column: cell.hide()
	var layers:Array=inventory.column_layers(column)
	layers.reverse()
	var row:=0
	for slot:String in layers:
		var cell:ItemCell=body_cells[slot]
		cell.position=Vector2(0,row*CELL_SIDE)
		cell.show()
		row+=1
	var empty:ItemCell=column_empty_cells[column]
	empty.position=Vector2(0,row*CELL_SIDE)
	empty.visible=inventory.column_can_expand(column)
	# Only consecutive touching visible squares are drop zones.
	column_areas[column].size.y=maxi(CELL_SIDE,(row+int(empty.visible))*CELL_SIDE)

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
	area.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	window.add_child(area)
	return area

func _consume_item(id:String)->bool:
	# Only the two actual counted provisions can be used on the wearer.
	# Oil remains an item-on-lantern gesture, not a generic drink action.
	var action: String="ration" if id=="food" else ("potion" if id=="potion" else "")
	if action.is_empty() or view_only or int(supply_stacks.get(id,0))<=0 or not inventory.owns(id): return false
	return _use_supply(action)

func _figure_hit(at:Vector2)->bool:
	if figure_mask==null or figure_mask.is_empty() or not figure.is_visible_in_tree(): return false
	# The native crop has a fixed ground pivot; the whole transparent rectangular
	# widget is not the knight. Test the actual opaque sprite with a small
	# screen-space tolerance, so thin limbs/cloth don't require pixel hunts.
	var native:=Vector2(figure_mask.get_size())
	var zoom:=minf(figure.size.x/native.x,figure.size.y/native.y)
	if zoom<=0.: return false
	var local:=figure.get_global_transform_with_canvas().affine_inverse()*at
	var drawn:=Rect2((figure.size-native*zoom)*.5,native*zoom)
	if not drawn.grow(4.).has_point(local): return false
	var p:=Vector2i(((local-drawn.position)/zoom).floor())
	var reach:=maxi(1,ceili(4./zoom))
	for y in range(p.y-reach,p.y+reach+1):
		for x in range(p.x-reach,p.x+reach+1):
			if Rect2i(Vector2i.ZERO,figure_mask.get_size()).has_point(Vector2i(x,y)) and figure_mask.get_pixel(x,y).a>.1:
				return true
	return false

func _right_action_for(id:String)->String:
	return str(RIGHT_ACTIONS.get(Gear.catalog_id(id),""))

func _clear_right_action()->void:
	pending_right_action.clear()
	right_action_remaining=0.

func _change_censer(operation:String,id:String,fuel: String="")->bool:
	if view_only or selection_mode:return false
	if supply_actions.has("censer_change"):return supply_actions.censer_change.call(operation,id,fuel)
	match operation:
		"load":return inventory.load_censer(id,fuel)
		"empty":return inventory.empty_censer(id)
		"toggle":return inventory.toggle_censer(id)
	return false

# Use the existing compact EQ palette for the four plate-style finishes,
# without changing its ordinary eight-swatch cloth behavior.
func _populate_dye_palette(metal_finish:bool)->void:
	var dye_row:HBoxContainer=cape_palette.get_child(0)
	for child in dye_row.get_children():
		dye_row.remove_child(child)
		child.queue_free()
	var swatches:Array=Gear.Dyes.STEEL_SWATCHES if metal_finish else CapeDyes.SWATCHES
	var names:Array=Gear.Dyes.STEEL_NAMES if metal_finish else CapeDyes.NAMES
	for i in swatches.size():
		var dye:=Color(swatches[i])
		var swatch:=Button.new()
		swatch.custom_minimum_size=Vector2(28,30)
		swatch.tooltip_text=names[i]
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			var style:=MenuTheme.pointed_compact(dye,MenuTheme.GOLD if state!="normal" else dye.darkened(.25))
			style.set_content_margin_all(0.)
			swatch.add_theme_stylebox_override(state,style)
		swatch.pressed.connect(func():
			cape_palette.hide()
			if not view_only:
				if dye_target=="cloak" and inventory.acquisition_owns("cloak_down"):
					if supply_actions.has("cloak_change"):supply_actions.cloak_change.call("dye",dye_item_id,dye)
					else:inventory.set_item_dye(dye_item_id,dye)
				elif dye_target=="cape" and inventory.owns("cape"):
					inventory.set_item_dye(dye_item_id,dye)
				elif dye_target=="horse_caparison" and inventory.owns("horse_caparison"):
					inventory.set_item_dye(dye_item_id,dye)
				elif dye_target in ["decorative_hat","bascinet_finish"] and inventory.owns(dye_item_id):
					if supply_actions.has("cloak_change"):supply_actions.cloak_change.call("dye",dye_item_id,dye)
					else:inventory.set_item_dye(dye_item_id,dye))
		dye_row.add_child(swatch)

func _open_dye_palette(point:Vector2,target:String,id:String)->void:
	dye_target=target
	dye_item_id=id
	_populate_dye_palette(target=="bascinet_finish")
	cape_palette.reset_size()
	tooltip.hide()
	var extent:=cape_palette.get_combined_minimum_size()
	var at:Vector2=shade.get_global_transform_with_canvas().affine_inverse()*point+Vector2(8,8)
	cape_palette.position=Vector2(clampf(at.x,0.,maxf(0.,shade.size.x-extent.x)),clampf(at.y,0.,maxf(0.,shade.size.y-extent.y)))
	cape_palette.show()

func _perform_right_action(action:Dictionary)->void:
	var id:String=action.id
	if view_only or selection_mode or inventory==null or inventory.item_at(action.destination,action.index)!=id:return
	match _right_action_for(id):
		"lantern":
			# The canonical lamp owns the expedition's checkpointed wick.
			# A separate reserve may store its own wick without altering it.
			if id=="lantern":
				if supply_actions.has("lantern_toggle"):supply_actions.lantern_toggle.call()
				else:inventory.toggle_lantern()
			else:inventory.toggle_lantern_copy(id)
		"censer":
			_change_censer("toggle",id)
		"cape","horse_caparison":_open_dye_palette(action.point,Gear.catalog_id(id),id)
		"cloak":
			var changed:bool=supply_actions.cloak_change.call("toggle",id,Color.WHITE) if supply_actions.has("cloak_change") else inventory.toggle_cloak(id)
			if changed:
				for cell:ItemCell in body_cells.values()+grid_cells:
					var current:=inventory.item_at(cell.destination,cell.slot_index)
					if current!=cell.item_id:_show_cell(cell,current)
		"cowl":
			var hat_conflict:bool=inventory.body.head in Gear.DECORATIVE_HATS
			var switched:bool=supply_actions.cloak_change.call("cowl",id,Color.WHITE) if hat_conflict and supply_actions.has("cloak_change") else inventory.toggle_cowl(id)
			if switched:
				# Legacy state exchange can rename *both* physical cowls;
				# coalesced input may immediately address either visible cell.
				# No equipment location or column shape changed here.
				for cell:ItemCell in body_cells.values()+grid_cells:
					var current:=inventory.item_at(cell.destination,cell.slot_index)
					if current!=cell.item_id and (Gear.is_cowl(current) or Gear.is_cowl(cell.item_id) or Gear.catalog_id(current) in Gear.DECORATIVE_HATS or Gear.catalog_id(cell.item_id) in Gear.DECORATIVE_HATS):
						_show_cell(cell,current)

func _finish_right_action()->void:
	if pending_right_action.is_empty():return
	var action:=pending_right_action.duplicate()
	_clear_right_action()
	_perform_right_action(action)

func _right_click(cell:ItemCell,event:InputEventMouseButton)->void:
	# The first press may have rebuilt every grid cell before the second;
	# match the authoritative physical item and slot, never a Control node.
	var id:=cell.item_id
	var destination:=cell.destination
	var index:=cell.slot_index
	if inventory.item_at(destination,index)!=id:return
	var equipped:=destination!="backpack"
	var same:bool=not pending_right_action.is_empty() and pending_right_action.id==id and pending_right_action.destination==destination and pending_right_action.index==index
	var at:=cell.get_global_transform_with_canvas()*event.position
	cell.accept_event()
	_reset_drag()
	if same:_clear_right_action()
	else:_finish_right_action()
	# Flushing another pending contextual action may swap the state IDs
	# of two legacy cowls in place. The clicked slot still owns the
	# physical item, but its old ID may now belong to the other cowl.
	id=inventory.item_at(destination,index)
	if id.is_empty() or view_only or selection_mode:return
	# A coalesced next press on this same slot may arrive before the full
	# deferred refresh. Keep its newly assigned state ID current now.
	if cell.item_id!=id:_show_cell(cell,id)
	if event.shift_pressed and not event.ctrl_pressed:
		if Gear.is_cloak(id):
			_open_dye_palette(at,"cloak",id)
			return
		if Gear.catalog_id(id) in Gear.DYEABLE_HATS:
			_open_dye_palette(at,"decorative_hat",id)
			return
		if Gear.catalog_id(id) in Gear.BASCINETS:
			_open_dye_palette(at,"bascinet_finish",id)
			return
	var actionable:=not _right_action_for(id).is_empty()
	if not actionable or event.ctrl_pressed or same:
		# Both directions use the same validated move transactions:
		# preserve wear, reserve counts, dyes and physical item identities.
		if equipped:inventory.move(id,"backpack")
		elif Gear.catalog_id(id) not in Gear.HORSE_ITEMS or horse_panel.visible:inventory.quick_equip(id)
		return
	pending_right_action={"id":id,"destination":destination,"index":index,"point":at}
	right_action_remaining=RIGHT_ACTION_WINDOW

func _press_cell(event: InputEvent, cell: ItemCell) -> void:
	if selection_mode:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			cell.accept_event()
			if cell.item_id in selection_ids and inventory.item_at(cell.destination,cell.slot_index)==cell.item_id:
				item_selected.emit(cell.item_id)
		return
	if view_only or cell.item_id.is_empty() or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index==MOUSE_BUTTON_RIGHT:
		_right_click(cell,event)
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var destination:=cell.destination
		var index:=cell.slot_index
		if inventory.item_at(destination,index)!=cell.item_id:return
		_finish_right_action()
		var id:=inventory.item_at(destination,index)
		if id.is_empty() or view_only or selection_mode:return
		# Refresh the clicked entry from its authoritative physical slot
		# before reserving it for a press/drag. Defer the full grid rebuild
		# until release so a frame between press and motion cannot kill it.
		_show_cell(cell,id)
		if event.ctrl_pressed and Gear.catalog_id(id)=="censer":
			cell.accept_event()
			_reset_drag()
			_change_censer("empty",id)
			return
		if event.double_click and id in ["food","potion"]:
			# Consume once on the double-click press; its release is never a
			# drag/drop or another use. Accept before replacing the old cell.
			cell.accept_event()
			_reset_drag()
			_consume_item(id)
			return
		pressed_cell = cell
		press_point = cell.get_global_transform_with_canvas()*event.position
		cell.accept_event()

func _notification(what:int)->void:
	if what in [NOTIFICATION_WM_MOUSE_EXIT,NOTIFICATION_APPLICATION_FOCUS_OUT] and is_instance_valid(pressed_cell):
		_reset_drag()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if cape_palette.visible:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			cape_palette.hide()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and not _contains(cape_palette,event.position):cape_palette.hide()
	var preset:=Gear.Loadouts.input_slot(event,true)
	if preset>=0:
		# EQ owns this chord even when read-only or a drag is active.
		# Do not let a remapped number close EQ or trigger interaction.
		var focus:=get_viewport().gui_get_focus_owner()
		if not view_only and inventory!=null and not is_instance_valid(pressed_cell) and not focus is LineEdit and not focus is TextEdit:
			if supply_actions.has("loadout_save"): supply_actions.loadout_save.call(preset)
			else: inventory.save_loadout(preset)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		pointer = event.position
	if not is_instance_valid(pressed_cell):
		return
	# A refresh is deferred during this gesture; an external mutation
	# must not let an old icon move/drop a different physical item.
	if inventory.item_at(pressed_cell.destination,pressed_cell.slot_index)!=pressed_cell.item_id:
		_reset_drag()
		return
	if event is InputEventMouseMotion:
		if not is_instance_valid(preview) and pointer.distance_to(press_point)>=4.:
			_begin_drag(pointer)
		if is_instance_valid(preview):
			preview.position = shade.get_global_transform_with_canvas().affine_inverse()*pointer-preview.size*.5
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		# Even a coalesced move/release can be an intentional drag. The source
		# must still be the same live pressed cell from before this motion.
		if not is_instance_valid(preview) and pointer.distance_to(press_point)>=4.:
			_begin_drag(pointer)
		if is_instance_valid(preview):
			var target := _drop_cell_at(event.position,pressed_cell.item_id)
			if is_instance_valid(target):
				_equip_drop(pressed_cell.item_id,target)
			elif _figure_hit(event.position):
				_consume_item(pressed_cell.item_id)
			elif not _contains_equipment(event.position) and get_viewport().get_visible_rect().has_point(event.position) and supply_actions.has("ground_drop") and not view_only:
				# An invalid square inside EQ is never a discard. Use the actual
				# original cell identity, even when the visible grid has scrolled.
				if supply_actions.ground_drop.call(pressed_cell.item_id,pressed_cell.destination,pressed_cell.slot_index):
					if supply_actions.has("counts"): supply_stacks=supply_actions.counts.call()
					refresh_pending=true
			elif not _contains_equipment(event.position) and get_viewport().get_visible_rect().has_point(event.position) and supply_actions.has("surface_discard") and not view_only:
				if supply_actions.surface_discard.call(pressed_cell.item_id,pressed_cell.destination,pressed_cell.slot_index):
					if supply_actions.has("counts"): supply_stacks=supply_actions.counts.call()
					refresh_pending=true
			get_viewport().set_input_as_handled()
		_reset_drag()

func _begin_drag(pointer: Vector2) -> void:
	get_tree().call_group("soundscape","play","paper",-23.)
	preview = ItemCell.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	shade.add_child(preview)
	preview.size = pressed_cell.size
	preview.position = shade.get_global_transform_with_canvas().affine_inverse()*pointer-preview.size*.5
	preview.icon = pressed_cell.icon
	preview.show_item(pressed_cell.item_id,"",pressed_cell.quantity)
	pressed_cell.drag_hidden = true
	pressed_cell.queue_redraw()
	tooltip.hide()

func _reset_drag() -> void:
	if is_instance_valid(preview) and is_inside_tree():
		get_tree().call_group("soundscape","play","buckle",-19.)
	if is_instance_valid(pressed_cell):
		pressed_cell.drag_hidden = false
		pressed_cell.queue_redraw()
	pressed_cell = null
	if is_instance_valid(preview):
		preview.hide()
		preview.queue_free()
		preview = null
	if refresh_pending:
		refresh_pending=false
		_refresh.call_deferred()

# Input positions are viewport coordinates, not each control's local
# coordinates. Canvas-aware conversion works with content scaling and
# scrolling, including the actual left/right cells and accessory strip.
func _contains(control: Control, point:Vector2)->bool:
	return control.is_visible_in_tree() and Rect2(Vector2.ZERO,control.size).has_point(control.get_global_transform_with_canvas().affine_inverse()*point)

func _contains_equipment(point:Vector2)->bool:
	return _contains(window,point) or _contains(horse_panel,point)

func _cell_at(point: Vector2) -> ItemCell:
	for cell: ItemCell in body_cells.values()+horse_cells.values():
		if _contains(cell,point):
			return cell
	for cell:ItemCell in column_empty_cells.values():
		if _contains(cell,point): return cell
	for area in [accessories_area,backpack_area]:
		if area.get_child_count()==0:continue
		var scroll:ScrollContainer=area.get_child(0) as ScrollContainer
		var grid:GridContainer=scroll.get_child(0) as GridContainer
		var cell:=grid_cell_at(grid,scroll,point)
		if is_instance_valid(cell):return cell
	return null

# A uniform regular grid has an exact cell index at a canvas coordinate;
# scroll amount is already included by its transform, including scaling.
# Retain the final rectangle check to reject gutters and clipped edges.
static func grid_cell_at(grid:GridContainer,scroll:ScrollContainer,point:Vector2)->ItemCell:
	return MenuTheme.regular_grid_child_at(grid,scroll,point) as ItemCell

func _visible_grid_cells()->Array[ItemCell]:
	var result:Array[ItemCell]=[]
	for area in [accessories_area,backpack_area]:
		if area.get_child_count()==0:continue
		var scroll:=area.get_child(0) as ScrollContainer
		var grid:=scroll.get_child(0) as GridContainer
		for cell in MenuTheme.visible_grid_rows(grid,scroll):result.append(cell as ItemCell)
	return result

# Work in viewport coordinates, not local grid coordinates: the scroll pane
# may clip a row and the centered equipment window can be scaled.
func _cell_canvas_rect(control:Control)->Rect2:
	return control.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,control.size)

func _horse_drop_slot(id:String)->String:
	var base:=Gear.catalog_id(id)
	return str(Gear.ITEMS[base].slot) if base in Gear.HORSE_ITEMS else ""

func _near_drop_eligible(id:String,target:ItemCell)->bool:
	if view_only:return false
	if target.destination in Gear.HORSE_SLOTS:
		var slot:=_horse_drop_slot(id)
		return not slot.is_empty() and (inventory.location(id)==slot or inventory.can_move_to(id,slot))
	if id==target.item_id:return true # Releasing near one's own square is a no-op.
	if Gear.catalog_id(target.item_id)=="censer" and id in Gear.CENSER_FUELS:
		return inventory.can_load_censer(target.item_id,id)
	if id=="fuel" and target.item_id=="lantern":
		return inventory.owns("fuel") and int(supply_stacks.get("fuel",0))>0 and inventory.can_refill_lantern() and supply_actions.has("refill")
	if not target.column.is_empty():
		var slot:=inventory.column_drop_slot(id,target.column)
		return not slot.is_empty() and (inventory.location(id)==slot or inventory.can_move_to(id,slot,-1))
	if inventory.can_move_to(id,target.destination,target.slot_index):return true
	if Gear.catalog_id(id) in Gear.SHIELDS and inventory.location(id)=="backpack" and target.destination in ["right_arm","left_arm"]:
		var opposite:="left_arm" if target.destination=="right_arm" else "right_arm"
		return inventory.body[opposite] in Gear.SHIELDS and inventory.can_move_to(id,opposite,-1)
	return false

func _drop_cell_at(point:Vector2,id:String)->ItemCell:
	var exact:=_cell_at(point)
	if is_instance_valid(exact):return exact # Never redirect an explicit, incompatible square.
	if not _contains_equipment(point) or _figure_hit(point):return null
	var bounds:=_cell_canvas_rect(window)
	# Nearby gutters and padding snap; the rest of the paper doll and empty
	# window remain blank. A genuine release outside still drops/discards.
	var radius:=CELL_SIDE*.5*bounds.size.x/window.size.x
	var best:ItemCell
	var best_distance:=radius*radius
	var best_center:=INF
	for candidate:ItemCell in body_cells.values()+horse_cells.values()+column_empty_cells.values()+_visible_grid_cells():
		if not candidate.is_visible_in_tree():continue
		var clip_bounds:=_cell_canvas_rect(horse_panel) if candidate.destination in Gear.HORSE_SLOTS else bounds
		var rect:=_cell_canvas_rect(candidate).intersection(clip_bounds)
		if candidate.destination in ["backpack","accessories"]:
			var scroller:=candidate.get_parent().get_parent() as ScrollContainer
			rect=rect.intersection(_cell_canvas_rect(scroller))
		if not rect.has_area():continue
		var distance:=point.distance_squared_to(point.clamp(rect.position,rect.end))
		var center:=point.distance_squared_to(rect.get_center())
		if distance>best_distance or (is_equal_approx(distance,best_distance) and center>=best_center):continue
		if not _near_drop_eligible(id,candidate):continue
		best=candidate
		best_distance=distance
		best_center=center
	return best

func _equip_drop(id:String,target:ItemCell)->bool:
	# Oil is a run provision, not equippable gear. A drop onto the
	# lantern is a use gesture, never a swap (even if already full).
	if view_only: return false
	if target.destination in Gear.HORSE_SLOTS:
		var slot:=_horse_drop_slot(id)
		return not slot.is_empty() and inventory.move_to(id,slot)
	if id in Gear.CENSER_FUELS and Gear.catalog_id(target.item_id)=="censer":
		if inventory.item_at(target.destination,target.slot_index)!=target.item_id:return false
		return _change_censer("load",target.item_id,id)
	if id=="fuel" and target.item_id=="lantern":
		if inventory.item_at(target.destination,target.slot_index)!="lantern" or not inventory.owns("fuel") or int(supply_stacks.get("fuel",0))<=0 or not inventory.can_refill_lantern():
			return false
		return _use_supply("refill")
	if not target.column.is_empty():
		var slot:=inventory.column_drop_slot(id,target.column)
		return not slot.is_empty() and inventory.move_to(id,slot,-1)
	if inventory.move_to(id,target.destination,target.slot_index): return true
	# A shield dropped on the weapon arm while another shield is worn
	# naturally replaces the shield; don't require users to infer which
	# of the two paper-doll slots currently contains the real shield.
	if Gear.catalog_id(id) in Gear.SHIELDS and inventory.location(id)=="backpack" and target.destination in ["right_arm","left_arm"]:
		var opposite:="left_arm" if target.destination=="right_arm" else "right_arm"
		if inventory.body[opposite] in Gear.SHIELDS:
			return inventory.move_to(id,opposite,-1)
	return false

func _process(delta: float) -> void:
	if visible and not pending_right_action.is_empty():
		right_action_remaining-=delta
		if right_action_remaining<=0.:_finish_right_action()
	if visible and selection_mode: _update_selection_shade()
	if not visible or is_instance_valid(preview):
		return
	if cape_palette.visible:
		tooltip.hide()
		return
	var cell := _cell_at(pointer)
	if not is_instance_valid(cell) or cell.details.is_empty():
		tooltip.hide()
		return
	var hover_text:=str(inventory.item_label(cell.item_id)) if selection_mode else cell.details
	if tooltip_label.text != hover_text:
		tooltip_label.text = hover_text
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
	return MenuTheme.button(fill,border)
