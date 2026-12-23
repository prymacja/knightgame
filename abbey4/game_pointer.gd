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
	var raw:=Vector2.ZERO
	var target:=Vector2.ZERO
	var remainder:=Vector2.ZERO
	func reset()->void:
		pending=false
		warped=false
		remainder=Vector2.ZERO

class PopupReticle extends Node2D:
	var controller:Node
	var window:Window
	var at:=Vector2.ZERO
	var received_event:=false
	var motion:=MotionState.new()
	var replaying:=false
	func _input(event:InputEvent)->void:
		if event is InputEventMouse:
			if not replaying and not is_equal_approx(controller.sensitivity,1.):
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
	window.focus_entered.connect(target.motion.reset)
	window.focus_exited.connect(target.motion.reset)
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
	if state.pending and state.warped: state.remainder=Vector2.ZERO
	else: state.reset()

func _move_event(event:InputEventMouse,at:Vector2)->void:
	var shift:=at-event.position
	event.position=at
	event.global_position+=shift

func _changed_mouse(original:InputEventMouse,adjusted:InputEventMouse)->bool:
	if original.position!=adjusted.position: return true
	return original is InputEventMouseMotion and original.relative!=adjusted.relative
func _adjust_mouse(event:InputEventMouse,viewport:Window,state:MotionState)->void:
	if is_equal_approx(sensitivity,1.):
		state.reset()
		return
	var raw:=event.position
	var bounds:=viewport.get_visible_rect()
	if not bounds.has_point(raw):
		state.reset()
		return
	if event is InputEventMouseButton:
		# A physical button transition can arrive before the warp feedback
		# motion. It must hit the position the player actually sees.
		if state.pending and raw.distance_to(state.raw)<.75:
			_move_event(event,state.target)
		elif state.pending and raw.distance_to(state.target)>.75:
			state.reset()
		return
	if not event is InputEventMouseMotion: return
	if state.pending and state.warped and raw.distance_to(state.target)<.75:
		# The platform's own warp echo is already our chosen cursor point,
		# not further hand movement. Do not feed it into sensitivity again.
		_move_event(event,state.target)
		event.relative=Vector2.ZERO
		event.screen_relative=Vector2.ZERO
		state.pending=false
		state.warped=false
		return
	if event.relative.is_zero_approx():
		# Absolute position, re-entry and simulated absolute moves are
		# synchronization events, never sensitivity-scaled jumps.
		state.reset()
		return
	var base:Vector2=raw-event.relative
	var relative:Vector2=event.relative
	if state.pending:
		base=state.target
		if state.warped: relative=raw-base
	var desired:Vector2=base+relative*sensitivity+state.remainder
	var upper:=bounds.end-Vector2.ONE
	var bounded:Vector2=desired.clamp(bounds.position,upper)
	var target:Vector2=bounded.round().clamp(bounds.position,upper)
	# Keep fractional movements at slow sensitivity but never accumulate
	# pressure against the window's edge.
	state.remainder=bounded-target
	_move_event(event,target)
	event.relative=target-base
	event.screen_relative*=sensitivity
	event.velocity*=sensitivity
	event.screen_velocity*=sensitivity
	state.raw=raw
	state.target=target
	state.pending=not target.is_equal_approx(raw)
	state.warped=false
	# Warp only the focused game window, never the operating-system
	# sensitivity or mouse mode. The game-window edge remains escapable.
	if state.pending and viewport.has_focus() and DisplayServer.get_name()!="headless" and bounds.has_point(viewport.get_mouse_position()):
		state.warped=true
		viewport.warp_mouse(target)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_MOUSE_ENTER,NOTIFICATION_WM_MOUSE_EXIT,NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_motion_state.reset()
		for target:PopupReticle in _popup_pointers.values(): target.motion.reset()
	if what==NOTIFICATION_WM_MOUSE_ENTER:
		mouse_inside=true
		if is_inside_tree(): pointer_position=get_viewport().get_mouse_position()
	elif what==NOTIFICATION_WM_MOUSE_EXIT:
		mouse_inside=false

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		if not _replaying and not is_equal_approx(sensitivity,1.):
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
	if not _received_event and DisplayServer.get_name()!="headless":
		pointer_position=get_viewport().get_mouse_position()
	_received_event=false
	if Input.mouse_mode!=Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	_place_root()
	for window:Window in _popup_pointers:
		if not is_instance_valid(window): continue
		var target:PopupReticle=_popup_pointers[window]
		if not target.received_event and DisplayServer.get_name()!="headless": target.at=window.get_mouse_position()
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
