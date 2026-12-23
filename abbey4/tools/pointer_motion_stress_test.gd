extends SceneTree
# Synthetic event-to-reticle benchmark, not a physical mouse latency test.
# Use the production root viewport dispatch and real Sprite Studio Test UI.
class InputSpy extends Node:
	var motions:=0
	var genuine:=0
	var last_motion:=Vector2.ZERO
	var last_at:=Vector2.ZERO
	func _input(event:InputEvent)->void:
		if event is InputEventMouseMotion:
			motions+=1
			if not event.relative.is_zero_approx(): genuine+=1
			last_motion=event.relative
			last_at=event.position

var cursor
var checks:=0
var failures:=0
var out_dir:=""
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1

func _initialize()->void:
	run_test.call_deferred()

func frames()->void:
	await process_frame
	await process_frame

func motion(raw:Vector2,relative:=Vector2.ZERO,viewport:Window=null)->void:
	if viewport==null: viewport=root
	var event:=InputEventMouseMotion.new()
	event.position=raw
	event.global_position=raw
	event.relative=relative
	event.screen_relative=relative
	viewport.push_input(event,true)

func click(at:Vector2,viewport:Window=null)->void:
	if viewport==null: viewport=root
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=at
		event.global_position=at
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		viewport.push_input(event,true)

func capture(name:String)->void:
	if out_dir.is_empty() or DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name+".png"))

func run_test()->void:
	if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
		out_dir=OS.get_environment("TEMP").path_join("knightgame-pointer-stress")
		DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	cursor=root.get_node("GamePointer")
	var spy:=InputSpy.new()
	root.add_child(spy)
	await frames()
	check(cursor.get_index()==root.get_child_count()-1,"Root pointer receives motion before the real scene and GUI")
	cursor.set_process(false) # No real OS movement from this synthetic audit.
	cursor.mouse_inside=true
	var flow=current_scene
	var settings=flow.tuning
	var saved:float=cursor.sensitivity
	cursor.set_sensitivity(2.)
	# High-rate physical sweeps queued at the same display frame. The raw
	# device positions deliberately lag the displayed 2x virtual point.
	var base:=Vector2(300,300)
	motion(base)
	var raw:=base
	var logical:=base
	var monotonic:=true
	var precise:=true
	var count:=0
	var before_warps:int=cursor._motion_state.warp_count
	var before_events:=spy.genuine
	var started:=Time.get_ticks_usec()
	for pass_id in range(120):
		var sign_value:=1. if pass_id%2==0 else -1.
		for tick in range(80):
			var delta:=Vector2(.375*sign_value,.125*sign_value)
			var before:Vector2=cursor.pointer_position
			raw+=delta
			logical+=delta*2.
			motion(raw,delta)
			count+=1
			precise=precise and cursor.pointer_position.distance_to(logical)<.001 and spy.last_at.distance_to(logical)<.001
			monotonic=monotonic and (cursor.pointer_position-before).dot(delta)>0.
	var elapsed_us:=Time.get_ticks_usec()-started
	check(precise and monotonic,"All %d queued high-gain real root input events produce exact monotonic logical positions"%count)
	check(spy.genuine-before_events==count and cursor._motion_state.warp_count==before_warps,"No duplicated input and no per-motion hardware warp in the event path")
	print("Synthetic root event-to-reticle+GUI dispatch: ",count," events in ",elapsed_us," us (",float(elapsed_us)/count," us/event; not physical latency)")
	# Simulate one real frame synchronization and both ways Windows can
	# deliver queued old positions / native warp feedback.
	motion(Vector2(400,200))
	motion(Vector2(410,200),Vector2(10,0))
	var state=cursor._motion_state
	state.warped=true
	state.warp_source=state.raw
	state.warp_target=state.target.round()
	var old_target:Vector2=state.warp_target
	motion(Vector2(411,200),Vector2(1,0))
	check(cursor.pointer_position==Vector2(422,200),"Physical motion queued before the warp does not jump backwards")
	var activity:=spy.genuine
	motion(old_target,old_target-Vector2(411,200))
	check(cursor.pointer_position==Vector2(422,200) and spy.last_motion==Vector2.ZERO and spy.genuine==activity,"Delayed native warp echo is consumed with zero logical activity")
	motion(Vector2(430,200),Vector2(10,0))
	state.warped=true
	state.warp_source=state.raw
	state.warp_target=state.target.round()
	var target:Vector2=state.target
	var hardware_after:Vector2=state.warp_target+Vector2(3,2)
	motion(hardware_after,hardware_after-state.raw)
	check(cursor.pointer_position.distance_to(target+Vector2(6,4))<.001,"Coalesced warp feedback and real motion apply gain only to the actual physical delta")
	var shown:Vector2=cursor.pointer_position
	motion(hardware_after)
	check(cursor.pointer_position==shown and spy.last_motion==Vector2.ZERO,"Redundant zero-motion platform event cannot restore stale hardware point")
	# Saturation does not bank pressure in an invisible position.
	var right:=root.get_visible_rect().end.x-1.
	motion(Vector2(right-6,300))
	motion(Vector2(right-2,300),Vector2(4,0))
	check(cursor.pointer_position.x==right,"Fast pointer clamps at the actual logical viewport edge")
	motion(Vector2(right-3,300),Vector2(-1,0))
	check(is_equal_approx(cursor.pointer_position.x,right-2.),"A one-unit reverse movement responds immediately after edge clamp")
	cursor._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	cursor._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	motion(Vector2(420,260))
	check(cursor.pointer_position==Vector2(420,260) and not state.pending,"Focus regain reanchors virtual cursor without a synthetic jump")
	cursor._reset_all_motion()
	motion(Vector2(560,300))
	check(cursor.pointer_position==Vector2(560,300),"Viewport-size reset discards old pending gain before fresh logical input")
	check(cursor.pointer_cell()==2. and cursor.reticle.scale==Vector2(2,2),"Native 2-logical-pixel cursor pitch unchanged")
	if DisplayServer.get_name()!="headless":
		await capture("pointer-stress")
	# Actual test area from the real Studio menu; no changes to the main
	# preview panel's direction controls and no inventory/save mutations.
	flow.open_destination("dungeon")
	await frames()
	var dungeon=flow.active
	var pause:=InputEventKey.new()
	pause.physical_keycode=KEY_ESCAPE
	pause.keycode=KEY_ESCAPE
	pause.pressed=true
	root.push_input(pause,true)
	await frames()
	check(dungeon.paused and settings.visible,"Actual Pause opens the active Studio host")
	settings.open_studio()
	await frames()
	var studio=settings.studio
	check(is_instance_valid(studio),"Real Sprite Studio opens from the game")
	if not is_instance_valid(studio): quit(failures+1);return
	for body_type in ["male","female","elderly"]:
		studio._set_body_type(body_type)
		if body_type=="male":
			studio.model.look.right_arm="sword"
			studio.model.look.left_arm="shield"
		settings.open_studio_test()
		await frames()
		var area=settings.studio_test
		area.set_physics_process(false)
		var all_headings:=true
		var shared_coordinates:=true
		var origin:Vector2=area.player-Vector2(0.,30.)
		for heading in range(8):
			var axis:=Vector2.from_angle(heading*TAU/8.)
			var local:Vector2=(origin+axis*75.)*area.size/area.TEST_EXTENT
			var target_at:Vector2=area.get_global_transform_with_canvas()*local
			var start_at:=target_at-Vector2(12.,8.)
			motion(start_at)
			motion(start_at+Vector2(6.,4.),Vector2(6.,4.))
			area.advance_preview(0.,Vector2.ZERO,false,false)
			if area.facing.dot(axis)<=.999 or cursor.pointer_position.distance_to(target_at)>=.001 or area.aim_local.distance_to(local)>=.001:
				print("Aim probe ",body_type," heading ",heading," facing ",area.facing," expected ",axis," cursor ",cursor.pointer_position," expected screen ",target_at," aim ",area.aim_local," expected local ",local," valid ",area.aim_valid," sensitivity ",cursor.sensitivity)
			all_headings=all_headings and area.facing.dot(axis)>.999
			shared_coordinates=shared_coordinates and cursor.pointer_position.distance_to(target_at)<.001 and area.aim_local.distance_to(local)<.001
			area.advance_preview(0.,-axis,false,false)
			all_headings=all_headings and area.facing.dot(axis)>.999 and area.pose_clip=="Walk"
		check(all_headings and shared_coordinates,body_type+" Test actor turns through every stationary/walking heading exactly toward adjusted reticle")
		var aim_origin:Vector2=area.player-Vector2(0.,30.)
		var target_at:Vector2=area.get_global_transform_with_canvas()*((aim_origin+Vector2(80.,0.))*area.size/area.TEST_EXTENT)
		motion(target_at)
		area.advance_preview(0.,Vector2.ZERO,false,false)
		await capture("studio-"+body_type+"-east")
		if body_type=="male":
			area._begin_attack()
			var locked:Vector2=area.attack_facing
			motion(area.get_global_transform_with_canvas()*((aim_origin-Vector2(80.,0.))*area.size/area.TEST_EXTENT))
			area.advance_preview(0.,Vector2.ZERO,false,false)
			check(area.attack_left>0. and area.facing==locked,"Committed male attack does not turn with a later mouse move")
		settings.close_studio_test()
		await frames()
		check(settings.studio==studio and studio.visible,"Returning preserves main studio and its body selector")
	settings.close_studio()
	cursor.set_sensitivity(saved)
	cursor.set_process(true)
	print("Pointer motion stress audit: ",checks," checks; failures ",failures)
	quit(failures)