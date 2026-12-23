shader_type canvas_item;

// Native receiver tags from the actual paired pigment/material draw pass.
// The cue stays visible through every wall/prop and in darkness, but the
// visible silhouette of the knight and all his equipped items draws over it.
uniform sampler2D surfaces : filter_nearest, repeat_disable;

void fragment() {
	float tag=texture(surfaces,SCREEN_UV).b;
	if (tag>.375 && tag<.475) discard;
}
