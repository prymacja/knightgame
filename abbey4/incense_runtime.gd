extends Node2D
## Stage-local controller. The field stores world-space concentration,
## not screen-space particles, and has no access to combat RNG or actors.
## The old cosmetic censer wisps remain a separate renderer.
const Field=preload("res://incense_field.gd")
const Gear=preload("res://equipment_data.gd")
const OVERLAY=preload("res://incense_overlay.gdshader")
const PASSIVE_INTERVAL:=2.
const PASSIVE_STRENGTH:=.12
const SWING_STRENGTH:=1.

var game
var field=Field.new()
var passive_ticks:Dictionary={}
var viewed_revision:=-1
var visual_clock:=0.
var viewed_clock:=-1.
var viewed_eye:=Vector2.INF
var projection:=false
var last_campaign_minute:=-1.

func setup(owner_game)->void:
	game=owner_game
	field.set_rectangle_probe(game.incense_rect_open)
	name="IncenseAtmosphere"
	scale=Vector2.ONE*.5
	hide()
	# The viewport already contains the fully lit scene. We draw after
	# that display and before the existing zoom/CRT/HUD. No smoke is
	# present in pigment, relief, shadow or actor-hit buffers.
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	game.censer_swing_emitted.connect(emit_burst)
	last_campaign_minute=game.incense_campaign_minutes()

func emit_burst(at:Vector2,fuel:String)->void:
	if game.paused or game.hp<=0. or fuel not in Gear.CENSER_FUELS:return
	if not at.is_finite():return
	if not game.incense_walkable(at):at=game.player
	if game.incense_walkable(at):field.emit(at,fuel,SWING_STRENGTH,true)

func tick(dt:float)->void:
	if game.paused or not is_finite(dt) or dt<=0.:return
	# A live floor can be kept around during a camp/time skip. Such a
	# skip ages existing smoke, but suspended menus and ordinary real
	# physics never accrue invisible passive emission.
	var minute:float=game.incense_campaign_minutes()
	if minute>=0. and last_campaign_minute>=0. and field.has_live():
		var elapsed:float=maxf(0.,minute-last_campaign_minute)*game.incense_cycle_seconds()/1440.
		if elapsed>3.:field.advance_absence(elapsed,game.is_wilderness(),game.incense_walkable)
	last_campaign_minute=minute
	var live_hands:Dictionary={}
	if game.hp>0. and game.phase!=game.Phase.DEAD:
		var forward:Vector2=game.direction.normalized()
		if forward==Vector2.ZERO:forward=Vector2.DOWN
		var right:=Vector2(-forward.y,forward.x)
		for hand:int in game.active_censer_hands():
			var slot:="right_arm" if hand==1 else "left_arm"
			var id:String=game.inventory.body.get(slot,"")
			var fuel:String=game.inventory.censer_fuel(id)
			if fuel not in Gear.CENSER_FUELS:continue
			var key:=slot+":"+id+":"+fuel
			var elapsed:float=float(passive_ticks.get(key,0.))+dt
			var at:Vector2=game.player+right*float(hand)*10.+forward*4.
			if not game.incense_walkable(at):at=game.player
			# Actual physics is subsecond; never create a huge batch on
			# resume, test time jumps or after loading a suspended floor.
			if elapsed>=PASSIVE_INTERVAL and game.incense_walkable(at):
				field.emit(at,fuel,PASSIVE_STRENGTH,false)
				elapsed=fposmod(elapsed,PASSIVE_INTERVAL)
			live_hands[key]=minf(elapsed,PASSIVE_INTERVAL)
	passive_ticks=live_hands
	if field.has_live():
		field.step(dt,game.is_wilderness(),game.incense_walkable)
		visual_clock+=minf(dt,.25)

func sync_view()->void:
	if not field.has_live():
		if visible:hide()
		return
	# _new_buffer() uses the exact same 0.5 transform for the native
	# world and material textures. Camera movement therefore changes
	# only this overlay transform, never the positions of cloud cells.
	position=game.painting.position*.5
	if material==null:
		var shader:=ShaderMaterial.new()
		shader.shader=OVERLAY
		material=shader
		projection=not game.is_wilderness() and game.has_method("wall_eye")
		shader.set_shader_parameter("projected_walls",projection)
		shader.set_shader_parameter("material_map",game.surface_buffer.get_texture())
		if projection:
			shader.set_shader_parameter("eye_height",float(game.EYE_HEIGHT))
			var box:Rect2=game.dungeon_bounds
			shader.set_shader_parameter("scene_bounds",Vector4(box.position.x,box.position.y,box.end.x,box.end.y))
	if projection:
		var eye:Vector2=game.wall_eye()
		if eye!=viewed_eye and material.shader==OVERLAY:
			material.set_shader_parameter("wall_eye",eye)
			viewed_eye=eye
	# Shader-only time changes never invalidate/rebuild the native mesh.
	if viewed_clock!=visual_clock:
		material.set_shader_parameter("smoke_clock",visual_clock)
		viewed_clock=visual_clock
	if not visible or viewed_revision!=field.revision:
		if projection and material.shader==OVERLAY:_bind_boundaries()
		show()
		viewed_revision=field.revision
		queue_redraw()

# Only nearby physical boundaries can affect an occupied or feathered
# neighbour cell. Bind this short list on field revisions, not per frame.
func _bind_boundaries()->void:
	var near:Rect2=field.active_bounds().grow(Field.CELL+12.)
	var selected:=PackedVector4Array()
	var forms:=PackedVector4Array()
	var blockers:Array=game.walls+game.voids
	for i in blockers.size():
		var box:Rect2=blockers[i]
		if not box.has_area() or not box.intersects(near) or selected.size()>=32:continue
		selected.append(Vector4(box.position.x,box.position.y,box.end.x,box.end.y))
		forms.append(game.diagonal_walls.get(i,Vector4.ZERO) if i<game.walls.size() else Vector4.ZERO)
	material.set_shader_parameter("boundary_count",selected.size())
	selected.resize(32);forms.resize(32)
	material.set_shader_parameter("boundaries",selected)
	material.set_shader_parameter("boundary_forms",forms)

func _draw()->void:
	if field.has_live():field.draw(self)

func snapshot()->Dictionary:
	if not field.has_live():return {}
	return {"minutes":game.incense_campaign_minutes(),"field":field.snapshot()}

func restore(saved:Variant)->void:
	field.clear()
	passive_ticks.clear()
	last_campaign_minute=game.incense_campaign_minutes()
	if not saved is Dictionary or not saved.get("field",{}) is Dictionary:return
	field.restore(saved.get("field",{}))
	field.step(0.,game.is_wilderness(),game.incense_walkable)
	var minute:Variant=saved.get("minutes",-1.)
	if (minute is float or minute is int) and is_finite(float(minute)) and float(minute)>=0. and last_campaign_minute>=0.:
		var elapsed:float=maxf(0.,last_campaign_minute-float(minute))*game.incense_cycle_seconds()/1440.
		if elapsed>0.:field.advance_absence(elapsed,game.is_wilderness(),game.incense_walkable)
	sync_view()

## Optional navigation path for a future smoke-averse agent. Reuse the
## exact precomputed physical grid and its terrain costs. Only the local
## cells touched by incense are temporarily weighted for this synchronous
## query. No ordinary species' navigation or global cost map changes.
func avoidance_route(grid:AStarGrid2D,from:Vector2i,to:Vector2i,fuel:String="",strength:=8.)->PackedVector2Array:
	if not grid.is_in_boundsv(from) or not grid.is_in_boundsv(to) or grid.is_point_solid(from) or grid.is_point_solid(to):return PackedVector2Array()
	if not field.has_live():return grid.get_point_path(from,to)
	var previous:Dictionary={}
	for rect:Rect2 in field.active_regions():
		var a:=Vector2i(((rect.position-grid.offset)/grid.cell_size).floor()).max(grid.region.position)
		var b:=Vector2i(((rect.end-grid.offset)/grid.cell_size).ceil()).min(grid.region.end-Vector2i.ONE)
		for y in range(a.y,b.y+1):
			for x in range(a.x,b.x+1):
				var cell:=Vector2i(x,y)
				if previous.has(cell) or grid.is_point_solid(cell):continue
				var cost:float=field.avoidance_cost(grid.get_point_position(cell),fuel)
				if cost<=0.:continue
				previous[cell]=grid.get_point_weight_scale(cell)
				grid.set_point_weight_scale(cell,float(previous[cell])*(1.+cost*clampf(strength,0.,20.)))
	var jumping:=grid.jumping_enabled
	if jumping:grid.jumping_enabled=false
	var result:=grid.get_point_path(from,to)
	if jumping:grid.jumping_enabled=true
	for cell:Vector2i in previous:grid.set_point_weight_scale(cell,previous[cell])
	return result
