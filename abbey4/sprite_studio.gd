extends PanelContainer

const MenuTheme=preload("res://menu_theme.gd")

signal closed
signal test_requested
signal return_requested
const Rig = preload("res://wardrobe.gd")
const FemaleRig = preload("res://female_studio_rig.gd")
const ElderlyRig = preload("res://elderly_studio_rig.gd")
const Gear = preload("res://equipment_data.gd")
const GOLD := Color("ceb17a")
const COMPASS := ["East","South-east","South","South-west","West","North-west","North","North-east"]
var model := Rig.new()
var female_model := FemaleRig.new()
var elderly_model := ElderlyRig.new()
var body_type := "male"
var body_picker: OptionButton
var motion_values: Array = []
var male_figure: VBoxContainer
var female_figure: VBoxContainer
var male_clothes: VBoxContainer
var female_clothes: VBoxContainer
var elderly_figure: VBoxContainer
var elderly_clothes: VBoxContainer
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
var preview_stage:ColorRect
var mouse_aim_active:=false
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
# an exclusive cloth/mitre clears incompatible preview layers, without touching inventory.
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

func color_row(parent: Control,words: String,key: String,swatches: Array,target: Variant=null) -> void:
	var target_model = model if target==null else target
	var box:=row(parent,words)
	var picker:=preload("res://pointed_color_picker.gd").new()
	picker.color=target_model.look[key]
	picker.edit_alpha=false
	picker.custom_minimum_size.x=60
	picker.color_changed.connect(func(color): target_model.look[key]=color)
	for value in swatches:
		var b:=button(box,"",func():
			target_model.look[key]=Color(value)
			picker.color=Color(value))
		b.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size=Vector2(26,26)
		var pigment:=Color(value)
		var fill:=MenuTheme.pointed_compact(pigment,pigment.darkened(.25))
		fill.set_content_margin_all(0.)
		b.add_theme_stylebox_override("normal",fill)
		var highlight:=MenuTheme.pointed_compact(pigment,MenuTheme.GOLD)
		highlight.set_content_margin_all(0.)
		for state in ["hover","pressed","hover_pressed"]: b.add_theme_stylebox_override(state,highlight)
	box.add_child(picker)

func active_preview_model() -> RefCounted:
	if body_type=="elderly": return elderly_model
	return female_model if body_type=="female" else model


func _female_choice(parent:Control,words:String,key:String,values:Array,names:Array,target:Variant=null)->void:
	var rig= female_model if target==null else target
	var box:=row(parent,words)
	var picker:=OptionButton.new()
	picker.custom_minimum_size.x=170
	picker.fit_to_longest_item=false
	box.add_child(picker)
	for name_key:String in names: picker.add_item(name_key)
	picker.select(values.find(rig.look.get(key)))
	picker.item_selected.connect(func(i:int): rig.look[key]=values[i])


func _refresh_motions()->void:
	motion_values=ElderlyRig.MOTIONS.keys() if body_type=="elderly" else FemaleRig.MOTIONS.keys() if body_type=="female" else Rig.CLIPS.keys()+Rig.REST_CLIPS.keys()
	motion_picker.clear()
	for action:String in motion_values:
		motion_picker.add_item(action.replace("Guard","Cower").replace("Jab","Stab").capitalize())
	if clip not in motion_values: clip="Walk"
	motion_picker.select(motion_values.find(clip))


func _set_body_type(value:String)->void:
	body_type=value if value in ["male","female","elderly"] else "male"
	var female:=body_type=="female"
	var elderly:=body_type=="elderly"
	var male:=body_type=="male"
	body_picker.select(2 if elderly else 1 if female else 0)
	male_figure.visible=male
	female_figure.visible=female
	elderly_figure.visible=elderly
	male_clothes.visible=male
	female_clothes.visible=female
	elderly_clothes.visible=elderly
	options.raise.get_parent().visible=male
	clip="Walk"
	clock=0.
	_refresh_motions()
	active_preview_model().set("last",[])


func _ready() -> void:
	position=Vector2(42,35)
	size=Vector2(1196,650)
	theme=MenuTheme.make(17)
	add_theme_stylebox_override("panel",MenuTheme.window(24.))
	MenuTheme.attach(self)
	var root:=VBoxContainer.new()
	add_child(root)
	var title:=row(root,"")
	MenuTheme.heading(label(title,"Sprite Studio",30,GOLD),30)
	title.move_child(title.get_child(-1),0)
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
	# clothing controls scroll, so character preview and test actions stay visible.
	var right_scroll:=ScrollContainer.new()
	right_scroll.custom_minimum_size.x=326
	right_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	columns.add_child(right_scroll)
	right_scroll.add_child(right)
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label(left,"I    /    Figure",20,GOLD)
	var body_row:=row(left,"Body type")
	body_picker=OptionButton.new()
	body_picker.custom_minimum_size.x=170
	body_picker.add_item("Male")
	body_picker.add_item("Female")
	body_picker.add_item("Elderly")
	body_row.add_child(body_picker)
	body_picker.item_selected.connect(func(i:int): _set_body_type(["male","female","elderly"][i]))
	male_figure=VBoxContainer.new()
	male_figure.add_theme_constant_override("separation",9)
	left.add_child(male_figure)
	choice(male_figure,"Skin","skin",[0,1,2],["Pale","Tanned","Dark brown"])
	choice(male_figure,"Hair","hair",[false,true],["Shaved","Short"])
	color_row(male_figure,"Hair color","hair_color",Rig.BASIC_SWATCHES.hair_color)
	choice(male_figure,"Beard","beard",[false,true],["Shaved","Full"])
	color_row(male_figure,"Beard color","beard_color",Rig.BASIC_SWATCHES.beard_color)
	color_row(male_figure,"Hood dye","hood_color",Rig.BASIC_SWATCHES.hood_color)
	female_figure=VBoxContainer.new()
	female_figure.add_theme_constant_override("separation",9)
	left.add_child(female_figure)
	_female_choice(female_figure,"Skin","skin",[0,1,2],["Pale","Tanned","Dark brown"])
	_female_choice(female_figure,"Hair","hairstyle",FemaleRig.LongHair.STYLES.keys(),FemaleRig.LongHair.STYLES.values())
	color_row(female_figure,"Hair color","hair_color",FemaleRig.LongHair.SWATCHES,female_model)
	elderly_figure=VBoxContainer.new()
	elderly_figure.add_theme_constant_override("separation",9)
	left.add_child(elderly_figure)
	_female_choice(elderly_figure,"Skin","skin",[0,1,2],["Pale","Tanned","Dark brown"],elderly_model)
	var old_hairstyles:=ElderlyRig.hairstyles()
	_female_choice(elderly_figure,"Hairstyle","hairstyle",old_hairstyles.keys(),old_hairstyles.values(),elderly_model)
	color_row(elderly_figure,"Hair color","hair_color",ElderlyRig.HAIR_SWATCHES,elderly_model)
	left.add_child(HSeparator.new())
	label(left,"II    /    Motion",20,GOLD)
	var clips:=OptionButton.new()
	motion_picker=clips
	_refresh_motions()
	clips.item_selected.connect(func(i): clip=motion_values[i];clock=0.)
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
	preview_stage=stage
	stage.mouse_filter=Control.MOUSE_FILTER_STOP
	stage.gui_input.connect(_preview_mouse_input)
	stage.mouse_entered.connect(func(): mouse_aim_active=true)
	stage.mouse_exited.connect(func(): mouse_aim_active=false)
	stage.color=Color("21231f")
	stage.custom_minimum_size=Vector2(440,442)
	stage.clip_contents=true
	center.add_child(stage)
	stage.add_child(image)
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image.texture=ImageTexture.create_from_image(model.fine_pixels())
	image.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	image.scale=Vector2(3,3)
	image.position=Vector2(220,332)-Vector2(Rig.ANCHOR)*6.
	center.add_child(frame_label)
	frame_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	scrub.step=1
	scrub.value_changed.connect(func(value): clock=value;playing=false;pause.text="Play")
	center.add_child(scrub)
	male_clothes=VBoxContainer.new()
	male_clothes.add_theme_constant_override("separation",9)
	right.add_child(male_clothes)
	female_clothes=VBoxContainer.new()
	female_clothes.add_theme_constant_override("separation",9)
	right.add_child(female_clothes)
	label(female_clothes,"III    /    Clothing",20,GOLD)
	_female_choice(female_clothes,"Base","garment",FemaleRig.GARMENTS.keys(),FemaleRig.GARMENTS.values())
	var female_base:OptionButton=female_clothes.get_child(-1).get_child(1)
	color_row(female_clothes,"Dress dye","cloth",FemaleRig.DRESS_SWATCHES,female_model)
	var dress_dye:Control=female_clothes.get_child(-1)
	female_base.item_selected.connect(func(i:int): dress_dye.visible=FemaleRig.GARMENTS.keys()[i]=="medieval_dress")
	_female_choice(female_clothes,"Apron","apron",[false,true],["None","White apron"])
	_female_choice(female_clothes,"Cowl","hood",["","hood_up","hood_down"],["None","Raised cowl","Lowered cowl"])
	var female_hood:OptionButton=female_clothes.get_child(-1).get_child(1)
	color_row(female_clothes,"Cowl dye","hood_color",Rig.BASIC_SWATCHES.hood_color,female_model)
	var hood_dye:Control=female_clothes.get_child(-1)
	hood_dye.visible=not str(female_model.look.hood).is_empty()
	female_hood.item_selected.connect(func(i:int): hood_dye.visible=i!=0)
	_female_choice(female_clothes,"Veil","veil",[false,true],["None","Veil"])
	var female_veil:OptionButton=female_clothes.get_child(-1).get_child(1)
	# Six discrete fabrics, with any custom dye available in the picker.
	color_row(female_clothes,"Veil dye","veil_color",FemaleRig.VEIL_SWATCHES,female_model)
	var veil_dye:Control=female_clothes.get_child(-1)
	veil_dye.visible=bool(female_model.look.veil)
	female_veil.item_selected.connect(func(i:int): veil_dye.visible=i!=0)
	elderly_clothes=VBoxContainer.new()
	elderly_clothes.add_theme_constant_override("separation",9)
	right.add_child(elderly_clothes)
	label(elderly_clothes,"III    /    Clothing",20,GOLD)
	color_row(elderly_clothes,"Coat dye","cloth",ElderlyRig.CLOTH_SWATCHES,elderly_model)
	label(male_clothes,"III    /    Clothing and armor",20,GOLD)
	choice(male_clothes,"Head base","hood",["","hood_up","hood_down","cap"])
	choice(male_clothes,"Mail coif","coif_layer",["","coif"])
	choice(male_clothes,"Helmet / mitre","head",["","helmet","nasal","reinforced_helm","mitre"])
	var garments:Array=Gear.GARMENTS.duplicate()
	if model.look.garment in Gear.LEGACY_GARMENTS: garments.append(model.look.garment)
	choice(male_clothes,"Base","garment",["","tunic"]+garments,["Loincloth","Tunic and boots"]+garments.map(func(id):return Gear.ITEMS[id].label))
	color_row(male_clothes,"Tunic dye","cloth",Rig.BASIC_SWATCHES.cloth)
	choice(male_clothes,"Padding","padding_layer",["","gambeson"])
	choice(male_clothes,"Mail","mail_layer",["","mail"])
	choice(male_clothes,"Plate","chest",["","chestplate","reinforced_cuirass"])
	color_row(male_clothes,"Gambeson","padding",Rig.BASIC_SWATCHES.padding)
	color_row(male_clothes,"Plate","steel",Rig.BASIC_SWATCHES.steel)
	choice(male_clothes,"Surcoat","surcoat",[false,true],["None","Surcoat"])
	choice(male_clothes,"Surcoat style","plain_surcoat",[false,true],["Heraldic","Plain single color"])
	var house: String=Rig.Heraldry.HOUSES.get(model.look.crest,"Custom" if model.look.crest!="" else "Unmarked")
	label(male_clothes,"Arms    /    "+house,17,GOLD)
	male_clothes.add_child(HSeparator.new())
	label(male_clothes,"IV    /    Hands",20,GOLD)
	choice(male_clothes,"Right","right_arm",Gear.HANDS)
	choice(male_clothes,"Left","left_arm",Gear.HANDS)
	# A mounted light is managed in Equipment, not duplicated by Studio.
	# Property lookup remains tolerant of standalone/older preview rigs.
	if model.get("lantern_mounted")==true:
		for hand in ["right_arm","left_arm"]:
			for id in Gear.HAND_LIGHTS:
				var index:=Gear.HANDS.find(id)
				if index>=0: options[hand].set_item_disabled(index,true)

	_set_body_type(body_type)
	var actions:=row(root,"")
	var test:=button(actions,"Test",func(): test_requested.emit())
	test.custom_minimum_size.x=152
	test.size_flags_horizontal=Control.SIZE_SHRINK_END
	var leave:=button(actions,"Return to game",func(): return_requested.emit())
	leave.custom_minimum_size.x=204
	leave.size_flags_horizontal=Control.SIZE_SHRINK_END

func _preview_mouse_input(event:InputEvent)->void:
	if not event is InputEventMouseMotion: return
	# The GUI event already uses the shared adjusted logical coordinates.
	# Aim from the actual preview viewport centre, with the same eight
	# compass headings and angular rounding as the live combat renderer.
	var aim_origin:=image.position+Vector2(Rig.ANCHOR)*2.*image.scale-Vector2(0.,30.*image.scale.y)
	var offset:Vector2=event.position-aim_origin
	if offset.length_squared()<9.: return
	mouse_aim_active=true
	heading=posmod(roundi(offset.angle()*8./TAU),8)
	direction.select(heading)
	rotation_time=0.

func _process(dt: float) -> void:
	if playing: flame_clock+=dt
	var count: int=ElderlyRig.MOTIONS[clip] if body_type=="elderly" else FemaleRig.MOTIONS[clip] if body_type=="female" else (Rig.REST_CLIPS[clip] if clip in Rig.REST_CLIPS else Rig.CLIPS[clip])
	if playing: clock=minf(clock+dt*10.,count-1.) if clip in Rig.REST_CLIPS else fposmod(clock+dt*(8. if body_type=="elderly" and clip=="Walk" else 3. if body_type=="elderly" or body_type=="female" and clip=="Idle" else 10. if count<12 else 18.),count)
	if turning and not mouse_aim_active:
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
	if body_type!="male":
		var preview=active_preview_model()
		if preview.render(clip,frame,heading,flame_clock):
			image.texture.update(preview.fine_pixels())
	elif model.render(clip,frame,heading,flame_clock):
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
