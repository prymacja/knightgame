shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	float chip=noise2(s.p/3.)*.57+noise2(s.p/13.)*.43;
	float light=bands(s.soft*.77+.25*chip,5.,s.grain*.51);
	vec3 recess=vec3(.025,.01,.042);
	vec3 worn=mix(vec3(.23,.36,.33),vec3(.49,.41,.49),smoothstep(.28,.65,chip));
	if (s.stone) worn=mix(vec3(.17,.032,.17),vec3(.49,.29,.49),chip);
	vec3 slab=mix(recess,worn,light)*(.72+.31*s.ridge+.25*chip);
	if (s.foe || s.hero) {
		vec3 hue=s.foe ? vec3(.24,.43,.32) : vec3(.43,.45,.63);
		float shine=smoothstep(.72,.93,s.light);
		slab=mix(hue*s.light,vec3(.77,.74,.66),shine*.77);
		slab*=1.-.72*s.outline;
	}
	return mix(slab,vec3(.54,.035,.038),s.stain)*smoothstep(0.,.26,s.light);
}

#include "res://styles/compose.gdshaderinc"
