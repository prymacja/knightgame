shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	float wear=noise2(s.p/18.)*.56+noise2(s.p/4.)*.32+.12*s.grain;
	vec3 slate=mix(vec3(.175,.238,.32),vec3(.43,.48,.65),wear);
	float v=s.field*boards(s.p.yx,8.)*(.92+.40*wear);
	if (s.stone) v=s.soft*(.64+.24*s.ridge+.22*wear);
	if (s.hero || s.foe) {
		vec3 gear=s.hero ? vec3(.52,.56,.63) : vec3(.43,.31,.26);
		slate=mix(gear,vec3(.78,.60,.37),step(.80,s.light)*step(.62,s.edge));
		v=s.light*(.96-.70*s.outline);
	}
	return mix(slate,vec3(.43,.061,.092),s.stain)*v;
}

#include "res://styles/compose.gdshaderinc"
