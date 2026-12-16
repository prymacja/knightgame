extends SceneTree
func _initialize():
	var creature=load("res://assets/amphisbaena.glb").instantiate()
	root.add_child(creature)
	await process_frame
	await process_frame
	creature.print_tree_pretty()
	var animator=creature.find_child("AnimationPlayer",true,false)
	var rig=creature.find_children("*","Skeleton3D",true,false)[0]
	var passed=true
	print(rig.get_bone_count()," bones")
	for clip in ["Idle","Walk","Bite"]:
		if not animator.has_animation(clip):
			passed=false
			print("Missing ",clip)
			continue
		var animation=animator.get_animation(clip)
		animator.play(clip)
		animator.advance(0)
		var changed=0
		for i in rig.get_bone_count():
			animator.seek(.01,true)
			animator.advance(0)
			var start=rig.get_bone_global_pose(i)
			animator.seek(animation.length*.45,true)
			animator.advance(0)
			if not start.is_equal_approx(rig.get_bone_global_pose(i)):
				changed+=1
		print(clip," ",animation.length,"s, ",changed," moving joints")
		passed=passed and changed>6
	quit(0 if passed else 1)
