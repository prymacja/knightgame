// The snapped, slightly southward eye is shared by the wall, light and mounts.
uniform vec2 eye;
uniform float eye_height = 224.;
uniform vec2 atlas[15];
uniform float strip_y;
float wall_entry(vec4 box, vec2 origin, vec2 inv, out vec2 normal) {
	vec2 a=(box.xy-origin)*inv;
	vec2 b=(box.zw-origin)*inv;
	vec2 lo=min(a,b), hi=max(a,b);
	float t=max(lo.x,lo.y);
	normal=lo.x>lo.y ? vec2(-sign(inv.x),0.) : vec2(0.,-sign(inv.y));
	return t>=0. && t<=min(hi.x,hi.y) ? t : 2.;
}

vec2 inverse_ray(vec2 delta) {
	return 1./mix(delta,vec2(.00001),lessThan(abs(delta),vec2(.00001)));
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

// Keep the linear filter footprint inside this crop. Never average wall IDs.
vec2 brick_pixel(vec2 surface, vec2 face, vec4 box, int id) {
	float z=max(surface.y,0.);
	if (face.y>0. && z<112.) {
		return (atlas[id]+vec2(clamp(surface.x-box.x,1.,box.z-box.x-1.),-clamp(z,1.,111.)))*.5;
	}
	return vec2(clamp(mod(surface.x,1024.),1.,1023.),strip_y-clamp(mod(z,112.),1.,111.))*.5;
}
