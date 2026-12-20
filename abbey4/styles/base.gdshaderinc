// Read the lit scene and its matching material tags on the native grid.
uniform float span = .5;
uniform vec2 origin;
uniform sampler2D cues : filter_linear, repeat_disable;
uniform sampler2D surfaces : filter_nearest, repeat_disable;
uniform sampler2D pigment : filter_nearest, repeat_disable;
const vec3 LUMA = vec3(.299,.587,.114);
struct SampleData {
	vec2 p;
	vec3 rgb;
	float light;
	float soft;
	float field;
	float outline;
	float grain;
	float edge;
	float ridge;
	float stain;
	bool hero;
	bool foe;
	bool stone;
};
float hash21(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float noise2(vec2 p) {
	vec2 k=floor(p), t=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash21(k),hash21(k+vec2(1,0)),t.x),
		mix(hash21(k+vec2(0,1)),hash21(k+1.),t.x),t.y);
}
vec3 ramp(float t, vec3 a, vec3 b, vec3 c) {
	return mix(mix(a,b,clamp(t*2.,0.,1.)),c,clamp(t*2.-1.,0.,1.));
}
float bands(float v,float n,float bias) {
	return floor(clamp(v,0.,1.)*n+bias)/n;
}
float hatch(vec2 p,vec2 slope,float spacing) {
	return 1.-step(1.,mod(dot(p,slope),spacing));
}

// Staggered joints and worn edges, fixed to the arena floor.
float courses(vec2 p,vec2 size,float roughness) {
	p+=roughness*(noise2(p*.29)-.5);
	p.x+=size.x*hash21(vec2(floor(p.y/size.y),.5));
	vec2 tile=floor(p/size);
	vec2 local=mod(p,size);
	float joint=min(local.x,local.y);
	float stone=.78+.22*hash21(tile);
	return stone*(.36+.64*smoothstep(.15,1.15,joint))+.10*(1.-smoothstep(1.,2.,joint));
}
float boards(vec2 p,float width) {
	float row=floor(p.y/width);
	float offset=hash21(vec2(row,4.));
	float fiber=noise2(vec2(p.x*.051,p.y*1.14+offset));
	float plank=courses(p,vec2(57.,width),.67);
	return plank*(.68+.21*offset+.26*fiber);
}
