extends SceneTree

# Run with Godot 4.8 and a renderer. The pose duration is defined in fixed
# physics ticks; several redraws per tick must keep the same pose and trail.
const DT := 1.0/60.0
var failures := 0
var g

func _check(ok:bool, message:String) -> void:
	if not ok:
		failures+=1
		print("FAIL ",message)

func _render() -> void:
	await process_frame
	await RenderingServer.frame_post_draw

func _initialize() -> void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	g=current_scene
	g.set_physics_process(false)
	g.phase=g.Phase.FIGHT
	g.exploration=true
	g.paused=false
	g.settings.godmode=true
	g.enemies.clear()
	g.player=Vector2(824,-850)
	g.velocity=Vector2.ZERO
	g.direction=Vector2.RIGHT
	g.mouse_in_window=false
	var slider:HSlider=g.tuning.sliders["attack_linger_frames"]
	slider.value=8.
	_check(is_equal_approx(g.settings.attack_linger_frames,8.),"slider updates live settings dictionary")
	if DisplayServer.get_name()=="headless":
		_check(false,"renderer test requires a GPU/display server")
		print("attack pose hold failures ",failures)
		quit(failures)
		return

	g.attack_held=true
	g._knight(DT,Vector2.ZERO,false)
	g.attack_held=false
	await _render()
	var attack_ticks:=0
	while g.swing>0. and attack_ticks<90:
		g._knight(DT,Vector2.ZERO,false)
		attack_ticks+=1
		await _render()
	_check(g.swing==0.,"test slash reaches its terminal frame")
	_check(g.attack_linger_frames_left==8,"nonzero slider loads eight fixed ticks")
	_check(g.attack_pose_hold,"pose hold begins on the swing end tick")
	_check(g.painting.last_attack_pose.get("swing_id",-1)==g.swing_id,"renderer captured the actual last attack pose")
	_check(not g.painting.held_trail.is_empty(),"renderer captured the terminal slash trail")
	var terminal_pose:Dictionary=g.painting.last_attack_pose.duplicate(true)
	var trail:Dictionary=g.painting.held_trail.duplicate(true)
	_check(float(trail.get("alpha",0.))>=.15,"terminal trail sample remains visibly opaque")
	var output:=OS.get_environment("ABBEY_HOLD_CAPTURE")
	if output!="":
		get_root().get_texture().get_image().save_png(output.path_join("hold-start.png"))

	# Multiple render calls without a simulation tick cannot consume linger.
	var trail_alpha:=float(g.light.get_shader_parameter("trail_alpha"))
	for i in 3:
		await _render()
		_check(g.attack_linger_frames_left==8,"redraw does not consume fixed-tick linger")
		_check(g.painting.last_attack_pose==terminal_pose,"pose stays identical across redraws")
		_check(is_equal_approx(float(g.light.get_shader_parameter("trail_alpha")),trail_alpha),"trail alpha stays identical across redraws")
	if output!="":
		get_root().get_texture().get_image().save_png(output.path_join("hold-redraw.png"))

	g.attack_held=true
	for tick in 8:
		g._knight(DT,Vector2.ZERO,false)
		_check(g.swing==0.,"no new attack before hold tick %d finishes"%(tick+1))
		_check(g.attack_pose_hold,"pose remains held on fixed tick %d"%(tick+1))
		_check(g.painting.last_attack_pose==terminal_pose,"held pose stays at the terminal sample")
		_check(g.painting.held_trail==trail,"held trail sample remains unchanged")
		await _render()
	_check(g.attack_linger_frames_left==0,"exactly eight fixed ticks are consumed")
	g._knight(DT,Vector2.ZERO,false)
	_check(g.swing>0.,"next attack can begin immediately after the eighth hold tick")
	_check(g.swing_id==terminal_pose.swing_id+1,"next attack receives one new swing id")
	g.attack_held=false

	# A zero value disables both the pose lock and its persistent trail.
	slider.value=0.
	_check(is_zero_approx(g.settings.attack_linger_frames),"zero slider updates live settings")
	g.swing=.001
	g.swing_duration=.495
	g.attack_linger_frames_left=0
	g.attack_pose_hold=false
	g.attack_held=false
	g._knight(DT,Vector2.ZERO,false)
	await _render()
	_check(g.swing==0.,"zero-linger test swing ends")
	_check(g.attack_linger_frames_left==0 and not g.attack_pose_hold,"zero slider creates no hold ticks")
	_check(float(g.light.get_shader_parameter("trail_alpha"))<.001,"zero slider leaves no persistent trail")	
	print("attack pose hold checks failures ",failures)
	quit(failures)
