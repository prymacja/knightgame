shader_type canvas_item;
render_mode unshaded;
uniform bool enabled = true;
uniform bool curved = true;
uniform sampler2D frame_screen : hint_screen_texture, filter_nearest, repeat_disable;
#define TUBE_TEXTURE frame_screen
#define TUBE_UV SCREEN_UV
#define TUBE_CURVE curved
#include "res://tube_pass.gdshaderinc"
