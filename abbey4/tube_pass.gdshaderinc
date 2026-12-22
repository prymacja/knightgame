uniform float strength : hint_range(0.,1.) = 1.;
uniform bool menu_pass=false;
uniform float menu_wear=1.;
uniform float menu_dither=1.;

float paper_noise(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

// Stationary stippling belongs to the paper. Keep fine bright strokes
// intact while breaking up the broad, dark fills of panels and buttons.
vec3 printed_menu(vec3 c,vec2 origin,vec3 ghost) {
	vec2 cell=floor(origin*vec2(640.,360.));
	float ink=dot(c,vec3(.299,.587,.114));
	float grain=paper_noise(cell);
	float tooth=paper_noise(floor(cell/4.));
	float fleck=paper_noise(floor(cell/vec2(2.,1.)));
	float stain=paper_noise(floor(cell/vec2(22.,14.)+tooth*.6));
	float shadow=1.-smoothstep(.12,.45,ink);
	float stock=smoothstep(.008,.065,ink);
	float check=mod(cell.x+cell.y,2.);
	float wear=((grain-.5)*.054+(tooth-.5)*.026+(stain-.5)*.019
		+.055*step(.974,grain)-.048*step(.978,fleck))*(.72+.35*menu_wear);
	vec3 aged=c*vec3(1.,.992,.91)+vec3(.32,.43,.20)*.024*shadow*stock;
	aged+=vec3(wear)*shadow*stock;
	float step_size=mix(.025,.056,shadow);
	vec3 dots=floor(aged/step_size+.5+(check-.5)*.64+(grain-.5)*.51)*step_size;
	aged=mix(aged,dots,min(.32+menu_dither*.46,1.));
	aged+=max(ghost-c,vec3(0.))*vec3(.084,.057,.032);
	return max(vec3(0.),mix(c,aged,.48+.52*shadow));
}

void fragment() {
	vec2 origin = TUBE_UV;
	vec2 f = origin-.5;
	vec2 uv = origin;
	float line = floor(origin.y*720.);
	float phase = floor(TIME*24.);
	float jitter = fract(sin(dot(vec2(line,phase),vec2(17.91,31.12)))*4375.5)-.5;
	float tracking = pow(max(0.,cos(origin.y*6.28-TIME*.42)),32.);
	uv.x += strength*jitter*(.0007+.0011*tracking);
	vec2 px = vec2(1./640.,1./360.);
	vec2 shift = strength*vec2((.36+1.4*dot(f,f))*px.x,0.);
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
	vec3 result=mix(texture(TUBE_TEXTURE,origin).rgb,c,enabled ? strength : 0.);
	if (menu_pass) {
		vec3 bleed=texture(TUBE_TEXTURE,origin-vec2(px.x,0.)).rgb;
		result=printed_menu(result,origin,bleed);
	}
	COLOR=vec4(result,1.);
}
