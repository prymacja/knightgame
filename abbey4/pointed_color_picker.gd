extends ColorPickerButton
## Preserve Godot's real color picker, popup, keyboard and color_changed
## signal, replacing only the inset rectangular swatch with a native mask.
const Menu=preload("res://menu_theme.gd")
var _pigment:=Menu.pointed_button(Color.WHITE,Color.TRANSPARENT)
var _normal_rim:=Menu.pointed_button(Color.TRANSPARENT,Menu.EDGE)
var _active_rim:=Menu.pointed_button(Color.TRANSPARENT,Menu.GOLD)
var _focus_rim:=Menu.pointed_button(Color.TRANSPARENT,Color("9d865a"))
var _disabled_rim:=Menu.pointed_button(Color.TRANSPARENT,Color("494335"))

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	# Keep the engine's underlying rectangular swatch entirely within the
	# native contour. The custom draw covers the whole continuous interior.
	custom_minimum_size.y=maxf(custom_minimum_size.y,34.)
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var frame:=Menu.pointed_button(Menu.BUTTON,Menu.EDGE)
		frame.content_margin_left=14.
		frame.content_margin_right=14.
		frame.content_margin_top=3.
		frame.content_margin_bottom=3.
		add_theme_stylebox_override(state,frame)
	color_changed.connect(func(_value:Color):queue_redraw())

func _draw()->void:
	# Two immutable cached alpha masks, tinted at draw time, avoid generating
	# a texture per sampled color while dragging the picker.
	_pigment.modulate_color=color
	draw_style_box(_pigment,Rect2(Vector2.ZERO,size))
	var rim:=_normal_rim
	if disabled:rim=_disabled_rim
	elif get_draw_mode() in [BaseButton.DRAW_HOVER,BaseButton.DRAW_PRESSED,BaseButton.DRAW_HOVER_PRESSED]:rim=_active_rim
	elif has_focus():rim=_focus_rim
	draw_style_box(rim,Rect2(Vector2.ZERO,size))
