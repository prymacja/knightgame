shader_type canvas_item;
render_mode unshaded;

uniform sampler2D illumination : filter_nearest, repeat_disable;
uniform float pulse_clock=0.;

void fragment() {
	float external=texelFetch(illumination,ivec2(0),0).r;
	float pulse=.5-.5*cos(TAU*pulse_clock/5.);
	// The exact physical exposure cell also controls contact vision.
	// At full illumination discard the cue completely, including its rim.
	float fade=external>=.995?0.:1.-smoothstep(.0,.995,external);
	COLOR.a*=fade*(.08+.70*pulse);
}
