extends SceneTree

func _initialize() -> void:
	var rig:=preload("res://wardrobe.gd").new()
	rig.look.crest="keep"
	var proof:=Image.create_empty(8*88,6*78,false,Image.FORMAT_RGBA8)
	proof.fill(Color("27241f"))
	for row in 6:
		rig.look.right_arm="shield" if row in [1,2,3] else "torch"
		rig.look.left_arm=["shield","mace","sword","torch","",""][row]
		for i in 8:
			var heading: int=[2,0,0,0,4,6][row]
			rig.render("Guard" if row==0 else "Across",i if row==0 else i+3,heading)
			if row!=0: proof.blit_rect_mask(rig.spark,rig.spark,Rect2i(28,32,88,78),Vector2i(i*88,row*78))
			proof.blit_rect_mask(rig.pixels,rig.pixels,Rect2i(28,32,88,78),Vector2i(i*88,row*78))
	proof.resize(1408,936,Image.INTERPOLATE_NEAREST)
	proof.save_png(OS.get_environment("TEMP").path_join("knight-weapons.png"))
	var strikes:=Image.create_empty(14*76,9*86,false,Image.FORMAT_RGBA8)
	strikes.fill(Color("27241f"))
	for row in 9:
		rig.look.right_arm=["sword","mace","torch"][row/3]
		rig.look.left_arm="shield"
		for frame in 14:
			rig.render(["Rise","RiseReverse","Jab"][row%3],frame,0)
			var rect:=Rect2i(57,30,76,86)
			var at:=Vector2i(frame*76,row*86)
			if row%3==2: strikes.blit_rect_mask(rig.spark,rig.spark,rect,at)
			strikes.blit_rect_mask(rig.pixels,rig.pixels,rect,at)
	strikes.save_png(OS.get_environment("TEMP").path_join("knight-strikes.png"))
	var gaps:=0
	var drift:=0
	var detached:=0
	var crossings:=0
	for flipped in [false,true]:
		for item in ["torch","mace","sword"]:
			rig.look.right_arm="shield" if flipped else item
			rig.look.left_arm=item if flipped else "shield"
			for frame in 8:
				rig.render("Guard",frame,2)
				for y in rig.SHIELD.size():
					for x in rig.SHIELD[y].length():
						if rig.SHIELD[y][x]==".": continue
						var p:=Vector2i(rig.j.shield.round())+Vector2i(x-6,y-9)
						if flipped: p.x=-p.x-1
						if rig.pixels.get_pixelv(rig.ANCHOR+p).a==0: gaps+=1
			for heading in 8:
				rig.render("Idle",0,heading)
				var rest:=rig.wicks.duplicate()
				for clip in rig.CLIPS:
					if rig.CLIPS[clip]!=14: continue
					for frame in 14:
						rig.render(clip,frame,heading)
						if item=="torch" and rig.wicks!=rest: drift+=1
						if heading in [0,4] and rig.j.clip in ["Rise","RiseReverse"]:
							var near:=Geometry2D.get_closest_point_to_segment(rig.j.neck,rig.strike_grip,rig.strike_tip)
							if near.distance_to(rig.j.neck)<4.: crossings+=1
						if frame<4 or frame>9: continue
						if clip.ends_with("Jab"):
							var point:=Vector2i((rig.strike_tip+rig.strike_grip.direction_to(rig.strike_tip)*7.).round())
							if flipped: point.x=-point.x-1
							if rig.spark.get_pixelv(rig.ANCHOR+point).a==0: detached+=1
							continue
						var tip:=Vector2i((rig.j.grip+rig.weapon_offset(item,rig.j.blade)).round())
						if flipped: tip.x=-tip.x-1
						if rig.spark.get_pixelv(rig.ANCHOR+tip).a==0: detached+=1
	print("Shield gaps %d, torch drift %d, detached tips %d" % [gaps,drift,detached])
	print("Helmet crossings ",crossings)
	quit(int(gaps+drift+detached+crossings>0))
