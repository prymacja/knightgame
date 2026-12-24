extends SceneTree
# Real GPU trace compared against independent dense CPU ray sampling of
# the unmodified model-derived atlas. Validates all four species, pose
# changes and direction rotation using the production include.
const DATA=preload("res://art/enemy_shadow_voxels.res")
const Kind=preload("res://enemy_kind.gd")
const SIZE=32
var failures:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void:
	run.call_deferred()
func cpu_hit(raw:PackedByteArray,width:int,pose:int,src:Vector3,target:Vector3,facing:Vector2)->bool:
	var side=Vector2(-facing.y,facing.x)
	var a=Vector3(Vector2(src.x,src.y).dot(facing),Vector2(src.x,src.y).dot(side),src.z)
	var b=Vector3(Vector2(target.x,target.y).dot(facing),Vector2(target.x,target.y).dot(side),target.z)
	var n=ceili(a.distance_to(b)*4.)
	var tile:=Vector2i((pose-1)%16,(pose-1)/16)*48
	for i in range(n+1):
		var p=a.lerp(b,float(i)/n)
		var q=Vector3i(((p+Vector3(96,96,16))/4.).floor())
		if q.x<0 or q.y<0 or q.z<0 or q.x>=48 or q.y>=48 or q.z>=32: continue
		var idx=((tile.y+q.y)*width+tile.x+q.x)*4+q.z/8
		if (raw[idx]&(1<<(q.z%8)))!=0: return true
	return false
func run()->void:
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	var tex:Texture2D=DATA.get_meta("texture")
	var im=tex.get_image()
	var raw=im.get_data()
	var view=SubViewport.new()
	view.size=Vector2i(SIZE,SIZE)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var rect=ColorRect.new()
	rect.size=Vector2(SIZE,SIZE)
	view.add_child(rect)
	var mat=ShaderMaterial.new()
	var sh=Shader.new()
	sh.code="""shader_type canvas_item;
render_mode unshaded;
#include "res://lantern_visibility.gdshaderinc"
uniform vec2 proof_source;
uniform float proof_span=256.;
void fragment() {
	vec2 target=(UV-.5)*proof_span;
	float light=actor_visibility(proof_source,target,-1,vec2(90.,0.));
	COLOR=vec4(vec3(light),1.);
}"""
	mat.shader=sh
	rect.material=mat
	mat.set_shader_parameter("actor_shadow_voxels",tex)
	mat.set_shader_parameter("actor_shadow_count",1)
	var src=Vector2(0,-120)
	mat.set_shader_parameter("proof_source",src)
	var models:Dictionary=DATA.get_meta("models")
	var kinds:Array=["penitent","cantor","dragon","drake"]
	for id:String in Kind.NEW_IDS:
		var family:=Kind.family(id)
		if family not in kinds:kinds.append(family)
	for kind:String in kinds:
		var model:Dictionary=models[kind]
		var ids:Array=[0,model.bounds.size()-12]
		var span:=256.
		if Kind.new_creature(kind):
			var registered:Resource=load("res://art/%s_turn.tres"%kind)
			var strike:Vector2i=registered.get_meta("clips")["Strike"]
			ids=[0,strike.x+floori(strike.y*float(Kind.profile(kind).contact_phase))]
			span=128. if kind not in ["bear","boar"] else 192.
		mat.set_shader_parameter("proof_span",span)
		var mask_hashes:Array[int]=[]
		for frame:int in ids:
			var box:Array=model.bounds[frame]
			var pose=int(model.first)+frame+1
			for turn:int in ([0] if kind=="bat_swarm" else [0,2]):
				var f=Vector2.from_angle(turn*TAU/8.)
				var bodies=PackedVector4Array([Vector4(0,0,maxf(absf(box[0]),absf(box[3])),maxf(absf(box[1]),absf(box[4])))])
				var forms=PackedVector4Array([Vector4(f.x,f.y,box[2],box[5])])
				var poses=PackedInt32Array([pose])
				bodies.resize(12);forms.resize(12);poses.resize(12)
				mat.set_shader_parameter("actor_shadow_body",bodies)
				mat.set_shader_parameter("actor_shadow_axis",forms)
				mat.set_shader_parameter("actor_shadow_pose",poses)
				await process_frame
				await RenderingServer.frame_post_draw
				await process_frame
				await RenderingServer.frame_post_draw
				var img=view.get_texture().get_image()
				var mismatches=0
				var dark=0
				var expected_dark=0
				for y in SIZE:
					for x in SIZE:
						var target=(Vector2(x+.5,y+.5)/SIZE-Vector2(.5,.5))*span
						var expect=cpu_hit(raw,im.get_width(),pose,Vector3(src.x,src.y,90),Vector3(target.x,target.y,0),f)
						var gpu=img.get_pixel(x,y).r<.5
						if expect: expected_dark+=1
						if gpu: dark+=1
						if gpu!=expect: mismatches+=1
				mask_hashes.append(hash(img.get_data()))
				check(dark>5 and dark<SIZE*SIZE-5 and expected_dark>5,"%s %d/%d contains actual silhouette and open light"%[kind,frame,turn])
				check(mismatches<=5,"%s %d/%d real GPU disagrees with dense CPU rays at %d pixels"%[kind,frame,turn,mismatches])
				print(kind," pose ",frame," heading ",turn," dark ",dark,"/ CPU ",expected_dark," differences ",mismatches)
		if kind=="bat_swarm":
			check(mask_hashes[0]!=mask_hashes[1],"Swarm scattered airborne shadow changes with individual bat poses")
		else:
			check(mask_hashes[0]!=mask_hashes[1] and mask_hashes[0]!=mask_hashes[2],kind+" shadow changes with real mesh yaw and animation")
	print("Enemy shadow voxel GPU audit: ",checks," checks; failures ",failures)
	quit(failures)
