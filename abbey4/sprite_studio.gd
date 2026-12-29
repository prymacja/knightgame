extends PanelContainer

const MenuTheme=preload("res://menu_theme.gd")
const LayerDropdown=preload("res://studio_layer_dropdown.gd")
const PreviewAppearance=preload("res://studio_appearance.gd")

signal closed
signal test_requested
signal return_requested
const Rig = preload("res://wardrobe.gd")
const FemaleRig = preload("res://female_studio_rig.gd")
const ElderlyRig = preload("res://elderly_studio_rig.gd")
const HorseRig=preload("res://horse_studio_rig.gd")
const LeperRig=preload("res://leper_art.gd")
const EnemyRig=preload("res://enemy_studio_rig.gd")
const Chief=preload("res://dog_chieftain.gd")
const ToadTongue=preload("res://toad_tongue.gd")
const Bandits=preload("res://bandit_enemy.gd")
const HabitArt=preload("res://garment_art.gd")
const Devotion=preload("res://devotional_pose.gd")
const CenserSwingArt=preload("res://censer_swing_art.gd")
const LuteArt=preload("res://lute_art.gd")
const CynIdle=preload("res://cynocephalus_art.gd")
const AngelArt=preload("res://angel_art.gd")
const Aetherial=preload("res://aetherial_art.gd")
var angel_state_picker:OptionButton
var angel_state_row:HBoxContainer
var preview_aetherial:=-1
const AngelLight=preload("res://angel_light.gd")
const Gear = preload("res://equipment_data.gd")
const GOLD := Color("ceb17a")
const COMPASS := ["East","South-east","South","South-west","West","North-west","North","North-east"]
var model := Rig.new()
var female_model := FemaleRig.new()
var elderly_model := ElderlyRig.new()
var horse_model:=HorseRig.new()
var leper_model:RefCounted
var leper_look:Dictionary={"variant":0,"missing_side":-1}
var leper_figure:VBoxContainer
var leper_type_picker:OptionButton
var leper_side_row:HBoxContainer
var leper_side_picker:OptionButton
const LEPER_TYPES:=["One leg I","One leg II","One leg III","One arm I","One arm II","One arm III","Crawler I","Crawler II","Crawler III"]
var enemy_model:=EnemyRig.new()
var enemy_looks:Dictionary={}
var entity_values:Array=[]
var variant_row:HBoxContainer
var variant_picker:OptionButton
var enemy_state_row:HBoxContainer
var enemy_state_picker:OptionButton
var variant_values:Array=[]
var selected_variants:Dictionary={}
var enemy_palette_selections:Dictionary={}
var reopened_setup:Dictionary={}

var wardrobe_looks:Dictionary={}
var wardrobe_entity:="male"
var male_dye_pickers:Dictionary={}
var enemy_palette:VBoxContainer
var palette_pickers:Dictionary={}
var palette_name:LineEdit
var palette_list:OptionButton
var palette_names:Array=[]
var horse_figure:VBoxContainer
var coat_picker:OptionButton
var body_type := "male"
var body_picker: OptionButton
var motion_values: Array = []
var male_figure: VBoxContainer
var angel_hair_row:HBoxContainer
var angel_color_row:HBoxContainer
var angel_color_buttons:Array[Button]=[]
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
const HumanDeathMotion=preload("res://human_fall_motion.gd")
var death_blood_display:TextureRect
var death_blood_pixels:Image
var image := TextureRect.new()
var scrub := HSlider.new()
var direction := OptionButton.new()
var preview_stage:ColorRect
var angel_light:TextureRect
var mouse_aim_active:=false
var options := {}
var option_values := {}
var layer_selectors:Dictionary={}
var human_head_controls:Dictionary={}
var frame_label := Label.new()

func label(parent: Control,words: String,size:=17,color:=Color("d9cdb5")) -> Label:
	var node:=Label.new()
	node.text=words
	node.add_theme_font_override("font",MenuTheme.FONT)
	node.add_theme_font_size_override("font_size",size)
	node.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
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
	if key=="hair" and bool(model.look.get("very_long_hair",false)) and model.look.hair:return "very_long"
	if key=="surcoat_type":return preload("res://surcoat_art.gd").type_for(model.look)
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
	elif key=="head" and value=="beekeeper_hat":
		if model.look.hood=="cap":_set_layer_choice("hood","")
		_set_layer_choice("coif_layer","")
	elif (key=="hood" and value=="cap" or key=="coif_layer" and value!="") and model.look.head=="beekeeper_hat":
		_set_layer_choice("head","")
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
	select.custom_minimum_size.x=206
	select.fit_to_longest_item=false
	box.add_child(select)
	for i in values.size():
		select.add_item(names[i] if names.size() else Gear.ITEMS[values[i]].label if Gear.ITEMS.has(values[i]) else "None")
	select.select(values.find(_choice_value(key)))
	options[key]=select
	option_values[key]=values
	if key in ["hair","beard"]:_register_human_head_controls(model,[select])
	select.item_selected.connect(func(i):
		if key=="hair":
			model.look.hair=bool(values[i]) if typeof(values[i])==TYPE_BOOL else true
			model.look.very_long_hair=typeof(values[i])==TYPE_STRING and str(values[i])=="very_long"
		else:model.look[key]=values[i]
		_update_layer_preview(key,values[i])
		if key in ["right_arm","left_arm"] and values[i]!="":
			var other := "left_arm" if key=="right_arm" else "right_arm"
			if not Gear.legal_hands(model.look.right_arm,model.look.left_arm,false):
				model.look[other]=""
				options[other].select(0)
		if key in ["right_arm","left_arm"] and is_instance_valid(motion_picker):_refresh_motions()
	)

# Wardrobe choices are grouped into two multi-select menus, but each
# independent gear key retains its ordering and incompatibility rules.
func _layer_selector(parent:Control,id:String,words:String,target:RefCounted)->Control:
	var selector:=LayerDropdown.new()
	parent.add_child(selector)
	var get_value:=func(key:String)->Variant:
		if key=="cynocephalus":return bool(target.look.get(key,false))
		if key=="habit_color":return HabitArt.habit_color(str(target.look.get("garment","")),target.look.get("habit_color","brown"))
		if key=="garment":
			var garment_id:=str(target.look.get("garment",""))
			if target==model and HabitArt.habit(garment_id):return "habit"
			if target==female_model and garment_id.begins_with("nun_habit"):return "nun_habit"
		return _choice_value(key) if target==model else target.look.get(key)
	var set_value:=func(key:String,value:Variant)->void:
		if key=="surcoat_type" and target==model:
			preload("res://surcoat_art.gd").set_type(target.look,str(value))
			_update_layer_preview("surcoat",target.look.surcoat)
			return
		if key=="cynocephalus":
			target.look[key]=bool(value)
			if bool(value):
				for excluded in ["head","hood","coif_layer","veil","headwear"]:
					if target.look.has(excluded):target.look[excluded]=false if excluded=="veil" else ""
			return
		if bool(target.look.get("cynocephalus",false)) and key in ["head","hood","coif_layer","veil","headwear"]:return
		var hat_key:="headwear" if target==female_model else "head"
		var wearing_hat:bool=target.look.get(hat_key,"") in Gear.DECORATIVE_HATS
		if key==hat_key and value in Gear.DECORATIVE_HATS:
			if value=="golden_crown" or target.look.get("hood","")!="hood_down":target.look.hood=""
			if target.look.has("coif_layer"):target.look.coif_layer=""
			if target.look.has("veil"):target.look.veil=false
			if target==elderly_model:target.look.headwear=""
			if target.look.get("cape","")=="cloak_up":target.look.cape=""
			target.look[key]=value
			return
		if wearing_hat and ((key=="hood" and (value in ["hood_up","cap"] or (target.look.get(hat_key,"")=="golden_crown" and value=="hood_down"))) or (key=="coif_layer" and value!="") or (key=="veil" and bool(value)) or (key=="headwear" and target==elderly_model and value!="") or (key=="cape" and value=="cloak_up")):
			target.look[hat_key]=""
		if key=="cape" and str(value) in ["cloak_up","cloak_down"]:
			target.look.hood="" if target.look.get("hood","")!="cap" else "cap"
			if value=="cloak_up" and target.look.get("head","")=="mitre":target.look.head=""
		elif key=="hood" and str(value) in ["hood_up","hood_down"] and str(target.look.get("cape","")) in ["cloak_up","cloak_down"]:
			target.look.cape=""
		elif key=="head" and value=="mitre" and target.look.get("cape","")=="cloak_up":
			target.look.cape="cloak_down"
		if key=="habit_color":
			target.look.habit_color=value
			target.look.garment="habit" if target==model else "nun_habit"
			return
		if key=="garment" and value in ["habit","nun_habit"]:
			target.look.habit_color=HabitArt.habit_color(str(target.look.get("garment","")),target.look.get("habit_color","brown"))
		if target==elderly_model and key in ["head","hood","coif_layer","veil","headwear"]:
			ElderlyRig.Headwear.apply_choice(target.look,key,value)
			return
		if target==female_model:
			if key=="headwear" and value!="":
				# The wicker mask sits over either cowl state; other crowns
				# have their own fitted linen and remain mutually exclusive.
				if value!="beekeeper_hat":target.look.hood=""
				target.look.veil=false
			elif key=="veil" and bool(value):target.look.headwear=""
			elif key=="hood" and value!="" and target.look.get("headwear","")!="beekeeper_hat" and not (value=="hood_down" and target.look.get("headwear","") in Gear.DECORATIVE_HATS):target.look.headwear=""
		target.look[key]=value
		if target==model:_update_layer_preview(key,value)
	selector.setup(words,target,get_value,set_value)
	layer_selectors[id]=selector
	selector.changed.connect(_refresh_layer_selectors)
	return selector

func _register_human_head_controls(target:RefCounted,controls:Array)->void:
	var registered:Array=human_head_controls.get_or_add(target,[])
	for control in controls:
		if control is BaseButton:registered.append(control)

func _refresh_layer_selectors()->void:
	if layer_selectors.has("male_body"):
		var base_button:CheckBox=layer_selectors.male_body.controls.garment.tunic
		base_button.text="Tunic over white robe" if body_type=="angel" else "Tunic and boots"
	for selector in layer_selectors.values():selector.refresh()
	for target in human_head_controls:
		var disabled:=bool(target.look.get("cynocephalus",false))
		for control:BaseButton in human_head_controls[target]:control.disabled=disabled

func _gear_names(values:Array)->Array:
	return values.map(func(id):return Gear.ITEMS[id].label if Gear.ITEMS.has(id) else "None")

func color_row(parent: Control,words: String,key: String,swatches: Array,target: Variant=null) -> void:
	var target_model = model if target==null else target
	var box:=row(parent,words)
	# Wide native palette strips must fit the normal 312px column.
	# Preserve the full text label and the trailing continuous picker.
	var broad:=swatches.size()>5
	if broad: box.add_theme_constant_override("separation",2)
	var picker:=preload("res://pointed_color_picker.gd").new()
	picker.color=target_model.look[key]
	picker.edit_alpha=false
	picker.custom_minimum_size.x=44 if broad else 60
	picker.color_changed.connect(func(color): target_model.look[key]=color)
	for value in swatches:
		var b:=button(box,"",func():
			target_model.look[key]=Color(value)
			picker.color=Color(value))
		b.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size=Vector2(18 if broad else 26,26)
		var pigment:=Color(value)
		var fill:=MenuTheme.pointed_compact(pigment,pigment.darkened(.25))
		fill.set_content_margin_all(0.)
		b.add_theme_stylebox_override("normal",fill)
		var highlight:=MenuTheme.pointed_compact(pigment,MenuTheme.GOLD)
		highlight.set_content_margin_all(0.)
		for state in ["hover","pressed","hover_pressed"]: b.add_theme_stylebox_override(state,highlight)
	box.add_child(picker)
	if target_model==model:male_dye_pickers[key]=picker
	if key in ["hair_color","beard_color"]:_register_human_head_controls(target_model,box.get_children())

func strip_preview_accessories()->void:
	PreviewAppearance.strip_model(model)

func active_preview_model() -> RefCounted:
	if is_enemy_sheet():return enemy_model
	if body_type=="horse":return horse_model
	if body_type=="leper":return leper_model
	if body_type=="elderly": return elderly_model
	if body_type=="female":return female_model
	strip_preview_accessories()
	return model


func _female_choice(parent:Control,words:String,key:String,values:Array,names:Array,target:Variant=null)->void:
	var rig= female_model if target==null else target
	var box:=row(parent,words)
	var picker:=OptionButton.new()
	picker.custom_minimum_size.x=252 if words=="Hair" else 206
	picker.fit_to_longest_item=false
	box.add_child(picker)
	for name_key:String in names: picker.add_item(name_key)
	picker.select(values.find(rig.look.get(key)))
	picker.item_selected.connect(func(i:int): rig.look[key]=values[i])
	if key=="hairstyle":_register_human_head_controls(rig,[picker])


func is_enemy_sheet()->bool:return body_type in EnemyRig.ENEMIES and body_type!="skeleton"

func _wardrobe_type(value:String)->bool:return value in ["male","cynocephalus","bandit","skeleton","angel"]

func _refresh_motions()->void:
	if is_enemy_sheet():motion_values=enemy_model.motions().keys()
	elif body_type=="leper":motion_values=LeperRig.MOTIONS.keys()
	elif body_type=="bandit":motion_values=["Idle","Walk","Guard","Across","Jab"]
	else:motion_values=HorseRig.MOTIONS.keys() if body_type=="horse" else ElderlyRig.MOTIONS.keys() if body_type=="elderly" else FemaleRig.MOTIONS.keys() if body_type=="female" else Rig.CLIPS.keys()+Rig.REST_CLIPS.keys()+Rig.THROW_CLIPS
	if body_type in ["male","angel"]:
		motion_values.append_array(Devotion.CLIPS.keys())
		motion_values.append_array(LuteArt.CLIPS.keys())
	if body_type=="angel":motion_values.append_array(AngelArt.CLIPS.keys())
	if body_type=="cynocephalus":motion_values.append_array(CynIdle.IDLE_CLIPS.keys())
	if _wardrobe_type(body_type):
		var ceremonial:bool=model.look.right_arm in Gear.CEREMONIAL_HANDS or model.look.left_arm in Gear.CEREMONIAL_HANDS
		var real:bool=model.look.right_arm in Gear.WEAPON_HANDS+["torch"] or model.look.left_arm in Gear.WEAPON_HANDS+["torch"]
		if ceremonial and not real:
			motion_values=motion_values.filter(func(action):return not str(action).trim_prefix("Air") in Rig.Blade.CLIPS+["Jab"])
		if model.look.right_arm=="censer":motion_values.append(CenserSwingArt.CLIPS[0])
		if model.look.left_arm=="censer":motion_values.append(CenserSwingArt.CLIPS[1])
	if body_type=="skeleton":motion_values.append("Reanimate")
	motion_picker.clear()
	for action:String in motion_values:
		motion_picker.add_item(CenserSwingArt.label(action) if action in CenserSwingArt.CLIPS else AngelArt.label(action) if AngelArt.CLIPS.has(action) else CynIdle.idle_label(action) if CynIdle.IDLE_CLIPS.has(action) else LuteArt.label(action) if LuteArt.CLIPS.has(action) else Devotion.label(action) if Devotion.CLIPS.has(action) else action.replace("Jab","Stab").capitalize())
	if clip not in motion_values:clip="Idle"
	motion_picker.select(motion_values.find(clip))

func _refresh_wardrobe_controls()->void:
	for key in options:
		options[key].select(option_values[key].find(_choice_value(key)))
	for key in male_dye_pickers:
		male_dye_pickers[key].color=model.look[key]
	_refresh_layer_selectors()

func _palette_refresh_list(select_name:="")->void:
	if not is_instance_valid(palette_list):return
	palette_names=EnemyRig.presets(body_type).keys()
	palette_names.sort()
	palette_list.clear()
	palette_list.add_item("Original palette")
	for name in palette_names:palette_list.add_item(str(name))
	palette_list.select(palette_names.find(select_name)+1 if select_name in palette_names else 0)

func _load_palette(index:int)->void:
	var name:String=str(palette_names[index-1]) if index>0 else ""
	var base:=EnemyRig.default_palette(body_type)
	if index>0:base.merge(EnemyRig.presets(body_type).get(name,{}),true)
	enemy_model.look.palette=base
	for key in palette_pickers:
		palette_pickers[key].color=Color(base[key])
	palette_name.text=name
	enemy_model.last=[]

func _remember_enemy_palette()->void:
	if EnemyRig.default_palette(body_type).is_empty() or not is_instance_valid(palette_name) or palette_name.is_queued_for_deletion():return
	enemy_palette_selections[body_type]={"name":palette_name.text,"selected":str(palette_names[palette_list.selected-1]) if palette_list.selected>0 and palette_list.selected<=palette_names.size() else ""}

func _build_enemy_palette()->void:
	for child in enemy_palette.get_children():
		enemy_palette.remove_child(child)
		child.queue_free()
	palette_pickers.clear()
	var colors:=EnemyRig.default_palette(body_type)
	if colors.is_empty():return
	label(enemy_palette,"Palette",20,GOLD)
	for key in colors:
		var slot:=row(enemy_palette,key)
		var picker:=preload("res://pointed_color_picker.gd").new()
		picker.custom_minimum_size.x=92
		picker.edit_alpha=false
		picker.color=Color(enemy_model.look.palette.get(key,colors[key]))
		picker.color_changed.connect(func(c:Color):enemy_model.look.palette[key]=c.to_html(false);enemy_model.last=[])
		slot.add_child(picker)
		palette_pickers[key]=picker
	var box:=row(enemy_palette,"Palette")
	palette_list=OptionButton.new()
	palette_list.fit_to_longest_item=false
	palette_list.custom_minimum_size.x=190
	box.add_child(palette_list)
	palette_list.item_selected.connect(_load_palette)
	var name_row:=row(enemy_palette,"Name")
	palette_name=LineEdit.new()
	palette_name.max_length=64
	palette_name.custom_minimum_size.x=200
	palette_name.placeholder_text="Palette name"
	name_row.add_child(palette_name)
	button(enemy_palette,"Save palette",func():
		if EnemyRig.save_palette(body_type,palette_name.text,enemy_model.look.palette):_palette_refresh_list(palette_name.text.strip_edges())
	)
	var saved:Dictionary=enemy_palette_selections.get(body_type,{})
	palette_name.text=str(saved.get("name",""))
	_palette_refresh_list(str(saved.get("selected","")))

func _select_species(index:int)->void:
	var family:String=entity_values[index]
	_set_body_type(str(selected_variants.get(family,family)))

func _refresh_variants()->void:
	var choices:=EnemyRig.variants(body_type)
	variant_values=choices.keys()
	variant_picker.clear()
	for id in variant_values:variant_picker.add_item(choices[id])
	variant_row.visible=variant_values.size()>1
	if variant_row.visible:variant_picker.select(variant_values.find(body_type))

func _refresh_angel_appearance()->void:
	var angel:=body_type=="angel"
	for key in ["hair","beard"]:
		options[key].get_parent().visible=not angel
	for key in ["hair_color","beard_color"]:
		male_dye_pickers[key].get_parent().visible=not angel
	angel_hair_row.visible=angel
	angel_color_row.visible=angel
	angel_state_row.visible=angel
	if angel:
		model.look.aetherial=Aetherial.State.LIGHT if model.look.get("aetherial",0)==Aetherial.State.LIGHT else Aetherial.State.NORMAL
		angel_state_picker.select(model.look.aetherial)
	if angel:
		model.look.hair=true
		model.look.very_long_hair=true
		model.look.beard=false
		var valid:Array=AngelArt.HAIR_SWATCHES.map(func(value):return Color(value))
		if model.look.get("hair_color") not in valid:model.look.hair_color=valid[0]
		for i in angel_color_buttons.size():angel_color_buttons[i].set_pressed_no_signal(model.look.hair_color==valid[i])


func _set_body_type(value:String)->void:
	if not EnemyRig.species(value) in entity_values:value="male"
	if _wardrobe_type(body_type):wardrobe_looks[body_type]=PreviewAppearance.copy_look(model.look)
	elif is_enemy_sheet():
		enemy_looks[body_type]=enemy_model.look.duplicate(true)
		_remember_enemy_palette()
	body_type=value
	for selector in layer_selectors.values():selector.popup.hide()
	var female:=body_type=="female"
	var elderly:=body_type=="elderly"
	var male:=_wardrobe_type(body_type)
	if male and wardrobe_entity!=body_type:
		if not wardrobe_looks.has(body_type):
			var picked:Dictionary=Rig.DEFAULT.duplicate(true) if body_type in ["cynocephalus","skeleton","angel"] else Bandits.roll(61920,1).look.duplicate(true)
			if body_type=="cynocephalus":
				picked.merge({"cynocephalus":true,"skin":2,"head":"","hood":"","coif_layer":"","tunic":true,"chest":"","right_arm":"sword","left_arm":"shield"},true)
			if body_type=="angel":
				picked.merge({"angel":true,"skin":0,"hair":true,"very_long_hair":true,"hair_color":Color(AngelArt.HAIR_SWATCHES[0]),"beard":false,"head":"","hood":"","coif_layer":"","tunic":false,"cloth":Color("68735b"),"chest":"","right_arm":"","left_arm":"","wing_open":false},true)
			if body_type=="skeleton":
				picked.merge({"skeleton":true,"hair":false,"beard":false,"head":"","hood":"","coif_layer":"","tunic":false,"chest":"","right_arm":"","left_arm":""},true)
			wardrobe_looks[body_type]=picked
		model.look=PreviewAppearance.copy_look(wardrobe_looks[body_type])
		wardrobe_entity=body_type
	if male:
		strip_preview_accessories()
		model.look.get_or_add("decorative_hat_color",Gear.DEFAULT_DECORATIVE_HAT_COLOR)
		model.look.get_or_add("bascinet_finish",Rig.BascinetArt.selected_finish(model.look))
		model.look.cynocephalus=body_type=="cynocephalus"
		model.look.skeleton=body_type=="skeleton"
		model.look.angel=body_type=="angel"
		model.look.wing_open=false
		_refresh_angel_appearance()
		_refresh_wardrobe_controls()
	var species:=EnemyRig.species(body_type)
	body_picker.select(entity_values.find(species))
	if is_enemy_sheet():selected_variants[species]=body_type
	_refresh_variants()
	horse_figure.visible=body_type=="horse"
	leper_figure.visible=body_type=="leper"
	if body_type=="leper":
		if leper_model==null:
			leper_model=LeperRig.new()
			leper_model.look=leper_look
		_refresh_leper_controls()
	male_figure.visible=male and body_type not in ["cynocephalus","skeleton"]
	female_figure.visible=female
	elderly_figure.visible=elderly
	male_clothes.visible=male
	female_clothes.visible=female
	elderly_clothes.visible=elderly
	layer_selectors["male_head"].visible=body_type!="cynocephalus"
	options.raise.get_parent().visible=male
	enemy_palette.visible=is_enemy_sheet()
	if is_enemy_sheet():
		if enemy_model.look.entity!=body_type or enemy_model.look.palette.is_empty():enemy_model.select_entity(body_type)
		if enemy_looks.has(body_type):enemy_model.look=enemy_looks[body_type].duplicate(true)
		_build_enemy_palette()
	enemy_state_row.visible=body_type=="penitent"
	if enemy_state_row.visible:
		enemy_state_picker.select(enemy_state_picker.get_item_index(enemy_model.aetherial_state()))
	if preview_stage!=null:
		var stage_bounds:=enemy_model.extent if is_enemy_sheet() else Rect2i()
		if body_type=="giant_toad":stage_bounds=stage_bounds.merge(ToadTongue.preview_ribbon_bounds())
		var preview_pitch:=2. if body_type=="dog_chieftain" else 4.
		preview_stage.custom_minimum_size=Vector2(500 if body_type=="angel" else 440,maxf(442.,stage_bounds.size.y*preview_pitch+16.))
		# Wide angel wings use the same native pixel pitch, with more room.
		position.x=10. if body_type=="angel" else 42.
		size.x=1260. if body_type=="angel" else 1196.
	clip="Walk"
	clock=0.
	_refresh_motions()
	active_preview_model().set("last",[])


func _refresh_leper_controls()->void:
	variant_row.hide() # exact resident types have their own selector and anatomical side.
	var index:=LeperRig.variant_index(leper_look.variant)
	leper_type_picker.select(index)
	leper_side_row.visible=index<6
	leper_side_picker.select(0 if int(leper_look.missing_side)<0 else 1)

# Tuning retains only plain detached state while the panel and preview
# textures are freed. This never updates the original inventory or slot.
func detached_setup()->Dictionary:
	if is_enemy_sheet():_remember_enemy_palette()
	strip_preview_accessories()
	for id in wardrobe_looks:PreviewAppearance.strip_look(wardrobe_looks[id])
	return {"body_type":body_type,"model_look":model.look.duplicate(true),
		"lantern_lit":model.lantern_lit,
		"wardrobe_entity":wardrobe_entity,"wardrobe_looks":wardrobe_looks.duplicate(true),
		"female_look":PreviewAppearance.copy_look(female_model.look),"elderly_look":PreviewAppearance.copy_look(elderly_model.look),
		"horse_look":PreviewAppearance.copy_look(horse_model.look),"leper_look":leper_look.duplicate(true),
		"enemy_look":enemy_model.look.duplicate(true),"enemy_looks":enemy_looks.duplicate(true),
		"selected_variants":selected_variants.duplicate(true),"enemy_palette_selections":enemy_palette_selections.duplicate(true),
		"clip":clip,"heading":heading,"clock":clock,"flame_clock":flame_clock,"playing":playing,"turning":turning,"rotation_time":rotation_time}

func restore_detached_setup(setup:Dictionary)->void:
	reopened_setup=setup.duplicate(true)
	if setup.is_empty():return
	# Applied before entering the tree so every actual control is built
	# from the restored value, including secondary layer dye chips.
	body_type=setup.body_type
	model.look=PreviewAppearance.copy_look(setup.model_look)
	model.look.get_or_add("decorative_hat_color",Gear.DEFAULT_DECORATIVE_HAT_COLOR)
	model.lantern_mounted=false
	model.lantern_lit=setup.lantern_lit
	wardrobe_entity=setup.wardrobe_entity
	wardrobe_looks=setup.wardrobe_looks.duplicate(true)
	for id in wardrobe_looks:PreviewAppearance.strip_look(wardrobe_looks[id])
	female_model.look=PreviewAppearance.copy_look(setup.female_look)
	female_model.look.get_or_add("decorative_hat_color",Gear.DEFAULT_DECORATIVE_HAT_COLOR)
	elderly_model.look.merge(PreviewAppearance.copy_look(setup.elderly_look),true)
	horse_model.look.merge(PreviewAppearance.copy_look(setup.horse_look),true)
	leper_look=setup.leper_look.duplicate(true)
	enemy_model.look=setup.enemy_look.duplicate(true)
	enemy_looks=setup.enemy_looks.duplicate(true)
	selected_variants=setup.selected_variants.duplicate(true)
	enemy_palette_selections=setup.enemy_palette_selections.duplicate(true)
	heading=setup.heading
	playing=setup.playing
	turning=setup.turning
	flame_clock=setup.flame_clock
	rotation_time=setup.rotation_time

func _ready() -> void:
	model.look.get_or_add("bascinet_finish",Rig.BascinetArt.selected_finish(model.look))
	elderly_model.look.get_or_add("bascinet_finish",Rig.BascinetArt.selected_finish(elderly_model.look))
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
	label(left,"Figure",20,GOLD)
	var body_row:=row(left,"Entity")
	body_picker=OptionButton.new()
	body_picker.custom_minimum_size.x=170
	entity_values=["male","female","elderly","horse","cynocephalus","angel","bandit","skeleton","leper"]+EnemyRig.species_ids().filter(func(id):return id!="skeleton")
	for name in ["Male","Female","Elderly","Horse","Cynocephalus","Angel","Bandit","Skeleton","Leper"]:body_picker.add_item(name)
	for id in EnemyRig.species_ids():
		if id!="skeleton":body_picker.add_item(EnemyRig.species_label(id))
	# Long roster labels belong to the popup, not the fixed-width Studio.
	# Otherwise adding a single species forces the whole panel off-screen.
	body_picker.fit_to_longest_item=false
	body_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	body_picker.custom_minimum_size.x=206
	body_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body_row.add_child(body_picker)
	body_picker.item_selected.connect(_select_species)
	variant_row=row(left,"Variant")
	variant_picker=OptionButton.new()
	variant_picker.fit_to_longest_item=false
	variant_picker.custom_minimum_size.x=206
	variant_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	variant_row.add_child(variant_picker)
	variant_picker.item_selected.connect(func(i:int):
		var previous_clip:=clip
		var previous_clock:=clock
		_set_body_type(variant_values[i])
		if previous_clip in motion_values:
			clip=previous_clip
			motion_picker.select(motion_values.find(clip))
			clock=previous_clock
	)
	enemy_state_row=row(left,"State")
	enemy_state_picker=OptionButton.new()
	enemy_state_picker.name="EnemyAetherialState"
	enemy_state_picker.fit_to_longest_item=false
	enemy_state_picker.custom_minimum_size.x=238
	enemy_state_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	enemy_state_row.add_child(enemy_state_picker)
	enemy_state_picker.add_item("Normal",Aetherial.State.NORMAL)
	enemy_state_picker.add_item("Aetherial (Dark)",Aetherial.State.DARK)
	enemy_state_picker.item_selected.connect(func(i:int):
		if body_type=="penitent":enemy_model.look.aetherial=enemy_state_picker.get_item_id(i)
	)

	leper_figure=VBoxContainer.new()
	left.add_child(leper_figure)
	var type_row:=row(leper_figure,"Type")
	leper_type_picker=OptionButton.new()
	leper_type_picker.fit_to_longest_item=false
	leper_type_picker.custom_minimum_size.x=206
	type_row.add_child(leper_type_picker)
	for name_key:String in LEPER_TYPES:leper_type_picker.add_item(name_key)
	leper_type_picker.item_selected.connect(func(i:int):
		leper_look.variant=i
		_refresh_leper_controls()
	)
	leper_side_row=row(leper_figure,"Missing side")
	leper_side_picker=OptionButton.new()
	leper_side_picker.custom_minimum_size.x=160
	leper_side_row.add_child(leper_side_picker)
	leper_side_picker.add_item("Left")
	leper_side_picker.add_item("Right")
	leper_side_picker.item_selected.connect(func(i:int):leper_look.missing_side=-1 if i==0 else 1)

	male_figure=VBoxContainer.new()
	male_figure.add_theme_constant_override("separation",9)
	left.add_child(male_figure)
	choice(male_figure,"Skin","skin",[0,1,2],["Pale","Tanned","Dark brown"])
	choice(male_figure,"Hair","hair",[false,true,"very_long"],["Shaved","Short","Very long"])
	color_row(male_figure,"Hair color","hair_color",Rig.BASIC_SWATCHES.hair_color)
	choice(male_figure,"Beard","beard",[false,true],["Shaved","Full"])
	color_row(male_figure,"Beard color","beard_color",Rig.BASIC_SWATCHES.beard_color)
	angel_hair_row=row(male_figure,"Hair")
	var fixed_hair:=label(angel_hair_row,"Very long")
	fixed_hair.custom_minimum_size.x=206
	angel_color_row=row(male_figure,"Hair color")
	var angel_group:=ButtonGroup.new()
	for i in AngelArt.HAIR_SWATCHES.size():
		var ink:=Color(AngelArt.HAIR_SWATCHES[i])
		var b:=button(angel_color_row,"",func():
			if body_type=="angel":model.look.hair_color=ink)
		b.toggle_mode=true
		b.button_group=angel_group
		b.tooltip_text=AngelArt.HAIR_NAMES[i]
		b.custom_minimum_size=Vector2(34,30)
		b.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		for state:String in ["normal","hover","pressed","hover_pressed","focus"]:
			var skin:=MenuTheme.pointed_compact(ink,ink.darkened(.25) if state=="normal" else MenuTheme.GOLD)
			skin.set_content_margin_all(0.)
			b.add_theme_stylebox_override(state,skin)
		angel_color_buttons.append(b)
	angel_state_row=row(male_figure,"State")
	angel_state_picker=OptionButton.new()
	angel_state_picker.name="AngelAetherialState"
	angel_state_picker.custom_minimum_size.x=206
	angel_state_row.add_child(angel_state_picker)
	angel_state_picker.add_item("Normal",Aetherial.State.NORMAL)
	angel_state_picker.add_item("Aetherial (Light)",Aetherial.State.LIGHT)
	angel_state_picker.item_selected.connect(func(i:int):
		if body_type=="angel":model.look.aetherial=angel_state_picker.get_item_id(i))
	angel_state_row.hide()
	angel_hair_row.hide()
	angel_color_row.hide()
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
	_female_choice(elderly_figure,"Hair","hairstyle",old_hairstyles.keys(),old_hairstyles.values(),elderly_model)
	color_row(elderly_figure,"Hair color","hair_color",ElderlyRig.HAIR_SWATCHES,elderly_model)
	_female_choice(elderly_figure,"Beard","beard_length",["none","short","medium","long"],["None","Short","Medium","Long"],elderly_model)
	horse_figure=VBoxContainer.new()
	left.add_child(horse_figure)
	var coat_row:=row(horse_figure,"Coat color")
	coat_picker=OptionButton.new()
	coat_picker.custom_minimum_size.x=170
	for i in HorseRig.Art.COATS.size():
		var swatch:=Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
		swatch.fill(HorseRig.Art.COAT_SWATCHES[i])
		coat_picker.add_icon_item(ImageTexture.create_from_image(swatch),HorseRig.Art.COAT_NAMES[i])
	coat_picker.select(HorseRig.Art.COATS.find(horse_model.look.coat))
	coat_picker.item_selected.connect(func(i:int):horse_model.look.coat=HorseRig.Art.COATS[i])
	coat_row.add_child(coat_picker)
	if reopened_setup.is_empty() and not str(model.look.get("crest","")).is_empty():
		horse_model.look.crest=model.look.crest
		elderly_model.look.crest=model.look.crest
	var cap_row:=row(horse_figure,"Caparison")
	cap_row.add_theme_constant_override("separation",10)
	var cap_picker:=OptionButton.new();cap_picker.name="HorseCaparison";cap_picker.custom_minimum_size.x=170
	var cap_ids:=["","horse_caparison","heraldic_caparison"]
	for words in ["None","Plain caparison","Heraldic caparison"]:cap_picker.add_item(words)
	cap_picker.select(maxi(0,cap_ids.find(horse_model.look.caparison)))
	cap_picker.item_selected.connect(func(i:int):horse_model.look.caparison=cap_ids[i])
	cap_row.add_child(cap_picker)
	var dye_row:=row(horse_figure,"Cloth dye")
	var dye_picker:=OptionButton.new();dye_picker.name="HorseCaparisonDye";dye_picker.custom_minimum_size.x=170
	for i in HorseRig.Art.GearArt.Natural.SWATCHES.size():
		var swatch:=Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
		swatch.fill(Color(HorseRig.Art.GearArt.Natural.SWATCHES[i]))
		dye_picker.add_icon_item(ImageTexture.create_from_image(swatch),HorseRig.Art.GearArt.Natural.NAMES[i])
		if swatch.get_pixel(0,0)==horse_model.look.horse_caparison_color:dye_picker.select(i)
	dye_picker.item_selected.connect(func(i:int):horse_model.look.horse_caparison_color=Color(HorseRig.Art.GearArt.Natural.SWATCHES[i]))
	dye_row.add_child(dye_picker)
	dye_row.visible=horse_model.look.caparison=="horse_caparison"
	cap_picker.item_selected.connect(func(i:int):dye_row.visible=cap_ids[i]=="horse_caparison")
	var armor_row:=row(horse_figure,"Barding")
	var armor_picker:=CheckBox.new();armor_picker.name="HorseBarding";armor_picker.text="Barding";armor_picker.button_pressed=horse_model.look.armor=="horse_armor"
	armor_picker.toggled.connect(func(on:bool):horse_model.look.armor="horse_armor" if on else "")
	armor_row.add_child(armor_picker)
	left.add_child(HSeparator.new())
	label(left,"Motion",20,GOLD)
	var clips:=OptionButton.new()
	motion_picker=clips
	_refresh_motions()
	clips.fit_to_longest_item=false
	clips.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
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
	turn.set_pressed_no_signal(turning)
	var pause:=button(playbar,"Pause" if playing else "Play",func():
		if not playing and clip=="Fall" and is_instance_valid(scrub) and clock>=scrub.max_value:clock=0.
		playing=not playing)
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
	angel_light=TextureRect.new()
	angel_light.mouse_filter=Control.MOUSE_FILTER_IGNORE
	angel_light.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	angel_light.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	angel_light.hide()
	stage.add_child(angel_light)
	stage.add_child(image)
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	image.texture=ImageTexture.create_from_image(model.fine_pixels())
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.size=image.texture.get_size()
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
	enemy_palette=VBoxContainer.new()
	enemy_palette.add_theme_constant_override("separation",9)
	right.add_child(enemy_palette)
	female_clothes=VBoxContainer.new()
	female_clothes.add_theme_constant_override("separation",9)
	right.add_child(female_clothes)
	label(female_clothes,"Clothing",20,GOLD)
	var fbody=_layer_selector(female_clothes,"female_body","Body",female_model)
	fbody.add_group("garment",["medieval_dress","fine_dress","nun_habit"],["Medieval dress","Fine dress","Nun habit"],"",false)
	fbody.aliases["garment"]=["nun_habit_black","nun_habit_brown","nun_habit_white"]
	fbody.add_palette("habit_color",Gear.HABIT_COLORS,["Black","Brown","White"],Gear.HABIT_DYES,"nun_habit")
	fbody.add_dye(self,"Dress dye","cloth",FemaleRig.DRESS_SWATCHES)
	fbody.add_group("apron",[false,true],["None","White apron"],false)
	fbody.add_group("cape",["","cape","cloak_down","cloak_up"],["None","Cape","Cloak (hood down)","Cloak (hood up)"],"")
	fbody.add_dye(self,"Cape dye","cape_color",Rig.BASIC_SWATCHES.cape_color)
	fbody.add_dye(self,"Cloak dye","cloak_color",Rig.BASIC_SWATCHES.cloak_color)
	var fhead=_layer_selector(female_clothes,"female_head","Head",female_model)

	fhead.add_group("hood",["","hood_up","hood_down"],["None","Raised cowl","Lowered cowl"],"")
	fhead.add_dye(self,"Cowl dye","hood_color",Rig.BASIC_SWATCHES.hood_color)
	fhead.add_group("veil",[false,true],["None","Veil"],false)
	fhead.add_dye(self,"Veil dye","veil_color",FemaleRig.VEIL_SWATCHES)
	fhead.add_group("headwear",["","hennin","embroidered_cap","beekeeper_hat"]+Gear.DECORATIVE_HATS,["None","Hennin","Embroidered cap","Beekeeper's Hat"]+_gear_names(Gear.DECORATIVE_HATS),"")
	fhead.add_dye(self,"Headwear dye","headwear_color",FemaleRig.VEIL_SWATCHES)
	fhead.add_dye(self,"Hat dye","decorative_hat_color",preload("res://natural_cloth.gd").SWATCHES)
	female_clothes.move_child(fhead,1)
	elderly_clothes=VBoxContainer.new()
	elderly_clothes.add_theme_constant_override("separation",9)
	right.add_child(elderly_clothes)
	label(elderly_clothes,"Clothing",20,GOLD)
	var ehead=_layer_selector(elderly_clothes,"elderly_head","Head",elderly_model)
	ehead.add_group("hood",ElderlyRig.Headwear.BASES,_gear_names(ElderlyRig.Headwear.BASES),"")
	ehead.add_dye(self,"Cowl dye","hood_color",Rig.BASIC_SWATCHES.hood_color)
	ehead.add_group("coif_layer",["","coif"],["None","Mail coif"],"")
	var elder_outer:Array=ElderlyRig.Headwear.OUTER
	ehead.add_group("head",elder_outer,_gear_names(elder_outer),"")
	ehead.add_dye(self,"Bascinet finish","bascinet_finish",Rig.BASIC_SWATCHES.steel)
	ehead.add_group("veil",[false,true],["None","Veil"],false)
	ehead.add_dye(self,"Veil dye","veil_color",FemaleRig.VEIL_SWATCHES)
	ehead.add_group("headwear",ElderlyRig.Headwear.CROWNS,["None","Hennin","Embroidered cap"],"")
	ehead.add_dye(self,"Headwear dye","headwear_color",FemaleRig.VEIL_SWATCHES)
	ehead.add_dye(self,"Hat dye","decorative_hat_color",preload("res://natural_cloth.gd").SWATCHES)
	var ebody=_layer_selector(elderly_clothes,"elderly_body","Body",elderly_model)
	ebody.add_group("garment",["coat","bishop_vestments"],["Coat",Gear.ITEMS.bishop_vestments.label],"coat")
	ebody.add_dye(self,"Coat dye","cloth",ElderlyRig.CLOTH_SWATCHES)
	_female_choice(elderly_clothes,"Staff","staff",ElderlyRig.STAFF_OPTIONS.keys(),ElderlyRig.STAFF_OPTIONS.values(),elderly_model)
	label(male_clothes,"Clothing and armor",20,GOLD)
	var mhead=_layer_selector(male_clothes,"male_head","Head",model)

	var head_base=["","hood_up","hood_down","cap"]
	mhead.add_group("hood",head_base,_gear_names(head_base),"")
	mhead.add_dye(self,"Cowl dye","hood_color",Rig.BASIC_SWATCHES.hood_color)
	mhead.add_group("coif_layer",["","coif"],["None","Mail coif"],"")
	var head_outer=["","helmet","nasal","reinforced_helm","mitre","beekeeper_hat"]+Gear.BASCINETS+Gear.DECORATIVE_HATS
	mhead.add_group("head",head_outer,_gear_names(head_outer),"")
	mhead.add_dye(self,"Bascinet finish","bascinet_finish",Rig.BASIC_SWATCHES.steel)
	mhead.add_dye(self,"Hat dye","decorative_hat_color",preload("res://natural_cloth.gd").SWATCHES)
	var mbody=_layer_selector(male_clothes,"male_body","Body",model)
	var garments:Array=Gear.GARMENTS.duplicate()
	mbody.add_group("garment",["","tunic"]+garments,["Loincloth","Tunic and boots"]+garments.map(func(id):return Gear.ITEMS[id].label),"")
	mbody.aliases["garment"]=Gear.LEGACY_GARMENTS
	mbody.add_palette("habit_color",Gear.HABIT_COLORS,["Black","Brown","White"],Gear.HABIT_DYES,"habit")
	mbody.add_dye(self,"Tunic dye","cloth",Rig.BASIC_SWATCHES.cloth)
	mbody.add_group("padding_layer",["","gambeson"],["None","Gambeson"],"")
	mbody.add_dye(self,"Gambeson dye","padding",Rig.BASIC_SWATCHES.padding)
	mbody.add_group("mail_layer",["","mail"],["None","Chainmail"],"")
	var plate=["","chestplate","reinforced_cuirass"]
	mbody.add_group("chest",plate,_gear_names(plate),"")
	mbody.add_dye(self,"Plate dye","steel",Rig.BASIC_SWATCHES.steel)
	mbody.add_group("surcoat_type",["","plain_surcoat","simple_surcoat","surcoat"],["None","Plain surcoat","Heraldic surcoat (simple)","Heraldic surcoat (detailed)"],"")
	# Preserve the old programmatic on/off key without a second visible
	# checkbox group; all three real item types are mutually exclusive.
	mbody.groups["surcoat"]={"values":[false,true],"empty":false,"allow_empty":true}
	mbody.add_group("cape",["","cape","heraldic_cape","cloak_down","cloak_up"],["None","Cape","Heraldic cape","Cloak (hood down)","Cloak (hood up)"],"")
	mbody.add_dye(self,"Cape dye","cape_color",Rig.BASIC_SWATCHES.cape_color)
	mbody.add_dye(self,"Cloak dye","cloak_color",Rig.BASIC_SWATCHES.cloak_color)
	var house: String=Rig.Heraldry.HOUSES.get(model.look.crest,"Custom" if model.look.crest!="" else "Unmarked")
	label(male_clothes,"Arms    /    "+house,17,GOLD)
	male_clothes.add_child(HSeparator.new())
	label(male_clothes,"Hands",20,GOLD)
	choice(male_clothes,"Right","right_arm",Gear.HANDS)
	choice(male_clothes,"Left","left_arm",Gear.HANDS)

	_set_body_type(body_type)
	if not reopened_setup.is_empty():
		# Entity setup must pick its native motion list first.
		clip=str(reopened_setup.clip) if reopened_setup.clip in motion_values else "Idle"
		clock=float(reopened_setup.clock)
		motion_picker.select(motion_values.find(clip))
		reopened_setup={}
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
	var enemy_anchor:=Vector2(ToadTongue.PREVIEW_ANCHOR) if body_type=="giant_toad" and clip=="Strike" else enemy_model.display_anchor()
	var aim_origin:=image.position+(enemy_anchor*image.scale-Vector2(0.,15.*image.scale.y) if is_enemy_sheet() else Vector2(HorseRig.ANCHOR)*image.scale-Vector2(0.,15.*image.scale.y) if body_type=="horse" else Vector2(LeperRig.ANCHOR)*image.scale-Vector2(0.,15.*image.scale.y) if body_type=="leper" else Vector2(Rig.ANCHOR)*2.*image.scale-Vector2(0.,30.*image.scale.y))
	var offset:Vector2=event.position-aim_origin
	if offset.length_squared()<9.: return
	mouse_aim_active=true
	heading=posmod(roundi(offset.angle()*8./TAU),8)
	direction.select(heading)
	rotation_time=0.

var censer_preview:=preload("res://censer_smoke.gd").new()

func _process(dt: float) -> void:
	# A restored or programmatically seeded preview cannot draw accessories.
	if _wardrobe_type(body_type):strip_preview_accessories()
	if playing: flame_clock+=dt
	var count: int=CenserSwingArt.FRAMES if clip in CenserSwingArt.CLIPS else AngelArt.CLIPS[clip] if body_type=="angel" and AngelArt.CLIPS.has(clip) else CynIdle.IDLE_CLIPS[clip] if body_type=="cynocephalus" and CynIdle.IDLE_CLIPS.has(clip) else LuteArt.CLIPS[clip] if LuteArt.CLIPS.has(clip) else Devotion.CLIPS[clip] if Devotion.CLIPS.has(clip) else 14 if body_type=="skeleton" and clip=="Reanimate" else enemy_model.motions()[clip] if is_enemy_sheet() else HorseRig.MOTIONS[clip] if body_type=="horse" else LeperRig.MOTIONS[clip] if body_type=="leper" else ElderlyRig.MOTIONS[clip] if body_type=="elderly" else FemaleRig.MOTIONS[clip] if body_type=="female" else (8 if clip in Rig.THROW_CLIPS else Rig.REST_CLIPS[clip] if clip in Rig.REST_CLIPS else Rig.CLIPS[clip])
	if clip=="Fall" and body_type in ["male","bandit","cynocephalus","angel"]:count=HumanDeathMotion.FRAMES
	if body_type=="skeleton" and clip=="Reanimate" and playing:clock=fposmod(clock+dt*10.,count)
	elif body_type=="dog_chieftain" and playing and clip in ["Smash","Stab","Dash"]:
		var age:=Chief.preview_age(clip,clock/float(count))
		clock=Chief.preview_phase(clip,fposmod(age+dt,Chief.preview_duration(clip)))*float(count)
	elif is_enemy_sheet() and playing:clock=minf(clock+dt*enemy_model.fps(clip),count-1.) if clip=="Fall" else fposmod(clock+dt*enemy_model.fps(clip),count)
	elif body_type=="horse" and clip=="Fall" and playing:clock=minf(clock+dt*8.,count-1.)
	elif playing and clip=="Fall" and body_type!="skeleton":clock=preload("res://death_presentation.gd").preview_clock(clock,dt)
	elif body_type=="horse" and playing:clock=fposmod(clock+dt*(float(HorseRig.Art.ACTION_FPS[clip]) if HorseRig.Art.ACTION_FPS.has(clip) else 2. if clip=="Idle" else 2.4 if clip=="Graze" else 6. if clip=="Walk" else 12.),count)
	elif body_type=="leper" and playing:clock=fposmod(clock+dt*(1.7 if clip=="Idle" else (6. if int(leper_look.variant) in [3,4,5] else 4.5)),count)
	elif playing and body_type=="angel" and AngelArt.CLIPS.has(clip):
		clock=fposmod(clock+dt*AngelArt.fps(clip),count) if clip=="WingFlap" else minf(clock+dt*AngelArt.fps(clip),count-1.)
	elif playing and body_type=="cynocephalus" and CynIdle.IDLE_CLIPS.has(clip):clock=fposmod(clock+dt*CynIdle.idle_fps(clip),count)
	elif playing and clip in CenserSwingArt.CLIPS:clock=fposmod(clock+dt*CenserSwingArt.FPS,count)
	elif playing and LuteArt.CLIPS.has(clip):clock=fposmod(clock+dt*LuteArt.FPS,count)
	elif playing and Devotion.CLIPS.has(clip):clock=fposmod(clock+dt*Devotion.FPS,count)
	elif playing: clock=minf(clock+dt*10.,count-1.) if clip in Rig.REST_CLIPS else fposmod(clock+dt*(8. if body_type=="elderly" and clip=="Walk" else 3. if body_type=="elderly" or body_type=="female" and clip=="Idle" else 10. if count<12 else 18.),count)
	if turning and not mouse_aim_active:
		rotation_time+=dt
		if rotation_time>=.7:
			rotation_time=0.
			heading=(heading+1)%8
			direction.select(heading)
	var frame:=clampi(int(clock),0,count-1)
	if not _wardrobe_type(body_type):censer_preview.clear()
	# One native pixel pitch for all tools, body types and motions. A long
	# polearm must never rescale the figure or clip its tip in the preview.
	var zoom := 2 if body_type=="dog_chieftain" else 4 # integer preview camera, not asset resolution
	var ghost_state:int=int(model.look.get("aetherial",0)) if body_type=="angel" else Aetherial.State.NORMAL
	angel_light.visible=body_type=="angel" and not Aetherial.active(ghost_state)
	if angel_light.visible:
		if angel_light.texture==null:angel_light.texture=AngelLight.studio_texture()
		angel_light.modulate=Color(1.,1.,1.,AngelLight.STUDIO_OPACITY)
		var field:=AngelLight.studio_bounds(preview_stage.size,float(zoom))
		angel_light.position=field.position
		if clip=="Fall":
			var physical:=HumanDeathMotion.pose(frame,"angel")
			var facing_vector:=Vector2.from_angle(heading*TAU/8.)
			var shift:=HumanDeathMotion.projected(physical.torso,facing_vector)-Vector2(0.,-30.)
			angel_light.position+=shift*zoom
		angel_light.size=field.size
	if death_blood_display!=null:death_blood_display.visible=false
	if not is_enemy_sheet():
		preview_stage.custom_minimum_size=Vector2(500 if body_type=="angel" else 440,442)
		image.scale=Vector2.ONE*zoom*.5
		image.position=Vector2(preview_stage.size.x*.5,352. if body_type=="angel" else 221+zoom*15)-Vector2(Rig.ANCHOR)*zoom
	scrub.max_value=count-1
	scrub.set_value_no_signal(frame)
	if is_enemy_sheet():
		var changed:=enemy_model.render(clip,frame,heading,flame_clock)
		image.scale=Vector2.ONE*zoom
		var bounds:Rect2i=enemy_model.display_bounds()
		if body_type=="giant_toad":bounds=bounds.merge(ToadTongue.preview_ribbon_bounds())
		# Oversized native creatures (e.g. Basilisk) need more stage, never
		# smaller texels. Preserve the same pitch and fixed foot over all poses.
		preview_stage.custom_minimum_size=Vector2(maxf(440.,bounds.size.x*zoom+16.) if body_type=="dog_chieftain" else 440.,maxf(442.,bounds.size.y*zoom+16.))
		var min_foot:=float(-bounds.position.y*zoom+8)
		var max_foot:=float(preview_stage.size.y-bounds.end.y*zoom-8)
		var safe_foot:=clampf(281.,minf(min_foot,max_foot),maxf(min_foot,max_foot))
		image.position=Vector2(preview_stage.size.x*.5,safe_foot)-enemy_model.display_anchor()*zoom
		if body_type=="giant_toad" and clip=="Strike":
			image.position=Vector2(preview_stage.size.x*.5,safe_foot)-Vector2(ToadTongue.PREVIEW_ANCHOR)*zoom
			if changed:
				var base:=Color(EnemyRig.default_palette("giant_toad").Underside)
				var tint:=Color.from_string(str(enemy_model.look.palette.get("Underside",base.to_html(false))),base)
				var recolor:=func(c:Color)->Color:return EnemyRig.shifted(c,base,tint) if tint!=base else c
				_update_preview_image(ToadTongue.preview_sprite(enemy_model.fine_pixels(),enemy_model.anchor,frame,heading,recolor))
		else:
			# The original Normal palette samples an AtlasTexture on the GPU
			# directly; palette and spectral edits share one native upload.
			var shown:=enemy_model.display_texture()
			if image.texture!=shown:image.texture=shown
			image.size=Vector2(shown.get_size())
	elif body_type=="horse":
		# Horse atlas has native 2-world-unit pixels rather than the
		# Wardrobe's double-density crest page. Match the same visible pitch.
		image.scale=Vector2.ONE*zoom
		image.position=Vector2(220,221+zoom*15)-Vector2(HorseRig.ANCHOR)*zoom
		if horse_model.render(clip,frame,heading,flame_clock):_update_preview_image(horse_model.fine_pixels())
	elif body_type=="leper":
		image.scale=Vector2.ONE*zoom
		image.position=Vector2(220,221+zoom*15)-Vector2(LeperRig.ANCHOR)*zoom
		leper_model.render(clip,frame,heading,flame_clock)
		if clip=="Fall":_update_death_blood(leper_model,zoom)
		# The settlement resident uses the same native 2-world-unit
		# pigment and material sheet, not a rescaled wardrobe body.
		if image.texture!=leper_model.art:image.texture=leper_model.art
		image.size=Vector2(leper_model.art.get_size())
	elif not _wardrobe_type(body_type):
		var preview=active_preview_model()
		if preview.render(clip,frame,heading,flame_clock):
			_update_preview_image(preview.fine_pixels())
		if clip=="Fall":_update_death_blood(preview,zoom)
	else:
		var changed:bool=model.render(clip,frame,heading,flame_clock)
		if clip=="Fall" and body_type!="skeleton" and not Aetherial.active(ghost_state):_update_death_blood(model,zoom)
		if not changed and preview_aetherial==ghost_state and model.censer_cores.is_empty() and not censer_preview.has_live():
			frame_label.text="%s     /     %s     /     %02d of %02d" % [COMPASS[heading],AngelArt.label(clip) if body_type=="angel" and AngelArt.CLIPS.has(clip) else clip,frame+1,count]
			return
		preview_aetherial=ghost_state
		var actor:=Aetherial.wardrobe_pixels(model,ghost_state) if Aetherial.active(ghost_state) else AngelLight.lit_wardrobe_pixels(model) if body_type=="angel" else model.fine_pixels()
		if model.j.cut and model.primary in Rig.WEAPONS:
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
			censer_preview.composite_preview(trail,flame_clock,model)
			_update_preview_image(trail)
		else:
			censer_preview.composite_preview(actor,flame_clock,model)
			_update_preview_image(actor)
	frame_label.text="%s     /     %s     /     %02d of %02d" % [COMPASS[heading],AngelArt.label(clip) if body_type=="angel" and AngelArt.CLIPS.has(clip) else CynIdle.idle_label(clip) if body_type=="cynocephalus" and CynIdle.IDLE_CLIPS.has(clip) else clip,frame+1,count]

func _update_death_blood(rig,zoom:float)->void:
	var profile:String=body_type
	if profile=="bandit":profile="cynocephalus" if rig.look.get("cynocephalus",false) else "male"
	if profile not in ["male","female","elderly","cynocephalus","angel","leper"]:return
	var particles:=HumanDeathMotion.blood_particles(HumanDeathMotion.age_for_frame(clock),heading,profile,LeperRig.variant_index(rig.look.get("variant",0)),int(rig.look.get("missing_side",-1)))
	if particles.is_empty():return
	if death_blood_display==null:
		death_blood_display=TextureRect.new()
		death_blood_display.mouse_filter=Control.MOUSE_FILTER_IGNORE
		death_blood_display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		death_blood_display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.get_parent().add_child(death_blood_display)
		death_blood_pixels=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
		death_blood_display.texture=ImageTexture.create_from_image(death_blood_pixels)
	death_blood_pixels.fill(Color.TRANSPARENT)
	for particle:Dictionary in particles:
		var at:=Vector2i(rig.ANCHOR)+Vector2i(particle.at)
		for dy:int in int(particle.size):
			for dx:int in int(particle.size):
				var q:=at+Vector2i(dx,dy)
				if not Rect2i(Vector2i.ZERO,death_blood_pixels.get_size()).has_point(q):continue
				if particle.behind and rig.pixels.get_pixelv(q).a>0.:continue
				death_blood_pixels.set_pixelv(q,particle.color)
	death_blood_display.texture.update(death_blood_pixels)
	death_blood_display.position=image.position
	death_blood_display.scale=Vector2.ONE*zoom
	death_blood_display.size=Vector2(death_blood_pixels.get_size())
	death_blood_display.visible=true

func _update_preview_image(pixels:Image)->void:
	if not image.texture is ImageTexture or image.texture.get_size()!=Vector2(pixels.get_size()):image.texture=ImageTexture.create_from_image(pixels)
	else:image.texture.update(pixels)
	# The horse page is native size while Wardrobe stores a 2x page.
	# A stale TextureRect minimum size scales and clips the new texture.
	image.size=Vector2(pixels.get_size())
