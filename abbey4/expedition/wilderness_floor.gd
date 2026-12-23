extends "res://expedition/floor.gd"

const WildernessLayout=preload("res://expedition/wilderness_layout.gd")
const WildernessArt=preload("res://expedition/wilderness_art.gd")
const TREE_FIRST_SLOT:=28
var wilderness:Dictionary={}
var tree_slots:Dictionary={}
var tree_opacity:Dictionary={}
var faded_trees:Array=[]
var chalk:Array[Rect2]=[]
var chalk_art:Dictionary={}

static func new_state()->Dictionary:
	return WildernessLayout.state()

func is_wilderness()->bool: return true

func configure_wilderness(host,encounter:Dictionary,state:Dictionary,arrival:="entry")->void:
	wilderness=encounter
	var generated:=WildernessLayout.generate(encounter)
	var no_bonus:Dictionary=state.get_or_add("legacy_loot_ids",{})
	no_bonus.merge({"wild_crate":true,"wild_barrel":true},true)
	# Configure against the same combat and loot ledgers, not run.floors.
	super.configure(host,0,generated,state,arrival)
	dungeon_bounds=WildernessLayout.BOUNDS
	chalk=WildernessArt.boundary_marks(dungeon_bounds,int(encounter.seed))
	chalk_art=WildernessArt.boundary_texture(dungeon_bounds,chalk)
	roof_fissures=[]
	# The fixed shadow/material registry reserves IDs 0–14 for walls.
	# Empty off-map sentinels keep the rocks at their original IDs. There
	# is no visible/colliding masonry anywhere in the wilderness.
	walls=[]
	for index in Layout.WALL_LIMIT:
		walls.append(Rect2(-9000.-index*4.,-9000.,0.,0.))
	for index in plan.trees.size():
		tree_slots[index]=TREE_FIRST_SLOT+index

func _ready()->void:
	super._ready()
	light.set_shader_parameter("global_light",ambient_light())
	light.set_shader_parameter("outdoor_daylight",daylight())
	light.set_shader_parameter("roof_count",0)
	light.set_shader_parameter("roof_puddle_count",0)
	light.set_shader_parameter("roof_daylight",0.)
	_sync_sun()
	_lantern()

func daylight()->float:
	return 1. # Always daylight; sky motion follows daytime clock without a night arena.

func ambient_light()->float:
	return .50

func _process(dt:float)->void:
	super._process(dt)
	light.set_shader_parameter("global_light",maxf(float(settings.global_light),ambient_light()))
	light.set_shader_parameter("outdoor_daylight",daylight())
	_sync_sun()
	_prewarm_next_solar_slot()

func _prewarm_next_solar_slot()->void:
	var slot:=WildernessArt.sun_slot(float(expedition.run.minutes)+15.)
	if slot==solar_slot():return
	# One species per frame avoids a synchronized re-bake spike when
	# the solar clock crosses the next quarter-hour boundary.
	for tree:Dictionary in plan.trees:
		var species:int=tree.species
		if not WildernessArt.sun_shadow_ready(species,slot):
			WildernessArt.sun_shadow(species,slot)
			break

func solar_slot()->int:return WildernessArt.sun_slot(float(expedition.run.minutes))

func solar_vector()->Vector2:return WildernessArt.sun_vector(solar_slot())

func _sync_sun()->void:
	var v:=solar_vector()
	light.set_shader_parameter("outdoor_sun",Vector3(-v.x,-v.y,1.).normalized())

func _lantern()->void:
	flame_power=0.
	flame_offset=Vector2.ZERO
	light.set_shader_parameter("wick",Vector3.ZERO)

func _bind_actor_shadows()->void:
	light.set_shader_parameter("actor_shadow_count",0)

func _register_obstacles()->void:
	super._register_obstacles()
	for tree:Dictionary in plan.trees:
		obstacles.append(Vector3(tree.position.x,tree.position.y,tree.radius))

func _sync_prop_shadows()->void:
	super._sync_prop_shadows()
	var boxes:PackedVector4Array=light.get_shader_parameter("solid_prop_boxes")
	var heights:PackedFloat32Array=light.get_shader_parameter("solid_prop_heights")
	var forms:PackedVector4Array=light.get_shader_parameter("solid_prop_forms")
	var kinds:PackedInt32Array=light.get_shader_parameter("solid_prop_kinds")
	var count:int=light.get_shader_parameter("solid_prop_count")
	for index in plan.trees.size():
		var tree:Dictionary=plan.trees[index]
		var slot:int=tree_slots[index]
		var p:Vector2=tree.position
		var bounds:Rect2=WildernessArt.volume(int(tree.species)).bounds
		boxes[slot]=Vector4(p.x+bounds.position.x,p.y+bounds.position.y,p.x+bounds.end.x,p.y+bounds.end.y)
		heights[slot]=WildernessArt.tree_height(int(tree.species))
		forms[slot]=Vector4(p.x,p.y,1.,0.)
		kinds[slot]=WildernessArt.TREE_SHAPE_BASE+int(tree.species)
		count=maxi(count,slot+1)
	light.set_shader_parameter("prop_shape_data",WildernessArt.shadow_texture())
	light.set_shader_parameter("solid_prop_boxes",boxes)
	light.set_shader_parameter("solid_prop_heights",heights)
	light.set_shader_parameter("solid_prop_forms",forms)
	light.set_shader_parameter("solid_prop_kinds",kinds)
	light.set_shader_parameter("solid_prop_count",count)

func spawn_destructibles()->String:
	return "Wilderness scenery is fixed for this encounter."

func configure_paving(paving)->void:
	paving.generated_bounds=dungeon_bounds.grow(192.)
	paving.generated_seed=int(wilderness.seed)
	paving.environment_theme=-1
	paving.wilderness_ground=WildernessArt.ground(plan,paving.generated_bounds)

func visible_props(view:Rect2)->Array:
	var result:Array=super.visible_props(view).filter(func(p):return p[1].kind!="camp")
	for index in plan.trees.size():
		var tree:Dictionary=plan.trees[index]
		var rect:=WildernessArt.tree_rect(tree)
		if rect.intersects(view.grow(10.)):
			result.append([tree.position,{"kind":"tree","tree":tree,"index":tree_slots[index],"sort_position":tree.position}])
	return result

func _update_cover(dt:float)->void:
	var opacity:=PackedFloat32Array()
	opacity.resize(DungeonProps.MAX_PROPS)
	opacity.fill(1.)
	var active:=false
	for index:int in tree_slots:
		var record:Dictionary=plan.trees[index]
		var slot:int=tree_slots[index]
		var target:=1.-.77*WildernessArt.tree_fade(record,player)
		var previous:float=tree_opacity.get(slot,1.)
		var current:=lerpf(previous,target,1.-exp(-dt*12.))
		if absf(current-target)<.008: current=target
		tree_opacity[slot]=current
		opacity[slot]=current
		active=active or current<.999
	light.set_shader_parameter("tree_opacity",opacity)
	for under:SubViewport in painting.underpasses:
		under.render_target_update_mode=SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED

func draw_prop(canvas,foot:Vector2,data:Dictionary)->void:
	if data.kind!="tree":
		super.draw_prop(canvas,foot,data)
		return
	if float(tree_opacity.get(data.index,1.))<.999:
		faded_trees.append(data)
		return
	_draw_tree(canvas.get_canvas_item(),canvas.surface_canvas,data)

func _draw_tree(pigment:RID,material:RID,data:Dictionary)->void:
	var tree:Dictionary=data.tree
	var info:=WildernessArt.tree(int(tree.species))
	var dest:=WildernessArt.tree_rect(tree)
	var source:=Rect2(Vector2.ZERO,info.texture.get_size())
	RenderingServer.canvas_item_add_texture_rect_region(pigment,dest,info.texture.get_rid(),source,Color(1.,1.,0.))
	RenderingServer.canvas_item_add_texture_rect_region(material,dest,info.material.get_rid(),source,Color(float(data.index)/255.,1.,.235))

# Use the same paired material/pigment underpasses as a dungeon arch.
# Full native tree art is drawn into the overlay; the lighting shader
# blends the two independently lit views continuously at every texel.
func draw_tree_fades(canvas)->void:
	var pigment:RID=canvas.spans[0].get_canvas_item()
	var material:RID=canvas.spans[1].get_canvas_item()
	RenderingServer.canvas_item_clear(pigment)
	RenderingServer.canvas_item_clear(material)
	for data:Dictionary in faded_trees:
		_draw_tree(pigment,material,data)
	faded_trees.clear()

func draw_floor_path(canvas)->void:
	var solar:=solar_vector()
	var slot:=solar_slot()
	var view:=Rect2(camera,view_size).grow(520.)
	for tree:Dictionary in plan.trees:
		if not view.has_point(tree.position): continue
		var info:=WildernessArt.sun_shadow(int(tree.species),slot)
		var at:Vector2=Vector2(tree.position)+Vector2(info.offset)
		canvas.draw_texture_rect(info.texture,Rect2(at.snapped(Vector2(2,2)),info.size),false,Color(0,0,0,.32))
		var r:float=tree.radius
		canvas._shadow_disk(tree.position,Vector2(r*1.25,r*.65),.23,2)
	# Low rocks cast shorter contact-connected penumbras in the same solar
	# direction. Their dynamic player-light blockers are never sampled.
	for rock:Vector3 in rocks:
		if rock.z<=0.:continue
		var p:=Vector2(rock.x,rock.y)
		if not view.has_point(p):continue
		for fraction:float in [.2,.55,.85]:
			canvas._shadow_disk(p+solar*rock.z*fraction,Vector2(rock.z,rock.z*.55),.14,2)
	# Chalk only at the actual collision clamp, on the ordinary world grid.
	# Single cached native texture avoids per-frame thousands of tiny
	# Canvas commands while preserving the precisely registered marks.
	if not chalk_art.is_empty():
		canvas.draw_texture_rect(chalk_art.texture,chalk_art.rect,false,Color.WHITE)

func _remember_corpse(source:Dictionary,at:Vector2,axis:Vector2,legacy:=false)->void:
	super._remember_corpse(source,at,axis,legacy)
	var id:String="corpse_"+String(source.id)
	if not legacy and floor_state.corpses.has(id) and floor_state.corpses[id].loot.is_empty():
		floor_state.corpses[id].loot={"raw_meat":1} if source.kind=="wild beast" else {"gold":2}

func exit_reachable()->bool:
	return is_calm()

func floor_title()->String:
	return {"forest":"Wilderness — Forest","plains":"Wilderness — Plains","road":"Wilderness — Road"}.get(plan.terrain,"Wilderness")