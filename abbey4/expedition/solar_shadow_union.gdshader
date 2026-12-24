shader_type canvas_item;
render_mode unshaded;
// CanvasGroup isolates opaque caster masks in its backbuffer. Sample a
// one-native-texel cross filter after the union, then composite only once.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform float shadow_opacity = .32;
void fragment() {
	vec2 uv=SCREEN_UV;
	vec2 p=SCREEN_PIXEL_SIZE; // world buffer is already the native pixel grid
	float coverage=textureLod(screen_texture,uv,0.0).a*.68;
	coverage+=.08*(textureLod(screen_texture,uv+vec2(p.x,0.),0.0).a
		+textureLod(screen_texture,uv-vec2(p.x,0.),0.0).a
		+textureLod(screen_texture,uv+vec2(0.,p.y),0.0).a
		+textureLod(screen_texture,uv-vec2(0.,p.y),0.0).a);
	COLOR=vec4(0.,0.,0.,coverage*shadow_opacity);
}
