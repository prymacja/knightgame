shader_type canvas_item;
render_mode unshaded;

uniform sampler2D biome : filter_nearest;
uniform sampler2D settlement : filter_nearest;
uniform sampler2D roads : filter_nearest;
uniform sampler2D shore : filter_nearest;
uniform vec2 margin;
uniform sampler2D forest_floor : source_color, filter_nearest, repeat_enable;
uniform sampler2D grass : source_color, filter_nearest, repeat_enable;
uniform sampler2D wheatfield : source_color, filter_nearest, repeat_enable;
uniform sampler2D dirt_path : source_color, filter_nearest, repeat_enable;
uniform sampler2D cobblestone : source_color, filter_nearest, repeat_enable;
uniform sampler2D cobble_road : source_color, filter_nearest, repeat_enable;
uniform sampler2D river : source_color, filter_nearest, repeat_enable;
uniform sampler2D lake : source_color, filter_nearest, repeat_enable;

void fragment() {
	vec2 extent = vec2(textureSize(biome, 0));
	vec2 point = floor(UV * (extent + 2.0 * margin) - margin) + 0.5;
	vec2 field = point / extent;
	vec2 p = point / 96.0;
	vec3 b = texture(biome, field).rgb;
	vec3 forest = texture(forest_floor, p).rgb;
	vec3 meadow = texture(grass, p).rgb;
	vec3 dirt = texture(dirt_path, p).rgb;
	vec3 paving = texture(cobblestone, p).rgb;
	vec3 street = texture(cobble_road, p).rgb;
	vec3 land = forest * (b.r + b.g) - b.r * (9.0 / 255.0) + meadow * b.b
		+ texture(wheatfield, p).rgb * max(0.0, 1.0 - dot(b, vec3(1.0)));
	vec3 town = texture(settlement, field).rgb;
	land = mix(land, mix(meadow, dirt, 0.18), town.b);
	land = mix(land, mix(paving, street, 0.32 * town.g), town.r);
	vec3 road = texture(roads, field).rgb;
	land = mix(land, dirt, max(road.r, road.b * 0.5) * (1.0 - town.r));
	land = mix(land, street, road.g);
	vec3 bank = texture(shore, field).rgb;
	float depth = bank.r * 8.0 - 4.0;
	land = mix(land, mix(land, dirt, 0.43) - 6.0/255.0, bank.b);
	vec3 water = mix(texture(river, p).rgb, texture(lake, p).rgb, bank.g);
	water = mix(water, vec3(81., 92., 70.)/255., 0.34 * (1.0 - smoothstep(-1., 2., depth)));
	vec3 ground = mix(land, water, smoothstep(-0.7, 0.7, depth));
	COLOR = vec4(ground, 1.0);
}
