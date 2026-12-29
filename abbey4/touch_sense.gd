extends RefCounted

# GPU-only presentation: the one-cell probe shares physical source and
# visibility uniforms, and the overlay sits between scene crop and HUD.
const Menu=preload("res://menu_theme.gd")
const WARNING_TEXT:="You need a light source to explore deeper."
const WARNING_SIZE:=17
var warning:Node2D
var warning_material:ShaderMaterial
var warning_width:=0.
var probe:SubViewport
var probe_material:ShaderMaterial
var overlay:ColorRect
var overlay_material:ShaderMaterial
var probe_values:Dictionary={}
# The same projected 43×39 native-texel ellipse as the contact shader.
# Native ground and torso samples distinguish architectural occlusion from
# the illumination legitimately projected into the visible contact field.
const CONTACT_RADIUS:=Vector2(86.,78.)
const CONTACT_CENTER:=Vector2(0.,-26.)
const CONTACT_SAMPLE_LIMIT:=52
var sample_anchor:=Vector2.INF
var sample_points:=PackedVector3Array()

func _contact_samples(game,anchor:Vector2)->PackedVector3Array:
	if sample_anchor==anchor:return sample_points
	sample_anchor=anchor
	sample_points.clear()
	var projected:PackedVector2Array=[anchor+CONTACT_CENTER]
	for ring:Vector2 in [Vector2(16.,.98),Vector2(8.,.5)]:
		for i in int(ring.x):
			var offset:=Vector2.from_angle(float(i)*TAU/ring.x)*CONTACT_RADIUS*ring.y
			projected.append((anchor+CONTACT_CENTER+offset).snapped(Vector2(2,2)))
	# Preserve the original player's foot and torso samples as the first,
	# cheap early-out when illumination is already directly on the player.
	sample_points.append(Vector3(anchor.x,anchor.y,0.))
	sample_points.append(Vector3(anchor.x,anchor.y,39.))
	for p in projected:
		for height in [0.,39.]:
			var ground:Vector2=p+Vector2(0.,height)
			# Don't let a sample of the oval on the far side of solid
			# masonry suppress contact navigation in the current room.
			if not game.dungeon_bounds.has_point(ground) or not game._walls_clear(anchor,ground):continue
			sample_points.append(Vector3(ground.x,ground.y,height))
	return sample_points

const PHYSICAL_UNIFORMS:=[&"walls",&"diagonal_wall_mask",&"diagonal_wall_forms",&"rocks",&"solid_prop_count",&"solid_prop_boxes",&"solid_prop_heights",&"solid_prop_forms",&"solid_prop_kinds",&"prop_shape_data",
	&"opening_count",&"openings",&"opening_data",&"actor_shadow_count",&"actor_shadow_large_mask",&"actor_shadow_double_mask",&"actor_shadow_body",&"actor_shadow_axis",&"actor_shadow_pose",&"actor_shadow_soft_mask",&"actor_shadow_bee_fade",&"actor_shadow_voxels",
	&"wick",&"brightness",&"campfire_power",&"campfire_fixture",&"fixture_count",&"fixture_extra_power",&"boss_brazier_mask",&"boss_brazier_power",&"fixtures",&"fixture_grounds",
	&"roof_count",&"roof_fissures",&"roof_daylight",&"roof_light_radius",&"roof_light_height",&"roof_source_offset",&"roof_power_scale",&"dynamic_fixture_count",&"dynamic_fixture_lights",&"throwable_fire_count",&"throwable_fire_lights",&"throwable_fire_power"]

func setup(game)->void:
	probe=SubViewport.new()
	probe.size=Vector2i.ONE
	probe.disable_3d=true
	probe.render_target_update_mode=SubViewport.UPDATE_DISABLED
	game.add_child(probe)
	var cell:=ColorRect.new()
	cell.size=Vector2.ONE
	cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	probe_material=ShaderMaterial.new()
	probe_material.shader=preload("res://touch_sense_probe.gdshader")
	cell.material=probe_material
	probe.add_child(cell)
	overlay=ColorRect.new()
	overlay.size=Vector2(game.frame.size)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.hide()
	overlay_material=ShaderMaterial.new()
	overlay_material.shader=preload("res://touch_sense.gdshader")
	overlay.material=overlay_material
	game.frame.add_child(overlay)
	game.frame.move_child(overlay,1)
	overlay_material.set_shader_parameter("lit_scene",game.lit.get_texture())
	overlay_material.set_shader_parameter("pigment",game.world_buffer.get_texture())
	overlay_material.set_shader_parameter("surfaces",game.surface_buffer.get_texture())
	overlay_material.set_shader_parameter("illumination",probe.get_texture())
	# A native text-only cue, using the exact same physical exposure cell.
	# Its transparency is evaluated on the GPU; the HUD remains above it.
	warning=Node2D.new()
	warning.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	warning_material=ShaderMaterial.new()
	warning_material.shader=preload("res://touch_warning.gdshader")
	warning_material.set_shader_parameter("illumination",probe.get_texture())
	warning.material=warning_material
	warning_width=Menu.FONT.get_string_size(WARNING_TEXT,HORIZONTAL_ALIGNMENT_LEFT,-1,WARNING_SIZE).x
	warning.draw.connect(_draw_warning)
	game.frame.add_child(warning)
	game.frame.move_child(warning,2)
	warning.hide()

func _draw_warning()->void:
	Menu.draw_native_text(warning,Menu.FONT,Vector2.ZERO,WARNING_TEXT,WARNING_SIZE,Menu.INK,Color(0,0,0,.8))

func _sync_warning(game,active:bool)->void:
	warning.visible=active and not game.paused and game.hp>0 and game.phase not in [game.Phase.DEAD,game.Phase.WON]
	if not warning.visible:return
	var x:float=(float(game.frame.size.x)-warning_width)*.5
	var y:float=float(game.frame.size.y)-30.
	# For wider/multi-row loot previews use the nearest clear baseline
	# just above the items rather than drawing over their icons/names.
	var layout:Dictionary=game.hud._loot_preview_layout()
	if not layout.is_empty():
		var loot:Rect2=layout.rect
		if loot.end.x>x and loot.position.x<x+warning_width:y=minf(y,loot.position.y-12.)
	warning.position=Vector2(x,y).snapped(Vector2(2,2))
	warning_material.set_shader_parameter("pulse_clock",game.clock)

func _bind(key:StringName,value:Variant)->void:
	if value==null:return
	if probe_values.has(key) and probe_values[key]==value:return
	probe_values[key]=value
	probe_material.set_shader_parameter(key,value)

func sync(game,active:bool)->void:
	active=active and float(game.settings.global_light)<=.001
	overlay.visible=active
	_sync_warning(game,active)
	probe.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if not active:return
	_bind(&"global_light",float(game.settings.global_light))
	var has_source:=false
	for key:StringName in [&"fixture_count",&"dynamic_fixture_count",&"throwable_fire_count",&"roof_count"]:
		var raw:Variant=game.light.get_shader_parameter(key)
		var count:int=int(raw) if raw!=null else 0
		_bind(key,count)
		if key!=&"roof_count" and count>0:has_source=true
	var raw_daylight:Variant=game.light.get_shader_parameter("roof_daylight")
	var daylight:float=float(raw_daylight) if raw_daylight!=null else 0.
	_bind(&"roof_daylight",daylight)
	var placed:PackedVector2Array=game.placed_lights.duplicate()
	_bind(&"extra_count",placed.size())
	has_source=has_source or not placed.is_empty() or daylight>0.
	placed.resize(9)
	_bind(&"extra_lamps",placed)
	# In completely dark areas the probe has zero sources, so avoid
	# copying geometry or actor arrays at all. Textures are references,
	# never downloaded or copied; changed uniforms are sent only once.
	if has_source:
		var points:=_contact_samples(game,game.player.snapped(Vector2(2,2))).duplicate()
		_bind(&"contact_count",points.size())
		points.resize(CONTACT_SAMPLE_LIMIT)
		_bind(&"contact_samples",points)
		for key:StringName in PHYSICAL_UNIFORMS:
			var value:Variant=game.light.get_shader_parameter(key)
			# Older builds and manual fixtures represent full-strength fires.
			# The integrated fire-zone binder supplies the corresponding array.
			if key==&"throwable_fire_power" and value==null:
				value=PackedFloat32Array([1.,1.,1.,1.,1.,1.,1.,1.])
			_bind(key,value)
	else:
		_bind(&"contact_count",0)
	var foot:Vector2=(game.player.snapped(Vector2(2,2))+game.painting.position)*.5
	overlay_material.set_shader_parameter("foot",foot)
	overlay_material.set_shader_parameter("span",game.view_size.x/(game.VIEW.x*4.))
	overlay_material.set_shader_parameter("world_origin",-game.painting.position*.5)
