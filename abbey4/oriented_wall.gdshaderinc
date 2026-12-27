#ifndef KNIGHTGAME_ORIENTED_WALL
#define KNIGHTGAME_ORIENTED_WALL
// Only a registered rotated partition sets its bit. Box arrays still
// contain conservative AABBs and preserve the original wall owner indices.
uniform int diagonal_wall_mask=0;
uniform vec4 diagonal_wall_forms[15];
bool diagonal_wall(int id) {
	return id>=0 && id<15 && (diagonal_wall_mask & (1<<id))!=0;
}
vec2 diagonal_local_vector(vec2 v,int id) {
	vec2 axis=diagonal_wall_forms[id].xy;
	return vec2(dot(v,axis),dot(v,vec2(-axis.y,axis.x)));
}
vec2 diagonal_world_vector(vec2 v,int id) {
	vec2 axis=diagonal_wall_forms[id].xy;
	return v.x*axis+v.y*vec2(-axis.y,axis.x);
}
vec2 diagonal_local_point(vec2 p,vec4 box,int id) {
	return diagonal_local_vector(p-(box.xy+box.zw)*.5,id);
}
vec4 diagonal_local_box(int id) {
	vec2 half_size=diagonal_wall_forms[id].zw;
	return vec4(-half_size,half_size);
}
#endif
