extends Control

signal rest_requested
signal exited
signal dungeon_action_requested(action: String)
signal dungeon_anchor_requested(index: int)

const Rig = preload("res://wardrobe.gd")
const Torch = preload("res://torch_flame.gd")
const CampFlame = preload("res://camp_flame.gd")
const CampCauldron = preload("res://camp_cauldron.gd")
const WildernessArt=preload("res://expedition/wilderness_art.gd")
const Daylight=preload("res://outdoor_light.gd")
const Calendar=preload("res://expedition/run_calendar.gd")
const SurfaceParty=preload("res://surface_party.gd")
const ContactShadow=preload("res://actor_contact_shadow.gd")
const CAMP_GROUND = preload("res://art/dungeon_props/camp_lit.png")
const CampRules=preload("res://expedition/camp_rules.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const EquipmentView=preload("res://equipment.gd")
const FollowerInventory=preload("res://camp_follower_inventory.gd")
const FollowerCard=preload("res://camp_follower_card.gd")
const MenuTheme=preload("res://menu_theme.gd")
# Preserve the audited 176x99 native seating layout exactly, but widen
# the camera to a 16:9 clearing so the full silhouettes finish above the
# fixed bottom menu instead of putting foreground feet behind its trim.
# Only native grass is added; no actor, prop or flame changes pixel size.
const NATIVE := Vector2i(240,135)
const SEAT_ORIGIN := Vector2i(32,0)
const SEAT_BOUNDS := Rect2i(SEAT_ORIGIN*2,Vector2i(176,99)*2)
const KNIGHT_AT := Vector2i(122,38)+SEAT_ORIGIN
const KNIGHT_HEADING:=3 # south-west, toward the hearth
const FIRE_AT := Vector2i(88,62)+SEAT_ORIGIN
# Distinct relative foot anchors in the original seating area. Stagger
# rear and side rows; the camera widens without moving the seating ring.
const PARTY_FEET:=[Vector2i(52,45),Vector2i(112,75),Vector2i(35,73),Vector2i(88,43),Vector2i(159,47),Vector2i(69,75),Vector2i(18,44),Vector2i(146,75)]
# Cooking guests keep the entire tripod projection and all three feet
# clear of their seated silhouettes.
const COOK_PARTY_FEET:=[Vector2i(52,45),Vector2i(134,88),Vector2i(35,82),Vector2i(138,45),Vector2i(159,47),Vector2i(55,89),Vector2i(18,44),Vector2i(160,88)]
const PARCHMENT := Color("ded3bb")
const LEGACY_NIGHT := [Color("1b211a"),Color("272d23"),Color("343829"),Color("414231")]
const LEGACY_DAY := [Color("363c2c"),Color("454934"),Color("57563c"),Color("686247")]
const LEGACY_GLOW := [Color("3e3827"),Color("57482f"),Color("735538"),Color("89663f")]

var inventory
var party:Array=[]
var party_layers:Array[Dictionary]=[]
var party_cache_ready:=false
var seed_value := 0
var minutes := 360.:
	set(value):
		if minutes==value:return
		minutes=value
		# The host advances the same calendar at full black. A new hour
		# also needs a new ground, wardrobe and fire-light composition.
		ground=null
		cached_base_scene=null
		party_cache_ready=false
		last_tick=-1
		_update_camp_calendar()
var rig := Rig.new()
var elapsed := 0.
var surface_pose_amount:=0.
var last_tick := -1
var transitioning := true
var rest_transition_active:=false
var scene_visible := false
var scene_art: ImageTexture
var ground: Image
var cached_ground_source:Image
var cached_ground_fine:Image
var cached_base_scene:Image
var flame_cells:Dictionary={}
var flame_texture:Texture2D
var fade: ColorRect
var menu: CenterContainer
var rest_button: Button
var exit_button: Button
var message: Label
var title_label: Label
var date_hud:Label
var flame_image: Image
var spark_image: Image
var dungeon_stage
var dungeon_host
var dungeon_buttons:Dictionary={}
var action_modal:Control
var action_modal_heading:=""
var picker:EquipmentView
var picker_action:=""
var follower_overlay:Control
var follower_heading:=""
var follower_picker:FollowerInventory
var follower_right:PanelContainer
var follower_picker_action:=""
var follower_picker_owner:=""
var follower_tab:="Skills"
var follower_scroll:ScrollContainer
var follower_scroll_offsets:Dictionary={"Skills":0,"Affinity":0}
var follower_skill_buttons:Dictionary={}
var follower_cards:Dictionary={}
var heal_cards:Dictionary={}
var heal_scroll:ScrollContainer
var follower_portraits:Dictionary={}
var follower_painter:SurfaceParty
var follower_hover_targets:Dictionary={}
var follower_hover_tooltip:PanelContainer
var follower_hover_label:Label
var follower_pointer:=Vector2.ZERO
# Follow assignments are ordered per action and owned by the exact actor.
# Retain the existing aggregate overnight transaction format, but no one
# actor can fill another's capacity or clear another's chosen work.
var follow_assignments:Dictionary={"follower_cook":{},"mend":{},"heal":{},"sing":{},"confess":{}}
var follow_actions:Dictionary={"follower_cook":[],"mend":[],"heal":[],"sing":false,"confess":false}
var praying:=false
var player_actions_grid:GridContainer


func configure(data, seed: int, clock: float, records:Array=[]) -> void:
	inventory=data
	seed_value=seed
	minutes=clock
	party=records
	party_cache_ready=false
	cached_base_scene=null

# Same controls and theme as the world camp, but the live dungeon already
# supplies the scene, actor, fire and physical lighting below this overlay.
func configure_dungeon(host, stage, clock:float) -> void:
	configure(host.inventory,host.run.seed,clock,host.run.get("followers",[]))
	dungeon_stage=stage
	dungeon_host=host

# Sample the combat plains terrain baker itself at its normal two-unit
# native pitch. The close camera enlarges the entire scene together;
# only heraldic detail uses half-texels, exactly as the regular game.
static func make_grass(seed:int)->Image:
	var extent:=Rect2(Vector2.ZERO,Vector2(NATIVE)*2.)
	return WildernessArt.ground({"seed":seed,"terrain":"plains","axis":Vector2.RIGHT,"bounds":extent},extent).get_image().duplicate() as Image

# Preserve the wilderness pigment and its native variations; the hearth
# illuminates that pigment, rather than replacing it with a new color ramp.
static func grass_light(pixel:Color,at:Vector2i,clock:float)->Color:
	return _grass_light(pixel,at,Daylight.sunlight(clock),Daylight.grade(clock))

static func _grass_light(pixel:Color,at:Vector2i,daylight:float,tint:Color)->Color:
	var distance:=Vector2(at-FIRE_AT+Vector2i(0,5)).length()
	distance+=sin(float(at.x)*.28)*2.1+cos(float(at.y)*.44)*2.3
	var heat:=smoothstep(0.,1.,clampf(1.-distance/67.,0.,1.))
	var ambient:=Color(.66,.69,.70).lerp(Color.WHITE,daylight)
	var tone:=ambient.lerp(Color(1.38,1.10,.77),heat)
	var lit:=Color(clampf(pixel.r*tone.r+.095*heat,0.,1.),clampf(pixel.g*tone.g+.030*heat,0.,1.),clampf(pixel.b*tone.b,0.,1.),pixel.a)
	return Daylight.apply_tint(lit,tint,heat)

# Preserve the pre-1a82e13 grass generator's (7e1376b) seeded brush
# patterns. Its old day/night ramps and fire are now colored continuously
# by the same outdoor grade; never apply the hearth twice.
static func legacy_grass(seed:int,clock:float)->Image:
	var image := Image.create_empty(NATIVE.x,NATIVE.y,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed=seed
	var sunlight:=Daylight.sunlight(clock)
	var tint:=Daylight.grade(clock)
	for y in NATIVE.y:
		for x in NATIVE.x:
			var p := Vector2(x,y)
			var distance := (p-Vector2(FIRE_AT-Vector2i(0,5))).length()
			# Irregular, flame-side wind breaks the circular penumbra.
			distance+=sin(float(x)*.28)*2.1+cos(float(y)*.44)*2.3
			var light:=clampf(1.-distance/67.,0.,1.)
			var noise := rng.randf()
			var fade_edge := 1.0 - clampf((p-Vector2(NATIVE)*.5).length()/76.,0.,1.)
			var rank := mini(3, floori(noise*3. + fade_edge*.8))
			var color:Color=LEGACY_NIGHT[rank].lerp(LEGACY_DAY[rank],sunlight)
			# Coarse ordered stipple at the edge, instead of a smooth halo.
			var ordered := float((x%2)*2+(y%2))*.25
			if light>0. and (noise*.55+ordered*.45)<light*.93:
				var band:=clampi(floori(light*3.4+ordered*.6),0,3)
				color=LEGACY_GLOW[band]
				color=color.lerp(LEGACY_DAY[rank],.23*sunlight)
			if fade_edge<.2 and noise<.68:
				color=color.darkened(.24)
			image.set_pixel(x,y,Daylight.apply_tint(color,tint,light))
	# Sparse, grouped blades and bare soil marks, in short native clusters.
	for i in 310:
		var p:=Vector2i(rng.randi_range(1,NATIVE.x-2),rng.randi_range(1,NATIVE.y-2))
		if Vector2(p).distance_to(Vector2(FIRE_AT))<12.: continue
		var base := image.get_pixelv(p)
		image.set_pixelv(p,base.darkened(.26))
		if i%3==0: image.set_pixelv(p-Vector2i(0,1),base.lightened(.10))
	return image

static func lit_combat_grass(seed:int,clock:float)->Image:
	var image := make_grass(seed)
	var daylight:=Daylight.sunlight(clock)
	var tint:=Daylight.grade(clock)
	for y in NATIVE.y:
		for x in NATIVE.x:
			image.set_pixel(x,y,_grass_light(image.get_pixel(x,y),Vector2i(x,y),daylight,tint))
	return image

# Blend the continuously colored legacy grass and actual combat grass
# at the established 50/50 native pigment mix. Props are applied once
# afterward, and the flames retain their authored luminous colors.
static func blended_grass(seed:int,clock:float)->Image:
	var legacy:=legacy_grass(seed,clock)
	var image:=lit_combat_grass(seed,clock)
	for y in NATIVE.y:
		for x in NATIVE.x:
			var a:=image.get_pixel(x,y)
			var b:=legacy.get_pixel(x,y)
			# Round an exact half-channel upward, independent of lerp order.
			image.set_pixel(x,y,Color8((a.r8+b.r8+1)>>1,(a.g8+b.g8+1)>>1,(a.b8+b.b8+1)>>1,(a.a8+b.a8+1)>>1))
	return image

static func make_ground(seed: int, clock: float) -> Image:
	var image:=blended_grass(seed,clock)
	# Reuse the complete native production campsite decal, including
	# stones, both bedrolls and scattered debris, at the same hearth
	# pivot and pixel pitch as the dungeon. Composite before enlarging
	# the entire surface scene together.
	var camp:=camp_ground_art(clock)
	var origin:=camp_ground_origin()
	for y in camp.get_height():
		for x in camp.get_width():
			var pixel:=camp.get_pixel(x,y)
			var at:=origin+Vector2i(x,y)
			# Copy opaque authored texels exactly. Image.blend_rect's integer
			# approximation otherwise darkens every opaque color one step.
			if pixel.a>=.999: image.set_pixelv(at,pixel)
			elif pixel.a>0.: image.set_pixelv(at,image.get_pixelv(at).blend(pixel))

	return image

static func camp_ground_origin()->Vector2i:
	return FIRE_AT-Vector2i(CAMP_GROUND.get_size())/2

static func camp_ground_art(clock:float)->Image:
	var image:=CAMP_GROUND.get_image().duplicate() as Image
	var center:=Vector2(image.get_size())*.5
	var daylight:=Daylight.sunlight(clock)
	var ambient:=Color(.77,.80,.72).lerp(Color(.90,.90,.86),daylight)
	var lit:=Color(1.22,1.06,.80)
	for y in image.get_height():
		for x in image.get_width():
			var c:=image.get_pixel(x,y)
			if c.a<=0.: continue
			var distance:=Vector2(x,y).distance_to(center-Vector2(0,5))
			var heat:=clampf(1.-distance/67.,0.,1.)
			var dither:=float((x%2)*2+(y%2))*.25
			heat=floorf(heat*4.+dither)/4.
			var tone:=ambient.lerp(lit,heat)
			var lit_pixel:=Color(clampf(c.r*tone.r+.045*heat,0.,1.),clampf(c.g*tone.g+.018*heat,0.,1.),clampf(c.b*tone.b,0.,1.),c.a)
			image.set_pixel(x,y,Daylight.apply_grade(lit_pixel,clock,heat))
	return image

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	if dungeon_stage==null:
		ground=make_ground(seed_value,minutes)
		spark_image=Torch.SPARKS.get_image()
		var image:=render_native_frame(0.)
		scene_art=ImageTexture.create_from_image(image)
	_build_menu()
	_build_calendar()
	fade=ColorRect.new()
	fade.color=Color(0,0,0,0)
	fade.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The host has just paused gameplay in this same call stack. Mark
	# close-up active before the next process tick, so the visual clock
	# cannot lose even the one frame before the deferred camera tween.
	if dungeon_stage!=null: dungeon_stage.begin_camp_view()
	_begin_enter.call_deferred()

func _build_calendar()->void:
	date_hud=Label.new()
	date_hud.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	date_hud.add_theme_font_override("font",MenuTheme.FONT)
	date_hud.add_theme_font_size_override("font_size",20)
	date_hud.add_theme_color_override("font_color",PARCHMENT)
	date_hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	date_hud.add_theme_constant_override("shadow_offset_y",2)
	date_hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(date_hud)
	date_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	date_hud.offset_top=15
	date_hud.offset_bottom=43
	date_hud.hide()
	_update_camp_calendar()

func _update_camp_calendar()->void:
	if not is_instance_valid(date_hud):return
	date_hud.text=Calendar.label(minutes)
	date_hud.visible=scene_visible or (dungeon_stage!=null and not transitioning)

func _build_menu() -> void:
	var view_theme:=MenuTheme.make(19)
	view_theme.set_color("font_color","Label",PARCHMENT)
	theme=view_theme
	MenuTheme.attach(self)
	title_label=Label.new()
	title_label.text="Dungeon Camp" if dungeon_stage!=null else ""
	title_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	MenuTheme.heading(title_label,30)
	title_label.add_theme_color_override("font_shadow_color",Color.BLACK)
	title_label.add_theme_constant_override("shadow_offset_y",2)
	title_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(title_label)
	title_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title_label.offset_top=47
	title_label.offset_bottom=88
	menu=CenterContainer.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	menu.offset_top=-260 if dungeon_stage!=null and dungeon_stage.floor_state.anchor else -206
	menu.offset_bottom=-27
	var panel:=PanelContainer.new()
	var style:=MenuTheme.window()
	style.content_margin_top=12
	style.content_margin_bottom=12
	style.content_margin_left=22
	style.content_margin_right=22
	panel.add_theme_stylebox_override("panel",style)
	menu.add_child(panel)
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",9)
	panel.add_child(content)
	# One native-width grid packs visible player actions row-major. The
	# optional seventh action uses a third, left-aligned partial row rather
	# than hiding a valid action or stretching its neighbors.
	player_actions_grid=GridContainer.new()
	player_actions_grid.name="PlayerActions"
	player_actions_grid.columns=3
	player_actions_grid.add_theme_constant_override("h_separation",8)
	player_actions_grid.add_theme_constant_override("v_separation",8)
	player_actions_grid.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	content.add_child(player_actions_grid)
	exit_button=_button("Leave",request_exit)
	rest_button=_button("Sleep",request_rest)
	player_actions_grid.add_child(exit_button)
	player_actions_grid.add_child(rest_button)
	player_actions_grid.add_child(_button("Pray",request_action.bind("pray")))
	for action in ["sharpen","eat","cook","craft"]:
		var words:String={"eat":"Eat","sharpen":"Sharpen","cook":"Cook","craft":"Craft"}[action]
		var utility:=_button(words,request_action.bind(action))
		player_actions_grid.add_child(utility)
		dungeon_buttons[action]=utility
	if dungeon_stage!=null:
		if dungeon_stage.floor_state.anchor:
			var anchors:=GridContainer.new()
			anchors.columns=5
			anchors.add_theme_constant_override("h_separation",8)
			anchors.add_theme_constant_override("v_separation",8)
			content.add_child(anchors)
			var town:=_button("Town",_request_dungeon_anchor.bind(-1))
			town.custom_minimum_size=Vector2(118,30)
			anchors.add_child(town)
			for index:int in dungeon_host.run.floors:
				if index==dungeon_host.run.depth or not dungeon_host.run.floors[index].anchor: continue
				var anchor:=_button("Floor %d"%(index+1),_request_dungeon_anchor.bind(index))
				anchor.custom_minimum_size=Vector2(118,30)
				anchors.add_child(anchor)
	refresh_dungeon_buttons()
	message=Label.new()
	message.add_theme_font_size_override("font_size",16)
	message.modulate=Color("dfaa76")
	message.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(message)
	message.hide()
	title_label.hide()
	menu.hide()

func _button(words:String, action:Callable)->Button:
	var button:=Button.new()
	button.text=words
	button.custom_minimum_size=Vector2(205,40)
	button.pressed.connect(action)
	return button

func _begin_enter() -> void:
	if not is_inside_tree(): return
	var tween:=create_tween()
	if dungeon_stage!=null:
		if not dungeon_stage.camp_zoom_active: dungeon_stage.begin_camp_view()
		tween.tween_method(dungeon_stage.set_camp_zoom,0.,1.,1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(func():
			title_label.show()
			transitioning=false
			_update_camp_calendar()
			_show_normal_camp_menu()
			fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
			exit_button.grab_focus())
		return
	tween.tween_property(fade,"color:a",1.,.20)
	tween.tween_callback(func():
		scene_visible=true
		queue_redraw())
	tween.tween_property(fade,"color:a",0.,.24)
	tween.parallel().tween_property(self,"surface_pose_amount",1.,.88).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func():
		transitioning=false
		_show_normal_camp_menu()
		fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
		exit_button.grab_focus())

func _request_dungeon_action(action:String) -> void:
	if not transitioning: dungeon_action_requested.emit(action)

func _request_dungeon_anchor(index:int) -> void:
	if not transitioning: dungeon_anchor_requested.emit(index)

func refresh_dungeon_buttons() -> void:
	if dungeon_host==null:return
	var run:Dictionary=dungeon_host.run
	for action in ["sharpen","eat","cook"]:
		var eligible:=CampRules.available(inventory,run,action)
		dungeon_buttons[action].visible=not eligible.is_empty()
		dungeon_buttons[action].disabled=eligible.is_empty()
	var craft_available:=not CampRules.recipes(inventory,run).is_empty()
	dungeon_buttons.craft.visible=craft_available
	dungeon_buttons.craft.disabled=not craft_available

func _has_follower_skills()->bool:
	return dungeon_host!=null and not Roster.living(dungeon_host.run.get("followers",[])).is_empty()

func _show_normal_camp_menu()->void:
	menu.show()
	if _has_follower_skills():_show_follower_actions()

func _hide_follower_panel()->void:
	if is_instance_valid(follower_scroll):follower_scroll_offsets[follower_tab]=follower_scroll.scroll_vertical
	follower_scroll=null
	follower_skill_buttons.clear()
	follower_cards.clear()
	heal_cards.clear()
	heal_scroll=null
	follower_hover_targets.clear()
	follower_hover_tooltip=null
	follower_hover_label=null
	if is_instance_valid(follower_overlay):
		follower_overlay.hide()
		follower_overlay.queue_free()
	follower_overlay=null
	follower_picker=null
	follower_right=null
	follower_picker_action=""
	follower_picker_owner=""
	follower_heading=""
	if is_instance_valid(menu):
		menu.process_mode=Node.PROCESS_MODE_INHERIT
		menu.modulate=Color.WHITE

func _new_action_modal(heading:String)->VBoxContainer:
	_close_action_modal(false)
	_hide_follower_panel()
	menu.hide()
	action_modal=CenterContainer.new()
	action_modal_heading=heading
	action_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	action_modal.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(action_modal)
	# Modal is below the existing full-screen fade.
	move_child(action_modal,fade.get_index())
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",MenuTheme.window(18.))
	action_modal.add_child(panel)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",8)
	panel.add_child(box)
	var label:=Label.new()
	label.text=heading
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	MenuTheme.heading(label,28)
	box.add_child(label)
	return box

func _close_action_modal(return_menu:=true)->void:
	if is_instance_valid(action_modal):
		action_modal.hide()
		action_modal.queue_free()
	action_modal=null
	action_modal_heading=""
	if return_menu:_show_normal_camp_menu()

func request_action(action:String)->void:
	if transitioning or dungeon_host==null:return
	var run:Dictionary=dungeon_host.run
	message.hide()
	if action=="pray":
		_begin_action("pray")
		return
	if action=="craft":
		var recipes:=CampRules.recipes(inventory,run)
		if recipes.is_empty():return
		var content:=_new_action_modal("Choose item to Craft")
		var scroll:=ScrollContainer.new()
		scroll.custom_minimum_size=Vector2(450,minf(420.,recipes.size()*48.))
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		content.add_child(scroll)
		var rows:=VBoxContainer.new()
		rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		scroll.add_child(rows)
		for recipe:Dictionary in recipes:
			var option:=_button(recipe.label,_begin_action.bind("craft","",recipe))
			var ingredients:Array[String]=[]
			for input_id:String in recipe.inputs:ingredients.append(str(inventory.item_label(input_id)))
			option.tooltip_text=" + ".join(ingredients)
			rows.add_child(option)
		content.add_child(_button("Back",_close_action_modal))
		return
	var eligible:=CampRules.available(inventory,run,action)
	if eligible.is_empty():
		return
	if eligible.size()==1:_begin_action(action,eligible[0])
	else:_open_picker(action,eligible)

func _open_picker(action:String,eligible:Array)->void:
	if is_instance_valid(picker):return
	_hide_follower_panel()
	picker_action=action
	picker=EquipmentView.new()
	add_child(picker)
	picker.closed.connect(_picker_closed)
	picker.item_selected.connect(_picked)
	picker.open_selection(inventory,dungeon_host.supplies(),eligible,"Choose item to "+action.capitalize())

func _picker_closed()->void:
	if is_instance_valid(picker):
		picker.hide()
		picker.queue_free()
	picker=null
	picker_action=""
	_show_normal_camp_menu()

func _picked(id:String)->void:
	var action:=picker_action
	picker.close()
	_begin_action(action,id)

func has_inventory_picker()->bool:
	return is_instance_valid(picker) or is_instance_valid(follower_picker)

func _follower_record(id:String)->Dictionary:
	for record:Dictionary in Roster.living(dungeon_host.run.get("followers",[])):
		if record.id==id:return record
	return {}

func validated_follow_actions()->Dictionary:
	var tasks:Dictionary={"follower_cook":[],"mend":[],"heal":[],"sing":false,"confess":false}
	for action:String in follow_assignments:
		for owner:String in follow_assignments[action]:
			if not _can_assign(owner,action):continue
			if tasks[action] is Array:tasks[action].append(follow_assignments[action][owner])
			else:tasks[action]=true
	return tasks

func _sync_follower_tasks()->void:
	follow_actions=validated_follow_actions()

func _can_assign(owner:String,action:String)->bool:
	var record:=_follower_record(owner)
	return not record.is_empty() and CampRules.follower_can(record,action)

func _open_follower_picker(action:String,eligible:Array,owner:String)->void:
	_show_follower_actions()
	follower_picker_action=action
	follower_picker_owner=owner
	follower_picker=FollowerInventory.new()
	_attach_follower_right(follower_picker)
	follower_picker.closed.connect(_show_follower_actions)
	follower_picker.item_selected.connect(_picked_follower)
	follower_picker.build(inventory,dungeon_host.supplies(),eligible,"Choose item to "+_follower_label(action))

func _picked_follower(id:String)->void:
	var action:=follower_picker_action
	var owner:=follower_picker_owner
	if action not in ["follower_cook","mend"] or not _can_assign(owner,action):return
	if follow_assignments[action].has(owner) or id not in _follower_eligible(action):return
	follow_assignments[action][owner]=id
	_sync_follower_tasks()
	_show_follower_actions()

func _begin_action(action:String,id:String="",recipe:Dictionary={})->void:
	if transitioning:return
	_close_action_modal(false)
	_hide_follower_panel()
	if action=="eat":
		if not dungeon_host.camp_action_commit(action,id):show_error("The expedition could not be saved. Try again.")
		refresh_dungeon_buttons()
		_show_normal_camp_menu()
		return
	transitioning=true
	fade.mouse_filter=Control.MOUSE_FILTER_STOP
	menu.hide()
	if action=="pray":
		praying=true
		if dungeon_stage!=null:
			dungeon_stage.camp_praying=true
			dungeon_stage.painting.queue_redraw()
		else:cached_base_scene=null
	var tween:=create_tween()
	if action=="pray":tween.tween_interval(.3)
	tween.tween_property(fade,"color:a",1.,.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(.12)
	tween.tween_callback(func():
		var success:bool=dungeon_host.camp_action_commit(action,id,recipe)
		if success:
			minutes=float(dungeon_host.run.minutes)
			if dungeon_stage==null:
				ground=make_ground(seed_value,minutes)
				party_cache_ready=false
				cached_base_scene=null
		else:show_error("The expedition could not be saved. Try again.")
		praying=false
		if dungeon_stage!=null:
			dungeon_stage.camp_praying=false
			dungeon_stage.painting.queue_redraw()
		else:cached_base_scene=null
		refresh_dungeon_buttons())
	tween.tween_property(fade,"color:a",0.,.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func():
		transitioning=false
		_show_normal_camp_menu()
		fade.mouse_filter=Control.MOUSE_FILTER_IGNORE)

func _follower_eligible(action:String)->Array:
	var result:=CampRules.available(inventory,dungeon_host.run,action)
	return result.filter(func(id):return follow_actions[action].count(id)<(CampRules.count(inventory,dungeon_host.run,id) if action=="follower_cook" else 1))

func _follower_label(action:String)->String:
	return {"follower_cook":"Cook","mend":"Mend","heal":"Heal","sing":"Sing and play","confess":"Confess"}[action]

# Portraits are computed from the exact roster appearance and unchanged
# native sprite art, cached across tab changes and assignments.
func _follower_portrait(record:Dictionary)->Texture2D:
	var key:=str(record.id)+":"+str(hash([record.get("body","male"),record.look]))
	if follower_portraits.has(key):return follower_portraits[key]
	if follower_painter==null:follower_painter=SurfaceParty.new()
	# As in the actual seated camp, portraits visually stow held weapons.
	# The roster's clothing, armor, heraldry, hair and colors remain exact.
	var pose:=follower_painter.pixels_for(record,"Idle",0,2,true)
	if pose.is_empty():return null
	var texture:=ImageTexture.create_from_image(pose.image.get_region(pose.used))
	follower_portraits[key]=texture
	return texture

func _player_portrait()->Texture2D:
	var key:="player:"+str(hash([inventory.appearance,inventory.body,inventory.accessories,inventory.is_lit("lantern")]))
	if follower_portraits.has(key):return follower_portraits[key]
	var hero:=Rig.new()
	hero.look.merge(inventory.appearance,true)
	hero.equip(inventory.body,inventory.accessories)
	hero.look.right_arm=""
	hero.look.left_arm=""
	hero.look.raise=0
	hero.lantern_lit=inventory.is_lit("lantern")
	hero.render("Idle",0,2)
	var pixels:=hero.fine_pixels()
	var used:=pixels.get_used_rect()
	if not used.has_area():return null
	var texture:=ImageTexture.create_from_image(pixels.get_region(used))
	follower_portraits[key]=texture
	return texture

func _switch_follower_tab(tab:String)->void:
	if tab==follower_tab:return
	_hide_follower_panel()
	follower_tab=tab
	_show_follower_actions()

func _create_follower_hover()->void:
	follower_hover_tooltip=PanelContainer.new()
	follower_hover_tooltip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	follower_hover_tooltip.z_index=20
	var style:=MenuTheme.button(Color("161611"),MenuTheme.EDGE)
	style.set_content_margin_all(9.)
	follower_hover_tooltip.add_theme_stylebox_override("panel",style)
	follower_overlay.add_child(follower_hover_tooltip)
	follower_hover_label=Label.new()
	follower_hover_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	follower_hover_tooltip.add_child(follower_hover_label)
	follower_hover_tooltip.hide()
	follower_pointer=get_global_mouse_position()

func _update_follower_hover()->void:
	if not is_instance_valid(follower_hover_tooltip):return
	for control in follower_hover_targets:
		if not is_instance_valid(control) or not control.is_visible_in_tree() or not control.get_global_rect().has_point(follower_pointer):continue
		# Scrolled-out card regions can never intercept a visible tooltip.
		var parent:Node=control.get_parent()
		var clipped:=false
		while is_instance_valid(parent) and parent!=follower_overlay:
			if parent is ScrollContainer and not parent.get_global_rect().has_point(follower_pointer):clipped=true;break
			parent=parent.get_parent()
		if clipped:continue
		var words:String=follower_hover_targets[control]
		if follower_hover_label.text!=words:
			follower_hover_label.text=words
			follower_hover_tooltip.reset_size()
		var limit:=get_viewport().get_visible_rect().size-follower_hover_tooltip.get_combined_minimum_size()-Vector2(8,8)
		follower_hover_tooltip.global_position=(follower_pointer+Vector2(14,18)).clamp(Vector2(8,8),limit.max(Vector2(8,8)))
		follower_hover_tooltip.show()
		return
	follower_hover_tooltip.hide()

func _show_follower_actions()->void:
	if transitioning or dungeon_host==null:return
	_hide_follower_panel()
	follower_overlay=Control.new()
	follower_heading="Follower actions"
	# This persistent sidebar is not a full-screen modal; the ordinary
	# player actions remain reachable while no right-hand chooser is open.
	follower_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(follower_overlay)
	follower_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	move_child(follower_overlay,fade.get_index())
	# Anchor the tab bar at the exact same top-left point in both modes;
	# the content's variable height must never move those controls.
	var left:=Control.new()
	left.mouse_filter=Control.MOUSE_FILTER_IGNORE
	follower_overlay.add_child(left)
	left.anchor_left=.02
	left.anchor_right=.30
	# Dungeon camp presents the live organs in a compact horizontal row.
	# Reserve its native bounds above the unchanged left skill list.
	left.anchor_top=(dungeon_stage.hud.organ_layout().rings[2].end.y+8.)/size.y if dungeon_stage!=null and size.y>0. else .065
	var bottom:=.63 if dungeon_stage!=null and dungeon_stage.floor_state.anchor else .69
	if dungeon_stage!=null and size.y>0.:
		var throwable_count:int=dungeon_stage.throwables.equipped().size()
		if throwable_count>0:
			bottom=minf(bottom,(dungeon_stage.hud.throw_slot(0,throwable_count).position.y-8.)/size.y)
	var menu_panel:Control=menu.get_child(0)
	if menu_panel.size.y>0. and size.y>0.:
		bottom=minf(bottom,(menu_panel.get_global_rect().position.y-global_position.y-8.)/size.y)
	left.anchor_bottom=bottom
	var panel:=PanelContainer.new()
	panel.name="FollowerSkills"
	panel.custom_minimum_size=Vector2(344,0)
	panel.add_theme_stylebox_override("panel",MenuTheme.window(12.))
	left.add_child(panel)
	panel.anchor_left=.5
	panel.anchor_right=.5
	panel.offset_left=-172.
	panel.offset_right=172.
	panel.offset_top=0.
	panel.offset_bottom=0.
	var content:=VBoxContainer.new()
	content.name="SkillRows"
	content.add_theme_constant_override("separation",8)
	panel.add_child(content)
	var tabs:=HBoxContainer.new()
	tabs.add_theme_constant_override("separation",6)
	content.add_child(tabs)
	var group:=ButtonGroup.new()
	for tab in ["Skills","Affinity"]:
		var button:=_button(tab,_switch_follower_tab.bind(tab))
		button.name=tab
		button.custom_minimum_size=Vector2(138,36)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.toggle_mode=true
		button.button_group=group
		tabs.add_child(button)
		button.set_pressed_no_signal(tab==follower_tab)
	follower_scroll=ScrollContainer.new()
	follower_scroll.name="FollowerScroll"
	follower_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	follower_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_child(follower_scroll)
	var rows:Container
	if follower_tab=="Skills":
		rows=VBoxContainer.new()
		rows.add_theme_constant_override("separation",8)
	else:
		var grid:=GridContainer.new()
		grid.columns=2
		grid.add_theme_constant_override("h_separation",6)
		grid.add_theme_constant_override("v_separation",8)
		rows=grid
	rows.name="FollowerRows"
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL if follower_tab=="Skills" else Control.SIZE_SHRINK_CENTER
	if follower_tab=="Affinity":
		follower_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		var gutters:=MarginContainer.new()
		gutters.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		gutters.add_theme_constant_override("margin_left",ceili(follower_scroll.get_v_scroll_bar().get_combined_minimum_size().x))
		follower_scroll.add_child(gutters)
		gutters.add_child(rows)
	else:follower_scroll.add_child(rows)
	for record:Dictionary in Roster.living(dungeon_host.run.get("followers",[])):
		var owner:String=record.id
		var card:=FollowerCard.new()
		card.name="Follower_"+owner
		if follower_tab=="Affinity":
			rows.add_child(card)
			card.build(owner,Roster.label(record),_follower_portrait(record),140.,Roster.affinity_of(record))
			follower_hover_targets[card.meter]=Roster.affinity_label(card.meter.value)
		else:
			var row:=HBoxContainer.new()
			row.name="FollowerRow_"+owner
			row.add_theme_constant_override("separation",8)
			rows.add_child(row)
			row.add_child(card)
			card.build(owner,Roster.label(record),_follower_portrait(record),132.)
			var skills:=VBoxContainer.new()
			skills.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			skills.alignment=BoxContainer.ALIGNMENT_CENTER
			skills.custom_minimum_size.x=142
			skills.add_theme_constant_override("separation",4)
			row.add_child(skills)
			follower_skill_buttons[owner]={}
			var known:=Roster.skills_of(record)
			for action in ["follower_cook","mend","heal","sing","confess","combat"]:
				var eligible:=CampRules.follower_can(record,action)
				var skill_trait:String={"follower_cook":"Cooking","mend":"Mending","heal":"Healing","sing":"Music","confess":"","combat":"Combat"}[action]
				if not eligible and skill_trait not in known:continue
				var words:=_follower_label(action) if action!="combat" else "Combat"
				var button:=_button(words,_toggle_follower.bind(action,owner))
				button.name=owner+"_"+action
				button.custom_minimum_size=Vector2(142,32)
				button.add_theme_font_size_override("font_size",16)
				button.toggle_mode=true
				button.disabled=not eligible
				button.add_theme_color_override("font_color",MenuTheme.MUTED)
				skills.add_child(button)
				if eligible:follower_skill_buttons[owner][action]=button
		follower_cards[owner]=card
	var meal:=Label.new()
	meal.name="MealNotice"
	meal.text="Meal will be prepared and eaten during rest"
	meal.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	meal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(meal)
	_update_follower_labels()
	# Size the scroll area to its contents for small parties, and clamp to
	# the available sidebar for large ones. No right/bottom overlap.
	var available:=size.y*(bottom-left.anchor_top)-24.-36.-8.-(50. if meal.visible else 0.)
	follower_scroll.custom_minimum_size.y=clampf(rows.get_combined_minimum_size().y,86.,maxf(86.,available))
	follower_scroll.set_deferred("scroll_vertical",int(follower_scroll_offsets.get(follower_tab,0)))
	_create_follower_hover()

func _update_follower_labels()->void:
	if not is_instance_valid(follower_overlay):return
	var content:=follower_overlay.find_child("SkillRows",true,false)
	if content==null:return
	for owner:String in follower_skill_buttons:
		for action:String in follower_skill_buttons[owner]:
			var button:Button=follower_skill_buttons[owner][action]
			var chosen:bool=follow_assignments[action].has(owner)
			button.set_pressed_no_signal(chosen)
			if action in ["follower_cook","mend"]:
				button.disabled=not chosen and _follower_eligible(action).is_empty()
	content.get_node("MealNotice").visible=follower_tab=="Skills" and not follow_actions.follower_cook.is_empty()

func _attach_follower_right(panel:PanelContainer)->void:
	follower_right=panel
	follower_overlay.add_child(panel)
	panel.anchor_left=.32
	panel.anchor_right=.98
	panel.anchor_top=.065
	var bottom:=.63 if dungeon_stage!=null and dungeon_stage.floor_state.anchor else (.75 if panel is FollowerInventory else .69)
	# Three rows are possible when every player action is available. The
	# right pane yields to the actual bottom panel even in that rare case.
	var menu_panel:Control=menu.get_child(0)
	if menu_panel.size.y>0. and size.y>0.:
		bottom=minf(bottom,(menu_panel.get_global_rect().position.y-global_position.y-8.)/size.y)
	panel.anchor_bottom=bottom
	# Right-hand assignment is a modal substep, but retain the visible
	# bottom actions, with no overlapping controls or accidental input.
	follower_overlay.mouse_filter=Control.MOUSE_FILTER_STOP
	menu.process_mode=Node.PROCESS_MODE_DISABLED
	menu.modulate=Color(.55,.55,.55)

func _toggle_follower(action:String,owner:String)->void:
	if not follow_assignments.has(action) or not _can_assign(owner,action):return
	if follow_assignments[action].has(owner):
		follow_assignments[action].erase(owner)
		_sync_follower_tasks()
		_show_follower_actions()
		return
	if follower_picker_action==action and follower_picker_owner==owner:
		_show_follower_actions()
		return
	if action=="heal":
		_show_heal_picker(owner)
	elif action in ["follower_cook","mend"]:
		var eligible:=_follower_eligible(action)
		if not eligible.is_empty():_open_follower_picker(action,eligible,owner)
	else:
		follow_assignments[action][owner]=true
		_sync_follower_tasks()
		_show_follower_actions()

func _heal_target_allowed(id:String,owner:String)->bool:
	if id!="player":
		var record:=_follower_record(id)
		if record.is_empty() or float(record.hp)>=100.:return false
	for healer:String in follow_assignments.heal:
		if healer!=owner and follow_assignments.heal[healer]==id:return false
	return true

func _show_heal_picker(owner:String)->void:
	if not _can_assign(owner,"heal"):return
	var prior_offset:int=heal_scroll.scroll_vertical if is_instance_valid(heal_scroll) and follower_picker_owner==owner else 0
	_show_follower_actions()
	follower_heading="Heal"
	follower_picker_action="heal"
	follower_picker_owner=owner
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",MenuTheme.window(16.))
	_attach_follower_right(panel)
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",8)
	panel.add_child(content)
	var title:=Label.new()
	title.text="Choose person to Heal"
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	MenuTheme.heading(title,28)
	content.add_child(title)
	heal_scroll=ScrollContainer.new()
	heal_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	heal_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	heal_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	content.add_child(heal_scroll)
	var gutters:=MarginContainer.new()
	gutters.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	gutters.add_theme_constant_override("margin_left",ceili(heal_scroll.get_v_scroll_bar().get_combined_minimum_size().x))
	heal_scroll.add_child(gutters)
	var rows:=GridContainer.new()
	rows.columns=4
	rows.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	rows.add_theme_constant_override("h_separation",8)
	rows.add_theme_constant_override("v_separation",8)
	gutters.add_child(rows)
	var names:Dictionary={"player":str(dungeon_host.run.profile.get("name","Player"))}
	for record:Dictionary in Roster.living(dungeon_host.run.get("followers",[])):
		names[record.id]=Roster.label(record)
	for id:String in names:
		var card:=FollowerCard.new()
		card.name="Heal_"+id
		rows.add_child(card)
		card.build(id,names[id],_player_portrait() if id=="player" else _follower_portrait(_follower_record(id)),180.,-1.,true)
		card.toggle_mode=true
		card.set_pressed_no_signal(follow_assignments.heal.get(owner,"")==id)
		card.disabled=not _heal_target_allowed(id,owner)
		card.fully_healthy=id!="player" and float(_follower_record(id).get("hp",0.))>=100.
		if card.disabled:
			card.add_theme_stylebox_override("disabled",MenuTheme.pointed_button(Color("292a29"),Color("786646")))
			card.modulate=Color(.68,.68,.68,1.)
		if card.fully_healthy:follower_hover_targets[card]="Fully healthy"
		card.pressed.connect(_choose_heal.bind(id))
		heal_cards[id]=card
	heal_scroll.set_deferred("scroll_vertical",prior_offset)
	content.add_child(_button("Back",_show_follower_actions))

func _choose_heal(id:String)->void:
	var owner:=follower_picker_owner
	if not _can_assign(owner,"heal") or not _heal_target_allowed(id,owner):return
	if follow_assignments.heal.get(owner,"")==id:follow_assignments.heal.erase(owner)
	else:follow_assignments.heal[owner]=id
	_sync_follower_tasks()
	_show_heal_picker(owner)

func request_rest() -> void:
	if transitioning: return
	if dungeon_host!=null and not dungeon_host.camp_sleep_plan().allowed:
		show_error("You're not tired yet")
		return
	_hide_follower_panel()
	transitioning=true
	rest_transition_active=true
	fade.mouse_filter=Control.MOUSE_FILTER_STOP
	exit_button.disabled=true
	rest_button.disabled=true
	message.hide()
	var tween:=create_tween()
	tween.tween_property(fade,"color:a",1.,.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Hold at full black before regenerating/checkpointing. No physiology
	# or date changes are visible during the first half of the fade.
	tween.tween_interval(.12)
	tween.tween_callback(rest_requested.emit)

func rest_is_black()->bool:
	return transitioning and rest_transition_active and is_instance_valid(fade) and fade.color.a>=.999

func finish_rest(success:bool)->void:
	if not rest_is_black(): return
	rest_transition_active=false
	var tween:=create_tween()
	if not success:
		# The host rolled back the failed checkpoint. Return to this same
		# seated menu, permit another attempt, and show its local error.
		tween.tween_property(fade,"color:a",0.,.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(func():
			transitioning=false
			fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
			_show_normal_camp_menu()
			exit_button.disabled=false
			rest_button.disabled=false
			rest_button.grab_focus())
		return
	title_label.hide()
	menu.hide()
	tween.tween_interval(.16)
	if dungeon_stage!=null:
		# Resume ordinary camera distance while the restored knight stands.
		# Health, stamina and daylight have already changed in darkness.
		tween.tween_method(dungeon_stage.set_camp_zoom,1.,0.,.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(fade,"color:a",0.,.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(dungeon_stage.end_camp_view)
	else:
		# The world stage remains suspended underneath. Hide the close-up
		# while black, then reveal the exact saved travel position at dawn.
		tween.tween_callback(func():
			surface_pose_amount=0.
			scene_visible=false
			queue_redraw())
		tween.tween_property(fade,"color:a",0.,.64).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(exited.emit)

# Both the explicit Back controls and keyboard back close only the top
# overlay. A healing target list returns to its parent follower actions.
func dismiss_overlay()->bool:
	if transitioning:return true
	if is_instance_valid(picker):
		picker.close()
		return true
	if is_instance_valid(action_modal):
		_close_action_modal()
		return true
	if is_instance_valid(follower_right):
		_show_follower_actions()
		return true
	return false

func request_exit() -> void:
	if dismiss_overlay():return
	_hide_follower_panel()
	transitioning=true
	fade.mouse_filter=Control.MOUSE_FILTER_STOP
	exit_button.disabled=true
	rest_button.disabled=true
	var tween:=create_tween()
	if dungeon_stage!=null:
		title_label.hide()
		menu.hide()
		_update_camp_calendar()
		tween.tween_method(dungeon_stage.set_camp_zoom,1.,0.,.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(dungeon_stage.end_camp_view)
		tween.tween_callback(exited.emit)
		return
	title_label.hide()
	menu.hide()
	tween.tween_property(self,"surface_pose_amount",0.,.78).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(fade,"color:a",1.,.20)
	tween.tween_callback(func():
		scene_visible=false
		title_label.hide()
		menu.hide()
		queue_redraw())
	tween.tween_property(fade,"color:a",0.,.24)
	tween.tween_callback(exited.emit)

func show_error(words:String) -> void:
	message.text=words
	message.show()

func _input(event:InputEvent)->void:
	if event is InputEventMouse:follower_pointer=event.position

func _process(delta:float) -> void:
	_update_follower_hover()
	_update_camp_calendar()
	if not scene_visible: return
	elapsed+=delta
	var tick:=CampFlame.tick_at(elapsed)
	if tick!=last_tick:
		last_tick=tick
		scene_art.update(render_native_frame(elapsed))
		queue_redraw()

func _draw() -> void:
	if scene_visible and scene_art:
		draw_texture_rect(scene_art,Rect2(Vector2.ZERO,size),false)

# Crop compositing safely when the knight atlas extends outside the tiny
# scene. Blending at doubled native resolution preserves the crest detail.
static func _composite(target:Image, source:Image, area:Rect2i, at:Vector2i)->void:
	var dest:=Rect2i(at,area.size)
	var clipped:=dest.intersection(Rect2i(Vector2i.ZERO,target.get_size()))
	if not clipped.has_area(): return
	var rect:=Rect2i(area.position+clipped.position-at,clipped.size)
	target.blend_rect(source,rect,clipped.position)

# Lit camp portrait uses the live equipped sprite; lighting is applied to
# its pigment only, preserving every base pixel silhouette and allowing
# the half-native heraldic detail to share the same light sample. A wick
# remains self-luminous, as in the actual game.
func _light_knight(image:Image)->void:
	_light_actor(image,rig.relief,KNIGHT_AT,rig.ANCHOR)

func _light_actor(image:Image,relief:Image,feet:Vector2i,anchor:Vector2i)->void:
	var used:=image.get_used_rect()
	var origin:=feet-anchor
	var daylight:=Daylight.sunlight(minutes)
	for y in range(used.position.y,used.end.y):
		for x in range(used.position.x,used.end.x):
			var color:=image.get_pixel(x,y)
			if color.a<=0.: continue
			var texel:=Vector2i(x/2,y/2)
			var mat:Color=relief.get_pixelv(texel)
			if mat.g<.08 and mat.b>.8: continue
			var distance:=Vector2(origin+texel).distance_to(Vector2(FIRE_AT-Vector2i(0,12)))
			var heat:=clampf(1.-(distance-10.)/77.,0.,1.)
			var dither:=float((texel.x%2)*2+(texel.y%2))*.25
			heat=floorf(heat*4.+dither)/4.
			var ambient:=Color(.77,.80,.72).lerp(Color(.90,.90,.86),daylight)
			var lit:=Color(1.22,1.06,.80)
			var tone:=ambient.lerp(lit,heat)
			color=Color(clampf(color.r*tone.r+.045*heat,0.,1.),clampf(color.g*tone.g+.018*heat,0.,1.),clampf(color.b*tone.b,0.,1.),color.a)
			image.set_pixel(x,y,Daylight.apply_grade(color,minutes,heat))

# At native scale some seated knights have a wider lap than a standing
# figure. Use the actual opaque sprite masks rather than overlapping fixed
# foot slots. Keep the existing intended ring and nudge only where needed.
static func _seats_overlap(a:Dictionary,b:Dictionary)->bool:
	var ai:Image=a.image
	var bi:Image=b.image
	var ap:=Vector2i(a.at)
	var bp:=Vector2i(b.at)
	var overlap:=Rect2i(ap,ai.get_size()).intersection(Rect2i(bp,bi.get_size()))
	if not overlap.has_area():return false
	for y in range(overlap.position.y,overlap.end.y):
		for x in range(overlap.position.x,overlap.end.x):
			var p:=Vector2i(x,y)
			if ai.get_pixelv(p-ap).a>0. and bi.get_pixelv(p-bp).a>0.:return true
	return false

func _seat_record(feet:Vector2i,art:Dictionary)->Dictionary:
	return {"image":art.crop,"feet":feet,"at":(feet-Vector2i(art.anchor))*2+Vector2i(art.used.position)}

# For the animated bard, seat placement uses the union of every
# native silhouette. This prevents a moving lute/elbow from clipping
# adjacent seated people or the cauldron; lighting is baked per frame.
func _seat_art(painter:SurfaceParty,record:Dictionary,heading:int)->Dictionary:
	var bard:bool=record.get("role","")=="bard"
	var art:=painter.pixels_for(record,"SitLute" if bard else "Sit",0,heading,true)
	if art.is_empty():return {}
	art.relief=art.relief.duplicate()
	art.crop=art.image.get_region(art.used)
	if not bard:return art
	var union:Image=art.image.duplicate()
	var frames:Array=[{"image":art.image,"relief":art.relief,"used":art.used}]
	for frame in range(1,8):
		var next:=painter.pixels_for(record,"SitLute",frame,heading,true)
		if next.is_empty():return {}
		frames.append({"image":next.image,"relief":next.relief.duplicate(),"used":next.used})
		union.blend_rect(next.image,next.used,next.used.position)
	art.used=union.get_used_rect()
	art.crop=union.get_region(art.used)
	art.frames=frames
	return art

func _prepare_party_layers()->void:
	party_layers.clear()
	var painter:=SurfaceParty.new()
	var living:=party.filter(func(record):return float(record.get("hp",100.))>0.)
	var cooking:=CampCauldron.has_cook(living)
	var formation:Array=COOK_PARTY_FEET if cooking else PARTY_FEET
	# The settled player and cooking gear are actual occupied silhouette masks.
	# No temporary rendering ever changes the equipped player's appearance.
	var hero:=Rig.new()
	if inventory:
		hero.look.merge(inventory.appearance,true)
		hero.equip(inventory.body,inventory.accessories)
		hero.lantern_lit=inventory.is_lit("lantern")
	hero.render("Sit",0,KNIGHT_HEADING)
	var hero_ink:=hero.fine_pixels()
	var hero_used:=hero_ink.get_used_rect()
	var blocked:Array=[{"image":hero_ink.get_region(hero_used),"at":(KNIGHT_AT-Vector2i(hero.ANCHOR))*2+hero_used.position}]
	if cooking:
		for piece:Dictionary in [CampCauldron.rear(),CampCauldron.near(true),CampCauldron.near(false),CampCauldron.body(0.)]:
			blocked.append({"image":piece.fine,"at":(FIRE_AT+Vector2i(piece.offset))*2})
	var offsets:Array[Vector2i]=[Vector2i.ZERO]
	for radius:float in [2.,4.,6.,8.,10.,12.,16.,20.,24.,28.,32.,40.]:
		for a in 16:
			offsets.append(Vector2i((Vector2.from_angle(a*TAU/16.)*radius).round()))
	for i in mini(living.size(),formation.size()):
		var target:Vector2i=formation[i]+SEAT_ORIGIN
		var poses:Dictionary={}
		var chosen:Dictionary={}
		var selected:Dictionary={}
		for offset:Vector2i in offsets:
			var feet:=target+offset
			if Vector2(feet-FIRE_AT).length()<minf(20.,Vector2(target-FIRE_AT).length()):continue
			var heading:=SurfaceParty.heading(Vector2(FIRE_AT-feet))
			if not poses.has(heading):
				var art:=_seat_art(painter,living[i],heading)
				if art.is_empty():continue
				poses[heading]=art
			var test:=_seat_record(feet,poses[heading])
			if not SEAT_BOUNDS.encloses(Rect2i(test.at,test.image.get_size())):continue
			if blocked.any(func(other):return _seats_overlap(test,other)):continue
			chosen=test
			selected=poses[heading]
			break
		if chosen.is_empty():
			# Retain a visible seated actor even if modded, extremely wide
			# art cannot fit any tested anchor. Ordinary party art always fits.
			selected=_seat_art(painter,living[i],SurfaceParty.heading(Vector2(FIRE_AT-target)))
			if selected.is_empty():continue
			chosen=_seat_record(target,selected)
		# Preserve the full union for later seats; only render actual
		# current-frame ink, never the union itself.
		blocked.append(chosen.duplicate())
		if selected.has("frames"):
			var lit_frames:Array[Image]=[]
			for animation:Dictionary in selected.frames:
				_light_actor(animation.image,animation.relief,chosen.feet,selected.anchor)
				lit_frames.append(animation.image.get_region(selected.used))
			chosen.frames=lit_frames
			chosen.frame=0
			chosen.image=lit_frames[0]
		else:
			var image:Image=selected.image
			_light_actor(image,selected.relief,chosen.feet,selected.anchor)
			chosen.image=image.get_region(selected.used)
		party_layers.append(chosen)
	party_layers.sort_custom(func(a,b):return int(a.feet.y)<int(b.feet.y))
	party_cache_ready=true

func _camp_shadow(target:Image,feet:Vector2i)->void:
	ContactShadow.stamp(target,feet,ContactShadow.FOLLOWER_SIZE,2)

func _composite_party(target:Image,minimum:int,maximum:int)->void:
	for record:Dictionary in party_layers:
		if record.feet.y<minimum or record.feet.y>=maximum: continue
		var image:Image=record.image
		_composite(target,image,Rect2i(Vector2i.ZERO,image.get_size()),record.at)

func _composite_cauldron(target:Image,piece:Dictionary,flame:=false)->void:
	if piece.is_empty():return
	var layer:Image=piece.fine if flame else CampCauldron.surface_layer_at(piece,minutes)
	_composite(target,layer,Rect2i(Vector2i.ZERO,layer.get_size()),(FIRE_AT+Vector2i(piece.offset))*2)

func render_native_frame(clock:float)->Image:
	if not party_cache_ready: _prepare_party_layers()
	for layer:Dictionary in party_layers:
		if not layer.has("frames"):continue
		var frame:=posmod(floori(clock*6.),layer.frames.size())
		if layer.frame==frame:continue
		layer.frame=frame
		layer.image=layer.frames[frame]
		# The rear party is in the static base; front layers are composed
		# dynamically. Only rear bard frames invalidate the base.
		if layer.feet.y<FIRE_AT.y:cached_base_scene=null
	if ground==null: ground=make_ground(seed_value,minutes)
	if cached_ground_source!=ground:
		cached_ground_source=ground
		cached_ground_fine=ground.duplicate() as Image
		cached_ground_fine.resize(NATIVE.x*2,NATIVE.y*2,Image.INTERPOLATE_NEAREST)
		cached_base_scene=null
	var actual_texture:=CampFlame.texture()
	if flame_texture!=actual_texture:
		flame_texture=actual_texture
		flame_image=flame_texture.get_image()
		flame_cells.clear()
	if spark_image==null: spark_image=Torch.SPARKS.get_image()
	if inventory:
		rig.look.merge(inventory.appearance,true)
		rig.equip(inventory.body, inventory.accessories)
		rig.lantern_lit=inventory.is_lit("lantern")
	var clip:="Pray" if praying else ("Sit" if surface_pose_amount>=.999 else "SitDown")
	var frame:=0 if clip in ["Sit","Pray"] else clampi(floori(surface_pose_amount*int(Rig.REST_CLIPS.SitDown)),0,int(Rig.REST_CLIPS.SitDown)-1)
	var pose_changed:=rig.render(clip,frame,KNIGHT_HEADING,clock)
	# Ground and a settled wardrobe need no rebuild at the flame cadence.
	# Cache their exact combined native composition; redraw only on an
	# actual pose/equipment change, then stamp the small flame and sparks.
	if pose_changed or cached_base_scene==null:
		cached_base_scene=cached_ground_fine.duplicate() as Image
		ContactShadow.stamp(cached_base_scene,KNIGHT_AT,ContactShadow.PLAYER_SIZE,2)
		for layer:Dictionary in party_layers: _camp_shadow(cached_base_scene,layer.feet)
		_composite_party(cached_base_scene,-999,KNIGHT_AT.y)
		var knight_image:=rig.fine_pixels()
		_light_knight(knight_image)
		var used:=knight_image.get_used_rect()
		_composite(cached_base_scene,knight_image,used,(KNIGHT_AT-rig.ANCHOR)*2+used.position)
		_composite_party(cached_base_scene,KNIGHT_AT.y,FIRE_AT.y)
	var result:=cached_base_scene.duplicate() as Image
	var cooking:=CampCauldron.has_cook(party)
	if cooking:
		_composite_cauldron(result,CampCauldron.rear())
		_composite_cauldron(result,CampCauldron.back())
	# Same native-pitch turbulent campfire as the dungeon, anchored
	# precisely over the surface hearth. The scene uses double-size
	# nearest pixels except for the fine heraldry readback.
	var region:=CampFlame.source_at(clock,seed_value)
	if not flame_cells.has(region):
		var expanded:=flame_image.get_region(region)
		expanded.resize(CampFlame.CELL.x*2,CampFlame.CELL.y*2,Image.INTERPOLATE_NEAREST)
		flame_cells[region]=expanded
	var layer:Image=flame_cells[region]
	_composite(result,layer,Rect2i(Vector2i.ZERO,layer.get_size()),(FIRE_AT-CampFlame.HEARTH)*2)
	if cooking:
		_composite_cauldron(result,CampCauldron.body(clock))
		_composite_cauldron(result,CampCauldron.front_flame(clock,seed_value),true)
	for spark in CampFlame.sparks(clock,seed_value,FIRE_AT*2):
		var pos:=Vector2i(spark.position/2.)*2
		var tint:=spark_image.get_pixel(spark.tone,0)
		var rect:=Rect2i(pos,Vector2i(2,2)).intersection(Rect2i(Vector2i.ZERO,result.get_size()))
		if rect.has_area(): result.fill_rect(rect,tint)
	if cooking:
		_composite_party(result,FIRE_AT.y,FIRE_AT.y+CampCauldron.RIGHT_FOOT.y)
		_composite_cauldron(result,CampCauldron.near(true))
		_composite_party(result,FIRE_AT.y+CampCauldron.RIGHT_FOOT.y,FIRE_AT.y+CampCauldron.LEFT_FOOT.y)
		_composite_cauldron(result,CampCauldron.near(false))
		_composite_party(result,FIRE_AT.y+CampCauldron.LEFT_FOOT.y,999)
	else:
		_composite_party(result,FIRE_AT.y,999)
	return result
