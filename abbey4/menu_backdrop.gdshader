shader_type canvas_item;
render_mode unshaded;
uniform sampler2D stone : source_color, filter_nearest, repeat_enable;
uniform bool banner = false;
uniform float phase = 0.0;
uniform float clock = 0.0;

void fragment() {
	vec2 native_screen = floor(SCREEN_UV * vec2(640.0, 360.0));
	vec2 world = (native_screen + vec2(0.5)) / vec2(640.0,360.0);
	vec2 ray = (world - vec2(0.5,1.08)) * vec2(1.05,0.82);
	float flicker = 0.95 + 0.033*sin(clock*2.7) + 0.015*sin(clock*11.3+1.6) + 0.009*sin(clock*17.9);
	float falloff = exp(-dot(ray,ray)*4.0) * flicker;
	float illumination = floor((0.18 + falloff*0.67)*24.0+0.5)/24.0;
	vec3 tint = mix(vec3(0.60,0.67,0.71),vec3(1.04,0.81,0.51),falloff);
	if (banner) {
		vec2 native_size = vec2(textureSize(TEXTURE,0));
		vec2 texel = floor(UV*native_size);
		// Native texel steps, anchored top edge; a slow cloth ripple at
		// the bottom rather than translation or interpolation of the art.
		float lengthwise = texel.y/(native_size.y-1.0);
		float sway = floor((sin(clock*1.1 + lengthwise*4.3 + phase)*1.6 +
			sin(clock*1.7 + lengthwise*7.0 + phase)*0.45)*lengthwise*lengthwise + 0.5);
		texel.x -= sway;
		if (texel.x<0.0 || texel.x>=native_size.x) {
			COLOR = vec4(0.0);
		} else {
			vec4 thread = texture(TEXTURE,(texel+0.5)/native_size);
			float fold = 1.0 + 0.035*lengthwise*sin(clock*1.1+lengthwise*6.2+phase);
			COLOR = vec4(thread.rgb*tint*(0.14+illumination*1.15)*fold,thread.a);
		}
	} else {
		vec2 size = vec2(textureSize(stone,0));
		vec3 pigment = texture(stone,(native_screen+0.5)/size).rgb;
		COLOR=vec4(pigment*tint*illumination*0.59,1.0);
	}
}
