void fragment() {
	vec2 origin = TUBE_UV;
	vec2 f = origin-.5;
	vec2 uv = TUBE_CURVE ? f*(vec2(1.026,1.034)+f.yx*f.yx*.125)+.5 : origin;
	float line = floor(origin.y*720.);
	float phase = floor(TIME*24.);
	float jitter = fract(sin(dot(vec2(line,phase),vec2(17.91,31.12)))*4375.5)-.5;
	float tracking = pow(max(0.,cos(origin.y*6.28-TIME*.42)),32.);
	uv.x += jitter*(.0007+.0011*tracking);
	vec2 px = vec2(1./640.,1./360.);
	vec2 shift = vec2((.36+1.4*dot(f,f))*px.x,0.);
	vec3 c = texture(TUBE_TEXTURE,uv).rgb;
	c.r = mix(c.r,(texture(TUBE_TEXTURE,uv-shift).rgb).r,.56);
	c.b = mix(c.b,(texture(TUBE_TEXTURE,uv+shift).rgb).b,.48);
	vec3 haze = vec3(0.);
	for(int i=0;i<8;i++){
		float a = float(i)*.785398;
		vec2 v = vec2(cos(a),sin(a))*px;
		haze += (texture(TUBE_TEXTURE,uv+v*1.5).rgb)*.09;
		haze += (texture(TUBE_TEXTURE,uv+v*4.5).rgb)*.035;
	}
	vec3 trail = (texture(TUBE_TEXTURE,uv-vec2(4.*px.x,0.)).rgb);
	c = .88*c + .31*haze + trail*vec3(.092,.048,.03);
	c *= .92+.08*cos(6.28318*uv.y*180.);
	c += (vec3(.003,.003,.006)+jitter*.013+tracking*.006)*smoothstep(0.,.065,max(c.r,max(c.g,c.b)));
	vec2 box = abs(uv-.5)-vec2(.46,.43);
	float edge = length(max(box*vec2(1.7,1.),vec2(0.)))-.066;
	c *= 1.-smoothstep(-.012,0.,edge);
	COLOR = vec4(enabled ? c : texture(TUBE_TEXTURE,origin).rgb,1.);
}
