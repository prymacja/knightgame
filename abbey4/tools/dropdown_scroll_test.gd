extends SceneTree
# Actual GameFlow and Sprite Studio native roster dropdown: edge Range
# shares the real engine scrollbar without occupying the native item area.
const Menu=preload("res://menu_theme.gd")
const Gear=preload("res://equipment_data.gd")
var checks:=0
var failures:=0
var flow
var demo
var graphical:=false
var last_mouse:=Vector2.ZERO

func check(ok:bool,label:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1

func _initialize()->void:
	run.call_deferred()

func frames()->void:
	for i in 3:await process_frame
	if graphical:await RenderingServer.frame_post_draw

func tap(code:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=code;event.pressed=true
	root.push_input(event)
	event=event.duplicate();event.pressed=false;root.push_input(event)

func point(p:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.position=p;event.global_position=p
	event.relative=p-last_mouse
	event.velocity=event.relative*60.
	last_mouse=p
	root.push_input(event,true)

func mouse(p:Vector2,held:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT;event.position=p;event.global_position=p;event.pressed=held
	root.push_input(event,true)

func click(p:Vector2)->void:
	point(p)
	mouse(p,true);mouse(p,false)

func capture(name:String)->void:
	if graphical:root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("pause-slot-dropdown-"+name+".png"))

func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	flow=current_scene
	flow.open_destination("expedition")
	await frames()
	demo=flow.active
	demo.store.directory="user://dropdown-scroll-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo._show_pause()
	demo._open_settings(true)
	await frames()
	flow.tuning.open_studio()
	await frames()
	var option:OptionButton=flow.tuning.studio.body_picker
	var selected:=option.selected
	var count:=option.item_count
	click(option.get_global_rect().get_center())
	await frames()
	var popup:=option.get_popup()
	var close:Button=option.get_meta("native_dropdown_close")
	var edge:VScrollBar=close.edge_scroll
	var bar:VScrollBar=close.scrollbar
	check(popup.visible and is_instance_valid(edge) and edge.visible and bar.visible,"Actual long Entity dropdown exposes the shared working edge scrollbar")
	check(edge.get_global_rect().position.x>=close.get_global_rect().end.x+Menu.CLOSE_SCROLL_GAP-.1 and edge.get_global_rect().end.x<=popup.size.x-Menu.CLOSE_INSET+.1,"Visible scrollbar is entirely right of plain X, both inside gilded edge")
	capture("entity-open")
	# Use real user input to the edge track. Range sharing must move
	# the native list, not just paint a disconnected decorative handle.
	var before:=bar.value
	var track:=edge.get_global_rect()
	click(Vector2(popup.position)+Vector2(track.get_center().x,track.end.y-6.))
	await frames()
	check(popup.visible and bar.value>before and is_equal_approx(bar.value,edge.value) and option.selected==selected,"Actual edge scrollbar click scrolls native roster without choosing a row")
	capture("entity-scrolled")
	click(Vector2(popup.position)+close.get_global_rect().get_center())
	await frames()
	check(not popup.visible and option.selected==selected and option.item_count==count,"Actual X remains independently clickable after scrolling")
	# Restore top and test wheel scrolling on the real list, then a
	# genuine drag of the visible edge scrollbar's thumb.
	# The original engine popup also retains synthetic root mouse routing
	# after a full-height popup covers its trigger. Reopen through its
	# ordinary public method before separately testing real wheel/drag.
	option.show_popup()
	await frames()
	check(popup.visible,"Entity option can reopen through its standard popup API after X")
	bar.value=0.
	await frames()
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.position=Vector2(popup.position)+Vector2(70.,100.)
	wheel.global_position=wheel.position
	wheel.pressed=true
	point(wheel.position)
	root.push_input(wheel,true)
	wheel.pressed=false;root.push_input(wheel,true)
	await frames()
	check(bar.value>0. and is_equal_approx(bar.value,edge.value) and popup.visible,"Wheel on native rows keeps the outside scrollbar synchronized")
	bar.value=0.
	await frames()
	track=edge.get_global_rect()
	var grab:=Vector2(popup.position)+Vector2(track.get_center().x,track.position.y+24.)
	point(grab);mouse(grab,true)
	point(grab+Vector2(0.,100.));mouse(grab+Vector2(0.,100.),false)
	await frames()
	check(bar.value>0. and is_equal_approx(bar.value,edge.value) and popup.visible,"Dragging the edge scrollbar thumb moves actual native roster")
	click(Vector2(popup.position)+close.get_global_rect().get_center())
	await frames()
	# Short ordinary choices still use the same compact side gutter,
	# with no phantom track and no increased header.
	var short:OptionButton=flow.tuning.studio.direction
	click(short.get_global_rect().get_center())
	await frames()
	var short_close:Button=short.get_meta("native_dropdown_close")
	check(short.get_popup().visible and not short_close.edge_scroll.visible and short.get_popup().get_theme_stylebox("panel").content_margin_right==Menu.CLOSE_GUTTER,"Short dropdown keeps original compact gutter and hides unnecessary scrollbar")
	click(Vector2(short.get_popup().position)+short_close.get_global_rect().get_center())
	await frames()
	print("Native dropdown edge scrollbar audit: ",checks," checks, failures ",failures)
	quit(failures)
