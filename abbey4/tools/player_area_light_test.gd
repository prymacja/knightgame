extends SceneTree

# The live game entry point must register equipment-independent lighting.
# Headless can verify gameplay-to-shader uniform values and the reference disk
# geometry; tools/expedition_render.gd exercises the same disk on the GPU.
const Rig=preload("res://wardrobe.gd")
const DISK_START:=Vector2(5.88471,1.17054)
const DISK_WEIGHT:=.125
var failures:=0
var checked:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	run.call_deferred()

func disk(center:Vector2)->PackedVector2Array:
	var points:=PackedVector2Array()
	var offset:=DISK_START
	for k in 8:
		points.append(center+offset)
		offset=offset.rotated(PI*.25)
	return points

func area_open(game,center:Vector2,target:Vector2)->float:
	var seen:=0.
	for source in disk(center):
		if game._clear_path(source,target): seen+=DISK_WEIGHT
	return seen

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://player-area-light-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var game=demo.stage
	game.set_process(false)
	game.set_physics_process(false)
	game.paused=false
	game.enemies.clear()
	var rig:Rig=game.painting.knight
	# Test actual installed shader bindings at every heading and attack
	# phase, in both hand arrangements and with/without another light.
	for equipment in [["torch","shield"],["shield","torch"],["lantern","sword"],["sword","lantern"],["torch","lantern"],["sword",""]]:
		game.inventory.body.right_arm=equipment[0]
		game.inventory.body.left_arm=equipment[1]
		rig.equip(game.inventory.body)
		var lights:int=int(equipment[0] in Rig.LIGHTS)+int(equipment[1] in Rig.LIGHTS)
		var carries_torch:bool="torch" in equipment
		for position in [game.plan.entry,game.plan.arches[0].get_center(),game.plan.arches[-1].get_center()]:
			game.player=position
			var center:Vector2=position.snapped(Vector2(2,2))-Vector2(0,39.)
			var expected:=Vector4(center.x,center.y,position.x,position.y) if lights else Vector4.ZERO
			for heading in 8:
				for pose in [["Idle",0],["Walk",2],["Guard",1],["Across",5],["Across",9],["Jab",7]]:
					rig.render(pose[0],pose[1],heading,2.1)
					game.painting._bind_lamps(position)
					check(game.light.get_shader_parameter("hand_lamp")==expected,"Body light changed with heading or weapon pose")
					check(game.light.get_shader_parameter("held_torch")==carries_torch,"Torch pulse selection changed with pose")
					check(game.light.get_shader_parameter("extra_count")==maxi(0,lights-1),"Wrong second-light count")
					if lights==2:
						var extra:PackedVector2Array=game.light.get_shader_parameter("extra_lamps")
						check(extra[0].is_equal_approx(position),"Second carried light moved away from the body")
					checked+=1
	# Even an absent/occluded flame texture cannot extinguish the actual
	# illumination; a second equipped light and a placed light stay distinct.
	game.inventory.body.right_arm="torch"
	game.inventory.body.left_arm="lantern"
	rig.wicks.clear()
	game.placed_lights=PackedVector2Array([game.player+Vector2(85.,20.)])
	game.painting._bind_lamps(game.player)
	var both:Vector4=game.light.get_shader_parameter("hand_lamp")
	var extra:PackedVector2Array=game.light.get_shader_parameter("extra_lamps")
	check(Vector2(both.z,both.w)==game.player and game.light.get_shader_parameter("held_torch"),"Missing visual wick extinguished the body light")
	check(game.light.get_shader_parameter("extra_count")==2 and extra[0]==game.placed_lights[0] and extra[1]==game.player,"Placed and second carried lights no longer preserve their origins")
	game.placed_lights.clear()
	# The synchronized source changes power, not geometry; the disk is
	# normalized and its centroid is the un-snapped player position.
	var powers:Dictionary={}
	for i in 40:
		game.clock=float(i)*.07
		game._lantern()
		var wick:Vector3=game.light.get_shader_parameter("wick")
		check(wick.x==0. and wick.y==0.,"Flicker translated the emitter")
		powers[roundi(wick.z*1000.)]=true
	check(powers.size()>15,"Flicker lost its dynamic amplitude")
	var centroid:=Vector2.ZERO
	for p in disk(game.player):
		centroid+=p*DISK_WEIGHT
		check(is_equal_approx(p.distance_to(game.player),6.),"Sample left six-unit disk rim")
	check(centroid.is_equal_approx(game.player),"Area centroid moved from player")
	# Real jamb clearances keep every sample outside collision geometry
	# throughout each generated doorway, including the tight centers.
	for gap:Rect2 in game.plan.arches:
		var center:=gap.get_center()
		for p in disk(center):
			check(game._clear_path(center,p),"A ring source lies inside a doorway jamb")
	# Reproduce the original horizontal edge sweep from f86930f, using
	# real collision geometry for the finite sample rays. There should be
	# several intermediate normalized levels, not a binary switch.
	# The numerical fixture uses its own small coordinate space. Verify
	# live irregular floor voids remain blocked before replacing all room
	# geometry; retaining the real footprint here rejects every test ray.
	check(not game._clear_path(game.plan.entry,Vector2(25,77)),"Actual irregular floor rejects outside light-test coordinates")
	game.plan.floor_regions=[Rect2(0,0,200,200)]
	game.prop_collision.clear()
	game.walls.assign([Rect2(48,65,20,63)])
	game.obstacles.clear()
	game.rocks.clear()
	game.voids.clear()
	var first:=area_open(game,Vector2(25,77),Vector2(105,65))
	var last:=area_open(game,Vector2(25,53),Vector2(105,65))
	var levels:Dictionary={}
	var biggest:=0.
	var prior:=first
	for i in 25:
		var seen:=area_open(game,Vector2(25,77-i),Vector2(105,65))
		levels[seen]=true
		biggest=maxf(biggest,absf(seen-prior))
		prior=seen
	check(first==0. and last==1. and levels.size()>=4 and biggest<=.25,"Finite emitter did not soften the jamb sweep")
	check(area_open(game,Vector2(25,53),Vector2(25,100))==1.,"Unobstructed energy no longer sums to one")
	check(area_open(game,Vector2(25,95),Vector2(95,95))==0.,"Disk leaks light through solid wall")
	print("Player-centered bindings: ",checked," poses; doorway sweep levels: ",levels.size(),"; failures: ",failures)
	quit(failures)
