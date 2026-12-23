// Only heraldic paint is sampled at two texels per axis. The regular
// material pass owns exposure, occlusion and metallic highlights.
uniform bool crest_visible=false;
uniform vec2 crest_top;
uniform sampler2D crest_detail : filter_nearest, repeat_disable;
uniform sampler2D crest_surface : filter_nearest, repeat_disable;
uniform sampler2D crest_sweep_mask : filter_nearest, repeat_disable;
uniform sampler2D crest_sweep_ink : filter_nearest, repeat_disable;
uniform float crest_sweep_alpha=0.;

vec3 heraldry(vec3 lit,vec2 pos) {
	vec2 local=pos-crest_top;
	if (!crest_visible || any(lessThan(local,vec2(0.))) || any(greaterThanEqual(local,vec2(144.,162.)))) return lit;
	ivec2 fine=ivec2(floor(local*2.));
	vec4 pigment_sample=texelFetch(crest_detail,fine,0);
	if (pigment_sample.a<.5) return lit;
	float tag=texelFetch(crest_surface,ivec2(pos),0).b;
	if (tag<.375 || tag>.475) return lit;
	ivec2 b=ivec2(floor(local))*2;
	vec3 mean=.25*(texelFetch(crest_detail,b,0).rgb+texelFetch(crest_detail,b+ivec2(1,0),0).rgb
		+texelFetch(crest_detail,b+ivec2(0,1),0).rgb+texelFetch(crest_detail,b+ivec2(1,1),0).rgb);
	// Crest details are below the same foreground ribbon as the native
	// shield. Modulate only the high-resolution correction, not the
	// underlying glow; partial sweep opacity still shows faint paint.
	float covered=0.;
	if (crest_sweep_alpha>0.) {
		ivec2 cell=ivec2(floor(local));
		covered=texelFetch(crest_sweep_mask,cell,0).r*crest_sweep_alpha
			*smoothstep(.13,.83,texelFetch(crest_sweep_ink,cell,0).a);
	}
	return mix(lit*(pigment_sample.rgb+.035)/(mean+.035),lit,covered);
}
