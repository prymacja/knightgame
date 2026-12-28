extends RefCounted
## Articulated collapse of the original rig. The archived live animations
## and gathered wing morph remain exact; this helper is bake-only.
const Original=preload("res://tools/shadow_archive_poses.gd")
const FRAMES:=12
const FOLD:=[0.,.20,.57,.91,1.,1.,1.,1.,1.,1.,1.,1.]
const ROLL:=[0.,0.,.04,.16,.40,.70,.92,1.02,1.0,1.0,1.0,1.0]

static func rotate_bone(rig:Skeleton3D,name:String,axis:Vector3,angle:float)->void:
	var i:=rig.find_bone(name)
	if i<0:return
	var parent:=rig.get_bone_parent(i)
	var local_axis:=axis if parent<0 else (rig.get_bone_global_pose(parent).basis.inverse()*axis).normalized()
	rig.set_bone_pose_rotation(i,Quaternion(local_axis,angle)*rig.get_bone_pose_rotation(i))

static func set_pose(actor:Node3D,i:int,heading:float)->void:
	Original.set_pose(actor,"amphisbaena","Idle",0,heading)
	var rig:Skeleton3D=actor.find_children("*","Skeleton3D",true,false)[0]
	# Capture original grounded rest plane, then let the near leg buckle
	# first. Opposite anterior necks bend down independently.
	var rest:=lowest(actor)
	var fold:float=FOLD[i]
	for suffix:String in ["A","B"]:
		var side:=1. if suffix=="A" else -1.
		var bend:=fold*(1. if suffix=="A" else .78)
		for joint in 4:
			rotate_bone(rig,"Neck.%s.%d"%[suffix,joint],Vector3.BACK,side*bend*(.20 if joint==0 else .15))
		rotate_bone(rig,"Skull."+suffix,Vector3.BACK,side*.18*bend)
		rotate_bone(rig,"Jaw."+suffix,Vector3.BACK,side*.12*fold)
		rotate_bone(rig,"Thigh."+suffix,Vector3.BACK,-.48*bend)
		rotate_bone(rig,"Calf."+suffix,Vector3.BACK,.97*bend)
		rotate_bone(rig,"Hock."+suffix,Vector3.BACK,-.4*bend)
	# Roll around body longitudinal axis. Small oscillation is limited to
	# one impact rebound; the final frame is truly motionless.
	var longitudinal:=actor.basis.x.normalized()
	actor.basis=Basis(longitudinal,ROLL[i]*PI*.49)*actor.basis
	actor.position+=Vector3(longitudinal.z,0.,-longitudinal.x)*float(ROLL[i])*.66
	actor.position.y+=rest-lowest(actor)

static func vertices(actor:Node3D)->PackedVector3Array:
	var result:=PackedVector3Array()
	var parent:=actor.get_parent_node_3d()
	for mesh:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		var rig:=mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
		for s in mesh.mesh.get_surface_count():
			var a:=mesh.mesh.surface_get_arrays(s)
			var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			var posed:=PackedVector3Array();posed.resize(vs.size())
			for j in vs.size():
				var v:=vs[j]
				if mesh.mesh.has_meta("gathered_wing_vertices"):
					var target:PackedVector3Array=mesh.mesh.get_meta("gathered_wing_vertices")
					v=v.lerp(target[j],mesh.get_blend_shape_value(0))
				var total:=Vector3.ZERO
				var count:=bones.size()/vs.size()
				for k in count:
					var index:=bones[j*count+k]
					var w:=weights[j*count+k]
					if w<=0.:continue
					var bone:=mesh.skin.get_bind_bone(index)
					if bone<0:bone=rig.find_bone(mesh.skin.get_bind_name(index))
					total+=(rig.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(index)*v)*w
				posed[j]=parent.to_local(rig.global_transform*total)
			for j in range(0,ids.size(),3):
				var p:=posed[ids[j]];var q:=posed[ids[j+1]];var r:=posed[ids[j+2]]
				if (q-p).cross(r-p).length_squared()>1e-12:result.append_array([p,q,r])
	return result

static func lowest(actor:Node3D)->float:
	var low:=INF
	for v:Vector3 in vertices(actor):low=minf(low,v.y)
	return low
