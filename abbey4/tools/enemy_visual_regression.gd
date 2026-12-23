extends SceneTree
# Real framebuffer regression for categorical material IDs under wet blood,
# plus native drake recoil/heading and hit-flash checks.
const CUT=preload("res://blade.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",what)
func _initialize()->void:
	run.call_deferred()
func settle(g)->void:
	g.paused=false
	g._process(0.)
	await process_frame
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
func heading(v:Vector2)->int:
	return posmod(roundi(v.angle()*8./TAU),8)
func at(g,world:Vector2)->Vector2i:
	return Vector2i(((world+g.painting.position)*.5).round())
func run()->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var g=current_scene
	g.set_process(false)
	g.set_physics_process(false)
	g.settings.global_light=0.
	g.settings.brightness=1.
	g.settings.godmode=true
	g.settings.highlight_enemies=false
	g.settings.distance=16.
	g.zoom_distance=-1.
	g._set_distance(1.)
	g.mouse_in_window=false
	g.phase=g.Phase.FIGHT
	g.enemies.clear()
	g.inventory.add_to_backpack("torch")
	g.inventory.set_condition("torch",1.)
	g.inventory.body.left_arm="torch"
	var pos:=Vector2(842,328)
	g.player=pos+Vector2(-87.,-9.)
	g.direction=Vector2.RIGHT
	g.clock=.7
	var d=g.Devil.new()
	g._configure_enemy(d,"small_demon")
	d.pos=pos
	d.mode="walk"
	d.stride=1.5
	var output:=OS.get_environment("TEMP").path_join("knightgame-enemy-visual-correction")
	DirAccess.make_dir_recursive_absolute(output)
	var suffix: String="-before" if "--before" in OS.get_cmdline_user_args() else ""
	# Large actual wet pool: same code path the combat marks use.
	g.painting.paving._mark(pos+Vector2(18,0),128.,72.,Color("64171b",.88))
	g.painting.paving.queue_redraw()
	await settle(g)
	var gpu:=DisplayServer.get_name()!="headless"
	var baseline:Image
	if gpu:
		baseline=g.surface_buffer.get_texture().get_image()
	g.enemies.append(d)
	if gpu:
		for frame in range(3):
			d.stride+=.7
			d.pos=pos+Vector2(frame*4,0)
			await settle(g)
			var tags:Image=g.surface_buffer.get_texture().get_image()
			var actor_count:=0
			var changed_ids:=0
			var false_flames:=0
			var wet_count:=0
			for y in range(-24,24,2):
				for x in range(-22,60,2):
					var p:=at(g,pos+Vector2(x,y))
					if not Rect2i(Vector2i.ZERO,tags.get_size()).has_point(p): continue
					var old:Color=baseline.get_pixelv(p)
					var now:Color=tags.get_pixelv(p)
					if not (old.b>.295 and old.b<.34): continue
					if now.b>.585 and now.b<.617:
						actor_count+=1
					else:
						wet_count+=1
						if absf(now.b-old.b)>.006: changed_ids+=1
						if now.b>.265 and now.b<.278: false_flames+=1
			check(actor_count>20 and wet_count>100,"black demon and wet pool both registered")
			check(changed_ids==0 and false_flames==0,"blood material never changes under moving contact shadow (%d false IDs, %d false flames)"%[changed_ids,false_flames])
			if frame==1:
				root.get_texture().get_image().save_png(output.path_join("demon-over-blood"+suffix+".png"))
		# A second visual proof uses real organic combat spatter, not the
		# test's deliberately uniform pool for exact material comparisons.
		g.painting.paving.remains.clear()
		g.painting.paving.spill(pos,Vector2.RIGHT,false)
		g.painting.paving.spill(pos+Vector2(16,6),Vector2.LEFT,false)
		g.painting.paving.queue_redraw()
		d.pos=pos+Vector2(4,0)
		g.player=pos+Vector2(-58,-9)
		await settle(g)
		root.get_texture().get_image().save_png(output.path_join("demon-organic-blood"+suffix+".png"))
	# Actual sweep with confirmed contact, stale east strike, and a north
	# facing drake. Use real damage handler, not synthetic state assignment.
	g.enemies.clear()
	var dragon=g.Devil.new()
	g._configure_enemy(dragon,"drake")
	dragon.pos=pos
	dragon.mode="walk"
	dragon.strike=Vector2.RIGHT
	dragon.facing=1.
	dragon.hp=dragon.max_hp
	g.player=pos+Vector2.UP*74.
	g.enemies.append(dragon)
	g.inventory.body.right_arm="sword"
	g.direction=Vector2.DOWN
	g.cut=CUT.THRUST
	g.swing_id+=1
	g.painting.touched[dragon]=g.swing_id
	g.painting.inner_touched[dragon]=g.swing_id
	await settle(g)
	check(heading(g.painting.creature_pose(dragon).facing)==6,"Drake initially faces north")
	g.painting.chunks.clear()
	g.painting.sparks.clear()
	g._sweep()
	check(dragon.mode=="stagger" and dragon.hp<dragon.max_hp and dragon.hp>0.,"real sword sweep damages walking drake")
	check(heading(g.painting.creature_pose(dragon).facing)==6,"hit never reuses stale east strike")
	# The new heading must stay locked through recoil even if player moves.
	g.player=pos+Vector2.LEFT*74.
	check(heading(g.painting.creature_pose(dragon).facing)==6,"drake preserves previous visual heading while recoiling")
	if gpu:
		dragon.timer=.09
		dragon.hurt=0.
		g.painting.paving.remains.clear()
		g.painting.paving.queue_redraw()
		g.painting.chunks.clear()
		g.painting.sparks.clear()
		await settle(g)
		var rest:Image=g.frame.get_texture().get_image()
		dragon.hurt=.12
		await settle(g)
		var hit:Image=g.frame.get_texture().get_image()
		check(rest.get_data()==hit.get_data(),"drake recoil has no red/bright flash over native color")
		root.get_texture().get_image().save_png(output.path_join("drake-recoil"+suffix+".png"))
	print("Enemy visual correction checks ",checks,"; failures ",failures)
	quit(failures)
