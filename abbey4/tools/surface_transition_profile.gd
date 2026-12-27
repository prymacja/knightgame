extends SceneTree
# Opt-in actual surface-stage handler and rendered frame/fence timings.
# Directly drives the same expedition _open_surface handler as travel;
# omits menu click latency. Repeated entries use the real generated NPCs
# and fresh per-transition save checkpoints in an isolated run directory.
func _initialize()->void:run.call_deferred()
func frame()->void:
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw;root.get_texture().get_image()
func run()->void:
	change_scene_to_file("res://game_flow.tscn");await frame();await frame()
	current_scene.open_destination("expedition");await frame();var demo=current_scene.active
	demo.store.directory="user://settlement-entry-profile-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frame();await frame()
	for place in ["world","town","world","village","world","town","world","village"]:
		var start:=Time.get_ticks_usec();demo._open_surface(place);var end:=Time.get_ticks_usec();var pop:Variant=demo.stage.inhabitants;var initial:=0.;var builds:=0;var costs:=0.
		if pop!=null:
			initial=pop.initial_ms;builds=pop.total_builds
			for role in pop.pose_costs:
				for cost in pop.pose_costs[role]:costs+=float(cost)
		await frame();var first:=Time.get_ticks_usec();await frame();var second:=Time.get_ticks_usec()
		print("TRANSITION ",place," handler_ms=",(end-start)/1000.," frame_ms=",(first-end)/1000.," second_ms=",(second-first)/1000.," population_initial_ms=",initial," pose_ms=",costs," builds=",builds)
	quit()
