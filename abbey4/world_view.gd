extends "res://travel_view.gd"

const Region = preload("res://world_region.gd")
const PITCH := Region.PITCH

signal finished
signal camp_requested

var region: Region
var editing := false
var from_monastery := false
var zoom := 1
var ground := ColorRect.new()
var selection := "oak"
var editor_status: Label
var picker: OptionButton

# Read the actual world-map POI list in its stable source order. The
# walled town and ruined monastery deliberately keep their own routes.
static func village_sites(spec: Dictionary) -> Array[Dictionary]:
	var sites: Array[Dictionary]=[]
	for record: Dictionary in spec.get("villages",[]):
		if record.get("kind", "")!="village": continue
		var label_text:="Village "+String.chr(65+sites.size())
		sites.append({"position":Region.point(record.center)*PITCH,"label":label_text,
			"prompt":"Enter %s?" % label_text,"destination":"village:"+String(record.name),
			"kind":"village","id":String(record.name)})
	return sites

static func village_label(id:String)->String:
	var spec:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Region.ROOT+"map.json"))
	for site in village_sites(spec):
		if site.id==id: return site.label
	return "Village"

func _ready() -> void:
	mode = "world"
	super()
	mouse_filter = Control.MOUSE_FILTER_STOP
	if region == null:
		region = Region.new()
	map_extent = Vector2(Region.SIZE) * PITCH
	var town := Region.point(region.spec.town.castle) * PITCH
	var monastery := Region.point(region.spec.monastery.ruin) * PITCH
	landmarks = [
		{"position": monastery, "label": "Monastery Gate", "prompt": "Enter the ruined monastery?", "destination": "dungeon", "kind": "ruined_monastery"},
		{"position": town, "label": "Town Gate", "prompt": "Enter town?", "destination": "town", "kind": "castle"}
	]
	landmarks.append_array(village_sites(region.spec))
	if from_monastery:
		player = Region.point(region.spec.monastery.entrance_crossroads) * PITCH
	elif player == Vector2.INF:
		player = town + Vector2(46, 4)
	player = region.valid_arrival(player)
	ground.material = region.material
	region.material.set_shader_parameter("margin", MAP_SIZE / (2 * PITCH))
	ground.show_behind_parent = true
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	if editing:
		_build_editor()
	_update_camera()

func _update_camera() -> void:
	var visible_size := size / zoom
	camera_offset = (player - visible_size * 0.5).snapped(Vector2.ONE * PITCH)
	ground.position = -(camera_offset + MAP_SIZE * 0.5) * zoom
	ground.size = (map_extent + MAP_SIZE) * zoom
	queue_redraw()

func _process(delta: float) -> void:
	if is_instance_valid(prompt_layer):
		return
	var motion := _motion()
	if editing:
		player = (player + motion * delta * 580.0 / zoom).clamp(Vector2.ZERO, map_extent)
	else:
		var before := player
		if motion != Vector2.ZERO:
			facing = motion
			player = region.move(player, motion * WALK_SPEED * delta)
		is_walking = before != player
		elapsed += delta
	_update_camera()

func _cursor() -> Vector2:
	return camera_offset + get_local_mouse_position() / zoom

func _unhandled_input(event: InputEvent) -> void:
	if not editing and event is InputEventKey:
		if event.pressed and not event.echo and event.physical_keycode==KEY_C and not is_instance_valid(prompt_layer):
			get_viewport().set_input_as_handled()
			camp_requested.emit()
			return
		super(event)

func _gui_input(event: InputEvent) -> void:
	if is_instance_valid(prompt_layer):
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampi(zoom + (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 1, 3)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var native: Vector2 = (camera_offset + event.position / zoom) / PITCH
			if editing:
				_edit(selection, Vector2i(native.round()))
			else:
				for site in landmarks:
					if player.distance_to(site.position)>=INTERACTION_RADIUS: continue
					var hit:Rect2
					if site.kind=="village":
						# The village is a cluster of houses, not an individual
						# sprite. Its centre label and surrounding crossroads
						# are the interaction target.
						hit=Rect2(site.position/PITCH-Vector2(45,45),Vector2(90,90))
					else:
						var sprite:=region.decoration(site.kind,site.position/PITCH)
						hit=Rect2(sprite.origin,sprite.texture.get_size())
					if hit.has_point(native):
						_ask(site)
						break
		else:
			return
		get_viewport().set_input_as_handled()

func _draw() -> void:
	if not region:
		return
	var origin := -camera_offset * zoom
	var pitch := Vector2.ONE * PITCH * zoom
	var view := Rect2(camera_offset / PITCH, size / pitch).grow(48)
	draw_set_transform(origin, 0, pitch)
	for sprite in region.bridges:
		if view.has_point(sprite.origin):
			draw_texture(sprite.texture, sprite.origin)
	var drawn := editing
	for sprite in region.props:
		if not view.has_point(sprite.origin):
			continue
		if not drawn and sprite.depth > roundf(player.y / PITCH):
			_draw_actor(origin)
			draw_set_transform(origin, 0, pitch)
			drawn = true
		draw_texture(sprite.texture, sprite.origin)
	if editing:
		var preview := region.decoration(selection, (_cursor() / PITCH).round())
		draw_texture(preview.texture, preview.origin, Color(1, 1, 1, 0.68))
		return
	if not drawn:
		_draw_actor(origin)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Village names remain legible at all camera zooms and are lowered
	# behind the common HUD processing, just like other map markers.
	for village in landmarks:
		if village.kind!="village": continue
		var screen_at: Vector2=(village.position-camera_offset)*zoom+Vector2(0,-24*zoom)
		if not Rect2(Vector2(28,66),size-Vector2(56,140)).has_point(screen_at): continue
		var width:=font.get_string_size(village.label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+14.
		draw_rect(Rect2(screen_at-Vector2(width*.5,19),Vector2(width,24)),Color(0.08,0.07,0.05,.82))
		_draw_centered(village.label,screen_at,17,TEXT)
	var site := _nearest_landmark()
	if not site.is_empty() and not is_instance_valid(prompt_layer):
		draw_rect(Rect2(size.x/2 - 160, size.y - 85, 320, 38), Color(0.06, 0.05, 0.04, 0.9))
		_draw_centered(site.label + "   |   Space to enter", Vector2(size.x/2, size.y - 59), 19, TEXT)
	if not is_instance_valid(prompt_layer):
		_draw_centered("C  Camp",Vector2(size.x-79,size.y-28),18,TEXT)
	if show_instructions:
		_draw_centered("WASD or arrows to move   |   Wheel to zoom   |   Space or Enter nearby", Vector2(size.x/2, size.y-20), 19, TEXT)

func _draw_actor(origin: Vector2) -> void:
	draw_set_transform(origin, 0, Vector2.ONE * zoom)
	var precise := player
	player = player.snapped(Vector2.ONE * PITCH)
	_draw_knight()
	player = precise

func _build_editor() -> void:
	var holder := MarginContainer.new()
	add_child(holder)
	holder.position = Vector2(18, 18)
	var controls := _panel(holder, 260)
	controls.add_child(_label("Map editor", 26))
	controls.add_child(_label("WASD to pan  ·  Wheel to zoom\nClick dry land to place", 16))
	picker = OptionButton.new()
	picker.custom_minimum_size.y = 36
	var kinds := region.anchors.keys()
	kinds.sort()
	for kind in kinds:
		picker.add_item(String(kind).capitalize())
		if kind == selection:
			picker.select(picker.item_count - 1)
	picker.item_selected.connect(func(index): selection = kinds[index])
	controls.add_child(picker)
	editor_status = _label("Decorations auto-save", 16)
	controls.add_child(editor_status)
	controls.add_child(_button("Undo last placement", _edit.bind("")))
	controls.add_child(_button("Done", finished.emit))

func _edit(kind: String, cell := Vector2i.ZERO) -> void:
	if region.edit(kind, cell):
		editor_status.text = "Saved  ·  %d decorations" % region.extras.size()
	else:
		editor_status.text = "Nothing undone" if kind.is_empty() else "Cannot place or save here"
