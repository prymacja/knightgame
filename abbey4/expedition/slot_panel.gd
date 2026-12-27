extends RefCounted
## The slot shell and the live expedition use the exact same native menu
## construction and summary rows. No character or world dependency here.
const MenuTheme=preload("res://menu_theme.gd")
const PARCHMENT:=Color("ded3bb")

static func make(parent:CanvasLayer,title:String)->Dictionary:
	var dialog:=CenterContainer.new()
	parent.add_child(dialog)
	dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=PanelContainer.new()
	var background:=MenuTheme.window()
	background.content_margin_left=22
	background.content_margin_right=22
	background.content_margin_top=18
	background.content_margin_bottom=18
	panel.add_theme_stylebox_override("panel",background)
	panel.custom_minimum_size.x=620
	panel.theme=MenuTheme.make(18)
	dialog.add_child(panel)
	MenuTheme.attach(panel)
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",9)
	panel.add_child(content)
	MenuTheme.heading(label(content,title),30)
	var error:=label(content,"")
	error.modulate=Color("dfaa76")
	error.hide()
	return {"dialog":dialog,"content":content,"error_label":error}

static func label(content:VBoxContainer,words:String)->Label:
	var result:=Label.new()
	result.add_theme_font_override("font",MenuTheme.FONT)
	result.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	result.add_theme_font_size_override("font_size",18)
	result.add_theme_color_override("font_color",PARCHMENT)
	result.text=words
	content.add_child(result)
	return result

static func button(content:VBoxContainer,words:String,action:Callable)->Button:
	var result:=Button.new()
	result.text=words
	result.add_theme_font_override("font",MenuTheme.FONT)
	result.custom_minimum_size.y=38
	result.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	result.pressed.connect(action)
	content.add_child(result)
	if not is_instance_valid(content.get_viewport().gui_get_focus_owner()):result.grab_focus()
	return result

static func rows(content:VBoxContainer,store,on_new:Callable,on_resume:Callable,on_menu:Callable,summaries:Array[Dictionary]=[])->Array[Button]:
	var choices:Array[Button]=[]
	if summaries.is_empty():summaries=store.slot_summaries()
	for index in summaries.size():
		var saved:Dictionary=summaries[index]
		if saved.is_empty():choices.append(button(content,"New expedition",on_new.bind(index+1)))
		elif store.supported(saved):
			var identity:=("%s %s"%[saved.profile.get("name",""),saved.profile.get("cognomen","")]).strip_edges()
			choices.append(button(content,"Resume %s   |   Seed %s"%[identity,saved.seed],on_resume.bind(index+1)))
		else:label(content,"Requires its original generation version")
	button(content,"Main Menu",on_menu)
	return choices
