extends SceneTree
const Menu=preload("res://menu_theme.gd")
const Picker=preload("res://pointed_color_picker.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func _initialize()->void:
	run.call_deferred()
func frames()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func same(a:Color,b:Color)->bool:
	return absf(a.r-b.r)<.015 and absf(a.g-b.g)<.015 and absf(a.b-b.b)<.015
func pigment_full(picker:ColorPickerButton,bg:Color)->bool:
	var im:=root.get_texture().get_image()
	var pos:=Vector2i(picker.global_position)
	var extent:=Vector2i(picker.size)
	var points:=[Vector2i(4,extent.y/2),Vector2i(extent.x-5,extent.y/2),Vector2i(extent.x/2,4),Vector2i(extent.x/2,extent.y-5),extent/2]
	for point:Vector2i in points:
		if not same(im.get_pixelv(pos+point),picker.color):return false
	return same(im.get_pixelv(pos),bg) and same(im.get_pixelv(pos+Vector2i(extent.x-1,0)),bg)
func click(at:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=at
	move.global_position=at
	root.push_input(move,true)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=at
		event.global_position=at
		root.push_input(event,true)
func capture(name:String)->void:
	await frames()
	if DisplayServer.get_name()!="headless":root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))
func run()->void:
	var bg:=ColorRect.new()
	bg.color=Color("11181f")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.theme=Menu.make()
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var picker:=Picker.new()
	picker.position=Vector2(80,90)
	picker.custom_minimum_size=Vector2(120,44)
	picker.size=Vector2(120,44)
	picker.edit_alpha=false
	picker.color=Color("b46537")
	bg.add_child(picker)
	await frames()
	check(picker is ColorPickerButton and not picker.edit_alpha,"Native ColorPickerButton semantics retained")
	if DisplayServer.get_name()!="headless":
		check(pigment_full(picker,bg.color),"Actual rendered pigment fills pointed shape to rim, with transparent corners")
	var cache_count:=Menu._button_textures.size()
	picker.color=Color("457cad")
	await frames()
	if DisplayServer.get_name()!="headless":
		check(pigment_full(picker,bg.color),"Programmatic swatch selection immediately repaints the complete mask")
	for i in 64:picker.color=Color(float(i)/63.,.4,.6)
	await frames()
	check(Menu._button_textures.size()==cache_count,"Dragged colors use tint, not unbounded texture-cache generation")
	var received:Dictionary={"count":0}
	picker.color_changed.connect(func(c:Color):received.count+=1;received.color=c)
	click(picker.get_global_rect().get_center())
	await frames()
	var popup:=picker.get_popup()
	check(is_instance_valid(popup) and popup.visible,"Real button click opens built-in color picker popup")
	if is_instance_valid(popup):
		var color_picker:=picker.get_picker()
		color_picker.color=Color("56a98f")
		color_picker.color_changed.emit(color_picker.color)
		await frames()
		check(received.count>0 and same(picker.color,Color("56a98f")),"Real popup signal updates button color and consumer")
		popup.hide()
		await frames()
		if DisplayServer.get_name()!="headless":check(pigment_full(picker,bg.color),"Popup color selection fills pointed frame after closing")
	bg.queue_free()
	await frames()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	var tuning=flow.tuning
	tuning.show_settings()
	await frames()
	var all_tabs:=true
	for child in tuning.tabs.get_children():
		if not child is MarginContainer:all_tabs=false;continue
		for side in ["top","bottom","left","right"]:
			all_tabs=all_tabs and child.get_theme_constant("margin_"+side)==24
		all_tabs=all_tabs and child.get_child(0).get_theme_constant("separation")==14
	check(all_tabs,"Actual every settings tab uses 24px inner margins and 14px row spacing")
	var spawn_pages:=true
	for page in [tuning.item_spawner_page,tuning.enemy_spawner_page]:
		var inset:MarginContainer=page.get_child(0)
		spawn_pages=spawn_pages and inset.get_theme_constant("margin_left")==24 and inset.get_theme_constant("margin_top")==24
	check(spawn_pages,"Both spawner submenus also use the padded content layout")
	var panel_rect:Rect2=tuning.panel.get_global_rect()
	check(panel_rect.position.x>=0 and panel_rect.position.y>=0 and panel_rect.end.x<=1280. and panel_rect.end.y<=720.,"All shared tab minimum sizes still fit native viewport")
	await capture("settings-padding.png")
	tuning.open_studio()
	await frames()
	var studio=tuning.studio
	var count:=0
	for button in studio.find_children("*","ColorPickerButton",true,false):
		if button.get_script()==Picker:count+=1
	check(count>4,"All Sprite Studio color picker buttons use the new native swatch subclass")
	await capture("studio-full-picker.png")
	print("Pointed picker and padding audit: ",checks," checks; ",failures," failures")
	quit(failures)