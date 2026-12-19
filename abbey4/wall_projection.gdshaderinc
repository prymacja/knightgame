// Looking straight down, a screen point at ground level traces back
// toward the eye as elevation increases. The first slab entry from the
// knight is the highest visible hit, including at a shared corner.
const float EYE_HEIGHT = 224.;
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
