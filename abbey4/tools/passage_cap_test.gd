extends SceneTree
# Numerical projection audit using real generated expedition plans. Keep the
# formulas in sync with ink.gdshader and wall_projection.gdshaderinc.
const Layout = preload("res://expedition/layout.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func distance_to_box(point: Vector2, box: Rect2) -> float:
	return point.distance_to(point.clamp(box.position,box.end))

func adjacent(wall: Rect2, gap: Rect2) -> bool:
	var overlap := wall.end.min(gap.end)-wall.position.max(gap.position)
	return minf(overlap.x,overlap.y)>=-.5 and maxf(overlap.x,overlap.y)>.5

func fade_at(feet: Vector2, foot: Vector2, gap: Rect2) -> float:
	return (1.-smoothstep(16.,80.,distance_to_box(feet,gap))) * (1.-smoothstep(40.,96.,distance_to_box(foot,gap)))

func bayer_two(p: Vector2i) -> int:
	return (0 if p.x<1 else 2) if p.y<1 else (3 if p.x<1 else 1)

func threshold(point: Vector2) -> float:
	var p := Vector2i(floori(point.x*.5),floori(point.y*.5))
	p = Vector2i(posmod(p.x,4),posmod(p.y,4))
	return (4.*bayer_two(Vector2i(p.x%2,p.y%2))+bayer_two(Vector2i(p.x/2,p.y/2))+.5)/16.

# A cap is hit exactly when the top-plane intercept lies inside the wall.
# Convexity ensures the near face cannot be hit first in that case.
func _initialize() -> void:
	var ranks := {}
	for y in range(4):
		for x in range(4):
			ranks[threshold(Vector2(x,y)*2.)]=true
	check(ranks.size()==16,"native mask has sixteen ordered thresholds")
	var count := 0
	var old_caps := 0
	var remaining := 0
	var horizontal := 0
	var vertical := 0
	var bad := 0
	for seed_value in [1,42,1337]:
		var plan: Dictionary = Layout.generate(seed_value,0)
		for gap: Rect2 in plan.arches:
			var feet := gap.get_center()
			var eye := feet.snapped(Vector2.ONE*2.)+Vector2(0,8)
			var jambs := 0
			for wall: Rect2 in plan.walls:
				if not adjacent(wall,gap):
					continue
				jambs+=1
				var away := Vector2.RIGHT if gap.size.x>gap.size.y else Vector2.DOWN
				check(fade_at(feet,feet,gap)==1. and fade_at(feet+away*300.,feet,gap)==0.,"passage fade endpoints")
				# A 640x360 native viewport spans 1280x720 world units.
				for y in range(-360,361,8):
					for x in range(-640,641,8):
						var point := eye+Vector2(x,y)
						var foot := eye+(point-eye)*.125
						if not wall.has_point(foot):
							continue
						old_caps+=1
						if fade_at(feet,foot,gap)<=threshold(point):
							remaining+=1
						if distance_to_box(foot,gap)<40. and fade_at(feet,foot,gap)<=threshold(point):
							bad+=1
			if jambs>0:
				count+=1
				if gap.size.x>gap.size.y:
					horizontal+=1
				else:
					vertical+=1
	check(count==15 and horizontal>0 and vertical>0,"generated passages in both orientations have adjacent jambs")
	check(old_caps>1000 and remaining<old_caps*.65,"projected cap coverage drops substantially at thresholds")
	check(bad==0,"near threshold no local cap pixels remain")
	print("Original cap pixels ",old_caps," remaining ",remaining," across ",count," openings")
	quit(failures)
