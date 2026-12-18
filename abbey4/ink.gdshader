shader_type canvas_item;

// Retain the ink contours while filtering high-frequency detail on the reduced sprites.
varying vec4 tint;
varying vec2 canvas_position;
uniform vec2 wall_viewer;
uniform bool materials = false;
uniform sampler2D skeleton : filter_linear, repeat_disable;

void vertex() {
	tint = COLOR;
	canvas_position = (MODEL_MATRIX * vec4(VERTEX, 0., 1.)).xy;
}

void fragment() {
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
	if (!materials && tint.r==0. && tint.g==1. && tint.b==1.) {
		float local = 1.-smoothstep(42., 118., distance(canvas_position, wall_viewer));
		COLOR = vec4(texel.rgb, texel.a*(1.-(1.-tint.a)*local));
	} else {
		COLOR = texel * tint;
	}
	if (materials && tint.b<.93 && TEXTURE_PIXEL_SIZE.x < 0.01) {
		COLOR.b = tint.b + texel.b * (tint.b > .575 ? .016 : .045);
		// Metadata identifies one receiver even on cutout edges.
		COLOR.a = step(0.42, giant ? texel.a : COLOR.a);
	}
}
