extends RefCounted
# Readable native body text by default; Alagard only on deliberate large display headings.
const FONT=preload("res://art/menu_ui/menu_font.res")
const HEADER=preload("res://art/menu_ui/alagard_ui.res")
const FRAME=preload("res://art/menu_ui/menu_window.png")
const INK:=Color("e1d8bf")
const GOLD:=Color("c0a472")
const MUTED:=Color("99917e")
const PANEL:=Color("252626")
const EDGE:=Color("786646")
const WELL:=Color("1a1b1b")
const BUTTON:=Color("292a29")
const SELECTED:=Color("423a2b")
const HOVER:=Color("3a342a")
const SLOT_QUANTITY_COLOR:=Color.WHITE
const SLOT_QUANTITY_OUTLINE:=Color.BLACK
const SLOT_QUANTITY_SIZE:=14

# Shared right-aligned native baseline for every inventory and loot slot.
# Leave the last five screen pixels free for the durability strip.
static func slot_quantity_origin(cell:Rect2,font:Font,words:String)->Vector2:
	var width:=font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,SLOT_QUANTITY_SIZE).x
	return Vector2(floorf((cell.end.x-4.-width)/2.)*2.,floorf((cell.end.y-8.)/2.)*2.)

# The quantity is still white and bottom-right. One native texel of black
# around its full glyph perimeter keeps it legible over pale inventory art.
static func draw_slot_quantity(target:CanvasItem,font:Font,position:Vector2,words:String)->void:
	var at:=position.snapped(Vector2(2,2))
	for y in range(-1,2):
		for x in range(-1,2):
			if x==0 and y==0:continue
			target.draw_string(font,at+Vector2(x*2,y*2),words,HORIZONTAL_ALIGNMENT_LEFT,-1,SLOT_QUANTITY_SIZE,SLOT_QUANTITY_OUTLINE)
	target.draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,SLOT_QUANTITY_SIZE,SLOT_QUANTITY_COLOR)

# All equipment, spawner and camp item grids contain equal-sized native
# slots. Use their actual canvas transforms, then the original hit rectangle
# to reject gaps and clipped/partly visible rows even on scaled menus.
static func regular_grid_child_at(grid:GridContainer,scroll:ScrollContainer,point:Vector2)->Control:
	if not scroll.is_visible_in_tree() or not Rect2(Vector2.ZERO,scroll.size).has_point(scroll.get_global_transform_with_canvas().affine_inverse()*point) or grid.get_child_count()==0:return null
	var first:=grid.get_child(0) as Control
	var at:=grid.get_global_transform_with_canvas().affine_inverse()*point-first.position
	var stride:=first.size+Vector2(grid.get_theme_constant("h_separation"),grid.get_theme_constant("v_separation"))
	if at.x<0. or at.y<0. or stride.x<=0. or stride.y<=0.:return null
	var column:=floori(at.x/stride.x)
	var row:=floori(at.y/stride.y)
	if column>=grid.columns:return null
	var index:=row*grid.columns+column
	if index>=grid.get_child_count():return null
	var cell:=grid.get_child(index) as Control
	if cell.is_visible_in_tree() and Rect2(Vector2.ZERO,cell.size).has_point(cell.get_global_transform_with_canvas().affine_inverse()*point):return cell
	return null

# Conservative visible-row scan for drawing clipped selection holes and
# nearby-drop searches. Include the rows touching either clip edge; callers
# still perform the exact rectangle intersection and eligibility checks.
static func visible_grid_rows(grid:GridContainer,scroll:ScrollContainer)->Array[Control]:
	var result:Array[Control]=[]
	var count:=grid.get_child_count()
	if count==0 or not scroll.is_visible_in_tree():return result
	var first:=grid.get_child(0) as Control
	var stride:=first.size.y+grid.get_theme_constant("v_separation")
	if stride<=0.:return result
	var clip:=grid.get_global_transform_with_canvas().affine_inverse()*(scroll.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,scroll.size))
	var begin:=maxi(0,floori((clip.position.y-first.position.y)/stride))*grid.columns
	var end:=mini(count,maxi(0,floori((clip.end.y-first.position.y)/stride)+1)*grid.columns)
	for index in range(begin,end):result.append(grid.get_child(index) as Control)
	return result

static func window(padding:=4.)->StyleBoxTexture:
	var box:=StyleBoxTexture.new()
	box.texture=FRAME
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		box.set_texture_margin(side,20.)
	box.set_content_margin_all(padding)
	box.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return box

static func button(fill:=BUTTON,border:=EDGE)->StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=fill
	box.border_color=border
	box.set_border_width_all(2)
	box.set_corner_radius_all(0)
	box.content_margin_left=8.
	box.content_margin_right=8.
	box.content_margin_top=3.
	box.content_margin_bottom=3.
	return box

# Selected C: fixed pointed heraldic ends at the native two-logical-pixel pitch.
# A flat interior, with no freestanding ornament pixels. Only the rim is bevelled.
const BUTTON_NATIVE:=Vector2i(16,17)
const COMPACT_NATIVE:=Vector2i(16,13)
const TAPER_NATIVE:=4
const TAPER_SLICE:=10.
const DROPDOWN_PAD:=14.
const DROPDOWN_ARROW_MARGIN:=12
const DROPDOWN_HEADER:=14. # ordinary interior padding, no empty extra header
const CLOSE_SIZE:=Vector2(32,28)
const CLOSE_INSET:=14.
const CLOSE_GUTTER:=52.
const CLOSE_SCROLL_GAP:=6.
static var _button_textures:Dictionary={}

static func _pointed_mask(p:Vector2i,native_size:Vector2i,taper:int)->bool:
	if not Rect2i(Vector2i.ZERO,native_size).has_point(p):return false
	var inset:=maxi(0,taper-mini(p.y,native_size.y-1-p.y))
	return p.x>=inset and p.x<native_size.x-inset

static func _pointed_frame(fill:Color,border:Color,compact:bool)->StyleBoxTexture:
	var native_size:=COMPACT_NATIVE if compact else BUTTON_NATIVE
	var taper:=TAPER_NATIVE
	var key:=Vector3i(fill.to_rgba32(),border.to_rgba32(),int(compact))
	if not _button_textures.has(key):
		var native:=Image.create_empty(native_size.x,native_size.y,false,Image.FORMAT_RGBA8)
		for y in native_size.y:
			for x in native_size.x:
				var p:=Vector2i(x,y)
				if not _pointed_mask(p,native_size,taper):continue
				var upper:=not _pointed_mask(p+Vector2i.UP,native_size,taper)
				var lower:=not _pointed_mask(p+Vector2i.DOWN,native_size,taper)
				var left:=not _pointed_mask(p+Vector2i.LEFT,native_size,taper)
				var right:=not _pointed_mask(p+Vector2i.RIGHT,native_size,taper)
				var pigment:=fill
				if upper or left:pigment=border.lightened(.11)
				elif lower or right:pigment=border.darkened(.13)
				native.set_pixelv(p,pigment)
		native.resize(native_size.x*2,native_size.y*2,Image.INTERPOLATE_NEAREST)
		_button_textures[key]=ImageTexture.create_from_image(native)
	var out:=StyleBoxTexture.new()
	out.texture=_button_textures[key]
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:out.set_texture_margin(side,TAPER_SLICE)
	out.content_margin_left=8. if compact else 10.
	out.content_margin_right=8. if compact else 10.
	out.content_margin_top=3.
	out.content_margin_bottom=3.
	out.axis_stretch_horizontal=StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	out.axis_stretch_vertical=StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return out

static func pointed_button(fill:=BUTTON,border:=EDGE)->StyleBoxTexture:
	return _pointed_frame(fill,border,false)

# Separate authored grid for narrow tabs, list choices, and colour chips:
# smaller native shoulders rather than compressing the taller source.
static func pointed_compact(fill:=BUTTON,border:=EDGE)->StyleBoxTexture:
	return _pointed_frame(fill,border,true)

static func dropdown_button(fill:=BUTTON,border:=EDGE)->StyleBoxTexture:
	var frame:=pointed_button(fill,border)
	frame.content_margin_left=DROPDOWN_PAD
	frame.content_margin_right=DROPDOWN_PAD
	return frame

static var _arrow:ImageTexture
static func _dropdown_arrow()->ImageTexture:
	if _arrow!=null:return _arrow
	var native:=Image.create_empty(7,5,false,Image.FORMAT_RGBA8)
	# A five-row stepped arrow, two logical screen pixels per native cell.
	for y in 4:
		for x in range(y,7-y):native.set_pixel(x,y,GOLD if y>0 else INK)
	native.resize(14,10,Image.INTERPOLATE_NEAREST)
	_arrow=ImageTexture.create_from_image(native)
	return _arrow
static func pointed_focus()->StyleBoxTexture:
	return pointed_button(Color.TRANSPARENT,Color("9d865a"))

static func _focus()->StyleBoxFlat:
	var focus:=button(Color.TRANSPARENT,Color("9d865a"))
	focus.draw_center=false
	focus.set_border_width_all(2)
	return focus

static func _icon(fill:Color,outline:Color)->Texture2D:
	var im:=Image.create_empty(10,14,false,Image.FORMAT_RGBA8)
	im.fill(outline)
	im.fill_rect(Rect2i(2,2,6,10),fill)
	return ImageTexture.create_from_image(im)

static func _check_icon(selected:bool,disabled:=false)->ImageTexture:
	var native:=Image.create_empty(10,10,false,Image.FORMAT_RGBA8)
	var rim:=MUTED if disabled else GOLD
	native.fill_rect(Rect2i(1,1,8,8),rim)
	native.fill_rect(Rect2i(2,2,6,6),WELL)
	if selected:
		for cell:Vector2i in [Vector2i(3,5),Vector2i(4,6),Vector2i(5,5),Vector2i(6,4),Vector2i(7,3)]:
			native.set_pixelv(cell,rim)
	native.resize(20,20,Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(native)
static func make(base_size:int=18)->Theme:
	_watch_dropdowns()
	var result:=Theme.new()
	result.default_font=FONT
	result.default_font_size=base_size
	result.set_color("font_color","Label",INK)
	result.set_color("font_shadow_color","Label",Color(0,0,0,.65))
	for control_type in ["Button","OptionButton","CheckButton","CheckBox","ColorPickerButton"]:
		var normal:=pointed_button()
		result.set_stylebox("normal",control_type,normal)
		result.set_stylebox("hover",control_type,pointed_button(HOVER,GOLD))
		result.set_stylebox("pressed",control_type,pointed_button(SELECTED,GOLD))
		result.set_stylebox("hover_pressed",control_type,pointed_button(Color("51442e"),GOLD))
		result.set_stylebox("disabled",control_type,pointed_button(Color("222322"),Color("494335")))
		result.set_stylebox("focus",control_type,pointed_focus())
		for key in ["font_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
			result.set_color(key,control_type,INK)
		result.set_color("font_pressed_color",control_type,GOLD)
		result.set_color("font_disabled_color",control_type,MUTED)
	# Options have their own larger text/arrow gutter; ordinary buttons and
	# small compact swatches retain their original minimum content margins.
	result.set_stylebox("normal","OptionButton",dropdown_button())
	result.set_stylebox("hover","OptionButton",dropdown_button(HOVER,GOLD))
	result.set_stylebox("pressed","OptionButton",dropdown_button(SELECTED,GOLD))
	result.set_stylebox("hover_pressed","OptionButton",dropdown_button(Color("51442e"),GOLD))
	result.set_stylebox("disabled","OptionButton",dropdown_button(Color("222322"),Color("494335")))
	result.set_stylebox("focus","OptionButton",dropdown_button(Color.TRANSPARENT,Color("9d865a")))
	result.set_constant("arrow_margin","OptionButton",DROPDOWN_ARROW_MARGIN)
	result.set_constant("h_separation","OptionButton",8)
	result.set_icon("arrow","OptionButton",_dropdown_arrow())
	# Explicit native gold outlined toggles remain readable in compact
	# multiselect rows, including the otherwise faint unchecked state.
	for key in ["checked","unchecked","radio_checked","radio_unchecked","checked_disabled","unchecked_disabled","radio_checked_disabled","radio_unchecked_disabled"]:
		var selected:bool=not String(key).contains("unchecked")
		result.set_icon(key,"CheckBox",_check_icon(selected,String(key).ends_with("disabled")))
	result.set_constant("h_separation","CheckBox",8)
	result.set_stylebox("panel","PanelContainer",window())
	result.set_stylebox("panel","Panel",window())
	var field:=pointed_compact(WELL,EDGE)
	result.set_stylebox("normal","LineEdit",field)
	result.set_stylebox("read_only","LineEdit",field)
	result.set_stylebox("focus","LineEdit",pointed_compact(Color.TRANSPARENT,Color("9d865a")))
	result.set_color("font_color","LineEdit",INK)
	result.set_color("font_uneditable_color","LineEdit",MUTED)
	result.set_color("caret_color","LineEdit",GOLD)
	result.set_color("selection_color","LineEdit",Color("514537"))
	result.set_stylebox("normal","TextEdit",field)
	result.set_stylebox("read_only","TextEdit",field)
	result.set_stylebox("focus","TextEdit",pointed_compact(Color.TRANSPARENT,Color("9d865a")))
	result.set_color("font_color","TextEdit",INK)
	result.set_color("font_color","RichTextLabel",INK)
	result.set_color("default_color","RichTextLabel",INK)
	for t in ["TabBar","TabContainer"]:
		for state in ["tab_unselected","tab_disabled","tab_hovered","tab_selected"]:
			var bg:=Color("202121") if state=="tab_unselected" else (Color("222322") if state=="tab_disabled" else (HOVER if state=="tab_hovered" else SELECTED))
			var rim:=EDGE if state=="tab_unselected" else (Color("494335") if state=="tab_disabled" else GOLD)
			var tab:=pointed_compact(bg,rim)
			tab.content_margin_left=8.
			tab.content_margin_right=8.
			result.set_stylebox(state,t,tab)
		result.set_stylebox("tab_focus",t,pointed_compact(Color.TRANSPARENT,Color("9d865a")))
		for state in ["font_unselected_color","font_hovered_color","font_selected_color"]: result.set_color(state,t,INK)
		result.set_color("font_disabled_color",t,MUTED)
		result.set_stylebox("panel",t,window(5.))
	var list_panel:=button(WELL,EDGE)
	list_panel.set_content_margin_all(4.)
	result.set_stylebox("panel","ItemList",list_panel)
	result.set_stylebox("selected","ItemList",pointed_compact(SELECTED,GOLD))
	result.set_stylebox("selected_focus","ItemList",pointed_compact(SELECTED,GOLD))
	result.set_stylebox("hovered","ItemList",pointed_compact(HOVER,GOLD))
	result.set_stylebox("hovered_selected","ItemList",pointed_compact(SELECTED,GOLD))
	result.set_color("font_color","ItemList",INK)
	result.set_color("font_hovered_color","ItemList",INK)
	result.set_color("font_selected_color","ItemList",INK)
	result.set_color("font_hovered_selected_color","ItemList",INK)
	result.set_stylebox("focus","ItemList",_focus())
	var popup:=window(DROPDOWN_PAD)
	popup.content_margin_left=DROPDOWN_PAD
	result.set_stylebox("panel","PopupMenu",popup)
	var popup_hover:=pointed_compact(HOVER,GOLD)
	popup_hover.set_content_margin_all(0.)
	result.set_stylebox("hover","PopupMenu",popup_hover)
	# Compact selected markers; no pointer art or reserved gauntlet gutter.
	for pair in [["radio_checked",true],["radio_unchecked",false],["checked",true],["unchecked",false]]:
		var icon:=Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
		icon.fill_rect(Rect2i(2,2,12,12),EDGE)
		icon.fill_rect(Rect2i(4,4,8,8),WELL)
		if pair[1]: icon.fill_rect(Rect2i(6,6,4,4),GOLD)
		result.set_icon(pair[0],"PopupMenu",ImageTexture.create_from_image(icon))
	result.set_stylebox("separator","PopupMenu",button(Color("474235"),Color("474235")))
	result.set_color("font_color","PopupMenu",INK)
	result.set_color("font_hover_color","PopupMenu",INK)
	result.set_color("font_disabled_color","PopupMenu",MUTED)
	result.set_constant("v_separation","PopupMenu",6)
	result.set_stylebox("panel","TooltipPanel",window(8.))
	result.set_color("font_color","TooltipLabel",INK)
	for t in ["HSlider","VSlider"]:
		var track:=button(WELL,EDGE)
		track.set_content_margin_all(2.)
		result.set_stylebox("slider",t,track)
		var range_fill:=button(Color("80704c"),EDGE)
		range_fill.set_content_margin_all(2.)
		result.set_stylebox("grabber_area",t,range_fill)
		result.set_stylebox("grabber_area_highlight",t,range_fill)
		var grab:=_icon(GOLD,Color("544a37"))
		for state in ["grabber","grabber_highlight","grabber_disabled"]: result.set_icon(state,t,grab)
	for t in ["HScrollBar","VScrollBar"]:
		var scroll:=button(WELL,Color("4a4437"))
		scroll.set_content_margin_all(3.)
		result.set_stylebox("scroll",t,scroll)
		result.set_stylebox("scroll_focus",t,scroll)
		var grab:=button(Color("5a5140"),EDGE)
		grab.set_content_margin_all(4.)
		for state in ["grabber","grabber_highlight","grabber_pressed"]: result.set_stylebox(state,t,grab)
	return result

# Native dropdown gutter closes the real PopupMenu without adding an item,
# changing logical item indices, or interfering with its ordinary navigation.
class PopupClose extends Button:
	var owner_popup:PopupMenu
	var armed:=false
	var hovered:=false
	var scrollbar:VScrollBar
	var edge_scroll:VScrollBar
	var base_gutter:=CLOSE_GUTTER

	func update_hover(on:bool)->void:
		if hovered==on:return
		hovered=on
		add_theme_color_override("font_color",GOLD if on else INK)
	func reset()->void:
		armed=false
		update_hover(false)
		if is_instance_valid(edge_scroll) and not owner_popup.visible:edge_scroll.hide()
	func place()->void:
		if not is_instance_valid(owner_popup):return
		var right:=float(owner_popup.size.x)-CLOSE_INSET
		# Native PopupMenu activates a row on release before ordinary
		# Control input. Keep the X outside that native clickable list.
		# The outer bar shares the engine scrollbar's Range, so it remains
		# genuinely scrollable without relocating an internal engine node.
		if is_instance_valid(edge_scroll) and is_instance_valid(scrollbar):
			var scrolling:=scrollbar.visible
			var width:=maxf(edge_scroll.get_combined_minimum_size().x,scrollbar.size.x)
			var panel:=owner_popup.get_theme_stylebox("panel")
			var gutter:=base_gutter+(width+CLOSE_SCROLL_GAP if scrolling else 0.)
			if not is_equal_approx(panel.content_margin_right,gutter):
				panel.content_margin_right=gutter
			edge_scroll.visible=scrolling and owner_popup.visible
			if scrolling:
				edge_scroll.position=Vector2(right-width,CLOSE_INSET)
				edge_scroll.size=Vector2(width,maxf(0.,float(owner_popup.size.y)-2.*CLOSE_INSET))
				right=edge_scroll.position.x-CLOSE_SCROLL_GAP
		position=Vector2(maxf(CLOSE_INSET,right-size.x),CLOSE_INSET)
	func _input(event:InputEvent)->void:
		if not is_instance_valid(owner_popup) or not owner_popup.visible:return
		if event is InputEventMouseMotion:
			update_hover(get_global_rect().has_point(event.position))
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			var inside:=get_global_rect().has_point(event.position)
			if event.pressed and inside:
				armed=true
				owner_popup.set_input_as_handled()
			elif not event.pressed and armed:
				armed=false
				owner_popup.set_input_as_handled()
				if inside:owner_popup.hide()

static var _dropdown_tree:WeakRef

static func _watch_dropdowns()->void:
	var tree:=Engine.get_main_loop() as SceneTree
	if tree==null:return
	if _dropdown_tree!=null and _dropdown_tree.get_ref()==tree:return
	_dropdown_tree=weakref(tree)
	tree.node_added.connect(_on_dropdown_node)

static func _on_dropdown_node(node:Node)->void:
	if node is OptionButton: decorate_option.call_deferred(node)

static func _configure_close(close:Button)->void:
	close.text="X"
	# Fixed glyph opacity; hover may change hue but never opacity.
	close.self_modulate=Color(1.,1.,1.,.5)
	close.focus_mode=Control.FOCUS_NONE
	close.custom_minimum_size=CLOSE_SIZE
	close.size=CLOSE_SIZE
	close.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	close.add_theme_font_override("font",FONT)
	close.add_theme_font_size_override("font_size",18)
	close.add_theme_color_override("font_color",INK)
	close.add_theme_color_override("font_hover_color",GOLD)
	close.add_theme_color_override("font_pressed_color",GOLD)
	close.add_theme_color_override("font_focus_color",INK)
	# X is only a glyph, with a comfortably large invisible click target.
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		var empty:=StyleBoxEmpty.new()
		empty.set_content_margin_all(0.)
		close.add_theme_stylebox_override(state,empty)

# Normal Control button for custom multiselect Panel popups; callers attach
# it to their corner and connect .pressed to the appropriate close action.
static func dropdown_close_button()->Button:
	var close:=Button.new()
	_configure_close(close)
	return close

# PopupMenu uses a real internal ScrollContainer. Traverse internal
# children (not implementation-specific node names) to discover its bar.
static func _popup_scrollbar(node:Node)->VScrollBar:
	if node is ScrollContainer:return node.get_v_scroll_bar()
	for child:Node in node.get_children(true):
		var bar:=_popup_scrollbar(child)
		if is_instance_valid(bar):return bar
	return null

static func decorate_option(option:OptionButton)->void:
	if not is_instance_valid(option) or not option.is_inside_tree() or option.has_meta("native_dropdown_close"):return
	# Keep the visual arrow and text fully inside both tapered shoulders,
	# even where a particular menu supplied its own palette-specific frame.
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var source:=option.get_theme_stylebox(state)
		if source==null:continue
		var frame:=source.duplicate() as StyleBox
		frame.content_margin_left=maxf(DROPDOWN_PAD,frame.content_margin_left)
		frame.content_margin_right=maxf(DROPDOWN_PAD,frame.content_margin_right)
		option.add_theme_stylebox_override(state,frame)
	option.add_theme_constant_override("arrow_margin",DROPDOWN_ARROW_MARGIN)
	option.add_theme_constant_override("h_separation",8)
	option.add_theme_icon_override("arrow",_dropdown_arrow())
	option.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var popup:=option.get_popup()
	var panel:=popup.get_theme_stylebox("panel").duplicate() as StyleBox
	panel.content_margin_top=maxf(DROPDOWN_HEADER, panel.content_margin_top)
	panel.content_margin_left=maxf(DROPDOWN_PAD,panel.content_margin_left)
	panel.content_margin_right=maxf(CLOSE_GUTTER,panel.content_margin_right)
	popup.add_theme_stylebox_override("panel",panel)
	var close:=PopupClose.new()
	close.owner_popup=popup
	close.base_gutter=panel.content_margin_right
	close.scrollbar=_popup_scrollbar(popup)
	if is_instance_valid(close.scrollbar):
		var edge:=VScrollBar.new()
		edge.name="NativeDropdownEdgeScrollbar"
		edge.focus_mode=Control.FOCUS_NONE
		edge.hide()
		popup.add_child(edge)
		close.edge_scroll=edge
		close.scrollbar.share(edge)
		close.scrollbar.self_modulate=Color(1.,1.,1.,0.)
		close.scrollbar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		close.scrollbar.visibility_changed.connect(func():close.place.call_deferred())
		close.scrollbar.resized.connect(func():close.place.call_deferred())
	_configure_close(close)
	close.mouse_filter=Control.MOUSE_FILTER_IGNORE
	popup.add_child(close)
	# GamePointer's separate popup viewport preprocessor must see adjusted
	# relative mouse events first. Keep its foreground/input plane last.
	popup.move_child(close,0)
	popup.size_changed.connect(close.place)
	popup.about_to_popup.connect(func():close.place.call_deferred())
	popup.visibility_changed.connect(close.reset)
	close.place.call_deferred()
	option.set_meta("native_dropdown_close",close)

# Authored glyph bitmaps start/end on a two-logical-pixel grid. A manual
# one-native-cell shadow uses the same glyph atlas, not an engine-generated
# scalable outline which would reintroduce a mismatched font raster.
static func draw_native_text(target:CanvasItem,font:Font,position:Vector2,words:String,size_px:int,color:Color,shadow:=Color.TRANSPARENT)->void:
	var at:=position.snapped(Vector2(2,2))
	var native_size:=clampi(size_px,12,48)
	if shadow.a>0.:
		for offset:Vector2 in [Vector2(-2,0),Vector2(2,0),Vector2(0,-2),Vector2(0,2)]:
			target.draw_string(font,at+offset,words,HORIZONTAL_ALIGNMENT_LEFT,-1,native_size,shadow)
	target.draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,native_size,color)

static func heading(control:Control, size_px:int=30)->void:
	control.add_theme_font_override("font",HEADER)
	control.add_theme_font_size_override("font_size",maxi(28,size_px))

static func attach(menu_root:Control)->void:
	# Native nearest sampling, no additional hover overlay or input node.
	menu_root.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	_watch_dropdowns()
