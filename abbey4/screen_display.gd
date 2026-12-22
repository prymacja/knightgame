extends CanvasLayer

const TUBE = preload("res://screen_tube.gdshader")

var effect := ShaderMaterial.new()

func _ready() -> void:
	layer = 30
	var capture := BackBufferCopy.new()
	capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(capture)
	var display := ColorRect.new()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	effect.shader = TUBE
	display.material = effect
	add_child(display)


func present(enabled: bool,settings: Dictionary,menu:bool) -> void:
	var strength:float=settings.tube_strength
	effect.set_shader_parameter("menu_pass",menu)
	if menu:
		effect.set_shader_parameter("menu_wear",settings.wear)
		effect.set_shader_parameter("menu_dither",settings.dithering)
	visible = enabled and (menu or strength>0.)
	effect.set_shader_parameter("strength",strength)
