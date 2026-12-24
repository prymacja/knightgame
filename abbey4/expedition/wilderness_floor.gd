extends "res://expedition/floor.gd"

const WildernessLayout=preload("res://expedition/wilderness_layout.gd")
const WildernessArt=preload("res://expedition/wilderness_art.gd")
const TREE_FIRST_SLOT:=28
const HorseDrive=preload("res://horse_drive.gd")
const HorseArt=preload("res://horse_art.gd")
var horse_drive:=HorseDrive.new()
var horse_present:=false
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
	horse_present=bool(host.run.get("horse_owned",false))
	horse_drive.reset(encounter.get("approach",Vector2.DOWN))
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
	if player_mounted() and not _mount_legal(player,horse_drive.heading):player=_safe_mount_entry(player)
	light.set_shader_parameter("global_light",ambient_light())
	light.set_shader_parameter("outdoor_daylight",daylight())
	light.set_shader_parameter("roof_count",0)
	light.set_shader_parameter("roof_puddle_count",0)
	light.set_shader_parameter("roof_daylight",0.)
	_sync_sun()
	_lantern()

func player_mounted()->bool:return horse_present and hp>0.

func mount_heading()->Vector2:return horse_drive.heading

func horse_pose()->Dictionary:
	return HorseArt.pose(horse_drive.heading,horse_drive.actual_speed>12. or dodge>0.,horse_drive.gait_phase,clock)

func mount_rider_offset()->Vector2:
	return Vector2(horse_pose().rider) if player_mounted() else Vector2.ZERO

func player_attack_speed_multiplier()->float:
	return HorseDrive.attack_scale(horse_drive.actual_speed,float(settings.move_speed)) if player_mounted() else 1.

func _mount_legal(at:Vector2,axis:Vector2)->bool:
	var bounds:=dungeon_bounds.grow(-HorseDrive.END_RADIUS)
	for offset:float in [-HorseDrive.HALF_LENGTH,0.,HorseDrive.HALF_LENGTH]:
		var p:=at+axis*offset
		var radius:=HorseDrive.BODY_RADIUS if offset==0. else HorseDrive.END_RADIUS
		if not bounds.has_point(p) or _resolve(p,radius).distance_squared_to(p)>.04:return false
	return true

func _safe_mount_entry(at:Vector2)->Vector2:
	# Old encounters may have been saved on foot in a gap too small for a horse.
	for ring in range(1,17):
		for i in 16:
			var p:=at+Vector2.from_angle(i*TAU/16.)*float(ring)*4.
			if _mount_legal(p,horse_drive.heading):return p
	return Vector2(plan.entry)

func _movement_velocity(movement:Vector2,speed:float,dt:float)->Vector2:
	if not player_mounted():return super._movement_velocity(movement,speed,dt)
	var previous:=horse_drive.heading
	# Stay in motion through attacks, retaining the actual speed already built.
	var next:=horse_drive.advance(movement,dt,float(settings.move_speed),guard or shieldless_aim)
	if not _mount_legal(player,horse_drive.heading):
		horse_drive.heading=previous
		horse_drive.stop()
		return Vector2.ZERO
	return next

func _dodge_velocity(movement:Vector2,speed:float,dt:float)->Vector2:
	if not player_mounted():return super._dodge_velocity(movement,speed,dt)
	# Jumping changes the vertical/guard pose, not earned horizontal momentum.
	# A stationary hop stays stationary. Held steering accelerates/brakes
	# normally; a release coasts, and a reverse cannot teleport the heading.
	return _movement_velocity(movement,speed,dt)

func _resolve_player(pos:Vector2)->Vector2:
	if not player_mounted():return super._resolve_player(pos)
	return pos if _mount_legal(pos,horse_drive.heading) else player

func _resolve_player_motion(from:Vector2,delta:Vector2,dt:float)->Vector2:
	if not player_mounted():return super._resolve_player_motion(from,delta,dt)
	return _mount_motion(from,delta,dt)

func _mount_motion(from:Vector2,delta:Vector2,dt:float,contact_from:=-1.,contact_until:=-1.)->Vector2:
	var count:=maxi(1,ceili(delta.length()/3.))
	var interval:=1./float(count)
	var result:=from
	var fraction:=0.
	var contact:bool=contact_from>=0. and contact_until>contact_from
	if contact and contact_from<=.00001:_bash_contacts()
	# Sweep the complete mounted capsule. During a bash split a boundary
	# sample at the exact windup/contact end as well; the shield's own
	# reticle checks remain independent of direction or charge speed.
	while fraction<.99999:
		var next_fraction:=minf(1.,fraction+interval)
		if contact:
			if contact_from>fraction+.00001 and contact_from<next_fraction:next_fraction=contact_from
			if contact_until>fraction+.00001 and contact_until<next_fraction:next_fraction=contact_until
		var next:=from+delta*next_fraction
		if not _mount_legal(next,horse_drive.heading):
			if contact and fraction<contact_until:
				player=result
				_bash_contacts()
			break
		result=next
		fraction=next_fraction
		if contact and fraction>=contact_from-.00001 and fraction<=contact_until+.00001:
			player=result
			_bash_contacts()
	horse_drive.resolved(from,result,dt)
	velocity=(result-from)/maxf(dt,.00001)
	_ram_contacts(from,result)
	return result
func _ram_contacts(from:Vector2,to:Vector2)->void:
	horse_drive.release_away(enemies,to)
	for d:Devil in enemies:
		if d.hp<=0. or d.elite or d.dragon or d.cantor or d.creature=="drake":continue
		if d.creature=="bandit" and int(d.bandit_data.get("grade",0))>0:continue
		if not horse_drive.crossed(d,from,to,float(settings.move_speed)):continue
		if not _clear_path(to,d.pos):continue
		horse_drive.rammed[d]=true
		var damage:=HorseDrive.ram_damage(horse_drive.actual_speed,float(settings.move_speed))
		if d.creature=="bandit":damage=float(Bandits.incoming(self,d,damage,from).damage)
		if damage<=0.:continue
		d.hp-=damage
		if d.hp<=0.:
			_finish_enemy_death(d,horse_drive.heading)
			continue
		_capture_creature_recoil(d)
		d.hurt=.12
		d.hit_stun=maxf(d.hit_stun,.27)
		d.landing_phase=-1.
		d.landing_time=0.
		d.mode="stagger"
		d.timer=.27
		d.stagger_time=.27
		d.velocity=(horse_drive.heading*.6+from.direction_to(d.pos)*.4).normalized()*190.
		painting.bleed(d.pos,.7,true)

func _bash_move(dt:float,travel_time:float,movement:Vector2)->void:
	if not player_mounted():
		super._bash_move(dt,travel_time,movement)
		return
	# The rider may bash in any direction. The horse itself only moves by
	# actual steering and earned forward momentum, including during windup
	# and recovery. No instantaneous stop, sideways lunge or speed bonus.
	velocity=_movement_velocity(movement,122.*float(settings.move_speed),dt)
	var elapsed:=BASH_SECONDS-bash_remaining
	var first:=clampf((BASH_WINDUP-elapsed)/maxf(dt,.00001),0.,1.) if travel_time>0. else -1.
	var last:=clampf((BASH_STEP_END-elapsed)/maxf(dt,.00001),0.,1.) if travel_time>0. else -1.
	player=_mount_motion(player,velocity*dt,dt,first,last)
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
	var result:Array=super.visible_props(view).filter(func(p):return p[1].kind not in ["camp","camp_cauldron_rear","camp_cauldron_front"])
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
		# The pigment's snapped top-left and native anchor define the
		# identical origin for the shadow; never independently round a
		# fractional placement or reconstruct an approximate footprint.
		var art:=WildernessArt.tree(int(tree.species))
		var root:=WildernessArt.tree_rect(tree).position+Vector2(art.anchor)*2.
		canvas._submit_solar_shadow(root,["tree",tree.species],info)
	# Low rocks contribute to the exact same opaque mask before filtering.
	for rock:Vector3 in rocks:
		if rock.z<=0.:continue
		var p:=Vector2(rock.x,rock.y)
		if not view.has_point(p):continue
		canvas.submit_solar_rock(p,rock.z,solar)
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