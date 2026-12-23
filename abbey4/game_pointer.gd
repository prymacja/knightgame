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

class PopupReticle extends Node2D:
	var controller:Node
	var window:Window
	var at:=Vector2.ZERO
	var received_event:=false
	func _input(event:InputEvent)->void:
		if event is InputEventMouse:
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
var _relative_mode:=false
var _application_focused:=true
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
	get_viewport().size_changed.connect(_viewport_resized)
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
	window.visibility_changed.connect(_sync_mode)
	window.focus_entered.connect(_sync_mode)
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
	sensitivity=clampf(value,.5,2.)
	if is_inside_tree() and is_processing(): _sync_mode()

func _wants_relative()->bool:
	# Absolute desktop coordinates for every menu, popup and travel map.
	# Never capture a window just because a nondefault setting is saved.
	if is_equal_approx(sensitivity,1.) or not _application_focused: return false
	for window:Window in _popup_pointers:
		if is_instance_valid(window) and window.visible: return false
	var scene:=get_tree().current_scene
	if not is_instance_valid(scene): return false
	var game:=active_game()
	var tuning:Node=scene.get("tuning")
	if is_instance_valid(tuning):
		var area:Control=tuning.get("studio_test")
		if is_instance_valid(area) and area.is_visible_in_tree(): return true
		if tuning.visible: return false
	if "equipment" in scene and is_instance_valid(scene.equipment) and scene.equipment.visible: return false
	if not is_instance_valid(game) or game.paused or game.hp<=0 or int(game.phase)>=3: return false
	if "destination" in scene:
		if scene.destination=="dungeon": return scene.active==game
		if scene.destination=="expedition" and is_instance_valid(scene.active):
			var expedition:Node=scene.active
			return expedition._in_floor() and expedition.stage==game and not expedition.suspended and not expedition.loading_floor and not is_instance_valid(expedition.surface_camp)
		return false
	return game==scene

func _set_relative_mode(enabled:bool,apply_platform:=true)->void:
	if _relative_mode==enabled: return
	_relative_mode=enabled
	if enabled:
		# Retain the last visible absolute point before captured mode centers
		# the native cursor. No application warp, including on exit.
		mouse_inside=true
		_viewport_resized()
	if apply_platform and DisplayServer.get_name()!="headless":
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if enabled else (Input.MOUSE_MODE_HIDDEN if _application_focused else Input.MOUSE_MODE_VISIBLE)

func _sync_mode()->void:
	if not is_inside_tree() or not is_processing(): return
	var focused:=_application_focused and (DisplayServer.get_name()=="headless" or (get_viewport() as Window).has_focus())
	# On a windowed desktop, a focused window can still have the cursor
	# outside its client area. Do not steal it until the user returns.
	var in_client:=_relative_mode or DisplayServer.get_name()=="headless" or (mouse_inside and get_viewport().get_visible_rect().has_point(get_viewport().get_mouse_position()))
	_set_relative_mode(focused and in_client and _wants_relative())
	if DisplayServer.get_name()!="headless":
		var desired:=Input.MOUSE_MODE_CAPTURED if _relative_mode else (Input.MOUSE_MODE_HIDDEN if _application_focused else Input.MOUSE_MODE_VISIBLE)
		if Input.mouse_mode!=desired: Input.mouse_mode=desired

func _viewport_resized()->void:
	if not _relative_mode: return
	var bounds:=get_viewport().get_visible_rect()
	pointer_position=pointer_position.clamp(bounds.position,bounds.end-Vector2.ONE)

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		_application_focused=false
		_set_relative_mode(false,is_processing())
		if is_processing() and DisplayServer.get_name()!="headless": Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		_application_focused=true
		_sync_mode()
	elif what==NOTIFICATION_WM_MOUSE_ENTER:
		mouse_inside=true
		if is_inside_tree() and not _relative_mode: pointer_position=get_viewport().get_mouse_position()
	elif what==NOTIFICATION_WM_MOUSE_EXIT and not _relative_mode:
		mouse_inside=false

func _adjust_captured(event:InputEventMouse)->void:
	var at:=pointer_position
	if event is InputEventMouseMotion:
		# Godot's captured mode delivers relative raw motion rather than
		# absolute cursor updates. Convert screen units to the virtual
		# cursor's viewport units; never infer motion from event.position.
		var delta:Vector2=event.relative
		if not event.screen_relative.is_zero_approx():
			delta=get_viewport().get_screen_transform().affine_inverse().basis_xform(event.screen_relative)
		delta*=sensitivity
		var bounds:=get_viewport().get_visible_rect()
		at=(at+delta).clamp(bounds.position,bounds.end-Vector2.ONE)
		event.relative=delta
		event.screen_relative*=sensitivity
		event.velocity*=sensitivity
		event.screen_velocity*=sensitivity
	var shift:=at-event.position
	event.position=at
	event.global_position+=shift

func _input(event: InputEvent) -> void:
	if not _replaying: _sync_mode()
	if not event is InputEventMouse: return
	if _relative_mode and not _replaying:
		# Godot's native point is locked at the center. All gameplay and
		# GUI consumers receive one local event at the same virtual point.
		var adjusted:InputEventMouse=event.duplicate()
		_adjust_captured(adjusted)
		get_viewport().set_input_as_handled()
		_replaying=true
		get_viewport().push_input(adjusted,true)
		_replaying=false
		get_viewport().set_input_as_handled()
		return
	_received_event=true
	pointer_position=event.position

func _sync_shape() -> void:
	var next_style:=pointer_style()
	if next_style!=_shape_style:
		_shape_style=next_style
		reticle.queue_redraw()
		for target:Node2D in _popup_pointers.values(): target.queue_redraw()
	_shape_cell=pointer_cell()

func _process(_delta: float) -> void:
	if Input.use_accumulated_input: Input.use_accumulated_input=false
	_sync_mode()
	_sync_shape()
	# Never replace a captured virtual point with the locked native center.
	if not _relative_mode and not _received_event and DisplayServer.get_name()!="headless":
		pointer_position=get_viewport().get_mouse_position()
	_received_event=false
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
