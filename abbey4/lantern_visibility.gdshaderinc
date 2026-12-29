#include "res://oriented_wall.gdshaderinc"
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
// Authored Boss-1 sprite alone is shown at threefold physical size.
uniform int actor_shadow_large_mask=0;
// Native giant humanoid uses half-scale physical voxel columns; its
// pigment remains authored at the normal native texel pitch.
uniform int actor_shadow_double_mask=0;
uniform vec4 actor_shadow_body[12];
uniform vec4 actor_shadow_axis[12];

// 338 animated poses from the original 3D meshes, each 48x48 columns
// and 32 vertical bits in raw RGBA8. Rotation matches the sprite heading.
uniform sampler2D actor_shadow_voxels : filter_nearest, repeat_disable;
uniform int actor_shadow_pose[12]; // positive mesh ID; -1 small demon; <=-2 articulated human
// Sparse, rapidly moving bat wings are partial (time/area averaged)
// occluders, not a solid full-contrast wall around the point light.
uniform int actor_shadow_soft_mask=0;
// Default zero preserves all previous soft-swarm and solid-actor rays.
// Only a naturally dispersing bee cloud sets a nonzero recovery value.
uniform float actor_shadow_bee_fade[12];

uint actor_column(ivec2 cell,int pose) {
	if (cell.x<0 || cell.y<0 || cell.x>=48 || cell.y>=48) return 0u;
	int index=pose-1;
	ivec2 tile=ivec2(index%16,index/16)*48;
	uvec4 bits=uvec4(round(texelFetch(actor_shadow_voxels,tile+cell,0)*255.));
	return bits.r | (bits.g<<8u) | (bits.b<<16u) | (bits.a<<24u);
}

// Exact finite 2D column traversal through 3D surface voxel geometry.
// Each column tests the entire unique height interval, so thin wing webs
// cannot fall between ray samples. Bounds exclude unrelated pixels early.
bool actor_mesh_hit(vec3 q,vec3 ray,vec4 body,vec4 form,int pose) {
	vec3 lo=vec3(-body.z,-body.w,form.z);
	vec3 hi=vec3(body.z,body.w,form.w);
	vec3 safe=vec3(abs(ray.x)>.00001?ray.x:.00001,abs(ray.y)>.00001?ray.y:.00001,abs(ray.z)>.00001?ray.z:.00001);
	vec3 aa=(lo-q)/safe, bb=(hi-q)/safe;
	vec3 enter=min(aa,bb), leave=max(aa,bb);
	float start=max(0.,max(enter.x,max(enter.y,enter.z)));
	float finish=min(1.,min(leave.x,min(leave.y,leave.z)));
	if (finish<=start) return false;
	vec3 origin=(q+vec3(96.,96.,16.))*.25;
	vec3 dir=ray*.25;
	// Never trap a light directly inside an occupied surface voxel.
	ivec3 source_cell=ivec3(floor(origin));
	if (source_cell.z>=0 && source_cell.z<32 && (actor_column(source_cell.xy,pose)&(1u<<uint(source_cell.z)))!=0u) return false;
	vec3 first=origin+dir*min(finish,start+.00001);
	ivec2 cell=ivec2(floor(first.xy));
	ivec2 step_dir=ivec2(dir.x>0.?1:-1,dir.y>0.?1:-1);
	vec2 edge=vec2(cell)+vec2(dir.x>0.?1.:0.,dir.y>0.?1.:0.);
	vec2 next=vec2(abs(dir.x)>.00001?(edge.x-origin.x)/dir.x:1e8,abs(dir.y)>.00001?(edge.y-origin.y)/dir.y:1e8);
	vec2 delta=1./max(abs(dir.xy),vec2(.00001));
	float cursor=start;
	for(int s=0;s<98;s++) {
		float stop=min(finish,min(next.x,next.y));
		float za=origin.z+dir.z*cursor,zb=origin.z+dir.z*stop;
		int bottom=clamp(int(floor(min(za,zb))),0,31);
		int top=clamp(int(floor(max(za,zb))),0,31);
		uint band=(0xffffffffu<<uint(bottom))&(0xffffffffu>>uint(31-top));
		if ((actor_column(cell,pose)&band)!=0u) return true;
		if (stop>=finish) break;
		// Traverse both axes on exact corner crossings.
		if (next.x<=stop+.000001) {cell.x+=step_dir.x; next.x+=delta.x;}
		if (next.y<=stop+.000001) {cell.y+=step_dir.y; next.y+=delta.y;}
		cursor=stop;
	}
	return false;
}

// Cylinder exception for the small black demon only. Finite height and
// segment endpoints ensure the receiver and source remain well behaved.
float actor_cylinder(vec3 q,vec3 ray,vec4 body,vec4 form) {
	vec2 scaled=q.xy/body.zw, travel=ray.xy/body.zw;
	if (dot(scaled,scaled)<1. && q.z>form.z && q.z<form.w) return 1.;
	float aa=dot(travel,travel),bb=dot(scaled,travel),cc=dot(scaled,scaled)-1.;
	float disc=bb*bb-aa*cc;
	if(disc<0. || aa<.000001) return 1.;
	float root=sqrt(disc);
	float a=max(0.,(-bb-root)/aa),b=min(1.,(-bb+root)/aa);
	if(b<=a) return 1.;
	float za=q.z+ray.z*a,zb=q.z+ray.z*b;
	return max(za,zb)<form.z || min(za,zb)>form.w ? 1.:0.;
}

// A human actor has distinct shoulders, neck/head, legs and shield. Its
// physical volume follows the native eight-direction stance. Each segment
// is finite and soft; union the parts with min, never darken overlap twice.
// A cheap height rejection means low hand lamps need not trace the head.
float actor_human_part(vec3 q,vec3 ray,vec3 center,vec3 radii) {
	float lo=min(q.z,q.z+ray.z),hi=max(q.z,q.z+ray.z);
	if(hi<center.z-radii.z*1.1 || lo>center.z+radii.z*1.1) return 1.;
	vec3 a=(q-center)/radii, b=ray/radii;
	if(dot(a,a)<.94) return 1.;
	float t=clamp(-dot(a,b)/max(.0001,dot(b,b)),0.,1.);
	vec3 nearest=a+b*t;
	return smoothstep(.7744,1.2544,dot(nearest,nearest));
}

float actor_human(vec3 q,vec3 ray,vec4 form,int pose) {
	bool skeletal=pose<=-14;
	int code=-pose-(skeletal?14:2);
	int stance=code%4;
	int hand=code/4;
	float h=skeletal?max(8.,form.w):max(54.,form.w);
	float slim=skeletal?.60:1.;
	if(skeletal && h<20.) return actor_human_part(q,ray,vec3(0.,0.,h*.5),vec3(13.,12.,h*.5));
	float lean=stance==2?4.:0.;
	float seen=actor_human_part(q,ray,vec3(lean,0.,h*.60),vec3(7.5*slim,10.*slim,h*.23));
	if(seen<=.001) return 0.;
	seen=min(seen,actor_human_part(q,ray,vec3(lean+1.,0.,h*.89),vec3(6.,6.5,h*.115)));
	if(seen<=.001) return 0.;
	// The legs remain separate; there is no solid cylinder filling the gap.
	float step=stance==1?4.:0.;
	seen=min(seen,actor_human_part(q,ray,vec3(step,-5.,h*.22),vec3(4.5*slim,3.8*slim,h*.22)));
	if(seen<=.001) return 0.;
	seen=min(seen,actor_human_part(q,ray,vec3(-step,5.,h*.22),vec3(4.5*slim,3.8*slim,h*.22)));
	if(seen<=.001) return 0.;
	float arm=stance>=2?lean+4.:lean;
	seen=min(seen,actor_human_part(q,ray,vec3(arm,-11.,h*.55),vec3(4.2*slim,3.4*slim,h*.17)));
	if(seen<=.001) return 0.;
	seen=min(seen,actor_human_part(q,ray,vec3(arm,11.,h*.55),vec3(4.2*slim,3.4*slim,h*.17)));
	if(seen<=.001) return 0.;
	if(hand>0) {
		float side=hand==2?1.:-1.;
		// Stepped shield plane sits ahead of the chest when guarding and
		// nearer the shoulder when lowered. A slab is not the whole torso.
		float front=stance==3?8.:1.;
		seen=min(seen,actor_human_part(q,ray,vec3(front,side*9.5,h*.53),vec3(2.6,8.,h*.19)));
	}
	return seen;
}

// One analytic finite segment through each oriented ellipsoid, evaluated
// once per actual light, NOT inside the 8-sample architecture visibility
// loop. Soft angular penumbra grows away from the caster toward the floor.
float actor_visibility_from(vec2 src,vec2 target,int receiver_id,int source_id,vec2 heights) {
	if (actor_shadow_count<=0) return 1.;
	vec2 ray=target-src;
	float length2=dot(ray,ray);
	if (length2<.01) return 1.;
	float seen=1.;
	for(int k=0;k<actor_shadow_count;k++) {
		vec4 body=actor_shadow_body[k];
		if (k==receiver_id || k==source_id || body.z<=0. || body.w<=0.) continue;
		// The finite ground segment cannot be occluded by a distant body
		// behind its source or beyond the receiver. Expand by the footprint
		// so a partially intersecting actor still casts the correct shadow.
		vec2 offset=body.xy-src;
		float along=dot(offset,ray)/length2;
		float extent=actor_shadow_pose[k]>0 ? length(body.zw)+4.:max(body.z,body.w)+12.;
		bool large=(actor_shadow_large_mask & (1<<k))!=0;
		bool double_size=(actor_shadow_double_mask & (1<<k))!=0;
		if (large) extent*=3.;
		else if (double_size) extent*=2.;
		vec2 nearest=offset-ray*clamp(along,0.,1.);
		if(dot(nearest,nearest)>extent*extent) continue;
		vec4 form=actor_shadow_axis[k];
		vec2 side=vec2(-form.y,form.x);
		float half_height=max(1.,(form.w-form.z)*.5);
		float middle=(form.z+form.w)*.5;
		vec3 local_src=vec3(-dot(offset,form.xy),-dot(offset,side),heights.x);
		vec3 local_ray=vec3(dot(ray,form.xy),dot(ray,side),heights.y-heights.x);
		int pose=actor_shadow_pose[k];
		if (pose>0) {
			// Scale the ray into the native voxel frame, preserving exact cells.
			if (large) { local_src/=3.; local_ray/=3.; }
			else if (double_size) { local_src/=2.; local_ray/=2.; }
			if(actor_mesh_hit(local_src,local_ray,body,form,pose)) {
				// Exact same mesh ray; only the loose swarm has fractional
				// opacity. All previously authored actors keep exact black.
				if((actor_shadow_soft_mask & (1<<k))!=0) {
					float shade=.62;
					if(actor_shadow_bee_fade[k]>0.) shade=mix(.62,1.,clamp(actor_shadow_bee_fade[k],0.,1.));
					seen=min(seen,shade);
				}
				else return 0.;
			}
			continue;
		}
		if (pose<=-2) {
			seen=min(seen,actor_human(local_src,local_ray,form,pose));
			if(seen<=.001) return 0.;
			continue;
		}
		if (pose==-1) {
			seen=min(seen,actor_cylinder(local_src,local_ray,body,form));
			if(seen<=.001) return 0.;
			continue;
		}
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

// Preserve the original public helper for all stationary and player
// lights and for the independent voxel verification shader.
float actor_visibility(vec2 src,vec2 target,int receiver_id,vec2 heights) {
	return actor_visibility_from(src,target,receiver_id,-1,heights);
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
#ifndef LANTERN_OUTDOOR_ONLY
	for(int i=0;i<15;i++) {
		vec4 box=walls[i];
		// Reject separated segments before measuring the silhouette. The
		// infinite line may cross a long wall beyond the receiver, even
		// when every point of the actual ray stays on the exposed side.
		if (hi.x<box.x || lo.x>box.z || hi.y<box.y || lo.y>box.w) continue;
		if (diagonal_wall(i)) {
			// Project the finite light ray into the actual oriented wall
			// coordinates. AABB-only tests must never darken its empty corners.
			vec2 local_src=diagonal_local_point(src,box,i);
			vec2 local_target=diagonal_local_point(target,box,i);
			vec2 local_axis=diagonal_local_vector(axis,i);
			vec2 local_side=vec2(-local_axis.y,local_axis.x);
			vec2 local_ray=local_target-local_src;
			vec4 local_box=diagonal_local_box(i);
			vec2 inv=1./mix(local_ray,vec2(.0001),lessThan(abs(local_ray),vec2(.0001)));
			vec2 t0=(local_box.xy-local_src)*inv,t1=(local_box.zw-local_src)*inv;
			vec2 enter=min(t0,t1),leave=max(t0,t1);
			if (max(0.,max(enter.x,enter.y))<=min(1.,min(leave.x,leave.y))) return 0.;
			vec2 half_size=diagonal_wall_forms[i].zw;
			float projection=dot(-local_src,local_side);
			float gap=abs(projection)-dot(half_size,abs(local_side));
			if (gap>0.) {
				vec2 corner=-sign(projection)*sign(local_side)*half_size;
				float along=max(1.,dot(corner-local_src,local_axis));
				float penumbra=clamp(5.*(ray_length-along)/along,.01,24.);
				visibility=min(visibility,smoothstep(0.,penumbra,gap));
			}
			continue;
		}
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
#endif
	for(int i=0;i<11;i++) {
		vec3 rock=rocks[i];
		if(i+15==owner || i+15==source_support || rock.z<=0.) continue;
		// The penumbra is capped at 24 world units. A finite segment
		// outside this expanded footprint can only yield visibility 1.
		// Do not evaluate projection, distance or smoothstep for it.
		float reach=rock.z+24.;
		if (hi.x<rock.x-reach || lo.x>rock.x+reach ||
				hi.y<rock.y-reach || lo.y>rock.y+reach) continue;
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
