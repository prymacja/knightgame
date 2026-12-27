#include "res://oriented_wall.gdshaderinc"
// The snapped, slightly southward eye is shared by the wall, light and mounts.
uniform vec2 eye;
uniform float eye_height = 224.;
uniform vec2 atlas[15];
uniform float strip_y;
// Real non-south exterior gate patches: wall id, inward face normal,
// along-wall coordinate; world-unit atlas centre and sill. No modulo
// repetition, neither on the opposite side nor at neighboring walls.
uniform int stair_face_count=0;
uniform vec4 stair_faces[2];
uniform vec2 stair_atlas[2];
// Legacy masonry uses 112-unit courses; themed textures use the entire
// 128-texel native repeat (256 physical units).
uniform float strip_height = 112.;
uniform vec4 arches[5];
// The opening ends at the joint between the eighth and ninth courses.
const float LINTEL = 112.;
// Wall lighting reaches black at this fixed height, below the camera.
const float WALL_TOP = 196.;
const int FIRST_LINTEL = 26; // after 15 walls and 11 rocks

// Intersect a masonry prism between two fixed elevations. The top plane
// handles the eye passing over stone without slicing its vertical faces.
float masonry_entry(vec4 box, vec2 origin, vec2 inv, float bottom, out vec2 normal) {
	vec2 a=(box.xy-origin)*inv;
	vec2 b=(box.zw-origin)*inv;
	vec2 lo=min(a,b), hi=max(a,b);
	float entry=max(lo.x,lo.y);
	float top=1.-WALL_TOP/eye_height;
	float end=1.-bottom/eye_height;
	float t=max(entry,top);
	normal=entry<top ? vec2(0.) : (lo.x>lo.y ? vec2(-sign(inv.x),0.) : vec2(0.,-sign(inv.y)));
	return t<=min(end,min(hi.x,hi.y)) ? t : 2.;
}
float lintel_entry(vec4 box, vec2 inv, out vec2 normal) {
	return masonry_entry(box,eye,inv,LINTEL,normal);
}
float wall_entry(vec4 box, vec2 origin, vec2 inv, out vec2 normal) {
	return masonry_entry(box,origin,inv,0.,normal);
}

vec2 inverse_ray(vec2 delta) {
	return 1./mix(delta,vec2(.00001),lessThan(abs(delta),vec2(.00001)));
}

// Finite oriented prism uses the same physical elevations and material
// tags as a cardinal wall. Only this slot rotates; existing rays are exact.
float wall_entry_for(vec4 box,vec2 origin,vec2 inv,int id,out vec2 normal) {
	if (!diagonal_wall(id)) return wall_entry(box,origin,inv,normal);
	vec2 local_origin=diagonal_local_point(origin,box,id);
	vec2 local_ray=diagonal_local_vector(1./inv,id);
	float t=masonry_entry(diagonal_local_box(id),local_origin,inverse_ray(local_ray),0.,normal);
	normal=diagonal_world_vector(normal,id);
	return t;
}
// Surface coordinates are distance along the masonry and physical elevation.
// The second vector gives their change over one pixel across the courses.
vec2 wall_uv(vec2 point, vec2 face, float t, out vec2 stride) {
	vec2 ray=point-eye;
	float along=face.x==0. ? ray.x : ray.y;
	float run=max(abs(dot(ray,face)),1.);
	stride=vec2(-along,eye_height)*(2.*t/run);
	return vec2((face.x==0. ? eye.x : eye.y)+along*t,(1.-t)*eye_height);
}

vec2 wall_uv_for(vec2 point,vec2 face,float t,int id,out vec2 stride) {
	if (!diagonal_wall(id)) return wall_uv(point,face,t,stride);
	vec2 ray=point-eye;
	vec2 tangent=vec2(face.y,-face.x);
	float along=dot(ray,tangent);
	float run=max(abs(dot(ray,face)),1.);
	stride=vec2(-along,eye_height)*(2.*t/run);
	return vec2(dot(eye,tangent)+along*t,(1.-t)*eye_height);
}
// Keep the linear filter footprint inside this crop. Never average wall IDs.
// Candidate UV only; the pigment and material callers check the same
// exact native alpha texel before falling back to ordinary masonry.
vec2 stair_pixel(vec2 surface,vec2 face,int id) {
	if (stair_face_count>0 && surface.y<LINTEL && face!=vec2(0.)) {
		for (int k=0;k<stair_face_count;k++) {
			vec4 stair=stair_faces[k];
			float along=surface.x-stair.w;
			if (id==int(stair.x) && face==stair.yz && abs(along)<36.) {
				return floor((stair_atlas[k]+vec2(along,-max(surface.y,.5)))*.5)+vec2(.5);
			}
		}
	}
	return vec2(-1.);
}
vec2 brick_pixel(vec2 surface, vec2 face, vec4 box, int id) {
	float z=max(surface.y,0.);
	if (!diagonal_wall(id) && id<FIRST_LINTEL && face.y>0. && z<LINTEL) {
		return (atlas[id]+vec2(clamp(surface.x-box.x,1.,box.z-box.x-1.),-clamp(z,1.,111.)))*.5;
	}
	return vec2(clamp(mod(surface.x,1024.),1.,1023.),strip_y-clamp(mod(z,strip_height),1.,strip_height-1.))*.5;
}
