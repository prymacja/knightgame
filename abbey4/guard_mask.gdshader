shader_type canvas_item;
uniform sampler2D surfaces : filter_nearest, repeat_disable;

uniform int foreground_walls;
uniform bool expedition = false;
uniform vec4 guard_ink : source_color;
uniform vec4 guard_shadow : source_color;
uniform int notches = 0;
uniform float fill = 1.;
uniform bool behind_knight = false;

bool is_wall(vec2 uv) {
	vec3 data=texture(surfaces,uv).rgb;
	int index=int(round(data.g*32.))-1;
	if (expedition && data.b>.93 && index>=26) return true;
	if (data.b<=.93 || index<0 || index>=15) return false;
	return (foreground_walls & (1<<index))!=0;
}

void fragment() {
	if (notches>0) {
		// Inset ribs track the same shield texture through depleted crops.
		float rib=step(.77,fract(UV.x*float(notches)));
		COLOR.rgb*=mix(guard_ink.rgb,guard_shadow.rgb,rib);
	}
	vec2 screen=SCREEN_UV;
	vec3 mask=texture(surfaces,screen).rgb;
	if (mask.b>.475 && mask.b<.575) discard;
	if (behind_knight && mask.b>.375 && mask.b<.475) discard;
	if (expedition) {
		// One composite per pixel, including where the shield is depleted.
		if (abs(UV.x-.5)>fill*.5) COLOR*=vec4(.64,.64,.64,.52);
		if (is_wall(screen) || abs(mask.b-.18)<.004) COLOR.a*=.5;
	} else {
		// Drop isolated endpoints where the arc just grazes a wall.
		vec2 cell=1./vec2(textureSize(surfaces,0));
		if (is_wall(screen+vec2(cell.x,0.)) || is_wall(screen-vec2(cell.x,0.))
			|| is_wall(screen+vec2(0.,cell.y)) || is_wall(screen-vec2(0.,cell.y))) discard;
		// A tip can reach past a narrow wall. Test the segment from the
		// centred knight to this fragment, including the wall's far edge.
		for (int i=0;i<16;i++) {
			vec2 uv=mix(screen,vec2(.5),float(i)/16.);
			if (is_wall(uv)) discard;
		}
	}
}
