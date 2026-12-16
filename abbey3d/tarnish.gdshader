shader_type canvas_item;
render_mode unshaded;
uniform float clock;
uniform float injury;
float grain(vec2 p) {
	return fract(52.982 * fract(dot(p,vec2(.06711056,.00583715))));
}
float bayer(vec2 v) {
	vec2 x = mod(v,2.);
	return 2.*mod(x.x+x.y,2.)+x.y;
}
void fragment(){
	vec2 size = vec2(480.,270.);
	vec2 px = 1./size;
	vec2 d = UV*2.-1.;
	float roll = exp(-abs(fract(UV.y+clock*.18)-.45)*130.);
	vec2 q = d*(1.+dot(d,d)*.012);
	vec2 uv = q*.5+.5+vec2(.0009*roll,0.);
	vec2 cell = floor(uv*size);
	vec2 u = (cell+.5)*px;
	vec3 c = texture(TEXTURE,u).rgb;
	vec3 l = texture(TEXTURE,u-vec2(px.x,0)).rgb;
	vec3 r = texture(TEXTURE,u+vec2(px.x,0)).rgb;
	vec3 glow = (l+r+texture(TEXTURE,u-vec2(0,px.y)).rgb+texture(TEXTURE,u+vec2(0,px.y)).rgb)*.25;
	c = mix(c,vec3(l.r,c.g,r.b),.115+.09*abs(d.x));
	c += max(glow-.24,vec3(0))*.28;
	c = c*vec3(1.03,1.04,.94)-.026;
	float edge = smoothstep(.33,1.32,length(d));
	c *= 1.-edge*mix(.81,.18,smoothstep(.35,.76,max(c.r,max(c.g,c.b))));
	c = mix(c,vec3(dot(c,vec3(.30,.59,.11))),.135);
	c = min(c,vec3(.7))+.22*(1.-exp(-max(vec3(0.),c-.7)/.22));
	c += injury*vec3(.39,.012,.0)*smoothstep(.31,1.1,length(d));
	float lum = dot(c,vec3(.30,.59,.11));
	float t = (bayer(cell)*4.+bayer(floor(cell/2.))+.5)/16.;
	float n = grain(cell+floor(clock*10.0))-.5;
	float dots = floor(max(0.,lum)*7.+t+n*.16)/7.;
	c = max(vec3(.006,.009,.008), c + (dots-lum)*.78);
	c *= .945+.055*cos(6.283185*uv.y*size.y);
	c += n*.022 + .026*roll;
	c *= 1.-smoothstep(.993,1.,max(abs(q.x),abs(q.y)));
	COLOR=vec4(c,1.);
}
