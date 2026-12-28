extends RefCounted
## Articulated collapse of the original rig. The archived live animations
## and gathered wing morph remain exact; this helper is bake-only.
const Original=preload("res://tools/shadow_archive_poses.gd")
const FRAMES:=12
# Staggered key poses. The opposed heads do not behave as a single stick:
# one loses support first, the other arches in a final counterbalance before
# both necks slacken; the feet and wing roots have their own timing.
const A_HEAD:=[0.,-0.09,.12,.43,.70,.97,1.,1.,.98,1.,1.,1.]
const B_HEAD:=[0.,-.16,-.25,-.11,.02,.22,.52,.86,1.,.96,.98,.98]
const A_KNEE:=[0.,.10,.32,.58,.82,.98,1.,1.,1.,1.,1.,1.]
const B_KNEE:=[0.,.0,.07,.17,.34,.61,.90,1.,.96,1.,1.,1.]
const WING:=[0.,.13,.42,.68,.77,.68,.52,.31,.16,.12,.12,.12]
const ROLL:=[0.,-.03,.05,.12,.22,.33,.41,.53,.58,.56,.58,.58]

static func rotate_bone(rig:Skeleton3D,name:String,axis:Vector3,angle:float)->void:
	var i:=rig.find_bone(name)
	if i<0:return
	var parent:=rig.get_bone_parent(i)
	var local_axis:=axis if parent<0 else (rig.get_bone_global_pose(parent).basis.inverse()*axis).normalized()
	rig.set_bone_pose_rotation(i,Quaternion(local_axis,angle)*rig.get_bone_pose_rotation(i))

static func set_pose(actor:Node3D,i:int,heading:float)->void:
	Original.set_pose(actor,"amphisbaena","Idle",0,heading)
	var rig:Skeleton3D=actor.find_children("*","Skeleton3D",true,false)[0]
	if i==0:return
	var rest:=lowest(actor)
	for suffix:String in ["A","B"]:
		var side:=1. if suffix=="A" else -1.
		var neck:float=A_HEAD[i] if suffix=="A" else B_HEAD[i]
		var bend:float=A_KNEE[i] if suffix=="A" else B_KNEE[i]
		# Rotations in longitudinal elevation and a lateral curve; all seven
		# joints participate, with the skull settling after the nearest neck.
		for joint in 7:
			var weight:float=[.42,.45,.44,.39,.27,.15,.08][joint]
			rotate_bone(rig,"Neck.%s.%d"%[suffix,joint],Vector3.BACK,side*neck*weight)
			rotate_bone(rig,"Neck.%s.%d"%[suffix,joint],Vector3.UP,-side*neck*(.052+joint*.008))
		rotate_bone(rig,"Skull."+suffix,Vector3.BACK,side*.30*neck)
		rotate_bone(rig,"Jaw."+suffix,Vector3.BACK,side*[0.,.2,.43,.59,.35,.37,.45,.25,.13,.11,.11,.11][i])
		# Feet brace in opposite directions, hocks bend under the pelvis;
		# the near ankle gives first and toes relax separately.
		rotate_bone(rig,"Thigh."+suffix,Vector3.BACK,-.62*bend)
		rotate_bone(rig,"Thigh."+suffix,Vector3.RIGHT,side*.28*bend)
		rotate_bone(rig,"Calf."+suffix,Vector3.BACK,1.10*bend)
		rotate_bone(rig,"Hock."+suffix,Vector3.BACK,-.54*bend)
		rotate_bone(rig,"Toes."+suffix,Vector3.BACK,.24*bend)
		var wing:=float(WING[maxi(0,i-(1 if suffix=="B" else 0))])
		rotate_bone(rig,"Wing."+suffix,Vector3.RIGHT,side*(.42*wing-.25*bend))
		rotate_bone(rig,"Wing."+suffix,Vector3.UP,side*.25*wing)
	# A short reflexive flare loses tension as the necks and hocks collapse.
	for mesh:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh.has_meta("gathered_wing_vertices"):
			mesh.set_blend_shape_value(0,1.-float(WING[i])*.62)
	# A little pelvis tilt is a result, not the cause, of the asymmetric
	# legs giving way. Keep grounded on the same anatomical rest plane.
	var longitudinal:=actor.basis.x.normalized()
	actor.basis=Basis(longitudinal,float(ROLL[i]))*actor.basis
	actor.position+=Vector3(longitudinal.z,0.,-longitudinal.x)*float(ROLL[i])*.45
	rig.force_update_all_bone_transforms()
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
