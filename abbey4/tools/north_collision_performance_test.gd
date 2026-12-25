extends SceneTree

# The original exact three-pass collision solver is the oracle; compare
# coordinates rather than only blocked booleans. Actual Boss entry/revisit
# and its live routing are exercised in floor_persistence_performance_test.
const North=preload("res://north.gd")

func original(pos:Vector2,radius:float)->Vector2:
	var local:=pos-North.REGENT
	if absf(local.x)<380. and absf(local.y)<180.:
		for pass_index in 3:
			for bone in North.BONES:
				var contact:=Geometry2D.get_closest_point_to_segment(local,bone[0],bone[1])
				var offset:=local-contact
				var r:float=radius+bone[2]
				if offset.length_squared()<r*r:
					local=contact+(offset.normalized() if offset!=Vector2.ZERO else Vector2.DOWN)*r
	return North.REGENT+local

func _initialize()->void:
	var points:=PackedVector2Array()
	for y in range(-184,185,4):
		for x in range(-384,385,4):points.append(North.REGENT+Vector2(x,y))
	# Also sample exact centers/endpoints and capsule boundaries.
	for bone in North.BONES:
		for t in [0.,.25,.5,.75,1.]:
			for angle in range(16):
				for delta in [-.001,0.,.001]:
					points.append(North.REGENT+bone[0].lerp(bone[1],t)+Vector2.from_angle(angle*TAU/16.)*(float(bone[2])+13.35+delta))
		points.append(North.REGENT+bone[0])
		points.append(North.REGENT+bone[1])
	var failures:=0
	var compared:=0
	var before:Array[float]=[]
	var after:Array[float]=[]
	for radius in [10.35,11.35,13.35,18.35,23.35]:
		var originals:=PackedVector2Array()
		var started:=Time.get_ticks_usec()
		for pos in points:originals.append(original(pos,radius))
		before.append(float(Time.get_ticks_usec()-started)/1000.)
		started=Time.get_ticks_usec()
		var optimized:=PackedVector2Array()
		for pos in points:optimized.append(North.resolve(pos,radius))
		after.append(float(Time.get_ticks_usec()-started)/1000.)
		for i in points.size():
			compared+=1
			if originals[i]!=optimized[i]:failures+=1
		print("Boss capsule radius ",radius," ms original/optimized ",before[-1]," / ",after[-1])
	print("Boss capsule exact point comparisons: ",compared,", failures ",failures)
	quit(int(failures>0))
