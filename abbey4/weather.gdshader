shader_type canvas_item;
render_mode unshaded;

// Bake one field for the level. R is lichen, G is silt and stains,
// B is exposed wet stone. A second coordinate offset separates relief
// from paving so dirt does not continue from floor to vertical surfaces.
uniform float seed;

float hash21(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float noise_at(vec2 p) {
	vec2 i=floor(p);
	vec2 t=fract(p);
	t=t*t*(3.-2.*t);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),t.x),
	           mix(hash21(i+vec2(0.,1.)),hash21(i+1.),t.x),t.y);
}

void fragment() {
	vec2 p=floor(FRAGCOORD.xy)+vec2(seed,seed*.39);
	float grit=hash21(p);
	float fleck=noise_at(p*.47);
	vec2 warp=vec2(noise_at(p*.045),noise_at(p*.051+37.))*11.;
	float broad=noise_at((p+warp)*.023);
	float patch=noise_at(p*vec2(.115,.16)+broad*2.);
	float pool=.52*broad+.28*patch+.14*fleck+.06*grit;
	float moss=smoothstep(.57,.74,pool+.13*(grit-.5));
	float earth=noise_at((p+warp)*vec2(.04,.085)+58.);
	float dirt=smoothstep(.46,.79,earth*.6+fleck*.2+patch*.12+grit*.08);
	float wet=smoothstep(.24,.63,.54*noise_at((p+warp)*.061-64.)+.30*patch+.16*fleck);
	COLOR=vec4(moss,dirt,wet,1.);
}
