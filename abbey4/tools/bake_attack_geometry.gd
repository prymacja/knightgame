extends SceneTree
# Bake deterministic canonical motion geometry directly from the production
# rig, never from a screenshot or separate guessed hitbox.
const Rig=preload("res://wardrobe.gd")
const Cut=preload("res://blade.gd")

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var r:=Rig.new()
	Rig.sword_path_cache.clear()
	Rig.head_path_cache.clear()
	Rig.head_geometry_cache.clear()
	Rig.sword_base_cache.clear()
	Rig.head_base_cache.clear()
	Rig.charge_wake_bases.clear()
	for heading in range(0,16,2):
		var fore:=Vector2.from_angle(heading*TAU/16.)
		for clip in Cut.CLIPS:
			r.j={"clip":clip,"side":heading,"fore":fore,"cut":true,"frame":4}
			r.primary="sword"
			for frame in range(4,14):
				r.j.frame=frame
				r._sword_base()
			for item in Rig.HEAD_WEAPONS:
				r.primary=item
				for frame in range(4,14):
					r.j.frame=frame
					r._head_base()
					if item in Rig.CHARGED_HEAD_WEAPONS and clip in ["FallCut","FallReverse"]:
						Rig.charge_wake_bases[r._charge_base_key()]=r._build_charge_base()
	var data:=Resource.new()
	data.set_meta("version",3)
	data.set_meta("sword_paths",Rig.sword_path_cache)
	data.set_meta("head_paths",Rig.head_path_cache)
	data.set_meta("head_geometry",Rig.head_geometry_cache)
	data.set_meta("sword_bases",Rig.sword_base_cache)
	data.set_meta("head_bases",Rig.head_base_cache)
	data.set_meta("charge_wake_bases",Rig.charge_wake_bases)
	var result:=ResourceSaver.save(data,Rig.ATTACK_GEOMETRY_PATH,ResourceSaver.FLAG_COMPRESS)
	print("Baked attack geometry: ",Rig.sword_base_cache.size()," sword frames, ",Rig.head_base_cache.size()," head frames; result ",result)
	quit(result)
