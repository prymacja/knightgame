extends SceneTree
# Exercise the real key shortcut, presentation and contact window.
func _initialize():
	change_scene_to_file("res://vigil.tscn")
	await process_frame
	await process_frame
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_F3
	key.pressed=true
	Input.parse_input_event(key)
	for i in 6: await process_frame
	var g=current_scene
	if g==null or g.enemies.size()!=1 or not g.enemies[0].dragon:
		push_error("No duel")
		quit(1)
		return
	g.mouse_in_window=false
	g.direction=Vector2.RIGHT
	var d=g.enemies[0]
	var seen:Dictionary={}
	var args=OS.get_cmdline_user_args()
	var hit:=false
	for i in 300:
		await process_frame
		g.paused=false
		g.mouse_in_window=false
		await RenderingServer.frame_post_draw
		var dragon=g.painting.stage.actor[d]
		var animator=dragon.get_meta("animator")
		if not d.mode in seen:
			print(d.mode," ",animator.current_animation," ",g.player.distance_to(d.pos))
			seen[d.mode]=animator.current_animation
		if g.hp<100 and not hit:
			print("Contact ",animator.current_animation," ",animator.current_animation_position," health ",g.hp)
			hit=animator.current_animation=="Bite" and absf(animator.current_animation_position-.9)<.09 and g.hp==72
		if args.size() and (i in [8,36,64,83,100,115,126,133,141]):
			root.get_texture().get_image().save_png(args[0]+str(i)+".png")
		if hit and i>152:
			break
	var good=hit and seen.get("walk")=="Walk" and seen.get("idle")=="Idle" and seen.get("wind")=="Bite"
	print("PASS original clips and bite" if good else "FAIL clip timing")
	quit(0 if good else 1)
