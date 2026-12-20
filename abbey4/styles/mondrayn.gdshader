shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	float scrape=noise2(vec2(s.p.x*.44,(s.p.y+.55*s.p.x)*.094));
	float stain=noise2(s.p/25.)*.62+.38*scrape;
	float v=s.field*boards(s.p,6.)*(.72+.57*scrape);
	if (s.stone) v=s.soft*(.49+.45*scrape+.23*s.ridge);
	vec3 stain_tone=mix(vec3(.32,.23,.21),vec3(.50,.105,.069),smoothstep(.41,.76,stain));
	if (s.hero || s.foe) {
		stain_tone=s.foe ? vec3(.54,.30,.21) : vec3(.48,.35,.47);
		stain_tone=mix(stain_tone,vec3(.90,.77,.59),step(.74,s.edge)*step(.40,s.grain));
		v=s.light*(.73+.25*scrape-.49*s.outline);
	}
	return mix(stain_tone,vec3(.34,.048,.036),s.stain)*v;
}

#include "res://styles/compose.gdshaderinc"
