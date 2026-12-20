shader_type canvas_item;

// Retain the ink contours while filtering high-frequency detail on the reduced sprites.
varying vec4 tint;
varying vec2 canvas_position;
uniform vec4 walls[15];
#include "res://wall_projection.gdshaderinc"
uniform vec2 feet;
uniform bool materials = false;
uniform sampler2D skeleton : filter_linear, repeat_disable;

void vertex() {
	tint = COLOR;
	canvas_position = VERTEX;
}

void fragment() {
	bool prop_material = materials && (abs(tint.b-.215)<.001 || abs(tint.b-.22)<.001 || abs(tint.b-.27)<.001);
	bool prop_pigment = !materials && tint.b==0. && tint.r>=1. && tint.g>=1.;
	if (tint.r==0. && tint.b==1. && tint.a<1. && (tint.g==0. || tint.g==1.)) {
		vec2 delta=canvas_position-eye;
		vec2 inv=inverse_ray(delta);
		float nearest=2.;
		int id=0;
		vec2 normal=vec2(0.);
		vec4 hit=vec4(0.);
		if (tint.g==0.) {
			for (int i=0;i<5;i++) {
				vec2 side;
				float t=lintel_entry(arches[i],inv,side);
				if (t<nearest) { nearest=t; normal=side; id=FIRST_LINTEL+i; hit=arches[i]; }
			}
			if (nearest>1.) discard;
			for (int i=0;i<15;i++) {
				vec2 side;
				if (wall_entry(walls[i],eye,inv,side)<=nearest) discard;
			}
		} else {
			for (int i=0;i<15;i++) {
				vec2 side;
				float t=wall_entry(walls[i],eye,inv,side);
				if (t<nearest) { nearest=t; normal=side; id=i; hit=walls[i]; }
			}
			if (nearest>1.) discard;
			if (tint.a<.375 && (hit.z-hit.x<hit.w-hit.y || feet.y>=hit.y ||
					(normal!=vec2(0.) && normal.y>=0.))) discard;
		}
		vec2 stride;
		bool cap=normal==vec2(0.);
		vec2 surface;
		if (cap) {
			vec2 foot=eye+delta*nearest;
			surface=hit.z-hit.x>hit.w-hit.y ? foot : foot.yx;
			stride=vec2(0.);
		} else {
			surface=wall_uv(canvas_position,normal,nearest,stride);
		}
		// Integrate only along the compressed axis. Retain the single
		// native output pixel and keep tangent detail at grazing angles.
		vec2 size=vec2(textureSize(TEXTURE,0));
		float width=max(abs(stride.x),stride.y)*.5;
		int taps=int(clamp(ceil(width),1.,16.));
		vec3 texel=vec3(0.);
		for (int k=0;k<taps;k++) {
			vec2 at=surface+stride*((float(k)+.5)/float(taps)-.5);
			vec2 p=brick_pixel(at,normal,hit,id);
			texel+=textureLod(TEXTURE,p/size,0.).rgb;
		}
		texel/=float(taps);
		vec3 data=vec3(1.-nearest,float(id+1)/32.,cap ? .18 : texel.b);
		COLOR=vec4(materials ? data : texel,1.);
	} else if (prop_material || prop_pigment) {
		if (tint.a<1.) {
			// Clip individual mount pixels against nearer jambs. The host
			// plane itself supports the bracket and cannot hide its flame.
			int host=int(round(tint.a*32.))-1;
			vec2 inv=inverse_ray(canvas_position-eye);
			vec2 side;
			float limit=min(1.,wall_entry(walls[host],eye,inv,side));
			for (int i=0;i<15;i++) {
				if (i!=host && wall_entry(walls[i],eye,inv,side)<limit) discard;
			}
		}
		ivec2 size = textureSize(TEXTURE,0);
		vec4 stamp = texelFetch(TEXTURE,clamp(ivec2(UV*vec2(size)),ivec2(0),size-ivec2(1)),0);
		if (tint.a<1.) {
			// Filter coverage inside a flame frame without bleeding into its neighbours.
			vec2 coord=UV;
			if (size.x==33 && size.y==16) {
				float frame=floor(UV.x*3.);
				coord.x=(frame+clamp(UV.x*3.-frame,.5/11.,1.-.5/11.))/3.;
			}
			stamp=textureLod(TEXTURE,coord,0.);
		}
		vec3 data = tint.rgb;
		// All registered prop art uses two world units per texel.
		// Keep the shadow receiver at the foot of tall and elevated art.
		if (prop_material && size.y>1) {
			float lift=(1.-UV.y)*float(size.y)*2.;
			if (tint.a<1.) {
				// The three flame frames share one physical wick height.
				if (tint.b>.26) lift=0.;
			}
			data.r=clamp(data.r+lift*.01,0.,1.);
		}
		COLOR = vec4(prop_material ? data : stamp.rgb*vec3(tint.rg,1.),(tint.a<1. && !materials) ? stamp.a : step(.5,stamp.a));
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
