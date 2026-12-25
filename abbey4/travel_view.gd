extends Control
const Bindings=preload("res://input_bindings.gd")

signal navigate(destination: String)
signal disease_contracted
const StatusIcons=preload("res://status_icons.gd")
var diseased:=false
var status_display:Control

var knight := preload("res://wardrobe.gd").new()
const TorchFlame = preload("res://torch_flame.gd")
var censer_smoke:=preload("res://censer_smoke.gd").new()
var held_embers := {-1: TorchFlame.Emitter.new(9253), 1: TorchFlame.Emitter.new(78541)}
const EquipmentData = preload("res://equipment_data.gd")
const ActionHint=preload("res://action_hint.gd")
const MenuTheme=preload("res://menu_theme.gd")
const SettlementPopulation=preload("res://settlement_population.gd")
const SurfaceParty=preload("res://surface_party.gd")
const ContactShadow=preload("res://actor_contact_shadow.gd")
const HorseIdle=preload("res://horse_idle.gd")
const HorseArt=preload("res://horse_art.gd")
const HorseDrive=preload("res://horse_drive.gd")
const MAP_SIZE := Vector2(1280, 720)
const SETTLEMENT_SIZE := MAP_SIZE * 2.
const SETTLEMENT_MARGIN := Vector2(50,145)
const ORIGINAL_WALK_SPEED:=215.0
const WALK_SPEED:=ORIGINAL_WALK_SPEED*.5
const SETTLEMENT_WALK_SPEED:=ORIGINAL_WALK_SPEED*1.15
const INTERACTION_RADIUS := 112.0
const TEXT := Color("ddd3b9")
const MAP_HEADING_FONT=MenuTheme.HEADER
const MAP_HEADING_SIZE:=40
const ACCENT := Color("b49a68")
const OutdoorLight=preload("res://outdoor_light.gd")
const NIGHT_INK:=OutdoorLight.NIGHT_INK
const NIGHT_OPACITY:=OutdoorLight.NIGHT_OPACITY
var world_clock:Callable

# A single world/settlement photographic wash, drawn after scenery and
# before the labels and action hints. Standalone previews keep their ink.
func night_tint()->Color:
	if not world_clock.is_valid():return Color.TRANSPARENT
	return OutdoorLight.grade(float(world_clock.call()))

func _draw_environment_tint()->void:
	var tint:=night_tint()
	if tint.a>0.:draw_rect(Rect2(Vector2.ZERO,MAP_SIZE),tint)

const TOWN_LANDMARKS := [
	{"position": Vector2(587, 305), "label": "Armorer", "prompt": "Enter shop?", "destination": "shop"},
	{"position": Vector2(787, 304), "label": "Apothecary (closed)", "prompt": "The apothecary is closed.", "destination": ""},
	{"position": Vector2(984, 347), "label": "Tavern (closed)", "prompt": "The tavern is closed.", "destination": ""},
	{"position": Vector2(382, 505), "label": "Town gate", "prompt": "Leave town?", "destination": "world"},
	{"position": Vector2(1310, 305), "label": "Weaponsmith", "destination": "weaponsmith"},
	{"position": Vector2(1650, 305), "label": "Tailor", "destination": "tailor"},
	{"position": Vector2(2020, 305), "label": "Saddler", "destination": "saddler"},
	{"position": Vector2(2220, 760), "label": "Jeweler", "destination": "jeweler"},
	{"position": Vector2(1880, 760), "label": "Apothecary", "destination": "apothecary"},
	{"position": Vector2(1560, 760), "label": "Chandler", "destination": "chandler"},
	{"position": Vector2(1240, 760), "label": "General Goods", "destination": "general_goods"},
	{"position": Vector2(920, 1150), "label": "Cathedral", "destination": "cathedral"},
	{"position": Vector2(1700, 1150), "label": "Hospital", "destination": "hospital"},
]
const TOWN_ROADS := [
	Rect2(352,470,1920,82),Rect2(350,550,64,100),Rect2(540,286,90,184),
	Rect2(742,285,90,185),Rect2(944,328,80,142),Rect2(1270,286,80,184),
	Rect2(1610,286,80,184),Rect2(1980,286,80,184),Rect2(1200,552,80,270),
	Rect2(1200,780,1060,82),Rect2(1520,742,80,78),Rect2(1840,742,80,78),
	Rect2(2180,742,80,78),Rect2(1200,862,80,350),Rect2(750,1170,1140,82),
	Rect2(880,1132,80,80),Rect2(1660,1132,80,80),
]

var mode := "town"
var expedition_mode := false
var show_instructions := false
var inventory: EquipmentData
var player := Vector2(585, 484)
var map_extent := SETTLEMENT_SIZE
var camera_offset := Vector2.ZERO
var facing := Vector2.DOWN
var is_walking := false
var horse_owned:=false
var horse_coat:="brown"
var horse_phase:=0.
var mounted_idle:=HorseIdle.new()
var parked_idle:=HorseIdle.new()
# A local parked mount belongs to the active settlement, not another map
# coordinate space. Its exact position and delay are restored on resume.
var parked_mount:=Vector2.INF
var parked_mount_heading:=Vector2.DOWN
var parked_mount_delay:=0.
var elapsed := 0.0
const AtEase=preload("res://at_ease.gd")
var ease:=AtEase.new()
var entry_pending:=false
var surface_interact_armed:=false

func _input(event:InputEvent)->void:
	if AtEase.activity(event):
		ease.reset()
		if mounted_idle.active():mounted_idle.reset()
	# Match dungeon standalone-interaction semantics: release Ctrl (or its
	# remap) to activate, not the modifier press in a larger key chord.
	if not (event is InputEventKey or event is InputEventMouseButton) or event.is_echo():return
	if not _surface_entry_allowed():
		surface_interact_armed=false
		return
	var code:=int(event.physical_keycode) if event is InputEventKey else 0
	if Bindings.matches(event,"dismount") and can_toggle_mount():
		surface_interact_armed=false
		return
	var modifier:=code in [KEY_CTRL,KEY_ALT,KEY_SHIFT,KEY_META]
	var modifier_entry:=modifier and (Bindings.matches(event,"surface_interact") or Bindings.surface_alias(event,"pickup"))
	if not Bindings.surface_alias(event,"interact") and not modifier_entry:
		if event.is_pressed():surface_interact_armed=false
		return
	if event.is_pressed():
		surface_interact_armed=(not event.ctrl_pressed or code==KEY_CTRL) and (not event.alt_pressed or code==KEY_ALT) and (not event.shift_pressed or code==KEY_SHIFT) and (not event.meta_pressed or code==KEY_META)
	else:
		var armed:=surface_interact_armed
		surface_interact_armed=false
		if armed and _enter_nearest():get_viewport().set_input_as_handled()

func _notification(what:int)->void:
	if ease!=null and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED,NOTIFICATION_DISABLED,NOTIFICATION_ENABLED]:
		ease.reset()
		surface_interact_armed=false
		if what in [NOTIFICATION_DISABLED,NOTIFICATION_ENABLED]:queue_redraw()

func _advance_ease(dt:float,busy:bool)->void:
	ease.advance(dt,busy,inventory.body if inventory!=null else {})

func set_horse_owned(owned:bool,coat:Variant=null)->void:
	horse_owned=owned
	if coat!=null:horse_coat=HorseArt.normalize_coat(coat)
	if not owned:
		parked_mount=Vector2.INF
		parked_mount_delay=0.
	_sync_mount_contacts()

func _sync_mount_contacts()->void:
	mounted_idle.reset();parked_idle.reset()
	var mounted:=uses_horse()
	var lead_gap:float=HorseDrive.FOLLOWER_LEAD if mounted else 0.
	followers.reform(player,facing,lead_gap,_valid_party_position)
	if inhabitants!=null:
		inhabitants.player_contact_radius=HorseDrive.SETTLEMENT_BODY_RADIUS if mounted else SettlementPopulation.PLAYER_RADIUS
		inhabitants.player_contact_axis=facing if mounted else Vector2.ZERO
		inhabitants.bind_parked_mount(parked_mount,parked_mount_heading)
	ease.reset()
	queue_redraw()

func uses_horse()->bool:
	return horse_owned and not parked_mount.is_finite() and mode in ["world","town","village"]

func _settlement_mount_context()->bool:
	return horse_owned and mode in ["town","village"] and can_process() and _surface_entry_allowed()

func _parked_gap(at:Vector2)->float:
	return HorseDrive.settlement_gap(at,parked_mount,parked_mount_heading)

func _settlement_ground(at:Vector2)->bool:
	return at.is_finite() and Rect2(SETTLEMENT_MARGIN,map_extent-SETTLEMENT_MARGIN-Vector2(50,100)).grow(.001).has_point(at)

func _foot_clear(at:Vector2)->bool:
	if not _settlement_ground(at):return false
	for box:Rect2 in _settlement_obstacles():
		if box.grow(10.).has_point(at):return false
	return inhabitants==null or inhabitants.foot_position_clear(at)

func _clear_mount_link(from:Vector2,to:Vector2)->bool:
	# The local maps permit travelling within placeholder marker boxes.
	# Preserve that escape route, but do not step or mount through an
	# unrelated house or marker when both ends are outside the obstacle.
	for box:Rect2 in _settlement_obstacles():
		if box.has_point(from) or box.has_point(to):continue
		if Geometry2D.segment_intersects_segment(from,to,box.position,Vector2(box.end.x,box.position.y))!=null:return false
		if Geometry2D.segment_intersects_segment(from,to,Vector2(box.end.x,box.position.y),box.end)!=null:return false
		if Geometry2D.segment_intersects_segment(from,to,box.end,Vector2(box.position.x,box.end.y))!=null:return false
		if Geometry2D.segment_intersects_segment(from,to,Vector2(box.position.x,box.end.y),box.position)!=null:return false
	return true

func _dismount_position()->Vector2:
	# Prefer the visible (near/south) flank: in our elevated projection a
	# foot position directly behind a side-on horse appears to be sitting
	# on its saddle. Angled landings are next, then the opposite flank and
	# ends, so tight village paths and map edges still allow dismounting.
	var axis:=facing.normalized()
	if axis.length_squared()<.001:axis=Vector2.DOWN
	var side:=axis.orthogonal()
	if side.y<0.:side=-side
	var near_back:=(side-axis*.72).normalized()
	var near_front:=(side+axis*.72).normalized()
	var far_back:=(-side-axis*.72).normalized()
	var far_front:=(-side+axis*.72).normalized()
	var options:Array=[near_back,near_front,side] if side.y>.55 else [side,near_back,near_front]
	options.append_array([far_back,far_front,-axis,axis,-side])
	for direction:Vector2 in options:
		for distance:float in [44.,52.,60.,68.]:
			var at:=player+direction*distance
			if HorseDrive.settlement_gap(at,player,axis)<HorseDrive.SETTLEMENT_BODY_RADIUS+SettlementPopulation.PLAYER_RADIUS+.2:continue
			if _foot_clear(at) and _clear_mount_link(player,at):return at
	return Vector2.INF

func can_toggle_mount()->bool:
	if not _settlement_mount_context():return false
	if uses_horse():return _dismount_position().is_finite()
	if not parked_mount.is_finite() or player.distance_to(parked_mount)>HorseDrive.REMOUNT_RANGE:return false
	return _clear_mount_link(player,parked_mount)

func toggle_mount()->bool:
	if not can_toggle_mount():return false
	if uses_horse():
		var landing:=_dismount_position()
		parked_mount=player
		parked_mount_heading=facing.normalized() if facing.length_squared()>.001 else Vector2.DOWN
		parked_mount_delay=HorseDrive.GRAZE_DELAY
		player=landing
	else:
		player=parked_mount
		facing=parked_mount_heading
		parked_mount=Vector2.INF
		parked_mount_delay=0.
	horse_phase=0.
	is_walking=false
	surface_interact_armed=false
	_sync_mount_contacts()
	return true

func mount_action_hint()->String:
	if not can_toggle_mount():return ""
	var key:String=Bindings.hint("dismount")
	return "" if key=="Unbound" else key+(" to dismount" if uses_horse() else " to Mount")

func mount_snapshot()->Dictionary:
	if not parked_mount.is_finite() or mode not in ["town","village"]:return {}
	return {"position":parked_mount,"heading":parked_mount_heading,"graze_delay":parked_mount_delay}

func restore_parked_mount(state:Dictionary)->void:
	if not horse_owned or mode not in ["town","village"]:return
	var at:Variant=state.get("position")
	if not at is Vector2 or not _settlement_ground(at):return
	var axis:Variant=state.get("heading",Vector2.DOWN)
	parked_mount=at
	parked_mount_heading=axis.normalized() if axis is Vector2 and axis.is_finite() and axis.length_squared()>.001 else Vector2.DOWN
	parked_mount_delay=clampf(float(state.get("graze_delay",0.)),0.,HorseDrive.GRAZE_DELAY)
	_sync_mount_contacts()

func _parked_step(from:Vector2,requested:Vector2)->Vector2:
	# Standalone or test settlements need the same swept parked capsule
	# even when there are no resident actors in their population.
	if not parked_mount.is_finite():return requested
	var steps:=maxi(1,ceili(from.distance_to(requested)/3.))
	var stride:=(requested-from)/float(steps)
	var at:=from
	var minimum:=HorseDrive.SETTLEMENT_BODY_RADIUS+SettlementPopulation.PLAYER_RADIUS
	for i in steps:
		for axis:Vector2 in [stride,Vector2(stride.x,0.),Vector2(0.,stride.y)]:
			var next:=at+axis
			var gap:=_parked_gap(next)
			if gap>=minimum or gap>_parked_gap(at):
				at=next
				break
	return at

func _advance_horse(before:Vector2,dt:=0.,requested_motion:=false)->void:
	if uses_horse():
		horse_phase=fposmod(horse_phase+before.distance_to(player)/HorseDrive.STRIDE_DISTANCE,1.)
		mounted_idle.advance(dt,requested_motion or is_walking,false,true)
	elif parked_mount.is_finite():
		parked_idle.advance(dt,parked_mount_delay>0.,true)

func at_ease_active()->bool:
	return not uses_horse() and inventory!=null and not is_instance_valid(prompt_layer) and not is_walking and ease.active(inventory.body)
var landmarks: Array = []
var texture_marks: PackedVector2Array = []
var inhabitants: SettlementPopulation
var settlement_offers:Array[Dictionary]=[]
var party:Array=[]
var followers:=SurfaceParty.new()
var font := MenuTheme.FONT
var prompt_layer: CenterContainer
var pending_destination := ""
var balance: Label
var shop_status: Label
var buy_buttons := {}


func configure(view_mode: String, shared_inventory: EquipmentData, records:Array=[]) -> void:
	mode = view_mode
	inventory = shared_inventory
	party=records


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var view_theme := Theme.new()
	view_theme.default_font = font
	view_theme.default_font_size = 19
	view_theme.set_color("font_color", "Label", TEXT)
	theme = view_theme
	if mode == "shop":
		_build_shop()
		return
	# Peaceful maps do not have vitals meters. The same compact condition
	# medallion remains visible in the top-left without inventing bars.
	status_display=Control.new()
	status_display.size=Vector2(52.,54.)
	status_display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status_display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(status_display)
	status_display.draw.connect(func():StatusIcons.draw(status_display,Vector2(12.,14.),StatusIcons.active(false,diseased,false)))
	if mode == "world":
		return
	landmarks = _local_landmarks()
	if expedition_mode and mode=="town":
		landmarks = landmarks.duplicate(true)
		landmarks[1].label = "Provisioner"
		landmarks[1].prompt = "Buy provisions?"
		landmarks[1].destination = "supplies"
		landmarks[2].label = "Tavern"
		landmarks[2].prompt = "Rest at the tavern?"
		landmarks[2].destination = "tavern"
	var rng := RandomNumberGenerator.new()
	rng.seed = 347
	# Keep the original grain density across the four visible screens.
	for index in 840:
		texture_marks.append(Vector2(rng.randf_range(35,map_extent.x-35),rng.randf_range(115,map_extent.y-80)))
	settlement_scenery=_make_settlement_scenery()
	_update_camera()
	_populate_settlement(-1,_leper_test())
	set_party(party)


func _valid_party_position(at:Vector2)->bool:
	return _settlement_ground(at) and _building_clear(at,at) and _parked_gap(at)>=HorseDrive.SETTLEMENT_BODY_RADIUS+SettlementPopulation.FOOT_RADIUS

func set_party(records:Array)->void:
	party=records
	if mode=="shop": return
	followers.set_party(party,player,facing,_valid_party_position)
	queue_redraw()

func _advance_party(delta:float)->void:
	if not followers.actors.is_empty():
		followers.advance(player,facing,delta,_valid_party_position,parked_mount,parked_mount_heading,HorseDrive.SETTLEMENT_BODY_RADIUS+SettlementPopulation.FOOT_RADIUS)

func _motion() -> Vector2:
	return Vector2(
		int(Bindings.held("move_right")) -
			int(Bindings.held("move_left")),
		int(Bindings.held("move_down")) -
			int(Bindings.held("move_up"))
	).normalized()


func _process(delta: float) -> void:
	if mode == "shop" or is_instance_valid(prompt_layer):
		return
	var motion := _motion()
	var before:=player
	is_walking = motion != Vector2.ZERO
	_advance_ease(delta,is_walking)
	if is_walking:
		facing = motion
		var speed:=SETTLEMENT_WALK_SPEED*(HorseDrive.SETTLEMENT_SPEED_RATIO if uses_horse() else 1.)
		if uses_horse() and inventory!=null and inventory.has_method("horse_armored") and inventory.horse_armored():speed*=HorseDrive.ARMOR_SPEED_FACTOR
		var requested := (player + motion * speed * delta).clamp(SETTLEMENT_MARGIN,map_extent-Vector2(50,100))
		_move_settlement_player(requested)
	is_walking=not before.is_equal_approx(player)
	_advance_horse(before,delta,motion!=Vector2.ZERO)
	_update_camera()
	elapsed += delta
	parked_mount_delay=maxf(0.,parked_mount_delay-delta)
	_advance_party(delta)
	if inhabitants!=null: inhabitants.advance(minf(delta,.1),player)
	queue_redraw()


func _update_camera()->void:
	camera_offset=(player-MAP_SIZE*.5).clamp(Vector2.ZERO,map_extent-MAP_SIZE).snapped(Vector2(2,2))
	queue_redraw()

# Building footprint collision is sampled on the actual walking path.
# Old saved/debug positions inside a footprint can always walk out.
func _building_clear(from:Vector2,to:Vector2)->bool:
	for scenery:Dictionary in settlement_scenery:
		var box:Rect2=scenery.bounds.grow(10.)
		if box.has_point(to) and (from==to or not box.has_point(from)):return false
	return true

func _move_settlement_player(requested:Vector2)->void:
	if inhabitants!=null:
		inhabitants.player_contact_axis=facing if uses_horse() else Vector2.ZERO
		player=inhabitants.move_player(player,requested)
		return
	var steps:=maxi(1,ceili(player.distance_to(requested)/8.))
	var stride:=(requested-player)/float(steps)
	for i in steps:
		for step:Vector2 in [stride,Vector2(stride.x,0.),Vector2(0.,stride.y)]:
			if step.is_zero_approx():continue
			var target:=player+step
			if not _building_clear(player,target):continue
			player=_parked_step(player,target)
			break

func _pointer_at(event:InputEvent)->Vector2:
	var p:Vector2=event.position if event is InputEventMouse else get_tree().root.get_node("GamePointer").pointer_position
	return get_global_transform_with_canvas().affine_inverse()*p

func _surface_entry_allowed()->bool:
	return mode!="shop" and not is_instance_valid(prompt_layer) and not entry_pending and is_processing_input()

func _surface_enter_pressed(event:InputEvent)->bool:
	if not event.is_pressed() or event.is_echo():return false
	if event is InputEventWithModifiers and (event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed):return false
	return Bindings.matches(event,"surface_interact") or Bindings.surface_alias(event,"pickup")

func _enter_nearest()->bool:
	var nearby:=_nearest_landmark()
	if nearby.is_empty():return false
	_enter_landmark(nearby)
	return true

func _enter_landmark(landmark:Dictionary)->void:
	if entry_pending:return
	var destination:=str(landmark.get("destination",""))
	if destination.is_empty():
		# A genuinely closed location may still display its existing notice;
		# an enterable location never opens a confirmation dialog.
		_ask(landmark)
		return
	ease.reset()
	entry_pending=true
	pending_destination=destination
	navigate.emit(destination)

func clear_pending_entry()->void:
	entry_pending=false
	pending_destination=""
	surface_interact_armed=false

func _unhandled_input(event: InputEvent) -> void:
	if not _surface_entry_allowed(): return
	if not expedition_mode and Bindings.pressed(event,"dismount") and event is InputEventWithModifiers and not event.ctrl_pressed and not event.alt_pressed and not event.shift_pressed and not event.meta_pressed and toggle_mount():
		get_viewport().set_input_as_handled()
	elif _surface_enter_pressed(event):
		if _enter_nearest():get_viewport().set_input_as_handled()
	elif Bindings.pressed(event,"surface_point"):
		var point:=_pointer_at(event)*MAP_SIZE/size+camera_offset
		for landmark in landmarks:
			if _marker_rect(landmark.position).grow(9.0).has_point(point) and (not expedition_mode or player.distance_to(landmark.position)<INTERACTION_RADIUS):
				get_viewport().set_input_as_handled()
				_enter_landmark(landmark)
				break

func _nearest_landmark() -> Dictionary:
	var nearest := {}
	var shortest := INTERACTION_RADIUS
	for landmark in landmarks:
		var distance := player.distance_to(landmark.position)
		if distance < shortest:
			shortest = distance
			nearest = landmark
	return nearest


func _marker_rect(at: Vector2) -> Rect2:
	return Rect2(at - Vector2(26, 42), Vector2(52, 48))


func _draw() -> void:
	if mode == "shop" or size.x <= 0.0 or size.y <= 0.0:
		return
	var scale_factor := size / MAP_SIZE
	draw_set_transform(-camera_offset * scale_factor,0.,scale_factor)
	_draw_settlement_ground()
	_draw_settlement()
	draw_set_transform(Vector2.ZERO,0.,scale_factor)
	_draw_environment_tint()
	draw_set_transform(-camera_offset*scale_factor,0.,scale_factor)
	_draw_settlement_labels()
	draw_set_transform(Vector2.ZERO,0.,scale_factor)
	_draw_map_heading(_settlement_title(),Vector2(640,80 if expedition_mode else 70))
	_draw_npc_nameplate()
	_draw_travel_hint()
	if show_instructions:
		_draw_centered("WASD or arrows to move", Vector2(640, 682), 19, TEXT)


# Shared, deliberately simple settlement buildings. The authored house
# anchors are their ground-level facade edge, not the roof peak.
var settlement_scenery:Array[Dictionary]=[]
static func service_position(destination:String)->Vector2:
	for marker:Dictionary in TOWN_LANDMARKS:
		var id:String=marker.destination
		if marker.position==Vector2(787,304):id="supplies"
		elif marker.position==Vector2(984,347):id="tavern"
		if id==destination:return marker.position+Vector2(0,34)
	return Vector2.INF

func _local_landmarks()->Array:
	return TOWN_LANDMARKS.duplicate(true) if expedition_mode else TOWN_LANDMARKS.slice(0,4).duplicate(true)
func _settlement_title()->String:return "Town Map"
func _leper_test()->bool:return false
func _road_rects()->Array:return TOWN_ROADS
func _ground_color()->Color:return Color("414638")
func _house_record(at:Vector2,width:float,roof:Color,kind:="house")->Dictionary:
	return {"at":at,"width":width,"roof":roof,"kind":kind,"bounds":Rect2(at-Vector2(8,92),Vector2(width+16,104))}
func _make_settlement_scenery()->Array[Dictionary]:
	var houses:Array[Dictionary]=[]
	for marker:Dictionary in landmarks:
		if marker.destination=="world":continue
		var kind:String=marker.get("destination","")
		var width:=184. if kind in ["cathedral","hospital"] else 124.
		var at:Vector2=marker.position-Vector2(width*.5,30.)
		houses.append(_house_record(at,width,Color("594736") if kind!="cathedral" else Color("4d4e43"),kind))
	for record:Array in [[Vector2(180,300),112.,Color("554634")],[Vector2(635,930),124.,Color("504837")],[Vector2(320,925),112.,Color("68503a")],[Vector2(2090,1120),128.,Color("554634")],[Vector2(430,1150),112.,Color("504837")]]:
		houses.append(_house_record(record[0],record[1],record[2]))
	return houses
func _settlement_scenery()->Array[Dictionary]:return settlement_scenery
func _draw_settlement_ground()->void:
	draw_rect(Rect2(Vector2.ZERO,map_extent),_ground_color())
	var visible:=Rect2(camera_offset,MAP_SIZE).grow(6.)
	var roads:=_road_rects()
	for road:Rect2 in roads:
		if visible.intersects(road):draw_rect(road,Color("59533e"))
	for index in texture_marks.size():
		var point:=texture_marks[index].snapped(Vector2(2,2))
		if not visible.has_point(point):continue
		var color:=Color("515341") if index%3==0 else Color("343a2f")
		for road:Rect2 in roads:
			if road.has_point(point):color=Color("686047");break
		draw_rect(Rect2(point,Vector2(2+2*(index%3),2)),color)

func _settlement_obstacles()->Array[Rect2]:
	var boxes:Array[Rect2]=[]
	for marker:Dictionary in landmarks: boxes.append(_marker_rect(marker.position).grow(4.))
	for scenery:Dictionary in _settlement_scenery(): boxes.append(scenery.bounds)
	return boxes

func _populate_settlement(seed_value:=-1,leper_test:=false)->void:
	if mode not in ["town","village"]: return
	inhabitants=SettlementPopulation.new()
	inhabitants.player_path_clear=_building_clear
	inhabitants.bind_parked_mount(parked_mount,parked_mount_heading)
	var population_area:=Rect2(SETTLEMENT_MARGIN,(MAP_SIZE if leper_test else map_extent)-SETTLEMENT_MARGIN-Vector2(50,100))
	inhabitants.populate(mode=="town",population_area,_settlement_obstacles(),player,seed_value,settlement_offers,leper_test)
	inhabitants.leper_contacted.connect(_contract_disease)
	inhabitants.player_contact_radius=HorseDrive.SETTLEMENT_BODY_RADIUS if uses_horse() else SettlementPopulation.PLAYER_RADIUS
	inhabitants.player_contact_axis=facing if uses_horse() else Vector2.ZERO

func _contract_disease()->void:
	if diseased:return
	diseased=true
	if is_instance_valid(status_display):status_display.queue_redraw()
	disease_contracted.emit()

func _draw_settlement_scenery(scenery:Dictionary)->void:
	_house(scenery.at,scenery.width,scenery.roof)
	# Two restrained identifiers distinguish the wider civic buildings.
	if scenery.kind=="cathedral":
		var at:Vector2=scenery.at+Vector2(scenery.width*.5,-96)
		draw_rect(Rect2(at-Vector2(2,16),Vector2(4,20)),Color("a49670"))
		draw_rect(Rect2(at-Vector2(8,10),Vector2(16,4)),Color("a49670"))
	elif scenery.kind=="hospital":
		var at:Vector2=scenery.at+Vector2(scenery.width*.5,-40)
		draw_rect(Rect2(at-Vector2(2,6),Vector2(4,12)),Color("a2826a"))
		draw_rect(Rect2(at-Vector2(6,2),Vector2(12,4)),Color("a2826a"))

func _house(at: Vector2, width: float, roof: Color) -> void:
	# Native two-world-unit texels, not enlarged versions of the tiny
	# overland buildings. The facades are placeholders for later art.
	var height := 48.
	draw_rect(Rect2(at - Vector2(6,0), Vector2(width + 12, 12)), Color("292c22"))
	draw_rect(Rect2(at - Vector2(0,height),Vector2(width,height)), Color("6b6046"))
	draw_rect(Rect2(at - Vector2(0,8),Vector2(width,8)), Color("433b2b"))
	for x in range(0,int(width),24):
		draw_rect(Rect2(at + Vector2(x,-height),Vector2(4,height)), Color("383125"))
	draw_rect(Rect2(at + Vector2(0,-height),Vector2(width,4)), Color("443a2b"))
	draw_rect(Rect2(at + Vector2(width * .5-12,-28), Vector2(24,28)), Color("24251e"))
	draw_rect(Rect2(at + Vector2(width * .5-10,-26), Vector2(4,26)), Color("504332"))
	for y in range(0,42,2):
		var margin := floorf((width*.5+8)*float(y)/42./2.)*2.
		var shade:=roof.darkened(.24) if y%6==0 else roof
		draw_rect(Rect2(at+Vector2(-8+margin,-height-y-2),Vector2(width+16-2*margin,2)),shade)



# All contact shadows are on the ground, before sorted scenery and actors.
func _draw_surface_shadows(include_residents:=true)->void:
	if uses_horse():HorseArt.draw_surface_shadow(self,player,facing)
	else:ContactShadow.draw(self,player)
	if parked_mount.is_finite():HorseArt.draw_surface_shadow(self,parked_mount,parked_mount_heading)
	for actor:Dictionary in followers.actors:
		if not actor.pose.is_empty():ContactShadow.draw(self,actor.position,ContactShadow.FOLLOWER_SIZE)
	if include_residents and inhabitants!=null:
		for actor:Dictionary in inhabitants.actors:
			if not actor.pose.is_empty():ContactShadow.draw(self,actor.position,ContactShadow.FOLLOWER_SIZE)

func _draw_settlement()->void:
	_draw_surface_shadows()
	var ordered:Array[Dictionary]=[{"kind":"player","y":player.y}]
	if parked_mount.is_finite():ordered.append({"kind":"parked_horse","y":parked_mount.y})
	for actor:Dictionary in followers.actors: ordered.append({"kind":"follower","y":actor.position.y,"record":actor})
	for marker:Dictionary in landmarks:
		ordered.append({"kind":"marker","y":_marker_rect(marker.position).end.y,"record":marker})
	for scenery:Dictionary in _settlement_scenery():
		ordered.append({"kind":"scenery","y":scenery.bounds.end.y,"record":scenery})
	if inhabitants!=null:
		for actor:Dictionary in inhabitants.actors: ordered.append({"kind":"inhabitant","y":actor.position.y,"record":actor})
	ordered.sort_custom(func(a,b):return float(a.y)<float(b.y))
	var nearest:=_nearest_landmark()
	for entry:Dictionary in ordered:
		match entry.kind:
			"player": _draw_knight()
			"parked_horse":
				var pose:=parked_idle.pose(parked_mount_heading,horse_coat) if parked_idle.active() else HorseArt.pose(parked_mount_heading,false,0.,elapsed,horse_coat) if parked_mount_delay>0. else HorseArt.grazing_pose(parked_mount_heading,elapsed,horse_coat)
				HorseArt.draw(self,parked_mount,HorseArt.inventory_pose(pose,inventory))
			"follower": followers.draw_actor(self,entry.record)
			"inhabitant": inhabitants.draw_actor(self,entry.record)
			"scenery": _draw_settlement_scenery(entry.record)
			"marker":
				var marker:Dictionary=entry.record
				var box:=_marker_rect(marker.position)
				if marker.destination=="world":
					draw_rect(Rect2(marker.position-Vector2(28,4),Vector2(56,8)),Color("4b4838"))
				if nearest==marker:draw_rect(Rect2(marker.position-Vector2(14,2),Vector2(28,2)),ACCENT)
func _draw_settlement_labels()->void:
	# Marker text remains legible even when a figure briefly passes in front,
	# and belongs to the interface rather than the photographed scenery.
	for marker:Dictionary in landmarks:
		var box:=_marker_rect(marker.position)
		var center:=Vector2(box.get_center().x,box.end.y+24)
		var screen:=center-camera_offset
		var half_width:=font.get_string_size(marker.label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x*.5
		# Scrolling must not draw a service label over the fixed title,
		# clock or action hint, or truncate one against a viewport edge.
		if screen.y<106. or screen.y>655. or screen.x-half_width<16. or screen.x+half_width>MAP_SIZE.x-16.:continue
		_draw_centered(marker.label,center,17,TEXT)

const NAMEPLATE_FONT_SIZE:=16
const NAMEPLATE_FILL:=Color("23221ddd")
# GamePointer is the virtual, sensitivity-adjusted cursor also used for
# actual selection; convert its screen point with the same camera offset.
func hovered_npc(point:Vector2)->Dictionary:
	if inhabitants==null or mode not in ["town","village"] or not can_process() or is_instance_valid(prompt_layer) or entry_pending:return {}
	var actor:=inhabitants.actor_at(point)
	if actor.is_empty():return {}
	# Sorted opaque house fronts cover residents standing further north.
	# Exclude those visible surfaces instead of selecting hidden actors.
	for scenery:Dictionary in _settlement_scenery():
		if scenery.bounds.end.y<actor.position.y or not scenery.bounds.has_point(point):continue
		var at:Vector2=scenery.at
		var width:float=scenery.width
		if Rect2(at-Vector2(6,48),Vector2(width+12,60)).has_point(point):return {}
		var row:=ceilf((at.y-50.-point.y)/2.)*2.
		if row>=0. and row<42.:
			var margin:=floorf((width*.5+8.)*row/42./2.)*2.
			if Rect2(at+Vector2(-8.+margin,-50.-row),Vector2(width+16.-2.*margin,2.)).has_point(point):return {}
	return actor

func npc_nameplate(actor:Dictionary)->Dictionary:
	if actor.is_empty() or actor.get("display_name","").is_empty():return {}
	var label:String=actor.display_name
	var width:=ceilf(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,NAMEPLATE_FONT_SIZE).x/2.)*2.
	var foot:Vector2=Vector2(actor.position).snapped(Vector2(2,2))-camera_offset
	var box_size:=Vector2(width+16.,26.)
	var top:=Vector2(foot.x-box_size.x*.5,foot.y+10.).snapped(Vector2(2,2))
	# Keep long names readable at viewport edges; the usual anchor remains
	# directly beneath the actual feet, and never scales with the terrain.
	top.x=clampf(top.x,4.,MAP_SIZE.x-box_size.x-4.)
	top.y=clampf(top.y,4.,MAP_SIZE.y-box_size.y-4.)
	return {"rect":Rect2(top,box_size),"label":label}

func pointer_npc()->Dictionary:
	if not can_process() or not is_inside_tree() or size.x<=0. or size.y<=0.:return {}
	var pointer=get_tree().root.get_node_or_null("GamePointer")
	if pointer==null or not pointer.pointer_is_visible():return {}
	var local:=get_global_transform_with_canvas().affine_inverse()*Vector2(pointer.pointer_position)
	return hovered_npc(local*MAP_SIZE/size+camera_offset)

func _draw_npc_nameplate()->void:
	var plate:=npc_nameplate(pointer_npc())
	if plate.is_empty():return
	var rect:Rect2=plate.rect
	draw_rect(rect,NAMEPLATE_FILL)
	MenuTheme.draw_native_text(self,font,rect.position+Vector2(8.,18.),plate.label,NAMEPLATE_FONT_SIZE,TEXT)

func interaction_hint_lines()->Array:
	if mode=="shop" or is_instance_valid(prompt_layer) or entry_pending: return []
	var landmark:=_nearest_landmark()
	var lines:Array=[]
	if not landmark.is_empty():lines.append("%s  |  %s or %s" % [landmark.label,Bindings.hint("surface_interact"),"click" if Bindings.hint("surface_point")=="Left mouse" else Bindings.hint("surface_point")])
	var mount_hint:=mount_action_hint()
	if not mount_hint.is_empty():lines.append(mount_hint)
	return lines

func _draw_travel_hint()->void:
	ActionHint.draw_lines(self,font,interaction_hint_lines(),TEXT)

# Only the settlement location title uses the display face. Service
# markers, date and interaction hints retain the readable small-text font.
func _draw_map_heading(label:String,center:Vector2)->void:
	var width:=MAP_HEADING_FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,MAP_HEADING_SIZE).x
	MenuTheme.draw_native_text(self,MAP_HEADING_FONT,center-Vector2(width*.5,0),label,MAP_HEADING_SIZE,TEXT)

func _draw_centered(label: String, center: Vector2, height: int, color: Color) -> void:
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	MenuTheme.draw_native_text(self,font,center-Vector2(width*.5,0),label,height,color)


func _draw_knight() -> void:
	var mounted:=uses_horse()
	var clip := "Idle" if mounted else ("Walk" if is_walking else ("AtEase" if at_ease_active() else "Idle"))
	var heading := posmod(roundi(facing.angle() * 8 / TAU), 8)
	var frame := 0 if clip=="AtEase" else floori(elapsed * (12.0 if clip=="Walk" else 3.0)) % int(knight.CLIPS[clip])
	var ground:=player.snapped(Vector2.ONE*ContactShadow.CELL)
	var foot:=ground
	var horse:Dictionary={}
	if mounted:
		horse=mounted_idle.pose(facing,horse_coat) if mounted_idle.active() and not is_walking else HorseArt.pose(facing,is_walking,horse_phase,elapsed,horse_coat)
		horse=HorseArt.inventory_pose(horse,inventory)
		HorseArt.draw(self,ground,horse)
		foot+=Vector2(horse.rider)
	knight.mounted_heading=heading if mounted else -1
	knight.mount_cape_frame=int(horse.frame) if mounted else -1
	knight.mount_stirrups=horse.stirrups if mounted else PackedVector2Array()
	if inventory:
		knight.look.merge(inventory.appearance, true)
		knight.equip(inventory.body,inventory.accessories)
		knight.lantern_lit=inventory.is_lit("lantern")
	knight.render(clip, frame, heading, elapsed)
	# Wardrobe already updates this native texture on pose change. The map
	# draws at exact integer pitch with nearest filtering; no duplicate 2x
	# texture or per-pose upload is needed.
	draw_texture_rect(knight.art, Rect2(foot-Vector2(knight.ANCHOR)*2.,knight.art.get_size()*2.),false)
	if mounted:
		HorseArt.draw(self,ground,horse,true)
		var profile:=HorseArt.far_polearm_overlay(ground,foot,horse,knight)
		if not profile.is_empty():draw_texture_rect(profile.ink,HorseArt.far_polearm_rect(ground,profile),false)
		if knight.mounted_shield_box.has_area():draw_texture_rect(knight.mounted_shield_art,knight.mounted_shield_rect(foot),false)
	var lit_censer_hands:Array=[]
	if inventory:
		for hand in ["right_arm","left_arm"]:
			var id:String=inventory.body.get(hand,"")
			if inventory.catalog_id(id)=="censer" and inventory.censer_lit(id):lit_censer_hands.append(1 if hand=="right_arm" else -1)
	censer_smoke.draw(self,elapsed,foot,knight,true,lit_censer_hands)
	for hand in held_embers:
		var visible:bool=knight.torch_cores.has(hand)
		var core:=foot+Vector2(knight.torch_cores.get(hand,Vector2.ZERO))*2.
		for spark in held_embers[hand].update(elapsed,core,visible,player.y):
			draw_texture_rect_region(TorchFlame.SPARKS,Rect2(spark.position,Vector2(2,2)),
				Rect2(Vector2(spark.tone,0),Vector2.ONE))
func _ask(landmark: Dictionary) -> void:
	if not str(landmark.get("destination","")).is_empty():
		_enter_landmark(landmark)
		return
	ease.reset()
	pending_destination = ""
	prompt_layer = CenterContainer.new()
	add_child(prompt_layer)
	prompt_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()
	var content := _panel(prompt_layer, 418)
	var message := _label(landmark.prompt, 25)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(message)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	var okay := _button("OK", func(): dismiss_prompt())
	buttons.add_child(okay)
	okay.grab_focus()


func dismiss_prompt() -> bool:
	if not is_instance_valid(prompt_layer):
		return false
	prompt_layer.queue_free()
	prompt_layer.hide()
	prompt_layer = null
	pending_destination = ""
	queue_redraw()
	return true


func _confirm() -> void:
	# Legacy callers cannot emit a second navigation after direct entry.
	dismiss_prompt()


func _build_shop() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := _panel(center, 610)
	content.add_child(_label("Armorer", 32))
	balance = _label("", 20)
	balance.add_theme_color_override("font_color",MenuTheme.GOLD)
	content.add_child(balance)
	if inventory:
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size.y=416
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		content.add_child(scroll)
		var stock := VBoxContainer.new()
		stock.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		stock.add_theme_constant_override("separation",10)
		scroll.add_child(stock)
		for item in inventory.shop_items():
			_add_stock(stock, item)
		inventory.changed.connect(_refresh_shop)
	shop_status = _label("", 17)
	shop_status.custom_minimum_size.y = 25
	content.add_child(shop_status)
	content.add_child(_button("Back to Town", func(): navigate.emit("town")))
	_refresh_shop()


func _add_stock(content: VBoxContainer, item: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	content.add_child(row)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	details.add_child(_label(item.label, 21))
	var buy := _button("", _purchase.bind(item))
	buy.custom_minimum_size.x = 142
	row.add_child(buy)
	buy_buttons[item.id] = buy


func _purchase(item: Dictionary) -> void:
	if inventory.acquisition_owns(item.id):
		shop_status.text = "%s repaired." % item.label if inventory.repair(item.id) else "Repair unavailable."
	elif inventory.buy(item.id):
		shop_status.text = "%s added to your backpack." % item.label
	else:
		shop_status.text = "Purchase unavailable."


func _refresh_shop() -> void:
	if not inventory:
		balance.text = "Inventory unavailable"
		return
	balance.text = "Gold  %d" % inventory.gold
	for item in inventory.shop_items():
		var buy: Button = buy_buttons[item.id]
		var owned: bool = inventory.acquisition_owns(item.id)
		var repair_cost:int=inventory.repair_price(item.id)
		buy.text = ("Repair %d gold" % repair_cost if repair_cost>0 else "Owned") if owned else "%d gold" % item.price
		buy.disabled = (repair_cost<=0 or inventory.gold<repair_cost) if owned else inventory.gold < item.price


func _panel(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	var style:=MenuTheme.window()
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	style.content_margin_left = 22
	style.content_margin_right = 22
	panel.add_theme_stylebox_override("panel",style)
	panel.theme=MenuTheme.make(19)
	parent.add_child(panel)
	MenuTheme.attach(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 13)
	panel.add_child(content)
	return content


func _label(words: String, height: int) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", height)
	if height>=30: MenuTheme.heading(label,height)
	return label


func _button(words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(98, 36)
	button.pressed.connect(action)
	return button
