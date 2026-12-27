shader_type canvas_item;

// Retain the ink contours while filtering high-frequency detail on the reduced sprites.
varying vec4 encoded_tint;
// One native paired pigment/material draw may carry the physical ground
// depth of a visible enemy or freestanding brazier. Never clip ordinary
// unmarked art; outdoor and standalone arena passes stay exact.
uniform bool view_occlusion=false;
// Independent renderer audit can bypass depth without changing tint.
uniform bool view_depth_test=true;
uniform vec2 view_feet[60];
uniform vec2 view_canvas_offset;
varying vec2 view_position;
varying vec2 canvas_position;
uniform vec4 walls[15];
#include "res://wall_projection.gdshaderinc"
uniform vec2 feet;
uniform bool materials = false;
// Per-frame opacity for marked actor color draws only (never material IDs).
uniform float burn_overlay_alpha = .5;
uniform sampler2D skeleton : filter_linear, repeat_disable;

// Only the camera's projected cap is removable, not the physical wall.
// A top plane at 196/224 projects eightfold; close to an arch a small
// jamb can otherwise cover hundreds of native pixels with unlit ceiling.
float box_distance(vec2 p, vec4 box) {
	return length(p-clamp(p,box.xy,box.zw));
}
float bayer_two(vec2 p) {
	return p.y<1. ? (p.x<1. ? 0. : 2.) : (p.x<1. ? 3. : 1.);
}
bool cut_jamb_cap(vec4 box, vec2 point, float t, vec2 normal) {
	if (t>1. || normal!=vec2(0.)) return false;
	vec2 foot=eye+(point-eye)*t;
	float fade=0.;
	for (int i=0;i<5;i++) {
		vec4 gap=arches[i];
		if (gap.z<=gap.x || gap.w<=gap.y) continue;
		vec2 overlap=min(box.zw,gap.zw)-max(box.xy,gap.xy);
		// Share a nonzero edge, not just a corner or a nearby parallel wall.
		if (min(overlap.x,overlap.y)<-.5 || max(overlap.x,overlap.y)<=.5) continue;
		float near_gap=1.-smoothstep(16.,80.,box_distance(feet,gap));
		float near_cap=1.-smoothstep(40.,96.,box_distance(foot,gap));
		fade=max(fade,near_gap*near_cap);
	}
	// The same world-registered native pixel stencil selects pigment and
	// material (including the underlying views). Do not blend material IDs.
	vec2 p=mod(floor(point*.5),4.);
	float threshold=(4.*bayer_two(mod(p,2.))+bayer_two(floor(p*.5))+.5)/16.;
	return fade>threshold;
}

void vertex() {
	encoded_tint = COLOR;
	canvas_position = VERTEX;
	// Sprite draw transforms include a local pivot and native magnification.
	// Convert through the actual canvas model matrix, then remove only
	// the camera translation, to recover the same world point as masonry.
	view_position=(MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-view_canvas_offset;
}

// The billboard faces the eye on a vertical ground-depth plane. Its
// ray parameter at the authored feet is independent of sprite height;
// compare that plane to the same actual wall prism drawn behind it.
bool hidden_by_masonry(vec2 foot,vec2 point) {
	vec2 ground=foot-eye;
	vec2 ray=point-eye;
	float denom=dot(ground,ray);
	if (denom<=.00001 || dot(ground,ground)<.01) return false;
	float limit=min(1.,dot(ground,ground)/denom);
	vec2 inv=inverse_ray(ray);
	for (int i=0;i<15;i++) {
		vec2 side;
		float t=wall_entry_for(walls[i],eye,inv,i,side);
		if (t<=limit && !cut_jamb_cap(walls[i],point,t,side)) return true;
	}
	return false;
}

// Blotches are anchored to native sprite coordinates. A coarse patch
// rank and finer irregular edge form clustered old/dried blood rather
// than RGB noise or a flashing monochrome hurt overlay. Health loss
// monotonically reveals additional covered pigment cells.
float stain_hash(vec2 p,float seed) {
	vec3 v=fract(vec3(p.x,p.y,seed)*.1031);
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float stain_patch(vec2 cell,vec2 offset,float size,float seed) {
	vec2 block=floor((cell+offset)/size);
	vec2 center=block*size-offset+vec2(.5+size*.7*stain_hash(block,seed+3.),.5+size*.7*stain_hash(block,seed+7.));
	float edge=length((cell-center)*vec2(.82,1.08));
	return stain_hash(block,seed)*.82+edge*.075;
}
vec3 wound_pigment(vec3 base,vec2 native,float health_loss,float seed) {
	vec2 cell=floor(native);
	// Two offset coarse fields overlap, avoiding a single regular grid
	// of spots without per-pixel neighbourhood loops/trigonometry.
	float rank=min(stain_patch(cell,vec2(0.),5.,seed),stain_patch(cell,vec2(3.,4.),7.,seed+19.));
	rank+=stain_hash(cell,seed+11.)*.09;
	float cover=step(rank,health_loss*.69);
	float grain=stain_hash(cell,seed+13.);
	float shade=dot(base,vec3(.2126,.7152,.0722));
	vec3 dark_blood=vec3(.17,.038,.025)+vec3(.36,.055,.039)*shade;
	dark_blood*=.82+.24*grain;
	return mix(base,dark_blood,cover*(.69+.20*grain));
}

void fragment() {
	vec4 tint=encoded_tint;
	float wounds=0.;
	float wound_seed=0.;
	// A separate encoded red marker is decoded before all original
	// sprite/prop/status branches; material draws never carry it.
	if (!materials && tint.r>=16.) {
		float marker=tint.r-16.;
		wound_seed=floor(marker*.5);
		wounds=marker-wound_seed*2.;
		tint.r=1.;
	}
	int view_slot=-1;
	// Green has only an integer marker added. Restore the exact input
	// tint before ordinary wall/prop/actor material and status decoding.
	if (view_occlusion && tint.g>=16.) {
		view_slot=int(floor((tint.g-16.)*.25));
		tint.g-=16.+float(view_slot)*4.;
	}
	bool prop_material = materials && (abs(tint.b-.212)<.001 || abs(tint.b-.215)<.001 || abs(tint.b-.22)<.001 || abs(tint.b-.27)<.001 || abs(tint.b-.285)<.001);
	bool prop_pigment = !materials && tint.b==0. && tint.r>=1. && tint.g>=1.;
	if (tint.r==8.) {
		ivec2 size=textureSize(TEXTURE,0);
		vec4 stamp=texelFetch(TEXTURE,clamp(ivec2(UV*vec2(size)),ivec2(0),size-ivec2(1)),0);
		COLOR=materials ? vec4(0.,0.,tint.b,step(.5,stamp.a)*step(.999,tint.a)) : vec4(stamp.rgb,stamp.a*tint.a);
	} else if (tint.r==0. && tint.b==1. && tint.a<1. && (tint.g==0. || tint.g==1.)) {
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
				float t=wall_entry_for(walls[i],eye,inv,i,side);
				if (t<=nearest && !cut_jamb_cap(walls[i],canvas_position,t,side)) discard;
			}
		} else {
			for (int i=0;i<15;i++) {
				vec2 side;
				float t=wall_entry_for(walls[i],eye,inv,i,side);
				if (cut_jamb_cap(walls[i],canvas_position,t,side)) continue;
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
			surface=diagonal_wall(id) ? diagonal_local_point(foot,hit,id) : (hit.z-hit.x>hit.w-hit.y ? foot : foot.yx);
			stride=vec2(0.);
		} else {
			surface=wall_uv_for(canvas_position,normal,nearest,id,stride);
		}
		// Integrate only along the compressed axis. Retain the single
		// native output pixel and keep tangent detail at grazing angles.
		vec2 size=vec2(textureSize(TEXTURE,0));
		float width=max(abs(stride.x),stride.y)*.5;
		int taps=int(clamp(ceil(width),1.,16.));
		vec3 texel=vec3(0.);
		for (int k=0;k<taps;k++) {
			vec2 at=surface+stride*((float(k)+.5)/float(taps)-.5);
			vec2 p=stair_pixel(at,normal,id);
			if (p.x<0. || texelFetch(TEXTURE,ivec2(p),0).a<=.5) p=brick_pixel(at,normal,hit,id);
			texel+=textureLod(TEXTURE,p/size,0.).rgb;
		}
		texel/=float(taps);
		// A projected wall has a known receiver ID even if its filtered relief
		// sample grazes the atlas border. Keep that sample in the masonry
		// namespace; half-filtered blue values must never become hero embers.
		vec3 data=vec3(1.-nearest,float(id+1)/32.,cap ? .18 : clamp(texel.b,.94,1.));
		COLOR=vec4(materials ? data : texel,1.);
	} else if (materials && abs(tint.b-.235)<.001) {
		// Native solid-prop material atlas: RG = signed world-space
		// horizontal normal; B = physical height / 128. Pack the two
		// normal components as nibbles, retain full 8-bit height, and
		// reserve B indices 20..43 for prop ownership.
		ivec2 size=textureSize(TEXTURE,0);
		vec4 stamp=texelFetch(TEXTURE,clamp(ivec2(UV*vec2(size)),ivec2(0),size-ivec2(1)),0);
		vec2 q=round(clamp(stamp.rg,vec2(0.),vec2(1.))*15.);
		float packed_normal=(q.x+q.y*16.)/255.;
		// One bit of the height byte banks the 24 owner tags, retaining
		// one-world-unit height precision (finer than a native texel).
		float index=round(tint.r*255.);
		float encoded_height=(clamp(round(stamp.b*128.),0.,127.)+128.*floor(index/24.))/255.;
		COLOR=vec4(packed_normal,encoded_height,(20.+mod(index,24.))/255.,step(.5,stamp.a));
	} else if (prop_material || prop_pigment) {
		if (tint.a<1.) {
			// Clip individual mount pixels against nearer jambs. The host
			// plane itself supports the bracket and cannot hide its flame.
			int host=int(round(tint.a*32.))-1;
			vec2 inv=inverse_ray(canvas_position-eye);
			vec2 side;
			float limit=min(1.,wall_entry_for(walls[host],eye,inv,host,side));
			for (int i=0;i<15;i++) {
				if (i!=host && wall_entry_for(walls[i],eye,inv,i,side)<limit) discard;
			}
		}
		ivec2 size = textureSize(TEXTURE,0);
		vec4 stamp = texelFetch(TEXTURE,clamp(ivec2(UV*vec2(size)),ivec2(0),size-ivec2(1)),0);
		// The projected metal bracket may filter coverage; the flame and
		// one-texel embers stay nearest-sampled on the native grid. Never
		// sample across adjoining animation cells.
		if (tint.a<1. && !(size.x==66 && size.y==16) && size.y>1) {
			stamp=textureLod(TEXTURE,UV,0.);
		}
		vec3 data = tint.rgb;
		// All registered prop art uses two world units per texel.
		// Keep the shadow receiver at the foot of tall and elevated art.
		if (prop_material && size.y>1 && abs(tint.b-.212)>.001) {
			float lift=(1.-UV.y)*float(size.y)*2.;
			if (tint.a<1.) {
				// All flame frames share one physical wick height.
				if (tint.b>.26) lift=0.;
			}
			data.r=clamp(data.r+lift*.01,0.,1.);
		}
		COLOR = vec4(prop_material ? data : stamp.rgb*vec3(tint.rg,1.),(tint.a<1. && !materials) ? stamp.a : step(.5,stamp.a));
	} else {
		vec4 texel = texture(TEXTURE, UV, -0.65);
		if (wounds>.001) texel.rgb=wound_pigment(texel.rgb,canvas_position,wounds,wound_seed);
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
		// Compact mounted shield overlays explicitly reserve a hero
		// receiver with alpha 2; decode the marker before coverage.
		// This does not reinterpret any other small material sprite
		// (e.g. airborne flasks use their separate small-texture path).
		bool compact_hero = materials && tint.a>1.5 && abs(tint.b-.4)<.001;
		if (!materials && tint.b>=8.) {
			// Poison has no emission, coverage or material side effects. Decode
			// the optional burn marker too, retaining original shading detail.
			bool burning=tint.b>=12.;
			vec3 base=clamp(texel.rgb*vec3(tint.r,tint.g,tint.b-(burning ? 12. : 8.)),vec3(0.),vec3(1.));
			if (burning) base=mix(base,vec3(1.,.34,.075),burn_overlay_alpha);
			float value=dot(base,vec3(.2126,.7152,.0722));
			vec3 venom=vec3(.26,.83,.18)*(.30+.70*value);
			COLOR=vec4(mix(base,venom,.62),texel.a*tint.a);
		} else if (!materials && tint.b>=4.) {
			vec3 base=texel.rgb*vec3(tint.r,tint.g,tint.b-4.);
			COLOR=vec4(mix(clamp(base,vec3(0.),vec3(1.)),vec3(1.,.34,.075),burn_overlay_alpha),texel.a*tint.a);
		} else COLOR = texel * vec4(tint.rgb,compact_hero ? 1. : tint.a);
		// The horse's composed gear cell is 88 pixels wide, not an atlas.
		// Its dedicated material receiver is explicit, never inferred
		// from the image width. Preserve the existing large-atlas path.
		bool equine_receiver = materials && abs(tint.b-48./255.)<.001;
		if (materials && tint.b<.93 && (TEXTURE_PIXEL_SIZE.x < 0.01 || equine_receiver || compact_hero)) {
			int follower_code=int(round(tint.b*255.));
			bool follower=follower_code>=58 && follower_code<=66 && follower_code!=60;
			COLOR.b = tint.b + texel.b * (follower ? 0. : (tint.b > .575 ? .016 : .045));
			// Metadata identifies one receiver even on cutout edges.
			COLOR.a = step(0.42, giant ? texel.a : COLOR.a);
		}
	}
	// Only actual covered marked sprite texels need the wall rays; empty
	// atlas padding and all unrelated draw commands take the original path.
	if (view_depth_test && view_slot>=0 && view_slot<60 && COLOR.a>0. &&
			hidden_by_masonry(view_feet[view_slot],view_position)) discard;
}
