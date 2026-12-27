extends SceneTree
const Menu=preload("res://menu_theme.gd")
const Store=preload("res://expedition/run_store.gd")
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
		var path:=OS.get_temp_dir().path_join("ui-polish-"+name+".png")
		root.get_texture().get_image().save_png(path)
		print("Actual rendered screenshot: ",path)
func find_button(node:Node,caption:String)->Button:
	if node is Button and node.text==caption:return node
	for child in node.get_children():
		var found:=find_button(child,caption)
		if found!=null:return found
	return null
func find_label(node:Node,caption:String)->Label:
	if node is Label and node.text==caption:return node
	for child in node.get_children():
		var found:=find_label(child,caption)
		if found!=null:return found
	return null
func click(control:Control)->void:
	click_at(control.get_global_rect().get_center())
func click_at(at:Vector2)->void:
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=at
		event.global_position=at
		root.push_input(event,true)
func press_escape()->void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_ESCAPE
	event.pressed=true
	root.push_input(event,true)

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frame()
	var flow=current_scene
	var tuning=flow.tuning
	# Each execution owns its fixture; random run IDs make a reused Codex accumulate deaths.
	var fixture_directory:="user://codex-main-audit-"+Crypto.new().generate_random_bytes(16).hex_encode()
	tuning.codex_store.directory=fixture_directory
	var store= tuning.codex_store
	var saved:Dictionary=store.new_run(1,827,{"name":"Test","cognomen":"Knight"})
	check(store.save_run(saved)==OK,"Disposable Codex fixture can save a run")
	var dead:Dictionary=store.new_run(2,828,{"name":"Recorded","cognomen":"Knight"})
	check(store.record_death(dead)==OK,"Disposable Codex fixture records outcome")
	var before:Dictionary=store.load_slot(1)
	var outcomes_before:Array=store.codex().duplicate(true)
	var save_bytes:=FileAccess.get_file_as_bytes(fixture_directory.path_join("run_1.cfg"))
	var codex_bytes:=FileAccess.get_file_as_bytes(fixture_directory.path_join("codex.cfg"))
	var codex:=find_button(tuning.main_page,"Codex")
	check(codex!=null and codex.visible and flow.destination=="","Main Menu exposes Codex directly")
	await capture("launcher")
	click(codex)
	await frame()
	check(tuning.codex_page.visible and not tuning.main_page.visible and tuning.title.text=="Codex" and flow.active==null,"Actual launcher click opens Codex without starting Game Demo")
	check(tuning.codex_rows.get_child_count()==1 and tuning.codex_rows.get_child(0).text.contains("Recorded Knight") and tuning.codex_rows.get_child(0).text.contains("Seed 828"),"Codex reads real recorded outcome")
	await capture("codex")
	click(find_button(tuning.codex_page,"Back"))
	await frame()
	check(tuning.main_page.visible and not tuning.codex_page.visible,"Actual Codex Back directly returns to main")
	click(codex)
	await frame()
	press_escape()
	await frame()
	check(tuning.main_page.visible and store.load_slot(1)==before and store.codex()==outcomes_before and FileAccess.get_file_as_bytes(fixture_directory.path_join("run_1.cfg"))==save_bytes and FileAccess.get_file_as_bytes(fixture_directory.path_join("codex.cfg"))==codex_bytes,"Escape returns directly and Codex never mutates active save/outcomes")
	click(find_button(tuning.main_page,"Play"))
	await frame();await frame()
	var shell=flow.play_slots
	check(is_instance_valid(shell) and flow.active==null and find_button(shell.content,"Codex")==null and find_button(shell.content,"Main Menu")!=null,"Game Demo slots preserve Main Menu but contain no Codex")
	await capture("slots")
	# The fixture's first slot is occupied. Select the second (new) slot
	# through the real shell rather than replacing an unrelated save.
	click(shell.choices[1])
	var deadline:=Time.get_ticks_msec()+60000
	while not is_instance_valid(flow.active) and Time.get_ticks_msec()<deadline:await frame()
	await frame()
	var demo=flow.active
	if not is_instance_valid(demo):quit(failures+1);return
	var creator=demo.stage
	var hair:=find_label(creator,"Hair color")
	var skin:=find_label(creator,"Skin tone")
	check(hair!=null and skin!=null and hair.get_theme_font("font")==Menu.FONT and hair.get_theme_font_size("font_size")==skin.get_theme_font_size("font_size"),"Creator Hair color matches neighbouring label font")
	await capture("creator")
	demo._show_slots()
	demo.seed_text="42"
	demo._start_run()
	await frame()
	check(demo.face==Menu.FONT and demo.date_hud.get_theme_font("font")==Menu.FONT and demo.stage.font==Menu.FONT,"Town location text and calendar HUD use shared native small-text font")
	await capture("town-hud")
	demo._travel("world")
	await frame()
	check(demo.stage.font==Menu.FONT and demo.date_hud.get_theme_font("font")==Menu.FONT,"World map marker text, prompts and date use same native menu font")
	await capture("world-hud")
	demo._open_settings(true)
	await frame()
	tuning.open_studio()
	await frame()
	var studio=tuning.studio
	var all_labels:=true
	var fits:=true
	for body in ["male","female","elderly"]:
		studio._set_body_type(body)
		await frame()
		var panel:Control=studio.male_figure if body=="male" else studio.female_figure if body=="female" else studio.elderly_figure
		var hair_label:=find_label(panel,"Hair color")
		var skin_label:=find_label(panel,"Skin")
		all_labels=all_labels and hair_label!=null and skin_label!=null and hair_label.get_theme_font("font")==Menu.FONT and hair_label.get_theme_font_size("font_size")==skin_label.get_theme_font_size("font_size")
		fits=fits and root.get_visible_rect().encloses(studio.get_global_rect()) and panel.get_global_rect().encloses(hair_label.get_parent().get_global_rect())
		await capture("studio-"+body)
	check(all_labels,"Studio Hair color uses identical small-text face and size across all body types")
	check(fits,"Studio palette rows and entire panel fit real native viewport across body types")
	# A long roster entry must expand only the popup, not the Studio panel.
	var long_entry:int=studio.body_picker.item_count
	studio.body_picker.add_item("A very long future creature name with a distinct coat and variant")
	studio.body_picker.select(long_entry)
	await frame()
	check(root.get_visible_rect().encloses(studio.get_global_rect()),"Long roster labels cannot grow the fixed Studio panel")
	studio.body_picker.remove_item(long_entry)
	# The custom multiselect uses the same plain X style as native dropdowns.
	studio._set_body_type("male")
	await frame()
	var selector=studio.layer_selectors.values().filter(func(node):return node.is_visible_in_tree())[0]
	click(selector.trigger)
	await frame()
	check(selector.close_button.get_theme_stylebox("normal") is StyleBoxEmpty and selector.close_button.get_theme_stylebox("hover") is StyleBoxEmpty,"Custom Studio dropdown X is plain")
	await capture("studio-dropdown")
	click_at(Vector2(selector.popup.position)+selector.close_button.get_global_rect().get_center())
	await frame()
	check(not selector.popup.visible,"Custom dropdown X closes independently")
	tuning.close_studio()
	flow.open_destination("dungeon")
	await frame()
	var dungeon=flow.active
	check(dungeon.hud.face==Menu.FONT,"Actual dungeon HUD uses the same native small-text font")
	await capture("dungeon-hud")
	dungeon.settings["style"]="Cyclopean: The Great Abyss"
	dungeon._sync_style()
	await frame()
	check(dungeon.hud.style_hud.font==Menu.FONT,"Alternate HUD design uses matching native font without replacing HUD artwork")
	await capture("alternate-hud")
	print("UI polish audit: ",checks," checks; ",failures," failures")
	quit(failures)
