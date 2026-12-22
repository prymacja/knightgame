// Exact local-space shapes supplied as a data texture. The compatibility
// driver compiles one small dynamic loop, not a fully inlined tree of
// hundreds of volume tests at every visibility call site.
uniform sampler2D prop_shape_data : filter_nearest, repeat_disable;
bool prop_clip_le(float a, float b, inout float lo, inout float hi) {
	if (abs(b)<.00001) return a<=0.;
	float t=-a/b;
	if (b>0.) hi=min(hi,t); else lo=max(lo,t);
	return lo<hi;
}

bool prop_z_interval(vec3 p, vec3 d, float z0, float z1, inout float lo, inout float hi) {
	if (!prop_clip_le(z0-p.z,-d.z,lo,hi)) return false;
	return prop_clip_le(p.z-z1,d.z,lo,hi);
}

bool prop_box_hit(vec3 p, vec3 d, vec3 low, vec3 high) {
	float lo=0., hi=1.;
	if (!prop_z_interval(p,d,low.z,high.z,lo,hi)) return false;
	if (!prop_clip_le(low.x-p.x,-d.x,lo,hi)) return false;
	if (!prop_clip_le(p.x-high.x,d.x,lo,hi)) return false;
	if (!prop_clip_le(low.y-p.y,-d.y,lo,hi)) return false;
	return prop_clip_le(p.y-high.y,d.y,lo,hi);
}

// Linear side taper along z, used for vaulted and tapering stone forms.
bool prop_taper_box(vec3 p, vec3 d, float z0, float z1, vec2 h0, vec2 h1) {
	float lo=0., hi=1.;
	if (!prop_z_interval(p,d,z0,z1,lo,hi)) return false;
	vec2 slope=(h1-h0)/max(.001,z1-z0);
	vec2 at=h0+slope*(p.z-z0);
	vec2 change=slope*d.z;
	if (!prop_clip_le(p.x-at.x,d.x-change.x,lo,hi)) return false;
	if (!prop_clip_le(-p.x-at.x,-d.x-change.x,lo,hi)) return false;
	if (!prop_clip_le(p.y-at.y,d.y-change.y,lo,hi)) return false;
	return prop_clip_le(-p.y-at.y,-d.y-change.y,lo,hi);
}

// Exact circular cylinder / conical band intersection. After clipping
// height, test the quadratic |p(t).xy|² - radius(t)² for a negative value.
bool prop_frustum(vec3 p, vec3 d, float z0, float z1, float r0, float r1) {
	float lo=0., hi=1.;
	if (!prop_z_interval(p,d,z0,z1,lo,hi)) return false;
	float slope=(r1-r0)/max(.001,z1-z0);
	float r=r0+slope*(p.z-z0), rdot=slope*d.z;
	float a=dot(d.xy,d.xy)-rdot*rdot;
	float b=2.*(dot(p.xy,d.xy)-r*rdot);
	float c=dot(p.xy,p.xy)-r*r;
	float best=min((a*lo+b)*lo+c,(a*hi+b)*hi+c);
	if (a>.00001) {
		float t=clamp(-b/(2.*a),lo,hi);
		best=min(best,(a*t+b)*t+c);
	}
	return best<0.;
}

// Narrow slanted beams: closest points between two finite 3D segments.
// Capsules are conservative only at the beam's tiny rounded ends, not
// across the empty legs of a table, chair or tripod.
bool prop_beam(vec3 p, vec3 d, vec3 a, vec3 b, float radius) {
	vec3 v=b-a, w=p-a;
	float dd=max(dot(d,d),.00001), vv=max(dot(v,v),.00001);
	float dv=dot(d,v), dw=dot(d,w), vw=dot(v,w);
	float denom=dd*vv-dv*dv;
	float s=denom>.00001 ? clamp((dv*vw-vv*dw)/denom,0.,1.) : 0.;
	float t=clamp((dv*s+vw)/vv,0.,1.);
	s=clamp((dv*t-dw)/dd,0.,1.);
	t=clamp((dv*s+vw)/vv,0.,1.);
	vec3 gap=w+d*s-v*t;
	return dot(gap,gap)<radius*radius;
}

bool prop_coffin_edge(vec2 p, vec2 d, vec2 a, vec2 b, inout float lo, inout float hi) {
	vec2 edge=b-a, v=p-a;
	return prop_clip_le(edge.y*v.x-edge.x*v.y,edge.y*d.x-edge.x*d.y,lo,hi);
}
bool prop_coffin(vec3 p, vec3 d, float z0, float z1, vec2 h) {
	float lo=0., hi=1.;
	if (!prop_z_interval(p,d,z0,z1,lo,hi)) return false;
	vec2 q=p.xy/h, v=d.xy/h;
	if (!prop_coffin_edge(q,v,vec2(-1.,-.62),vec2(-.72,-.93),lo,hi)) return false;
	if (!prop_coffin_edge(q,v,vec2(-.72,-.93),vec2(.48,-1.),lo,hi)) return false;
	if (!prop_coffin_edge(q,v,vec2(.48,-1.),vec2(1.,-.60),lo,hi)) return false;
	if (!prop_coffin_edge(q,v,vec2(1.,-.60),vec2(1.,.60),lo,hi)) return false;
	if (!prop_coffin_edge(q,v,vec2(1.,.60),vec2(.48,1.),lo,hi)) return false;
	if (!prop_coffin_edge(q,v,vec2(.48,1.),vec2(-.72,.93),lo,hi)) return false;
	if (!prop_coffin_edge(q,v,vec2(-.72,.93),vec2(-1.,.62),lo,hi)) return false;
	return prop_coffin_edge(q,v,vec2(-1.,.62),vec2(-1.,-.62),lo,hi);
}

// Each prop kind uses the same primitive interpreter. Transform only the
// offset/rotation of the current component (e.g. the upper offset crate).
bool prop_shape_hit(int kind, vec3 p, vec3 d) {
	int count = int(texelFetch(prop_shape_data, ivec2(0, kind), 0).r);
	for (int i=0; i<count; i++) {
		int x=1+i*5;
		vec4 header=texelFetch(prop_shape_data,ivec2(x,kind),0);
		vec3 offset=texelFetch(prop_shape_data,ivec2(x+1,kind),0).xyz;
		vec4 a=texelFetch(prop_shape_data,ivec2(x+2,kind),0);
		vec4 b=texelFetch(prop_shape_data,ivec2(x+3,kind),0);
		vec3 q=p-offset, v=d;
		// Lid panels hinge about the local Y axis instead of ground Z.
		if (header.w==1.) { q=q.xzy; v=v.xzy; }
		vec2 f=header.yz, side=vec2(-f.y,f.x);
		q.xy=vec2(dot(q.xy,f),dot(q.xy,side));
		v.xy=vec2(dot(v.xy,f),dot(v.xy,side));
		int type=int(header.x);
		if (type==1) {
			if (prop_box_hit(q,v,a.xyz,b.xyz)) return true;
		} else if (type==2) {
			if (prop_taper_box(q,v,a.x,a.y,a.zw,b.xy)) return true;
		} else if (type==3 || type==6) {
			if (type==6) { q=q.yzx; v=v.yzx; }
			if (prop_frustum(q,v,a.x,a.y,a.z,a.w)) return true;
		} else if (type==4) {
			if (prop_beam(q,v,a.xyz,b.xyz,a.w)) return true;
		} else if (type==5) {
			if (prop_coffin(q,v,a.x,a.y,a.zw)) return true;
		}
	}
	return false;
}
