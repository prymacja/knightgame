extends SceneTree

# Persistent root pointer regression. Drive the real launcher, pause,
# inventory, settings and expedition destinations, not sample UI widgets.
var checks:=0
var failures:=0
var cursor
var out_dir:=""

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void:
	if "--preview" in OS.get_cmdline_user_args():
		out_dir=OS.get_environment("TEMP").path_join("knightgame-pointer-render")
		DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	cursor=root.get_node("GamePointer")
	var flow=current_scene
	check(cursor.get_parent()==root and cursor.layer>30 and cursor.reticle.get_parent()==cursor and cursor.reticle is Node2D,"Singleton is always in the root foreground, never a mouse-consuming Control")
	check(cursor.active_game()==null,"Startup uses default native reticle")
	await probe(Vector2(640,350),"startup")
	check(not Input.use_accumulated_input,"Launcher receives unaccumulated mouse events")
	var starter:Button=flow.tuning.main_page.get_children()[0]
	click(starter.get_global_rect().get_center())
	await process_frame
	await process_frame
	check(is_instance_valid(flow.play_slots) and flow.active==null,"Hidden OS pointer still clicks real Play button")
	if not is_instance_valid(flow.play_slots):
		quit(failures)
		return
	await probe(flow.play_slots.choices[0].get_global_rect().get_center(),"play-slots")
	flow.open_destination("dungeon") # Internal test arena, not a launcher destination.
	await process_frame
	await process_frame
	var dungeon=flow.active
	check(cursor.active_game()==dungeon,"Dungeon style comes from current floor, with fixed HUD pointer size")
	await probe(Vector2(640,350),"gameplay")
	var original_distance:float=dungeon.settings.distance
	var original_view:Vector2=dungeon.view_size
	dungeon.settings.distance=5.
	dungeon.zoom_distance=-1.
	dungeon._set_distance(0.)
	cursor._sync_shape()
	check(dungeon.view_size.x<original_view.x and cursor.pointer_cell()==2.,"A dramatically closer dungeon camera cannot resize root mouse reticle")
	await probe(Vector2(640,350),"gameplay-close-zoom")
	dungeon.settings.distance=original_distance
	dungeon.zoom_distance=-1.
	dungeon._set_distance(0.)
	check(not Input.use_accumulated_input,"Active combat also receives immediate mouse events")
	# One sub-pixel physical delta must still mark active aiming with input
	# unbatched; the exact event position drives both aim and reticle.
	dungeon.aimed=false
	var tiny:=InputEventMouseMotion.new()
	tiny.position=Vector2(641.5,351.)
	tiny.global_position=tiny.position
	tiny.relative=Vector2(.5,0.)
	root.push_input(tiny,true)
	check(dungeon.aimed and dungeon.pointer==tiny.position and cursor.pointer_position==tiny.position,"Tiny unaccumulated gameplay motion marks aim at exact same click point")
	key(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(dungeon.paused and flow.tuning.pause_page.visible,"Escape opens pause")
	check(cursor.active_game()==dungeon and cursor.pointer_style()==dungeon.arena_style,"Pause retains identical dungeon reticle style")
	await probe(flow.tuning.resume_button.get_global_rect().get_center(),"pause")
	check(not Input.use_accumulated_input,"Pause menu receives mouse events without frame batching")
	click(flow.tuning.dungeon_navigation_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	check(flow.tuning.tabs.current_tab==flow.tuning.teleport_tab,"Dungeon Demo opens actual Navigation tab")
	click(flow.tuning.enemy_spawner_button.get_global_rect().get_center())
	await process_frame
	await process_frame
	check(flow.tuning.enemy_spawner_page.visible and not flow.tuning.tabs.visible,"Dungeon Demo Navigation opens enemy spawner using real click")
	await probe(Vector2(640,350),"dungeon-enemy-spawner")
	key(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(flow.tuning.tabs.visible and flow.tuning.tabs.current_tab==flow.tuning.teleport_tab,"Escape backs out of stand-alone enemy spawner to Navigation")
	key(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(flow.tuning.pause_page.visible,"Escape closes Navigation-like menu back to Pause")
	click(flow.tuning.resume_button.get_global_rect().get_center())
	await process_frame
	check(not dungeon.paused,"Reticle clicks the real Continue button")
	key(KEY_E)
	await process_frame
	await process_frame
	check(flow.equipment.visible and dungeon.paused,"Inventory opens")
	await probe(Vector2(640,350),"inventory")
	key(KEY_ESCAPE)
	await process_frame
	await process_frame
	flow.open_destination("")
	await process_frame
	check(cursor.active_game()==null and root.get_node("GamePointer")==cursor,"Old floor is released; same root reticle survives launcher")
	flow.open_destination("expedition")
	await process_frame
	await process_frame
	var demo=flow.active
	demo.store.directory="user://pointer-regression"
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	await process_frame
	check(cursor.active_game()==null,"Surface town uses root fallback without stale dungeon")
	await probe(Vector2(640,350),"town")
	demo.teleport("world")
	await process_frame
	await process_frame
	check(demo.run.location=="world" and cursor.active_game()==null,"World map keeps root cursor")
	await probe(Vector2(640,350),"world")
	demo.pause_stage()
	demo._open_settings(true)
	await process_frame
	await process_frame
	check(flow.tuning.tabs.current_tab==flow.tuning.teleport_tab,"Navigation tab opened")
	await probe(Vector2(640,350),"navigation")
	# Actual OptionButton popup in the admin tab is its own Window viewport.
	for tab in flow.tuning.tabs.get_tab_count():
		if flow.tuning.tabs.get_tab_title(tab)=="Admin Commands": flow.tuning.tabs.current_tab=tab
	await process_frame
	await process_frame
	var popup:PopupMenu=flow.tuning.cycle_picker.get_popup()
	flow.tuning.cycle_picker.show_popup()
	await process_frame
	await process_frame
	check(popup.visible and cursor._popup_pointers.has(popup),"Embedded dropdown has the same non-interactive reticle above its own viewport")
	if cursor._popup_pointers.has(popup):
		var popup_reticle:Node2D=cursor._popup_pointers[popup]
		check(popup_reticle.get_parent().get_parent()==popup and popup_reticle.get_parent().layer>30,"Popup pointer drawn above dropdown controls")
	popup.hide()
	await process_frame
	check(root.get_node("GamePointer")==cursor,"Closing dropdown retains persistent cursor")
	flow.tuning.open_item_spawner()
	await process_frame
	await process_frame
	check(flow.tuning.item_spawner_page.visible and not flow.tuning.tabs.visible,"Item spawner uses same cursor layer")
	await probe(Vector2(640,350),"item-spawner")
	demo.teleport("floor:1")
	var deadline:=Time.get_ticks_msec()+15000
	while demo.loading_floor and Time.get_ticks_msec()<deadline:
		await process_frame
	check(demo._in_floor(),"Expedition floor loads")
	if demo._in_floor():
		check(cursor.active_game()==demo.stage,"Active Game Demo floor binds actual native reticle")
		demo.pause_stage()
		demo._open_settings(true)
		if flow.tuning.has_method("open_enemy_spawner"):
			flow.tuning.tabs.current_tab=flow.tuning.teleport_tab
			await process_frame
			click(flow.tuning.enemy_spawner_button.get_global_rect().get_center())
			await process_frame
			await process_frame
			check(flow.tuning.enemy_spawner_page.visible and not flow.tuning.tabs.visible,"Enemy spawner opens")
			await probe(Vector2(640,350),"enemy-spawner")
	cursor._notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	check(not cursor.pointer_is_visible(),"Reticle hides when mouse leaves the game window")
	print("Game pointer checks ",checks,"; failures ",failures)
	quit(failures)

func move(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)

func click(at:Vector2)->void:
	move(at)
	for down in [true,false]:
		var button:=InputEventMouseButton.new()
		button.position=at
		button.global_position=at
		button.button_index=MOUSE_BUTTON_LEFT
		button.pressed=down
		root.push_input(button,true)

func key(code:Key)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=true
	root.push_input(event,true)

func probe(at:Vector2,name:String)->void:
	# This GUI proof is an offscreen hidden game instance; feed a real root
	# mouse event at the requested menu point instead of moving the user's
	# physical mouse. Freeze polling only while reading the framebuffer.
	cursor.set_process(false)
	cursor.mouse_inside=true
	move(at+Vector2(11,7))
	check((cursor.reticle.position+cursor.reticle.scale*.5).distance_to(at+Vector2(11,7))<1.,"Immediate native transform follows mouse event before any frame")
	move(at)
	check((cursor.reticle.position+cursor.reticle.scale*.5).distance_to(at)<1.,name+" no interpolation or stale mouse position")
	check(cursor.pointer_position==at and cursor.pointer_is_visible(),name+" receives root input and shows native reticle")
	check(root.get_node("GamePointer")==cursor,name+" uses the same singleton")
	check(cursor.pointer_cell()==2. and cursor.reticle.scale==Vector2(2,2),name+" uses the shared native 2 logical screen pixels per cell")
	if DisplayServer.get_name()!="headless":
		check(Input.mouse_mode==Input.MOUSE_MODE_HIDDEN,name+" never shows the OS arrow")
		cursor.reticle.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		if not out_dir.is_empty():
			var image:=root.get_texture().get_image()
			# The exact center gold cell must be visibly above all menu/scene ink.
			if cursor.pointer_style()=="Default":
				var color:=image.get_pixelv(Vector2i(at))
				check(color.is_equal_approx(Color("b19563")),name+" rendered the gold center atop the actual root framebuffer: "+str(color))
				var origin:=Vector2i(cursor.reticle.position)
				var matches:=0
				var samples:=0
				for y in range(-4,5):
					for x in range(-4,5):
						var d:=absi(x)+absi(y)
						if d>4: continue
						var expected:=Color("b19563") if d==0 else (Color("e1d3b1") if d==3 else Color("100f0d"))
						for sy in 2:
							for sx in 2:
								var actual:=image.get_pixelv(origin+Vector2i(x*2+sx,y*2+sy))
								samples+=1
								matches+=int(actual.is_equal_approx(expected))
				check(matches==samples and samples==164,name+" actual framebuffer contains every native 2x2 cell of identical 18x18 cursor (%d/%d)"%[matches,samples])
			image.save_png(out_dir.path_join(name+".png"))
	cursor.set_process(true)
