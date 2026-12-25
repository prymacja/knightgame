shader_type canvas_item;
render_mode unshaded;

// Only active on the separate post-light/pre-zoom mist overlay. The
// lighting/material passes and native zoom remain entirely untouched.
// A pale mist receives existing scene illumination; it cannot reveal
// geometry or paint a white silhouette into absolute darkness.
uniform sampler2D lit_screen : hint_screen_texture, repeat_disable, filter_nearest;
void fragment() {
	vec3 under = texture(lit_screen, SCREEN_UV).rgb;
	float light_level = max(under.r, max(under.g, under.b));
	COLOR.a *= smoothstep(0.012, 0.145, light_level);
}
