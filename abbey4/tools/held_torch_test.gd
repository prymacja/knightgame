extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Flame=preload("res://torch_flame.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var atlas:=Flame.pigments()
	check(atlas.get_size()==Vector2i(33,16),"Wall flame atlas dimensions changed")
	# Verify exact source pigments and transparency on an isolated part.
	for mirror in [false,true]:
		var rig:=Rig.new()
		rig.mirror=mirror
		for frame in 3:
			rig.flame_frame=frame
			rig.sheet.fill(Color.TRANSPARENT)
			rig.surface.fill(Color.TRANSPARENT)
			rig.stamp_torch_flame(Vector2.ZERO)
			for y in Flame.CELL.y:
				for x in Flame.CELL.x:
					var src_x:int=Flame.CELL.x-1-x if mirror else x
					var expected:=atlas.get_pixel(frame*Flame.CELL.x+src_x,y)
					var at:Vector2i=rig.ANCHOR-Flame.CORE+Vector2i(x,y)
					var actual:Color=rig.sheet.get_pixelv(at)
					check(actual==expected if expected.a>=.5 else actual.a==0.,"Native flame sample differs from wall atlas")
			check(rig.surface.get_pixelv(rig.ANCHOR).b>.99,"Flame core lost its hero-emissive channel")
	# Frozen body frames must still cycle, without shifting the physical wick.
	for right in [true,false]:
		var rig:=Rig.new()
		rig.look.right_arm="torch" if right else "shield"
		rig.look.left_arm="shield" if right else "torch"
		for heading in [0,2,4,6]:
			for pose in [["Idle",0],["Across",6]]:
				var images:Array[PackedByteArray]=[]
				var wick:=PackedVector2Array()
				for frame in 4:
					var time:float=(float(frame)+.1)/Flame.FPS
					check(rig.render(pose[0],pose[1],heading,time),"Torch frame did not invalidate the held pose")
					check(rig.flame_frame==frame%3,"Held flame disagrees with wall clock")
					if frame==0: wick=rig.wicks.duplicate()
					check(wick==rig.wicks,"Flame animation moved the physical light")
					images.append(rig.pixels.get_data())
					check(not rig.render(pose[0],pose[1],heading,time+.005),"Identical flame frame rebuilt the pose")
				check(images[0]==images[3],"Torch loop did not repeat exactly")
				check(images[0]!=images[1] or images[1]!=images[2],"Visible flame did not animate")
	# Neither the arm pose nor cache is clock-sensitive without a torch.
	var plain:=Rig.new()
	plain.render("Idle",0,2,0.)
	check(not plain.render("Idle",0,2,1./12.),"Non-torch cache invalidated by flame time")
	print("Held torch flame sampling and timing failures: ",failures)
	quit(failures)
