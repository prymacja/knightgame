shader_type canvas_item;

// Retain the ink contours while filtering high-frequency detail on the reduced sprites.
varying vec4 tint;
varying vec2 canvas_position;
uniform vec4 walls[15];
uniform sampler2D fade_map : filter_nearest, repeat_disable;
uniform int wall_join[15];
uniform vec2 canvas_offset;
uniform bool materials = false;
uniform sampler2D skeleton : filter_linear, repeat_disable;

void vertex() {
	tint = COLOR;
	canvas_position = (MODEL_MATRIX * vec4(VERTEX, 0., 1.)).xy;
}

// Fade the projected face on the same texels in both render passes,
// so the floor and actors beneath it keep their own lighting.
bool hidden_face(int owner, vec2 world) {
	vec4 box=walls[owner];
	float x=clamp(world.x,box.x+1.,box.z-1.);
	float fade=texelFetch(fade_map,ivec2(int(floor(x*.5)),owner),0).r;
	if (fade<=0.) return false;
	if (fade>=1.) return true;
	// A fixed texel order prevents moving stripes during the transition.
	vec3 seed=fract(floor(world.xyx*.5)*vec3(.1031,.1030,.0973));
	seed+=dot(seed,seed.yzx+33.33);
	return fract((seed.x+seed.y)*seed.z)<fade;
}

void fragment() {
	bool prop_material = materials && (abs(tint.b-.215)<.001 || abs(tint.b-.22)<.001 || abs(tint.b-.27)<.001);
	bool prop_pigment = !materials && tint.b==0. && tint.r>=1. && tint.g>=1.;
	if (prop_material || prop_pigment) {
		if (tint.a<1. && hidden_face(int(round(tint.a*32.))-1,canvas_position-canvas_offset)) discard;
		ivec2 size = textureSize(TEXTURE,0);
		vec4 stamp = texelFetch(TEXTURE,clamp(ivec2(UV*vec2(size)),ivec2(0),size-ivec2(1)),0);
		vec3 data = tint.rgb;
		// All registered prop art uses two world units per texel.
		// Keep the shadow receiver at the foot of tall and elevated art.
		if (prop_material && size.y>1) data.r=clamp(data.r+(1.-UV.y)*float(size.y)*.02,0.,1.);
		COLOR = vec4(prop_material ? data : stamp.rgb*vec3(tint.rg,1.),step(.5,stamp.a));
	} else {
		vec4 texel = texture(TEXTURE, UV, -0.65);
		texel.a = smoothstep(0.13,0.83,texel.a);
		// Both passes use pigment density to open the dark voids between ribs.
		// Keep the sockets and crown intact. The material tag stays discrete
		// even while the pigment blends continuously into the flagstones.
		bool giant = abs(TEXTURE_PIXEL_SIZE.x-1./1254.)<.0000001;
		if (giant && UV.y>.42) {
			vec3 pigment=materials ? texture(skeleton,UV).rgb : texel.rgb;
			float density=max(pigment.g,pigment.r*.57);
			texel.a*=smoothstep(.043,.115,density);
		}
		if (tint.r==0. && tint.g==1. && tint.b==1. && tint.a<1.) {
			int owner=int(round(tint.a*32.))-1;
			vec4 box=walls[owner];
			vec2 world=canvas_position-canvas_offset;
			int host=box.z-box.x>=box.w-box.y ? owner : wall_join[owner];
			// Only the first ground texel carries the collision rim.
			bool rim=world.y>=box.y && world.y<box.y+2.;
			bool projection=host==owner ? !rim : world.y<box.y;
			if (host>=0 && projection && hidden_face(host,world)) discard;
			COLOR=texel;
		} else {
			COLOR = texel * tint;
		}
		if (materials && tint.b<.93 && TEXTURE_PIXEL_SIZE.x < 0.01) {
			COLOR.b = tint.b + texel.b * (tint.b > .575 ? .016 : .045);
			// Metadata identifies one receiver even on cutout edges.
			COLOR.a = step(0.42, giant ? texel.a : COLOR.a);
		}
	}
}
