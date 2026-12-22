// Ray/volume tests in the same local coordinates as the native mesh bake.
// The AABB used by placement is only broad phase; it never casts a shadow.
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

bool prop_crate(vec3 p, vec3 d) {
	return prop_box_hit(p,d,vec3(-12.,-12.,1.),vec3(12.,12.,30.))
		|| prop_box_hit(p,d,vec3(-13.,-13.,2.),vec3(13.,13.,6.))
		|| prop_box_hit(p,d,vec3(-13.,-13.,25.),vec3(13.,13.,29.));
}

bool prop_barrel(vec3 p, vec3 d) {
	return prop_frustum(p,d,0.,7.,8.5,10.7)
		|| prop_frustum(p,d,7.,15.,10.7,12.)
		|| prop_frustum(p,d,15.,21.,12.,11.9)
		|| prop_frustum(p,d,21.,29.,11.9,10.5)
		|| prop_frustum(p,d,29.,35.,10.5,8.6);
}

bool prop_cask(vec3 p, vec3 d, float y, float z) {
	// Rotate the same lathed barrel to its local horizontal X axis.
	return prop_barrel(vec3(p.y-y,p.z-z,p.x+17.8),vec3(d.y,d.z,d.x));
}
bool prop_cradle(vec3 p, vec3 d, float y) {
	for (int i=0;i<2;i++) {
		float x=i==0 ? -10.5 : 10.5;
		for (int j=0;j<2;j++) {
			float side=j==0 ? -1. : 1.;
			float cy=y+side*10.;
			if (prop_box_hit(p,d,vec3(x-2.4,cy-3.,0.),vec3(x+2.4,cy+3.,7.))) return true;
			float ly=y+side*9.;
			if (prop_box_hit(p,d,vec3(x-2.4,ly-4.,5.),vec3(x+2.4,ly+4.,11.))) return true;
		}
	}
	return false;
}

bool prop_shape_hit(int kind, vec3 p, vec3 d) {
	if (kind==0) return prop_crate(p,d);
	if (kind==1) return prop_barrel(p,d);
	if (kind==2) {
		return prop_box_hit(p,d,vec3(-10.5,-17.,0.),vec3(10.5,17.,20.))
			|| prop_taper_box(p,d,20.,25.,vec2(11.,17.),vec2(10.,17.))
			|| prop_taper_box(p,d,25.,29.,vec2(10.,17.),vec2(7.,17.))
			|| prop_taper_box(p,d,29.,32.,vec2(7.,17.),vec2(.1,17.));
	}
	if (kind==3) {
		// Broken table: actual three legs and a diagonal broken one,
		// no invisible floor-plane rectangle below the tabletop.
		return prop_beam(p,d,vec3(-14.,-11.,0.),vec3(-13.3,-10.23,25.),2.)
			|| prop_beam(p,d,vec3(-14.,11.,0.),vec3(-13.3,10.23,25.),2.)
			|| prop_beam(p,d,vec3(14.,-11.,0.),vec3(13.3,-10.23,22.),2.)
			|| prop_beam(p,d,vec3(12.,12.,1.),vec3(6.,9.,16.),2.)
			|| prop_box_hit(p,d,vec3(-17.,-15.,24.),vec3(17.,-8.,27.))
			|| prop_box_hit(p,d,vec3(-17.,-7.3,24.),vec3(12.,-1.,27.))
			|| prop_box_hit(p,d,vec3(-17.,-.3,24.),vec3(7.,6.,27.))
			|| prop_box_hit(p,d,vec3(-17.,6.7,24.),vec3(2.,13.,27.))
			|| prop_beam(p,d,vec3(-14.,-10.,19.),vec3(14.,-10.,18.),2.)
			|| prop_beam(p,d,vec3(-14.,-10.,19.),vec3(-14.,10.,19.),2.)
			|| prop_beam(p,d,vec3(-14.,11.,17.),vec3(5.,11.,14.),2.);
	}
	if (kind==4) {
		// The foot is much narrower than the belly: do not cast
		// the belly's maximum radius all the way down to the ground.
		return prop_frustum(p,d,0.,5.,5.,7.3)
			|| prop_frustum(p,d,5.,11.,7.3,10.)
			|| prop_frustum(p,d,11.,19.,10.,11.)
			|| prop_frustum(p,d,19.,25.,11.,9.8)
			|| prop_frustum(p,d,25.,32.,9.8,4.2)
			|| prop_frustum(p,d,32.,35.,4.2,6.5)
			|| prop_frustum(p,d,35.,37.6,6.5,6.5);
	}
	if (kind==5) {
		return prop_coffin(p,d,0.,3.,vec2(28.,15.))
			|| prop_coffin(p,d,3.,25.,vec2(26.5,13.3))
			|| prop_coffin(p,d,25.,28.,vec2(28.,15.))
			|| prop_coffin(p,d,28.,31.5,vec2(27.5,14.4))
			|| prop_coffin(p,d,31.5,35.8,vec2(25.5,12.5));
	}
	if (kind==6) {
		return prop_box_hit(p,d,vec3(-9.8,-12.,0.),vec3(9.8,12.,4.))
			|| prop_taper_box(p,d,3.,49.,vec2(9.4,8.),vec2(9.4,11.8))
			|| prop_taper_box(p,d,49.,63.,vec2(9.4,11.8),vec2(9.4,10.))
			|| prop_taper_box(p,d,63.,70.,vec2(9.4,10.),vec2(9.4,6.4));
	}
	if (kind==7) {
		// Open tripod below a high bowl, not a floor-solid cylinder.
		for (int i=0;i<3;i++) {
			float theta=float(i)*2.0943951;
			vec2 v=vec2(cos(theta),sin(theta));
			if (prop_beam(p,d,vec3(v*12.5,0.),vec3(v*6.,23.),1.8)) return true;
		}
		return prop_frustum(p,d,21.,27.,5.,10.5)
			|| prop_frustum(p,d,27.,32.,10.5,13.)
			|| prop_frustum(p,d,32.,34.3,13.,13.);
	}
	if (kind==8) return prop_crate(p,d) || prop_crate(p-vec3(1.,-2.,30.),d);
	if (kind==9) {
		return prop_crate(p-vec3(0.,-13.4,0.),d)
			|| prop_crate(p-vec3(0.,13.4,0.),d)
			|| prop_crate(p-vec3(1.,0.,30.),d);
	}
	if (kind==10) {
		return prop_crate(p-vec3(0.,-26.8,0.),d) || prop_crate(p,d)
			|| prop_crate(p-vec3(0.,26.8,0.),d)
			|| prop_crate(p-vec3(1.,-13.4,30.),d)
			|| prop_crate(p-vec3(-1.,13.4,30.),d);
	}
	if (kind==11) return prop_cask(p,d,0.,16.) || prop_cradle(p,d,0.);
	if (kind==12) {
		for (int i=0;i<3;i++) {
			float y=float(i-1)*25.;
			if (prop_cask(p,d,y,16.) || prop_cradle(p,d,y)) return true;
		}
		return prop_cask(p,d,-12.5,37.5) || prop_cask(p,d,12.5,37.5) || prop_cask(p,d,0.,59.);
	}
	// Overturned furniture keeps genuine negative-space shadows.
	if (kind==13) {
		// Sideways table: the formerly horizontal perforated slab
		// stands on edge, with the remaining legs projecting out.
		// Two boards and interrupted central slats leave open holes.
		return prop_box_hit(p,d,vec3(-16.,-20.,0.),vec3(-12.,-14.,31.))
			|| prop_box_hit(p,d,vec3(-16.,14.,0.),vec3(-12.,20.,31.))
			|| prop_box_hit(p,d,vec3(-16.,-14.,0.),vec3(-12.,14.,8.))
			|| prop_box_hit(p,d,vec3(-16.,-14.,24.),vec3(-12.,14.,31.))
			|| prop_box_hit(p,d,vec3(-16.,-5.,8.),vec3(-12.,0.,24.))
			|| prop_box_hit(p,d,vec3(-12.,-18.,2.),vec3(20.,-14.,6.))
			|| prop_box_hit(p,d,vec3(-12.,14.,2.),vec3(20.,18.,6.))
			|| prop_box_hit(p,d,vec3(-12.,-18.,24.),vec3(19.,-14.,28.));
	}
	if (kind==14) return prop_box_hit(p,d,vec3(-10.,-10.,15.),vec3(10.,10.,19.))
		|| prop_box_hit(p,d,vec3(-10.,-10.,0.),vec3(-7.,-7.,39.))
		|| prop_box_hit(p,d,vec3(7.,-10.,0.),vec3(10.,-7.,26.))
		|| prop_box_hit(p,d,vec3(-10.,7.,0.),vec3(-7.,10.,16.))
		|| prop_box_hit(p,d,vec3(7.,7.,7.),vec3(10.,10.,9.))
		|| prop_box_hit(p,d,vec3(-10.,-9.,32.),vec3(8.,-6.,36.));
	if (kind==15) return prop_box_hit(p,d,vec3(-35.,-14.,0.),vec3(35.,14.,24.))
		|| prop_box_hit(p,d,vec3(-35.,-14.,24.),vec3(-28.,14.,30.));
	if (kind==16) return prop_box_hit(p,d,vec3(-19.,-13.,0.),vec3(-15.,13.,4.))
		|| prop_box_hit(p,d,vec3(15.,-13.,0.),vec3(19.,13.,4.))
		|| prop_box_hit(p,d,vec3(-19.,-4.,4.),vec3(-15.,4.,64.))
		|| prop_box_hit(p,d,vec3(15.,-4.,4.),vec3(19.,4.,64.))
		|| prop_box_hit(p,d,vec3(-15.,-5.,53.),vec3(15.,5.,57.))
		|| prop_box_hit(p,d,vec3(-15.,-5.,60.),vec3(15.,5.,64.))
		|| prop_box_hit(p,d,vec3(-15.,-8.,18.),vec3(15.,8.,22.));
	if (kind==17) return prop_box_hit(p,d,vec3(-24.,-9.,16.),vec3(-3.,9.,21.))
		|| prop_box_hit(p,d,vec3(1.,-9.,16.),vec3(24.,9.,21.))
		|| prop_box_hit(p,d,vec3(-19.,-7.,0.),vec3(-15.,7.,16.))
		|| prop_box_hit(p,d,vec3(15.,-7.,0.),vec3(19.,7.,16.));
	if (kind==18) return prop_box_hit(p,d,vec3(-11.,-9.,0.),vec3(-7.,9.,16.))
		|| prop_box_hit(p,d,vec3(-7.,-7.,1.),vec3(14.,-4.,4.))
		|| prop_box_hit(p,d,vec3(-7.,4.,1.),vec3(14.,7.,4.));
	if (kind==19) return prop_box_hit(p,d,vec3(-12.,-2.,0.),vec3(12.,2.,4.))
		|| prop_box_hit(p,d,vec3(-2.,-10.,0.),vec3(2.,10.,4.))
		|| prop_box_hit(p,d,vec3(-3.,-3.,4.),vec3(3.,3.,32.))
		|| prop_box_hit(p,d,vec3(-13.,-11.,28.),vec3(13.,11.,40.));
	if (kind==20) {
		// Three flush lower boxes, offset rotated crate above them.
		vec3 upper=p-vec3(2.,-2.,30.);
		vec2 f=vec2(.9659258,.2588190), s=vec2(-f.y,f.x);
		return prop_crate(p-vec3(13.,-13.,0.),d)
			|| prop_crate(p-vec3(13.,13.,0.),d)
			|| prop_crate(p-vec3(-13.,0.,0.),d)
			|| prop_crate(vec3(dot(upper.xy,f),dot(upper.xy,s),upper.z),
				vec3(dot(d.xy,f),dot(d.xy,s),d.z));
	}
	if (kind==21) return prop_cask(p,d,-12.5,16.) || prop_cradle(p,d,-12.5)
		|| prop_cask(p,d,12.5,16.) || prop_cradle(p,d,12.5)
		|| prop_cask(p,d,0.,37.5);
	if (kind==22) {
		// Spinning-wheel frame, treadled foot pieces and a true sparse
		// rim/spokes. Never use a solid disk or floor-filled rectangle.
		if (prop_box_hit(p,d,vec3(-19.,-3.,0.),vec3(19.,3.,4.))
			|| prop_box_hit(p,d,vec3(-14.,-10.,0.),vec3(-10.,10.,4.))
			|| prop_box_hit(p,d,vec3(10.,-10.,0.),vec3(14.,10.,4.))
			|| prop_box_hit(p,d,vec3(-19.,-8.,9.),vec3(19.,8.,13.))
			|| prop_box_hit(p,d,vec3(9.,-3.,13.),vec3(17.,3.,26.))) return true;
		vec3 center=vec3(-6.,0.,27.);
		for (int i=0;i<12;i++) {
			float a=float(i)*.5235988, b=float(i+1)*.5235988;
			vec3 e0=center+vec3(cos(a)*13.,0.,sin(a)*13.);
			vec3 e1=center+vec3(cos(b)*13.,0.,sin(b)*13.);
			if (prop_beam(p,d,e0,e1,1.)) return true;
			if (i%2==0 && i!=4 && prop_beam(p,d,center,e0,.75)) return true;
		}
	}
	return false;
}
