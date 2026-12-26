extends Control
## The editor is a local, paused-workspace Control. It never writes into the
## campaign or uses the play camera; only the model publishes a saved edition.
const Style=preload("res://menu_theme.gd")
const BG:=Color("161817")
const PANEL:=Color("252626")
const GOLD:=Color("c0a472")
const MUTED:=Color("99917e")
const INK:=Color("e1d8bf")
const RED:=Color("ce8b6c")
const FIELD:=Color("101311")
const ZOOM_STEPS:Array[float]=[.0625,.125,.25,.5,1.,2.,3.,4.]
const MATERIALS:Array[String]=["dirt","cobbles","setts","grass"]
const MATERIAL_LABELS:Array[String]=["Dirt path","Cobbled road","Stone setts","Grass"]
const MATERIAL_COLORS:Array[Color]=[Color("786950"),Color("65655a"),Color("8c816c"),Color("555b3a")]
const PITCH:=2.
const SNAP:=Vector2(24.,12.)

class MapCanvas extends Control:
	var editor:Control
	func _draw()->void:
		if is_instance_valid(editor):editor._draw_map(self)
	func _gui_input(event:InputEvent)->void:
		if is_instance_valid(editor):editor._map_input(event)
	func _notification(what:int)->void:
		if what==NOTIFICATION_RESIZED and is_instance_valid(editor):
			editor._map_resized()

var kind:="town"
var on_close:Callable
var model:RefCounted
var ground:RefCounted
var saved_changes:=false
var opened:=false
var tool:="select"
var placement_key:=""
var placement_rotation:=0
var brush_material:="dirt"
var brush_width:=96.
var snap:=true
var show_footprints:=false
var zoom:=.25
var camera:=Vector2.ZERO
var map_canvas:MapCanvas
var canvas_frame:Control
var canvas_pointer:=Vector2.INF
var moving_id:=""
var moving_start:=Vector2.ZERO
var moving_pointer_start:=Vector2.ZERO
var moving_grab_offset:=Vector2.ZERO
var moving_at:=Vector2.ZERO
var moving_rotation:=0
var dragging:=false
var panning:=false
var pan_start:=Vector2.ZERO
var pan_camera:=Vector2.ZERO
var stroke_points:Array[Vector2]=[]
var stroke_live:=false
var pending_ground:=false
var refresh_elapsed:=0.
var _setup_done:=false
var _confirmation:Control
var _texture_cache:Dictionary={}
var _image_cache:Dictionary={}
var _ordered:Array=[]
var _native_tiles:Array=[]
var _native_flows:Array=[]
var _flow_time:=0.
var _flow_frame:=0
var _tool_buttons:Dictionary={}
var _material_buttons:Dictionary={}
var _palette_keys:Array[String]=[]
var _category_keys:Array[String]=[]
var _category:OptionButton
var _search:LineEdit
var _palette:ItemList
var _object_panel:VBoxContainer
var _paint_panel:VBoxContainer
var _selection_label:Label
var _rotation_label:Label
var _place_name:Label
var _rotate_left:Button
var _rotate_right:Button
var _duplicate_button:Button
var _delete_button:Button
var _undo_button:Button
var _redo_button:Button
var _save_button:Button
var _status:Label
var _zoom_label:Label
var _dirty_label:Label
var _width_label:Label
var _cursor_note:Label

func setup(settlement_kind:String,close_callback:Callable)->void:
	kind=settlement_kind
	on_close=close_callback

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=Control.MOUSE_FILTER_STOP
	theme=Style.make(16)
	Style.attach(self)
	_build_ui()
	var model_script:Script=load("res://settlement_editor_model.gd")
	if model_script==null:
		_error("Settlement editor data unavailable.")
		return
	model=model_script.new()
	if not model.open(kind) or model.data.is_empty():
		_error(String(model.last_error) if not String(model.last_error).is_empty() else "Could not open this map.")
		return
	opened=true
	var ground_script:Script=load("res://settlement_editor_ground.gd")
	if ground_script!=null:
		var candidate:RefCounted=ground_script.new()
		if candidate.init(kind,model.data,{"assets":model.catalog.values()}):
			ground=candidate
		else:_error("Ground editing resources unavailable.")
	_build_categories()
	_refresh_palette()
	_sync_map(false)
	_setup_done=true
	_fit.call_deferred()
	_update_controls()
	_status_default()
	if ground==null:_error("Ground editing resources unavailable.")

func _build_ui()->void:
	var backdrop:=ColorRect.new()
	backdrop.color=BG
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer:=MarginContainer.new()
	add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","left","bottom","right"]:outer.add_theme_constant_override("margin_"+side,8)
	var root:=VBoxContainer.new()
	root.add_theme_constant_override("separation",6)
	outer.add_child(root)
	var header:=HBoxContainer.new()
	header.add_theme_constant_override("separation",8)
	root.add_child(header)
	var heading:=_label("Town editor" if kind=="town" else "Village editor",28)
	Style.heading(heading,30)
	header.add_child(heading)
	_dirty_label=_label("",16,MUTED)
	_dirty_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(_dirty_label)
	_button(header,"Reset map",_confirm_reset,Vector2(122,34),"Restore the authored map (undoable until saved).")
	_save_button=_button(header,"Save",_save,Vector2(88,34),"Save edits to this installation. Ctrl+S.")
	_button(header,"Return",_return_requested,Vector2(100,34),"Return to the game.")
	var tools:=HBoxContainer.new()
	tools.add_theme_constant_override("separation",6)
	root.add_child(tools)
	for pair in [["select","Select"],["place","Place"],["paint","Paint"],["erase","Erase"]]:
		var name:String=pair[0]
		var button:=_button(tools,pair[1],_set_tool.bind(name),Vector2(84,34))
		button.toggle_mode=true
		_tool_buttons[name]=button
	_spacer(tools,6)
	_undo_button=_button(tools,"Undo",_undo,Vector2(80,34),"Ctrl+Z")
	_redo_button=_button(tools,"Redo",_redo,Vector2(80,34),"Ctrl+Y / Ctrl+Shift+Z")
	_spacer(tools,6)
	var snap_button:=_button(tools,"Snap",func():
		snap=not snap
		_update_controls()
		map_canvas.queue_redraw()
	,Vector2(80,34),"Toggle coarse grid snapping; native pixels are always aligned. Ctrl temporarily reverses.")
	snap_button.toggle_mode=true
	_tool_buttons["snap"]=snap_button
	var footprint_button:=_button(tools,"Footprints",func():
		show_footprints=not show_footprints
		_update_controls()
		map_canvas.queue_redraw()
	,Vector2(116,34),"Show physical blockers.")
	footprint_button.toggle_mode=true
	_tool_buttons["footprints"]=footprint_button
	var flex:=Control.new()
	flex.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tools.add_child(flex)
	_button(tools,"−",_zoom_button.bind(-1),Vector2(34,34),"Zoom out.")
	_zoom_label=_label("25%",16)
	_zoom_label.custom_minimum_size.x=54
	_zoom_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	tools.add_child(_zoom_label)
	_button(tools,"+",_zoom_button.bind(1),Vector2(34,34),"Zoom in.")
	_button(tools,"Fit",_fit,Vector2(64,34),"Show the complete map.")

	var middle:=HBoxContainer.new()
	middle.size_flags_vertical=Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation",8)
	root.add_child(middle)
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",Style.button(FIELD,Style.EDGE))
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	middle.add_child(frame)
	canvas_frame=Control.new()
	canvas_frame.clip_contents=true
	canvas_frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	canvas_frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.add_child(canvas_frame)
	map_canvas=MapCanvas.new()
	map_canvas.editor=self
	map_canvas.mouse_filter=Control.MOUSE_FILTER_STOP
	map_canvas.focus_mode=Control.FOCUS_CLICK
	map_canvas.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	canvas_frame.add_child(map_canvas)
	map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_canvas.mouse_exited.connect(func():
		if not dragging and not panning and not stroke_live:
			canvas_pointer=Vector2.INF
			map_canvas.queue_redraw()
	)

	var aside:=PanelContainer.new()
	aside.custom_minimum_size.x=294
	aside.size_flags_vertical=Control.SIZE_EXPAND_FILL
	aside.add_theme_stylebox_override("panel",Style.window(12))
	middle.add_child(aside)
	var margin:=VBoxContainer.new()
	margin.add_theme_constant_override("separation",8)
	aside.add_child(margin)
	_object_panel=VBoxContainer.new()
	_object_panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_object_panel.add_theme_constant_override("separation",6)
	margin.add_child(_object_panel)
	_object_panel.add_child(_label("Selection",18,GOLD))
	_selection_label=_label("No object selected",16)
	_selection_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_object_panel.add_child(_selection_label)
	var rotations:=HBoxContainer.new()
	rotations.add_theme_constant_override("separation",4)
	_object_panel.add_child(rotations)
	_rotate_left=_button(rotations,"<",_rotate_current.bind(-1),Vector2(38,30),"Rotate left (Left or Down arrow).")
	_rotation_label=_label("",16,MUTED)
	_rotation_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_rotation_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rotations.add_child(_rotation_label)
	_rotate_right=_button(rotations,">",_rotate_current.bind(1),Vector2(38,30),"Rotate right (Right or Up arrow).")
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",4)
	_object_panel.add_child(actions)
	_duplicate_button=_button(actions,"Duplicate",_duplicate,Vector2(120,30),"Ctrl+D")
	_delete_button=_button(actions,"Delete",_delete_selection,Vector2(100,30),"Delete")
	actions.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_duplicate_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_delete_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_object_panel.add_child(HSeparator.new())
	_object_panel.add_child(_label("Object palette",18,GOLD))
	_category=OptionButton.new()
	_category.fit_to_longest_item=false
	_category.focus_mode=Control.FOCUS_NONE
	_category.custom_minimum_size.y=34
	_category.item_selected.connect(func(_index:int):_refresh_palette())
	_object_panel.add_child(_category)
	_search=LineEdit.new()
	_search.placeholder_text="Find an object"
	_search.custom_minimum_size.y=34
	_search.text_changed.connect(func(_text:String):_refresh_palette())
	_object_panel.add_child(_search)
	_palette=ItemList.new()
	_palette.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_palette.fixed_icon_size=Vector2i(44,40)
	_palette.icon_scale=1.
	_palette.max_columns=1
	_palette.same_column_width=true
	_palette.allow_reselect=true
	_palette.custom_minimum_size=Vector2(0,120)
	_palette.add_theme_stylebox_override("panel",Style.button(Style.WELL,Style.EDGE))
	_palette.add_theme_stylebox_override("selected",Style.button(Style.SELECTED,Style.GOLD))
	_palette.add_theme_stylebox_override("selected_focus",Style.button(Style.SELECTED,Style.GOLD))
	_palette.add_theme_color_override("font_color",INK)
	_palette.add_theme_color_override("font_selected_color",GOLD)
	_palette.add_theme_constant_override("v_separation",4)
	_palette.add_theme_constant_override("h_separation",6)
	_palette.focus_mode=Control.FOCUS_NONE
	_palette.item_selected.connect(_palette_selected)
	_object_panel.add_child(_palette)
	_place_name=_label("Pick an object to place",14,MUTED)
	_place_name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_object_panel.add_child(_place_name)

	_paint_panel=VBoxContainer.new()
	_paint_panel.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_paint_panel.add_theme_constant_override("separation",8)
	margin.add_child(_paint_panel)
	_paint_panel.add_child(_label("Terrain brush",18,GOLD))
	for i in MATERIALS.size():
		var mat:String=MATERIALS[i]
		var button:=_button(_paint_panel,MATERIAL_LABELS[i],_choose_material.bind(mat),Vector2(0,36))
		button.icon=_swatch(MATERIAL_COLORS[i])
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode=true
		_material_buttons[mat]=button
	_paint_panel.add_child(HSeparator.new())
	_width_label=_label("",16)
	_paint_panel.add_child(_width_label)
	var slider:=HSlider.new()
	slider.min_value=12
	slider.max_value=384
	slider.step=12
	slider.value=brush_width
	slider.focus_mode=Control.FOCUS_NONE
	slider.custom_minimum_size.y=24
	slider.value_changed.connect(func(v:float):
		brush_width=v
		_update_controls()
		map_canvas.queue_redraw()
	)
	_paint_panel.add_child(slider)
	var width_row:=HBoxContainer.new()
	_paint_panel.add_child(width_row)
	_button(width_row,"Narrow",func():slider.value=36,Vector2(70,30))
	_button(width_row,"Road",func():slider.value=96,Vector2(70,30))
	_button(width_row,"Wide",func():slider.value=192,Vector2(70,30))
	var paint_fill:=Control.new()
	paint_fill.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_paint_panel.add_child(paint_fill)
	_cursor_note=_label("Drag across the map to paint.\nErase restores the original terrain.",14,MUTED)
	_cursor_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_paint_panel.add_child(_cursor_note)

	var footer:=HBoxContainer.new()
	footer.add_theme_constant_override("separation",8)
	root.add_child(footer)
	_status=_label("Loading map…",14,MUTED)
	_status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(_status)
	var shortcuts:=_label("WASD / middle drag: pan  ·  Wheel: zoom  ·  Arrows: rotate",14,MUTED)
	footer.add_child(shortcuts)
	_paint_panel.hide()
	_update_controls()

func _label(words:String,px:int=16,color:=INK)->Label:
	var label:=Label.new()
	label.text=words
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	return label

func _button(container:Control,words:String,action:Callable,min_size:=Vector2(0,32),hint:="")->Button:
	var button:=Button.new()
	button.text=words
	button.custom_minimum_size=min_size
	button.focus_mode=Control.FOCUS_NONE
	button.tooltip_text=hint
	button.pressed.connect(action)
	container.add_child(button)
	return button

func _spacer(container:Control,amount:float)->void:
	var space:=Control.new()
	space.custom_minimum_size.x=amount
	container.add_child(space)

func _swatch(color:Color)->Texture2D:
	var im:=Image.create_empty(14,14,false,Image.FORMAT_RGBA8)
	im.fill(color)
	for y in range(2,12):
		for x in range(2,12):
			if (x+y*5)%7==0:im.set_pixel(x,y,color.lightened(.12))
			elif (x*7+y)%11==0:im.set_pixel(x,y,color.darkened(.13))
	return ImageTexture.create_from_image(im)

func _build_categories()->void:
	_category.clear()
	_category_keys.clear()
	_category_keys.append("All")
	var categories:Dictionary={}
	for asset:Dictionary in model.catalog.values():
		var category:=String(asset.get("category","Other"))
		categories[category]=true
	var names:=categories.keys()
	names.sort()
	for c:Variant in names:
		_category_keys.append(String(c))
	for key:String in _category_keys:
		_category.add_item(key)
	_category.select(0)

func _refresh_palette()->void:
	if not opened:return
	_palette_keys.clear()
	_palette.clear()
	var current:=""
	if _category.selected>=0 and _category.selected<_category_keys.size():current=_category_keys[_category.selected]
	var query:=_search.text.strip_edges().to_lower()
	var assets:Array=model.catalog.values()
	assets.sort_custom(func(a:Dictionary,b:Dictionary):return String(a.get("label",a.get("key",""))).naturalnocasecmp_to(String(b.get("label",b.get("key",""))))<0)
	for asset:Dictionary in assets:
		var key:=String(asset.get("key",""))
		var name:=String(asset.get("label",key))
		if current!="" and current!="All" and asset.get("category","Other")!=current:continue
		if not query.is_empty() and not (query in name.to_lower() or query in key.to_lower()):continue
		var poses:Array=asset.get("poses",[])
		if poses.is_empty():continue
		var pose:Dictionary=poses[0]
		var icon:=_record_texture(pose)
		var index:=_palette.add_item(name,icon)
		_palette.set_item_tooltip(index,name)
		_palette_keys.append(key)
		if key==placement_key:_palette.select(index)

func _palette_selected(index:int)->void:
	if index<0 or index>=_palette_keys.size():return
	placement_key=_palette_keys[index]
	var poses:Array=model.catalog[placement_key].get("poses",[])
	if poses.is_empty():return
	placement_rotation=int(poses[0].get("rotation",0))
	_set_tool("place")

func _choose_material(mat:String)->void:
	brush_material=mat
	_set_tool("paint")

func _set_tool(new_tool:String)->void:
	if stroke_live or dragging:_cancel_interaction()
	if new_tool in ["paint","erase"] and ground==null:
		_error("Terrain editor unavailable.")
		return
	tool=new_tool
	if tool=="place" and placement_key.is_empty() and not _palette_keys.is_empty():
		placement_key=_palette_keys[0]
		var poses:Array=model.catalog[placement_key].get("poses",[])
		placement_rotation=int(poses[0].rotation) if not poses.is_empty() else 0
		_palette.select(0)
	if tool!="select" and opened:model.selected_id=""
	_update_controls()
	_status_default()
	map_canvas.queue_redraw()

func _update_controls()->void:
	if _tool_buttons.is_empty():return
	for key:String in _tool_buttons:
		var button:Button=_tool_buttons[key]
		button.set_pressed_no_signal(snap if key=="snap" else (show_footprints if key=="footprints" else tool==key))
		if key in ["paint","erase"]:button.disabled=not opened or ground==null
		elif key in ["select","place"]:button.disabled=not opened
	_object_panel.visible=tool in ["select","place"]
	_paint_panel.visible=not _object_panel.visible
	for key:String in _material_buttons:_material_buttons[key].set_pressed_no_signal(key==brush_material and tool=="paint")
	_width_label.text="Brush width  %0.1f m"%(brush_width/48.)
	_cursor_note.text="Drag to erase the painted surface.\nThe original terrain is restored." if tool=="erase" else "Drag to paint the selected surface."
	_zoom_label.text="%d%%"%roundi(zoom*100.)
	_undo_button.disabled=not opened or not model.can_undo()
	_redo_button.disabled=not opened or not model.can_redo()
	_save_button.disabled=not opened or not model.dirty
	_dirty_label.text=("• Unsaved changes" if model.dirty else "Saved") if opened else ""
	_dirty_label.add_theme_color_override("font_color",GOLD if opened and model.dirty else MUTED)
	var object:Dictionary=model.record(model.selected_id) if opened and not String(model.selected_id).is_empty() else {}
	var key:String=placement_key if tool=="place" else (model.asset_key(object) if not object.is_empty() else "")
	var pose_count:int=model.catalog.get(key,{}).get("poses",[]).size() if opened else 0
	var asset:Dictionary=model.catalog.get(key,{}) if opened else {}
	var label:=String(asset.get("label",key.replace("_"," ")))
	var protected:bool=not object.is_empty() and model.is_protected(String(object.id))
	_selection_label.text=(label+(" • Service" if protected else "")) if not object.is_empty() else "No object selected"
	_selection_label.tooltip_text=_selection_label.text
	_rotation_label.text="Fixed view" if not key.is_empty() and pose_count<=1 else ("%d°"%(placement_rotation if tool=="place" else (moving_rotation if dragging else model.rotation(object))) if not key.is_empty() else "—")
	_rotate_left.disabled=pose_count<=1
	_rotate_right.disabled=pose_count<=1
	_duplicate_button.disabled=object.is_empty() or tool!="select"
	_delete_button.disabled=object.is_empty() or protected or tool!="select"
	_place_name.text="Placing: "+label if tool=="place" and not key.is_empty() else "Pick an object to place"
	_place_name.tooltip_text=_place_name.text

func _status_default()->void:
	match tool:
		"select":_message("Click or drag an object · Alt-click cycles overlaps.")
		"place":_message("Click to place  ·  Right-click to return to selection.")
		"paint":_message("Click and drag to paint a road or path.")
		"erase":_message("Click and drag to restore the original ground.")

func _message(words:String,color:=MUTED)->void:
	if is_instance_valid(_status):
		_status.text=words
		_status.tooltip_text=words
		_status.add_theme_color_override("font_color",color)

func _error(words:String)->void:
	_message(words,RED)

func _model_error(fallback:String)->void:
	var words:=String(model.last_error)
	_error(fallback if words.is_empty() else words)

func _vec(value:Variant)->Vector2:
	if value is Vector2:return value
	if value is Vector2i:return Vector2(value)
	if value is Array and value.size()>=2:return Vector2(float(value[0]),float(value[1]))
	return Vector2.ZERO

func _rect(value:Variant)->Rect2:
	if value is Rect2:return value
	if value is Rect2i:return Rect2(value)
	if value is Array and value.size()>=4:return Rect2(float(value[0]),float(value[1]),float(value[2]),float(value[3]))
	return Rect2()

func _texture_path(path:String)->String:
	if path.begins_with("res://") or path.begins_with("user://"):return path.simplify_path()
	return ("res://art/settlements/"+kind+"/"+path).simplify_path()

func _load_texture(path:String)->Texture2D:
	if path.is_empty():return null
	path=_texture_path(path)
	if _texture_cache.has(path):return _texture_cache[path]
	var texture:Texture2D
	if path.begins_with("user://"):
		var im:=Image.load_from_file(path)
		if im!=null and not im.is_empty():texture=ImageTexture.create_from_image(im)
	elif ResourceLoader.exists(path):
		texture=load(path)
	_texture_cache[path]=texture
	return texture

func _record_texture(record:Dictionary)->Texture2D:
	var base:=_load_texture(String(record.get("texture",record.get("path",""))))
	if base==null:return null
	var region:=_rect(record.get("texture_region",[]))
	if not region.has_area():return base
	var atlas:=AtlasTexture.new()
	atlas.atlas=base
	atlas.region=region
	atlas.filter_clip=true
	return atlas

func _raw_image(record:Dictionary)->Image:
	var path:=_texture_path(String(record.get("texture",record.get("path",""))))
	if not _image_cache.has(path):
		var texture:=_load_texture(path)
		_image_cache[path]=texture.get_image() if texture!=null else null
	return _image_cache[path]

func _sync_map(update_ground:=true)->void:
	if not opened:return
	_ordered=model.data.get("objects",[]).duplicate()
	_ordered.sort_custom(func(a:Dictionary,b:Dictionary):return float(a.get("sort_y",0.))<float(b.get("sort_y",0.)))
	if ground!=null:
		if update_ground:
			ground.set_objects(model.data.get("objects",[]))
			ground.reset_strokes(model.data.get("terrain_strokes",[]))
			ground.compose_dirty()
		_native_tiles=ground.textures()
		_native_flows=ground.flow_textures()
	else:
		_native_tiles.clear()
		for record:Dictionary in model.data.get("ground_tiles",[]):
			_native_tiles.append({"rect":_rect(record.rect),"texture":_load_texture(String(record.get("file",record.get("path",""))))})
	map_canvas.queue_redraw()

func _sync_objects()->void:
	_ordered=model.data.get("objects",[]).duplicate()
	_ordered.sort_custom(func(a:Dictionary,b:Dictionary):return float(a.get("sort_y",0.))<float(b.get("sort_y",0.)))
	if ground!=null:
		ground.set_objects(model.data.get("objects",[]))
		ground.compose_dirty()
		_native_tiles=ground.textures()
		_native_flows=ground.flow_textures()
	map_canvas.queue_redraw()
	_update_controls()

func _map_resized()->void:
	if _setup_done:_clamp_camera()
	if is_instance_valid(map_canvas):map_canvas.queue_redraw()

func _extent()->Vector2:
	return _vec(model.data.get("extent",[])) if opened else Vector2.ONE

func _map_origin()->Vector2:
	return (-camera*zoom).snapped(Vector2.ONE)

func _screen_to_world(at:Vector2)->Vector2:
	return (at-_map_origin())/zoom

func _world_to_screen(at:Vector2)->Vector2:
	return _map_origin()+at*zoom

func _clamp_camera()->void:
	if not opened or not is_instance_valid(map_canvas) or map_canvas.size.x<1:return
	var visible_size:=map_canvas.size/zoom
	var extent:=_extent()
	for axis in 2:
		if visible_size[axis]>extent[axis]:camera[axis]=(extent[axis]-visible_size[axis])/2.
		else:camera[axis]=clampf(camera[axis],0.,extent[axis]-visible_size[axis])

func _fit()->void:
	if not opened or map_canvas.size.x<1 or map_canvas.size.y<1:return
	var extent:=_extent()
	zoom=maxf(.01,minf(map_canvas.size.x/extent.x,map_canvas.size.y/extent.y))
	camera=(extent-map_canvas.size/zoom)/2.
	_clamp_camera()
	map_canvas.queue_redraw()
	_update_controls()

func _zoom_button(direction:int)->void:
	_zoom_at(map_canvas.size*.5,direction)

func _zoom_at(at:Vector2,direction:int)->void:
	if not opened:return
	var world:=_screen_to_world(at)
	var next:=zoom
	if direction>0:
		for step:float in ZOOM_STEPS:
			if step>zoom+0.001:next=step;break
	else:
		for i in range(ZOOM_STEPS.size()-1,-1,-1):
			if ZOOM_STEPS[i]<zoom-.001:next=ZOOM_STEPS[i];break
	if is_equal_approx(next,zoom):return
	zoom=next
	camera=world-at/zoom
	_clamp_camera()
	map_canvas.queue_redraw()
	_update_controls()

func _snap_position(world:Vector2,reverse_snap:=false)->Vector2:
	return world.snapped(SNAP if snap!=reverse_snap else Vector2.ONE*PITCH)

func _in_extent(at:Vector2)->bool:
	return Rect2(Vector2.ZERO,_extent()).has_point(at)

func _preview_pose(key:String,angle:int,at:Vector2)->Dictionary:
	if key.is_empty() or not opened:return {}
	return model.preview_object(key,angle,at)

func _draw_record(canvas:MapCanvas,record:Dictionary,tint:=Color.WHITE)->void:
	var box:=_rect(record.get("rect",[]))
	var texture:=_load_texture(String(record.get("texture",record.get("path",""))))
	if texture==null or not box.has_area():return
	var region:=_rect(record.get("texture_region",[]))
	if region.has_area():canvas.draw_texture_rect_region(texture,box,region,tint)
	else:canvas.draw_texture_rect(texture,box,false,tint)

func _draw_marker(canvas:MapCanvas,record:Dictionary,color:Color)->void:
	var bounds:=_rect(record.get("bounds",[]))
	var line:=maxf(1.,1./zoom)
	if bounds.has_area():
		canvas.draw_rect(bounds,Color(color,0.12))
		canvas.draw_rect(bounds,color,false,line)
	var origin:=_vec(record.get("at",[]))
	var arm:=6./zoom
	canvas.draw_line(origin-Vector2(arm,0),origin+Vector2(arm,0),color,line)
	canvas.draw_line(origin-Vector2(0,arm),origin+Vector2(0,arm),color,line)
	for footprint:Variant in record.get("collision",[]):
		var box:=_rect(footprint)
		canvas.draw_rect(box,color,false,line)

func _picked(at:Vector2,cycle:=false)->String:
	# Painter order matches the real settlement: only an actual visible alpha
	# pixel wins. Transparent roof margins do not steal an underlying object.
	# Alt-click cycles solid pixels at the same point to reach buried props.
	var first:=""
	var current_seen:=false
	for i in range(_ordered.size()-1,-1,-1):
		var o:Dictionary=_ordered[i]
		var box:=_rect(o.get("rect",[]))
		if not box.has_point(at):continue
		var im:=_raw_image(o)
		if im==null:continue
		var region:=_rect(o.get("texture_region",[]))
		var source:=region if region.has_area() else Rect2(Vector2.ZERO,Vector2(im.get_size()))
		var texel:=Vector2i((source.position+(at-box.position)/box.size*source.size).floor())
		if not Rect2i(Vector2i.ZERO,im.get_size()).has_point(texel) or im.get_pixelv(texel).a<=.1:continue
		var id:=String(o.id)
		if not cycle:return id
		if first.is_empty():first=id
		if current_seen:return id
		if String(model.selected_id)==id:current_seen=true
	return first

func _ghost()->Dictionary:
	if dragging and not moving_id.is_empty():
		var moving:Dictionary=model.record(moving_id)
		var result:=_preview_pose(model.asset_key(moving),moving_rotation,moving_at)
		if not result.is_empty():return result
		var fallback:Dictionary=moving.duplicate(true)
		var delta:=moving_at-_vec(moving.at)
		for field:String in ["rect","bounds"]:
			var box:=_rect(fallback.get(field,[]));box.position+=delta
			fallback[field]=[box.position.x,box.position.y,box.size.x,box.size.y]
		fallback.at=[moving_at.x,moving_at.y]
		return fallback
	if tool=="place" and canvas_pointer.is_finite() and not placement_key.is_empty():
		var world:=_snap_position(_screen_to_world(canvas_pointer),Input.is_physical_key_pressed(KEY_CTRL))
		if _in_extent(world):return _preview_pose(placement_key,placement_rotation,world)
	return {}

func _draw_map(canvas:MapCanvas)->void:
	canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),FIELD)
	if not opened:return
	var view:=Rect2(_screen_to_world(Vector2.ZERO),canvas.size/zoom)
	canvas.draw_set_transform(_map_origin(),0.,Vector2.ONE*zoom)
	for tile:Dictionary in _native_tiles:
		var box:=_rect(tile.get("rect",[]))
		var texture:Texture2D=tile.get("texture")
		if texture!=null and view.intersects(box):canvas.draw_texture_rect(texture,box,false)
	for flow:Dictionary in _native_flows:
		var box:=_rect(flow.rect)
		var texture:Texture2D=flow.get("texture")
		if texture==null or not view.intersects(box):continue
		var frame:=posmod(floori(_flow_time*float(flow.fps)),int(flow.frames))
		var native_size:=box.size/PITCH
		canvas.draw_texture_rect_region(texture,box,Rect2(Vector2(0.,frame*native_size.y),native_size))
	for o:Dictionary in _ordered:
		if dragging and o.id==moving_id:continue
		if view.intersects(_rect(o.get("rect",[]))):
			_draw_record(canvas,o)
	if show_footprints:
		for o:Dictionary in _ordered:
			if dragging and o.id==moving_id:continue
			if not view.intersects(_rect(o.get("bounds",[]))):continue
			for c:Variant in o.get("collision",[]):canvas.draw_rect(_rect(c),Color(.8,.57,.27,.25))
	var selected:Dictionary=model.record(model.selected_id) if not String(model.selected_id).is_empty() else {}
	if not dragging and tool=="select" and not selected.is_empty():
		_draw_marker(canvas,selected,GOLD)
	var ghost:=_ghost()
	if not ghost.is_empty():
		_draw_record(canvas,ghost,Color(1.,1.,1.,.72))
		_draw_marker(canvas,ghost,GOLD if Rect2(Vector2.ZERO,_extent()).encloses(_rect(ghost.bounds)) else RED)
	canvas.draw_set_transform(Vector2.ZERO)
	if canvas_pointer.is_finite() and tool in ["paint","erase"]:
		var radius:=brush_width*.5*zoom
		var center:=_world_to_screen(_screen_to_world(canvas_pointer).snapped(Vector2.ONE*PITCH))
		var points:=PackedVector2Array()
		for i in range(33):points.append(center+Vector2(cos(float(i)*TAU/32.)*radius,sin(float(i)*TAU/32.)*radius*.5))
		canvas.draw_polyline(points,GOLD if tool=="paint" else RED,1.,false)

func _map_input(event:InputEvent)->void:
	if not opened or is_instance_valid(_confirmation):return
	if event is InputEventMouse:
		canvas_pointer=event.position
		map_canvas.queue_redraw()
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			if stroke_live:
				map_canvas.accept_event()
				return
			_zoom_at(event.position,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			if dragging:moving_at=_snap_position(_screen_to_world(event.position)-moving_grab_offset,event.ctrl_pressed)
			map_canvas.accept_event()
			return
		if event.button_index==MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				if dragging or stroke_live:_cancel_interaction()
				panning=true
				pan_start=event.position
				pan_camera=camera
				map_canvas.grab_focus()
			else:panning=false
			map_canvas.accept_event()
			return
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			if dragging or stroke_live:_cancel_interaction()
			else:_set_tool("select")
			map_canvas.accept_event()
			return
		if event.button_index!=MOUSE_BUTTON_LEFT:return
		if event.pressed:
			map_canvas.grab_focus()
			var world:=_screen_to_world(event.position)
			if not _in_extent(world):return
			match tool:
				"select":
					var id:=_picked(world,event.alt_pressed)
					model.selected_id=id
					moving_id=id
					if not id.is_empty():
						var o:Dictionary=model.record(id)
						moving_start=_vec(o.at)
						moving_at=moving_start
						moving_pointer_start=event.position
						moving_grab_offset=world-moving_start
						moving_rotation=model.rotation(o)
						_update_controls()
					else:_update_controls()
				"place":
					if not placement_key.is_empty():
						var id:String=model.place(placement_key,placement_rotation,_snap_position(world,event.ctrl_pressed))
						if id.is_empty():_model_error("Cannot place that object here.")
						else:
							model.selected_id=""
							_sync_objects()
							_message("Object placed.",GOLD)
				"paint","erase":_start_stroke(world)
		else:
			if dragging:
				_finish_drag(event.position)
			moving_id=""
			if stroke_live:_finish_stroke()
			map_canvas.queue_redraw()
		map_canvas.accept_event()
	elif event is InputEventMouseMotion:
		if panning:
			camera=pan_camera-(event.position-pan_start)/zoom
			_clamp_camera()
		elif not moving_id.is_empty():
			if not dragging and event.position.distance_to(moving_pointer_start)>=4.:
				dragging=true
			if dragging:
				var candidate:Vector2=_screen_to_world(event.position)-moving_grab_offset
				moving_at=_snap_position(candidate,event.ctrl_pressed)
		elif stroke_live:
			_add_stroke_point(_screen_to_world(event.position))
		map_canvas.queue_redraw()
		map_canvas.accept_event()

func _finish_drag(local:Vector2)->void:
	if moving_id.is_empty():return
	var id:=moving_id
	dragging=false
	if not Rect2(Vector2.ZERO,map_canvas.size).has_point(local):
		_status_default()
		return
	var before:Dictionary=model.record(id)
	var old_angle:int=model.rotation(before)
	model.begin_transaction()
	model.move(id,moving_at)
	var moved:Dictionary=model.record(id)
	var accepted:bool=_vec(moved.get("at"))==moving_at
	if accepted and moving_rotation!=old_angle:
		var key:String=model.asset_key(before)
		var rotations:=_rotations(key)
		var old_index:=rotations.find(old_angle)
		var next_index:=rotations.find(moving_rotation)
		if old_index>=0 and next_index>=0:
			# One discrete authored rotation step at a time; model handles wrap.
			var steps:=posmod(next_index-old_index,rotations.size())
			for i in steps:model.rotate(id,1)
			accepted=model.rotation(model.record(id))==moving_rotation
	if accepted:
		model.commit_transaction()
		_message("Object moved.",GOLD)
	else:
		var error:=String(model.last_error)
		model.cancel_transaction()
		_error(error if not error.is_empty() else "Cannot move this object here.")
	_sync_objects()

func _start_stroke(world:Vector2)->void:
	if ground==null:return
	stroke_live=true
	stroke_points.clear()
	var point:=world.snapped(Vector2.ONE*PITCH)
	stroke_points.append(point)
	ground.stroke(point,point,"erase" if tool=="erase" else brush_material,brush_width)
	pending_ground=true
	refresh_elapsed=.08

func _add_stroke_point(world:Vector2)->void:
	if ground==null or stroke_points.is_empty():return
	var point:=world.clamp(Vector2.ZERO,_extent()-Vector2.ONE*PITCH).snapped(Vector2.ONE*PITCH)
	var prev:Vector2=stroke_points[-1]
	if point.distance_to(prev)<PITCH:return
	stroke_points.append(point)
	ground.stroke(prev,point,"erase" if tool=="erase" else brush_material,brush_width)
	pending_ground=true

func _finish_stroke()->void:
	if not stroke_live:return
	stroke_live=false
	var points:Array=[]
	for point:Vector2 in stroke_points:points.append([point.x,point.y])
	if not points.is_empty():
		if model.append_terrain_stroke({"material":"erase" if tool=="erase" else brush_material,"width":brush_width,"points":points}):
			ground.accept_strokes(model.data.get("terrain_strokes",[]))
		else:
			ground.reset_strokes(model.data.get("terrain_strokes",[]))
			_error("Cannot record the brush stroke.")
	_stroke_refresh()
	stroke_points.clear()
	_update_controls()
	_message("Terrain changed.",GOLD)

func _stroke_refresh()->void:
	if ground==null:return
	ground.compose_dirty()
	_native_tiles=ground.textures()
	_native_flows=ground.flow_textures()
	pending_ground=false
	refresh_elapsed=0.
	map_canvas.queue_redraw()

func _cancel_interaction()->void:
	moving_id=""
	dragging=false
	panning=false
	if stroke_live:
		stroke_live=false
		stroke_points.clear()
		ground.reset_strokes(model.data.get("terrain_strokes",[]))
		_stroke_refresh()
	map_canvas.queue_redraw()

func _rotations(key:String)->Array[int]:
	var values:Array[int]=[]
	if opened and model.catalog.has(key):
		for pose:Dictionary in model.catalog[key].get("poses",[]):
			values.append(int(pose.get("rotation",0)))
		values.sort()
	return values

func _rotate_current(step:int)->void:
	if not opened:return
	if dragging and not moving_id.is_empty():
		var rotations:=_rotations(model.asset_key(model.record(moving_id)))
		if rotations.size()>1:moving_rotation=rotations[posmod(rotations.find(moving_rotation)+step,rotations.size())]
		_update_controls()
		map_canvas.queue_redraw()
		return
	if tool=="place":
		var rotations:=_rotations(placement_key)
		if rotations.size()>1:placement_rotation=rotations[posmod(rotations.find(placement_rotation)+step,rotations.size())]
		_update_controls()
		map_canvas.queue_redraw()
	elif tool=="select" and not String(model.selected_id).is_empty():
		var id:String=model.selected_id
		var angle:int=model.rotation(model.record(id))
		model.rotate(id,step)
		if model.rotation(model.record(id))!=angle:
			_sync_objects()
			_message("Object rotated.",GOLD)
		else:_model_error("This view cannot be rotated.")

func _duplicate()->void:
	if not opened or tool!="select" or String(model.selected_id).is_empty():return
	var id:String=model.duplicate(model.selected_id)
	if id.is_empty():_model_error("Cannot duplicate this object.")
	else:
		model.selected_id=id
		_sync_objects()
		_message("Object duplicated.",GOLD)

func _delete_selection()->void:
	if not opened or tool!="select" or String(model.selected_id).is_empty():return
	var id:String=model.selected_id
	if model.is_protected(id):
		_error("This service must remain on the map.")
		return
	model.remove(id)
	if model.record(id).is_empty():
		model.selected_id=""
		_sync_objects()
		_message("Object removed.",GOLD)
	else:_model_error("Cannot delete that object.")

func _undo()->void:
	if not opened or not model.can_undo():return
	_cancel_interaction()
	model.undo()
	_sync_map()
	_update_controls()
	_message("Undone.",GOLD)

func _redo()->void:
	if not opened or not model.can_redo():return
	_cancel_interaction()
	model.redo()
	_sync_map()
	_update_controls()
	_message("Redone.",GOLD)

func _save()->bool:
	if not opened:return false
	if stroke_live:_finish_stroke()
	if dragging:_cancel_interaction()
	if not model.dirty:return true
	if not model.save():
		_model_error("Could not save your map.")
		return false
	saved_changes=true
	_update_controls()
	var warning:Variant=model.get("last_warning")
	_message("Map saved." if warning==null or String(warning).is_empty() else "Map saved · "+String(warning),GOLD)
	return true

func _confirm_reset()->void:
	if not opened:return
	_cancel_interaction()
	_confirm("Restore the authored map?",[
		["Restore",func():
			_close_confirmation()
			model.reset_defaults()
			_sync_map()
			_update_controls()
			_message("Authored map restored. Save to apply it.",GOLD)],
		["Cancel",_close_confirmation]])

func _return_requested()->void:
	if not opened or not model.dirty:
		_close_editor()
		return
	_cancel_interaction()
	_confirm("Save changes before leaving?",[
		["Save & return",func():
			_close_confirmation()
			if _save():_close_editor()],
		["Discard",func():_close_confirmation();_close_editor()],
		["Continue",_close_confirmation]])

func _close_editor()->void:
	if on_close.is_valid():on_close.call(saved_changes)
	else:queue_free()

func _confirm(title:String,choices:Array)->void:
	if is_instance_valid(_confirmation):return
	var dim:=ColorRect.new()
	dim.color=Color(0,0,0,.7)
	dim.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirmation=dim
	var center:=CenterContainer.new()
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Style.window(18))
	center.add_child(panel)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",16)
	panel.add_child(column)
	var label:=_label(title,20,GOLD)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	column.add_child(row)
	for choice:Array in choices:
		_button(row,String(choice[0]),choice[1],Vector2(126,38))

func _close_confirmation()->void:
	if is_instance_valid(_confirmation):_confirmation.queue_free()
	_confirmation=null

func escape()->void:
	if is_instance_valid(_confirmation):
		_close_confirmation()
		return
	if not opened:
		_close_editor()
		return
	var focus:=get_viewport().gui_get_focus_owner()
	if focus is LineEdit:
		focus.release_focus()
		map_canvas.grab_focus()
	elif dragging or stroke_live:_cancel_interaction()
	elif tool!="select":_set_tool("select")
	elif not String(model.selected_id).is_empty():
		model.selected_id=""
		_update_controls()
		map_canvas.queue_redraw()
	else:_return_requested()

func _input(event:InputEvent)->void:
	if not is_visible_in_tree() or not opened:return
	if event is InputEventMouseButton and not event.pressed:
		var local:Vector2=map_canvas.get_global_transform_with_canvas().affine_inverse()*event.position
		if not Rect2(Vector2.ZERO,map_canvas.size).has_point(local):
			if event.button_index==MOUSE_BUTTON_LEFT and (dragging or stroke_live or not moving_id.is_empty()):
				if stroke_live:_finish_stroke()
				else:_cancel_interaction()
				get_viewport().set_input_as_handled()
				return
			if event.button_index==MOUSE_BUTTON_MIDDLE and panning:
				panning=false
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and not event.echo:
		if is_instance_valid(_confirmation):
			if event.physical_keycode==KEY_ESCAPE:
				_close_confirmation()
				get_viewport().set_input_as_handled()
			return
		var focus:=get_viewport().gui_get_focus_owner()
		var typing:=focus is LineEdit
		if typing:
			if event.ctrl_pressed and event.physical_keycode==KEY_S:
				_save()
				get_viewport().set_input_as_handled()
				return
			if event.physical_keycode==KEY_ESCAPE:
				focus.release_focus()
				map_canvas.grab_focus()
				get_viewport().set_input_as_handled()
			return
		var handled:=true
		match event.physical_keycode:
			KEY_ESCAPE:escape()
			KEY_LEFT,KEY_DOWN:_rotate_current(-1)
			KEY_RIGHT,KEY_UP:_rotate_current(1)
			KEY_DELETE:_delete_selection()
			KEY_Z:
				if event.ctrl_pressed:
					if event.shift_pressed:_redo()
					else:_undo()
				else:handled=false
			KEY_Y:
				if event.ctrl_pressed:_redo()
				else:handled=false
			KEY_D:
				if event.ctrl_pressed:_duplicate()
				else:handled=false
			KEY_S:
				if event.ctrl_pressed:_save()
				else:handled=false
			KEY_F:
				if event.ctrl_pressed:
					_set_tool("select")
					_search.grab_focus()
					_search.select_all()
				else:_fit()
			_:handled=false
		if handled:get_viewport().set_input_as_handled()

func _process(delta:float)->void:
	if not opened or not _setup_done:return
	if not _native_flows.is_empty():
		_flow_time+=delta
		var frame:=floori(_flow_time*6.)
		if frame!=_flow_frame:
			_flow_frame=frame
			map_canvas.queue_redraw()
	if pending_ground:
		refresh_elapsed+=delta
		if refresh_elapsed>=.065:_stroke_refresh()
	if is_instance_valid(_confirmation) or panning:return
	if dragging or stroke_live:
		# Pan gently when a gesture reaches the viewport edge; the saved
		# world grab offset keeps a dragged object attached to the pointer.
		if Rect2(Vector2.ZERO,map_canvas.size).has_point(canvas_pointer):
			var edge:=40.
			var direction:=Vector2(
				clampf((canvas_pointer.x-map_canvas.size.x+edge)/edge,0.,1.)-clampf((edge-canvas_pointer.x)/edge,0.,1.),
				clampf((canvas_pointer.y-map_canvas.size.y+edge)/edge,0.,1.)-clampf((edge-canvas_pointer.y)/edge,0.,1.))
			if not direction.is_zero_approx():
				var previous:=camera
				camera+=direction*delta*220./zoom
				_clamp_camera()
				if not previous.is_equal_approx(camera):
					var cursor:=_screen_to_world(canvas_pointer)
					if dragging:moving_at=_snap_position(cursor-moving_grab_offset,Input.is_physical_key_pressed(KEY_CTRL))
					elif stroke_live:_add_stroke_point(cursor)
					map_canvas.queue_redraw()
		return
	if get_viewport().gui_get_focus_owner() is LineEdit or Input.is_physical_key_pressed(KEY_CTRL):return
	var direction:=Vector2(
		float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	if direction!=Vector2.ZERO:
		camera+=direction.normalized()*delta*560./zoom
		_clamp_camera()
		map_canvas.queue_redraw()
