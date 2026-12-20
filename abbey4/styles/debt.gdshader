shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	float scan=.83+.17*mod(s.p.y,2.);
	float v=s.field*(.45+.26*s.grain);
	vec3 pigment_color=mix(vec3(.13,.105,.132),vec3(.28,.155,.095),s.edge);
	if (s.stone) v=s.soft*(.66+.22*s.ridge+.20*s.grain);
	if (s.hero || s.foe) {
		pigment_color=s.hero ? vec3(.35,.47,.47) : vec3(.51,.19,.22);
		v=bands(s.light,4.,s.grain*.51)*(.92-.68*s.outline);
	}
	return pigment_color*v*scan;
}

#include "res://styles/compose.gdshaderinc"
