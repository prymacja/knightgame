extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Contact=preload("res://expedition/follower_contact_rig.gd")
const Visual=preload("res://expedition/follower_visual_rig.gd")
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var r=Rig.new()
	var c=Contact.new()
	var v=Visual.new()
	var checks:=0
	var failures:=0
	for weapon in ["sword","spear","mace","halberd","battle_axe"]:
		for left in [false,true]:
			for heading in 8:
				var aim:=Vector2.from_angle(heading*TAU/8.+.10)
				var clip:="Jab" if weapon=="spear" else "Across"
				var shield:="plain_wooden_shield"
				r.look.right_arm=shield if left else weapon
				r.look.left_arm=weapon if left else shield
				v.look=r.look.duplicate(true)
				for frame in [4,6,9]:
					r.render(clip,frame,heading,0.,aim)
					c.build(weapon,shield,left,frame,aim)
					v.render(clip,frame,heading,0.,aim)
					checks+=1
					if not (c.spark.get_data()==r.spark.get_data() and (weapon!="sword" or c.sword_regions.get_data()==r.sword_regions.get_data())):
						failures+=1
						push_error("contact mismatch %s %s %s %s"%[weapon,left,heading,frame])
					checks+=1
					if not (v.pixels.get_data()==r.pixels.get_data() and v.relief.get_data()==r.relief.get_data()):
						failures+=1
						push_error("visual mismatch %s %s %s %s"%[weapon,left,heading,frame])
	print("Follower exact raster audit: ",checks," checks, failures ",failures)
	quit(failures)
