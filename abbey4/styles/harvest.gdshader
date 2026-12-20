shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	if (s.hero || s.foe) {
		float chalk=s.hero ? .82 : .48;
		float line=max(s.outline,step(.70,s.edge)*.58);
		return vec3(.91,.90,.86)*s.light*(.33+chalk*line);
	}
	float masonry=courses(s.p,vec2(12.,4.),.87);
	float ink=s.stone ? .26+.32*s.edge : masonry*.51;
	float speck=step(.86,s.grain)*.105;
	float v=s.field*(ink+speck)+.16*s.ridge*s.light;
	return mix(vec3(.94,.94,1.)*v,vec3(.39,.085,.09)*s.light,s.stain);
}

#include "res://styles/compose.gdshaderinc"
