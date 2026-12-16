extends SceneTree
# Run with Godot --fixed-fps 60 --script res://tools/dragon.gd
var failed := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:
		failed += 1

func _initialize():
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_F3
	key.pressed=true
	Input.parse_input_event(key)
	for i in 6:
		await process_frame
	var g=current_scene
	if g==null or g.enemies.size()!=1 or not g.enemies[0].dragon:
		push_error("No Amphisbaena duel")
		quit(1)
		return
	g.settings.godmode=false # Observe damage even when the saved preset grants invulnerability.
	var beast = g.enemies[0]
	var sheet = g.painting
	var atlas := Rect2i(Vector2i.ZERO,sheet.DRAGON.get_size())
	var valid: bool = sheet.dragon_cells.size()==1472 and sheet.dragon_anchors.size()==1472
	for cell in sheet.dragon_cells:
		valid = valid and cell.has_area() and atlas.encloses(cell)
	check(valid,"all 92 poses in 16 directions fit in the atlas")
	check(sheet.MAPS[sheet.DRAGON].get_size()==sheet.DRAGON.get_size(),"specular map registration")
	var phases := {}
	var hit := false
	for i in 200:
		await process_frame
		g.mouse_in_window=false
		g.paused=false
		var cell: int = sheet.dragon_frame(beast)
		var pose := floori(cell/16.)
		phases[beast.mode] = pose
		if g.hp<100:
			hit = g.hp==72 and pose==74
			break
	check(phases.get("walk",-1) in range(40,60),"Walk")
	check(phases.get("idle",-1) in range(40),"Idle")
	check(phases.get("wind",-1) in range(60,92),"Bite preparation")
	check(hit,"contact on bite frame 14")
	g.enemies.clear()
	g.player=Vector2(806,328)
	g.wave=2
	g._spawn()
	check(g.enemies.size()==3 and g.enemies.back().dragon,"normal final wave")
	quit(failed)
