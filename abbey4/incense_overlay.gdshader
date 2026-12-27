shader_type canvas_item;
render_mode unshaded;

// Only active on the separate post-light/pre-zoom mist overlay. The
// lighting/material passes and native zoom remain entirely untouched.
// Attenuate existing light. No additive pigment, even on black actors.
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
uniform vec4 boundary_forms[32];
uniform vec4 scene_bounds = vec4(-100000.,-100000.,100000.,100000.);
varying vec2 world;
varying float concentration;

float grain(vec2 cell) {
    vec3 h = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
    h += dot(h, h.yzx + 33.33);
    return fract((h.x + h.y) * h.z);
}

float cloud(vec2 p) {
    vec2 k = floor(p);
    vec2 f = fract(p);
    f = f*f*(3.0 - 2.0*f);
    return mix(mix(grain(k), grain(k+vec2(1,0)), f.x),
               mix(grain(k+vec2(0,1)), grain(k+vec2(1)), f.x), f.y);
}

void vertex() {
	// The mesh's original positions are world coordinates. Use those,
	// never UV or SCREEN_UV, so vortices don't jump with camera/cell seams.
	world = VERTEX;
	concentration = COLOR.a;
	if (projected_walls) {
		VERTEX = wall_eye + (VERTEX - wall_eye) / max(0.1, 1.0 - fog_height / eye_height);
	}
}

void fragment() {
	vec3 under = texture(lit_screen, SCREEN_UV).rgb;
	// Advect two scales together. The slower cross-current bends the
	// rising rolls. Only the contour stipple stays fixed to the world.
	vec2 pixel = floor(world * 0.5);
	float t = smoke_clock;
	vec2 p = pixel / 8.0 + vec2(-0.09, 0.23) * t;
	vec2 curl = vec2(cloud(p*0.81 + vec2(7.5, -0.13*t)),
	                 cloud(p*0.73 + vec2(0.11*t, 17.0))) - 0.5;
	vec2 q = p + curl * 1.65;
	float roll = cloud(q);
	float fold = cloud(q*2.35 + vec2(11.0, t*0.13));
	float swirls = smoothstep(0.22, 0.78, roll*0.7 + fold*0.3);
	// Fade within the last few native floor texels before the exact
	// physical clip. A confined room remains dense, but no bright
	// rectangle ends abruptly at the invisible collision footprint.
	vec2 edge = min(world - scene_bounds.xy, scene_bounds.zw - world);
	float gap = min(16.0, min(edge.x, edge.y));
	for (int i=0; i<boundary_count; i++) {
		vec4 box = boundaries[i];
		vec2 separation = max(max(box.xy - world, world - box.zw), vec2(0.0));
		vec4 form=boundary_forms[i];
		if (form.z>0.) {
			vec2 local=world-(box.xy+box.zw)*.5;
			vec2 p_local=vec2(dot(local,form.xy),dot(local,vec2(-form.y,form.x)));
			separation=max(abs(p_local)-form.zw,vec2(0.));
		}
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
	// The perimeter follows the field, with small scalloped bites.
	// Use a quieter interior so objects stay readable through the folds.
	float body = concentration * feather;
	float edge_density = body * mix(0.39, 1.66, swirls);
	float stipple = grain(pixel) - 0.5;
	float coverage = smoothstep(0.011, 0.025, edge_density + stipple*0.014);
	float rim = 1.0 - smoothstep(0.030, 0.070, edge_density);
	// Broken bands of soot roll around pockets of clearer air. The
	// thin crest travels with the broad fold instead of flickering.
	float crest = 1.0 - smoothstep(0.025, 0.145, abs(swirls - 0.53));
	float veil = smoothstep(0.18, 0.77, swirls);
	float depth = 0.075 + 0.13*smoothstep(0.025, 0.29, body)
	            + 0.41*veil + 0.25*crest + 0.25*rim;
	float shade = floor(depth*9.0 + 0.5 + stipple*0.62) / 9.0;
	float extinction = min(0.73, shade) * coverage * wall_depth;
	COLOR = vec4(under * vec3(0.075, 0.15, 0.105), extinction);
}
