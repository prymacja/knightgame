uniform vec4 walls[15];
uniform vec3 rocks[11];
uniform int solid_prop_count=0;
uniform vec4 solid_prop_boxes[48]; // projected physical min/max
uniform float solid_prop_heights[48]; // world-unit vertical occluder
uniform vec4 solid_prop_forms[48]; // centre x/y, cos/sin of native heading
uniform int solid_prop_kinds[48];
const int FIRST_PROP_OWNER=64;
#include "res://prop_shadow_shapes.gdshaderinc"
uniform vec3 wick = vec3(0.,0.,1.);
uniform float carried_torch = 1.;
uniform float brightness=1.;

// Native actor material slot index is also the living shadow caster index.
// XY = body ground center, ZW = along-facing and lateral radii; second
// vector holds the unit facing, bottom and top height. A zero radius is
// deliberately inactive: corpses and vacant slots keep contact shade only.
uniform int actor_shadow_count=0;
uniform vec4 actor_shadow_body[12];
uniform vec4 actor_shadow_axis[12];

// One analytic finite segment through each oriented ellipsoid, evaluated
// once per actual light, NOT inside the 8-sample architecture visibility
// loop. Soft angular penumbra grows away from the caster toward the floor.
float actor_visibility(vec2 src,vec2 target,int receiver_id,vec2 heights) {
	if (actor_shadow_count<=0) return 1.;
	vec2 ray=target-src;
	float length2=dot(ray,ray);
	if (length2<.01) return 1.;
	float seen=1.;
	for(int k=0;k<actor_shadow_count;k++) {
		vec4 body=actor_shadow_body[k];
		if (k==receiver_id || body.z<=0. || body.w<=0.) continue;
		// The finite ground segment cannot be occluded by a distant body
		// behind its source or beyond the receiver. Expand by the footprint
		// so a partially intersecting actor still casts the correct shadow.
		vec2 offset=body.xy-src;
		float along=dot(offset,ray)/length2;
		float extent=max(body.z,body.w)+12.;
		vec2 nearest=offset-ray*clamp(along,0.,1.);
		if(dot(nearest,nearest)>extent*extent) continue;
		vec4 form=actor_shadow_axis[k];
		vec2 side=vec2(-form.y,form.x);
		float half_height=max(1.,(form.w-form.z)*.5);
		float middle=(form.z+form.w)*.5;
		vec3 basis=vec3(body.zw,half_height);
		vec3 q=vec3(-dot(offset,form.xy),-dot(offset,side),heights.x-middle)/basis;
		vec3 r=vec3(dot(ray,form.xy),dot(ray,side),heights.y-heights.x)/basis;
		// A fixture can sit inside a walking actor's proxy. Do not trap
		// that entire light in an approximate body volume.
		if(dot(q,q)<.95) continue;
		float t=clamp(-dot(q,r)/max(.0001,dot(r,r)),0.,1.);
		float distance_to_body=length(q+r*t);
		// No penumbra from a body that is entirely behind either endpoint.
		if ((along<0. || along>1.) && distance_to_body>1.) continue;
		float penumbra=clamp(5.*(1.-t)/max(.05,t),.6,12.);
		float edge=clamp(penumbra/min(body.z,body.w),.045,.65);
		seen=min(seen,smoothstep(max(.15,1.-edge*.65),1.+edge*.65,distance_to_body));
		if(seen<=.001) return 0.;
	}
	return seen;
}

// Optional rectangular openings in otherwise solid footprints. Along-wall
// coordinates and heights are in world units. The ray must fit at BOTH
// planes, so a shallow diagonal cannot cut through a jamb or sill.
uniform int opening_count = 0;
uniform vec4 openings[8]; // tangent min/max, lower/upper height
uniform vec2 opening_data[8]; // footprint index, transmitted fraction

float transmission(int id, vec4 box, vec2 src, vec2 ray, vec2 heights) {
	bool across=box.z-box.x>=box.w-box.y;
	float normal=across ? ray.y : ray.x;
	if (abs(normal)<.0001) return 0.;
	vec2 times=((across ? box.yw : box.xz)-(across ? src.y : src.x))/normal;
	if (min(times.x,times.y)<0. || max(times.x,times.y)>1.) return 0.;
	vec2 along=(across ? src.x : src.y)+times*(across ? ray.x : ray.y);
	vec2 z=heights.x+times*(heights.y-heights.x);
	float through=0.;
	for (int k=0;k<opening_count;k++) {
		if (int(opening_data[k].x)!=id) continue;
		vec4 aperture=openings[k];
		if (min(along.x,along.y)>aperture.x && max(along.x,along.y)<aperture.y &&
				min(z.x,z.y)>aperture.z && max(z.x,z.y)<aperture.w)
			through=max(through,opening_data[k].y);
	}
	return through;
}

// A visual cutaway never changes a ray. Test the segment bounds and
// segment normal against every footprint, including the receiver's wall.
// Wall receivers sit just outside the visible face. Closed corners block
// even an exactly tangent ray. Feather only on the clear side.
float soft_visibility(vec2 src, vec2 target, int owner, int source_support, vec2 heights) {
	vec2 ray=target-src;
	float ray_length=max(length(ray),.01);
	vec2 axis=ray/ray_length;
	vec2 side=vec2(-axis.y,axis.x);
	vec2 lo=min(src,target), hi=max(src,target);
	float visibility=1.;
	for(int i=0;i<15;i++) {
		vec4 box=walls[i];
		// Reject separated segments before measuring the silhouette. The
		// infinite line may cross a long wall beyond the receiver, even
		// when every point of the actual ray stays on the exposed side.
		if (hi.x<box.x || lo.x>box.z || hi.y<box.y || lo.y>box.w) continue;
		vec2 center=(box.xy+box.zw)*.5;
		vec2 half_size=(box.zw-box.xy)*.5;
		float projection=dot(center-src,side);
		float gap=abs(projection)-dot(half_size,abs(side));
		if (gap<=.001) {
			if (opening_count==0) return 0.;
			visibility*=transmission(i,box,src,ray,heights);
			if (visibility<=0.) return 0.;
			continue;
		}
		vec2 corner=center-sign(projection)*sign(side)*half_size;
		float along=max(1.,dot(corner-src,axis));
		float penumbra=clamp(5.*(ray_length-along)/along,.01,24.);
		visibility=min(visibility,smoothstep(0.,penumbra,gap));
	}
	for(int i=0;i<11;i++) {
		vec3 rock=rocks[i];
		if(i+15==owner || i+15==source_support || rock.z<=0.) continue;
		float projection=dot(rock.xy-src,axis);
		// A rock behind the emitter cannot shade a departing ray.
		if (projection<=0. && distance(src,rock.xy)>=rock.z) continue;
		float along=clamp(projection,0.,ray_length);
		float gap=distance(src+axis*along,rock.xy)-rock.z;
		if (gap<=0.) return 0.;
		float penumbra=clamp(5.*(ray_length-along)/max(8.,along),.01,24.);
		// Ease into the penumbra as the rock moves alongside the ray.
		penumbra*=smoothstep(0.,rock.z,along);
		visibility=min(visibility,smoothstep(0.,max(.01,penumbra),gap));
	}
	// Low rectangular props cast height-limited shadows, unlike full
	// masonry. Match the physical footprint and ignore the receiving
	// object or the source's own brazier. The existing eight-sample
	// area emitter softens these shadow boundaries without another pass.
	for (int i=0;i<solid_prop_count;i++) {
		float roof=solid_prop_heights[i];
		if (roof<=0. || i+FIRST_PROP_OWNER==owner || i+FIRST_PROP_OWNER==source_support) continue;
		vec4 box=solid_prop_boxes[i];
		if (hi.x<box.x || lo.x>box.z || hi.y<box.y || lo.y>box.w) continue;
		vec2 inv=1./mix(ray,vec2(.0001),lessThan(abs(ray),vec2(.0001)));
		vec2 t0=(box.xy-src)*inv;
		vec2 t1=(box.zw-src)*inv;
		vec2 lower=min(t0,t1), upper=max(t0,t1);
		float enter=max(0.,max(lower.x,lower.y));
		float leave=min(1.,min(upper.x,upper.y));
		if (enter>=leave) continue;
		float h0=mix(heights.x,heights.y,enter);
		float h1=mix(heights.x,heights.y,leave);
		if (min(h0,h1)>=roof) continue;
		vec4 form=solid_prop_forms[i];
		// Undo the fixed oblique depth projection and facing rotation
		// before intersecting the actual authored local volume.
		vec2 sp=(src-form.xy)/vec2(1.,.70);
		vec2 dp=ray/vec2(1.,.70);
		vec2 forward=form.zw;
		vec2 side=vec2(-forward.y,forward.x);
		vec3 local_src=vec3(dot(sp,forward),dot(sp,side),heights.x);
		vec3 local_ray=vec3(dot(dp,forward),dot(dp,side),heights.y-heights.x);
		if (prop_shape_hit(solid_prop_kinds[i],local_src,local_ray)) return 0.;
	}
	return visibility;
}

// Restored player-centered finite emitter (f86930f): eight equal-energy
// samples on a six-world-unit disk rim. The caller supplies the unchanged
// ground center, and integrates visibility only. Original attenuation and
// synchronized wick/power are applied once, not eight times.
float area_visibility(vec2 center, vec2 target, int owner, float height) {
	vec2 offset=vec2(5.88471,1.17054);
	float sum=0.;
	for (int k=0;k<8;k++) {
		sum+=soft_visibility(center+offset,target,owner,-1,vec2(39.,height));
		offset=vec2(offset.x-offset.y,offset.x+offset.y)*.70710678;
	}
	return sum*.125;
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
