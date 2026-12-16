extends SceneTree
# Exercise each breach, the boulder recess and both sides of the throne.
func _initialize():
	change_scene_to_file("res://vigil.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	var d=g.enemies[0]
	d.elite="--elite" in OS.get_cmdline_user_args()
	d.radius=18 if d.elite else 13
	var entries=[Vector2(70,180),Vector2(395,360),Vector2(497,354),Vector2(648,192),
		Vector2(806,328),Vector2(1068,202),Vector2(1188,296),Vector2(1500,480)]
	var goals=[Vector2(70,460),Vector2(520,176),Vector2(680,303),Vector2(940,304),
		Vector2(800,191),Vector2(1088,490),Vector2(1250,197),Vector2(1640,180)]
	var failures=0
	for entry in entries:
		for goal in goals:
			g.player=g._resolve(goal,11)
			d.pos=g._resolve(entry,d.radius)
			d.repath=0.
			var reached=false
			for i in 1900:
				if d.pos.distance_to(g.player)<(61 if d.elite else 48) and g._clear_path(d.pos,g.player):
					reached=true
					break
				var step=g._approach(d)
				d.repath-=.025
				d.pos=g._resolve(d.pos+step*1.6,d.radius)
			if not reached:
				print("BLOCKED ",entry," -> ",g.player," at ",d.pos," aiming for ",d.waypoint)
				failures+=1
	print("Blocked routes ",failures," of ",entries.size()*goals.size()," radius ",d.radius)
	quit(1 if failures else 0)
