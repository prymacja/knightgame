extends PanelContainer

signal closed
var apply_loadout: Callable
var feedback:Label
const Rig = preload("res://wardrobe.gd")
const Gear = preload("res://equipment_data.gd")
const GOLD := Color("ceb17a")
const COMPASS := ["East","South-east","South","South-west","West","North-west","North","North-east"]
var model := Rig.new()
var clip := "Walk"
var motion_picker:OptionButton
var heading := 1
var clock := 0.
var flame_clock := 0.
var playing := true
var turning := false
var rotation_time := 0.
var image := TextureRect.new()
var scrub := HSlider.new()
var direction := OptionButton.new()
var options := {}
var option_values := {}
var frame_label := Label.new()

func label(parent: Control,words: String,size:=17,color:=Color("d9cdb5")) -> Label:
	var node:=Label.new()
	node.text=words
	node.add_theme_font_size_override("font_size",size)
	node.add_theme_color_override("font_color",color)
	parent.add_child(node)
	return node

func row(parent: Control,words: String) -> HBoxContainer:
	var box:=HBoxContainer.new()
	parent.add_child(box)
	box.custom_minimum_size.y=33
	label(box,words).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return box

func button(parent: Control,words: String,action: Callable) -> Button:
	var b:=Button.new()
	b.text=words
	b.pressed.connect(action)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y=34
	parent.add_child(b)
	return b

func _choice_value(key:String)->Variant:
	if key=="garment" and str(model.look.get("garment","")).is_empty():
		return "tunic" if model.look.tunic else ""
	return model.look.get(key,"")

func _set_layer_choice(key:String,value:Variant)->void:
	model.look[key]=value
	if key=="garment": model.look.tunic=value!=""
	if options.has(key):
		options[key].select(option_values[key].find(_choice_value(key)))

# Studio previews the identical ordered layers used by Equipment. Selecting
# an exclusive cloth/mitre clears incompatible preview layers; Save & Equip
# then stows the displaced real items in the backpack, never discards them.
func _update_layer_preview(key:String,value:Variant)->void:
	if key=="garment":
		model.look.tunic=value!=""
		if value=="tunic": model.look.garment=""
	if key=="head" and value=="mitre":
		_set_layer_choice("hood","")
		_set_layer_choice("coif_layer","")
	elif key in ["hood","coif_layer"] and value!="" and model.look.head=="mitre":
		_set_layer_choice("head","")
	if key=="garment" and value=="bishop_vestments":
		for layer in ["padding_layer","mail_layer","chest"]:
			_set_layer_choice(layer,"")
		_set_layer_choice("surcoat",false)
	elif key in ["padding_layer","mail_layer","chest","surcoat"] and model.look.garment=="bishop_vestments":
		if (key=="surcoat" and value==true) or (key!="surcoat" and value!=""):
			_set_layer_choice("garment","")

func choice(parent: Control,words: String,key: String,values: Array,names: Array=[]) -> void:
	var box:=row(parent,words)
	var select:=OptionButton.new()
	select.custom_minimum_size.x=170
	select.fit_to_longest_item=false
	box.add_child(select)
	for i in values.size():
		select.add_item(names[i] if names.size() else Gear.ITEMS[values[i]].label if Gear.ITEMS.has(values[i]) else "None")
	select.select(values.find(_choice_value(key)))
	options[key]=select
	option_values[key]=values
	select.item_selected.connect(func(i):
		if key in ["right_arm","left_arm"] and model.get("lantern_mounted")==true and values[i] in Gear.HAND_LIGHTS:
			select.select(values.find(model.look[key]))
			return
		model.look[key]=values[i]
		_update_layer_preview(key,values[i])
		if key in ["right_arm","left_arm"] and values[i]!="":
			var other := "left_arm" if key=="right_arm" else "right_arm"
			if not Gear.legal_hands(model.look.right_arm,model.look.left_arm,model.get("lantern_mounted")==true):
				model.look[other]=""
				options[other].select(0)
	)

func color_row(parent: Control,words: String,key: String,swatches: Array) -> void:
	var box:=row(parent,words)
	var picker:=ColorPickerButton.new()
	picker.color=model.look[key]
	picker.edit_alpha=false
	picker.custom_minimum_size.x=60
	picker.color_changed.connect(func(color): model.look[key]=color)
	for value in swatches:
		var b:=button(box,"",func():
			model.look[key]=Color(value)
			picker.color=Color(value))
		b.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size=Vector2(26,26)
		var fill:=StyleBoxFlat.new()
		fill.bg_color=Color(value)
		for state in ["normal","hover","pressed"]: b.add_theme_stylebox_override(state,fill)
	box.add_child(picker)

func _ready() -> void:
	position=Vector2(42,35)
	size=Vector2(1196,650)
	var panel:=StyleBoxFlat.new()
	panel.bg_color=Color("121413")
	panel.set_border_width_all(2)
	panel.border_color=Color("806946")
	panel.set_content_margin_all(24)
	add_theme_stylebox_override("panel",panel)
	var root:=VBoxContainer.new()
	add_child(root)
	var title:=row(root,"")
	label(title,"Sprite Studio",30,GOLD)
	title.move_child(title.get_child(-1),0)
	label(title,"Preview     /     Back discards unsaved edits",16)
	var back:=button(title,"Back to Navigation",func(): closed.emit())
	back.size_flags_horizontal=Control.SIZE_SHRINK_END
	back.custom_minimum_size.x=188
	root.add_child(HSeparator.new())
	var columns:=HBoxContainer.new()
	columns.add_theme_constant_override("separation",24)
	root.add_child(columns)
	var left:=VBoxContainer.new()
	var center:=VBoxContainer.new()
	var right:=VBoxContainer.new()
	columns.size_flags_vertical=Control.SIZE_EXPAND_FILL
	for column in [left,center,right]:
		column.add_theme_constant_override("separation",9)
		column.custom_minimum_size.x=312
	columns.add_child(left)
	columns.add_child(center)
	# Keep the larger layered wardrobe inside the fixed logical panel; only
	# clothing controls scroll, so character preview and Save stay visible.
	var right_scroll:=ScrollContainer.new()
	right_scroll.custom_minimum_size.x=326
	right_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	columns.add_child(right_scroll)
	right_scroll.add_child(right)
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(left,"I    /    Figure",20,GOLD)
	choice(left,"Skin","skin",[0,1,2],["Pale","Tanned","Dark brown"])
	choice(left,"Hair","hair",[false,true],["Shaved","Short"])
	color_row(left,"Hair color","hair_color",Rig.BASIC_SWATCHES.hair_color)
	choice(left,"Beard","beard",[false,true],["Shaved","Full"])
	color_row(left,"Beard color","beard_color",Rig.BASIC_SWATCHES.beard_color)
	color_row(left,"Hood dye","hood_color",Rig.BASIC_SWATCHES.hood_color)
	left.add_child(HSeparator.new())
	label(left,"II    /    Motion",20,GOLD)
	var clips:=OptionButton.new()
	motion_picker=clips
	var motions:Array=Rig.CLIPS.keys()+Rig.REST_CLIPS.keys()
	for action in motions:
		clips.add_item(action.replace("Guard","Cower").replace("Jab","Stab").capitalize())
	clips.select(motions.find(clip))
	clips.item_selected.connect(func(i): clip=motions[i];clock=0.)
	left.add_child(clips)
	choice(left,"Arms","raise",[0,1,2,3],["Automatic","Right raised","Left raised","Both raised"])
	for name_key in COMPASS: direction.add_item(name_key)
	direction.select(heading)
	direction.item_selected.connect(func(i): heading=i)
	left.add_child(direction)
	var playbar:=HBoxContainer.new()
	left.add_child(playbar)
	var turn:=button(playbar,"Auto turn",func(): turning=not turning)
	turn.toggle_mode=true
	var pause:=button(playbar,"Pause",func(): playing=not playing)
	pause.pressed.connect(func(): pause.text="Pause" if playing else "Play")
	var stage:=ColorRect.new()
	stage.color=Color("21231f")
	stage.custom_minimum_size=Vector2(440,442)
	stage.clip_contents=true
	center.add_child(stage)
	stage.add_child(image)
	image.texture=ImageTexture.create_from_image(model.fine_pixels())
	image.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	image.scale=Vector2(3,3)
	image.position=Vector2(220,332)-Vector2(Rig.ANCHOR)*6.
	center.add_child(frame_label)
	frame_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	scrub.step=1
	scrub.value_changed.connect(func(value): clock=value;playing=false;pause.text="Play")
	center.add_child(scrub)
	label(right,"III    /    Clothing and armor",20,GOLD)
	choice(right,"Head base","hood",["","hood_up","hood_down","cap"])
	choice(right,"Mail coif","coif_layer",["","coif"])
	choice(right,"Helmet / mitre","head",["","helmet","nasal","reinforced_helm","mitre"])
	var garments:Array=Gear.GARMENTS.duplicate()
	if model.look.garment in Gear.LEGACY_GARMENTS: garments.append(model.look.garment)
	choice(right,"Base","garment",["","tunic"]+garments,["Loincloth","Tunic and boots"]+garments.map(func(id):return Gear.ITEMS[id].label))
	color_row(right,"Tunic dye","cloth",Rig.BASIC_SWATCHES.cloth)
	choice(right,"Padding","padding_layer",["","gambeson"])
	choice(right,"Mail","mail_layer",["","mail"])
	choice(right,"Plate","chest",["","chestplate","reinforced_cuirass"])
	color_row(right,"Gambeson","padding",Rig.BASIC_SWATCHES.padding)
	color_row(right,"Plate","steel",Rig.BASIC_SWATCHES.steel)
	choice(right,"Surcoat","surcoat",[false,true],["None","Surcoat"])
	choice(right,"Surcoat style","plain_surcoat",[false,true],["Heraldic","Plain single color"])
	var house: String=Rig.Heraldry.HOUSES.get(model.look.crest,"Custom" if model.look.crest!="" else "Unmarked")
	label(right,"Arms    /    "+house,17,GOLD)
	right.add_child(HSeparator.new())
	label(right,"IV    /    Hands",20,GOLD)
	choice(right,"Right","right_arm",Gear.HANDS)
	choice(right,"Left","left_arm",Gear.HANDS)
	# A mounted light is managed in Equipment, not duplicated by Studio.
	# Property lookup remains tolerant of standalone/older preview rigs.
	if model.get("lantern_mounted")==true:
		for hand in ["right_arm","left_arm"]:
			for id in Gear.HAND_LIGHTS:
				var index:=Gear.HANDS.find(id)
				if index>=0: options[hand].set_item_disabled(index,true)

	if apply_loadout.is_valid():
		feedback=Label.new()
		var actions:=row(root,"")
		feedback.text="Grants missing gear for free. Replaced items go to your backpack."
		feedback.add_theme_color_override("font_color",GOLD)
		actions.add_child(feedback)
		actions.move_child(feedback,0)
		var save:=button(actions,"Save & Equip",save_and_equip)
		save.custom_minimum_size.x=204
		save.size_flags_horizontal=Control.SIZE_SHRINK_END

func save_and_equip() -> void:
	if apply_loadout.call(model.look):
		closed.emit()
	else:
		feedback.text="Could not save this loadout. Equipment is unchanged."

func _process(dt: float) -> void:
	if playing: flame_clock+=dt
	var count: int=Rig.REST_CLIPS[clip] if clip in Rig.REST_CLIPS else Rig.CLIPS[clip]
	if playing: clock=minf(clock+dt*10.,count-1.) if clip in Rig.REST_CLIPS else fposmod(clock+dt*(10. if count<12 else 18.),count)
	if turning:
		rotation_time+=dt
		if rotation_time>=.7:
			rotation_time=0.
			heading=(heading+1)%8
			direction.select(heading)
	var frame:=clampi(int(clock),0,count-1)
	var zoom := 4 if count==14 else 5
	image.scale=Vector2.ONE*zoom*.5
	image.position=Vector2(220,221+zoom*15)-Vector2(Rig.ANCHOR)*zoom
	scrub.max_value=count-1
	scrub.set_value_no_signal(frame)
	if model.render(clip,frame,heading,flame_clock):
		var actor:=model.fine_pixels()
		if model.j.cut and model.primary in ["sword","spear","mace"]:
			var trail:=model.sweep_pigments.duplicate() as Image
			trail.resize(actor.get_width(),actor.get_height(),Image.INTERPOLATE_NEAREST)
			var box:=trail.get_used_rect()
			var fade:=1.-smoothstep(.705,1.,(float(frame)+.5)/14.)
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var c:=trail.get_pixel(x,y)
					c.a*=maxf(.24,fade) if model.split_sword_sweep and frame>=4 else fade
					trail.set_pixel(x,y,c)
			trail.blend_rect(actor,Rect2i(Vector2i.ZERO,actor.get_size()),Vector2i.ZERO)
			image.texture.update(trail)
		else: image.texture.update(actor)
	frame_label.text="%s     /     %s     /     %02d of %02d" % [COMPASS[heading],clip,frame+1,count]
