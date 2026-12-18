shader_type canvas_item;
render_mode unshaded;
uniform bool enabled = true;
#define TUBE_TEXTURE TEXTURE
#define TUBE_UV UV
#include "res://tube_pass.gdshaderinc"
