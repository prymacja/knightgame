shader_type canvas_item;
render_mode unshaded;

// Only active on the separate post-light/pre-zoom mist overlay. The
// lighting/material passes and native zoom remain entirely untouched.
// A pale mist receives existing scene illumination; it cannot reveal
// geometry or paint a white silhouette into absolute darkness.
uniform sampler2D lit_screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float smoke_clock = 0.0;
// The fog sits in a shallow airborne slab, not painted on the floor.
// This uses the same camera eye and wall material height as masonry.
uniform bool projected_walls = false;
uniform vec2 wall_eye = vec2(0.0);
uniform float eye_height = 224.0;
uniform float fog_height = 34.0;
uniform sampler2D material_map : repeat_disable, filter_nearest;
uniform int boundary_count = 0;
uniform vec4 boundaries[32];
uniform vec4 scene_bounds = vec4(-100000.,-100000.,100000.,100000.);
varying vec2 world;

void vertex() {
	// The mesh's original positions are world coordinates. Use those,
	// never UV or SCREEN_UV, so vortices don't jump with camera/cell seams.
	world = VERTEX;
	if (projected_walls) {
		VERTEX = wall_eye + (VERTEX - wall_eye) / max(0.1, 1.0 - fog_height / eye_height);
	}
}

void fragment() {
	vec3 under = texture(lit_screen, SCREEN_UV).rgb;
	float light_level = max(under.r, max(under.g, under.b));
	float illuminated = smoothstep(0.012, 0.145, light_level);
	// One coherent moving opacity distribution over the existing aggregate
	// cloud. Native two-world-unit texels stay aligned even as the mesh
	// or camera moves. Domain-warped counterflow curls bend fine wisps
	// through broad billows, rather than scrolling a repeated tile.
	vec2 native = floor(world * 0.5) * 2.0;
	vec2 p = native * 0.075;
	float time = smoke_clock;
	vec2 drift = p + vec2(-0.15, 0.09) * time;
	vec2 bend = vec2(sin(drift.y * 0.67 + time * 0.44), cos(drift.x * 0.71 - time * 0.56));
	vec2 q = drift + bend * 1.65;
	float roll = sin(q.x * 1.14 + q.y * 0.72 + sin(q.y * 0.88 - time * 0.46) * 1.6);
	float return_flow = sin(q.y * 1.42 - q.x * 0.68 + cos(q.x * 0.80 + time * 0.37) * 1.8);
	float billow = 0.5 + 0.5 * sin(q.x * 0.48 - q.y * 0.64 + roll * 1.5 + return_flow * 0.85);
	float filament = smoothstep(-0.35, 0.92, roll * 0.62 + return_flow * 0.38);
	float swirls = smoothstep(0.10, 0.88, billow * 0.64 + filament * 0.36);
	// Noticeably more luminous and translucent than the old flat haze;
	// soft troughs preserve the visible scene beneath the denser curls.
	// The aggregate mesh still caps the concentration; this is display
	// opacity only and never feeds back into the AI/persistent field.
	COLOR.rgb = vec3(mix(0.94, 0.99, swirls));
	float base = COLOR.a;
	// Lift the medium-density wisps of a single committed swing as well
	// as the accumulated room fog. Very sparse passive emissions retain
	// the original subtlety, and the same cap protects scene readability.
	float mantle = smoothstep(0.018, 0.12, base) * mix(0.02, 0.10, swirls);
	// Fade within the last few native floor texels before the exact
	// physical clip. A confined room remains dense, but no bright
	// rectangle ends abruptly at the invisible collision footprint.
	vec2 edge = min(world - scene_bounds.xy, scene_bounds.zw - world);
	float gap = min(16.0, min(edge.x, edge.y));
	for (int i=0; i<boundary_count; i++) {
		vec4 box = boundaries[i];
		vec2 separation = max(max(box.xy - world, world - box.zw), vec2(0.0));
		gap = min(gap, max(separation.x, separation.y));
	}
	float feather = smoothstep(0.0, mix(10.0, 16.0, swirls), gap);
	float wall_depth = 1.0;
	if (projected_walls) {
		vec3 tag = texture(material_map, SCREEN_UV).rgb;
		int owner = int(round(tag.g * 32.0)) - 1;
		bool masonry = (tag.b > 0.93 && (owner < 15 || owner >= 26)) || abs(tag.b - 0.18) < 0.004;
		// A wall face nearer than this shallow cloud occludes it. The
		// lower projected courses can naturally receive foreground haze;
		// higher/nearer masonry and the nearer side of a wall cannot.
		if (masonry) wall_depth = 1.0 - smoothstep(fog_height - 7.0, fog_height + 12.0, tag.r * eye_height);
	}
	COLOR.a = min(base * mix(1.05, 2.45, swirls) + mantle, 0.56) * illuminated * feather * wall_depth;
}
