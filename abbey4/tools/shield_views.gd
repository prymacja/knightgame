extends SceneTree

func _initialize() -> void:
	var rig:=preload("res://wardrobe.gd").new()
	var proof:=Image.create_empty(8*96,6*100,false,Image.FORMAT_RGBA8)
	proof.fill(Color("27241f"))
	var failures:=0
	for row in 6:
		rig.look.crest=["cross","keep","moon","cross","keep",""][row]
		rig.look.surcoat=row!=0
		var shield:="wooden_shield" if row in [2,4] else "shield"
		rig.look.left_arm=shield if row<3 else "mace"
		rig.look.right_arm="sword" if row<3 else shield
		if row==5:
			rig.look.right_arm=""
			rig.look.left_arm=""
			rig.look.surcoat=false
		for heading in 8:
			rig.render(["Idle","Guard","Walk","Rise","Guard","Idle"][row], [0,2,4,6,0,0][row],heading)
			var art:=rig.fine_pixels()
			proof.blit_rect_mask(art,art,Rect2i(96,90,96,100),Vector2i(heading*96,row*100))
			var center:=rig.ANCHOR+Vector2i(rig.j.shield.round())
			if rig.mirror: center.x=rig.pixels.get_width()-1-center.x
			if heading>=5 and row!=5:
				var displacement:Vector2=rig.j.shield-rig.j.torso
				if heading==5:
					var expected_x:float=(7. if rig.j.guard else 2.) if rig.mirror else (-9. if rig.j.guard else -10.)
					if absf(displacement.x-expected_x)>.1:
						print("Northwest shield not at the corrected carry offset ",row)
						failures+=1
				elif absf(displacement.x)>6.1 or (rig.j.guard and absf(displacement.x)>4.1):
					print("Shield outside guard ",row," ",heading)
					failures+=1
			if row==0 and heading in [0,1,3,4]:
				var rim:=center+Vector2i([4,5,6,6,6][heading],0)
				if rig.detail.get_pixelv(rim*2).a>0. or rig.pixels.get_pixelv(rim).v<.36:
					print("Missing right rim ",heading)
					failures+=1
			if row==0 and heading==5 and absf(rig.j.shield.x-rig.j.torso.x+10.)>.5:
				print("Northwest shield left the chest")
				failures+=1
			if row==5 and heading==2:
				for side in [-1,1]:
					var hand:=rig.ANCHOR+Vector2i(9*side,-15)
					if rig.pixels.get_pixelv(hand).a==0.:
						print("Empty hand lost its flare")
						failures+=1
			var tip:=center+Vector2i(0,8)
			if heading in [1,2,3,4,0] and row==0:
				if rig.detail.get_pixelv(tip*2).a==0.:
					print("Missing color at tip ",heading)
					failures+=1
				if rig.detail.get_pixelv((tip+Vector2i.DOWN)*2).a>0.:
					print("Color over bottom rim ",heading)
					failures+=1
	for item in ["shield","wooden_shield"]:
		rig.look.right_arm=item
		rig.look.left_arm="sword"
		for clip in ["Idle","Guard","Walk","Rise"]:
			for frame in rig.CLIPS[clip]:
				rig.render(clip,frame,3)
				if rig.j.shield.x-rig.j.torso.x<8.99: failures+=1
				var rim:=rig.ANCHOR+Vector2i(rig.j.shield.round())-Vector2i(5,0)
				rim.x=rig.pixels.get_width()-1-rim.x
				if rig.pixels.get_pixelv(rim).v<.7 or rig.pixels.get_pixelv(rim+Vector2i.RIGHT).v>.3:
					print("Missing right-hand southwest rim ",clip,frame)
					failures+=1
	proof.resize(1536,1200,Image.INTERPOLATE_NEAREST)
	proof.save_png(OS.get_temp_dir().path_join("knight-shields.png"))
	print("Shield failures ",failures)
	quit(failures)
