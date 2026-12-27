shader_type canvas_item;
render_mode unshaded;

// A local two-tone chalk impression inspired by Age of Harvest, drawn
// after the real lit scene and before the existing HUD. Native texels and
// world-anchored stipple stay registered through every camera zoom.
uniform sampler2D lit_scene : filter_nearest, repeat_disable;
uniform sampler2D pigment : filter_nearest, repeat_disable;
uniform sampler2D surfaces : filter_nearest, repeat_disable;
uniform sampler2D illumination : filter_nearest, repeat_disable;
uniform vec2 foot;
uniform vec2 world_origin;
uniform float span=.5;
uniform int wary_eye_mask=0;
uniform vec4 wary_eye_points[12];
const vec3 LUMA=vec3(.299,.587,.114);

float grain(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float surface_kind(vec3 tag) {
	if (tag.b>.375 && tag.b<.475) return 1.;
	if (tag.b>.475 && tag.b<.92) return 2.;
	if (tag.b>.93 || abs(tag.b-.18)<.004) return 3.;
	if (tag.b>.078 && tag.b<.18) return 4.;
	if (tag.b>.2 && tag.b<.29) return 4.;
	return 0.;
}

void fragment() {
	vec2 grid=vec2(textureSize(pigment,0));
	ivec2 p=ivec2(floor(((UV-.5)*span+.5)*grid));
	p=clamp(p,ivec2(1),ivec2(grid)-ivec2(2));
	float external=texelFetch(illumination,ivec2(0),0).r;
	vec2 relative=vec2(p)+.5-(foot-vec2(0.,13.));
	float reach=1.-external;
	float radius=length(relative/vec2(43.,39.))/max(.001,reach);
	if (external>=.995 || radius>=1.) {
		COLOR=vec4(0.);
	} else {
		vec3 lit=texelFetch(lit_scene,p,0).rgb;
		float real_light=dot(lit,LUMA);
		vec3 tag=texelFetch(surfaces,p,0).rgb;
		float kind=surface_kind(tag);
		float value=dot(texelFetch(pigment,p,0).rgb,LUMA);
		ivec2 h=ivec2(1,0),v=ivec2(0,1);
		float a=dot(texelFetch(pigment,p-h,0).rgb,LUMA);
		float b=dot(texelFetch(pigment,p+h,0).rgb,LUMA);
		float c=dot(texelFetch(pigment,p-v,0).rgb,LUMA);
		float d=dot(texelFetch(pigment,p+v,0).rgb,LUMA);
		// Mortar and seams can have symmetric neighbours; a centred
		// difference would cancel the actual dark joint. Compare each
		// side to the centre, preserving its broken native contour.
		float contrast=max(max(abs(value-a),abs(value-b)),max(abs(value-c),abs(value-d)));
		float edge=smoothstep(.025,.19,contrast);
		float outline=float(surface_kind(texelFetch(surfaces,p-h,0).rgb)!=kind ||
			surface_kind(texelFetch(surfaces,p+h,0).rgb)!=kind ||
			surface_kind(texelFetch(surfaces,p-v,0).rgb)!=kind ||
			surface_kind(texelFetch(surfaces,p+v,0).rgb)!=kind);
		float hint=.012+value*.095+edge*.46;
		if (kind==1. || kind==2.) {
			// A chalk rim and internal clusters read as a figure, not
			// a white filled mannequin. No hue or fabricated emission.
			hint=max(hint,.76*outline+min(.38,value*.55)+edge*.18);
		} else if (kind==3. || kind==4.) {
			hint=max(hint,.83*outline+edge*.30+value*.14);
		}
		// Native attack signals remain readable, but cannot make the
		// otherwise unlit contact field switch to colored illumination.
		hint=max(hint,min(.90,real_light*1.6));
		float fade=1.-smoothstep(.54,1.,radius);
		vec2 cell=floor(vec2(p)+world_origin);
		// Fine grain in two-cell clusters rather than isolated confetti.
		float stipple=.63*grain(floor(cell*.5))+.37*grain(cell);
		float bit=step(stipple,clamp(hint*fade,0.,1.));
		// Native black and one muted grey; density, not intermediate
		// colors, suggests the contact field and fading boundary.
		COLOR=vec4(vec3(.64)*bit,1.);
		if (wary_eye_mask!=0 && tag.b>.575 && tag.b<.92) {
			int id=clamp(int(floor((tag.b-.585)/.027)),0,11);
			vec2 world=(vec2(p)+.5+world_origin)*2.;
			vec4 eyes=wary_eye_points[id];
			if ((wary_eye_mask & (1<<id))!=0 && (all(lessThan(abs(world-eyes.xy),vec2(.75))) || all(lessThan(abs(world-eyes.zw),vec2(.75)))) && lit.g>lit.r*2.7 && lit.g>lit.b*2.4 && lit.g>.07) COLOR=vec4(lit,1.);
		}
	}
}
