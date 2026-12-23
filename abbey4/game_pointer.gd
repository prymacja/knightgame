extends CanvasLayer

# One non-interactive pointer for the root viewport, above every menu,
# scene, native overlay and screen grading. Never replace it with an OS
# arrow when the floor is paused, unloaded or covered by inventory.
const StyleHUD = preload("res://styles/hud.gd")
const PARCHMENT := Color("e1d3b1")
const GOLD := Color("b19563")
const DARK := Color("100f0d")
var reticle := Node2D.new()
var style_hud := StyleHUD.new()
var pointer_position := Vector2.ZERO
var mouse_inside := true
var _game: WeakRef
var _popup_pointers: Dictionary={}

func _ready() -> void:
	layer=1000
	process_mode=Node.PROCESS_MODE_ALWAYS
	reticle.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	reticle.draw.connect(_draw_pointer)
	add_child(reticle)
	pointer_position=get_viewport().get_mouse_position()
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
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
	var target:=Node2D.new()
	target.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	plane.add_child(target)
	target.draw.connect(_draw_popup_pointer.bind(window,target))
	_popup_pointers[window]=target
	window.tree_exiting.connect(func(): _popup_pointers.erase(window),CONNECT_ONE_SHOT)

func _draw_popup_pointer(window:Window,target:Node2D) -> void:
	if not window.visible: return
	var at:=window.get_mouse_position()
	if window.get_visible_rect().has_point(at): _draw_shape(target,at)

func bind_game(game: Node) -> void:
	_game=weakref(game)

func active_game() -> Node:
	if _game==null: return null
	var game: Node=_game.get_ref()
	return game if is_instance_valid(game) and game.is_inside_tree() else null

func pointer_style() -> String:
	var game:=active_game()
	return game.arena_style if game!=null else "Default"

func pointer_cell() -> float:
	var game:=active_game()
	if game!=null:
		return maxf(2.,roundf(float(game.LIGHT_CELL)*game.VIEW.x*2./game.view_size.x))
	return 2.

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_MOUSE_ENTER:
		mouse_inside=true
		if is_inside_tree(): pointer_position=get_viewport().get_mouse_position()
	elif what==NOTIFICATION_WM_MOUSE_EXIT:
		mouse_inside=false

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer_position=event.position
	# Never consume the input. Controls still see the exact same event.

func _process(_delta: float) -> void:
	# Read the actual root point even if a GUI or gameplay handler consumed
	# motion before our _input. Headless checks use injected root events.
	if DisplayServer.get_name()!="headless":
		pointer_position=get_viewport().get_mouse_position()
	if Input.mouse_mode!=Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	reticle.queue_redraw()
	for window:Window in _popup_pointers:
		if is_instance_valid(window) and window.visible: _popup_pointers[window].queue_redraw()

func pointer_is_visible() -> bool:
	return mouse_inside and get_viewport().get_visible_rect().has_point(pointer_position)

func _draw_pointer() -> void:
	if not pointer_is_visible(): return
	_draw_shape(reticle,pointer_position)

func _draw_shape(target:Node2D,at:Vector2) -> void:
	var cell:=pointer_cell()
	target.draw_set_transform((at-Vector2.ONE*cell*.5).round(),0.,Vector2.ONE*cell)
	var style:=pointer_style()
	if style!="Default":
		style_hud.aim(target,style,Vector2.ZERO,1.,true)
	else:
		for y in range(-4,5):
			for x in range(-4,5):
				var d:=absi(x)+absi(y)
				if d<=4:
					var ink:=GOLD if d==0 else (PARCHMENT if d==3 else DARK)
					target.draw_rect(Rect2(Vector2(x,y),Vector2.ONE),ink)
	target.draw_set_transform(Vector2.ZERO)
