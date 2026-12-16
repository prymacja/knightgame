shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// Two orthographic cameras view this same mesh along one axis. The near
// camera records pigment, the distant camera records receiver data.
uniform float tag = 0.;
uniform vec2 visitor;
uniform int blocker = -1;
uniform float metal = 0.;
uniform float hurt = 0.;
uniform float intent = 0.;
uniform float opacity = 1.;
uniform vec3 dye = vec3(1.);
uniform bool floor_tiles = false;
uniform bool unpainted = false;
uniform sampler2D tiles : filter_nearest, repeat_disable;
varying vec3 pos;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	// Preserve the painted layering at the throne and under a cutaway.
	// Orthographic projection keeps the screen position unchanged.
	if (abs(tag-.4)<.01) MODELVIEW_MATRIX[3].z += 4.;
}
void fragment() {
	vec3 c = unpainted ? COLOR.rgb : pow(max(COLOR.rgb,vec3(0.)),vec3(0.45455));
	vec2 ground = vec2(pos.x*30.,pos.z*21.213203);
	vec2 projected = vec2(ground.x,ground.y-pos.y*21.213203);
	if (abs(tag-.51)<.01 && visitor.y<ground.y+12.) {
		float hole=1.-smoothstep(46.,108.,length(projected-visitor+vec2(0.,28.)));
		float stipple=fract(dot(floor(projected*.5),vec2(.375,.5625)));
		if(stipple<hole*.93 || hole>.99) discard;
	}
	if (floor_tiles) {
		c = texture(tiles, (ground+vec2(0.,2000.))/vec2(1728.,2600.)).rgb;
	}
	if (opacity<.999 && blocker>=0) {
		// Blend toward the flagstone beneath the projected course. The
		// receiver remains solid, preventing pinholes in its cast shadow.
		vec3 beneath = texture(tiles,(projected+vec2(0.,2000.))/vec2(1728.,2600.)).rgb;
		c = mix(beneath*.56,c,opacity);
	}
	float value = dot(c,vec3(.3,.59,.11));
	if (abs(tag-.4)<.01 && c.r>c.g*1.6) c *= vec3(.73,.65,.76);
	vec3 normal = FRONT_FACING ? NORMAL : -NORMAL;
	float relief = .44+.66*max(0.,dot(normal,normalize(vec3(-.45,.64,.65))));
	float edge = 1.-abs(dot(normal,VIEW));
	if (floor_tiles || unpainted) relief=1.;
	float glint = metal*smoothstep(.22,.62,c.g);
	if (CAMERA_POSITION_WORLD.y > 60.) {
		// Encode the same channel layout as the painted version.
		if(blocker>=0) {
			float relief_mask = blocker>=15 ? 1. : smoothstep(.105,.21,dot(COLOR.rgb,vec3(.3,.59,.11)));
			ALBEDO = vec3(clamp(pos.y*.21213203,0.,1.),float(blocker+1)/32.,.94+.06*relief_mask);
		} else {
			ALBEDO=vec3(.08+glint*.76+value*.09,.24+glint*.55,tag);
		}
	} else {
		ALBEDO = c*dye*relief*(1.-edge*edge*.39);
		ALBEDO *= vec3(1.+intent*.75,1.-intent*.37,1.-intent*.34);
		ALBEDO += vec3(.6,.32,.23)*hurt;
	}
}
