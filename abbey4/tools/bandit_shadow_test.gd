extends SceneTree

# Real gameplay caster binding + production visibility include rays.
# The four archived mesh atlas species and sole black-demon cylinder are
# tested by enemy_shadow_binding_test / enemy_shadow_voxel_test unchanged.
const B=preload("res://bandit_enemy.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
func sample()->int:
	for s in 1000:
		if B.roll(s,0).shield!="":return s
	return -1
func run()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false);game.set_physics_process(false);game.enemies.clear()
	var d=game.Devil.new();game._configure_enemy(d,"bandit",sample(),0);d.pos=Vector2(802,320);game.enemies.append(d)
	for state:String in ["idle","walk","guard","wind","recover"]:
		for heading in 8:
			d.mode=state;d.timer=.22;d.bandit_data.face=Vector2.from_angle(heading*TAU/8.);d.strike=d.bandit_data.face
			game._bind_actor_shadows()
			var shape:=B.shadow_shape(d,game.clock)
			var poses:PackedInt32Array=game.light.get_shader_parameter("actor_shadow_pose")
			var bodies:PackedVector4Array=game.light.get_shader_parameter("actor_shadow_body")
			var axes:PackedVector4Array=game.light.get_shader_parameter("actor_shadow_axis")
			check(poses[0]==int(shape.pose) and poses[0]<=-2 and Vector2(bodies[0].x,bodies[0].y)==d.pos and Vector2(axes[0].x,axes[0].y).distance_to(Vector2(shape.face))<.001 and is_equal_approx(axes[0].w,float(shape.height)),"Exact actual bandit human pose registration %s/%d"%[state,heading])
	d.hp=0.;game._bind_actor_shadows()
	check(int(game.light.get_shader_parameter("actor_shadow_count"))==0,"Dead human leaves no dynamic shadow")
	if DisplayServer.get_name()=="headless":
		print("Bandit shadow binding audit: ",checks," checks, ",failures," failures")
		quit(failures);return
	# The direct visibility rays below use the production shader include,
	# with known physical local coordinates (forward X, lateral Y, height Z).
	var view=SubViewport.new();view.size=Vector2i(16,1);view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var rect=ColorRect.new();rect.size=Vector2(16,1);view.add_child(rect)
	var mat=ShaderMaterial.new();var sh=Shader.new()
	sh.code="""shader_type canvas_item;
render_mode unshaded;
#include "res://lantern_visibility.gdshaderinc"
uniform vec3 proof_src[16];
uniform vec3 proof_dst[16];

void fragment() {
	int i=clamp(int(UV.x*16.),0,15);
	vec3 source=proof_src[i], target=proof_dst[i];
	float v=actor_visibility(source.xy,target.xy,-1,vec2(source.z,target.z));
	if(i==15) v=actor_visibility_from(source.xy,target.xy,-1,0,vec2(source.z,target.z));
	COLOR=vec4(vec3(v),1.);
}"""
	mat.shader=sh;rect.material=mat
	var bodies:=PackedVector4Array([Vector4(0,0,18,20)]);bodies.resize(12)
	var axes:=PackedVector4Array([Vector4(1,0,0,72)]);axes.resize(12)
	var poses:=PackedInt32Array([-2]);poses.resize(12)
	mat.set_shader_parameter("actor_shadow_count",1);mat.set_shader_parameter("actor_shadow_body",bodies);mat.set_shader_parameter("actor_shadow_axis",axes);mat.set_shader_parameter("actor_shadow_pose",poses)
	var src:=PackedVector3Array();var dst:=PackedVector3Array()
	# gap, left leg, right leg, torso, head, outside head, arm, exterior,
	# fixture already within torso, actor behind source, ray ends before body,
	# shield edge, right arm exterior, upper neck, body edge, self-lamp.
	var points:=[Vector2(0,12),Vector2(-5,12),Vector2(5,12),Vector2(0,43),Vector2(0,65),Vector2(13,65),Vector2(11,39),Vector2(40,39),Vector2(0,43),Vector2(0,43),Vector2(0,43),Vector2(-15,38),Vector2(15,38),Vector2(0,56),Vector2(4,64),Vector2(0,43)]
	for i in points.size():
		var p:Vector2=points[i]
		src.append(Vector3(0 if i==8 else (30 if i==9 else -50),p.x,p.y))
		dst.append(Vector3(-25 if i==10 else 50,p.x,p.y))
	mat.set_shader_parameter("proof_src",src);mat.set_shader_parameter("proof_dst",dst)
	for frame in 2:await process_frame;await RenderingServer.frame_post_draw
	var idle:=view.get_texture().get_image()
	var v:=PackedFloat32Array()
	for i in 16:v.append(idle.get_pixel(i,0).r)
	check(v[0]>.85 and v[1]<.1 and v[2]<.1,"Human shadow has separate legs with real lit gap, not a solid cylinder")
	check(v[3]<.1 and v[4]<.1 and v[5]>.85 and v[6]<.1 and v[7]>.85,"Torso, head, shoulders and empty exterior are distinct volumes")
	check(v[8]>.9 and v[9]>.9 and v[10]>.9 and v[15]>.9,"Finite rays respect source, receiver, and self-light ownership")
	poses[0]=-9 # guard with shield on anatomical left
	mat.set_shader_parameter("actor_shadow_pose",poses)
	for frame in 2:await process_frame;await RenderingServer.frame_post_draw
	var left:=view.get_texture().get_image()
	poses[0]=-13 # guard with shield on anatomical right
	mat.set_shader_parameter("actor_shadow_pose",poses)
	for frame in 2:await process_frame;await RenderingServer.frame_post_draw
	var right:=view.get_texture().get_image()
	check(left.get_pixel(11,0).r<.1 and left.get_pixel(12,0).r>.65 and right.get_pixel(12,0).r<.1 and right.get_pixel(11,0).r>.65,"Shield volume shadows correct side and switches with weapon hand")
	poses[0]=-1;mat.set_shader_parameter("actor_shadow_pose",poses)
	for frame in 2:await process_frame;await RenderingServer.frame_post_draw
	var demon:=view.get_texture().get_image()
	check(demon.get_pixel(0,0).r<.1 and v[0]>.85,"Small demon keeps its original cylinder; human does not use it")
	print("Bandit shadow GPU audit: ",checks," checks, ",failures," failures")
	quit(failures)