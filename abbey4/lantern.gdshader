shader_type canvas_item;
render_mode unshaded;
uniform vec2 camera;
uniform float span=.5;
uniform float brightness=1.;
uniform float carried_torch = 1.;
uniform float global_light = 0.;
uniform bool show_exit_path = false;
uniform bool highlight_enemies = false;
uniform float face_exposure[15];
uniform float wall_height = 56.;
uniform bool local_wall_cover = false;
uniform int fixture_count = 0;
// Surface-space flame center, radius, and projected height above the foot.
uniform vec4 fixtures[8];
// Ground projection for blocker rays and the source boulder ID, if any.
uniform vec3 fixture_grounds[8];
uniform float saturation=1.;
uniform float wear=1.;
uniform sampler2D trail_sheet : filter_nearest, repeat_disable;
uniform vec4 trail_rect;
uniform vec4 trail_turn;
uniform bool over_boot=false;
uniform float dithering=1.;
uniform vec2 trail_origin;
uniform float trail_alpha=0.;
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
uniform int normal_sheets;
uniform vec2 regent;
uniform float bone_opacity = 1.;
uniform vec3 wick = vec3(0.,0.,1.);
uniform vec2 eruption;
uniform float eruption_time;
uniform sampler2D weather_map : filter_nearest, repeat_enable;
uniform sampler2D flagstones : filter_nearest, repeat_disable;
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

// Signed separation of the light segment and the blocker on the box axes
// and the segment normal. Positive gaps miss the footprint. A continuous
// penumbra around zero avoids separate bands from individual binary rays.
float wall_visibility(vec2 src, vec2 target, int owner) {
	vec2 ray=target-src;
	float ray_length=max(length(ray),.01);
	vec2 axis=ray/ray_length;
	vec2 side=vec2(-axis.y,axis.x);
	vec2 lo=min(src,target), hi=max(src,target);
	float visibility=1.;
	for(int i=0;i<15;i++) {
		if(i==owner) continue;
		vec4 box=walls[i];
		vec2 center=(box.xy+box.zw)*.5;
		vec2 half_size=(box.zw-box.xy)*.5;
		float gap=max(max(box.x-hi.x,lo.x-box.z),max(box.y-hi.y,lo.y-box.w));
		gap=max(gap,abs(dot(center-src,side))-dot(half_size,abs(side)));
		float along=max(8.,dot(center-src,axis)-dot(half_size,abs(axis)));
		float penumbra=clamp(2.+5.*(ray_length-along)/along,2.,24.);
		// Close flush joints before feathering the lit side of the silhouette.
		visibility=min(visibility,smoothstep(.25,penumbra+.25,gap));
		if(visibility<=0.) return 0.;
	}
	return visibility;
}

float soft_visibility(vec2 src, vec2 target, int owner, int source_support) {
	float visibility=wall_visibility(src,target,owner);
	if (visibility<=0.) return 0.;
	vec2 ray=target-src;
	float ray_length=max(length(ray),.01);
	vec2 axis=ray/ray_length;
	for(int i=0;i<11;i++) {
		vec3 rock=rocks[i];
		if(i+15==owner || i+15==source_support || rock.z<=0.) continue;
		float along=clamp(dot(rock.xy-src,axis),0.,ray_length);
		float gap=distance(src+axis*along,rock.xy)-rock.z;
		float penumbra=clamp(2.+5.*(ray_length-along)/max(8.,along),2.,24.);
		visibility=min(visibility,smoothstep(-penumbra,penumbra,gap));
	}
	return visibility;
}

float visible(vec2 src, vec2 target, int owner) {
	if (local_wall_cover) return soft_visibility(src,target,owner,-1);
	// Visible brick faces point south. Skip self-intersection only from
	// that half-space. A grazing light cannot illuminate the far corner.
	if (!local_wall_cover && owner>=0 && owner<15 && src.y<=walls[owner].w) return 0.;
	vec2 ray = target-src;
	vec2 inv = 1.0 / mix(ray,vec2(.0001),lessThan(abs(ray),vec2(.0001)));
	float len2 = max(dot(ray,ray),0.01);
	// The lamp is above the fingers and bottom ribs. They cast short
	// contact shadows in the pigment pass, not full-height wall shadows.
	if(src.y< -460. && target.y< -460.) return 1.;
	for (int i=0;i<15;i++) {
		if (i!=owner && crosses(walls[i],src,inv)) return 0.;
	}
	for(int i=0;i<11;i++) {
		vec3 rock = rocks[i];
		vec2 v = rock.xy-src;
		float t = clamp(dot(v,ray)/len2,0.,1.);
		// The chipped silhouette can end just inside the collision circle.
		// Permit light to reach exposed paving on the near side.
		if (i+15!=owner && t<1. && length(v-ray*t)<rock.z) return 0.;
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

float light_falloff(float distance_to_lamp, float radius) {
	return mix(1.-smoothstep(0.,radius,distance_to_lamp),
		1.-smoothstep(0.,radius*1.23,distance_to_lamp),.42);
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
	// Far zoom shows more black pixels. Skip their relief, visibility
	// samples and specular work without discarding the injury overlay.
	vec2 lamp_gap=world-player+vec2(0.,24.);
	vec2 bone_gap=world-regent;
	bool near_bones=abs(bone_gap.x)<350. && bone_gap.y> -565. && bone_gap.y<138.;
	bool near_fixture = false;
	for (int i=0; i<fixture_count; i++) {
		near_fixture = near_fixture || distance(world,fixtures[i].xy)<fixtures[i].z+64.;
	}
	if (global_light<=0. && !highlight_enemies && !show_exit_path && !near_fixture && !near_bones && dot(lamp_gap,lamp_gap)>420.*420. && distance(world,fire)>180.
			&& injury<=0. && eruption_time<=0.) {
		COLOR=vec4(0.,0.,0.,1.);
	} else {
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
	bool ceiling=false;
	vec2 wall_edge=vec2(0.);
	float water=0.;
	float blood=0.;
	float cutaway=0.;
	vec3 shape=vec3(0.,0.,1.);
	float height=0.;
	bool hero=mat.b>.375 && mat.b<.475;
	bool bones=mat.b>.475 && mat.b<.575;
	bool actor=mat.b>.575 && mat.b<.92;
	bool prop=mat.b>.207 && mat.b<.224;
	bool fixture_flame=mat.b>.265 && mat.b<.278;
	bool route=show_exit_path && mat.b>.345 && mat.b<.367;
	if (stone) {
		owner=int(round(mat.g*32.))-1;
		bool rock=owner>=15;
		ceiling=!rock && mat.r>.98;
		// Side rims are tagged above the highest front-face height.
		if (local_wall_cover && !rock && mat.r>.89 && !ceiling) {
			wall_edge=mat.r<.915 ? vec2(0.,-1.) : vec2(mat.r<.945 ? -1. : 1.,0.);
		}
		vec2 slope=vec2(depth_at(uv-h,mat,rock)-depth_at(uv+h,mat,rock),
		                depth_at(uv-v,mat,rock)-depth_at(uv+v,mat,rock));
		vec2 bevel=vec2(dot(dx,LUMA),dot(dy,LUMA));
		float face=rock ? smoothstep(.075,.17,value) : smoothstep(.942,.984,mat.b);
		float mask=cover[clamp(owner,0,25)];
		if (!rock) {
			cutaway=1.-mask;
			if (local_wall_cover) {
				cutaway*=1.-smoothstep(42.,118.,length(lamp_gap));
				mask=1.-cutaway;
			}
			// End the ray just outside the face instead of rounding
			// an encoded height into the neighbouring wall.
			vec4 wall=walls[owner];
			receiver.y=wall.w+.25;
			if (wall_edge.x!=0.) {
				receiver.x=wall_edge.x<0. ? wall.x-.25 : wall.z+.25;
				receiver.y=clamp(world.y+wall_height,wall.y,wall.w);
			} else if (wall_edge.y<0.) {
				receiver.y=wall.y-.25;
			}
			if (!local_wall_cover && cutaway>.001) receiver=mix(receiver,player,cutaway);
		}
		recess=mix(1.,mix(.57,1.,face),mask);
		float facet=(value-.26)*.34;
		n=normalize(vec3(clamp(slope*(rock?.95:.33)+bevel*.34,vec2(-.65),vec2(.65))
		                 +vec2(facet,.07-facet),1.));
		if (rock) {
			vec3 b=rocks[clamp(owner-15,0,10)];
			vec2 local=(world-b.xy+vec2(0.,b.z*.21))/(b.z*vec2(1.,1.12));
			float dome=sqrt(max(0.,1.-dot(local,local)));
			shape=normalize(vec3(local,max(.09,dome))+.44*vec3(slope,0.));
			height=b.z*(.25+.82*dome);
			receiver=b.xy+local*b.z;
			n=shape;
		} else {
			height=wall_edge!=vec2(0.) ? receiver.y-world.y : mat.r*max(100.,wall_height+16.);
			shape=normalize(vec3(n.x*.72,-n.y*.72,1.));
			n=shape;
		}
		// The wet sample from the material comparison, with recessed mortar.
		ior=1.82;
		mat=vec3(mix(.012,.94,face)*mask*mask,.8,0.);
	} else if (bones) {
		owner=30;
		receiver.y=clamp(world.y+24.,regent.y-45.,regent.y+122.);
	} else if (actor) {
		int id=clamp(int(floor((mat.b-.585)/.027)),0,11);
		receiver=figures[id];
		vec2 body=(world-receiver+vec2(0.,22.))/vec2(22.,31.);
		shape=normalize(vec3(body*.8+n.xy*.35,.7));
		height=clamp(receiver.y-world.y,0.,64.);
		mat.b=clamp((mat.b-.59-float(id)*.027)/.016,0.,1.);
		if ((normal_sheets & (1<<id))!=0) {
			// Two channels store the actual per-pose camera-space normal.
			// Rotate it back to the ground plane of the baking camera.
			vec2 xy=mat.rg*2.-1.;
			float z=sqrt(max(0.,1.-dot(xy,xy)));
			shape=normalize(vec3(xy.x,(z-xy.y)*.7071,(z+xy.y)*.7071));
			n=shape;
			mat.r=mix(.12,.31,mat.b);
			mat.g=.61;
			ior=1.46;
		}
	} else if (hero) {
		receiver=player;
		shape=normalize(vec3((world-player+vec2(0.,36.))/vec2(21.,40.)+n.xy*.25,.8));
		height=clamp(player.y-world.y,0.,70.);
	} else if (prop || fixture_flame) {
		owner=int(round(mat.g*32.))-1;
		height=mat.r*100.;
		receiver.y=(owner>=0 && owner<15) ? walls[owner].w+12. : world.y+height;
		shape=normalize(vec3(n.xy*.65,1.));
		mat=vec3(.18,.48,0.);
		ior=1.48;
	} else if (mat.b>.295 && mat.b<.34) {
		blood=mat.r;
		n=normalize(vec3(.02,-.13+(mat.g-.5)*.54,1.));
		mat=vec3(.42,.96,0.);
		ior=1.36;
	} else {
		// The static map uses the same world origin and texels as the paving.
		// One plane per stone. Surface wear, joints and inlays break the sheen.
		vec3 slab=texture(flagstones,(world+vec2(0.,2000.))/vec2(1728.,2600.)).rgb;
		float face=smoothstep(.108,.175,value)*(1.-smoothstep(.028,.073,paper.r-paper.g));
		float polish=slab.b*face;
		if (slab.r<.1 && slab.b>.55 && paper.r<=paper.g && value>.10) {
			water=slab.b;
		}
		mat=vec3(.94*polish,.80,0.);
		ior=1.82;
		vec2 tilt=(slab.rg-.5)*vec2(.43,.29);
		n=normalize(vec3(tilt+vec2(.0,-.17),1.));
		if (water>0.) {
			n=normalize(vec3(0.,-.14+(slab.g-.5)*.84,1.));
			mat=vec3(1.,.98,0.);
			ior=1.33;
		}
	}
	// Keep pigment, roughness and reflectance registered to the same
	// baked weather field. Leave cloth, blood, actors and mortar alone.
	vec2 wear_uv=(world+vec2(128.,2048.))/vec2(2048.,3072.);
	float amount=wear;
	vec3 coating=texture(weather_map,wear_uv+(stone ? vec2(.37,.21) : vec2(0.))).rgb;
	float substrate=stone ? float(!ceiling)*smoothstep(.078,.167,value)*(1.-cutaway) :
		smoothstep(.04,.26,mat.r)*(1.-smoothstep(.025,.07,paper.r-paper.g));
	if (amount>0. && water==0. && blood==0. && !hero && !actor && !bones && !prop && !fixture_flame && substrate>.0) {
		float green=smoothstep(.027,.064,paper.g-paper.r);
		float moss=max(green*min(1.,amount),smoothstep(.35,.8,coating.r*amount))*substrate;
		float silt=clamp(coating.g*amount,0.,1.)*substrate;
		float dust=max(moss,silt);
		paper=mix(paper,paper*vec3(.58,.47,.36),silt);
		paper=mix(paper,vec3(.115,.166,.081)+coating.b*vec3(.082,.08,.028),moss);
		value=dot(paper,LUMA);
		float finish=mix(.22,1.08,coating.b)*(1.-smoothstep(.10,.78,dust));
		mat.r*=finish;
		mat.g=mix(.28,.91,coating.b)*(1.-.72*dust);
		ior=mix(1.32,1.85,clamp(finish,0.,1.));
	}
	if (hero || bones) mat.b=clamp(fract((mat.b+.012)*10.)*2.-.24,0.,1.);
	// Keep the falloff, penumbra, highlights and blocker rays coupled
	// to one moving flame. Deep occlusion remains black at any intensity.
	vec2 source=player+wick.xy;
	vec2 delta=world-source+vec2(0.,24.);
	if(bones && world.y<regent.y) {
		// Project the upright torso onto the floor before attenuating.
		float front=smoothstep(-96.,18.,source.y-regent.y);
		delta.y=mix(delta.y,regent.y-source.y+24.+(world.y-regent.y)*.24,front*bone_opacity);
	}
	bool wall_face=stone && owner>=0 && owner<15 && !ceiling;
	// Floor and masonry share a point light in ground space. At the
	// foot of a wall the distance agrees with the neighbouring paving.
	vec3 lamp_ray=vec3(source.x-receiver.x,39.-height,source.y-receiver.y);
	vec3 wall_fire=vec3(fire.x-receiver.x,39.-height,fire.y-receiver.y);
	float d=(local_wall_cover || wall_face) ? length(lamp_ray) : length(delta);
	float radius=mix(94.,267.,carried_torch)*(1.+(wick.z-1.)*.68);
	if (local_wall_cover) radius=length(vec2(radius,39.));
	float halo=light_falloff(d,radius);
	float sight=hero ? 1. : 0.;
	// A thrust can project through a thin wall. Reject blade fragments
	// that have emerged on the far side of the solid footprint.
	if (hero && dot(lamp_gap,lamp_gap)>32.*32.) {
		vec2 ray=world+vec2(0.,24.)-player;
		vec2 inv=1./mix(ray,vec2(.0001),lessThan(abs(ray),vec2(.0001)));
		for (int i=0;i<15;i++) {
			if (player.y<walls[i].w && crosses(walls[i],player,inv)) sight=0.;
		}
	}
	if(!hero && (halo>0. || eruption_time>0.)) {
		vec2 ray=receiver-source;
		// Seven weighted samples across a finite flame. The penumbra
		// broadens beyond the blocker and stays tight at its foot.
		vec2 side=vec2(-ray.y,ray.x)/max(1.,length(ray))*((local_wall_cover?4.6:2.45)+.65*(wick.z-1.));
		sight=(local_wall_cover?1.:.22)*visible(source,receiver,owner);
		for(int j=1;j<=3 && !local_wall_cover;j++) {
			vec2 off=side*float(j);
			float weight=j==1?.19:(j==2?.13:.07);
			sight+=weight*(visible(source+off,receiver,owner)+visible(source-off,receiver,owner));
		}
	}
	if (wall_face) {
		float normal_distance=source.y-walls[owner].w;
		// Full exposure begins at the closest legal standing position.
		sight*=wall_edge!=vec2(0.) ? smoothstep(0.,14.,dot(wall_edge,lamp_ray.xz))
			: (local_wall_cover ? face_exposure[owner] : smoothstep(0.,3.,normal_distance));
	}
	float wick_power=mix(.38,1.,carried_torch)*wick.z;
	float beam=sight*wick_power*(.65*halo*halo+.67*halo);
	float ground_beam=0.;
	if (local_wall_cover && cutaway>0.) {
		// Light the exposed layer at its ground position with the same
		// falloff as the surrounding floor, before mixing the two layers.
		float ground_halo=light_falloff(length(vec3(source-world,39.)),radius);
		ground_beam=visible(source,world,-1)*wick_power
			*(.65*ground_halo*ground_halo+.67*ground_halo);
	} else if (!local_wall_cover) {
		beam += cutaway*(1.-sight)*wick_power*(.65*halo*halo+.67*halo);
	}
	float flicker = .91+.08*sin(clock*7.)+.045*sin(clock*15.);
	vec2 coal = world-fire+vec2(0.,34.);
	float fd = wall_face ? length(wall_fire) : length(coal);
	float flame=0.;
	if (fd<140.) {
		vec2 ray=receiver-fire;
		vec2 side=vec2(-ray.y,ray.x)*4./max(1.,length(ray));
		float lit=.4*visible(fire,receiver,owner)
			+.3*(visible(fire+side,receiver,owner)+visible(fire-side,receiver,owner));
		flame=pow(1.-smoothstep(0.,140.,fd),2.)*flicker*lit;
	}
	if (wall_face) flame*=smoothstep(0.,3.,wall_edge==vec2(0.) ? wall_fire.z : dot(wall_edge,wall_fire.xz));
	// Project lamp height and the receiving surface into the same space.
	if (wall_face) {
		// Finite light size softens grazing incidence at close range.
		float from_source=wall_edge==vec2(0.) ? lamp_ray.z : dot(wall_edge,lamp_ray.xz);
		float from_fire=wall_edge==vec2(0.) ? wall_fire.z : dot(wall_edge,wall_fire.xz);
		beam*=1.24/(1.+.004*max(0.,from_source));
		flame*=1.24/(1.+.004*max(0.,from_fire));
	} else if ((stone && !ceiling) || actor || hero || bones) {
		vec2 foot=stone ? receiver : world+vec2(0.,height*.65);
		if (bones) shape=normalize(vec3(n.xy*1.35,.72));
		vec3 L=normalize(vec3(source-foot,50.-height));
		vec3 F=normalize(vec3(fire-foot,39.-height));
		float ambient=stone ? .16 : .46;
		beam*=mix(ambient,1.26,smoothstep(-.05,.95,dot(shape,L)));
		flame*=mix(ambient,1.26,smoothstep(-.05,.95,dot(shape,F)));
	}
	beam*=brightness;
	flame*=brightness;
	vec3 firelight = vec3(1.42,.51,.127);
	float bounce = smoothstep(0.,.3,beam+flame);
	vec3 lantern = mix(vec3(1.22,.81,.45),vec3(.92,.83,.66),smoothstep(68.,220.,d));
	vec3 light = vec3(.026,.076,.085)*bounce+lantern*beam+firelight*flame;
	light += global_light*vec3(.82,.88,.86)*mix(.58,1.,max(n.z,0.));
	if (bones) light += vec3(.0,.115,.087)*bounce*bone_opacity;
	light += sight*(1.-smoothstep(16.,104.,d))*(flash*vec3(.7,.57,.34)+parry*vec3(.47,.81,1.1));
	light += vec3(2.4,.36,.11)*eruption_time*3.*(1.-smoothstep(14.,72.,length(world-eruption)))*sight;
	vec3 gloss = shine(n,local_wall_cover ? lamp_ray.xz : -delta,mat.g,ior)*beam*vec3(1.08,.72,.39)
	           + shine(n,-coal,mat.g,ior)*flame*firelight;
	if (wall_face) {
		// A broad wet lobe with the same Fresnel response as rock.
		gloss=shine(n,lamp_ray.xy*.86,mat.g,ior)*beam*vec3(1.08,.72,.39)
			+shine(n,wall_fire.xy*.86,mat.g,ior)*flame*firelight;
	}
	gloss *= mix(vec3(1.),vec3(1.,.72,.33),mat.b)*mat.r*specular_strength;
	if (bones) gloss*=bone_opacity;
	if (blood>0.) {
		// Fine ripples reflect the two actual lamps, even on a matte rug.
		vec2 ripple=vec2(0.,-37.+115.*n.y);
		vec2 a=(delta+ripple)*vec2(.055,.016);
		vec2 b=(coal+ripple)*vec2(.055,.016);
		gloss+=blood*specular_strength*vec3(1.,.59,.38)*
			(beam*exp2(-dot(a,a))+flame*exp2(-dot(b,b)))*.57;
	}
	if (water>0.) {
		// Elongated reflection of the flame, broken into shallow ripples.
		float x=delta.x+9.*n.y;
		float y=delta.y-47.+81.*n.y;
		float streak=exp2(-x*x*.0036-y*y*.00026);
		gloss+=water*specular_strength*vec3(1.,.82,.52)*beam*
			(.045+streak*(.60+1.26*smoothstep(.76,.97,water)));
	}
	for (int i=0; i<fixture_count; i++) {
		vec4 lamp=fixtures[i];
		vec3 ground=fixture_grounds[i];
		vec2 offset=ground.xy-receiver;
		vec3 ray=vec3(offset.x,lamp.w-height,offset.y);
		// Attenuate from the wick's 3D position. Raising a sconce must
		// not translate the pool away from the floor underneath it.
		float gap=length(ray);
		if (gap>=lamp.z) continue;
		float seen=soft_visibility(ground.xy,receiver,owner,int(ground.z));
		if (wall_face) seen*=smoothstep(0.,14.,wall_edge==vec2(0.) ? offset.y : dot(wall_edge,offset));
		float incidence=wall_face ? 1. : mix(.27,1.,max(0.,dot(shape,normalize(vec3(offset,lamp.w-height)))));
		float strength=pow(1.-smoothstep(0.,lamp.z,gap),1.6)*seen*brightness*incidence;
		strength*=.88+.09*sin(clock*7.+lamp.x)+.04*sin(clock*15.+lamp.y);
		vec3 tint=mix(vec3(1.34,.73,.32),firelight,clamp((lamp.z-82.)/170.,0.,1.));
		light+=strength*tint;
		gloss+=shine(n,wall_face ? ray.xy : offset,mat.g,ior)*strength*tint*mat.r*specular_strength;
	}
	if (cutaway>0.) gloss*=smoothstep(0.,.1,sight);

	vec3 dye = paper/max(.07,value);
	vec3 ink = floor(value*7.+.4)/7.*clamp(dye,vec3(.18),vec3(2.1));
	// The cut has no wall response. A fading surface shows ground light
	// only where the underlying geometry has a clear path to the lamp.
	vec3 c = ceiling ? vec3(0.) : ink*light*recess + gloss + flame*vec3(.12,.03,.004);
	if (local_wall_cover && cutaway>0.) {
		vec3 ground_light=lantern*ground_beam*brightness;
		c=mix(c,ink*ground_light,cutaway);
	} else if (ceiling) {
		c=ink*light*cutaway;
	}
	if (prop || fixture_flame) {
		// A mount can ignore its support to receive light, but the
		// viewer still cannot see through the wall that supports it.
		float viewer=soft_visibility(player,receiver,-1,owner);
		if (fixture_flame) c+=paper*.62;
		c*=max(viewer,global_light);
	}
	c = max(vec3(0.),c*1.24-.028);
	c /= 1.+.38*c;
	// Blend the sweep over the already lit surface. A fading white
	// trace must never remove an existing specular highlight.
	vec2 rel=world-trail_turn.xy;
	vec2 local=trail_turn.xy+vec2(dot(rel,trail_turn.zw),rel.y*trail_turn.z-rel.x*trail_turn.w)-trail_rect.xy;
	if (trail_alpha>0. && (!hero || (over_boot && rel.y>7.)) && !bones && all(greaterThanEqual(local,vec2(0.)))
			&& all(lessThan(local,trail_rect.zw))) {
		bool blocked=false;
		vec2 ray=world+vec2(0.,24.)-player;
		vec2 inv=1./mix(ray,vec2(.0001),lessThan(abs(ray),vec2(.0001)));
		for (int i=0;i<15;i++) {
			if (player.y<walls[i].w && (i==owner || crosses(walls[i],player,inv))) blocked=true;
		}
		if (!blocked) {
			vec4 stroke=texelFetch(trail_sheet,ivec2(trail_origin+floor(local*.5)),0);
			vec3 edge_color=stroke.rgb*vec3(1.42,1.31,1.12);

			c=mix(c,max(c,edge_color),trail_alpha*smoothstep(.13,.83,stroke.a));
		}
	}
	float edge = smoothstep(.25,.68,length((uv-.5)*vec2(.96,1.1)/span));
	c *= 1.-edge*.8;
	c += vec3(.43,.025,.008)*injury*(edge+.12);
	vec2 q = floor(world*.5);
	float threshold = (bayer(q)*4.+bayer(floor(q*.5))+.5)/16.;
	float lum = dot(c,LUMA);
	threshold=clamp(.5+(threshold-.5)*dithering,0.,.999);
	float band = floor(sqrt(lum)*9.+threshold)/9.;
	vec3 out_ink = c/max(lum,.012)*band*band;
	COLOR = vec4(((highlight_enemies && actor) || route) ? vec3(1.,.026,.018) : max(vec3(0.),mix(vec3(dot(out_ink,LUMA)),out_ink,saturation)),1.);
	}
}
