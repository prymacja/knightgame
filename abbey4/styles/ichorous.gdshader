shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	if (s.hero || s.foe) {
		float rim=step(.49,s.edge)*s.outline;
		vec3 bone=s.hero ? vec3(.86,.78,.64) : vec3(.62,.085,.12);
		return bone*s.light*(.22+.60*rim+.38*max(0.,s.ridge));
	}
	float field=noise2(s.p/10.)+.17*noise2(s.p/3.);
	float vein=1.-smoothstep(.012,.065,abs(field-.54));
	float cord=step(.91,hash21(vec2(floor(s.p.x+sin(s.p.y*.35)),floor(s.p.y/18.))));
	float lip=smoothstep(.38,.84,s.edge);
	float tissue=max(s.stain,max(vein*.72,max(cord*field,lip)));
	vec3 growth=mix(vec3(.59,.045,.086),vec3(.39,.42,.14),smoothstep(.38,.59,field));
	vec3 blood=mix(growth,vec3(.89,.81,.56),step(.74,s.ridge)*step(.72,s.grain));
	float weight=s.stone ? 1.12 : .20+.34*step(.74,field);
	return (vec3(.093,.016,.034)+blood*tissue*weight)*s.light;
}

#include "res://styles/compose.gdshaderinc"
