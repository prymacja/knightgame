extends CanvasLayer

const OPTIONS := [
	["move_speed","Movement speed",.5,2.,.05,1.2],
	["attack_speed","Attack speed",.5,2.,.05,1.4],
	["jump_speed","Jump speed",.5,2.,.05,1.15],
	["jump_distance","Jump distance",.6,1.6,.05,.85],
	["jump_cost","Jump stamina cost",5.,60.,1.,20.],
	["slash_step","Slash step",0.,2.,.05,.2],
	["enemy_speed","Movement speed",.35,2.5,.05,1.],
	["enemy_attack","Attack speed",.4,2.,.05,1.],
	["enemy_recovery","Recovery time",.25,2.5,.05,1.],
	["slash_push","Slash knockback",0.,2.,.05,1.],
	["stab_push","Stab knockback",0.,2.,.05,1.25],
	["distance","Camera distance",0.,100.,1.,40.],
	["wear","Wear",0.,2.,.05,1.],
	["saturation","Saturation",0.,2.,.05,1.],
	["brightness","Brightness",.1,2.5,.05,1.],
	["dithering","Dithering strength",0.,2.,.05,1.],
	["attack_linger_frames","Attack pose linger",0.,30.,1.,6.]
]
const WHITE := Color("eee5ce")
const MUTED := Color("c2baaa")
const GOLD := Color("d2ac70")
var game
var values := {}
var sliders := {}
var status: Label
var god: Button
var path := ProjectSettings.globalize_path("res://").path_join("../combat-tuning.json").simplify_path()

func _label(words: String,x:int,y:int,size:int,color:Color=WHITE) -> Label:
	var item := Label.new()
	item.text=words
	item.position=Vector2(x,y)
	item.add_theme_color_override("font_color",color)
	item.add_theme_font_size_override("font_size",size)
	add_child(item)
	return item

func _box(fill: Color,border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border
	style.set_border_width_all(1)
	return style

func _button(words:String,x:int,y:int,w:int,action:Callable,active:=false) -> Button:
	var b := Button.new()
	b.text=words
	b.position=Vector2(x,y)
	b.size=Vector2(w,33)
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",WHITE)
	b.add_theme_stylebox_override("normal",_box(Color("634424") if active else Color("222323"),GOLD if active else Color("615748")))
	b.add_theme_stylebox_override("hover",_box(Color("55432c"),GOLD))
	b.add_theme_stylebox_override("pressed",_box(Color("70532e"),GOLD))
	b.add_theme_stylebox_override("hover_pressed",_box(Color("846039"),GOLD))
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(action)
	add_child(b)
	return b

func _ready() -> void:
	visible=false
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	if not data is Dictionary:
		data={}
	var panel := Panel.new()
	panel.position=Vector2(208,54)
	panel.size=Vector2(864,612)
	panel.add_theme_stylebox_override("panel",_box(Color("111314fa"),Color("786444")))
	add_child(panel)
	_label("Paused",244,73,27)
	_label("Debug menu",934,83,15,GOLD)
	_label("Player",245,126,17,GOLD)
	_label("Enemies",656,126,17,GOLD)
	status=_label("Mouse wheel to zoom. Save to keep your settings.",245,533,14,MUTED)
	for i in OPTIONS.size():
		var entry: Array=OPTIONS[i]
		var key:String=entry[0]
		var x := 245 if i<6 or key=="distance" else 656
		var y := 413 if key=="distance" else 204+33*i if i<6 else 204+39*(i-6)
		y-=42
		if key=="attack_linger_frames":
			x=245
			y=508
		elif i>=12:
			x=245 if i%2==0 else 656
			y=442 if i<14 else 476
		_label(entry[1],x,y,14)
		var value := _label("",x+295,y,14,GOLD)
		value.custom_minimum_size.x=84
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		var slider := HSlider.new()
		slider.position=Vector2(x+144,y)
		slider.size=Vector2(170,21)
		slider.min_value=entry[2]
		slider.max_value=entry[3]
		slider.step=entry[4]
		var saved = data.get(key,entry[5])
		slider.value=float(saved) if typeof(saved) in [TYPE_INT,TYPE_FLOAT] else entry[5]
		slider.modulate=GOLD
		slider.focus_mode=Control.FOCUS_NONE
		add_child(slider)
		sliders[key]=slider
		values[key]=slider.value
		var fmt := "%.0f" if key in ["jump_cost","distance","attack_linger_frames"] else "%.2f×"
		value.text=fmt%slider.value
		slider.value_changed.connect(func(v:float):
			values[key]=v
			value.text=fmt%v
			status.text="Unsaved changes"
		)
	_label("0",389,393,11,MUTED)
	_label("100",540,393,11,MUTED)
	god=_button("",656,365,154,_toggle_god)
	god.toggle_mode=true
	values.godmode=data.get("godmode",true)==true
	_show_god()
	_label("Environment",245,410,17,GOLD)
	_button("Spawn random enemy",824,365,211,_spawn)
	_button("Resume",245,556,139,game.resume_game)
	_button("Reset defaults",716,556,164,_defaults)
	_button("Save",894,556,141,_save,true)
	_label("Esc   Resume       R   Restart       F3   Dragon fight       F11   Fullscreen       Q   Quit",245,617,14,MUTED)

func _show_god() -> void:
	god.set_pressed_no_signal(values.godmode)
	god.text="God mode   On" if values.godmode else "God mode   Off"

func _toggle_god() -> void:
	values.godmode=not values.godmode
	_show_god()
	status.text="Infinite health and stamina" if values.godmode else "God mode disabled"

func _spawn() -> void:
	status.text=game.spawn_random()

func _defaults() -> void:
	for entry in OPTIONS:
		sliders[entry[0]].value=entry[5]
	values.godmode=true
	_show_god()
	status.text="Defaults restored. Save to keep them."

func _save() -> void:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if not file:
		status.text="Could not open combat-tuning.json"
		return
	file.store_string(JSON.stringify(values,"  ")+"\n")
	file.flush()
	status.text="Saved to combat-tuning.json" if file.get_error()==OK else "Could not save settings"
	file.close()
