extends CanvasLayer

# One non-interactive pointer for the root viewport, above every menu,
# scene, native overlay and screen grading. Never replace it with an OS
# arrow when the floor is paused, unloaded or covered by inventory.
const StyleHUD = preload("res://styles/hud.gd")
const PARCHMENT := Color("e1d3b1")
const GOLD := Color("b19563")
const DARK := Color("100f0d")
# Root HUD native pitch: one authored cursor pixel occupies 2 logical screen pixels.
# It is not a world object and must not grow with camera zoom.
const POINTER_CELL:=2.

class MotionState extends RefCounted:
	var pending:=false
	var warped:=false
	var valid:=false
	var raw:=Vector2.ZERO
	var target:=Vector2.ZERO
	var warp_source:=Vector2.ZERO
	var warp_target:=Vector2.INF
	var last_warp_frame:=-1
	var warp_count:=0
	func reset()->void:
		pending=false
		warped=false
		valid=false
		warp_target=Vector2.INF
	func synchronize(at:Vector2)->void:
		reset()
		valid=true
		raw=at
		target=at

class PopupReticle extends Node2D:
	var controller:Node
	var window:Window
	var at:=Vector2.ZERO
	var received_event:=false
	var motion:=MotionState.new()
	var replaying:=false
	func _input(event:InputEvent)->void:
		if event is InputEventMouse:
			if not replaying and (not is_equal_approx(controller.sensitivity,1.) or motion.pending or motion.warped):
				var adjusted:InputEventMouse=event.duplicate()
				controller._adjust_mouse(adjusted,window,motion)
				if controller._changed_mouse(event,adjusted):
					window.set_input_as_handled()
					replaying=true
					window.push_input(adjusted,true)
					replaying=false
					window.set_input_as_handled()
					return
			at=event.position
			received_event=true
			controller._place(self,at,window.visible and window.get_visible_rect().has_point(at))

var reticle := Node2D.new()
var style_hud := StyleHUD.new()
var pointer_position := Vector2.ZERO:
	set(value):
		pointer_position=value
		_place_root()
var mouse_inside := true:
	set(value):
		mouse_inside=value
		_place_root()
var _game: WeakRef
var _popup_pointers: Dictionary={}
var _received_event:=false
var _shape_style:="Default"
var _shape_cell:=POINTER_CELL
var sensitivity:=1.
var _motion_state:=MotionState.new()
var _replaying:=false

func _ready() -> void:
	layer=1000
	process_mode=Node.PROCESS_MODE_ALWAYS
	reticle.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	reticle.draw.connect(_draw_shape.bind(reticle))
	add_child(reticle)
	pointer_position=get_viewport().get_mouse_position()
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	Input.use_accumulated_input=false
	get_tree().node_added.connect(_on_node_added)
	get_viewport().size_changed.connect(_reset_all_motion)
	_ensure_input_priority.call_deferred()

func _on_node_added(node: Node) -> void:
	if node.get_parent()==get_viewport() and node!=self: _ensure_input_priority.call_deferred()
	if node is Window and node!=get_viewport():
		_attach_popup_pointer.call_deferred(node)

func _attach_popup_pointer(window) -> void:
	if not is_instance_valid(window) or not window.is_inside_tree() or _popup_pointers.has(window): return
	# Godot's embedded PopupMenu/ConfirmationDialog are separate viewports.
	# The root canvas is underneath them, so use the identical native draw
	# in each window. No OS cursor and no mouse-consuming controls.
	var plane:=CanvasLayer.new()
	plane.layer=1000
	window.add_child(plane)
	var target:=PopupReticle.new()
	target.controller=self
	target.window=window
	target.process_mode=Node.PROCESS_MODE_ALWAYS
	target.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	plane.add_child(target)
	target.draw.connect(_draw_shape.bind(target))
	_popup_pointers[window]=target
	window.focus_entered.connect(_reset_all_motion)
	window.size_changed.connect(target.motion.reset)
	window.focus_exited.connect(_reset_all_motion)
	window.mouse_entered.connect(target.motion.reset)
	window.mouse_exited.connect(target.motion.reset)
	window.tree_exiting.connect(func(): _popup_pointers.erase(window),CONNECT_ONE_SHOT)

func bind_game(game: Node) -> void:
	_game=weakref(game)
	_sync_shape()

func active_game() -> Node:
	if _game==null: return null
	var game: Node=_game.get_ref()
	return game if is_instance_valid(game) and game.is_inside_tree() else null

func pointer_style() -> String:
	var game:=active_game()
	return game.arena_style if game!=null else "Default"

func pointer_cell() -> float:
	return POINTER_CELL

# Root is the last viewport child so its _input is first (Godot dispatches
# _input in reverse tree order). Replay adjusted events once rather than
# merely mutating them, because GUI hit target selection can precede _input.
func _ensure_input_priority()->void:
	if is_inside_tree() and get_index()!=get_parent().get_child_count()-1:
		get_parent().move_child(self,-1)

func set_sensitivity(value:float)->void:
	var next:=clampf(value,.5,2.)
	if is_equal_approx(next,sensitivity): return
	sensitivity=next
	# A sensitivity-slider drag can change gain while its own OS warp echo
	# is still queued. Keep that echo recognizable, but clear old fractions.
	_reset_gain_state(_motion_state)
	for target:PopupReticle in _popup_pointers.values(): _reset_gain_state(target.motion)

func _reset_gain_state(state:MotionState)->void:
	# A live slider can change gain halfway through a drag. Retain the
	# already displayed logical point and outstanding OS echo, but never
	# multiply the old displacement by the new sensitivity.
	if not state.valid and not state.pending: state.reset()

func _reset_all_motion()->void:
	_motion_state.reset()
	for target:PopupReticle in _popup_pointers.values(): target.motion.reset()

func _move_event(event:InputEventMouse,at:Vector2)->void:
	var shift:=at-event.position
	event.position=at
	event.global_position+=shift

func _changed_mouse(original:InputEventMouse,adjusted:InputEventMouse)->bool:
	if original.position!=adjusted.position: return true
	return original is InputEventMouseMotion and original.relative!=adjusted.relative
func _adjust_mouse(event:InputEventMouse,viewport:Window,state:MotionState)->void:
	if is_equal_approx(sensitivity,1.) and not state.pending and not state.warped:
		state.reset()
		return
	var raw:=event.position
	var bounds:=viewport.get_visible_rect()
	if not bounds.has_point(raw):
		state.reset()
		return
	if event is InputEventMouseButton:
		# A click may precede the coalesced window synchronization, or
		# arrive on either side of its echo. Always use the visible point
		# if the hardware point matches an outstanding motion/warp.
		if state.valid or state.pending:
			var matches:=raw.distance_to(state.raw)<1. or raw.distance_to(state.target)<1.
			matches=matches or (state.warped and state.warp_target.is_finite() and raw.distance_to(state.warp_target)<1.)
			if matches or state.pending: _move_event(event,state.target)
			else: state.synchronize(raw)
		else: state.synchronize(raw)
		# Opening a native/embedded popup must start at the hardware
		# point represented by the click. Reuse the same per-frame
		# budget; holding or dragging cannot create a warp storm.
		if event.pressed: _flush_warp(viewport,state)
		return
	if not event is InputEventMouseMotion: return
	var delta:Vector2=event.relative
	var base:Vector2=state.target if state.valid or state.pending else raw-delta
	if state.warped:
		# The native target is rounded separately from the fractional
		# logical aim. Exact hardware feedback is never physical gain.
		var echo:Vector2=state.warp_target if state.warp_target.is_finite() else state.target
		if raw.distance_to(echo)<.75:
			_move_event(event,base)
			event.relative=Vector2.ZERO
			event.screen_relative=Vector2.ZERO
			event.velocity=Vector2.ZERO
			event.screen_velocity=Vector2.ZERO
			state.valid=true
			state.raw=raw
			state.pending=raw.distance_to(base)>.75
			state.warped=false
			state.warp_target=Vector2.INF
			return
		# A physical movement can be delivered before the warp feedback,
		# or Godot can coalesce the feedback and first real movement.
		# A queued old event continues from its own old raw point, not
		# from the advanced virtual point (which causes backward jitter).
		var previous_raw:=raw-delta
		var queued_old:=previous_raw.distance_to(state.raw)<1. and raw.distance_to(state.raw)<maxf(2.,state.raw.distance_to(echo)*.6)
		if not queued_old:
			delta=raw-echo
			state.warped=false
			state.warp_target=Vector2.INF
	if delta.is_zero_approx():
		# Redundant platform events with no physical displacement must
		# not reset a valid virtual cursor to its pre-warp coordinates.
		if state.valid and (raw.distance_to(state.raw)<.75 or raw.distance_to(state.target)<.75):
			_move_event(event,base)
			event.relative=Vector2.ZERO
			event.screen_relative=Vector2.ZERO
			return
		# A true absolute relocation, re-entry or synthetic absolute test
		# initializes both coordinate spaces without applying gain.
		state.synchronize(raw)
		return
	var desired:Vector2=base+delta*sensitivity
	var upper:=bounds.end-Vector2.ONE
	var target:Vector2=desired.clamp(bounds.position,upper)
	# Preserve the fractional logical point. Only the displayed native
	# pixel and eventual OS warp are rounded, so high/low gain changes
	# cannot accumulate a stale rounding remainder.
	_move_event(event,target)
	event.relative=target-base
	event.screen_relative*=sensitivity
	event.velocity*=sensitivity
	event.screen_velocity*=sensitivity
	state.valid=true
	state.raw=raw
	state.target=target
	state.pending=target.distance_to(raw)>.75

func _flush_warp(viewport:Window,state:MotionState)->void:
	# Synchronize once per rendered frame, AFTER the input queue. Never
	# synchronously warp for each 1000Hz/8000Hz physical event. Every
	# adjusted GUI/aim event and the native reticle is still immediate.
	if not state.pending or state.warped or not state.valid: return
	var frame:=Engine.get_process_frames()
	if state.last_warp_frame==frame: return
	if DisplayServer.get_name()=="headless" or not viewport.has_focus() or not viewport.visible: return
	var bounds:=viewport.get_visible_rect()
	if not bounds.has_point(viewport.get_mouse_position()) or not bounds.has_point(state.target): return
	var target:=state.target.round().clamp(bounds.position,bounds.end-Vector2.ONE)
	state.warp_source=state.raw
	state.warp_target=target
	state.warped=true
	state.last_warp_frame=frame
	state.warp_count+=1
	viewport.warp_mouse(target)
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_MOUSE_ENTER,NOTIFICATION_WM_MOUSE_EXIT,NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_reset_all_motion()
	if what==NOTIFICATION_WM_MOUSE_ENTER:
		mouse_inside=true
		if is_inside_tree(): pointer_position=get_viewport().get_mouse_position()
	elif what==NOTIFICATION_WM_MOUSE_EXIT:
		mouse_inside=false

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		if not _replaying and (not is_equal_approx(sensitivity,1.) or _motion_state.pending or _motion_state.warped):
			var adjusted:InputEventMouse=event.duplicate()
			_adjust_mouse(adjusted,get_viewport() as Window,_motion_state)
			if _changed_mouse(event,adjusted):
				get_viewport().set_input_as_handled()
				_replaying=true
				get_viewport().push_input(adjusted,true)
				_replaying=false
				get_viewport().set_input_as_handled()
				return
		_received_event=true
		# Moving the existing CanvasItem transform is immediate. Do not wait
		# for a new frame's drawing commands; the exact same event hits GUI.
		pointer_position=event.position
	# Never consume the input. Controls still see the exact same event.

func _sync_shape() -> void:
	var next_style:=pointer_style()
	if next_style!=_shape_style:
		_shape_style=next_style
		reticle.queue_redraw()
		for target:Node2D in _popup_pointers.values(): target.queue_redraw()
	_shape_cell=pointer_cell()

func _process(_delta: float) -> void:
	# Deliver motion/click events immediately in gameplay and menus. The
	# combat aim handler accepts tiny non-zero deltas, and game-local
	# adjustment is applied before ordinary GUI and gameplay dispatch.
	if Input.use_accumulated_input: Input.use_accumulated_input=false
	_sync_shape()
	# Root device polling is a fallback only for frames in which another GUI
	# or gameplay handler consumed input before our _input. Never replace an
	# actual event position with a possibly older device sample.
	# The adjusted logical point is authoritative even on frames with
	# no movement. Polling raw device coordinates while a warp is queued
	# used to reintroduce the old point and visibly oscillate.
	if not _received_event and DisplayServer.get_name()!="headless" and (not _motion_state.valid or (is_equal_approx(sensitivity,1.) and not _motion_state.pending and not _motion_state.warped)):
		pointer_position=get_viewport().get_mouse_position()
	_flush_warp(get_viewport() as Window,_motion_state)
	_received_event=false
	if Input.mouse_mode!=Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	_place_root()
	for window:Window in _popup_pointers:
		if not is_instance_valid(window): continue
		var target:PopupReticle=_popup_pointers[window]
		if not target.received_event and DisplayServer.get_name()!="headless" and (not target.motion.valid or (is_equal_approx(sensitivity,1.) and not target.motion.pending and not target.motion.warped)):
			target.at=window.get_mouse_position()
		_flush_warp(window,target.motion)
		target.received_event=false
		_place(target,target.at,window.visible and window.get_visible_rect().has_point(target.at))

func pointer_is_visible() -> bool:
	return is_inside_tree() and mouse_inside and get_viewport().get_visible_rect().has_point(pointer_position)

func _place_root() -> void:
	if not is_instance_valid(reticle) or not reticle.is_inside_tree(): return
	_place(reticle,pointer_position,pointer_is_visible())

func _place(target:Node2D,at:Vector2,shown:bool) -> void:
	# Round only the rendered ink in native pixels; the adjusted event
	# position keeps the centre within half a pixel of the click.
	target.position=(at-Vector2.ONE*_shape_cell*.5).round()
	target.scale=Vector2.ONE*_shape_cell
	target.visible=shown

func _draw_shape(target:Node2D) -> void:
	if _shape_style!="Default":
		style_hud.aim(target,_shape_style,Vector2.ZERO,1.,true)
	else:
		for y in range(-4,5):
			for x in range(-4,5):
				var d:=absi(x)+absi(y)
				if d<=4:
					var ink:=GOLD if d==0 else (PARCHMENT if d==3 else DARK)
					target.draw_rect(Rect2(Vector2(x,y),Vector2.ONE),ink)
