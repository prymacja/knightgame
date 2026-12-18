uniform float north_phase[15];
uniform vec4 walls[15];
uniform vec3 rocks[11];
uniform vec3 wick = vec3(0.,0.,1.);
uniform float carried_torch = 1.;
uniform float brightness=1.;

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
		// If both ends are outside the same face, even a grazing ray
		// reaches the floor. A nearby wall alone cannot cast a shadow.
		if (hi.x<box.x || lo.x>box.z || hi.y<box.y || lo.y>box.w) continue;
		vec2 center=(box.xy+box.zw)*.5;
		vec2 half_size=(box.zw-box.xy)*.5;
		vec2 corner=center-sign(dot(center-src,side))*sign(side)*half_size;
		float gap=abs(dot(center-src,side))-dot(half_size,abs(side));
		if (gap<=0.) return 0.;
		// Only the distance beyond the actual silhouette corner spreads the shadow.
		float along=max(1.,dot(corner-src,axis));
		float penumbra=clamp(5.*(ray_length-along)/along,.01,24.);
		visibility=min(visibility,smoothstep(0.,penumbra,gap));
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

// Only reveal paving on the viewer's side of the solid footprint.
// Both passes use the same moving light, occluders and falloff.
float wall_reveal(vec2 source, vec2 world, int owner) {
	float north_y=walls[owner].y;
	if (world.y>=north_y || north_phase[owner]<=0.) return 0.;
	float halo=ground_halo(source-world);
	if (halo<=0.) return 0.;
	// Keep the fade continuous while the lamp crosses the jamb.
	source.y=min(source.y,north_y-.25);
	float reachable=soft_visibility(source,world,-1,-1)*smoothstep(0.,1.,north_phase[owner]);
	return .94*smoothstep(0.,.38,halo*brightness*wick.z)*reachable;
}
