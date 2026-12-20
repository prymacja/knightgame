shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	float light=s.stone ? s.soft*.75 : s.field;
	float value=light*(.34+.20*s.ridge);
	float dot_mask=step(.73,s.grain);
	value+=dot_mask*.135*light;
	if (s.foe || s.hero) {
		value=s.light*(.53+.22*s.ridge+.25*dot_mask);
		value*=1.-.78*s.outline;
	}
	return vec3(.035,.83,.37)*bands(value,10.,s.grain*.65)*smoothstep(.0,.21,s.light);
}

#include "res://styles/compose.gdshaderinc"
