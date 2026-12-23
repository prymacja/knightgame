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

func _on_node_added(node: Node) -> void:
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

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_MOUSE_ENTER:
		mouse_inside=true
		if is_inside_tree(): pointer_position=get_viewport().get_mouse_position()
	elif what==NOTIFICATION_WM_MOUSE_EXIT:
		mouse_inside=false

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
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
	# combat aim handler accepts tiny non-zero deltas as well; no OS cursor
	# sensitivity or position scaling is changed.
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
	# Round only the rendered ink in native pixel units. No speed multiplier
	# or acceleration: the centre stays within half a pixel of the click.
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
