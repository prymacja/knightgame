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
	var local_title_ok:=true
	if name=="launcher" and FileAccess.file_exists("res://../asset_sources/fonts/specimen_study/CairnSpecimenStudy.ttf"):
		expected=current_scene.tuning._title_study_font
		local_title_ok=expected!=null and expected.get_font_name().contains("Cairn") and lab.get_theme_font_size("font_size")==40
	check(local_title_ok and expected!=null and lab.is_visible_in_tree() and lab.get_theme_font("font")==expected and expected.get_oversampling()==1.,"Actual "+name+" uses correct authored font role at fixed oversampling")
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
	tuning.open_studio()
	await frame()
	var studio=tuning.studio
	var studio_label:=find_label(studio,"Sprite Studio")
	check(is_instance_valid(studio_label),"Sprite Studio menu available")
	if is_instance_valid(studio_label): await view("sprite-studio",studio_label)
	print("Menu resize audit: ",checks," checks; ",failures," failures")
	quit(failures)
