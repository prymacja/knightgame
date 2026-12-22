#include "res://crest.gdshaderinc"
void fragment() {
	// Keep the same crop and pixel boundary interpolation as zoom.gdshader.
	vec2 cell=TEXTURE_PIXEL_SIZE;
	vec2 pos=((UV-.5)*span+.5)/cell;
	vec2 d=fract(pos)-.5;
	vec2 uv=(floor(pos)+.5+sign(d)*max(vec2(0.),.5-(.5-abs(d))/span))*cell;
	vec3 col=heraldry(texture(TEXTURE,uv).rgb,pos);
	float lum=dot(col,LUMA);
	if (lum<=.0001) {
		COLOR=vec4(0.,0.,0.,1.);
	} else {
		vec2 h=vec2(cell.x,0.), v=vec2(0.,cell.y);
		vec3 tag=texture(surfaces,uv).rgb;
		vec4 around=vec4(dot(texture(TEXTURE,uv-h).rgb,LUMA),dot(texture(TEXTURE,uv+h).rgb,LUMA),
			dot(texture(TEXTURE,uv-v).rgb,LUMA),dot(texture(TEXTURE,uv+v).rgb,LUMA));
		vec2 relief=vec2(dot(texture(pigment,uv-h).rgb-texture(pigment,uv+h).rgb,LUMA),
			dot(texture(pigment,uv-v).rgb-texture(pigment,uv+v).rgb,LUMA));
		SampleData s;
		s.p=floor(pos)+origin;
		s.rgb=col;
		s.grain=hash21(s.p);
		s.light=clamp(sqrt(lum)*1.25,0.,1.);
		s.soft=clamp(sqrt(.36*lum+.16*dot(around,vec4(1.)))*1.25,0.,1.);
		// Separate broad shading from the original fine paving pattern.
		vec3 near_color=texture(TEXTURE,uv+h*3.).rgb+texture(TEXTURE,uv-h*3.).rgb
			+texture(TEXTURE,uv+v*3.).rgb+texture(TEXTURE,uv-v*3.).rgb;
		s.field=mix(s.soft,sqrt(dot(near_color,LUMA)*.25),.57)*smoothstep(0.,.14,s.light);
		s.ridge=clamp(dot(relief,vec2(-2.,-3.)),-1.,1.);
		s.edge=clamp(length(relief)*2.8+length(around.xz-around.yw)*1.4,0.,1.);
		s.hero=tag.b>.375 && tag.b<.475;
		s.foe=tag.b>.475 && tag.b<.92;
		s.stone=tag.b>.93;
		s.stain=float(tag.b>.295 && tag.b<.34);
		s.outline=0.;
		if (s.foe || s.hero) {
			vec4 sides=vec4(texture(surfaces,uv-h).b,texture(surfaces,uv+h).b,
				texture(surfaces,uv-v).b,texture(surfaces,uv+v).b);
			s.outline=float(any(greaterThan(abs(sides-tag.b),vec4(.09))));
		}
		vec3 result=paint(s);
		// Preserve the red enemy diagnostic and white combat signals.
		float signal_strength=smoothstep(.86,.99,min(col.r,min(col.g,col.b)));
		if (col.r>.94 && col.g<.06 && col.b<.06) signal_strength=1.;
		COLOR=vec4(mix(clamp(result,vec3(0.),vec3(1.)),col,signal_strength),1.);
	}
	// Transparent SubViewport color is already multiplied by coverage.
	vec4 cue=texture(cues,uv);
	COLOR.rgb=cue.rgb+COLOR.rgb*(1.-cue.a);
}
