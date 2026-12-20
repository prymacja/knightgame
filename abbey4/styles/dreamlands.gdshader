shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	float v=s.stone ? s.soft : s.field*courses(s.p,vec2(10.,6.),1.8);
	vec3 clay=mix(vec3(.32,.23,.23),vec3(.48,.25,.24),noise2(s.p/11.));
	float dots=step(.80,s.grain);
	if (s.hero || s.foe) {
		clay=mix(vec3(.41,.37,.37),vec3(.46,.69,.66),s.light);
		v=s.light*(.91-.58*s.outline);
	}
	float stipple=.86+.16*dots+.27*s.ridge;
	return clay*v*stipple+vec3(.08,.15,.15)*dots*s.edge*v;
}

#include "res://styles/compose.gdshaderinc"
