extends HBoxContainer
## A wardrobe dropdown is a collection of independent, ordered layer choices.
## Mutually exclusive alternatives share a key, while unrelated keys stack.
const Menu=preload("res://menu_theme.gd")
signal changed
var trigger:Button
var popup:PopupPanel
var content:VBoxContainer
var close_button:Button
var controls:Dictionary={}
var groups:Dictionary={}
var dyers:Dictionary={}
var quick_dyers:Dictionary={}
var aliases:Dictionary={}
var palettes:Dictionary={}
var target:RefCounted
var getter:Callable
var setter:Callable

func setup(words:String,rig:RefCounted,get_value:Callable,set_value:Callable)->void:
	target=rig
	getter=get_value
	setter=set_value
	trigger=Button.new()
	trigger.text=words
	trigger.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	trigger.custom_minimum_size=Vector2(170,38)
	trigger.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var arrow:=Image.create_empty(14,10,false,Image.FORMAT_RGBA8)
	for y in range(4):
		arrow.fill_rect(Rect2i(y*2,y*2,14-y*4 if y<3 else 2,2),Menu.GOLD)
	trigger.icon=ImageTexture.create_from_image(arrow)
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		var fill:=Menu.BUTTON if state=="normal" else Menu.HOVER if state=="hover" else Menu.SELECTED if state in ["pressed","hover_pressed"] else Color.TRANSPARENT if state=="focus" else Color("222322")
		trigger.add_theme_stylebox_override(state,Menu.dropdown_button(fill,Menu.GOLD if state in ["hover","pressed","hover_pressed","focus"] else Menu.EDGE))
	trigger.pressed.connect(open)
	add_child(trigger)
	popup=PopupPanel.new()
	popup.name=words+"LayerChoices"
	popup.theme=Menu.make(17)
	popup.theme.set_stylebox("panel","PopupPanel",Menu.window(12.))
	add_child(popup)
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+side,14)
	popup.add_child(margin)
	var outer:=VBoxContainer.new()
	outer.add_theme_constant_override("separation",8)
	margin.add_child(outer)
	var header:=HBoxContainer.new()
	outer.add_child(header)
	var caption:=Label.new()
	caption.text=words
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.add_theme_color_override("font_color",Menu.GOLD)
	header.add_child(caption)
	close_button=Menu.dropdown_close_button()
	close_button.pressed.connect(popup.hide)
	header.add_child(close_button)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",5)
	scroll.add_child(content)

func add_group(key:String,values:Array,names:Array,empty:Variant,allow_empty:=true)->void:
	groups[key]={"values":values,"empty":empty,"allow_empty":allow_empty}
	controls[key]={}
	for i in values.size():
		var value:Variant=values[i]
		if value==empty and allow_empty:continue
		var b:=CheckBox.new()
		b.text=str(names[i])
		b.custom_minimum_size.y=34
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.toggled.connect(func(on:bool):
			if on:select_layer(key,value)
			elif current_value(key)==value:
				if allow_empty:select_layer(key,empty)
				else:refresh()
		)
		content.add_child(b)
		controls[key][value]=b
	refresh()

# Three exact native dye palettes, not a resampled sprite or unrestricted
# tint. These options are shown only for the corresponding base garment.
func add_palette(key:String,values:Array,names:Array,pigments:Array,garment:String)->void:
	groups[key]={"values":values,"empty":"","allow_empty":false}
	controls[key]={}
	var strip:=HBoxContainer.new()
	var label:=Label.new()
	label.text="Habit dye"
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	strip.add_child(label)
	for i in values.size():
		var value:Variant=values[i]
		var b:=Button.new()
		b.toggle_mode=true
		b.tooltip_text=str(names[i])
		b.custom_minimum_size=Vector2(34,30)
		var pigment:=Color(pigments[i])
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			var style:=Menu.pointed_compact(pigment,Menu.GOLD if state!="normal" else pigment.darkened(.25))
			style.set_content_margin_all(0.)
			b.add_theme_stylebox_override(state,style)
		b.pressed.connect(func():select_layer(key,value))
		strip.add_child(b)
		controls[key][value]=b
	content.add_child(strip)
	# Keep a garment-owned dye row immediately under its selection.
	var garment_button:Control=controls["garment"][garment]
	content.move_child(strip,garment_button.get_index()+1)
	var quick:=HBoxContainer.new()
	quick.add_theme_constant_override("separation",2)
	var quick_buttons:Dictionary={}
	for i in values.size():
		var value:Variant=values[i]
		var b:=Button.new()
		b.toggle_mode=true
		b.tooltip_text=str(names[i])
		b.custom_minimum_size=Vector2(24,30)
		var pigment:=Color(pigments[i])
		for state in ["normal","hover","pressed","hover_pressed","focus"]:
			var style:=Menu.pointed_compact(pigment,Menu.GOLD if state!="normal" else pigment.darkened(.25))
			style.set_content_margin_all(0.)
			b.add_theme_stylebox_override(state,style)
		b.pressed.connect(func():select_layer(key,value))
		quick.add_child(b)
		quick_buttons[value]=b
	add_child(quick)
	palettes[key]={"row":strip,"garment":garment,"quick":quick,"quick_buttons":quick_buttons}
	refresh()

func add_dye(studio:Control,words:String,key:String,swatches:Array)->void:
	studio.color_row(content,words,key,swatches,target)
	var dye_row:Control=content.get_child(-1)
	dyers[key]=dye_row.get_child(-1)
	# The primary fabric has a quick color chip beside the collapsed
	# dropdown. Other layer-specific dyes remain beside their choices.
	if quick_dyers.is_empty() or key in ["headwear_color","decorative_hat_color","bascinet_finish"]:
		var quick:=preload("res://pointed_color_picker.gd").new()
		quick.color=target.look[key]
		quick.custom_minimum_size.x=58
		quick.edit_alpha=false
		quick.color_changed.connect(func(color):select_dye(key,color))
		add_child(quick)
		quick_dyers[key]=quick
	var picker:ColorPickerButton=dyers[key]
	picker.color_changed.connect(func(_color):refresh())
	for child in dye_row.get_children():
		if child is Button and child!=picker:child.pressed.connect(refresh)

func select_dye(key:String,color:Color)->void:
	if not dyers.has(key):return
	target.look[key]=color
	dyers[key].color=color
	if quick_dyers.has(key):quick_dyers[key].color=color

func values_for(key:String)->Array:
	return groups.get(key,{}).get("values",[])

func current_value(key:String)->Variant:
	return getter.call(key)

func select_layer(key:String,value:Variant)->void:
	if not groups.has(key) or (value not in groups[key]["values"] and value not in aliases.get(key,[])):return
	setter.call(key,value)
	refresh()
	changed.emit()

func refresh()->void:
	var canine:=bool(target.look.get("cynocephalus",false))
	for key in controls:
		var active:Variant=current_value(key)
		for value in controls[key]:
			controls[key][value].set_pressed_no_signal(active==value)
			if key in ["head","hood","coif_layer","veil","headwear"]:controls[key][value].disabled=canine
	var palette_on:=false
	for key in palettes:
		var palette:Dictionary=palettes[key]
		var active:bool=current_value("garment")==palette.garment
		palette_on=palette_on or active
		palette.row.visible=active
		palette.quick.visible=active
		for value in palette.quick_buttons:palette.quick_buttons[value].set_pressed_no_signal(current_value(key)==value)
	# The elder's chasuble and alb have the authored adult-bishop palette;
	# retain the separately remembered coat dye but hide its irrelevant controls.
	var fixed_elder_garment:bool=target.look.has("staff") and target.look.get("garment","")=="bishop_vestments"
	if quick_dyers.has("cloth"):quick_dyers["cloth"].visible=not palette_on and not fixed_elder_garment
	if dyers.has("cloth"):dyers["cloth"].get_parent().visible=not palette_on and not fixed_elder_garment
	for key in dyers:
		dyers[key].color=target.look[key]
	for key in quick_dyers:quick_dyers[key].color=target.look[key]
	for key in ["hood_color","veil_color","headwear_color"]:
		if dyers.has(key):dyers[key].get_parent().visible=not canine
		if quick_dyers.has(key):quick_dyers[key].visible=not canine

	if quick_dyers.has("cloak_color"):
		var cloak:bool=target.look.get("cape","") in ["cloak_up","cloak_down"]
		quick_dyers["cloak_color"].visible=cloak
		if quick_dyers.has("cape_color"):quick_dyers["cape_color"].visible=not cloak
		if dyers.has("cloak_color"):dyers["cloak_color"].get_parent().visible=cloak
		if dyers.has("cape_color"):dyers["cape_color"].get_parent().visible=not cloak
	# Crown dyes replace the collapsed cowl chip whenever a hennin/cap
	# is selected, while every dye remains available in the expanded menu.
	if quick_dyers.has("headwear_color"):
		var crown:bool=str(target.look.get("headwear","")) in ["hennin","embroidered_cap"]
		var wicker:bool=target.look.get("headwear","")=="beekeeper_hat"
		if dyers.has("headwear_color"):dyers["headwear_color"].get_parent().visible=not wicker and not canine
		quick_dyers["headwear_color"].visible=crown and not canine
		if quick_dyers.has("hood_color"):quick_dyers["hood_color"].visible=not crown and not canine

	# Decorative cloth hats have their own natural palette. Straw and
	# the golden crown have fixed pigments and no dye controls.
	if dyers.has("decorative_hat_color"):
		var hat_id:String=str(target.look.get("headwear","")) if str(target.look.get("headwear","")) in ["bycocket","straw_hat","calotte","pileus_cornutus","skullcap","golden_crown"] else str(target.look.get("head",""))
		var decorative:bool=hat_id in ["bycocket","straw_hat","calotte","pileus_cornutus","skullcap","golden_crown"]
		var dyed:bool=decorative and hat_id not in ["straw_hat","golden_crown"] and not canine
		dyers["decorative_hat_color"].get_parent().visible=dyed
		if quick_dyers.has("decorative_hat_color"):quick_dyers["decorative_hat_color"].visible=dyed
		if decorative:
			if quick_dyers.has("headwear_color"):quick_dyers["headwear_color"].visible=false
			if dyers.has("headwear_color"):dyers["headwear_color"].get_parent().visible=false
			if quick_dyers.has("hood_color"):quick_dyers["hood_color"].visible=not dyed and target.look.get("hood","")=="hood_down" and not canine

	# Metal finishes belong to the bascinet only, never to the feather or
	# cloth swatches. Keep the collapsed quick chip aligned with its helmet.
	if dyers.has("bascinet_finish"):
		var bascinet:bool=target.look.get("head","") in ["bascinet","plumed_bascinet"] and not canine
		dyers["bascinet_finish"].get_parent().visible=bascinet
		if quick_dyers.has("bascinet_finish"):quick_dyers["bascinet_finish"].visible=bascinet
		if bascinet and quick_dyers.has("hood_color"):quick_dyers["hood_color"].visible=false

func open()->void:
	refresh()
	var viewport_rect:=get_viewport().get_visible_rect()
	var wanted:=Vector2i(394,mini(520,maxi(280,int(content.get_combined_minimum_size().y)+82)))
	var pos:=Vector2i(trigger.get_global_rect().end.x-wanted.x,trigger.get_global_rect().end.y+4)
	pos.x=clampi(pos.x,int(viewport_rect.position.x)+8, maxi(8,int(viewport_rect.end.x)-wanted.x-8))
	pos.y=clampi(pos.y,int(viewport_rect.position.y)+8,maxi(8,int(viewport_rect.end.y)-wanted.y-8))
	popup.popup(Rect2i(pos,wanted))
	trigger.release_focus()
