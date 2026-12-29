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
func cpu_hit(raw:PackedByteArray,width:int,pose:int,src:Vector3,target:Vector3,facing:Vector2,density:=4.)->bool:
	var side=Vector2(-facing.y,facing.x)
	var a=Vector3(Vector2(src.x,src.y).dot(facing),Vector2(src.x,src.y).dot(side),src.z)
	var b=Vector3(Vector2(target.x,target.y).dot(facing),Vector2(target.x,target.y).dot(side),target.z)
	var n=ceili(a.distance_to(b)*density)
	var tile:=Vector2i((pose-1)%16,(pose-1)/16)*48
	for i in range(n+1):
		var p=a.lerp(b,float(i)/n)
		var q=Vector3i(((p+Vector3(96,96,16))/4.).floor())
		if q.x<0 or q.y<0 or q.z<0 or q.x>=48 or q.y>=48 or q.z>=32: continue
		var idx=((tile.y+q.y)*width+tile.x+q.x)*4+q.z/8
		if (raw[idx]&(1<<(q.z%8)))!=0: return true
	return false
# An exact, independent 3D segment/occupied-voxel-box oracle for the
# handful of rays that even dense sampling misses. Unlike the shader's
# XY DDA with vertical bit bands, this intersects whole cuboids. A pure
# tangent is mathematically ambiguous at native pixel precision; either
# closed-surface convention is valid there, never along a real segment.
func cpu_box_hit(raw:PackedByteArray,width:int,pose:int,src:Vector3,target:Vector3,facing:Vector2,closed:bool)->bool:
	var side:=Vector2(-facing.y,facing.x)
	var a:=Vector3(Vector2(src.x,src.y).dot(facing),Vector2(src.x,src.y).dot(side),src.z)
	var b:=Vector3(Vector2(target.x,target.y).dot(facing),Vector2(target.x,target.y).dot(side),target.z)
	var ray:=b-a
	var tile:=Vector2i((pose-1)%16,(pose-1)/16)*48
	for y in 48:
		for x in 48:
			var offset:=((tile.y+y)*width+tile.x+x)*4
			if (raw[offset]|raw[offset+1]|raw[offset+2]|raw[offset+3])==0:continue
			var enter:=0.
			var leave:=1.
			var low:=Vector2(x*4-96,y*4-96)
			var xy_valid:=true
			for axis in 2:
				if absf(ray[axis])<.0000001:
					if a[axis]<low[axis] or a[axis]>low[axis]+4.:xy_valid=false
				else:
					var v0:float=(low[axis]-a[axis])/ray[axis]
					var v1:float=(low[axis]+4.-a[axis])/ray[axis]
					enter=maxf(enter,minf(v0,v1));leave=minf(leave,maxf(v0,v1))
			if not xy_valid or leave<enter-.000001:continue
			for z in 32:
				if (raw[offset+z/8]&(1<<(z%8)))==0:continue
				var z0:=float(z*4-16)
				var first:=enter
				var last:=leave
				if absf(ray.z)<.0000001:
					if a.z<z0 or a.z>z0+4.:continue
				else:
					var t0:float=(z0-a.z)/ray.z
					var t1:float=(z0+4.-a.z)/ray.z
					first=maxf(first,minf(t0,t1));last=minf(last,maxf(t0,t1))
				if (last>=first-.000001 if closed else last>first+.000001):return true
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
uniform float proof_height=90.;
void fragment() {
	vec2 target=(UV-.5)*proof_span;
	float light=actor_visibility(proof_source,target,-1,vec2(proof_height,0.));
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
	kinds.append_array(Kind.BOSS_IDS)
	if "--chief-only" in OS.get_cmdline_user_args():kinds=["dog_chieftain"]
	if "--drake-only" in OS.get_cmdline_user_args():kinds=["drake"]
	if "--bee-only" in OS.get_cmdline_user_args():kinds=["bee_swarm"]
	for kind:String in kinds:
		var model:Dictionary=models[kind]
		var ids:Array=[0,model.bounds.size()-12]
		var span:=256.
		var actual_scale:=2. if kind=="dog_chieftain" else 1.
		var proof_height:=90.*actual_scale
		src=Vector2(0,-120)*actual_scale
		mat.set_shader_parameter("proof_source",src)
		mat.set_shader_parameter("proof_height",proof_height)
		mat.set_shader_parameter("actor_shadow_double_mask",1 if kind=="dog_chieftain" else 0)
		if kind=="dog_chieftain":
			var registered:Resource=load("res://art/dog_chieftain_turn.tres")
			var clips:Dictionary=registered.get_meta("clips")
			ids=[0,int(clips.Smash.x)+6,int(clips.Stab.x)+6]
			span=384.
		elif Kind.new_creature(kind):
			var registered:Resource=load("res://art/%s_turn.tres"%kind)
			var strike:Vector2i=registered.get_meta("clips")["Strike"]
			ids=[0,strike.x+floori(strike.y*float(Kind.profile(kind).contact_phase))]
			span=128. if kind not in ["bear","boar"] else 192.
		mat.set_shader_parameter("proof_span",span)
		mat.set_shader_parameter("actor_shadow_soft_mask",1 if Kind.loose_swarm(kind) else 0)
		var mask_hashes:Array[int]=[]
		for frame:int in ids:
			var box:Array=model.bounds[frame]
			var pose=int(model.first)+frame+1
			for turn:int in ([0] if Kind.loose_swarm(kind) else [0,2]):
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
				var tangents:=0
				for y in SIZE:
					for x in SIZE:
						var target=(Vector2(x+.5,y+.5)/SIZE-Vector2(.5,.5))*span
						var expect=cpu_hit(raw,im.get_width(),pose,Vector3(src.x,src.y,proof_height)/actual_scale,Vector3(target.x,target.y,0)/actual_scale,f)
						var shade:=img.get_pixel(x,y).r
						var gpu:=shade<(.8 if Kind.loose_swarm(kind) else .5)
						# Independently refine only disagreeing near-boundary
						# dense samples to avoid missing thin grazing voxels.
						if gpu!=expect:expect=cpu_hit(raw,im.get_width(),pose,Vector3(src.x,src.y,proof_height)/actual_scale,Vector3(target.x,target.y,0)/actual_scale,f,16.)
						if gpu!=expect:
							var strict:=cpu_box_hit(raw,im.get_width(),pose,Vector3(src.x,src.y,proof_height)/actual_scale,Vector3(target.x,target.y,0)/actual_scale,f,false)
							var closed:=cpu_box_hit(raw,im.get_width(),pose,Vector3(src.x,src.y,proof_height)/actual_scale,Vector3(target.x,target.y,0)/actual_scale,f,true)
							if strict!=closed:
								tangents+=1
								expect=gpu
							else:expect=strict
						if expect: expected_dark+=1
						if gpu: dark+=1
						if gpu!=expect: mismatches+=1
						if Kind.loose_swarm(kind) and gpu and absf(shade-.62)>.02:mismatches+=1
				mask_hashes.append(hash(img.get_data()))
				check(dark>5 and dark<SIZE*SIZE-5 and expected_dark>5,"%s %d/%d contains actual silhouette and open light"%[kind,frame,turn])
				check(mismatches<=5,"%s %d/%d real GPU disagrees with dense CPU rays at %d pixels"%[kind,frame,turn,mismatches])
				print(kind," pose ",frame," heading ",turn," dark ",dark,"/ CPU ",expected_dark," differences ",mismatches," native tangencies ",tangents)
				if kind=="bee_swarm":
					# Retire only this cloud's existing soft opacity; geometry,
					# ray registration and all preceding solid/bat cases stay.
					var fades:=PackedFloat32Array();fades.resize(12);fades[0]=.5
					mat.set_shader_parameter("actor_shadow_bee_fade",fades)
					await process_frame;await RenderingServer.frame_post_draw
					await process_frame;await RenderingServer.frame_post_draw
					var half:Image=view.get_texture().get_image()
					fades[0]=1.;mat.set_shader_parameter("actor_shadow_bee_fade",fades)
					await process_frame;await RenderingServer.frame_post_draw
					await process_frame;await RenderingServer.frame_post_draw
					var clear:Image=view.get_texture().get_image()
					var valid:=true
					for y in SIZE:
						for x in SIZE:
							var expected:=lerpf(img.get_pixel(x,y).r,1.,.5)
							if absf(half.get_pixel(x,y).r-expected)>.008 or clear.get_pixel(x,y).r<.999:valid=false
					check(valid,"Dispersing bee shadow fades existing ray opacity to clear light")
					fades[0]=0.;mat.set_shader_parameter("actor_shadow_bee_fade",fades)
		if Kind.loose_swarm(kind):
			check(mask_hashes[0]!=mask_hashes[1],"Swarm scattered airborne shadow changes with individual bat poses")
		else:
			check(mask_hashes[0]!=mask_hashes[1] and mask_hashes[0]!=mask_hashes[2],kind+" shadow changes with real mesh yaw and animation")
	print("Enemy shadow voxel GPU audit: ",checks," checks; failures ",failures)
	quit(failures)
