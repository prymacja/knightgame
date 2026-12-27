extends RefCounted

const ROOT := "res://art/world_map/"
const EXTRAS := "user://world-map-props.json"
const PITCH := 2.0
const SIZE := Vector2i(1200, 1176)
const GROUND := preload("res://world_ground.gdshader")
const ROUGH_SPEED:=.75
const PATH_SPEED:=1.15
const COBBLE_SPEED:=1.30
const ROAD_FEATHER_NATIVE:=14.
# Identical rounded offsets from the original eight headings at each radius.
# Hoist trigonometry out of every traversal sample, retaining iteration order.
const ROAD_RADII:=[2,4,8,12]
const ROAD_DIAGONALS:=[1,3,6,8]

# The authored overview is unchanged between journeys. Keep one exact
# base snapshot, not any user's extras or live editor/material state.
static var authored_template:Dictionary={}
static var authored_text:=""
var spec: Dictionary
var material := ShaderMaterial.new()
var _ground_parameters:Dictionary={}
var navigation: Image
var road_field:Image
var biome_field:Image
var settlement_field:Image
var solids:Image
var decks:Image
var textures := {}
var anchors := {}
var bridges := []
var props := []
var extras := []
var extras_path: String

static func point(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

func _init(path := EXTRAS,use_authored_cache:=true) -> void:
	extras_path=path
	var source:=FileAccess.get_file_as_string(ROOT+"map.json")
	spec=JSON.parse_string(source)
	if use_authored_cache and source==authored_text and not authored_template.is_empty():
		material.shader=GROUND
		_ground_parameters=authored_template.ground_parameters.duplicate()
		for key:String in _ground_parameters:material.set_shader_parameter(key,_ground_parameters[key])
		navigation=authored_template.navigation.duplicate() as Image
		road_field=authored_template.road_field.duplicate() as Image
		biome_field=authored_template.biome_field.duplicate() as Image
		settlement_field=authored_template.settlement_field.duplicate() as Image
		solids=authored_template.solids.duplicate() as Image
		decks=authored_template.decks.duplicate() as Image
		textures=authored_template.textures.duplicate()
		anchors=authored_template.anchors.duplicate()
		bridges=authored_template.bridges.duplicate(true)
		props=authored_template.props.duplicate(true)
	else:
		_build_authored()
		if use_authored_cache:
			authored_text=source
			authored_template={"ground_parameters":_ground_parameters.duplicate(),"navigation":navigation.duplicate(),"road_field":road_field.duplicate(),"biome_field":biome_field.duplicate(),"settlement_field":settlement_field.duplicate(),"solids":solids.duplicate(),"decks":decks.duplicate(),"textures":textures.duplicate(),"anchors":anchors.duplicate(),"bridges":bridges.duplicate(true),"props":props.duplicate(true)}
	# User edits are deliberately read afresh, independent of the cache.
	if FileAccess.file_exists(extras_path):
		var saved=JSON.parse_string(FileAccess.get_file_as_string(extras_path))
		if saved is Array:
			for entry in saved:
				if entry is Dictionary and anchors.has(entry.get("kind")) and entry.get("position") is Array and entry.position.size()==2:extras.append(entry)
	_refresh_props()

func _build_authored()->void:
	solids=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_L8)
	decks=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_L8)
	material.shader = GROUND
	navigation = preload("res://art/world_map/fields/navigation.png").get_image()
	for key in ["biome", "roads", "settlement", "shore"]:
		var field: Texture2D = load(ROOT + "fields/" + key + ".png")
		material.set_shader_parameter(key, field)
		_ground_parameters[key]=field
		if key=="roads": road_field=field.get_image()
		elif key=="biome": biome_field=field.get_image()
		elif key=="settlement": settlement_field=field.get_image()
	for key in ["forest_floor", "grass", "wheatfield", "dirt_path", "cobblestone", "cobble_road", "river", "lake"]:
		var tile:Texture2D=load(ROOT + "repeat_tiles/" + key + ".png")
		material.set_shader_parameter(key,tile)
		_ground_parameters[key]=tile
	_build_walls()
	for crossing in spec.bridges:
		var texture := _texture(crossing.sprite)
		var axis := Vector2.from_angle(deg_to_rad(crossing.heading_angle))
		var footprint := _deck_bounds(texture.get_image(), axis)
		for part in crossing.parts:
			var center := point(part)
			bridges.append(_sprite(texture, center, true))
			_stamp_deck(center, axis, footprint)
	# Several authored wall tiles share the exact same source and angle.
	# Cache only within this build; no region/editor state is retained.
	var rotations:Dictionary={}
	for prop in spec.props:
		if prop.kind == "knight":
			continue
		var pos := point(prop.position)
		anchors[prop.kind] = prop.get("anchor", "ground")
		var image := _texture(prop.kind)
		if absf(prop.get("angle", 0.0)) > 0.01:
			image = _cached_rotation(rotations,image,deg_to_rad(prop.angle))
		props.append(_sprite(image, pos, anchors[prop.kind] == "center"))
		var lot := Vector2i.ZERO
		match prop.kind:
			"house_two_story": lot = Vector2i(point(spec.town.house_ground_footprint_native))
			"house": lot = Vector2i(10, 7)
			"castle": lot = Vector2i(29, 13)
			"cathedral": lot = Vector2i(17, 10)
			"ruined_monastery": lot = Vector2i(23, 8)
			"well": lot = Vector2i(5, 3)
		if lot != Vector2i.ZERO:
			var start := Vector2i(pos.round()) - Vector2i(lot.x >> 1, lot.y - 1)
			solids.fill_rect(Rect2i(start, lot), Color.WHITE)

func _texture(kind: String) -> Texture2D:
	if not textures.has(kind):
		textures[kind] = load(ROOT + "props/" + kind + ".png")
	return textures[kind]

# Shared only by exact source identity and unmodified angle. All consumers
# use these immutable textures for drawing; mutable map geometry stays local.
func _cached_rotation(cache:Dictionary,source:Texture2D,angle:float)->Texture2D:
	var key:=source.get_instance_id()
	if not cache.has(key):cache[key]={}
	var angles:Dictionary=cache[key]
	if not angles.has(angle):angles[angle]=_rotate_piece(source,angle)
	return angles[angle]

# Sample rotated masonry once at native pitch. Bridges never take this path.
func _rotate_piece(texture: Texture2D, angle: float) -> Texture2D:
	var source := texture.get_image()
	var half := texture.get_size() * 0.5
	var extent := half.rotated(angle).abs().max(Vector2(half.x, -half.y).rotated(angle).abs())
	var dims := Vector2i((extent * 2.0).ceil())
	var target := Image.create_empty(dims.x, dims.y, false, Image.FORMAT_RGBA8)
	for y in dims.y:
		for x in dims.x:
			var delta := Vector2(x, y) + Vector2.ONE * 0.5 - Vector2(dims) * 0.5
			var sample := Vector2i((delta.rotated(-angle) + half).floor())
			if Rect2i(Vector2i.ZERO, source.get_size()).has_point(sample):
				target.set_pixel(x, y, source.get_pixelv(sample))
	return ImageTexture.create_from_image(target)

func _sprite(texture: Texture2D, pos: Vector2, centered: bool) -> Dictionary:
	var dims := texture.get_size()
	var offset := dims * 0.5 if centered else Vector2(floorf(dims.x * 0.5), dims.y - 1)
	return {"texture": texture, "origin": (pos - offset).round(), "depth": pos.y}

func _build_walls() -> void:
	var polygon: Array = spec.town.wall_polygon
	for i in polygon.size():
		var a := point(polygon[i-1])
		var b := point(polygon[i])
		var steps := ceili(a.distance_to(b) * 2)
		for j in steps:
			var pos := a.lerp(b, float(j) / steps)
			solids.fill_rect(Rect2i(Vector2i(pos.round()) - Vector2i(2, 2), Vector2i(5, 5)), Color.WHITE)
	for gate in spec.town.gates:
		solids.fill_rect(Rect2i(Vector2i(point(gate.position).round()) - Vector2i(5, 5), Vector2i(11, 11)), Color.BLACK)

func _project(v: Vector2, axis: Vector2) -> Vector2:
	return Vector2(v.dot(axis), axis.cross(v))

func _deck_bounds(image: Image, axis: Vector2) -> Rect2:
	var half := (Vector2(image.get_size()) - Vector2.ONE) * 0.5
	var bounds := Rect2()
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.5:
				bounds = bounds.expand(_project(Vector2(x, y) - half, axis))
	return bounds.grow(0.5)

func _stamp_deck(center: Vector2, axis: Vector2, bounds: Rect2) -> void:
	var radius := ceili(bounds.size.length())
	for y in range(-radius, radius+1):
		for x in range(-radius, radius+1):
			var cell := Vector2i(center) + Vector2i(x, y)
			if bounds.has_point(_project(Vector2(cell) - center, axis)):
				decks.set_pixelv(cell, Color.WHITE)

func walkable(cell: Vector2i) -> bool:
	# Only the authored territory outline is a traversal barrier. Water,
	# terrain, buildings, walls and props are scenery on this overview map.
	# The separate local town/village/dungeon movement rules are untouched.
	return Rect2i(Vector2i.ZERO, SIZE).has_point(cell) and navigation.get_pixelv(cell).r > .5

func can_place_decoration(cell: Vector2i) -> bool:
	# Keep the original editor's dry, unoccupied ground restriction distinct
	# from movement: walking through water or architecture does not permit
	# placing props into them.
	if not walkable(cell) or solids.get_pixelv(cell).r > .5:
		return false
	var nav:=navigation.get_pixelv(cell)
	return nav.g <= .5 and nav.b <= .5

# Read the exact native fields that the terrain shader paints; no arbitrary
# screen-space regions or new collision geometry. Dirt road/verges are red
# and blue, cobble roads green, paved town grounds settlement red.
func _road_speed(cell:Vector2i)->float:
	if not Rect2i(Vector2i.ZERO,SIZE).has_point(cell):return ROUGH_SPEED
	var nav:=navigation.get_pixelv(cell)
	if nav.r<=.5:return ROUGH_SPEED
	var deck:=decks.get_pixelv(cell).r
	if maxf(nav.g,nav.b)>.5 and deck<.5: return ROUGH_SPEED
	var road:=road_field.get_pixelv(cell)
	var settlement:=settlement_field.get_pixelv(cell)
	var dirt:=maxf(maxf(road.r,road.b*.5),deck)
	var cobble:=maxf(road.g,settlement.r)
	return maxf(lerpf(ROUGH_SPEED,PATH_SPEED,dirt),lerpf(ROUGH_SPEED,COBBLE_SPEED,cobble))

# Encounters use the very same feathered native route corridor as
# traversal speed: even an off-centre dirt verge or cobbled bridge with
# any speed gain is roadside, never a separate approximation.
func encounter_terrain(world:Vector2)->String:
	var cell:=Vector2i((world/PITCH).round())
	if not walkable(cell):return "plains"
	if travel_multiplier(world)>ROUGH_SPEED:return "road"
	var biome:=biome_field.get_pixelv(cell)
	# Forest is the combined dense/regular woods weight; grass, wheat
	# and all other open terrain retain the plains presentation.
	return "forest" if biome.r+biome.g>.55 else "plains"

func travel_multiplier(world:Vector2)->float:
	var cell:=Vector2i((world/PITCH).round())
	if not walkable(cell): return ROUGH_SPEED
	var nav:=navigation.get_pixelv(cell)
	if maxf(nav.g,nav.b)>.5 and decks.get_pixelv(cell).r<.5: return ROUGH_SPEED
	var speed:=_road_speed(cell)
	# Small radial shoulder, with a smooth taper from paved/path speed to
	# rough land. Sample only 32 neighbours of existing static native fields.
	for i in ROAD_RADII.size():
		var radius:int=ROAD_RADII[i]
		var diag:int=ROAD_DIAGONALS[i]
		var weight:=1.-smoothstep(0.,ROAD_FEATHER_NATIVE,float(radius))
		for offset:Vector2i in [Vector2i(radius,0),Vector2i(diag,diag),Vector2i(0,radius),Vector2i(-diag,diag),Vector2i(-radius,0),Vector2i(-diag,-diag),Vector2i(0,-radius),Vector2i(diag,-diag)]:
			speed=maxf(speed,lerpf(ROUGH_SPEED,_road_speed(cell+offset),weight))
	return speed

func travel(world:Vector2,motion:Vector2,base_speed:float,delta:float)->Vector2:
	# Re-sample speed at small time intervals even for an unusually long
	# frame so movement across a feathered path edge stays consistent.
	var steps:=maxi(1,ceili(delta*60.))
	var interval:=delta/steps
	for i in steps:
		world=move(world,motion*base_speed*travel_multiplier(world)*interval)
	return world
func valid_arrival(world: Vector2) -> Vector2:
	if walkable(Vector2i((world / PITCH).round())):
		return world
	for radius in range(1, 41):
		for i in range(-radius, radius+1):
			for offset in [Vector2i(i, radius), Vector2i(i, -radius), Vector2i(radius, i), Vector2i(-radius, i)]:
				var cell := Vector2i((world / PITCH).round()) + Vector2i(offset)
				if walkable(cell):
					return Vector2(cell) * PITCH
	return (point(spec.town.castle) + Vector2(0, 6)) * PITCH

func move(world: Vector2, delta: Vector2) -> Vector2:
	var steps := maxi(1, ceili(delta.length()))
	var step := delta / steps
	for i in steps:
		for axis in [Vector2(step.x, 0), Vector2(0, step.y)]:
			var next := world + Vector2(axis)
			if walkable(Vector2i((next / PITCH).round())):
				world = next
	return world

# User additions decorate the map without changing a run's routes or save validity.
func decoration(kind: String, pos: Vector2) -> Dictionary:
	return _sprite(_texture(kind), pos, anchors[kind] == "center")

func _refresh_props() -> void:
	props = props.filter(func(p): return not p.has("extra"))
	for entry in extras:
		var sprite := decoration(entry.kind, point(entry.position))
		sprite.extra = true
		props.append(sprite)
	props.sort_custom(func(a, b): return a.depth < b.depth)

func edit(kind: String, cell := Vector2i.ZERO) -> bool:
	var changed := extras.duplicate()
	if kind.is_empty():
		if changed.is_empty():
			return false
		changed.pop_back()
	else:
		if not anchors.has(kind) or not can_place_decoration(cell):
			return false
		changed.append({"kind": kind, "position": [cell.x, cell.y]})
	var file := FileAccess.open(extras_path + ".tmp", FileAccess.WRITE)
	if not file or not file.store_string(JSON.stringify(changed, "\t")):
		return false
	file.close()
	if DirAccess.rename_absolute(extras_path + ".tmp", extras_path) != OK:
		return false
	extras = changed
	_refresh_props()
	return true
