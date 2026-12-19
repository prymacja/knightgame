extends SceneTree

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow = current_scene
	if not is_instance_valid(flow) or not flow.tuning.main_page.visible:
		push_error("The Abbey4 launcher did not initialize.")
		quit(1)
		return
	flow.open_destination("dungeon")
	await process_frame
	if flow.destination != "dungeon" or not is_instance_valid(flow.active) or flow.active.enemies.size() != 2:
		push_error("Dungeon Demo did not initialize.")
		quit(1)
		return
	flow.open_destination("expedition")
	await process_frame
	if flow.destination != "expedition" or not is_instance_valid(flow.active):
		push_error("Game Demo did not initialize.")
		quit(1)
		return
	print("Abbey4 launch check passed")
	quit()
