shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

vec3 paint(SampleData s) {
	vec2 p=s.p+vec2(.65,-.65)*noise2(s.p*.33);
	// Concentric courses of setts laid in shallow fans.
	vec2 local=mod(p,36.)-vec2(18.,37.);
	float radius=length(local);
	float arc=atan(local.x,-local.y);
	float ring=floor(radius/4.);
	vec2 joint=fract(vec2(arc*max(2.,ring*.69)+ring*.5,radius*.25));
	float mortar=smoothstep(.02,.23,min(joint.x,joint.y));
	float dust=noise2(s.p/8.)*.26+s.grain*.13;
	float v=s.field*(.56+.31*mortar+dust);
	vec3 paper=vec3(.66,.59,.49);
	if (s.stone) v=s.soft*(.57+.26*s.ridge+dust);
	if (s.foe || s.hero) {
		paper=s.foe ? vec3(.58,.47,.41) : vec3(.84,.78,.64);
		float ink=hatch(s.p,vec2(1.,-1.),4.)*.18;
		v=s.light*(.91-.63*s.outline-ink);
	}
	return mix(paper,vec3(.35,.095,.08),s.stain)*v;
}

#include "res://styles/compose.gdshaderinc"
