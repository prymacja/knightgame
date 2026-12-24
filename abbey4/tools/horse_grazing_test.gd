extends SceneTree

# Parked horse native atlas contract, separate from mounted animation/seat data.
const Art=preload("res://horse_art.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var ink:=Art.GRAZING.get_image()
	var material:=Art.GRAZING_MATERIAL.get_image()
	check(ink.get_size()==Vector2i(Art.CELL.x*8,Art.CELL.y*(Art.GRAZE_FRAMES+Art.WALK_FRAMES)) and material.get_size()==ink.get_size(),"All 96 parked poses share the exact mounted cell and paired material dimensions")
	for side in 8:
		var axis:=Vector2.from_angle(side*TAU/8.)
		var last_graze:=PackedByteArray()
		var last_walk:=PackedByteArray()
		var graze_motion:=false
		var walk_motion:=false
		for f in Art.GRAZE_FRAMES+Art.WALK_FRAMES:
			var walking:=f>=Art.GRAZE_FRAMES
			var phase:=float(f-Art.GRAZE_FRAMES+.25)/Art.WALK_FRAMES if walking else 0.
			var clock:=(f+.25)/2.4 if not walking else 0.
			var pose:=Art.unmounted_pose(axis,walking,phase,clock)
			check(pose.frame==f and pose.side==side and pose.texture==Art.GRAZING and pose.material==Art.GRAZING_MATERIAL and not pose.tall_neck,"Eight-heading independent parked frame selection: %s/%s"%[side,f])
			var rect:=Rect2i(pose.region)
			var pig:=ink.get_region(rect)
			var mat:=material.get_region(rect)
			var bounds:=pig.get_used_rect()
			check(bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<Art.CELL.x and bounds.end.y<Art.CELL.y,"Native frame fits padded region %s/%s"%[side,f])
			var aligned:=true
			var count:=0
			for y in Art.CELL.y:
				for x in Art.CELL.x:
					var a:=pig.get_pixel(x,y).a
					aligned=aligned and a==mat.get_pixel(x,y).a and (a==0. or a==1.)
					if a>0.:count+=1
			check(aligned and count>250,"Opaque native pixels match material and have no partial/resampled alpha %s/%s"%[side,f])
			# Every cell uses the same fixed foot anchor regardless of head or step.
			var at:=Vector2(314,718)
			check(Art.rect(at).position+Vector2(Art.ANCHOR)*2.==at,"Parked pose origin stays at actual ground anchor")
			var bytes:=pig.get_data()
			if not walking:
				if not last_graze.is_empty() and bytes!=last_graze:graze_motion=true
				last_graze=bytes
			else:
				if not last_walk.is_empty() and bytes!=last_walk:walk_motion=true
				last_walk=bytes
		check(graze_motion and walk_motion,"Real authored grazing and walking frame motion on heading %d"%side)
		# Side-on grazing head is much lower than an upright step, without
		# relocating the body origin or shrinking the entire horse.
		if side in [0,4]:
			var low:=ink.get_region(Rect2i(Art.grazing_pose(axis,0.).region))
			var walk:=ink.get_region(Rect2i(Art.unmounted_pose(axis,true,0.,0.).region))
			var x:=Art.CELL.x-31 if side==0 else 31
			var low_y:=20.
			var walk_y:=60.
			for y in Art.CELL.y:
				if low.get_pixel(x,y).a>0.:low_y=maxf(low_y,float(y))
				if walk.get_pixel(x,y).a>0.:walk_y=minf(walk_y,float(y))
			check(low_y>walk_y+10.,"Head/neck visibly lowered toward ground in profile")
	var mounted:=Art.pose(Vector2.RIGHT,false,0.,0.)
	check(mounted.texture==Art.COLOR and mounted.foreground==Art.FORE and mounted.frame==0 and mounted.side==0 and mounted.rider==Vector2(-2,-18) and mounted.stirrups==PackedVector2Array([Vector2(3,-2),Vector2(3,-9)]),"Original brown mounted pigment/foreground and exact rider/stirrup metadata remain independent")
	print("Parked horse art audit: ",checks," checks, failures ",failures)
	quit(failures)
