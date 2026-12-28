extends SceneTree
# Exact oracle copied from the pre-optimization physical path checks.
# Timing is diagnostic only; acceptance requires every boolean to match.
const Layout=preload("res://expedition/layout.gd")
const Land=preload("res://expedition/wilderness_layout.gd")
const Pool=preload("res://expedition/wildlife_pool.gd")
const Scenery=preload("res://expedition/wilderness_props.gd")
const Floor=preload("res://expedition/floor.gd")
const Wild=preload("res://expedition/wilderness_floor.gd")
var checks:=0
var failures:=0
var oriented_witnesses:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(label)
# Independently reconstruct the four physical world corners. Do not call
# the implementation's local-box, transform or intersection helpers: an
# enclosing AABB is only a conservative broad phase, never the barrier.
func diagonal_corners(box:Rect2,form:Vector4)->PackedVector2Array:
	var angle:=atan2(form.y,form.x)
	var points:=PackedVector2Array()
	for local in [Vector2(-form.z,-form.w),Vector2(form.z,-form.w),Vector2(form.z,form.w),Vector2(-form.z,form.w)]:
		points.append(box.get_center()+local.rotated(angle))
	return points

func diagonal_blocked(a:Vector2,b:Vector2,margin:float,points:PackedVector2Array)->bool:
	# Positive winding half-plane clipping in world coordinates determines
	# whether any interior part of the finite ray crosses the prism.
	var lo:=0.
	var hi:=1.
	var interior:=true
	for i in points.size():
		var p:=points[i]
		var q:=points[(i+1)%points.size()]
		var edge:=q-p
		var distance:=edge.cross(a-p)
		var slope:=edge.cross(b-a)
		if absf(slope)<.00001:
			if distance<=0.:interior=false
		else:
			var at:=-distance/slope
			if slope>0.:lo=maxf(lo,at)
			else:hi=minf(hi,at)
	if interior and lo<hi:return true
	if margin<=0.:return false
	# Positive-radius rays also collide with the Euclidean nearest edge
	# or corner, without the false square corners of a grown rectangle.
	for i in points.size():
		var pair:=Geometry2D.get_closest_points_between_segments(a,b,points[i],points[(i+1)%points.size()])
		if pair[0].distance_to(pair[1])<margin:return true
	return false

func old_walls(stage,a:Vector2,b:Vector2,margin:=0.)->bool:
	var axis:=b-a
	if absf(axis.x)<.0001:axis.x=.0001
	if absf(axis.y)<.0001:axis.y=.0001
	var blockers:Array=stage.walls+stage.voids
	for index in blockers.size():
		var box:Rect2=blockers[index]
		if index<stage.walls.size() and stage.diagonal_walls.has(index):
			if diagonal_blocked(a,b,margin,diagonal_corners(box,stage.diagonal_walls[index])):return false
			continue
		if not box.grow(margin+.01).intersects(Rect2(a,b-a).abs().grow(.01)):continue
		for pad in [Vector2(margin,0),Vector2(0,margin)]:
			var start:Vector2=(box.position-pad-a)/axis
			var end:Vector2=(box.end+pad-a)/axis
			var lo:=start.min(end)
			var hi:=start.max(end)
			if maxf(0,maxf(lo.x,lo.y))<minf(1,minf(hi.x,hi.y)):return false
		if margin>0.:
			for corner in [box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
				if Geometry2D.get_closest_point_to_segment(corner,a,b).distance_to(corner)<margin:return false
	return true
func previous_walls(stage,a: Vector2, b: Vector2, margin := 0.) -> bool:
	var axis := b-a
	if absf(axis.x)<0.0001:
		axis.x = 0.0001
	if absf(axis.y)<0.0001:
		axis.y = 0.0001
	var broad:=Rect2(a,b-a).abs().grow(.01)
	var pads:=[Vector2(margin,0),Vector2(0,margin)]
	var blockers:Array=stage.walls+stage.voids
	for index in blockers.size():
		var box:Rect2=blockers[index]
		if not box.grow(margin+.01).intersects(broad):continue
		if stage.diagonal_walls.has(index) and index<stage.walls.size():
			var local_a:Vector2=stage.wall_local_point(a,index)
			var local_b:Vector2=stage.wall_local_point(b,index)
			var local_axis:=local_b-local_a
			if absf(local_axis.x)<.0001:local_axis.x=.0001
			if absf(local_axis.y)<.0001:local_axis.y=.0001
			var local_box:Rect2=stage.wall_local_bounds(index)
			for pad in pads:
				var p0:Vector2=(local_box.position-pad-local_a)/local_axis
				var p1:Vector2=(local_box.end+pad-local_a)/local_axis
				var low:=p0.min(p1);var high:=p0.max(p1)
				if maxf(0.,maxf(low.x,low.y))<minf(1.,minf(high.x,high.y)):return false
			if margin>0.:
				for corner in [local_box.position,local_box.end,Vector2(local_box.position.x,local_box.end.y),Vector2(local_box.end.x,local_box.position.y)]:
					if Geometry2D.get_closest_point_to_segment(corner,local_a,local_b).distance_to(corner)<margin:return false
			continue
		# A swept circle has rounded corners, just like _push_box. Using
		# a fully grown rectangle here trapped large actors at wall tips.
		for pad in pads:
			var start: Vector2 = (box.position-pad-a)/axis
			var end: Vector2 = (box.end+pad-a)/axis
			var lo := start.min(end)
			var hi := start.max(end)
			if maxf(0,maxf(lo.x,lo.y)) < minf(1,minf(hi.x,hi.y)):
				return false
		if margin>0:
			for corner in [box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
				if Geometry2D.get_closest_point_to_segment(corner,a,b).distance_to(corner)<margin:
					return false
	return true

func old_base(stage,a:Vector2,b:Vector2,margin:=0.)->bool:
	if stage.has_regent and stage.North.blocks(a,b,margin):return false
	for rock in stage.obstacles:
		var p:=Vector2(rock.x,rock.y)
		if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p)<rock.z+margin:return false
	return old_walls(stage,a,b,margin)
func old_path(stage,a:Vector2,b:Vector2,margin:=0.)->bool:
	if stage is Floor and stage.plan.has("floor_regions") and (not Layout.inside_floor(stage.plan,a) or not Layout.inside_floor(stage.plan,b)):return false
	if not old_base(stage,a,b,margin):return false
	if stage is Floor:
		var ray:=b-a
		var inv:=Vector2(1./(ray.x if absf(ray.x)>.0001 else .0001),1./(ray.y if absf(ray.y)>.0001 else .0001))
		for raw:Rect2 in stage.prop_collision:
			var box:=raw.grow(margin)
			if not box.grow(.01).intersects(Rect2(a,b-a).abs().grow(.01)):continue
			var t0:Vector2=(box.position-a)*inv
			var t1:Vector2=(box.end-a)*inv
			var lo:=t0.min(t1)
			var hi:=t0.max(t1)
			if maxf(0.,maxf(lo.x,lo.y))<minf(1.,minf(hi.x,hi.y)):return false
	if stage is Wild:
		var broad:=Rect2(a,b-a).abs().grow(.02)
		for i in stage.scenery_capsules.size():
			if not stage.scenery_bounds[i].grow(margin).intersects(broad):continue
			var c:Dictionary=stage.scenery_capsules[i]
			if Scenery.segment_distance(c,a,b)<float(c.r)+margin:return false
	return true
func compare(stage,label:String)->void:
	stage.set_process(false);stage.set_physics_process(false)
	var rng:=RandomNumberGenerator.new();rng.seed=572032
	var queries:Array=[]
	var bounds:Rect2=stage.dungeon_bounds
	var origins:Array[Vector2]=[stage.player]
	# Visible contact edges as well as many real playable short and long rays.
	if stage is Floor:
		for p in stage.plan.get("rooms",[]):origins.append(p)
		for a in stage.plan.get("floor_regions",[]):origins.append(a.get_center())
	for i in 4096:
		var origin:=origins[i%origins.size()]+Vector2(rng.randf_range(-220.,220.),rng.randf_range(-180.,180.))
		if i%3==0:origin=Vector2(rng.randf_range(bounds.position.x,bounds.end.x),rng.randf_range(bounds.position.y,bounds.end.y))
		var delta:=Vector2(rng.randf_range(-180.,180.),rng.randf_range(-180.,180.))
		if i%14==0:delta.x=0.
		if i%17==0:delta.y=0.
		queries.append([origin,origin+delta,float([0.,2.,11.,13.,20.,30.][i%6])])
	for rock in stage.obstacles:
		var center:=Vector2(rock.x,rock.y)
		for margin:float in [0.,11.,20.]:
			for epsilon:float in [-.02,-.00001,0.,.00001,.02]:
				var edge:float=rock.z+margin+epsilon
				queries.append([center+Vector2(edge,-120.),center+Vector2(edge,120.),margin])
				queries.append([center+Vector2(-120.,edge),center+Vector2(120.,edge),margin])
	# Near-face, end and rounded-corner probes use deliberate offsets on
	# either side of the real bounds. All axes, sides, and four margins
	# remain covered even when random rays miss a thin angled wall.
	for i:int in stage.diagonal_walls:
		var form:Vector4=stage.diagonal_walls[i]
		var box:Rect2=stage.walls[i]
		var angle:=atan2(form.y,form.x)
		oriented_witnesses+=1
		var half:=box.size*.5
		var false_corner:=box.get_center()+Vector2(half.x-4.,-(half.y-4.)*signf(form.y))
		var start:=false_corner-Vector2(0.,1.)
		var finish:=false_corner+Vector2(0.,1.)
		check(box.has_point(start) and box.has_point(finish) and not diagonal_blocked(start,finish,0.,diagonal_corners(box,form)) and stage._walls_clear(start,finish),label+" diagonal AABB-only corner stays genuinely open")
		var normal:=Vector2(-form.y,form.x)
		start=box.get_center()-normal*(form.w+2.)
		finish=box.get_center()+normal*(form.w+2.)
		check(diagonal_blocked(start,finish,0.,diagonal_corners(box,form)) and not stage._walls_clear(start,finish),label+" ray across the actual masonry face is blocked")
		for margin:float in [0.,2.,11.,30.]:
			for side:float in [-1.,1.]:
				for eps:float in [-.1,.1]:
					var y:=side*(form.w+margin+eps)
					var x:=side*(form.z+margin+eps)
					queries.append([box.get_center()+Vector2(-form.z-50.,y).rotated(angle),box.get_center()+Vector2(form.z+50.,y).rotated(angle),margin])
					queries.append([box.get_center()+Vector2(x,-form.w-50.).rotated(angle),box.get_center()+Vector2(x,form.w+50.).rotated(angle),margin])
					if margin>0.:
						for corner_side:float in [-1.,1.]:
							var outward:=Vector2(side,corner_side).normalized()
							var along:=Vector2(-outward.y,outward.x)
							var center:=Vector2(side*form.z,corner_side*form.w)+outward*(margin+eps)
							queries.append([box.get_center()+(center-along).rotated(angle),box.get_center()+(center+along).rotated(angle),margin])
	# Production baseline, including exact epsilon, margin and diagonal
	# behaviour. Compare every ray, plus repeated live sight-point queries.
	var sight_queries:Array=[]
	for q:Array in queries:
		sight_queries.append([q[0],q[1],0.])
	for box:Rect2 in stage.walls+stage.voids:
		for p:Vector2 in [box.position,box.end,box.get_center()]:
			for offset:float in [-.0101,-.0001,0.,.0001,.0101]:
				var a:=p+Vector2(offset,0.)
				sight_queries.append([a,a,0.])
				sight_queries.append([a,a+Vector2(0.,100.),0.])
				sight_queries.append([a,a+Vector2(100.,0.),0.])
	var same:=true
	for q:Array in queries+sight_queries:
		same=same and previous_walls(stage,q[0],q[1],q[2])==stage._walls_clear(q[0],q[1],q[2])
	check(same,label+" exact previous production ray arithmetic, including tangent and zero-length contacts")
	var ray_old:Array[int]=[];var ray_new:Array[int]=[]
	for repeat:int in range(7):
		for mode:int in [repeat%2,1-repeat%2]:
			var start_time:=Time.get_ticks_usec()
			var total:=0
			for q:Array in sight_queries:
				if mode==0:total+=int(previous_walls(stage,q[0],q[1],q[2]))
				else:total+=int(stage._walls_clear(q[0],q[1],q[2]))
			var elapsed:=Time.get_ticks_usec()-start_time
			if repeat>0:
				if mode==0:ray_old.append(elapsed)
				else:ray_new.append(elapsed)
	ray_old.sort();ray_new.sort()
	print(label," point ray median us ",ray_old[3]," / ",ray_new[3]," for ",sight_queries.size()," queries")
	var old:=PackedByteArray();old.resize(queries.size())
	var newer:=PackedByteArray();newer.resize(queries.size())
	var wall_equal:=true
	for i in queries.size():
		var q:Array=queries[i]
		var expected:=old_walls(stage,q[0],q[1],q[2])
		var actual:bool=stage._walls_clear(q[0],q[1],q[2])
		if wall_equal and expected!=actual:print(label," first sight mismatch ",q," expected ",expected," actual ",actual)
		wall_equal=wall_equal and expected==actual
	check(wall_equal,label+" exact sight/wall ray results")
	var old_ms:Array[float]=[];var new_ms:Array[float]=[]
	for repetition in 5:
		for mode in [repetition%2,1-repetition%2]:
			var start:=Time.get_ticks_usec()
			for i in queries.size():
				var q:Array=queries[i]
				if mode==0:old[i]=int(old_path(stage,q[0],q[1],q[2]))
				else:newer[i]=int(stage._clear_path(q[0],q[1],q[2]))
			var elapsed:float=(Time.get_ticks_usec()-start)/1000.
			if mode==0:old_ms.append(elapsed)
			else:new_ms.append(elapsed)
		check(old==newer,label+" exact complete physical path vectors, round "+str(repetition))
	old_ms.sort();new_ms.sort()
	print(label," rays ",queries.size()," clear ",old.count(1)," legacy/optimized paired median ms ",old_ms[2]," / ",new_ms[2])
func run()->void:
	change_scene_to_file("res://abbey.tscn");await process_frame;await process_frame
	compare(current_scene,"Standalone arena")
	change_scene_to_file("res://game_flow.tscn");await process_frame;await process_frame
	current_scene.open_destination("expedition");await process_frame
	var demo=current_scene.active
	demo.store.directory="user://navigation-ray-audit-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await process_frame
	demo.set_process(false)
	for i in [0,4,8,9]:
		demo._enter_floor(i,"resume");await process_frame
		compare(demo.stage,"Campaign floor "+str(i+1))
	for terrain:String in ["road","plains","forest"]:
		var seed_value:=42
		var data:Dictionary={"seed":seed_value,"terrain":terrain,"approach":Vector2.RIGHT,"wildlife_pool_v2":true,"wildlife_coats_v3":true,"regional_encounter_v5":true,"regional_props_v6":true,"regional_theme":Pool.regional_theme(seed_value,terrain),"outdoor_props_v3":true,"outdoor_props_v4":true,"outdoor_hives_v1":true,"state":Land.state(),"return_position":Vector2.ZERO,"return_zoom":1}
		demo._enter_wilderness(data,"entry");await process_frame;await process_frame
		compare(demo.stage,"Wilderness "+terrain)
	check(oriented_witnesses>=3,"Actual generated diagonal witnesses present on all three themes")
	print("Navigation path audit: ",checks," checks, ",failures," failures")
	quit(failures)
