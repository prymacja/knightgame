extends SceneTree
const Menu=preload("res://menu_theme.gd")
const Travel=preload("res://travel_view.gd")
const Village=preload("res://village_view.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func _initialize()->void: run.call_deferred()
func frame()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
func capture(name:String)->void:
	await frame()
	if DisplayServer.get_name()!="headless":
		var path:=OS.get_temp_dir().path_join("map-heading-"+name+".png")
		root.get_texture().get_image().save_png(path)
		print("Actual rendered screenshot: ",path)
func move_to(at:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	root.push_input(event,true)
func click(at:Vector2)->void:
	move_to(at)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=at
		event.global_position=at
		root.push_input(event,true)
func plain_half(close:Button)->bool:
	return close.text=="X" and is_equal_approx(close.self_modulate.a,.5) and close.get_theme_stylebox("normal") is StyleBoxEmpty and close.get_theme_stylebox("hover") is StyleBoxEmpty and close.size.x>=32. and close.size.y>=28.
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frame()
	var flow=current_scene
	flow.open_destination("expedition")
	await frame()
	var demo=flow.active
	demo.store.directory="user://map-heading-audit"
	demo.seed_text="42"
	demo._start_run()
	await frame()
	check(demo.run.location=="town" and demo.stage.MAP_HEADING_FONT==Menu.HEADER and demo.stage.MAP_HEADING_SIZE==40,"Town Map title uses 40px shared display header")
	check(demo.stage.font==Menu.FONT and demo.date_hud.get_theme_font("font")==Menu.FONT,"Town marker labels, hints and date retain small-text font")
	await capture("town")
	demo._travel("world")
	await frame()
	var world=demo.stage
	var site:Dictionary=world.landmarks.filter(func(v):return v.kind=="village")[0]
	world.player=world.region.valid_arrival(site.position)
	demo._travel(site.destination)
	await frame()
	check(demo.stage is Village and demo.stage.MAP_HEADING_FONT==Menu.HEADER and demo.stage.MAP_HEADING_SIZE==40 and demo.stage.village_label==site.label,"Real Village arrival uses matching display heading at native scale")
	check(demo.stage.font==Menu.FONT and demo.date_hud.get_theme_font("font")==Menu.FONT,"Village service labels and calendar remain small text")
	await capture("village")
	demo._open_settings(true)
	await frame()
	var tuning=flow.tuning
	for i in tuning.tabs.get_tab_count():
		if tuning.tabs.get_tab_title(i)=="Admin Commands": tuning.tabs.current_tab=i
	await frame()
	var option:OptionButton=tuning.cycle_picker
	click(option.get_global_rect().get_center())
	await frame()
	var popup:=option.get_popup()
	var close:Button=option.get_meta("native_dropdown_close")
	check(popup.visible and plain_half(close) and close.position.y>=Menu.CLOSE_INSET and close.get_global_rect().end.x<=popup.size.x-Menu.CLOSE_INSET,"Live native dropdown has unboxed half-opacity X clear of frame")
	await capture("native-x")
	var before:=option.selected
	var at:=Vector2(popup.position)+close.get_global_rect().get_center()
	move_to(at)
	await frame()
	check(plain_half(close),"Native X stays at 50% on actual hover")
	click(at)
	await frame()
	check(not popup.visible and option.selected==before,"Native half-opacity X retains click and exact selection")
	tuning.open_studio()
	await frame()
	var studio=tuning.studio
	var selector=studio.layer_selectors.values().filter(func(node):return node.is_visible_in_tree())[0]
	click(selector.trigger.get_global_rect().get_center())
	await frame()
	var x:Button=selector.close_button
	check(selector.popup.visible and plain_half(x) and x.get_global_rect().end.x<=selector.popup.size.x-Menu.CLOSE_INSET,"Actual custom dropdown uses same plain 50% X inside frame")
	await capture("custom-x")
	var location:=Vector2(selector.popup.position)+x.get_global_rect().get_center()
	move_to(location)
	await frame()
	check(plain_half(x),"Custom X remains at 50% when hovered")
	click(location)
	await frame()
	check(not selector.popup.visible,"Custom half-opacity X retains real click target")
	print("Map heading and close audit: ",checks," checks; ",failures," failures")
	quit(failures)
