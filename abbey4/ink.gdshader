shader_type canvas_item;

// Retain the ink contours while filtering high-frequency detail on the reduced sprites.
varying vec4 tint;
varying vec2 canvas_position;
uniform vec4 walls[15];
#include "res://wall_projection.gdshaderinc"
uniform vec2 feet;
uniform vec4 arches[5];

// Intersect the camera ray with a curved band of stone. In local coordinates
// z + 32*u² is constant on each of the two concentric arch profiles.
float arch_hit(vec4 box, vec2 ray, out vec3 coords) {
	bool across=box.z-box.x>box.w-box.y;
	vec2 center=(box.xy+box.zw)*.5;
	vec2 radius=(box.zw-box.xy)*.5;
	vec2 a=(box.xy-eye)*inverse_ray(ray);
	vec2 b=(box.zw-eye)*inverse_ray(ray);
	vec2 lo=min(a,b), hi=max(a,b);
	float start=max(max(lo.x,lo.y),1.-128./eye_height);
	float end=min(min(hi.x,hi.y),1.-64./eye_height);
	if (start>end) return 2.;
	vec2 local=(eye+ray*start-center)/radius;
	vec2 rate=ray/radius;
	float u=across ? local.x : local.y;
	float du=across ? rate.x : rate.y;
	float A=32.*du*du;
	float B=64.*u*du-eye_height;
	float C=eye_height*(1.-start)+32.*u*u;
	float t=start;
	if (C>128.) {
		float det=B*B-4.*A*(C-128.);
		if (B>=0. || det<0.) return 2.;
		t+=2.*(C-128.)/(-B+sqrt(det));
	} else if (C<96.) {
		if (A<.00001) return 2.;
		t+=(-B+sqrt(B*B-4.*A*(C-96.)))/(2.*A);
	}
	if (t>end) return 2.;
	local+=rate*(t-start);
	u=across ? local.x : local.y;
	coords=vec3(u,across ? local.y : local.x,eye_height*(1.-t)+32.*u*u-96.);
	return t;
}
uniform bool materials = false;
uniform sampler2D skeleton : filter_linear, repeat_disable;

void vertex() {
	tint = COLOR;
	canvas_position = VERTEX;
}

void fragment() {
	bool prop_material = materials && (abs(tint.b-.215)<.001 || abs(tint.b-.22)<.001 || abs(tint.b-.27)<.001);
	bool prop_pigment = !materials && tint.b==0. && tint.r>=1. && tint.g>=1.;
	if (tint.r==0. && tint.g==0. && tint.b==1. && tint.a<1.) {
		int id=int(round(tint.a*8.))-1;
		vec2 ray=canvas_position-eye;
		vec3 coord;
		float t=arch_hit(arches[id],ray,coord);
		if (t>1.) discard;
		vec2 side;
		vec2 inv=inverse_ray(ray);
		for (int i=0;i<15;i++) {
			if (wall_entry(walls[i],eye,inv,side)<t) discard;
		}
		// Nine wedge stones, a pale keystone and recessed mortar.
		float course=(coord.x+1.)*4.5;
		float joint=abs(fract(course)-.5);
		bool cap=coord.z>31.99;
		float v=cap ? coord.y*10.+10. : coord.z;
		vec2 p=vec2(260.+coord.x*58.,strip_y-40.-v);
		vec3 stone=textureLod(TEXTURE,p*.5/vec2(textureSize(TEXTURE,0)),0.).rgb;
		float tone=1.+.18*cos(floor(course)*4.);
		if (abs(coord.x)<1./9.) tone=1.38;
		if (cap) tone*=.65;
		if (joint>.44) tone*=.27;
		else if (joint>.36 || (!cap && (v<2. || v>29.)) || (cap && abs(coord.y)>.82)) tone*=1.35;
		vec3 pigment=mix(vec3(.33,.295,.25),stone,.46)*tone;
		COLOR=vec4(materials ? vec3(1.-t,float(id+1)/32.,.18) : pigment,1.);
	} else if (tint.r==0. && tint.g==1. && tint.b==1. && tint.a<1.) {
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
		vec4 hit=walls[id];
		if (tint.a<.375 && (hit.z-hit.x<hit.w-hit.y || feet.y>=hit.y || normal.y>=0.)) discard;
		vec2 stride;
		vec2 surface=wall_uv(canvas_position,normal,nearest,stride);
		// Integrate only along the compressed axis. Retain the single
		// native output pixel and keep tangent detail at grazing angles.
		vec2 size=vec2(textureSize(TEXTURE,0));
		float width=max(abs(stride.x),stride.y)*.5;
		int taps=int(clamp(ceil(width),1.,16.));
		vec3 texel=vec3(0.);
		for (int k=0;k<taps;k++) {
			vec2 at=surface+stride*((float(k)+.5)/float(taps)-.5);
			vec2 p=brick_pixel(at,normal,walls[id],id);
			texel+=textureLod(TEXTURE,p/size,0.).rgb;
		}
		texel/=float(taps);
		COLOR=vec4(materials ? vec3(surface.y/eye_height,float(id+1)/32.,texel.b) : texel,1.);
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
