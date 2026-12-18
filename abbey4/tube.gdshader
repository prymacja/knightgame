shader_type canvas_item;
render_mode unshaded;
uniform bool enabled = true;
#define TUBE_TEXTURE TEXTURE
#define TUBE_UV UV
#define TUBE_CURVE true
#include "res://tube_pass.gdshaderinc"
