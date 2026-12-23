extends RefCounted
# Shared UI only. World HUD and action hints keep their own resources.
const FONT=preload("res://art/menu_ui/menu_font.res")
const FRAME=preload("res://art/menu_ui/menu_window.png")
const GAUNTLET=preload("res://art/menu_ui/menu_gauntlet.png")
const INK:=Color("e1d8bf")
const GOLD:=Color("c0a472")
const MUTED:=Color("99917e")
const PANEL:=Color("252626")
const EDGE:=Color("786646")
const WELL:=Color("1a1b1b")
const BUTTON:=Color("292a29")
const SELECTED:=Color("423a2b")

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

static func make(base_size:int=18)->Theme:
	var result:=Theme.new()
	result.default_font=FONT
	result.default_font_size=base_size
	result.set_color("font_color","Label",INK)
	result.set_color("font_shadow_color","Label",Color(0,0,0,.65))
	for control_type in ["Button","OptionButton","CheckButton","CheckBox","ColorPickerButton"]:
		var normal:=button()
		for state in ["normal","hover"]: result.set_stylebox(state,control_type,normal)
		result.set_stylebox("pressed",control_type,button(SELECTED,GOLD))
		result.set_stylebox("hover_pressed",control_type,button(SELECTED,GOLD))
		result.set_stylebox("disabled",control_type,button(Color("222322"),Color("494335")))
		result.set_stylebox("focus",control_type,_focus())
		for key in ["font_color","font_hover_color","font_focus_color","font_hover_pressed_color"]:
			result.set_color(key,control_type,INK)
		result.set_color("font_pressed_color",control_type,GOLD)
		result.set_color("font_disabled_color",control_type,MUTED)
	result.set_stylebox("panel","PanelContainer",window())
	result.set_stylebox("panel","Panel",window())
	var field:=button(WELL,EDGE)
	result.set_stylebox("normal","LineEdit",field)
	result.set_stylebox("read_only","LineEdit",field)
	result.set_stylebox("focus","LineEdit",_focus())
	result.set_color("font_color","LineEdit",INK)
	result.set_color("font_uneditable_color","LineEdit",MUTED)
	result.set_color("caret_color","LineEdit",GOLD)
	result.set_color("selection_color","LineEdit",Color("514537"))
	result.set_stylebox("normal","TextEdit",field)
	result.set_stylebox("read_only","TextEdit",field)
	result.set_stylebox("focus","TextEdit",_focus())
	result.set_color("font_color","TextEdit",INK)
	result.set_color("font_color","RichTextLabel",INK)
	result.set_color("default_color","RichTextLabel",INK)
	for t in ["TabBar","TabContainer"]:
		var unselected:=button(Color("202121"),EDGE)
		unselected.content_margin_left=6.
		unselected.content_margin_right=6.
		for state in ["tab_unselected","tab_hovered","tab_disabled"]: result.set_stylebox(state,t,unselected)
		var selected:=unselected.duplicate() as StyleBoxFlat
		selected.bg_color=SELECTED
		selected.border_color=GOLD
		result.set_stylebox("tab_selected",t,selected)
		for state in ["font_unselected_color","font_hovered_color","font_selected_color"]: result.set_color(state,t,INK)
		result.set_color("font_disabled_color",t,MUTED)
		result.set_stylebox("panel",t,window(5.))
	var list_panel:=button(WELL,EDGE)
	list_panel.set_content_margin_all(4.)
	result.set_stylebox("panel","ItemList",list_panel)
	result.set_stylebox("selected","ItemList",button(SELECTED,GOLD))
	result.set_stylebox("selected_focus","ItemList",button(SELECTED,GOLD))
	result.set_stylebox("hovered","ItemList",StyleBoxEmpty.new())
	result.set_stylebox("hovered_selected","ItemList",button(SELECTED,GOLD))
	result.set_color("font_color","ItemList",INK)
	result.set_color("font_hovered_color","ItemList",INK)
	result.set_color("font_selected_color","ItemList",INK)
	result.set_color("font_hovered_selected_color","ItemList",INK)
	result.set_stylebox("focus","ItemList",_focus())
	var popup:=window(14.)
	popup.content_margin_left=14.
	result.set_stylebox("panel","PopupMenu",popup)
	var popup_hover:=StyleBoxTexture.new()
	var popup_hand:=Image.create_empty(42,24,false,Image.FORMAT_RGBA8)
	popup_hand.blit_rect(GAUNTLET.get_image(),Rect2i(0,0,40,24),Vector2i.ZERO)
	popup_hover.texture=ImageTexture.create_from_image(popup_hand)
	popup_hover.texture_margin_left=40.
	popup_hover.texture_margin_top=12.
	popup_hover.texture_margin_bottom=12.
	popup_hover.expand_margin_left=0.
	popup_hover.draw_center=false
	popup_hover.set_content_margin_all(0.)
	result.set_stylebox("hover","PopupMenu",popup_hover)
	# Radio/check glyphs reserve the hand gutter inside Godot's clipped row.
	# Selection stays distinct while the pointer renders in the first 40 pixels.
	for pair in [["radio_checked",true],["radio_unchecked",false],["checked",true],["unchecked",false]]:
		var icon:=Image.create_empty(56,16,false,Image.FORMAT_RGBA8)
		icon.fill_rect(Rect2i(42,2,12,12),EDGE)
		icon.fill_rect(Rect2i(44,4,8,8),WELL)
		if pair[1]: icon.fill_rect(Rect2i(46,6,4,4),GOLD)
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

static func attach(menu_root:Control)->Node2D:
	# A Node2D child never participates in container layout or mouse input.
	# Each active root receives a passive marker; the deepest marked root
	# wins when a menu embeds another menu.
	if menu_root.has_meta("menu_hover_marker"):
		var old=menu_root.get_meta("menu_hover_marker")
		if is_instance_valid(old): return old
	menu_root.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var marker:=HoverMarker.new()
	marker.menu_root=menu_root
	marker.top_level=true
	marker.z_index=1024
	marker.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	menu_root.set_meta("menu_hover_marker",marker)
	menu_root.add_child(marker)
	return marker

class HoverMarker extends Node2D:
	var menu_root:Control
	var target:Control
	var target_rect:=Rect2()
	var marker_at:=Vector2.ZERO
	var flip:=false
	var scan_timer:=0.
	var popups:Array[PopupMenu]=[]
	func _ready()->void:
		process_mode=Node.PROCESS_MODE_ALWAYS
	func _scan_popup(control:Control)->void:
		if control is OptionButton:
			var popup:PopupMenu=control.get_popup()
			if is_instance_valid(popup) and not popups.has(popup): popups.append(popup)
	func _belongs(node:Node)->bool:
		var current:=node
		while is_instance_valid(current):
			if current==menu_root: return true
			if current.has_meta("menu_hover_marker"): return false
			current=current.get_parent()
		return false
	func _process(dt:float)->void:
		var previous:=target
		target=null
		if not is_instance_valid(menu_root) or not menu_root.is_visible_in_tree():
			if is_instance_valid(previous): queue_redraw()
			return
		scan_timer-=dt
		if scan_timer<=0.:
			scan_timer=.35
			for node in menu_root.find_children("*","OptionButton",true,false): _scan_popup(node)
		for popup in popups:
			if is_instance_valid(popup) and popup.visible:
				if is_instance_valid(previous): queue_redraw()
				return
		var hovered:=get_viewport().gui_get_hovered_control()
		if is_instance_valid(hovered) and _belongs(hovered):
			var node:Node=hovered
			while is_instance_valid(node) and node!=menu_root:
				if node is Control:
					var item:Control=node
					var rect:=Rect2(Vector2.ZERO,item.size)
					var enabled:=false
					if item is BaseButton: enabled=not item.disabled
					elif item is LineEdit: enabled=item.editable
					elif item is TextEdit: enabled=item.editable
					elif item is Slider: enabled=item.editable
					elif item is ItemList:
						var idx:int=item.get_item_at_position(item.get_local_mouse_position(),true)
						enabled=idx>=0 and not item.is_item_disabled(idx) and item.is_item_selectable(idx)
						if enabled: rect=item.get_item_rect(idx)
					elif item is TabBar:
						var idx:int=item.get_tab_idx_at_point(item.get_local_mouse_position())
						enabled=idx>=0 and not item.is_tab_disabled(idx) and not item.is_tab_hidden(idx)
						if enabled: rect=item.get_tab_rect(idx)
					elif item.has_meta("menu_clickable"):
						enabled=bool(item.get_meta("menu_clickable"))
					if enabled and item.is_visible_in_tree():
						target=item
						target_rect=rect
						break
				node=node.get_parent()
		if is_instance_valid(target):
			var xform:=target.get_global_transform_with_canvas()
			var top:=xform*target_rect.position
			var bottom:=xform*target_rect.end
			flip=top.x<GAUNTLET.get_width()+2.
			var at:=Vector2(bottom.x+GAUNTLET.get_width()+2. if flip else top.x-GAUNTLET.get_width()-2.,(top.y+bottom.y)*.5-GAUNTLET.get_height()*.5)
			marker_at=(get_global_transform_with_canvas().affine_inverse()*at).snapped(Vector2(2,2))
			queue_redraw()
		elif is_instance_valid(previous): queue_redraw()
	func _draw()->void:
		if not is_instance_valid(target): return
		if flip:
			draw_set_transform(marker_at,0.,Vector2(-1,1))
			draw_texture(GAUNTLET,Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
		else: draw_texture(GAUNTLET,marker_at)
