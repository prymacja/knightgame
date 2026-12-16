shader_type canvas_item;
render_mode unshaded;
uniform vec2 camera;
uniform vec2 player;
uniform vec4 walls[15];
uniform vec3 rocks[11];
uniform float cover[26];
uniform vec2 fire;
uniform float clock;
uniform float injury;
uniform float flash;
uniform float parry;
uniform vec2 figures[12];
uniform vec2 regent;
uniform vec4 limbs[18];
uniform float widths[18];
uniform vec3 wick = vec3(0.,0.,1.);
uniform vec2 eruption;
uniform float eruption_time;
uniform sampler2D material_map : filter_nearest, repeat_disable;
uniform float specular_strength : hint_range(0.0,2.0) = 1.0;
const vec3 LUMA = vec3(.299,.587,.114);

// Intersect the actual ground footprints. Only the surface receiving
// the light can skip its own blocker. Heights project back onto the floor.
bool crosses(vec4 box, vec2 src, vec2 inv) {
	vec2 a=(box.xy-src)*inv;
	vec2 b=(box.zw-src)*inv;
	vec2 lo=min(a,b), hi=max(a,b);
	return max(max(lo.x,lo.y),0.) < min(min(hi.x,hi.y),1.);
}

float segment2(vec2 point,vec2 a,vec2 b) {
	vec2 v=b-a;
	vec2 offset=point-a;
	offset-=v*clamp(dot(offset,v)/max(dot(v,v),.001),0.,1.);
	return dot(offset,offset);
}

float visible(vec2 src, vec2 target, int owner) {
	vec2 ray = target-src;
	vec2 inv = 1.0 / mix(ray,vec2(.0001),lessThan(abs(ray),vec2(.0001)));
	float len2 = max(dot(ray,ray),0.01);
	if(owner!=30 && src.y< -600. && target.y< -850.) {
		vec2 a=src-regent, b=target-regent;
		for(int j=0;j<18;j++){
			vec2 c=limbs[j].xy, e=limbs[j].zw;
			float r2=widths[j]*widths[j];
			if(min(segment2(c,a,b),segment2(e,a,b))<r2 ||
			   segment2(b,c,e)<r2) return 0.;
			// A ray can also cross the middle of a long bone.
			vec2 side=vec2(-ray.y,ray.x);
			vec2 normal=vec2(c.y-e.y,e.x-c.x);
			if(dot(c-a,side)*dot(e-a,side)<0. && dot(a-c,normal)*dot(b-c,normal)<0.) return 0.;
		}
	}
	for (int i=0;i<15;i++) {
		if (i!=owner && crosses(walls[i],src,inv)) return 0.;
		}
	for(int i=0;i<11;i++) {
		vec3 rock = rocks[i];
		vec2 v = rock.xy-src;
		float t = clamp(dot(v,ray)/len2,0.,1.);
		if (i+15!=owner && length(v-ray*t)<rock.z) return 0.;
	}
	return 1.0;
}

// Fine relief is independent of the height used for shadow projection.
float depth_at(vec2 uv, vec3 center, bool rock) {
	vec3 adjacent = texture(material_map,uv).rgb;
	if (adjacent.b<.93 || abs(adjacent.g-center.g)>.01) adjacent=center;
	return rock ? adjacent.r*12. : (adjacent.b-.94)/.06;
}

float shine(vec3 n,vec2 to_light,float gloss,float ior) {
	vec3 l=normalize(vec3(to_light,71.));
	vec3 view=normalize(vec3(0.,.26,.96));
	vec3 half_dir=normalize(l+view);
	float f0=(ior-1.)/(ior+1.);
	f0*=f0;
	float fresnel=f0+(1.-f0)*pow(1.-clamp(dot(view,half_dir),0.,1.),5.);
	float ndh=clamp(dot(n,half_dir),0.,1.);
	float lobe=mix(pow(ndh,8.),pow(ndh,mix(14.,55.,gloss)),.64);
	return max(dot(n,l),0.)*lobe*fresnel*18.;
}

float bayer(vec2 p) {
	vec2 b = mod(floor(p),2.);
	return 2.*mod(b.x+b.y,2.)+b.y;
}

void fragment() {
	vec2 RES = 1./TEXTURE_PIXEL_SIZE;
	vec2 px = floor(UV*RES);
	vec2 uv = (px+.5)/RES;
	vec2 world = camera+px*2.+1.;
	vec3 paper = texture(TEXTURE,uv).rgb;
	vec3 mat = texture(material_map,uv).rgb;
	vec2 h = vec2(TEXTURE_PIXEL_SIZE.x,0.), v = vec2(0.,TEXTURE_PIXEL_SIZE.y);
	vec3 dx = texture(TEXTURE,uv-h).rgb-texture(TEXTURE,uv+h).rgb;
	vec3 dy = texture(TEXTURE,uv-v).rgb-texture(TEXTURE,uv+v).rgb;
	vec3 n = normalize(vec3(clamp(vec2(dot(dx,LUMA),dot(dy,LUMA))*1.65,vec2(-1.),vec2(1.)),1.));
	vec2 receiver=world;
	int owner=-1;
	bool stone=mat.b>.93;
	float value=dot(paper,LUMA);
	float ior=mix(1.34,1.62,mat.r);
	float recess=1.;
	bool hero=mat.b>.375 && mat.b<.475;
	bool bones=mat.b>.475 && mat.b<.575;
	bool actor=mat.b>.575 && mat.b<.92;
	if (stone) {
		receiver.y += mat.r*100.;
		owner=int(round(mat.g*32.))-1;
		bool rock=owner>=15;
		vec2 slope=vec2(depth_at(uv-h,mat,rock)-depth_at(uv+h,mat,rock),
		                depth_at(uv-v,mat,rock)-depth_at(uv+v,mat,rock));
		vec2 bevel=vec2(dot(dx,LUMA),dot(dy,LUMA));
		float face=rock ? smoothstep(.075,.17,value) : smoothstep(.942,.984,mat.b);
		float mask=cover[clamp(owner,0,25)];
		recess=mix(1.,mix(.57,1.,face),mask);
		float facet=(value-.26)*.34;
		n=normalize(vec3(clamp(slope*(rock?.95:.33)+bevel*.34,vec2(-.65),vec2(.65))
		                 +vec2(facet,.07-facet),1.));
		// The wet sample from the material comparison, with recessed mortar.
		ior=1.82;
		mat=vec3(mix(.012,.94,face)*mask,.8,0.);
	} else if (bones) {
		owner=30;
		receiver.y=clamp(world.y+24.,regent.y-45.,regent.y+122.);
	} else if (actor) {
		int id=clamp(int(floor((mat.b-.585)/.027)),0,11);
		receiver=figures[id];
		mat.b=clamp((mat.b-.59-float(id)*.027)/.016,0.,1.);
	} else if (hero) {
		receiver=player;
	} else {
		// Floor cracks stay matte. The runner absorbs light, stone carries
		// a softer reflection broken up by the edges of the flagstones.
		float paving=smoothstep(.115,.23,value)*(1.-smoothstep(.035,.13,paper.r-paper.g));
		mat.r=mix(.012,.94,paving);
		mat.g=.80;
		ior=1.82;
		n=normalize(vec3(n.xy*.54+vec2(.0,.11),1.));
	}
	if (hero || bones) mat.b=clamp(fract((mat.b+.012)*10.)*2.-.24,0.,1.);
	// Keep the falloff, penumbra, highlights and blocker rays coupled
	// to one moving flame. Deep occlusion remains black at any intensity.
	vec2 source=player+wick.xy;
	vec2 delta=world-source+vec2(0.,24.);
	if(bones && world.y<regent.y) {
		// Project the upright torso onto the floor before attenuating.
		float front=smoothstep(-96.,18.,source.y-regent.y);
		delta.y=mix(delta.y,regent.y-source.y+24.+(world.y-regent.y)*.24,front);
	}
	float d=length(delta);
	float radius=267.*(1.+(wick.z-1.)*.68);
	float halo=1.-smoothstep(0.,radius,d);
	float sight=hero ? 1. : 0.;
	if(!hero && (halo>0. || eruption_time>0.)) {
		vec2 ray=receiver-source;
		vec2 side=vec2(-ray.y,ray.x)/max(1.,length(ray))*(1.9+3.*(wick.z-1.));
		sight=.54*visible(source,receiver,owner)
		     +.23*visible(source+side,receiver,owner)
		     +.23*visible(source-side,receiver,owner);
	}
	float beam=sight*wick.z*(.65*halo*halo+.67*halo);
	float flicker = .91+.08*sin(clock*7.)+.045*sin(clock*15.);
	vec2 coal = world-fire+vec2(0.,34.);
	float fd = length(coal);
	float flame = fd<123. ? pow(1.-smoothstep(0.,123.,fd),2.)*flicker*visible(fire,receiver,owner) : 0.;
	vec3 firelight = vec3(1.42,.51,.127);
	float bounce = smoothstep(0.,.3,beam+flame);
	vec3 lantern = mix(vec3(1.22,.81,.45),vec3(.92,.83,.66),smoothstep(68.,220.,d));
	vec3 light = vec3(.026,.076,.085)*bounce+lantern*beam+firelight*flame;
	if (bones) light += vec3(.0,.115,.087)*bounce;
	light += sight*(1.-smoothstep(16.,104.,d))*(flash*vec3(.7,.57,.34)+parry*vec3(.47,.81,1.1));
	light += vec3(2.4,.36,.11)*eruption_time*3.*(1.-smoothstep(14.,72.,length(world-eruption)))*sight;
	vec3 gloss = shine(n,-delta,mat.g,ior)*beam*vec3(1.08,.72,.39)
	           + shine(n,-coal,mat.g,ior)*flame*firelight;
	gloss *= mix(vec3(1.),vec3(1.,.72,.33),mat.b)*mat.r*specular_strength;
	// Keep the reflected flame below the brightest sword and armour
	// tones even where the entire flagstone faces the lantern.
	if (!stone && !hero && !bones && !actor) {
		gloss *= .66/(1.+2.7*dot(gloss,LUMA));
	}
	vec3 dye = paper/max(.07,value);
	vec3 ink = floor(value*7.+.4)/7.*clamp(dye,vec3(.18),vec3(2.1));
	vec3 c = ink*light*recess + gloss + flame*vec3(.12,.03,.004);
	c = max(vec3(0.),c*1.24-.028);
	c /= 1.+.38*c;
	float edge = smoothstep(.25,.68,length((uv-.5)*vec2(.96,1.1)));
	c *= 1.-edge*.8;
	c += vec3(.43,.025,.008)*injury*(edge+.12);
	vec2 q = floor(world*.5);
	float threshold = (bayer(q)*4.+bayer(floor(q*.5))+.5)/16.;
	float lum = dot(c,LUMA);
	float band = floor(sqrt(lum)*9.+threshold)/9.;
	vec3 out_ink = c/max(lum,.012)*band*band;
	COLOR = vec4(out_ink,1.);
}
