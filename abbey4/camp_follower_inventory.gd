extends PanelContainer
## Read-only flattened inventory for overnight follower assignments. Unlike
## normal Equipment, it never creates or relocates an actual item or stack.
signal closed
signal item_selected(id:String)
const EquipmentView=preload("res://equipment.gd")
const Gear=preload("res://equipment_data.gd")
const MenuTheme=preload("res://menu_theme.gd")
const Icons=preload("res://item_icons.gd")
const COLUMNS:=10
const MIN_ROWS:=8
const CELL_SIDE:=68
const CELL_GAP:=6
var inventory:Gear
var supplies:Dictionary={}
var selection_ids:Array=[]
var selection_set:Dictionary={}
var eligible_style:=MenuTheme.button(Color("0b0c0b"),Color("d2ac70"))
var inactive_style:=MenuTheme.button(Color("0b0c0b"),Color("62583e"))
var item_art:=Icons.new()
var grid_cells:Array[EquipmentView.ItemCell]=[]
var scroll:ScrollContainer
var grid:GridContainer
var row_content:VBoxContainer
var row_heading:Label
var row_back:Button
var hover_tooltip:PanelContainer
var hover_label:Label
var pointer:=Vector2.ZERO

func build(gear:Gear,counts:Dictionary,eligible:Array,heading:String)->void:
	inventory=gear
	supplies=counts.duplicate()
	selection_ids=eligible.duplicate()
	selection_set.clear()
	for id in selection_ids:selection_set[id]=true
	item_art.configure(inventory.appearance)
	add_theme_stylebox_override("panel",MenuTheme.window(16.))
	mouse_filter=Control.MOUSE_FILTER_STOP
	var content:=VBoxContainer.new()
	row_content=content
	# The native default 1280x720 camp has only 492.2 px above the
	# player actions. Four fewer chrome pixels make five complete 68px
	# rows fit, without shrinking a row, moving the anchors or altering
	# the mirrored scrollbar gutters.
	content.add_theme_constant_override("separation",8)
	add_child(content)
	var label:=Label.new()
	row_heading=label
	label.text=heading
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	MenuTheme.heading(label,28)
	content.add_child(label)
	scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	content.add_child(scroll)
	grid=GridContainer.new()
	grid.columns=COLUMNS
	grid.add_theme_constant_override("h_separation",CELL_GAP)
	grid.add_theme_constant_override("v_separation",CELL_GAP)
	grid.mouse_filter=Control.MOUSE_FILTER_PASS
	# Reserve a matching gutter opposite the scrollbar; center the native
	# grid in the remaining width, not just the scrollbar-clipped viewport.
	var gutters:=MarginContainer.new()
	gutters.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	gutters.add_theme_constant_override("margin_left",ceili(scroll.get_v_scroll_bar().get_combined_minimum_size().x))
	scroll.add_child(gutters)
	grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	gutters.add_child(grid)
	var back:=Button.new()
	row_back=back
	back.text="Back"
	back.custom_minimum_size=Vector2(0,40)
	back.pressed.connect(close)
	content.add_child(back)
	# Compact each occupied physical slot into one row-major list. Spare
	# copies retain their reserve IDs, and supplies use the run's count even
	# if an older save has not yet synced that provision's backpack square.
	var entries:Array[Dictionary]=[]
	var seen:Dictionary={}
	for index in inventory.backpack.size():
		_add(entries,seen,inventory.backpack[index],"backpack",index)
	for id:String in inventory.body:
		_add(entries,seen,inventory.body[id],id,-1)
	for index in inventory.accessories.size():
		_add(entries,seen,inventory.accessories[index],"accessories",index)
	for id:String in Gear.PROVISIONS:
		if int(supplies.get(id,0))>0:_add(entries,seen,id,"",-1)
	var total:=maxi(COLUMNS*MIN_ROWS,ceili(float(entries.size())/COLUMNS)*COLUMNS)
	for index in total:
		var entry:Dictionary=entries[index] if index<entries.size() else {"id":"","area":"","index":-1}
		_add_cell(entry)
	# A canvas-local, name-only tooltip uses the same logical reticle as
	# Equipment. Top-level avoids the PanelContainer's automatic child fit.
	hover_tooltip=PanelContainer.new()
	hover_tooltip.top_level=true
	hover_tooltip.z_index=20
	hover_tooltip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=MenuTheme.button(Color("0b0c0b"),MenuTheme.EDGE)
	style.set_content_margin_all(9.)
	hover_tooltip.add_theme_stylebox_override("panel",style)
	add_child(hover_tooltip)
	hover_label=Label.new()
	hover_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hover_tooltip.add_child(hover_label)
	hover_tooltip.hide()
	pointer=get_global_mouse_position()
	# Fit complete native-pitch rows inside the available side pane, letting
	# only the scrollbar reveal further rows. Recompute on logical resizing.
	get_parent().resized.connect(_fit_grid_rows)
	_fit_grid_rows.call_deferred()

func _fit_grid_rows()->void:
	if not is_instance_valid(row_content) or not is_inside_tree():return
	var available:float=get_parent_area_size().y*(anchor_bottom-anchor_top)
	var chrome:float=get_theme_stylebox("panel").get_minimum_size().y+row_heading.get_combined_minimum_size().y+row_back.get_combined_minimum_size().y+2.*row_content.get_theme_constant("separation")+scroll.get_theme_stylebox("panel").get_minimum_size().y
	var rows:=maxi(1,floori((available-chrome+CELL_GAP)/(CELL_SIDE+CELL_GAP)))
	var needed:float=chrome+rows*(CELL_SIDE+CELL_GAP)-CELL_GAP
	# Anchors still bound the maximum panel area; the negative offset simply
	# removes the fractional row. There is no slot rescaling.
	offset_bottom=minf(0.,needed-available)

func _add(entries:Array[Dictionary],seen:Dictionary,id:String,area:String,index:int)->void:
	if id.is_empty() or seen.has(id):return
	if id in Gear.PROVISIONS and int(supplies.get(id,0))<=0:return
	if Gear.MATERIALS.has(id) and inventory.material_count(id)<=0:return
	seen[id]=true
	entries.append({"id":id,"area":area,"index":index})

func _add_cell(entry:Dictionary)->void:
	var id:String=entry.id
	var base:=Gear.catalog_id(id)
	var count:int=supplies.get(id,0)
	var words:=""
	if Gear.MATERIALS.has(id):
		count=inventory.material_count(id)
		words=inventory.item_tooltip(id)
	elif count>0:words="%s x%d"%[inventory.item_label(id),count]
	elif not id.is_empty() and Gear.ITEMS.has(base):words=inventory.item_tooltip(id)
	if id=="torch":count=inventory.torch_count()
	var cell:=EquipmentView.ItemCell.new()
	cell.destination=entry.area
	cell.slot_index=entry.index
	cell.custom_minimum_size=Vector2(CELL_SIDE,CELL_SIDE)
	cell.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	cell.mouse_filter=Control.MOUSE_FILTER_PASS
	cell.condition_fraction=inventory.condition_of(id) if Gear.CONDITION_KIND.has(base) else -1.
	cell.icon=item_art.icon_variant(base,inventory.item_color(id),inventory.copy_lit(id) if base=="lantern" else true)
	cell.show_item(id,words,count)
	cell.gui_input.connect(_pick.bind(cell))
	grid.add_child(cell)
	grid_cells.append(cell)
	_style_cell(cell)

func _style_cell(cell:EquipmentView.ItemCell)->void:
	var eligible:=selection_set.has(cell.item_id)
	cell.self_modulate=Color.WHITE if eligible else Color(.5,.5,.5,1.)
	cell.add_theme_stylebox_override("panel",eligible_style if eligible else inactive_style)

func set_eligible(eligible:Array)->void:
	if selection_ids==eligible:return
	var next:Dictionary={}
	for id in eligible:next[id]=true
	var prior:=selection_set
	selection_ids=eligible.duplicate()
	selection_set=next
	for cell:EquipmentView.ItemCell in grid_cells:
		if prior.has(cell.item_id)!=selection_set.has(cell.item_id):_style_cell(cell)

func _pick(event:InputEvent,cell:EquipmentView.ItemCell)->void:
	if not event is InputEventMouseButton or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
	# Consume both button phases. Even RMB/double-clicks are read-only;
	# only a fresh eligible left press can schedule a follower item.
	cell.accept_event()
	if event.button_index!=MOUSE_BUTTON_LEFT or not event.pressed or event.double_click:return
	if not selection_set.has(cell.item_id):return
	if not cell.destination.is_empty() and inventory.item_at(cell.destination,cell.slot_index)!=cell.item_id:return
	item_selected.emit(cell.item_id)

func _input(event:InputEvent)->void:
	if event is InputEventMouse:pointer=event.position

func _process(_delta:float)->void:
	if not is_instance_valid(hover_tooltip) or not is_visible_in_tree():return
	var cell:=EquipmentView.grid_cell_at(grid,scroll,pointer)
	if is_instance_valid(cell) and not cell.item_id.is_empty():
		var words:=str(inventory.item_label(cell.item_id))
		if hover_label.text!=words:
			hover_label.text=words
			hover_tooltip.reset_size()
		var limit:=get_viewport().get_visible_rect().size-hover_tooltip.get_combined_minimum_size()-Vector2(8,8)
		hover_tooltip.global_position=(pointer+Vector2(14,18)).clamp(Vector2(8,8),limit.max(Vector2(8,8)))
		hover_tooltip.show()
		return
	hover_tooltip.hide()

func close()->void:
	closed.emit()
