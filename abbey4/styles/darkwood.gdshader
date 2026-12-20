shader_type canvas_item;
render_mode unshaded;
#include "res://styles/base.gdshaderinc"

float root_line(vec2 p,float width) {
	vec2 cell=floor(p/vec2(57.,31.));
	float shift=hash21(cell);
	float x=mod(p.x,57.);
	float y=mod(p.y,31.)-15.+sin(x*.13+shift*12.)*4.+sin(x*.33)*1.5;
	float fork=abs(y+max(0.,x-20.)*.52);
	float taper=sin(x*.055)*width*(.4+shift);
	return (1.-smoothstep(.0,1.1,min(abs(y)-taper,fork-taper*.45)))*smoothstep(0.,6.,min(x,57.-x));
}

vec3 paint(SampleData s) {
	vec2 p=s.p;
	float damp=noise2(p/22.)*.53+noise2(p/6.)*.31+.16*s.grain;
	float v=s.field*(.47+.77*damp);
	vec3 wood=mix(vec3(.17,.24,.24),vec3(.72,.63,.46),smoothstep(.18,.75,v));
	if (s.foe || s.hero) {
		vec3 flesh=s.hero ? vec3(.73,.68,.57) : vec3(.46,.35,.29);
		return flesh*s.light*(.66+.23*s.light-.36*s.outline);
	}
	float roots=max(root_line(p,1.1),root_line(p.yx+vec2(19.,5.),.75));
	float moss=smoothstep(.35,.68,damp);
	wood*=1.-roots*(.24+.64*moss);
	wood=mix(wood,vec3(.34,.11,.08),s.stain*.85);
	return wood*v*(s.stone ? .64 : .93)+vec3(.042,.05,.05)*s.soft;
}

#include "res://styles/compose.gdshaderinc"
