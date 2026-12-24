extends SceneTree
# Offline extraction of exact posed model triangles, canonical east heading.
const OldPoses=preload("res://tools/shadow_archive_poses.gd")
const MODEL_ROOT="res://../asset_sources/assets/"
const ORDER=["penitent","cantor","dragon","drake"]
const SPANS={
 "penitent":{"Idle":16,"Walk":20,"Strike":60,"Recoil":8},
 "cantor":{"Idle":24,"Walk":16,"Chant":28,"Recoil":8},
 "dragon":{"Idle":40,"Walk":20,"Bite":32},
 "drake":{"Idle":12,"Walk":16,"Strike":30,"Recoil":8}}
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var args=OS.get_cmdline_user_args()
	if args.size()<2 or args.size()>3:
		push_error("Pass archive assets directory and output directory")
		quit(1)
		return
	var kinds:Array=["dragon"] if "--dragon-only" in args else ORDER.duplicate()
	if "--skip-drake" in args or FileAccess.file_exists(args[1].path_join("drake.bin")):kinds.erase("drake")
	if "drake" in kinds:
		push_error("Drake has animated wing shape keys: create drake.bin with drake_animated.py --shadow-only and rerun, or use --skip-drake explicitly")
		quit(1)
		return
	for kind in kinds:
		var file=ProjectSettings.globalize_path(MODEL_ROOT+kind+"_animated.glb").simplify_path()
		match kind:
			"penitent": file=ProjectSettings.globalize_path(MODEL_ROOT+"penitent.glb").simplify_path()
			"dragon": file=args[0].path_join("amphisbaena.glb")
			"cantor": file=args[0].path_join("cantor.glb")
		var doc=GLTFDocument.new()
		var state=GLTFState.new()
		if doc.append_from_file(file,state)!=OK:
			push_error(file)
			quit(1)
			return
		var model=doc.generate_scene(state) as Node3D
		root.add_child(model)
		if kind=="dragon":OldPoses.prepare_amphisbaena_wings(model)
		var anim=model.find_child("AnimationPlayer",true,false) as AnimationPlayer
		if anim:
			anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			model.set_meta("animator",anim)
			print(kind," animations ",anim.get_animation_list())
		var meshes=model.find_children("*","MeshInstance3D",true,false)
		print(kind," meshes ",meshes.size())
		var out=FileAccess.open(args[1].path_join(kind+".bin"),FileAccess.WRITE)
		for clip in SPANS[kind]:
			for i in SPANS[kind][clip]:
				if kind=="penitent":
					OldPoses.penitent_pose(model,clip,i)
				elif kind=="drake":
					anim.play(clip)
					anim.seek(float(i)/30.,true)
					anim.advance(0.)
					model.transform=Transform3D(Basis(Vector3.UP,PI*.5),Vector3.ZERO)
				else:
					OldPoses.set_pose(model,"amphisbaena" if kind=="dragon" else kind,clip,i,0.)
				var triangles=PackedVector3Array()
				for mesh:MeshInstance3D in meshes:
					for world in posed_faces(mesh):
						triangles.append(world*(32. if kind=="drake" else 30.))
				if triangles.is_empty():
					push_error("Missing mesh triangles")
					quit(1)
					return
				out.store_32(triangles.size())
				for v in triangles:
					out.store_float(v.x);out.store_float(v.z);out.store_float(v.y)
		out.close()
		model.queue_free()
		await process_frame
		print("Extracted ",kind," actual posed triangles")
	quit()

func posed_faces(mesh:MeshInstance3D)->PackedVector3Array:
	var result=PackedVector3Array()
	var skeleton=mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
	for s in mesh.mesh.get_surface_count():
		var a=mesh.mesh.surface_get_arrays(s)
		var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var bones:PackedInt32Array=a[Mesh.ARRAY_BONES] if a[Mesh.ARRAY_BONES]!=null else PackedInt32Array()
		var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS] if a[Mesh.ARRAY_WEIGHTS]!=null else PackedFloat32Array()
		var posed=PackedVector3Array()
		posed.resize(vertices.size())
		for j in vertices.size():
			var v=vertices[j]
			if mesh.mesh.has_meta("gathered_wing_vertices"):
				var folded:PackedVector3Array=mesh.mesh.get_meta("gathered_wing_vertices")
				v=v.lerp(folded[j],mesh.get_blend_shape_value(0))
			if skeleton!=null and mesh.skin!=null and not bones.is_empty():
				var count=int(bones.size()/vertices.size())
				var total=Vector3.ZERO
				for k in count:
					var b=bones[j*count+k]
					var w=weights[j*count+k]
					if w<=0.: continue
					var bone=mesh.skin.get_bind_bone(b)
					if bone<0: bone=skeleton.find_bone(mesh.skin.get_bind_name(b))
					total+=(skeleton.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(b)*v)*w
				posed[j]=skeleton.global_transform*total
			else:
				posed[j]=mesh.global_transform*v
		if indices.is_empty(): result.append_array(posed)
		else:
			for i in range(0,indices.size(),3):
				var a0:Vector3=posed[indices[i]]
				var b0:Vector3=posed[indices[i+1]]
				var c0:Vector3=posed[indices[i+2]]
				# A fully tucked membrane has zero area; only the solid
				# finger rods occupy shadow columns now.
				if mesh.mesh.has_meta("gathered_wing_vertices") and (b0-a0).cross(c0-a0).length_squared()<1e-12:continue
				result.append(a0);result.append(b0);result.append(c0)
	return result
