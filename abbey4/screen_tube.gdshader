shader_type canvas_item;
render_mode unshaded;
uniform bool enabled = true;
uniform sampler2D frame_screen : hint_screen_texture, filter_nearest, repeat_disable;
#define TUBE_TEXTURE frame_screen
#define TUBE_UV SCREEN_UV
#include "res://tube_pass.gdshaderinc"
