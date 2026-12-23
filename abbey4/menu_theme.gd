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
static var _button_textures:Dictionary={}

static func _pointed_mask(p:Vector2i,native_size:Vector2i,taper:int)->bool:
	if not Rect2i(Vector2i.ZERO,native_size).has_point(p):return false
	var inset:=maxi(0,taper-mini(p.y,native_size.y-1-p.y))
	return p.x>=inset and p.x<native_size.x-inset

static func _pointed_frame(fill:Color,border:Color,compact:bool)->StyleBoxTexture:
	var native_size:=COMPACT_NATIVE if compact else BUTTON_NATIVE
	var taper:=4 if compact else 6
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
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:out.set_texture_margin(side,10. if compact else 14.)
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

static func make(base_size:int=18)->Theme:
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
	var popup:=window(14.)
	popup.content_margin_left=14.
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

static func heading(control:Control, size_px:int=30)->void:
	control.add_theme_font_override("font",HEADER)
	control.add_theme_font_size_override("font_size",maxi(28,size_px))

static func attach(menu_root:Control)->void:
	# Native nearest sampling, no additional hover overlay or input node.
	menu_root.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
