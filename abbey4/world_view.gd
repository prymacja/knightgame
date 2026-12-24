extends "res://travel_view.gd"

const Region = preload("res://world_region.gd")
const PITCH := Region.PITCH
const Daylight=preload("res://roof_fissures.gd")
# Preserve exact terrain/actor pigments at full daylight. At night, one
# screen-space ink wash darkens them together without recoloring UI.
const NIGHT_INK:=Color("0a183d")
const NIGHT_OPACITY:=.72
var world_clock:Callable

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
	else: set_party(party)
	_update_camera()

func _valid_party_position(at:Vector2)->bool:
	return region!=null and region.walkable(Vector2i((at/PITCH).round()))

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
			player = region.travel(player,motion,WALK_SPEED*(HorseDrive.WORLD_SPEED_RATIO if uses_horse() else 1.),delta)
		is_walking = before != player
		_advance_horse(before)
		_advance_ease(delta,motion!=Vector2.ZERO)
		elapsed += delta
		_advance_party(delta)
	_update_camera()

func _cursor() -> Vector2:
	return camera_offset + get_local_mouse_position() / zoom

func _surface_entry_allowed()->bool:
	return not editing and super()

func _surface_action(event:InputEvent,local:Vector2)->bool:
	if is_instance_valid(prompt_layer) or entry_pending or not event.is_pressed() or event.is_echo(): return false
	if Bindings.matches(event,"zoom_in") or Bindings.matches(event,"zoom_out"):
		zoom=clampi(zoom+(1 if Bindings.matches(event,"zoom_in") else -1),1,3)
		_update_camera()
		return true
	if not editing and Bindings.matches(event,"camp"):
		camp_requested.emit()
		return true
	if not editing and _surface_enter_pressed(event):
		if _enter_nearest():return true
	if Bindings.matches(event,"surface_point"):
		var native:Vector2=(camera_offset+local/zoom)/PITCH
		if editing:
			_edit(selection,Vector2i(native.round()))
		else:
			for site in landmarks:
				if player.distance_to(site.position)>=INTERACTION_RADIUS: continue
				var hit:Rect2
				if site.kind=="village":
					hit=Rect2(site.position/PITCH-Vector2(45,45),Vector2(90,90))
				else:
					var sprite:=region.decoration(site.kind,site.position/PITCH)
					hit=Rect2(sprite.origin,sprite.texture.get_size())
				if hit.has_point(native): _enter_landmark(site);break
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if _surface_action(event,_pointer_at(event)):
		get_viewport().set_input_as_handled()
		return
	super(event)

func _gui_input(event: InputEvent) -> void:
	# GUI mouse events are already in this control's local coordinates.
	if event is InputEventMouse and _surface_action(event,event.position):
		get_viewport().set_input_as_handled()

static func night_factor(minutes:float)->float:
	return 1.-Daylight.daylight(minutes) if is_finite(minutes) else 0.

func night_tint()->Color:
	if editing or not world_clock.is_valid():return Color.TRANSPARENT
	var alpha:=night_factor(float(world_clock.call()))*NIGHT_OPACITY
	return Color(NIGHT_INK.r,NIGHT_INK.g,NIGHT_INK.b,alpha)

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
	# Merge actor feet into the already depth-ordered prop stream.
	# Each party member can independently pass behind/in front of a tree,
	# wall or house; never draw the entire party as a single layer.
	var ordered:Array[Dictionary]=[]
	if not editing:
		ordered.append({"depth":roundf(player.y/PITCH),"player":true})
		for actor:Dictionary in followers.actors:
			ordered.append({"depth":roundf(actor.position.y/PITCH),"player":false,"record":actor})
		ordered.sort_custom(func(a,b):return float(a.depth)<float(b.depth))
		draw_set_transform(origin,0,Vector2.ONE*zoom)
		_draw_surface_shadows(false)
	draw_set_transform(origin,0,pitch)
	var next:=0
	for sprite in region.props:
		if not view.has_point(sprite.origin): continue
		while next<ordered.size() and float(ordered[next].depth)<float(sprite.depth):
			_draw_party_entry(origin,ordered[next])
			next+=1
		draw_set_transform(origin,0,pitch)
		draw_texture(sprite.texture,sprite.origin)
	if editing:
		var preview := region.decoration(selection, (_cursor() / PITCH).round())
		draw_texture(preview.texture, preview.origin, Color(1, 1, 1, 0.68))
		return
	while next<ordered.size():
		_draw_party_entry(origin,ordered[next])
		next+=1
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Ground, scenery, bridges, figures and their shadows now share one
	# visual dusk; labels, action hints, cursor, prompts and other layers
	# are drawn afterwards with their ordinary pigments.
	var tint:=night_tint()
	if tint.a>0.:draw_rect(Rect2(Vector2.ZERO,size),tint)
	# Village names remain legible at all camera zooms and are lowered
	# behind the common HUD processing, just like other map markers.
	for village in landmarks:
		if village.kind!="village": continue
		var screen_at: Vector2=(village.position-camera_offset)*zoom+Vector2(0,-24*zoom)
		if not Rect2(Vector2(28,66),size-Vector2(56,140)).has_point(screen_at): continue
		var width:=font.get_string_size(village.label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+14.
		draw_rect(Rect2(screen_at-Vector2(width*.5,19),Vector2(width,24)),Color(0.08,0.07,0.05,.82))
		_draw_centered(village.label,screen_at,17,TEXT)
	draw_set_transform(Vector2.ZERO,0.,size/MAP_SIZE)
	_draw_travel_hint()
	if show_instructions:
		_draw_centered("WASD or arrows to move   |   Wheel to zoom", Vector2(640,682),19,TEXT)
	draw_set_transform(Vector2.ZERO)

func interaction_hint_lines()->Array:
	if editing or is_instance_valid(prompt_layer) or entry_pending: return []
	var lines:Array=[]
	var site:=_nearest_landmark()
	if not site.is_empty(): lines.append("%s  |  %s or %s to enter" % [site.label,Bindings.hint("surface_interact"),"click" if Bindings.hint("surface_point")=="Left mouse" else Bindings.hint("surface_point")])
	lines.append(Bindings.hint("camp")+" to camp")
	return lines
func _draw_party_entry(origin:Vector2,entry:Dictionary)->void:
	if entry.player: _draw_actor(origin)
	else:
		draw_set_transform(origin,0,Vector2.ONE*zoom)
		followers.draw_actor(self,entry.record)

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
