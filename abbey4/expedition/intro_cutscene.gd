extends Control
## Deliberately small first-expedition prologue. A native still of the real
## castle replaces a future cinematic; the stage owns no campaign state.
signal finished

const MenuTheme=preload("res://menu_theme.gd")
const CASTLE_PATH:="res://art/settlements/castle/Castle_North_Facade.png"
const CASTLE_ID:="Castle_North_Facade_001"
const PAGES:=[
	["Steward", "The monastery east of these walls has fallen silent. You are charged to discover what has crept beneath it."],
	["Knight", "I shall descend beneath the abbey and bring back the truth, if God wills it."],
	["Steward", "Take what provisions you can. God keep you on the road, knight."]
]
var page:=0
var complete:=false
var elapsed:=0.
var castle:Texture2D
var speaker:Label
var dialogue:Label
var next_button:Button
var skip_button:Button

# The authored northern castle has a closed gate. Start just beyond its
# projected physical southern face, not inside the visible stone or door.
# The ordinary settlement collision recovery remains the final authority,
# including when a player has edited the town's layout.
static func arrival(layout:Dictionary,fallback:Vector2)->Vector2:
	var gate:Dictionary=layout.get("by_id",{}).get(CASTLE_ID,{})
	if gate.is_empty():return fallback
	var bounds:Rect2=gate.bounds
	var anchor:Vector2=gate.at
	if not bounds.has_area() or not anchor.is_finite():return fallback
	return Vector2(anchor.x,bounds.end.y+28.).snapped(Vector2(2.,2.))

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter=Control.MOUSE_FILTER_STOP
	castle=load(CASTLE_PATH) as Texture2D
	var panel:=PanelContainer.new()
	panel.theme=MenuTheme.make(18)
	panel.add_theme_stylebox_override("panel",MenuTheme.window(22.))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left=-442.;panel.offset_right=442.
	panel.offset_top=-228.;panel.offset_bottom=-36.
	MenuTheme.attach(panel)
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",10)
	panel.add_child(content)
	speaker=Label.new()
	MenuTheme.heading(speaker,26)
	speaker.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	content.add_child(speaker)
	dialogue=Label.new()
	dialogue.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	dialogue.custom_minimum_size=Vector2(0.,66.)
	dialogue.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_child(dialogue)
	var actions:=HBoxContainer.new()
	actions.add_theme_constant_override("separation",12)
	content.add_child(actions)
	next_button=_button(actions,"Continue",advance)
	skip_button=_button(actions,"Skip",finish)
	_show_page()
	next_button.grab_focus()

func _button(row:HBoxContainer,title:String,action:Callable)->Button:
	var button:=Button.new()
	button.text=title
	button.custom_minimum_size.y=38.
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(button)
	button.pressed.connect(action)
	return button

func _show_page()->void:
	speaker.text=PAGES[page][0]
	dialogue.text=PAGES[page][1]
	next_button.text="Depart" if page==PAGES.size()-1 else "Continue"

func advance()->void:
	if complete:return
	if page>=PAGES.size()-1:finish();return
	page+=1
	_show_page()

func finish()->void:
	if complete:return
	complete=true
	next_button.disabled=true
	skip_button.disabled=true
	finished.emit()

func _process(delta:float)->void:
	# A short, discrete native-texel settle of the establishing shot. No
	# frame is needed after it stops, and the player can always skip it.
	if elapsed>=1.2:return
	elapsed=minf(elapsed+delta,1.2)
	queue_redraw()
	if elapsed>=1.2:set_process(false)

func _draw()->void:
	var logical:=Vector2(1280.,720.)
	draw_set_transform(Vector2.ZERO,0.,size/logical)
	draw_rect(Rect2(Vector2.ZERO,logical),Color("151712"))
	if castle!=null:
		var span:=castle.get_size()*2.
		var base:=Vector2(640.,roundf(494.+36.*(1.-smoothstep(0.,1.2,elapsed)))/2.*2.)
		var top_left:=Vector2(base.x-span.x*.5,base.y-span.y).snapped(Vector2(2.,2.))
		draw_texture_rect(castle,Rect2(top_left,span),false,Color("b8b2a1"))
	draw_set_transform(Vector2.ZERO)
