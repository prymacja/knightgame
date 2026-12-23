extends SceneTree
const Menu=preload("res://menu_theme.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok: failures+=1
func compact_frame(style:StyleBox)->bool:
	var box:=style as StyleBoxTexture
	if box==null:return false
	var img:=box.texture.get_image()
	if img.get_size()!=Vector2i(32,26): return false
	var fill:=img.get_pixel(16,12)
	for y in range(13):
		for x in range(16):
			var p:=Vector2i(x,y)
			var c:=img.get_pixelv(p*2)
			var inset:=maxi(0,Menu.TAPER_NATIVE-mini(y,12-y))
			var inside:=x>=inset and x<16-inset
			var interior:=inside and y>0 and y<12
			for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var q:Vector2i=p+d
				var next_inset:=maxi(0,Menu.TAPER_NATIVE-mini(q.y,12-q.y))
				interior=interior and q.y>=0 and q.y<13 and q.x>=next_inset and q.x<16-next_inset
			if not inside and c.a!=0.: return false
			if interior and c!=fill:return false
			if inside and not interior and c.a!=1.:return false
			for offset in [Vector2i(1,0),Vector2i(0,1),Vector2i.ONE]:
				if c!=img.get_pixelv(p*2+offset):return false
	return true

func frames()->void:
	await process_frame
	await process_frame
func point(at:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	root.push_input(e,true)
func mouse_click(viewport:Viewport,at:Vector2)->void:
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

func native_texels(img:Image)->bool:
	for y in range(0,img.get_height(),2):
		for x in range(0,img.get_width(),2):
			var c:=img.get_pixel(x,y)
			for offset in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.ONE]:
				if c!=img.get_pixelv(Vector2i(x,y)+offset):return false
	return true

func dropdown_layout(option:OptionButton)->bool:
	if not option.has_meta("native_dropdown_close"):return false
	var popup:=option.get_popup()
	var close:Button=option.get_meta("native_dropdown_close")
	for state in ["normal","hover","pressed","disabled","focus"]:
		var frame:=option.get_theme_stylebox(state)
		if frame.content_margin_left<Menu.DROPDOWN_PAD or frame.content_margin_right<Menu.DROPDOWN_PAD:return false
	return option.get_theme_constant("arrow_margin")>=Menu.DROPDOWN_ARROW_MARGIN and popup.get_theme_stylebox("panel").content_margin_right>=Menu.CLOSE_GUTTER and close.text=="X" and close.get_theme_stylebox("normal") is StyleBoxEmpty

func _initialize()->void:
	run.call_deferred()
func run()->void:
	var theme:=Menu.make(18)
	check(theme.default_font==Menu.FONT,"Shared menu font active")
	check(Menu.FONT.has_char(0x0142) and Menu.FONT.has_char(0xe9),"Polish and accented Latin glyphs available")
	for asset in [Menu.FRAME,preload("res://art/menu_ui/menu_gauntlet.png")]:
		var img:Image=asset.get_image()
		var native_grid:=true
		for y in range(0,img.get_height(),2):
			for x in range(0,img.get_width(),2):
				var c:=img.get_pixel(x,y)
				for other in [img.get_pixel(x+1,y),img.get_pixel(x,y+1),img.get_pixel(x+1,y+1)]:
					native_grid=native_grid and (c==other or (c.a==0. and other.a==0.))
		check(native_grid,"Texture uses uniform two-logical-pixel native texels")
	for type in ["Button","OptionButton","CheckButton","CheckBox","ColorPickerButton"]:
		check(theme.get_stylebox("normal",type)!=theme.get_stylebox("hover",type),"Conventional hover highlight: "+type)
		check(theme.get_stylebox("pressed",type)!=theme.get_stylebox("normal",type),"Selected/pressed distinction preserved: "+type)
	# C is a silhouette, not a speckled fill. Test every ordinary button type
	# and state, including transparent keyboard focus, against the native mask.
	var states:Dictionary={"normal":Menu.BUTTON,"hover":Menu.HOVER,"pressed":Menu.SELECTED,"hover_pressed":Color("51442e"),"disabled":Color("222322"),"focus":Color.TRANSPARENT}
	for control_type in ["Button","OptionButton","CheckButton","CheckBox","ColorPickerButton"]:
		var all_valid:=true
		for state in states:
			var box:=theme.get_stylebox(state,control_type) as StyleBoxTexture
			if box==null:all_valid=false;continue
			var img:=box.texture.get_image()
			all_valid=all_valid and img.get_size()==Vector2i(32,34)
			for y in 17:
				for x in 16:
					var p:=Vector2i(x,y)
					var dim:=img.get_pixelv(p*2)
					var inset:=maxi(0,Menu.TAPER_NATIVE-mini(y,16-y))
					var inside:=x>=inset and x<16-inset
					var interior:=inside and y>0 and y<16
					for d in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
						var q:Vector2i=p+d
						var next_inset:=maxi(0,Menu.TAPER_NATIVE-mini(q.y,16-q.y))
						interior=interior and q.y>=0 and q.y<17 and q.x>=next_inset and q.x<16-next_inset
					if not inside:all_valid=all_valid and dim.a==0.
					elif interior:all_valid=all_valid and dim.to_rgba32()==states[state].to_rgba32()
					else:all_valid=all_valid and dim.a==1.
					for q in [Vector2i(1,0),Vector2i(0,1),Vector2i.ONE]:all_valid=all_valid and dim==img.get_pixelv(p*2+q)
		check(all_valid,"Pointed native rim with flat undecorated interior in all states: "+control_type)
	var same_taper:=true
	for style:StyleBoxTexture in [Menu.pointed_button(),Menu.pointed_compact()]:
		for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:same_taper=same_taper and is_equal_approx(style.get_texture_margin(side),Menu.TAPER_SLICE)
		var image:Image=style.texture.get_image()
		for y in Menu.TAPER_NATIVE:
			for x in image.get_width()/2:
				var inside:bool=x>=Menu.TAPER_NATIVE-y and x<image.get_width()/2-(Menu.TAPER_NATIVE-y)
				same_taper=same_taper and (image.get_pixel(x*2,y*2).a>0.)==inside
	check(same_taper,"Regular and compact frames have identical four-native-step taper and fixed 10px nine-slice geometry")
	var arrow:=theme.get_icon("arrow","OptionButton").get_image()
	check(arrow.get_size()==Vector2i(14,10) and native_texels(arrow) and theme.get_constant("arrow_margin","OptionButton")==Menu.DROPDOWN_ARROW_MARGIN,"Dropdown arrow is native 2px gold art with a safe side gutter")
	var tick:=theme.get_icon("checked","CheckBox").get_image()
	var empty:=theme.get_icon("unchecked","CheckBox").get_image()
	check(tick.get_size()==Vector2i(20,20) and native_texels(tick) and native_texels(empty) and tick.get_data()!=empty.get_data() and empty.get_pixel(2,2).is_equal_approx(Menu.GOLD),"Checked and unchecked CheckBox states use readable native gold outlined squares")
	check(theme.get_stylebox("normal","LineEdit") is StyleBoxTexture and theme.get_stylebox("tab_selected","TabContainer") is StyleBoxTexture and theme.get_stylebox("slider","HSlider") is StyleBoxFlat,"Fields and tabs use pointed frames; functional slider geometry retained")
	for type in ["LineEdit","TextEdit"]:
		var ok:=true
		for state in ["normal","read_only","focus"]:ok=ok and compact_frame(theme.get_stylebox(state,type))
		check(ok,"All editable/read-only/focus compact frames: "+type)
	for type in ["TabBar","TabContainer"]:
		var ok:=true
		for state in ["tab_unselected","tab_disabled","tab_hovered","tab_selected","tab_focus"]:ok=ok and compact_frame(theme.get_stylebox(state,type))
		check(ok,"All compact tab states: "+type)
	var list_ok:=true
	for state in ["selected","selected_focus","hovered","hovered_selected"]:list_ok=list_ok and compact_frame(theme.get_stylebox(state,"ItemList"))
	check(list_ok and compact_frame(theme.get_stylebox("hover","PopupMenu")),"Pointed selector rows, no dots and exact compact pixel grid")
	var window:=PanelContainer.new()
	window.position=Vector2(220,180)
	window.size=Vector2(340,210)
	window.theme=theme
	root.add_child(window)
	var content:=VBoxContainer.new()
	window.add_child(content)
	var item:=Button.new()
	item.text="Rest until sunrise"
	content.add_child(item)
	var disabled:=Button.new()
	disabled.text="Unavailable"
	disabled.disabled=true
	content.add_child(disabled)
	var options:=OptionButton.new()
	options.add_item("Crimson")
	options.add_item("Gules")
	options.select(1)
	content.add_child(options)
	Menu.attach(window)
	await frames()
	point(item.get_global_rect().get_center())
	await frames()
	check(item.is_hovered() and item.get_draw_mode()==BaseButton.DRAW_HOVER,"Actual GUI hover activates gold highlight")
	check(not window.has_meta("menu_hover_marker"),"Archived gauntlet is not wired to menus")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("menu-hover-audit.png"))
	await create_timer(.4).timeout
	var popup:PopupMenu=options.get_popup()
	check(dropdown_layout(options),"Actual OptionButton has padded text/arrows and plain independent X gutter")
	mouse_click(root,options.get_global_rect().get_center())
	await frames()
	var popup_event:=InputEventMouseMotion.new()
	popup_event.position=Vector2(55,20)
	popup_event.global_position=popup_event.position
	popup.push_input(popup_event,true)
	popup.set_focused_item(0)
	await frames()
	check(theme.get_stylebox("hover","PopupMenu") is StyleBoxTexture,"Dropdown uses pointed hover highlight")
	check(popup.get_focused_item()==0,"Dropdown focused row retains visible selection")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("menu-popup-audit.png"))
	var close:Button=options.get_meta("native_dropdown_close")
	check(close.position.y>=Menu.CLOSE_INSET and close.get_global_rect().end.x<=popup.size.x-Menu.CLOSE_INSET and close.position.x>=popup.size.x-popup.get_theme_stylebox("panel").content_margin_right and close.get_theme_stylebox("hover") is StyleBoxEmpty,"Popup X is plain and entirely within right-hand gutter, clear of gilded frame and item text")
	var original_index:=options.selected
	var original_count:=options.item_count
	mouse_click(root,Vector2(popup.position)+close.get_global_rect().get_center())
	await frames()
	check(not popup.visible and options.selected==original_index and options.item_count==original_count,"Actual popup X click closes without changing option indices or selection")
	mouse_click(root,options.get_global_rect().get_center())
	await frames()
	check(popup.visible,"The same actual OptionButton reopens normally after X")
	await create_timer(.30).timeout
	var first_row:=Vector2(float(popup.size.x)*.5,popup.get_theme_stylebox("panel").content_margin_top+10.)
	mouse_click(root,Vector2(popup.position)+first_row)
	await frames()
	check(not popup.visible and options.selected==0 and options.item_count==original_count,"Actual native first-row click still selects original logical item after adding X")
	point(disabled.get_global_rect().get_center())
	await frames()
	check(disabled.get_draw_mode()==BaseButton.DRAW_DISABLED,"Disabled item retains disabled style")
	point(Vector2(30,30))
	await frames()
	check(not item.is_hovered(),"Hover highlight clears outside actionable menu")
	point(item.get_global_rect().get_center())
	await frames()
	window.hide()
	await frames()
	check(not window.is_visible_in_tree() and not window.has_meta("menu_hover_marker"),"Hidden menu has no pointer overlay")
	window.queue_free()
	await frames()
	await actual_menus()
	print("Menu theme audit: ",checks," checks; ",failures," failures")
	quit(failures)
func capture(name:String)->void:
	await frames()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name+".png"))
func actual_menus()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	var tuning=flow.tuning
	tuning.show_settings()
	await frames()
	var actual_tabs:=true
	for state in ["tab_selected","tab_unselected","tab_hovered"]:
		actual_tabs=actual_tabs and compact_frame(tuning.tabs.get_theme_stylebox(state))
	check(actual_tabs,"Actual settings Visuals/Mechanics/Controls tab overrides all pointed")
	await capture("menu-pointed-settings")
	tuning.close_settings()
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://menu-theme-audit"
	demo._show_slots()
	await capture("menu-save-slots")
	check(demo.face==Menu.FONT,"Expedition HUD uses the native small-text menu font")
	demo._choose_knight(1)
	await frames()
	var creator=demo.stage
	var fields:=true
	for field in [creator._name_edit,creator._cognomen,creator._patron_search]:
		for state in ["normal","read_only","focus"]:fields=fields and compact_frame(field.get_theme_stylebox(state))
	check(fields,"Actual Name, Cognomen and Patron search normal/read-only/focus frames are pointed")
	creator._name_edit.grab_focus()
	await capture("menu-pointed-creator")
	creator._open_patron_selector()
	await frames()
	check(compact_frame(creator._patron_list.get_theme_stylebox("selected")) and compact_frame(creator._patron_list.get_theme_stylebox("selected_focus")),"Actual patron selector rows use pointed highlight")
	creator._patron_popup.hide()
	creator._open_studio(false)
	await frames()
	var heraldry=creator.studio
	check(compact_frame(heraldry.tabs.get_theme_stylebox("tab_selected")) and compact_frame(heraldry.tabs.get_theme_stylebox("tab_unselected")),"Actual Heraldry tabs use pointed frames")
	heraldry.tabs.current_tab=2
	await capture("menu-pointed-heraldry")
	demo._show_slots()
	await frames()
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo._show_pause()
	await capture("menu-expedition-pause")
	demo._show_supplies()
	await capture("menu-provisioner")
	demo._show_tavern()
	await capture("menu-tavern")
	demo.resume_stage()
	demo.teleport("shop")
	await capture("menu-armorer")
	demo._open_settings(true)
	await frames()
	flow.tuning.open_studio()
	await frames()
	check(is_instance_valid(flow.tuning.studio) and flow.tuning.studio.is_visible_in_tree(),"Real Sprite Studio is visible")
	await capture("menu-sprite-studio")