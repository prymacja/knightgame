shader_type canvas_item;
render_mode unshaded;
uniform float span = .5;

#include "res://crest.gdshaderinc"
void fragment() {
	// Zoom one already-lit, registered image. Only mix adjacent texels
	// at the projected boundary, keeping the pixel interiors sharp.
	vec2 p=((UV-.5)*span+.5)/TEXTURE_PIXEL_SIZE;
	vec2 delta=fract(p)-.5;
	vec2 edge=sign(delta)*max(vec2(0.),.5-(.5-abs(delta))/span);
	vec2 uv=(floor(p)+.5+edge)*TEXTURE_PIXEL_SIZE;
	vec3 ink=heraldry(texture(TEXTURE,uv).rgb,p);
	COLOR=vec4(ink,1.);
}
