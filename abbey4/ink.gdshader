shader_type canvas_item;

// Retain the ink contours while filtering high-frequency detail on the reduced sprites.
varying vec4 tint;
varying vec2 canvas_position;
uniform vec4 walls[15];
uniform vec2 eye;
uniform vec2 atlas[15];
uniform float strip_y;
#include "res://wall_projection.gdshaderinc"
uniform bool materials = false;
uniform sampler2D skeleton : filter_linear, repeat_disable;

void vertex() {
	tint = COLOR;
	canvas_position = VERTEX;
}

void fragment() {
	bool prop_material = materials && (abs(tint.b-.215)<.001 || abs(tint.b-.22)<.001 || abs(tint.b-.27)<.001);
	bool prop_pigment = !materials && tint.b==0. && tint.r>=1. && tint.g>=1.;
	if (tint.r==0. && tint.g==1. && tint.b==1. && tint.a<1.) {
		vec2 delta=canvas_position-eye;
		vec2 inv=inverse_ray(delta);
		float nearest=2.;
		int id=0;
		vec2 normal=vec2(0.);
		for (int i=0;i<15;i++) {
			vec2 side;
			float t=wall_entry(walls[i],eye,inv,side);
			if (t<nearest) { nearest=t; normal=side; id=i; }
		}
		if (nearest>1.) discard;
		vec2 foot=eye+delta*nearest;
		float z=(1.-nearest)*EYE_HEIGHT;
		vec4 box=walls[id];
		float u=normal.x==0. ? foot.x : foot.y;
		vec2 sample_at=vec2(mod(u,1024.),strip_y-mod(z,112.)-.001);
		if (normal.y>0. && z<112.) {
			sample_at=atlas[id]+vec2(clamp(u-box.x,0.,box.z-box.x-.01),-z-.001);
		}
		vec3 texel=texelFetch(TEXTURE,ivec2(floor(sample_at*.5)),0).rgb;
		COLOR=vec4(materials ? vec3(z/EYE_HEIGHT,float(id+1)/32.,texel.b) : texel,1.);
	} else if (prop_material || prop_pigment) {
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
		COLOR = texel * tint;
		if (materials && tint.b<.93 && TEXTURE_PIXEL_SIZE.x < 0.01) {
			COLOR.b = tint.b + texel.b * (tint.b > .575 ? .016 : .045);
			// Metadata identifies one receiver even on cutout edges.
			COLOR.a = step(0.42, giant ? texel.a : COLOR.a);
		}
	}
}
