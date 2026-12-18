shader_type canvas_item;

// Retain the ink contours while filtering high-frequency detail on the reduced sprites.
varying vec4 tint;
varying vec2 canvas_position;
#include "res://lantern_visibility.gdshaderinc"
uniform int wall_join[15];
uniform vec2 wall_viewer;
uniform vec2 canvas_offset;
uniform bool materials = false;
uniform sampler2D skeleton : filter_linear, repeat_disable;

void vertex() {
	tint = COLOR;
	canvas_position = (MODEL_MATRIX * vec4(VERTEX, 0., 1.)).xy;
}

// Use the nearest point of the face for visibility, including the
// projecting end of an attached side wall. Keep the ground edge solid.
bool hidden_face(int owner, vec2 world) {
	vec4 box=walls[owner];
	if (world.y>=box.y || north_phase[owner]<=0.) return false;
	vec2 eye=vec2(wall_viewer.x,min(wall_viewer.y,box.y-.5));
	vec2 foot=vec2(clamp(world.x,box.x+1.,box.z-1.),box.y-.5);
	float local=1.-smoothstep(96.,160.,distance(eye,foot));
	if (local<=0.) return false;
	float fade=smoothstep(0.,1.,north_phase[owner])*local*wall_visibility(eye,foot,owner);
	vec2 cell=floor(world*.5);
	return fract(52.982*fract(dot(cell,vec2(.06711,.005837))))<fade;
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
			if (host>=0 && world.y<box.y) {
				if (hidden_face(host,world)) discard;
				COLOR=texel;
			} else if (materials) {
				COLOR=texel;
			} else {
				float local=wall_reveal(wall_viewer+wick.xy,world,owner);
				COLOR=vec4(texel.rgb,texel.a*(1.-local));
			}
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
