extends SceneTree
const Menu=preload("res://menu_theme.gd")
var failures:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func _initialize()->void:
	run.call_deferred()
func frame()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
func inspect(name:String,lab:Control)->int:
	await create_timer(.14).timeout
	await frame()
	var f=lab.get_theme_font("font")
	var rect=lab.get_global_rect().grow(-4. if lab is Button else 0.)
	if DisplayServer.get_name()=="headless": return 0
	var im:=root.get_texture().get_image()
	var logical:=Vector2(root.get_visible_rect().size)
	var scale:=minf(float(im.get_width())/logical.x,float(im.get_height())/logical.y)
	var offset:=(Vector2(im.get_size())-logical*scale)*.5
	var area:=Rect2i(Vector2i(rect.position*scale+offset),Vector2i(rect.size*scale)).intersection(Rect2i(Vector2i.ZERO,im.get_size()))
	var count:=0
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var c:=im.get_pixel(x,y)
			if c.r>.65 and c.g>.4 and c.b>.14: count+=1
	print(name," window=",root.size," oversampling=",root.get_oversampling()," font=",f.get_oversampling()," glyph pixels=",count)
	im.save_png(OS.get_temp_dir().path_join("menu-resize-"+name+".png"))
	return count
func view(name:String,lab:Control)->void:
	var expected:Font=Menu.FONT if name in ["heraldry","equipment"] else Menu.HEADER
	check(lab.is_visible_in_tree() and lab.get_theme_font("font")==expected and expected.get_oversampling()==1.,"Actual "+name+" uses correct authored font role at fixed oversampling")
	if DisplayServer.get_name()=="headless": return
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720)
	var native:=await inspect(name+"-native",lab)
	check(native>30,"Actual "+name+" baseline visible")
	for size in [Vector2i(1600,900),Vector2i(1024,576),Vector2i(1366,768)]:
		root.size=size
		var count:=await inspect(name+"-"+str(size.x),lab)
		check(count>maxi(20,native/4),"Actual "+name+" glyphs survive "+str(size.x))
	root.size=Vector2i(1280,720)
	var restored:=await inspect(name+"-restored",lab)
	check(restored>maxi(20,native/4),"Actual "+name+" glyphs return at native resolution")
func click_view(viewport:Viewport,at:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=at
	move.global_position=at
	viewport.push_input(move,true)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=at
		event.global_position=at
		viewport.push_input(event,true)

func inspect_dropdown(option:OptionButton,label:String)->void:
	await frame()
	click_view(root,option.get_global_rect().get_center())
	await frame()
	var popup:=option.get_popup()
	var close:Button=option.get_meta("native_dropdown_close",null)
	var fits:bool=popup.visible and is_instance_valid(close) and Rect2(Vector2.ZERO,Vector2(popup.size)).encloses(close.get_global_rect()) and close.position.y>=Menu.CLOSE_INSET and close.get_global_rect().end.x<=popup.size.x-Menu.CLOSE_INSET and close.position.x>=popup.size.x-popup.get_theme_stylebox("panel").content_margin_right and close.get_theme_stylebox("normal") is StyleBoxEmpty
	check(fits,"Actual settings dropdown plain X remains in side gutter at "+label)
	if not fits:
		popup.hide()
		return
	var before:=option.selected
	var count:=option.item_count
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("menu-resize-dropdown-"+label+".png"))
	click_view(root,Vector2(popup.position)+close.get_global_rect().get_center())
	await frame()
	check(not popup.visible and option.selected==before and option.item_count==count,"Actual X closes settings dropdown with exact selection at "+label)

func dropdown_modes(tuning)->void:
	for index in tuning.tabs.get_tab_count():
		if tuning.tabs.get_tab_title(index)=="Admin Commands":tuning.tabs.current_tab=index
	await frame()
	var picker:OptionButton=tuning.cycle_picker
	await inspect_dropdown(picker,"native")
	if DisplayServer.get_name()!="headless":
		for extent in [Vector2i(1024,576),Vector2i(1600,900)]:
			root.size=extent
			await create_timer(.14).timeout
			await inspect_dropdown(picker,str(extent.x))
		root.mode=Window.MODE_FULLSCREEN
		await create_timer(.14).timeout
		await inspect_dropdown(picker,"fullscreen")
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
		await frame()
		await inspect_dropdown(picker,"restored")
	tuning.tabs.current_tab=0

func find_label(node:Node,starts:String)->Control:
	for candidate in node.find_children("*","Label",true,false):
		if candidate.is_visible_in_tree() and candidate.text.begins_with(starts): return candidate
	for candidate in node.find_children("*","Button",true,false):
		if candidate.is_visible_in_tree() and candidate.text.begins_with(starts): return candidate
	return null
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frame()
	var flow=current_scene
	var tuning=flow.tuning
	await view("launcher",tuning.title)
	# Window modes affect only this disposable test process; no resolution or
	# display settings are changed and the modes are restored immediately.
	if DisplayServer.get_name()!="headless":
		for mode in [Window.MODE_MAXIMIZED,Window.MODE_FULLSCREEN]:
			root.mode=mode
			var count:=await inspect("launcher-mode-"+str(mode),tuning.title)
			check(count>100,"Launcher survives actual window mode "+str(mode))
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
	tuning.show_settings()
	await frame()
	await view("settings",tuning.title)
	tuning.close_settings()
	flow.open_destination("expedition")
	await frame()
	var demo=flow.active
	demo.store.directory="user://menu-resize-audit"
	demo._show_slots()
	await frame()
	await view("save-slots",demo.content.get_child(0))
	demo._choose_knight(1)
	await frame()
	var creator=demo.stage
	await view("creator",creator._identity_title)
	creator._open_studio(false)
	await frame()
	var arms=creator.studio
	var arms_label:=find_label(arms,"Use these arms")
	check(is_instance_valid(arms_label),"Heraldry Studio menu available")
	if is_instance_valid(arms_label): await view("heraldry",arms_label)
	demo._show_slots()
	demo.seed_text="42"
	demo._start_run()
	await frame()
	demo.pause_stage()
	flow.equipment.open(demo.inventory)
	await frame()
	await view("equipment",flow.equipment.gold_label)
	flow.equipment.close()
	demo._show_pause()
	await frame()
	await view("expedition-pause",demo.content.get_child(0))
	demo._show_supplies()
	await frame()
	await view("provisioner",demo.content.get_child(0))
	demo._open_settings(true)
	await frame()
	await dropdown_modes(tuning)
	tuning.open_studio()
	await frame()
	var studio=tuning.studio
	var studio_label:=find_label(studio,"Sprite Studio")
	check(is_instance_valid(studio_label),"Sprite Studio menu available")
	if is_instance_valid(studio_label): await view("sprite-studio",studio_label)
	print("Menu resize audit: ",checks," checks; ",failures," failures")
	quit(failures)
