uniform sampler2D fade_map : filter_nearest, repeat_disable;
uniform vec4 walls[15];
uniform vec3 rocks[11];
uniform vec3 wick = vec3(0.,0.,1.);
uniform float carried_torch = 1.;
uniform float brightness=1.;

// Signed separation of the light segment and the blocker on the box axes
// and the segment normal. Positive gaps miss the footprint. A continuous
// penumbra around zero avoids separate bands from individual binary rays.
float wall_visibility(vec2 src, vec2 target, int owner, bool player_light) {
	vec2 ray=target-src;
	float ray_length=max(length(ray),.01);
	vec2 axis=ray/ray_length;
	vec2 side=vec2(-axis.y,axis.x);
	vec2 lo=min(src,target), hi=max(src,target);
	float visibility=1.;
	for(int i=0;i<15;i++) {
		if(i==owner) continue;
		vec4 box=walls[i];
		// If both ends are outside the same face, even a grazing ray
		// reaches the floor. A nearby wall alone cannot cast a shadow.
		if (hi.x<box.x || lo.x>box.z || hi.y<box.y || lo.y>box.w) continue;
		vec2 center=(box.xy+box.zw)*.5;
		vec2 half_size=(box.zw-box.xy)*.5;
		vec2 corner=center-sign(dot(center-src,side))*sign(side)*half_size;
		float gap=abs(dot(center-src,side))-dot(half_size,abs(side));
		// A cutaway releases its own shadow at the same rate. Other
		// walls and boulders still occlude the exposed floor.
		float reveal=0.;
		if (player_light && half_size.x>=half_size.y) {
			float t=abs(ray.y)>.001 ? clamp((box.y-src.y)/ray.y,0.,1.) : 0.;
			float x=clamp(src.x+t*ray.x,box.x+1.,box.z-1.);
			reveal=texelFetch(fade_map,ivec2(int(floor(x*.5)),i),0).r;
		}
		if (gap<=0. && reveal<=0.) return 0.;
		// Only the distance beyond the actual silhouette corner spreads the shadow.
		float along=max(1.,dot(corner-src,axis));
		float penumbra=clamp(5.*(ray_length-along)/along,.01,24.);
		visibility=min(visibility,mix(smoothstep(0.,penumbra,gap),1.,reveal));
	}
	return visibility;
}

float soft_visibility(vec2 src, vec2 target, int owner, int source_support, bool player_light) {
	float visibility=wall_visibility(src,target,owner,player_light);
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

float light_falloff(float distance_to_lamp, float radius) {
	return mix(1.-smoothstep(0.,radius,distance_to_lamp),
		1.-smoothstep(0.,radius*1.23,distance_to_lamp),.42);
}

float lantern_radius() {
	return mix(94.,267.,carried_torch)*(1.+(wick.z-1.)*.68);
}

float ground_halo(vec2 offset) {
	return light_falloff(length(vec3(offset,39.)),length(vec2(lantern_radius(),39.)));
}
