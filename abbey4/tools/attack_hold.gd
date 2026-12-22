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
	# Hidden test windows can receive a focus-loss pause between ticks.
	g.paused=false
	g.painting.queue_redraw()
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
	for i in 90:
		g._knight(DT,Vector2.ZERO,false)
		await _render()
		if g.attack_pose_hold:break
	var id=g.swing_id
	var rig=g.painting.knight
	var strike=rig.spark.get_data()
	_check(rig.j.frame==9 and not rig.spark.is_invisible() and g.light.get_shader_parameter("trail_sheet")==rig.sweep_texture,"renderer uses strike frame 9")
	g.attack_held=true
	for i in 8:
		_check(g.attack_pose_hold and g.attack_linger_frames_left==8-i,"hold duration")
		await _render()
		_check(rig.j.frame==9 and rig.spark.get_data()==strike and g.swing_id==id,"same strike frame")
		_check(g.light.get_shader_parameter("trail_alpha")>.99,"steady arc")
		g._knight(DT,Vector2.ZERO,false)
		await _render()
	_check(not g.attack_pose_hold,"hold released")
	var alpha:=1.
	var samples:=0
	for i in 60:
		var a:float=g.light.get_shader_parameter("trail_alpha")
		_check(a<=alpha+.001,"no flash")
		if a<alpha and a>0.:samples+=1
		alpha=a
		if g.swing<=0.:break
		g._knight(DT,Vector2.ZERO,false)
		await _render()
	_check(samples>=3 and alpha==0.,"gradual fade to zero")
	g._knight(DT,Vector2.ZERO,false)
	_check(g.swing_id==id+1,"next swing after recovery")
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
