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
const SettlementLayout=preload("res://settlement_layout.gd")
const SettlementPopulation=preload("res://settlement_population.gd")
const SettlementChatter=preload("res://settlement_chatter.gd")
const SurfaceParty=preload("res://surface_party.gd")
const ContactShadow=preload("res://actor_contact_shadow.gd")
const HorseIdle=preload("res://horse_idle.gd")
const HorseArt=preload("res://horse_art.gd")
const HorseDrive=preload("res://horse_drive.gd")
const GroundDust=preload("res://ground_dust.gd")
const LOCAL_BRAKE_DECEL:=690. # a short, controlled cobbled-street coast
const MAP_SIZE := Vector2(1280, 720)
const SETTLEMENT_SIZE := MAP_SIZE * 2.
# One native texel spans 2 world units, so the lowest scale is exactly
# one logical screen pixel per texel and higher steps stay integer.
const SETTLEMENT_ZOOMS: Array[float] = [.5, 1., 2., 3.]
const SETTLEMENT_LABEL_SIZE := 17
const SETTLEMENT_LABEL_FILL := Color("23221ddd")
const SETTLEMENT_LABEL_AREA := Rect2(16.,104.,1248.,544.)
const SETTLEMENT_MARGIN := Vector2(50,145)
const ORIGINAL_WALK_SPEED:=215.0
const MOUNTED_WORLD_WALK_BASE:=ORIGINAL_WALK_SPEED*.5
const WALK_SPEED:=MOUNTED_WORLD_WALK_BASE*1.15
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
	{"position": Vector2(1700, 1150), "label": "Cloister", "destination": "hospital"},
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
var settlement_zoom := 1.
var native_layout:Dictionary={}
var walk_bounds:=Rect2()
var physical_obstacles:Array[Rect2]=[]
# Visible textures load lazily on entry/scroll and are retained by this stage.
var scenery_textures:Dictionary={}
var scenery_alpha:Dictionary={}
var scenery_alpha_order:Array[String]=[]
# Only service art is retained for the exact cropped visibility test.
var service_label_images:Dictionary={}
var service_label_visibility:Dictionary={}
var service_label_view:=Rect2()
var scenery_fades:Dictionary={}
const OCCLUSION_ALPHA:=.24
const OCCLUSION_SPEED:=5.5
var facing := Vector2.DOWN
var is_walking := false
var horse_owned:=false
var horse_coat:="brown"
var horse_phase:=0.
var settlement_mount_velocity:=Vector2.ZERO
var settlement_mount_braking:=false
var settlement_brake_distance:=GroundDust.STEP
var settlement_dust:=GroundDust.new()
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
		if not armed:return
		# The shared primary interaction (Left Ctrl by default) leaves a
		# peaceful settlement anywhere, on foot or mounted. Its ordinary
		# World Map behavior and explicit surface remap precedence remain.
		if mode in ["town","village"] and Bindings.surface_alias(event,"interact"):
			_enter_landmark({"destination":"world"})
			get_viewport().set_input_as_handled()
		elif _enter_nearest():get_viewport().set_input_as_handled()

func _notification(what:int)->void:
	if ease!=null and what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED,NOTIFICATION_DISABLED,NOTIFICATION_ENABLED]:
		ease.reset()
		surface_interact_armed=false
		_clear_settlement_momentum()
		if what in [NOTIFICATION_DISABLED,NOTIFICATION_ENABLED]:queue_redraw()

func _advance_ease(dt:float,busy:bool)->void:
	ease.advance(dt,busy,inventory.body if inventory!=null else {})

func set_horse_owned(owned:bool,coat:Variant=null)->void:
	horse_owned=owned
	if coat!=null:horse_coat=HorseArt.normalize_coat(coat)
	if not owned:
		parked_mount=Vector2.INF
		parked_mount_delay=0.
	elif not native_layout.is_empty() and not parked_mount.is_finite():
		var safe:=_safe_position(player,true,facing)
		if safe.is_finite():player=safe;_update_camera()
	_sync_mount_contacts()

func _sync_mount_contacts()->void:
	_clear_settlement_momentum()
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
	return horse_owned and not parked_mount.is_finite() and mode in ["world","town","village","monastery"]

func _settlement_mount_context()->bool:
	return horse_owned and mode in ["town","village","monastery"] and can_process() and _surface_entry_allowed()

func _parked_gap(at:Vector2)->float:
	return HorseDrive.settlement_gap(at,parked_mount,parked_mount_heading)

func _settlement_ground(at:Vector2)->bool:
	return at.is_finite() and _walking_bounds().grow(.001).has_point(at)

func _foot_clear(at:Vector2)->bool:
	if not _settlement_ground(at):return false
	if native_layout.is_empty():
		for box:Rect2 in _settlement_obstacles():
			if box.grow(10.).has_point(at):return false
	elif not _scenery_clear(at,at):return false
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
	if is_inside_tree():get_tree().call_group("soundscape","play","horse",-15.)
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
	if not parked_mount.is_finite() or mode not in ["town","village","monastery"]:return {}
	return {"position":parked_mount,"heading":parked_mount_heading,"graze_delay":parked_mount_delay}

func restore_parked_mount(state:Dictionary)->void:
	if not horse_owned or mode not in ["town","village","monastery"]:return
	var at:Variant=state.get("position")
	if not at is Vector2 or not at.is_finite():return
	var axis:Variant=state.get("heading",Vector2.DOWN)
	parked_mount_heading=axis.normalized() if axis is Vector2 and axis.is_finite() and axis.length_squared()>.001 else Vector2.DOWN
	if not native_layout.is_empty():
		at=_safe_position(at,true,parked_mount_heading,player)
		if not at.is_finite():return
	elif not _settlement_ground(at):return
	parked_mount=at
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
var chatter: SettlementChatter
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
	if native_layout.is_empty():
		prepare_settlement(Vector2.INF if player==Vector2(585,484) else player)
	landmarks = _local_landmarks()
	if expedition_mode and mode=="town":
		landmarks = landmarks.duplicate(true)
		landmarks[1].label = "Provisioner"
		landmarks[1].prompt = "Buy provisions?"
		landmarks[1].destination = "supplies"
		landmarks[2].label = "Tavern"
		landmarks[2].prompt = "Rest at the tavern?"
		landmarks[2].destination = "tavern"
	if native_layout.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 347
		# Old missing-art fallback remains available for stripped previews.
		for index in 840:
			texture_marks.append(Vector2(rng.randf_range(35,map_extent.x-35),rng.randf_range(115,map_extent.y-80)))
	settlement_scenery=_make_settlement_scenery()
	_update_camera()
	_populate_settlement(-1,_leper_test())
	set_party(party)


func _valid_party_position(at:Vector2)->bool:
	return _settlement_ground(at) and _scenery_clear(at,at) and _parked_gap(at)>=HorseDrive.SETTLEMENT_BODY_RADIUS+SettlementPopulation.FOOT_RADIUS and (inhabitants==null or inhabitants.ambient.clear_step(at,at,SettlementPopulation.FOOT_RADIUS))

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


func _clear_settlement_momentum()->void:
	settlement_mount_velocity=Vector2.ZERO
	settlement_mount_braking=false
	settlement_brake_distance=GroundDust.STEP

func _local_dust_site(at:Vector2)->bool:
	if not _walking_bounds().has_point(at):return false
	if not native_layout.is_empty() and not _settlement_ground(at):return false
	for box:Rect2 in physical_obstacles:
		if box.has_point(at):return false
	return true

func _local_braking_dust(before:Vector2,after:Vector2,axis:Vector2)->void:
	var cadence:=GroundDust.cadence(settlement_brake_distance,maxf(0.,(after-before).dot(axis)))
	settlement_brake_distance=cadence.y
	for i in int(cadence.x):
		var hoof:=before.lerp(after,float(i+1)/float(cadence.x+1))-axis*19.
		for sign_value:float in [-1.,1.]:
			settlement_dust.emit(hoof+axis.orthogonal()*8.*sign_value,axis,.72,true,"horse",_local_dust_site,sign_value)

func _advance_settlement_motion(motion:Vector2,delta:float)->void:
	if delta<=0.:return
	var mounted:=uses_horse()
	var speed:=SETTLEMENT_WALK_SPEED*(HorseDrive.SETTLEMENT_SPEED_RATIO if mounted else 1.)
	if mounted and inventory!=null and inventory.has_method("horse_armored") and inventory.horse_armored():speed*=HorseDrive.ARMOR_SPEED_FACTOR
	var area:=_walking_bounds()
	var before:=player
	if not motion.is_zero_approx():
		# Held steering and its collision path remain immediate, as before.
		if native_layout.is_empty() or not mounted or _scenery_clear(player,player,true,motion):facing=motion
		_move_settlement_player((player+motion*speed*delta).clamp(area.position,area.end))
		_clear_settlement_momentum()
		if mounted:
			settlement_mount_velocity=motion*clampf((player-before).dot(motion)/delta,0.,speed)
	elif mounted:
		var prior:=settlement_mount_velocity.length()
		if (settlement_mount_braking or prior>=speed*.58) and prior>1.:
			settlement_mount_braking=true
			var axis:=settlement_mount_velocity.normalized()
			var duration:=minf(delta,prior/LOCAL_BRAKE_DECEL)
			var next:=maxf(0.,prior-LOCAL_BRAKE_DECEL*duration)
			var travel:=(prior+next)*.5*duration
			_move_settlement_player((player+axis*travel).clamp(area.position,area.end))
			_local_braking_dust(before,player,axis)
			# Stop against the actual collision-resolved path. Side slips,
			# a building, a resident or the boundary cannot replenish energy.
			var moved:=player-before
			if moved.dot(axis)<travel-.25 or absf(moved.cross(axis))>.25 or next<=1.:
				_clear_settlement_momentum()
			else:settlement_mount_velocity=axis*next
		else:_clear_settlement_momentum()
	else:_clear_settlement_momentum()

func _process(delta: float) -> void:
	if mode == "shop" or is_instance_valid(prompt_layer) or entry_pending:
		_clear_settlement_momentum()
		return
	var motion := _motion()
	var before:=player
	is_walking = motion != Vector2.ZERO or settlement_mount_braking
	_advance_ease(delta,is_walking)
	settlement_dust.advance(delta)
	_advance_settlement_motion(motion,delta)
	is_walking=not before.is_equal_approx(player)
	_advance_horse(before,delta,motion!=Vector2.ZERO)
	_update_camera()
	elapsed += delta
	parked_mount_delay=maxf(0.,parked_mount_delay-delta)
	_advance_party(delta)
	if inhabitants!=null: inhabitants.advance(minf(delta,.1),player)
	_advance_scenery_fades(delta)
	_advance_chatter(delta)
	queue_redraw()


func settlement_viewport()->Rect2:
	return Rect2(camera_offset,MAP_SIZE/settlement_zoom)

func settlement_world_to_screen(point:Vector2)->Vector2:
	return (point-camera_offset)*settlement_zoom

func settlement_screen_to_world(point:Vector2)->Vector2:
	return point/settlement_zoom+camera_offset

func _update_camera()->void:
	var span:=settlement_viewport().size
	# 1280 is not divisible by six screen pixels at 3x. Clamp to
	# the last whole native cell before the edge instead of rounding
	# past the map and revealing a narrow unpainted strip.
	var limit:=((map_extent-span).max(Vector2.ZERO)/2.).floor()*2.
	camera_offset=(player-span*.5).snapped(Vector2(2,2)).clamp(Vector2.ZERO,limit)
	queue_redraw()

func _change_settlement_zoom(step:int)->void:
	var index:=SETTLEMENT_ZOOMS.find(settlement_zoom)
	settlement_zoom=SETTLEMENT_ZOOMS[clampi(index+step,0,SETTLEMENT_ZOOMS.size()-1)]
	_update_camera()

# Building footprint collision is sampled on the actual walking path.
# Old saved/debug positions inside a footprint can always walk out.
func _building_clear(from:Vector2,to:Vector2)->bool:
	return _scenery_clear(from,to,uses_horse(),facing)

func _walking_bounds()->Rect2:
	return walk_bounds if walk_bounds.has_area() else Rect2(SETTLEMENT_MARGIN,map_extent-SETTLEMENT_MARGIN-Vector2(50,100))

func _scenery_clear(from:Vector2,to:Vector2,mounted:=false,heading:=Vector2.DOWN)->bool:
	if native_layout.is_empty():
		for scenery:Dictionary in settlement_scenery:
			var box:Rect2=scenery.bounds.grow(10.)
			if box.has_point(to) and (from==to or not box.has_point(from)):return false
		return true
	if not _settlement_ground(to):return false
	# As with pedestrian contact, compare ground-space circles after depth
	# foreshortening. The mount tests its complete longitudinal capsule,
	# not a rider-center point that lets its head clip.
	var radius:=HorseDrive.SETTLEMENT_BODY_RADIUS if mounted else SettlementPopulation.PLAYER_RADIUS
	var aspect:=HorseDrive.SETTLEMENT_ASPECT
	var axis:Vector2=(heading/aspect).normalized()*aspect if mounted else Vector2.ZERO
	if mounted and axis.is_zero_approx():axis=Vector2.DOWN*aspect
	var half:=HorseDrive.SETTLEMENT_HALF_LENGTH if mounted else 0.
	var reach:=Vector2(absf(axis.x),absf(axis.y))*half+aspect*radius
	var region:=Rect2(to-reach,reach*2.)
	if not _walking_bounds().grow(.01).encloses(region):return false
	for obstacle:Rect2 in physical_obstacles:
		if not obstacle.intersects(region,true):continue
		var padded:=obstacle.grow_individual(radius,radius*aspect.y,radius,radius*aspect.y)
		if _capsule_hits_box(to,axis*half,padded):
			# Debug/older positions inside an obstacle may leave monotonically,
			# but a clear position never enters one. Native saves are migrated
			# before movement, so this is strictly an emergency escape route.
			if from==to or not _capsule_hits_box(from,axis*half,padded):return false
			if _box_inside_depth(to,padded)>=_box_inside_depth(from,padded):return false
	return true

static func _box_inside_depth(at:Vector2,box:Rect2)->float:
	return minf(minf(at.x-box.position.x,box.end.x-at.x),minf(at.y-box.position.y,box.end.y-at.y))

static func _capsule_hits_box(center:Vector2,axis:Vector2,box:Rect2)->bool:
	if axis.is_zero_approx():return box.has_point(center)
	# A straight longitudinal capsule versus a conservative rectangular
	# expansion: test the entire segment, including grazing corners.
	var a:=center-axis
	var b:=center+axis
	if box.has_point(a) or box.has_point(b) or box.has_point(center):return true
	var top_right:=Vector2(box.end.x,box.position.y)
	var bottom_left:=Vector2(box.position.x,box.end.y)
	return Geometry2D.segment_intersects_segment(a,b,box.position,top_right)!=null or Geometry2D.segment_intersects_segment(a,b,top_right,box.end)!=null or Geometry2D.segment_intersects_segment(a,b,box.end,bottom_left)!=null or Geometry2D.segment_intersects_segment(a,b,bottom_left,box.position)!=null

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
	return mode!="shop" and not is_instance_valid(prompt_layer) and not entry_pending and is_processing_input() and can_process()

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
	_clear_settlement_momentum()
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
	if mode in ["town","village","monastery"] and event.is_pressed() and not event.is_echo() and (Bindings.matches(event,"zoom_in") or Bindings.matches(event,"zoom_out")):
		_change_settlement_zoom(1 if Bindings.matches(event,"zoom_in") else -1)
		get_viewport().set_input_as_handled()
		return
	if not expedition_mode and Bindings.pressed(event,"dismount") and event is InputEventWithModifiers and not event.ctrl_pressed and not event.alt_pressed and not event.shift_pressed and not event.meta_pressed and toggle_mount():
		get_viewport().set_input_as_handled()
	elif _surface_enter_pressed(event):
		if _enter_nearest():get_viewport().set_input_as_handled()
	elif Bindings.pressed(event,"surface_point"):
		var screen:=_pointer_at(event)*MAP_SIZE/size
		var hit:=_pointed_settlement_label(screen)
		if not hit.is_empty():
			# Visible distant service titles remain informative, but a
			# click on one cannot accidentally select scenery beneath it.
			get_viewport().set_input_as_handled()
			if not expedition_mode or player.distance_to(hit.position)<INTERACTION_RADIUS:_enter_landmark(hit)
			return
		hit=_pointed_landmark(settlement_screen_to_world(screen))
		if not hit.is_empty():
			get_viewport().set_input_as_handled()
			_enter_landmark(hit)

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
	var world_scale:=scale_factor*settlement_zoom
	draw_set_transform(-camera_offset*world_scale,0.,world_scale)
	_draw_settlement_ground()
	_draw_settlement()
	draw_set_transform(Vector2.ZERO,0.,scale_factor)
	_draw_environment_tint()
	var labels:=settlement_labels()
	_draw_settlement_labels(labels)
	_draw_chatter(labels)
	_draw_map_heading(_settlement_title(),Vector2(640,80 if expedition_mode else 70))
	_draw_npc_nameplate()
	_draw_travel_hint()
	if show_instructions:
		_draw_centered("WASD or arrows to move  |  %s / %s to zoom" % [Bindings.hint("zoom_in"),Bindings.hint("zoom_out")], Vector2(640, 682), 19, TEXT)


# Shared, deliberately simple settlement buildings. The authored house
# anchors are their ground-level facade edge, not the roof peak.
var settlement_scenery:Array[Dictionary]=[]
static func service_position(destination:String)->Vector2:
	var authored:=SettlementLayout.service("town",destination)
	if authored.is_finite():return authored
	for marker:Dictionary in TOWN_LANDMARKS:
		var id:String=marker.destination
		if marker.position==Vector2(787,304):id="supplies"
		elif marker.position==Vector2(984,347):id="tavern"
		if id==destination:return marker.position+Vector2(0,34)
	return Vector2.INF

# Load only after a local settlement is selected; also available before
# _ready so a remembered rider/horse is recovered against the true layout.
static func town_entry_position()->Vector2:
	var authored:=SettlementLayout.entry("town")
	return authored if authored.is_finite() else Vector2(585,484)

func prepare_settlement(requested:=Vector2.INF,legacy:=false,dismounted:=false)->void:
	if mode not in ["town","village","monastery"]:return
	native_layout=SettlementLayout.read(mode)
	if native_layout.is_empty():return
	map_extent=native_layout.extent
	walk_bounds=native_layout.walk_bounds
	physical_obstacles.assign(native_layout.obstacles)
	var target:=requested if requested.is_finite() else _native_entry()
	if legacy and requested.is_finite():target=migrate_settlement_position(target)
	player=_safe_position(target,uses_horse() and not dismounted,facing)
	if not player.is_finite():player=_native_entry()

func reload_settlement_layout()->bool:
	if mode not in ["town","village"]:return false
	SettlementLayout.invalidate(mode)
	var updated:=SettlementLayout.read(mode)
	if updated.is_empty():return false
	var previous:=native_layout
	var old_player:=player
	var old_parked:=parked_mount
	native_layout=updated;map_extent=updated.extent;walk_bounds=updated.walk_bounds
	physical_obstacles.assign(updated.obstacles)
	# Validate both live ground anchors before changing any actor or cache.
	var safe:=_safe_position(player,uses_horse(),facing)
	if not safe.is_finite():
		native_layout=previous;map_extent=previous.extent;walk_bounds=previous.walk_bounds
		physical_obstacles.assign(previous.obstacles);return false
	player=safe
	if old_parked.is_finite():
		safe=_safe_position(old_parked,true,parked_mount_heading,player)
		if not safe.is_finite():
			player=old_player;native_layout=previous;map_extent=previous.extent;walk_bounds=previous.walk_bounds
			physical_obstacles.assign(previous.obstacles);return false
		parked_mount=safe
	landmarks=_local_landmarks()
	settlement_scenery=_make_settlement_scenery()
	scenery_textures.clear();scenery_alpha.clear();scenery_alpha_order.clear();scenery_fades.clear()
	service_label_images.clear();service_label_visibility.clear()
	if inhabitants!=null:
		inhabitants.obstacles.clear()
		for obstacle:Rect2 in physical_obstacles:inhabitants.obstacles.append(obstacle.grow(SettlementPopulation.FOOT_RADIUS))
		inhabitants.approach_grid=null
		if not _leper_test():inhabitants.resident_spawns.assign(updated.resident_spawns)
		inhabitants.bind_parked_mount(parked_mount,parked_mount_heading)
		inhabitants.recover_ambient(player,updated)
		for actor:Dictionary in inhabitants.actors:
			if inhabitants._mounted(actor):continue
			if actor.has("approach_path"):actor.approach_path=PackedVector2Array();actor.approach_replan=0.
			if not inhabitants._blocked(actor.position):continue
			var at:=inhabitants._spot(player)
			if at.is_finite():actor.position=at
	for actor:Dictionary in followers.actors:
		if _valid_party_position(actor.position):continue
		var at:=_safe_position(actor.position,false,facing)
		if _valid_party_position(at):actor.position=at
		else:
			# The mount's own orientation defines clearance, not the
			# follower's heading. Reuse an existing clear spawn witness.
			for candidate:Vector2 in updated.resident_spawns:
				if _valid_party_position(candidate):actor.position=candidate;break
	followers.reset(player,facing,_valid_party_position,true)
	_update_camera();queue_redraw()
	return true

func _native_entry()->Vector2:
	return SettlementLayout.entry(mode,_leper_test())

func layout_version()->int:
	return 0 if native_layout.is_empty() else SettlementLayout.VERSION

func migrate_settlement_position(at:Vector2)->Vector2:
	if native_layout.is_empty() or not at.is_finite():return at
	# Older placeholder coordinates are a different coordinate space.
	# Keep an old shop vicinity tied to the same actual shop, otherwise
	# map the former relative extent and recover against real footprints.
	var old_sites:=_legacy_sites()
	var closest:Dictionary={}
	var gap:=180.
	for site:Dictionary in old_sites:
		var distance:=at.distance_to(site.position)
		if distance<gap:closest=site;gap=distance
	if not closest.is_empty():
		var new_at:=SettlementLayout.service(mode,closest.destination)
		if new_at.is_finite():return new_at+(at-Vector2(closest.position))
	var old:=Rect2(SETTLEMENT_MARGIN,SETTLEMENT_SIZE-SETTLEMENT_MARGIN-Vector2(50,100))
	var fraction:=((at-old.position)/old.size).clamp(Vector2.ZERO,Vector2.ONE)
	return walk_bounds.position+walk_bounds.size*fraction

func _legacy_sites()->Array:
	var sites:Array=TOWN_LANDMARKS.duplicate(true)
	sites[1].destination="supplies";sites[2].destination="tavern"
	return sites

func _safe_position(wanted:Vector2,mounted:=false,heading:=Vector2.DOWN,avoid:=Vector2.INF)->Vector2:
	var area:=_walking_bounds()
	var at:Vector2=wanted.clamp(area.position,area.end) if wanted.is_finite() else _native_entry()
	var accepts:=func(p:Vector2)->bool:
		return _scenery_clear(p,p,mounted,heading) and (not avoid.is_finite() or HorseDrive.settlement_gap(avoid,p,heading)>=HorseDrive.SETTLEMENT_BODY_RADIUS+SettlementPopulation.PLAYER_RADIUS+.05)
	if accepts.call(at):return at
	# Search nearest rings with fine native-world granularity around the
	# requested point, then the known open entrance if a large building
	# encloses every local sample. Never return an occupied ground anchor.
	for ring in range(1,65):
		var nearest:=Vector2.INF
		var gap:=INF
		for k in range(-ring,ring+1):
			for offset:Vector2 in [Vector2(k,-ring),Vector2(k,ring),Vector2(-ring,k),Vector2(ring,k)]:
				var p:=at+offset*8.
				if not accepts.call(p):continue
				var distance:=p.distance_squared_to(at)
				if distance<gap:nearest=p;gap=distance
		if nearest.is_finite():return nearest
	var entry:=_native_entry()
	if accepts.call(entry):return entry
	for y in range(ceili(area.position.y),floori(area.end.y),48):
		for x in range(ceili(area.position.x),floori(area.end.x),48):
			var p:=Vector2(x,y)
			if accepts.call(p):return p
	return Vector2.INF

func _settlement_texture(path:String)->Texture2D:
	if scenery_textures.has(path):return scenery_textures[path]
	var texture:Texture2D
	if ResourceLoader.exists(path):texture=load(path) as Texture2D
	elif FileAccess.file_exists(path):
		# Source checkout before editor import; the normal shipped path
		# uses imported, lossless PNG textures with nearest filtering.
		var img:=Image.load_from_file(path)
		if not img.is_empty():texture=ImageTexture.create_from_image(img)
	scenery_textures[path]=texture
	return texture

func _scenery_texture(scenery:Dictionary)->Texture2D:
	var path:String=scenery.path
	if not scenery.has("texture_region"):return _settlement_texture(path)
	var region:Rect2=scenery.texture_region
	var key:=path+"#"+str(region)
	if scenery_textures.has(key):return scenery_textures[key]
	var page:=_settlement_texture(path)
	if page==null:return null
	var texture:=AtlasTexture.new();texture.atlas=page;texture.region=region;texture.filter_clip=true
	scenery_textures[key]=texture
	return texture

func _scenery_rect(scenery:Dictionary)->Rect2:
	var box:Rect2=scenery.rect
	if not box.has_area():
		var texture:=_scenery_texture(scenery)
		if texture!=null:
			box=Rect2(Vector2(scenery.at)-Vector2(scenery.anchor)*2.,texture.get_size()*2.)
			scenery.rect=box
	return box

func _scenery_native_image(scenery:Dictionary)->Image:
	if scenery.has("texture_region"):
		var page:=_settlement_texture(scenery.path)
		if page!=null:
			var page_image:=page.get_image()
			if page_image!=null:return page_image.get_region(Rect2i(scenery.texture_region))
		return null
	var texture:=_scenery_texture(scenery)
	return texture.get_image() if texture!=null else null

func _scenery_opaque_at(scenery:Dictionary,point:Vector2)->bool:
	var box:=_scenery_rect(scenery)
	if not box.has_point(point):return false
	var path:String=scenery.path+("#"+str(scenery.texture_region) if scenery.has("texture_region") else "")
	if not scenery_alpha.has(path):
		var image:=_scenery_native_image(scenery)
		if image==null or image.is_empty():return false
		var mask:=BitMap.new()
		mask.create_from_image_alpha(image,.35)
		if scenery_alpha_order.size()>=24:scenery_alpha.erase(scenery_alpha_order.pop_front())
		scenery_alpha[path]=mask;scenery_alpha_order.append(path)
	var alpha:BitMap=scenery_alpha[path]
	var cell:=Vector2i(((point-box.position)/2.).floor())
	return cell.x>=0 and cell.y>=0 and cell.x<alpha.get_size().x and cell.y<alpha.get_size().y and alpha.get_bitv(cell)

func _pointed_landmark(point:Vector2)->Dictionary:
	var choice:Dictionary={}
	var depth:=-INF
	for landmark:Dictionary in landmarks:
		if expedition_mode and player.distance_to(landmark.position)>=INTERACTION_RADIUS:continue
		# Door/label marker wins over an overlapping nearby roof. A click
		# on the actual building selects the frontmost eligible facade.
		if _marker_rect(landmark.position).grow(9.).has_point(point):return landmark
		if not _landmark_hit(landmark,point):continue
		var scenery:Dictionary=native_layout.get("by_id",{}).get(landmark.get("object_id",""),{})
		if not scenery.is_empty() and float(scenery.sort_y)>depth:
			depth=float(scenery.sort_y);choice=landmark
	if not choice.is_empty():
		var owner:String=choice.get("object_id","")
		# A visible foreground wall/house/prop wins even when it is not
		# a service itself; never click through its opaque pixels. A
		# faded facade exposes the building/actor behind it.
		for scenery:Dictionary in settlement_scenery:
			if not scenery.has("path") or scenery.id==owner or float(scenery.sort_y)<=depth or float(scenery_fades.get(scenery.id,1.))<=.60:continue
			if _scenery_opaque_at(scenery,point):return {}
	return choice

func _landmark_hit(landmark:Dictionary,point:Vector2)->bool:
	if _marker_rect(landmark.position).grow(9.).has_point(point):return true
	if native_layout.is_empty():return false
	var scenery:Dictionary=native_layout.by_id.get(landmark.get("object_id",""),{})
	return not scenery.is_empty() and _scenery_opaque_at(scenery,point)

func _advance_scenery_fades(delta:float)->void:
	if native_layout.is_empty():return
	var viewport:=settlement_viewport()
	# Only the player obstructed by a foreground facade triggers a fade;
	# civilian traffic does not make the entire town continually flicker.
	var heights:Array=[16.,38.,62.,86.,110.] if uses_horse() else [10.,27.,48.,66.]
	for scenery:Dictionary in settlement_scenery:
		if not scenery.occlude:continue
		var id:String=scenery.id
		if not viewport.intersects(_scenery_rect(scenery)):
			scenery_fades.erase(id)
			continue
		var target:=1.
		if player.y<float(scenery.sort_y):
			for height in heights:
				for x in [-12.,0.,12.]:
					if not _scenery_opaque_at(scenery,player+Vector2(x,-float(height))):continue
					target=OCCLUSION_ALPHA
					break
				if target<1.:break
		var current:=float(scenery_fades.get(id,1.))
		var next:=move_toward(current,target,maxf(0.,delta)*OCCLUSION_SPEED)
		if next<1.:scenery_fades[id]=next
		else:scenery_fades.erase(id)

func _local_landmarks()->Array:
	if not native_layout.is_empty():
		var result:Array=native_layout.landmarks.duplicate(true)
		if expedition_mode:return result
		result=result.slice(0,4)
		result[1].label="Apothecary (closed)";result[1].prompt="The apothecary is closed.";result[1].destination=""
		result[2].label="Tavern (closed)";result[2].prompt="The tavern is closed.";result[2].destination=""
		return result
	return TOWN_LANDMARKS.duplicate(true) if expedition_mode else TOWN_LANDMARKS.slice(0,4).duplicate(true)
func _settlement_title()->String:return "Ruined Monastery" if mode=="monastery" else "Town Map"
func _leper_test()->bool:return false
func _road_rects()->Array:return TOWN_ROADS
func _ground_color()->Color:return Color("414638")
func _house_record(at:Vector2,width:float,roof:Color,kind:="house")->Dictionary:
	return {"at":at,"width":width,"roof":roof,"kind":kind,"bounds":Rect2(at-Vector2(8,92),Vector2(width+16,104))}
func _make_settlement_scenery()->Array[Dictionary]:
	if not native_layout.is_empty():
		var actual:Array[Dictionary]=[]
		actual.assign(native_layout.objects)
		return actual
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
	if not native_layout.is_empty():
		var viewport:=settlement_viewport()
		for tile:Dictionary in native_layout.ground_tiles:
			if not viewport.intersects(tile.rect):continue
			var texture:=_settlement_texture(tile.path)
			if texture!=null:draw_texture_rect(texture,tile.rect,false)
		# Small, pre-shaded native water strips. Only the changing ripple
		# texels are opaque: the paving and bridge flagstones remain intact.
		for flow:Dictionary in native_layout.get("drain_flow",[]):
			if not viewport.intersects(flow.rect):continue
			var texture:=_settlement_texture(flow.path)
			if texture==null:continue
			var native_size:Vector2=Rect2(flow.rect).size/SettlementLayout.NATIVE_PITCH
			var frame:=int(fposmod(elapsed*float(flow.fps),float(flow.frames)))
			draw_texture_rect_region(texture,flow.rect,Rect2(Vector2(0.,frame*native_size.y),native_size),Color.WHITE,false,true)
		return
	draw_rect(Rect2(Vector2.ZERO,map_extent),_ground_color())
	var visible:=settlement_viewport().grow(6.)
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
	if not native_layout.is_empty():return physical_obstacles
	var boxes:Array[Rect2]=[]
	for marker:Dictionary in landmarks: boxes.append(_marker_rect(marker.position).grow(4.))
	for scenery:Dictionary in _settlement_scenery(): boxes.append(scenery.bounds)
	return boxes

func _populate_settlement(seed_value:=-1,leper_test:=false)->void:
	if mode not in ["town","village","monastery"]: return
	inhabitants=SettlementPopulation.new()
	# Town/village ambient conversations are not part of this deserted
	# monastery; its residents still have the ordinary physical AI.
	chatter=null
	if mode!="monastery":
		chatter=SettlementChatter.new()
		chatter.reset()
	inhabitants.player_path_clear=_building_clear
	inhabitants.mounted_path_clear=_scenery_clear
	inhabitants.bind_parked_mount(parked_mount,parked_mount_heading)
	var population_area:=_walking_bounds()
	if leper_test:
		population_area=native_layout.test_area if not native_layout.is_empty() and Rect2(native_layout.test_area).has_area() else Rect2(SETTLEMENT_MARGIN,MAP_SIZE-SETTLEMENT_MARGIN-Vector2(50,100))
	elif not native_layout.is_empty():
		inhabitants.resident_spawns.assign(native_layout.resident_spawns)
	inhabitants.populate(mode=="town",population_area,_settlement_obstacles(),player,seed_value,settlement_offers,leper_test,12 if mode=="monastery" else 0)
	inhabitants.leper_contacted.connect(_contract_disease)
	inhabitants.player_contact_radius=HorseDrive.SETTLEMENT_BODY_RADIUS if uses_horse() else SettlementPopulation.PLAYER_RADIUS
	inhabitants.player_contact_axis=facing if uses_horse() else Vector2.ZERO
	if mode!="monastery" and not leper_test and not native_layout.is_empty():
		inhabitants.configure_ambient(mode=="town",native_layout,player)

func _contract_disease()->void:
	if diseased:return
	diseased=true
	if is_instance_valid(status_display):status_display.queue_redraw()
	disease_contracted.emit()

func _draw_settlement_scenery(scenery:Dictionary)->void:
	if scenery.has("path"):
		var box:=_scenery_rect(scenery)
		if not settlement_viewport().intersects(box):return
		var texture:=_scenery_texture(scenery)
		if texture!=null:draw_texture_rect(texture,box,false,Color(1.,1.,1.,float(scenery_fades.get(scenery.id,1.))))
		return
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
			if actor.pose.is_empty():continue
			if inhabitants._mounted(actor):HorseArt.draw_surface_shadow(self,actor.position,Vector2.from_angle(float(actor.pose.key.x)*TAU/8.))
			else:ContactShadow.draw(self,actor.position,ContactShadow.FOLLOWER_SIZE)
		for animal:Dictionary in inhabitants.ambient.actors:
			inhabitants.ambient.draw_shadow(self,animal)

func _draw_settlement()->void:
	_draw_surface_shadows()
	var ordered:Array[Dictionary]=[{"kind":"player","y":player.y}]
	if parked_mount.is_finite():ordered.append({"kind":"parked_horse","y":parked_mount.y})
	var visible:=settlement_viewport().grow(192.)
	for puff:Dictionary in settlement_dust.entries(visible):
		ordered.append({"kind":"ground_dust","y":puff.ground.y,"record":puff})
	for actor:Dictionary in followers.actors:
		if visible.has_point(actor.position):ordered.append({"kind":"follower","y":actor.position.y,"record":actor})
	for marker:Dictionary in landmarks:
		ordered.append({"kind":"marker","y":_marker_rect(marker.position).end.y,"record":marker})
	for scenery:Dictionary in _settlement_scenery():
		if scenery.has("path") and not settlement_viewport().intersects(_scenery_rect(scenery)):continue
		ordered.append({"kind":"scenery","y":scenery.get("sort_y",scenery.bounds.end.y),"record":scenery})
	if inhabitants!=null:
		for actor:Dictionary in inhabitants.actors:
			if visible.has_point(actor.position):ordered.append({"kind":"inhabitant","y":actor.position.y,"record":actor})
		for animal:Dictionary in inhabitants.ambient.actors:
			if visible.has_point(animal.position):ordered.append({"kind":"ambient_animal","y":animal.position.y,"record":animal})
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
			"ambient_animal": inhabitants.ambient.draw_actor(self,entry.record)
			"ground_dust":settlement_dust.draw(self,entry.record)
			"scenery": _draw_settlement_scenery(entry.record)
			"marker":
				var marker:Dictionary=entry.record
				var box:=_marker_rect(marker.position)
				if marker.destination=="world" and native_layout.is_empty():
					draw_rect(Rect2(marker.position-Vector2(28,4),Vector2(56,8)),Color("4b4838"))
				if nearest==marker:draw_rect(Rect2(marker.position-Vector2(14,2),Vector2(28,2)),ACCENT)
# A ground interaction marker can be visible while its actual shop is
# beyond the camera. The label belongs to the building's native art, not
# that marker or the transparent corners of the sprite's bounding box.
func _service_building_visible(scenery:Dictionary,view:Rect2)->bool:
	var box:=_scenery_rect(scenery)
	var overlap:=view.intersection(box)
	if not overlap.has_area():return false
	if view.encloses(box):return true # All authored building textures contain visible art.
	var key:String=scenery.path+("#"+str(scenery.texture_region) if scenery.has("texture_region") else "")
	if not service_label_images.has(key):
		var image:=_scenery_native_image(scenery)
		if image==null or image.is_empty():return false
		service_label_images[key]={"image":image,"used":image.get_used_rect()}
	var source:Dictionary=service_label_images[key]
	var image:Image=source.image
	var start:=Vector2i(((overlap.position-box.position)/2.).floor())
	var end:=Vector2i(((overlap.end-box.position)/2.).ceil())
	var crop:=Rect2i(start,end-start).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	var used:Rect2i=source.used
	if not crop.intersects(used):return false
	if crop.encloses(used):return true
	# Native Image operations avoid scanning per-pixel in GDScript. Exact
	# for a one-texel glimpse even at fractional native right/bottom edges.
	return image.get_region(crop).get_used_rect().has_area()

# Shop/landmark text is screen-space ink: the same glyph pitch at every
# magnification and after the outdoor wash. If its normal ground anchor
# leaves the safe screen area while the building is still visible, move
# the whole label into that area rather than hiding or truncating it.
func settlement_labels()->Array[Dictionary]:
	var placed:Array[Dictionary]=[]
	if mode not in ["town","village","monastery"]:return placed
	var view:=settlement_viewport()
	if view!=service_label_view:
		service_label_view=view
		service_label_visibility.clear()
	for marker:Dictionary in landmarks:
		var box:=_marker_rect(marker.position)
		var scenery:Dictionary=native_layout.get("by_id",{}).get(marker.get("object_id",""),{})
		if scenery.is_empty() or marker.destination=="world":
			# Preserve exit gates/path and the retired procedural fallback.
			if not view.intersects(box) and (scenery.is_empty() or not view.intersects(_scenery_rect(scenery))):continue
		else:
			if not service_label_visibility.has(scenery.id):
				service_label_visibility[scenery.id]=_service_building_visible(scenery,view)
			if not service_label_visibility[scenery.id]:continue
		var at:=settlement_world_to_screen(Vector2(box.get_center().x,box.end.y))+Vector2(0.,24.)
		var label_size:=Vector2(ceilf(font.get_string_size(marker.label,HORIZONTAL_ALIGNMENT_LEFT,-1,SETTLEMENT_LABEL_SIZE).x/2.)*2.+14.,24.)
		var wanted:=(at-Vector2(label_size.x*.5,19.)).snapped(Vector2(2,2))
		var low:=SETTLEMENT_LABEL_AREA.position
		var high:=SETTLEMENT_LABEL_AREA.end-label_size
		var top:=wanted.clamp(low,high)
		var rect:=Rect2(top,label_size)
		# Compactly separate adjacent service titles at the wide view and
		# near an edge, preferring the closest native-grid vertical slot.
		var found:=false
		for row in range(0,20):
			for side in [0] if row==0 else [-1,1]:
				var candidate:=Rect2(top+Vector2(0.,28.*row*side),label_size)
				if not SETTLEMENT_LABEL_AREA.encloses(candidate):continue
				if placed.any(func(v):return Rect2(v.rect).grow(2.).intersects(candidate)):continue
				rect=candidate;found=true;break
			if found:break
		# A custom editor layout may cluster services more tightly than
		# the shipped town. If this vertical column has no space, find a
		# clear whole title box elsewhere rather than losing its text.
		if not found:
			for y in range(int(low.y),int(high.y)+1,28):
				for x in range(int(low.x),int(high.x)+1,ceili(label_size.x)+4):
					var candidate:=Rect2(Vector2(x,y),label_size)
					if placed.any(func(v):return Rect2(v.rect).grow(2.).intersects(candidate)):continue
					rect=candidate;found=true;break
				if found:break
		placed.append({"marker":marker,"rect":rect})
	return placed

func _pointed_settlement_label(screen:Vector2)->Dictionary:
	for entry:Dictionary in settlement_labels():
		var marker:Dictionary=entry.marker
		if Rect2(entry.rect).has_point(screen):return marker
	return {}

func _draw_settlement_labels(labels:Array[Dictionary])->void:
	for entry:Dictionary in labels:
		var rect:Rect2=entry.rect
		draw_rect(rect,SETTLEMENT_LABEL_FILL)
		MenuTheme.draw_native_text(self,font,rect.position+Vector2(7.,19.),entry.marker.label,SETTLEMENT_LABEL_SIZE,TEXT)

# Screen-space native lettering, attached to the *displayed* sprite bounds
# rather than a fixed human height (also works on elders, mitres and lepers).
const CHATTER_FONT_SIZE:=16
const CHATTER_INK:=Color("e2d7b8")

func _chatter_anchor(actor:Dictionary)->Vector2:
	var pose:Dictionary=actor.get("pose",{})
	if pose.is_empty():return Vector2.INF
	var foot:=Vector2(actor.position).snapped(Vector2(2,2))
	var origin:=foot+Vector2(pose.offset)
	var box:=Rect2(origin,pose.size)
	if not settlement_viewport().intersects(box):return Vector2.INF
	# Verify an opaque upper-body witness with the same depth and alpha
	# checks as resident hover. No speech leaking through an opaque house.
	var mask:BitMap=pose.hover_mask
	var dims:=mask.get_size()
	for portion:float in [.5,.35,.65,.2,.8]:
		var x:=clampi(int(dims.x*portion),0,dims.x-1)
		for y in range(maxi(1,ceili(dims.y*.60))):
			if not mask.get_bit(x,y):continue
			var point:=origin+Vector2(x,y)*2.+Vector2.ONE
			if is_same(hovered_npc(point),actor):
				return settlement_world_to_screen(Vector2(box.get_center().x,box.position.y))
			break
	return Vector2.INF

func chatter_layout(actor:Dictionary,line:String,rise:float,labels:Array[Dictionary])->Dictionary:
	if not can_process() or entry_pending or is_instance_valid(prompt_layer):return {}
	var head:=_chatter_anchor(actor)
	if not head.is_finite():return {}
	var width:=ceilf(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,CHATTER_FONT_SIZE).x/2.)*2.
	var baseline:=(head-Vector2(width*.5,12.+rise)).snapped(Vector2(2,2))
	var rect:=Rect2(baseline-Vector2(2.,20.),Vector2(width+4.,24.))
	# Keep the anchor natural: an offscreen line is hidden, never pinned
	# to the edge or slid onto an unrelated resident. Service titles win.
	if not SETTLEMENT_LABEL_AREA.encloses(rect):return {}
	for entry:Dictionary in labels:
		if Rect2(entry.rect).grow(2.).intersects(rect):return {}
	return {"baseline":baseline,"rect":rect}

func _advance_chatter(delta:float)->void:
	if chatter==null or inhabitants==null or not can_process() or entry_pending or is_instance_valid(prompt_layer):return
	var labels:Array[Dictionary]=[]
	if not chatter.active() and chatter.wait<=delta:labels=settlement_labels()
	chatter.advance(delta,inhabitants.actors,func(actor,line):
		# Allow enough headroom for the full rising animation.
		return not chatter_layout(actor,line,0.,labels).is_empty() and not chatter_layout(actor,line,SettlementChatter.RISE,labels).is_empty())

func _draw_chatter(labels:Array[Dictionary])->void:
	if chatter==null or inhabitants==null or not chatter.active():return
	if not inhabitants.actors.any(func(actor):return is_same(actor,chatter.actor)):return
	var placement:=chatter_layout(chatter.actor,chatter.line,chatter.rise(),labels)
	if placement.is_empty():return
	var alpha:=chatter.opacity()
	MenuTheme.draw_native_text(self,font,placement.baseline,chatter.line,CHATTER_FONT_SIZE,Color(CHATTER_INK,alpha),Color(0,0,0,.70*alpha))

const NAMEPLATE_FONT_SIZE:=16
const NAMEPLATE_FILL:=Color("23221ddd")
# GamePointer is the virtual, sensitivity-adjusted cursor also used for
# actual selection; convert its screen point with the same camera offset.
func hovered_npc(point:Vector2)->Dictionary:
	if inhabitants==null or mode not in ["town","village","monastery"] or not can_process() or is_instance_valid(prompt_layer) or entry_pending:return {}
	var actor:=inhabitants.actor_at(point)
	if actor.is_empty():return {}
	# Incidental animals have no human labels and can mask a resident
	# behind their actual visible native silhouette, just like scenery.
	for animal:Dictionary in inhabitants.ambient.actors:
		if animal.position.y>actor.position.y and inhabitants.ambient.opaque_at(animal,point):return {}
	# Sorted opaque house fronts cover residents standing further north.
	# Exclude those visible surfaces instead of selecting hidden actors.
	for scenery:Dictionary in _settlement_scenery():
		if scenery.has("path"):
			if float(scenery.sort_y)>=actor.position.y and float(scenery_fades.get(scenery.id,1.))>.60 and _scenery_opaque_at(scenery,point):return {}
			continue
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
	var foot:=settlement_world_to_screen(Vector2(actor.position).snapped(Vector2(2,2)))
	var box_size:=Vector2(width+16.,26.)
	var below_feet:=10.
	if actor.get("mounted",false):
		below_feet=maxf(below_feet,(float(actor.pose.offset.y)+float(actor.pose.size.y))*settlement_zoom+6.)
	var top:=Vector2(foot.x-box_size.x*.5,foot.y+below_feet).snapped(Vector2(2,2))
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
	return hovered_npc(settlement_screen_to_world(local*MAP_SIZE/size))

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
