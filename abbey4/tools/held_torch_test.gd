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
	check(atlas.get_size()==Vector2i(Flame.CELL.x*Flame.FRAME_COUNT,Flame.CELL.y),"Wall flame atlas dimensions changed")
	var variants:Dictionary={}
	for frame in Flame.FRAME_COUNT:
		var cell:=atlas.get_region(Rect2i(Vector2i(frame*Flame.CELL.x,0),Flame.CELL))
		variants[cell.get_data().hex_encode()]=true
		var core:=cell.get_pixelv(Flame.CORE)
		check(core.a==1. and core.r>.95 and core.g>.9 and core.b>.65,"Frame lost its bright stationary core")
		for y in Flame.CELL.y:
			for x in Flame.CELL.x:
				var a:=cell.get_pixel(x,y).a
				check(a==0. or a==1.,"Flame art contains fractional native texels")
	check(variants.size()==Flame.FRAME_COUNT,"Duplicated flame animation frames")
	# Verify exact source pigments and transparency on an isolated part.
	for mirror in [false,true]:
		var rig:=Rig.new()
		rig.mirror=mirror
		for frame in Flame.FRAME_COUNT:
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
					var mat:Color=rig.surface.get_pixelv(at)
					check((mat.a==1. and mat.g<.08 and mat.b>.8) if expected.a>=.5 else mat.a==0.,"Standing flame pigment lacks registered independent emissive material")
			check(rig.surface.get_pixelv(rig.ANCHOR).b>.99,"Flame core lost its hero-emissive channel")
	# Frozen body frames must still cycle, without shifting the physical wick.
	for right in [true,false]:
		var rig:=Rig.new()
		rig.look.right_arm="torch" if right else "shield"
		rig.look.left_arm="shield" if right else "torch"
		for heading in 8:
			for pose in [["Idle",0],["Across",6]]:
				var images:Array[PackedByteArray]=[]
				var wick:=PackedVector2Array()
				for frame in Flame.FRAME_COUNT+1:
					var time:float=(float(frame)+.1)/Flame.FPS
					check(rig.render(pose[0],pose[1],heading,time),"Torch frame did not invalidate the held pose")
					check(rig.flame_frame==frame%Flame.FRAME_COUNT,"Held flame disagrees with wall clock")
					if frame==0: wick=rig.wicks.duplicate()
					if pose[0]=="Idle":
						check(rig.torch_cores.has(1 if right else -1),"Idle flame visual core not exposed to the spark emitter")
					check(wick==rig.wicks,"Flame animation moved the physical light")
					images.append(rig.pixels.get_data())
					check(not rig.render(pose[0],pose[1],heading,time+.005),"Identical flame frame rebuilt the pose")
				check(images[0]==images[Flame.FRAME_COUNT],"Torch loop did not repeat exactly")
				check(images[0]!=images[1] or images[1]!=images[2],"Visible flame did not animate")
	# Neither the arm pose nor cache is clock-sensitive without a torch.
	var plain:=Rig.new()
	plain.render("Idle",0,2,0.)
	check(not plain.render("Idle",0,2,1./12.),"Non-torch cache invalidated by flame time")
	# Continuous time sampling, finite life, native grid, random emission gaps.
	var seen:=0
	var missed:=0
	for slot in 30:
		var event:=Flame.event(12345,slot)
		if event.is_empty():
			missed+=1
			continue
		seen+=1
		var birth:float=event.birth
		var a:=Flame.sample(event,birth,Vector2(100,100))
		var b:=Flame.sample(event,birth+event.life*.8,Vector2(100,100))
		check(b.position.y<a.position.y and b.tone>a.tone,"Spark failed to rise and cool")
		check(b.position==b.position.snapped(Vector2(2,2)),"Spark left the native grid")
		check(Flame.sample(event,birth+event.life+.001,Vector2.ZERO).is_empty(),"Spark outlived its lifetime")
	check(seen>0 and missed>0,"Spark births have no variation")
	var stream:=Flame.Emitter.new(12345)
	stream.update(0.,Vector2(100,100),true)
	var emitted:=false
	for i in range(1,180):
		var t:=float(i)/60.
		var samples:=stream.update(t,Vector2(100+t*100,100),true)
		if not samples.is_empty(): emitted=true
		check(samples==stream.update(t,Vector2(100+t*100,100),true),"Repeated draw changed spark state")
	check(emitted,"Moving emitter never emitted")
	for p in stream.live:
		check(p.origin.x<400. and p.origin.x>=100.,"Moving ember failed to retain birth origin")
	check(stream.update(5.,Vector2.ZERO,false).is_empty(),"Old particles survived an inactive time jump")
	# A player walking, turning or swinging must not drag an already-born
	# ember. Compare the same birth against a stationary control emitter.
	var astream:=Flame.Emitter.new(12345)
	var bstream:=Flame.Emitter.new(12345)
	var first:Dictionary={}
	for slot in 30:
		first=Flame.event(12345,slot)
		if not first.is_empty() and first.birth>.05: break
	var t0:float=first.birth-.02
	var t1:float=first.birth+.02
	var t2:float=first.birth+.15
	var core:=Vector2(100,50)
	for emitter in [astream,bstream]:
		emitter.update(t0,core,true,130.)
		emitter.update(t1,core,true,130.)
	var reference:=Flame.sample(first,t2,core)
	reference.lift=maxf(0.,130.-reference.position.y)
	var moving:=astream.update(t2,Vector2(230,90),true,260.)
	var stationary:=bstream.update(t2,core,true,130.)
	check(reference in moving and reference in stationary,"Walking or changing the carried flame position dragged an existing ember")
	var birth_kept:=false
	for p in astream.live:
		if p.birth==first.birth and p.origin==core and p.ground_y==130.: birth_kept=true
	check(birth_kept,"Carried spark forgot its original world position")
	check(Flame.mounted_sparks(3.,12345,Vector2.ZERO)==Flame.mounted_sparks(3.,12345,Vector2.ZERO),"Mounted spark sequence changes between paired draws")
	print("Held torch flame sampling, timing and sparks failures: ",failures)
	quit(failures)
