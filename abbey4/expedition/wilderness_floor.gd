extends "res://expedition/floor.gd"

const WildernessLayout=preload("res://expedition/wilderness_layout.gd")
const WildernessArt=preload("res://expedition/wilderness_art.gd")
const Scenery=preload("res://expedition/wilderness_props.gd")
const Hives=preload("res://expedition/wilderness_hives.gd")
const OutdoorGrade=preload("res://outdoor_light.gd")
const TREE_FIRST_SLOT:=28
const SCENERY_FIRST_SLOT:=8 # wilderness has only the original supply prop in slot zero
var scenery_capsules:Array=[]
var scenery_bounds:Array[Rect2]=[]
var scenery_volumes:Array=[]
var scenery_shadow_data:ImageTexture
const HorseDrive=preload("res://horse_drive.gd")
const HorseIdle=preload("res://horse_idle.gd")
const HorseArt=preload("res://horse_art.gd")
var horse_drive:=HorseDrive.new()
var mount_maneuver:=false
# Ready pose is held while the logical attack action remains pressed.
# Physical contacts use a narrow swept ground corridor, not an expensive
# per-tick native attack ribbon or a fast succession of ordinary jabs.
const CHARGE_HALF_ANGLE:=TAU/18. # ±20 degrees around actual horse heading
const CHARGE_AIM_STEP:=TAU/32.
const CHARGE_START:=36.
const CHARGE_REACH:=114.
const CHARGE_RADIUS:=18.
const CHARGE_RELEASE_GAP:=24.
const CHARGE_SWEEP_STEP:=4.
const CHARGE_SAMPLE_PAD:=2.
const CHARGE_WINDUP:=.18
var charge_weapon:=""
var charge_axis:=Vector2.DOWN
var charge_wind:=0.
var charge_wind_total:=0.
var charge_hits:Dictionary={}
var mounted_idle:=HorseIdle.new()
var parked_idle:=HorseIdle.new()
var horse_present:=false
var horse_coat:="brown"
var parked_horse:=false
var parked_position:=Vector2.ZERO
var parked_origin:=Vector2.ZERO
var parked_heading:=Vector2.DOWN
var parked_wait:=0.
var parked_graze_delay:=0.
var parked_remaining:=0.
var parked_phase:=0.
var parked_random:=RandomNumberGenerator.new()
const PARKED_RADIUS:=76.
const REMOUNT_RANGE:=56.
const PARKED_SPEED:=23.
const PARKED_GRAZE_DELAY:=3.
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
	horse_coat=HorseArt.normalize_coat(host.run.get("horse_coat","brown"))
	horse_drive.reset(encounter.get("approach",Vector2.DOWN))
	parked_random.seed=int(encounter.seed)^0x3e68
	var saved=state.get("parked_horse",{})
	if horse_present and saved is Dictionary and saved.get("position") is Vector2 and saved.position.is_finite():
		parked_horse=true
		horse_present=false
		parked_position=saved.position
		parked_origin=saved.get("origin",parked_position)
		parked_heading=Vector2(saved.get("heading",Vector2.DOWN)).normalized()
		if parked_heading.length_squared()<.001:parked_heading=Vector2.DOWN
		parked_wait=parked_random.randf_range(1.7,4.2)
		parked_graze_delay=clampf(float(saved.get("graze_delay",0.)),0.,PARKED_GRAZE_DELAY)
	var generated:=WildernessLayout.generate(encounter)
	var no_bonus:Dictionary=state.get_or_add("legacy_loot_ids",{})
	no_bonus.merge({"wild_crate":true,"wild_barrel":true},true)
	# Configure against the same combat and loot ledgers, not run.floors.
	super.configure(host,0,generated,state,arrival)
	# Old active encounters simply start unsmoked; completed progress
	# rides the existing encounter checkpoint, never the dungeon ledger.
	if not floor_state.get("hive_smoke",{}) is Dictionary:floor_state["hive_smoke"]={}
	floor_state.get_or_add("hive_smoke",{})
	dungeon_bounds=generated.bounds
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
	scenery_capsules.clear();scenery_bounds.clear();scenery_volumes.clear()
	for prop:Dictionary in plan.get("scenery",[]):
		for cap:Dictionary in Scenery.capsules(prop):
			scenery_capsules.append(cap)
			scenery_bounds.append(Scenery.capsule_bounds(cap))
		scenery_volumes.append(Scenery.night_volume(prop))
	if not scenery_volumes.is_empty():scenery_shadow_data=Scenery.append_night_rows(WildernessArt.shadow_texture(),scenery_volumes)

func lantern_shader()->Shader:
	# Specialization is valid only for the existing roofless, masonry-
	# free encounter contract. A future authored outdoor building or roof
	# must fall back to the full shared shader rather than lose shadows.
	if not roof_fissures.is_empty() or walls.any(func(w):return w.size!=Vector2.ZERO or w.position.x> -8000.):return LANTERN
	return preload("res://expedition/wilderness_light_shader.gd").specialize(LANTERN)

func _ready()->void:
	super._ready()
	painting.paving.permanent_remains.assign(plan.get("ambush_marks",[]))
	painting.paving.painted_stain_count=-1
	painting.paving.indexed_blood_count=-1
	painting.paving.queue_redraw()
	if not plan.get("hives",[]).is_empty() and EnemyKind.known("bee_swarm"):
		var radius:=int(EnemyKind.profile("bee_swarm").radius)
		if not grids.has(radius):grids[radius]=_navigation_grid(radius)
	if player_mounted() and not _mount_legal(player,horse_drive.heading):player=_safe_mount_entry(player)
	if parked_horse and not _mount_legal(parked_position,parked_heading):
		horse_drive.reset(parked_heading)
		parked_position=_safe_mount_entry(parked_position)
		parked_origin=parked_position
	light.set_shader_parameter("outdoor_scene",true)
	_sync_sky()
	light.set_shader_parameter("roof_count",0)
	light.set_shader_parameter("roof_puddle_count",0)
	light.set_shader_parameter("roof_daylight",0.)
	_sync_sun()
	_lantern()

func player_mounted()->bool:return horse_present and hp>0.

func _parked_clearance(at:Vector2,center:Vector2,axis:Vector2)->float:
	return Geometry2D.get_closest_point_to_segment(at,center-axis*HorseDrive.HALF_LENGTH,center+axis*HorseDrive.HALF_LENGTH).distance_to(at)

# Use the actual ground capsule plus each actor's radius, not the sprite AABB.
# The exact oriented physical capsules are shared by player, follower,
# enemy, horse and path queries; no full sprite AABB collider.
func _debris_cell_clear(cell:Rect2)->bool:
	if not super._debris_cell_clear(cell):return false
	for bounds:Rect2 in scenery_bounds:
		if bounds.grow(2.).intersects(cell,true):return false
	return true

func _resolve(pos:Vector2,radius:float)->Vector2:
	var result:=super._resolve(pos,radius)
	if scenery_capsules.is_empty():return result
	for iteration in 4:
		var before:=result
		for i in scenery_capsules.size():
			if scenery_bounds[i].grow(radius).has_point(result):result=Scenery.push(scenery_capsules[i],result,radius)
		if result.is_equal_approx(before):return result
		result=super._resolve(result,radius)
	# Rare exact overlap of intersecting rails/capsules or old terrain.
	# Choose a nearby legal point rather than oscillate inside the prop.
	if scenery_capsules.any(func(c):return Scenery.distance_to(c,result)<float(c.r)+radius-.01):
		for distance in range(2,101,2):
			for h in 16:
				var candidate:=super._resolve(result+Vector2.from_angle(h*TAU/16.)*distance,radius)
				if not scenery_capsules.any(func(c):return Scenery.distance_to(c,candidate)<float(c.r)+radius-.01):return candidate
	return result

func _clear_path(a:Vector2,b:Vector2,margin:=0.0)->bool:
	if not super._clear_path(a,b,margin):return false
	var broad:=Rect2(a,b-a).abs().grow(.02)
	for i in scenery_capsules.size():
		if not scenery_bounds[i].grow(margin).intersects(broad):continue
		var c:Dictionary=scenery_capsules[i]
		if Scenery.segment_distance(c,a,b)<float(c.r)+margin:return false
	return true

func _actor_position_clear(pos:Vector2,radius:float)->bool:
	return super._actor_position_clear(pos,radius) and (not parked_horse or _parked_clearance(pos,parked_position,parked_heading)>=radius+HorseDrive.BODY_RADIUS-.01)

func _resolve_actor(from:Vector2,target:Vector2,radius:float)->Vector2:
	var ground:=super._resolve_actor(from,target,radius)
	if not parked_horse:return ground
	var clearance:=radius+HorseDrive.BODY_RADIUS
	var result:=from
	var steps:=maxi(1,ceili(ground.distance_to(from)/4.))
	for i in range(1,steps+1):
		var next:=result+(ground-from)/steps
		if _parked_clearance(next,parked_position,parked_heading)<clearance:
			var root:=Geometry2D.get_closest_point_to_segment(next,parked_position-parked_heading*HorseDrive.HALF_LENGTH,parked_position+parked_heading*HorseDrive.HALF_LENGTH)
			var away:=root.direction_to(result)
			if away.is_zero_approx():away=root.direction_to(next)
			if away.is_zero_approx():away=parked_heading.orthogonal()
			next=super._resolve(root+away*(clearance+.1),radius)
			if _parked_clearance(next,parked_position,parked_heading)<clearance or not _clear_path(result,next,maxf(0.,radius-.5)):return result
			return next # Do not let a long endpoint step cross the capsule.
		result=next
	return result

func _foot_actor_clear(pos:Vector2)->bool:
	for d:Devil in enemies:
		if d.hp>0. and d.creature!="bee_swarm" and pos.distance_to(d.pos)<d.radius+11.:return false
	if follower_party!=null:
		for a in follower_party.actors:
			if a.alive() and pos.distance_to(a.pos)<22.:return false
	return true

func _dismount_location()->Vector2:
	var axis:=horse_drive.heading
	for direction:Vector2 in [axis.orthogonal(),-axis.orthogonal(),-axis,axis]:
		for distance:float in [30.,42.,50.]:
			var p:=player+direction*distance
			if _parked_clearance(p,player,axis)<25.:continue
			if super._resolve_player(p).distance_squared_to(p)>.04 or not _clear_path(player,p,5.) or not _foot_actor_clear(p):continue
			return p
	return player

func mount_action_context()->bool:
	if player_mounted():return true
	return parked_horse and hp>0 and player.distance_to(parked_position)<=REMOUNT_RANGE and _clear_path(player,parked_position,5.) and _mount_legal(parked_position,parked_heading)

func can_toggle_mount()->bool:
	# A mount toggle must not truncate committed contact/recovery or jump
	# and must never grant a faster return to a ready combat stance.
	if (mounted_polearm_mode() and attack_held) or swing>0. or attack_queue>0. or attack_pose_hold or attack_linger_frames_left>0 or dodge>0. or dodge_queue>0. or jump_grounded_busy() or bash_remaining>0. or bash_queued or freeze>0. or mace_hit_cooldown>0.:return false
	return mount_action_context() and (not player_mounted() or _dismount_location()!=player)

func mount_action_hint()->String:
	if not can_toggle_mount():return ""
	var key:String=Bindings.hint("dismount")
	if key=="Unbound":return ""
	return key+(" to dismount" if player_mounted() else " to Mount")

func _reset_mount_pose()->void:
	cancel_mounted_charge()
	velocity=Vector2.ZERO
	_cancel_bash()
	_cancel_quick_loadout()
	painting.traced_id=-1
	painting.touched.clear()
	painting.inner_touched.clear()
	painting.sword_touched.clear()
	painting.clear_head_contacts()
	painting.sword_motion=null
	bash_queued=false
	bash_tap_left=0.
	bash_released=false
	dodge=0.
	dodge_queue=0.
	jump_prepare=0.
	jump_landing=0.
	dash_dir=Vector2.ZERO
	swing=0.
	attack_queue=0.
	queued_stab=false
	attack_pose_hold=false
	attack_linger_frames_left=0
	tap_left=0.
	released_after_tap=false
	attack_held=false
	ease.reset()

func toggle_mount()->bool:
	if not can_toggle_mount():return false
	_sfx("horse")
	if player_mounted():
		var dismount:=_dismount_location()
		parked_position=player
		parked_origin=player
		parked_heading=horse_drive.heading
		parked_horse=true
		parked_wait=parked_random.randf_range(2.,4.)
		parked_graze_delay=PARKED_GRAZE_DELAY
		parked_remaining=0.
		parked_phase=0.
		horse_present=false
		player=dismount
	else:
		player=parked_position
		horse_present=true
		parked_horse=false
		parked_remaining=0.
		parked_graze_delay=0.
	horse_drive.reset(parked_heading)
	mounted_idle.reset();parked_idle.reset()
	_reset_mount_pose()
	return true

func snapshot()->void:
	if parked_horse:
		floor_state["parked_horse"]={"position":parked_position,"origin":parked_origin,"heading":parked_heading,"graze_delay":parked_graze_delay}
	else:floor_state.erase("parked_horse")
	super.snapshot()

func _parked_legal(at:Vector2,axis:Vector2)->bool:
	if not _mount_legal(at,axis) or not HorseDrive.follower_clear(player,at,axis):return false
	for d:Devil in enemies:
		if d.hp>0. and d.creature!="bee_swarm" and (not HorseDrive.follower_clear(d.pos,at,axis) or _parked_clearance(d.pos,at,axis)<d.radius+HorseDrive.BODY_RADIUS):return false
	if follower_party!=null:
		for a in follower_party.actors:
			if a.alive() and not HorseDrive.follower_clear(a.pos,at,axis):return false
	return at.distance_to(parked_origin)<=PARKED_RADIUS

func _advance_parked_horse(dt:float)->void:
	if not parked_horse or dt<=0.:return
	# Stand quietly after the rider steps off; the grazing/wander clock
	# begins only after this delay, including after a saved reload.
	if parked_graze_delay>0.:
		var waiting:=minf(dt,parked_graze_delay)
		parked_graze_delay=maxf(0.,parked_graze_delay-waiting)
		dt-=waiting
		if dt<=.00001:return
	parked_idle.advance(dt,parked_remaining>0.,true)
	if parked_idle.active():return
	if parked_remaining<=0.:
		parked_wait-=dt
		if parked_wait>0.:return
		parked_wait=parked_random.randf_range(2.,6.)
		for i in 8:
			var axis:=Vector2.from_angle(parked_random.randi_range(0,7)*TAU/8.)
			var distance:=parked_random.randf_range(12.,27.)
			if not _parked_legal(parked_position,axis) or not _parked_legal(parked_position+axis*distance,axis):continue
			parked_heading=axis
			parked_remaining=distance
			break
		return
	var distance:=minf(PARKED_SPEED*dt,parked_remaining)
	var next:=parked_position+parked_heading*distance
	if not _parked_legal(next,parked_heading):
		parked_remaining=0.
		return
	parked_position=next
	parked_remaining-=distance
	parked_phase=fposmod(parked_phase+distance/28.,1.)

func _input(event:InputEvent)->void:
	if mounted_idle.active() and event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):mounted_idle.reset()
	super._input(event)

func _physics_process(dt:float)->void:
	super._physics_process(dt)
	if not paused and hp>0 and phase!=Phase.DEAD:
		_advance_hive_smoke(dt)
		if phase!=Phase.WON:
			_advance_parked_horse(dt)
			if player_mounted():mounted_idle.advance(dt,_ease_busy() or _move_vector()!=Vector2.ZERO or horse_drive.actual_speed>12.,false,true)

func mount_heading()->Vector2:return horse_drive.heading

func mounted_charge_active()->bool:
	return not charge_weapon.is_empty() and attack_held and mounted_polearm_mode() and inventory.weapon_item()==charge_weapon and not paused and hp>0. and phase not in [Phase.DEAD,Phase.WON]

func mounted_charge_pose_phase()->float:
	return .58 if charge_wind_total<=0. else .58*(1.-clampf(charge_wind/charge_wind_total,0.,1.))

func mounted_charge_release_tap()->bool:
	return charge_weapon.is_empty() or (inventory.weapon_item()==charge_weapon and charge_wind>0.)

func cancel_mounted_charge()->void:
	charge_weapon=""
	charge_wind=0.
	charge_wind_total=0.
	charge_hits.clear()

static func constrained_charge_axis(heading:Vector2,requested:Vector2)->Vector2:
	var h:=heading.normalized() if not heading.is_zero_approx() else Vector2.DOWN
	var desired:=h.angle()
	if not requested.is_zero_approx():
		desired+=clampf(angle_difference(h.angle(),requested.angle()),-CHARGE_HALF_ANGLE,CHARGE_HALF_ANGLE)
	# Discrete aim steps keep the cached native held pose bounded. Pick
	# the nearest actual direction *inside* the cone; never quantize out.
	var index:=roundi(desired/CHARGE_AIM_STEP)
	var best:=h
	var gap:=INF
	for offset:int in [-1,0,1]:
		var angle:float=(index+offset)*CHARGE_AIM_STEP
		if absf(angle_difference(h.angle(),angle))>CHARGE_HALF_ANGLE+.00001:continue
		var distance:=absf(angle_difference(desired,angle))
		if distance<gap:
			gap=distance
			best=Vector2.from_angle(angle)
	return best

func _charge_requested_axis()->Vector2:
	return _aim_offset() if mouse_in_window and _aim_offset().length_squared()>81. else horse_drive.heading

func _knight(dt:float,movement:Vector2,holding:bool)->void:
	var was_active:=mounted_charge_active()
	var previous_axis:=charge_axis
	var requested:=mounted_polearm_mode() and attack_held
	if not charge_weapon.is_empty() and (not requested or inventory.weapon_item()!=charge_weapon):
		cancel_mounted_charge()
		if attack_held:
			# A programmatic equipment replacement cannot turn the held
			# binding into a new weapon's attack without a fresh press.
			attack_held=false
			requested=false
	if requested and charge_weapon.is_empty() and attack_queue<=0. and swing<=0. and not attack_pose_hold and attack_linger_frames_left<=0 and broken<=0. and dodge<=0. and not jump_grounded_busy() and not throwables.active() and not throwables.aiming and bash_remaining<=0.:
		charge_weapon=inventory.weapon_item()
		_sfx("strain",-16.)
		charge_wind_total=CHARGE_WINDUP/maxf(.01,effort_rate())
		charge_wind=charge_wind_total
		charge_hits.clear()
		attack_queue=0.
		queued_stab=false
		guard=false
		shieldless_aim=false
		bash_queued=false
		dodge_queue=0.
	if mounted_charge_active():
		charge_axis=constrained_charge_axis(horse_drive.heading,_charge_requested_axis())
		direction=charge_axis
		if not was_active:previous_axis=charge_axis
		bash_queued=false
		dodge_queue=0.
	var before:=player
	# Preserve the original recovery, movement, collision and horse ram.
	super._knight(dt,movement,holding and not requested)
	if not mounted_charge_active():return
	# Resolve against the heading actually reached this physics tick, not
	# the pre-steering mouse angle or an unearned projected velocity.
	charge_axis=constrained_charge_axis(horse_drive.heading,_charge_requested_axis())
	direction=charge_axis
	var previous_wind:=charge_wind
	charge_wind=maxf(0.,charge_wind-dt)
	if previous_wind>0. and charge_wind<=0.:_spend_stamina(Cut.attack_cost(charge_weapon,true))
	if charge_wind<=0. and broken<=0. and dodge<=0. and hp>0.:
		# Only the post-windup portion of the resolved motion can hit.
		var fraction:=clampf(previous_wind/maxf(dt,.00001),0.,1.) if previous_wind>0. else 0.
		var first:=before.lerp(player,fraction)
		var first_axis:=Vector2.from_angle(lerp_angle(previous_axis.angle(),charge_axis.angle(),fraction))
		_charge_contacts(first,player,first_axis)

static func charge_gap(point:Vector2,before:Vector2,after:Vector2,axis:Vector2)->float:
	return sqrt(_charge_gap_squared(point,before,after,axis))

# Same convex swept quadrilateral and rounded edge distance, without
# allocating a polygon and four arrays per nearby creature every tick.
static func _charge_gap_squared(point:Vector2,before:Vector2,after:Vector2,axis:Vector2)->float:
	var a:=before+axis*CHARGE_START
	var b:=before+axis*CHARGE_REACH
	var shift:=after-before
	if shift.length_squared()<.00000001:
		return point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,a,b))
	var edge:=b-a
	var det:=edge.cross(shift)
	if absf(det)>.0001:
		var v:=point-a
		var longitudinal:=v.cross(shift)/det
		var across:=edge.cross(v)/det
		if longitudinal>=0. and longitudinal<=1. and across>=0. and across<=1.:return 0.
	var c:=b+shift
	var d:=a+shift
	var first:=point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,a,b))
	var second:=point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,b,c))
	var third:=point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,c,d))
	var fourth:=point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,d,a))
	return minf(minf(first,second),minf(third,fourth))

# Bound position/heading interpolation so the tip moves at most four
# world units between probes. Two units of sample tolerance cover the
# unsampled midpoint, including a fast ±20-degree aim change.
static func charge_samples(before:Vector2,after:Vector2,prior:Vector2,axis:Vector2)->Array[Vector4]:
	var rotation:=absf(angle_difference(prior.angle(),axis.angle()))
	var steps:=maxi(1,ceili((before.distance_to(after)+rotation*CHARGE_REACH)/CHARGE_SWEEP_STEP))
	var result:Array[Vector4]=[]
	for i in range(steps+1):
		var fraction:=float(i)/float(steps)
		var at:=before.lerp(after,fraction)
		var facing:=Vector2.from_angle(lerp_angle(prior.angle(),axis.angle(),fraction))
		result.append(Vector4(at.x,at.y,facing.x,facing.y))
	return result

func _charge_contacts(before:Vector2,after:Vector2,prior:=Vector2.ZERO)->void:
	# A target must genuinely leave the widened corridor before another
	# contact. Distant or dead targets retire without accumulating refs.
	for actor in charge_hits.keys():
		if not actor in enemies or actor.hp<=0. or _charge_gap_squared(actor.pos,after,after,charge_axis)>pow(actor.radius+CHARGE_RADIUS+CHARGE_RELEASE_GAP,2.):
			charge_hits.erase(actor)
	var contacts:Array=[]
	var origins:Dictionary={}
	var travel:=before.distance_to(after)
	var samples:Array[Vector4]=[]
	var first_axis:=charge_axis if prior.is_zero_approx() else prior
	var straight:=first_axis.dot(charge_axis)>.999999
	for d:Devil in enemies:
		if d.hp<=0. or d.mode=="dead" or BeeSwarm.untouchable(d) or charge_hits.has(d):continue
		var far:float=CHARGE_REACH+d.radius+CHARGE_RADIUS+CHARGE_SAMPLE_PAD+travel
		if d.pos.distance_squared_to(after)>far*far:continue
		var tolerance:float=d.radius+CHARGE_RADIUS+CHARGE_SAMPLE_PAD
		# Cheap analytic rejection for ordinary straight motion; only
		# remaining candidates need the bounded physical witness samples.
		if straight and _charge_gap_squared(d.pos,before,after,charge_axis)>tolerance*tolerance:continue
		if samples.is_empty():samples=charge_samples(before,after,first_axis,charge_axis)
		for probe:Vector4 in samples:
			var at:=Vector2(probe.x,probe.y)
			var facing:=Vector2(probe.z,probe.w)
			# No attack behind the rider; the wider tolerance accounts for
			# both handed arm offsets and the actual enemy's body radius.
			if (d.pos-at).dot(facing)<=12.:continue
			if _charge_gap_squared(d.pos,at,at,facing)>tolerance*tolerance:continue
			if not _clear_path(at,d.pos):continue
			contacts.append(d)
			origins[d]={"position":at,"axis":facing}
			break
	if contacts.is_empty():return
	# Reuse ordinary thrust resistance, condition wear and death pipeline,
	# with the exact unobstructed ground witness rather than the final
	# horse center. There is no per-target native raster or trail rebuild.
	cut=Cut.THRUST
	swing_alt=false
	swing_id+=1
	strike_condition_id=swing_id
	strike_condition_weapon=charge_weapon
	strike_condition_factor=inventory.weapon_multiplier(charge_weapon)
	painting.traced_id=-1
	for d:Devil in contacts:
		charge_hits[d]=true
		painting.touched[d]=swing_id
		painting.inner_touched[d]=swing_id
	_sweep(origins)
	painting.touched.clear()
	painting.inner_touched.clear()
	painting.sword_touched.clear()
	painting.clear_head_contacts()

func horse_pose()->Dictionary:
	if mounted_idle.active() and horse_drive.actual_speed<=12. and not _ease_busy():return HorseArt.inventory_pose(mounted_idle.pose(horse_drive.heading,horse_coat),inventory)
	return HorseArt.inventory_pose(HorseArt.pose(horse_drive.heading,horse_drive.actual_speed>12. or (mount_maneuver and velocity.length_squared()>144.) or dodge>0.,horse_drive.gait_phase,clock,horse_coat),inventory)

func mount_rider_offset()->Vector2:
	return Vector2(horse_pose().rider) if player_mounted() else Vector2.ZERO

func player_attack_speed_multiplier()->float:
	return HorseDrive.attack_scale(horse_drive.actual_speed,float(settings.move_speed)) if player_mounted() else 1.

# Mounted clearance is a query, not a penetration-resolution request.
# Never invoke the expensive nearest-legal search for a point we intend
# to reject. These are the same three authored ground discs, using the
# same round rock/wall tests, expanded prop AABBs and scenery capsules.
func _mount_point_clear(p:Vector2,radius:float)->bool:
	if plan.has("custom_floor"):
		# Preserve the general resolver for future non-wilderness geometry.
		return _resolve(p,radius).distance_squared_to(p)<=.04
	for rock:Vector3 in obstacles:
		var r:=rock.z+radius-.02
		if p.distance_squared_to(Vector2(rock.x,rock.y))<r*r:return false
	for box:Rect2 in prop_collision:
		if box.grow(radius-.02).has_point(p):return false
	for i:int in scenery_capsules.size():
		if not scenery_bounds[i].grow(radius).has_point(p):continue
		var c:Dictionary=scenery_capsules[i]
		if Scenery.distance_to(c,p)<float(c.r)+radius-.02:return false
	for box:Rect2 in walls:
		if box.has_area() and p.distance_squared_to(p.clamp(box.position,box.end))<pow(radius-.02,2.):return false
	for box:Rect2 in voids:
		if p.distance_squared_to(p.clamp(box.position,box.end))<pow(radius-.02,2.):return false
	return true

func _mount_legal(at:Vector2,axis:Vector2)->bool:
	var bounds:=dungeon_bounds.grow(-HorseDrive.END_RADIUS)
	for offset:float in [-HorseDrive.HALF_LENGTH,0.,HorseDrive.HALF_LENGTH]:
		var p:=at+axis*offset
		var radius:=HorseDrive.BODY_RADIUS if offset==0. else HorseDrive.END_RADIUS
		if not bounds.has_point(p) or not _mount_point_clear(p,radius):return false
	return true

# Check intermediate orientations as well as the end. At most ~2 world
# units of endpoint arc travel between samples, below the translation
# sweep's three-unit bound. This prevents a sharp turn tunneling a root.
func _mount_turn_clear(at:Vector2,from_axis:Vector2,to_axis:Vector2)->bool:
	var angle:=angle_difference(from_axis.angle(),to_axis.angle())
	var steps:=maxi(1,ceili(absf(angle)*HorseDrive.HALF_LENGTH/2.))
	for i in range(1,steps+1):
		if not _mount_legal(at,from_axis.rotated(angle*float(i)/steps)):return false
	return true

# At rest against a root or a wall the proposed rotation may intersect
# even though the current capsule is legal. Back/side-step a short
# collision-checked distance to make room for that pivot. This is a
# maneuver, never free forward momentum, ram damage or teleportation.
func _mount_turn_escape(at:Vector2,axis:Vector2,desired_axis:Vector2,movement:Vector2,dt:float)->Vector2:
	if movement.is_zero_approx() or dt<=0.:return Vector2.ZERO
	var target:=movement.normalized()
	var speed:=minf(HorseDrive.TURN_SPEED*maxf(.15,float(settings.move_speed)),HorseDrive.TURN_SPEED)
	var step:=minf(3.,dt*speed)
	if step<=.0001:return Vector2.ZERO
	var best:=Vector2.ZERO
	var best_score:=-INF
	# Try the intended direction, backing, and lateral repositioning.
	# Favor a route that makes the requested pivot possible soon, not
	# an arbitrarily distant teleport or a repeated push into the prop.
	for ray:Vector2 in [target,-axis,axis.orthogonal(),-axis.orthogonal(),(-axis+axis.orthogonal()).normalized(),(-axis-axis.orthogonal()).normalized(),axis]:
		var clear_steps:=0
		var turn_steps:=0
		# The lookahead is only a score; the actual move is one bounded
		# step (then _mount_motion sweeps that exact motion as usual).
		for i in range(1,13):
			var candidate:=at+ray*step*i
			if not _mount_legal(candidate,axis):break
			clear_steps=i
			if _mount_turn_clear(candidate,axis,desired_axis):
				turn_steps=i
				break
		if clear_steps==0:continue
		var score:=ray.dot(target)*2.+float(clear_steps)*.025
		if turn_steps>0:score+=10.-float(turn_steps)*.45
		if score>best_score:best_score=score;best=ray
	return best*(step/dt)

func _safe_mount_entry(at:Vector2)->Vector2:
	# Old encounters may have been saved on foot in a gap too small for a horse.
	for ring in range(1,17):
		for i in 16:
			var p:=at+Vector2.from_angle(i*TAU/16.)*float(ring)*4.
			if _mount_legal(p,horse_drive.heading):return p
	return Vector2(plan.entry)

func _movement_velocity(movement:Vector2,speed:float,dt:float)->Vector2:
	mount_maneuver=false
	if not player_mounted():return super._movement_velocity(movement,speed,dt)
	var previous:=horse_drive.heading
	# Stay in motion through attacks, retaining the actual speed already built.
	var next:=horse_drive.advance(movement,dt,float(settings.move_speed),guard or shieldless_aim,inventory.has_method("horse_armored") and inventory.horse_armored())
	if _mount_turn_clear(player,previous,horse_drive.heading):return next
	var blocked_axis:=horse_drive.heading
	horse_drive.heading=previous
	horse_drive.stop()
	var escape:=_mount_turn_escape(player,previous,blocked_axis,movement,dt)
	mount_maneuver=not escape.is_zero_approx()
	return escape

func _dodge_velocity(movement:Vector2,speed:float,dt:float)->Vector2:
	if not player_mounted():return super._dodge_velocity(movement,speed,dt)
	# Jumping changes the vertical/guard pose, not earned horizontal momentum.
	# A stationary hop stays stationary. Held steering accelerates/brakes
	# normally; a release coasts, and a reverse cannot teleport the heading.
	return _movement_velocity(movement,speed,dt)

func _resolve_player(pos:Vector2)->Vector2:
	if not player_mounted():
		var foot:=super._resolve_player(pos)
		if parked_horse and _parked_clearance(foot,parked_position,parked_heading)<25.:
			var closest:=Geometry2D.get_closest_point_to_segment(foot,parked_position-parked_heading*HorseDrive.HALF_LENGTH,parked_position+parked_heading*HorseDrive.HALF_LENGTH)
			var away:=closest.direction_to(foot)
			if away.is_zero_approx():away=parked_heading.orthogonal()
			foot=super._resolve_player(closest+away*25.)
			if _parked_clearance(foot,parked_position,parked_heading)<24.99:return player
		return foot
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
	painting.horse_braking_dust(from,result,horse_drive.heading,horse_drive.braking and dodge<=0. and horse_drive.actual_speed>12.)
	velocity=(result-from)/maxf(dt,.00001)
	_ram_contacts(from,result)
	return result
func _ram_contacts(from:Vector2,to:Vector2)->void:
	horse_drive.release_away(enemies,to)
	for d:Devil in enemies:
		if d.hp<=0. or d.elite or d.dragon or d.cantor or d.creature in ["drake","bee_swarm"]:continue
		if d.creature=="bandit" and int(d.bandit_data.get("grade",0))>0:continue
		if not horse_drive.crossed(d,from,to,float(settings.move_speed)):continue
		if not _clear_path(to,d.pos):continue
		horse_drive.rammed[d]=true
		var damage:=HorseDrive.ram_damage(horse_drive.actual_speed,float(settings.move_speed),inventory.has_method("horse_armored") and inventory.horse_armored())
		if d.creature=="bandit":damage=float(Bandits.incoming(self,d,damage,from).damage)
		if damage<=0.:continue
		_sfx("blunt",-12.,.76)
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
		if EnemyKind.bleeds(d):painting.bleed(d.pos,.7,true)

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
	return OutdoorGrade.sunlight(float(expedition.run.minutes))

func light_burn_seconds(dt:float)->float:
	# Lamps are unnecessary in full sunshine; while the sky is fading
	# their visible output and active burn time increase continuously.
	return maxf(0.,dt)*(1.-daylight())

func ambient_light()->float:
	# Apply the photographic night wash to enough neutral sky pigment
	# that roots, armor and paths remain readable even without a lamp.
	return lerpf(.88,.50,daylight())

func _sync_sky()->void:
	light.set_shader_parameter("global_light",maxf(float(settings.global_light),ambient_light()))
	light.set_shader_parameter("outdoor_daylight",daylight())
	var grade:=OutdoorGrade.grade(float(expedition.run.minutes))
	light.set_shader_parameter("outdoor_grade",Vector4(grade.r,grade.g,grade.b,grade.a))

func _process(dt:float)->void:
	super._process(dt)
	_sync_sky()
	_sync_sun()
	_prewarm_next_solar_slot()

func _prewarm_next_solar_slot()->void:
	var next:=WildernessArt.next_solar_sample(float(expedition.run.minutes))
	if OutdoorGrade.sunlight(next)<=0.:return
	var slot:=WildernessArt.sun_slot(next)
	if slot==solar_slot():return
	# One species per frame avoids a synchronized re-bake spike when
	# the solar clock crosses the next quarter-hour boundary.
	for tree:Dictionary in plan.trees:
		var species:int=tree.species
		if not WildernessArt.sun_shadow_ready(species,slot):
			WildernessArt.sun_shadow(species,slot)
			return
	for prop:Dictionary in plan.get("scenery",[]):
		if not Scenery.solar_ready(prop,slot):
			Scenery.solar_shadow(prop,slot,WildernessArt.sun_vector(slot))
			return

func solar_slot()->int:return WildernessArt.sun_slot(float(expedition.run.minutes))

func solar_vector()->Vector2:return WildernessArt.sun_vector(solar_slot())

func _sync_sun()->void:
	var v:=solar_vector()
	light.set_shader_parameter("outdoor_sun",Vector3(-v.x,-v.y,1.).normalized())

func _lantern()->void:
	if daylight()<1. and (inventory.has_torch_equipped() or censer_light_active() or not placed_lights.is_empty()):
		super._lantern()
		return
	flame_power=0.
	flame_offset=Vector2.ZERO
	light.set_shader_parameter("wick",Vector3.ZERO)

func _bind_actor_shadows()->void:
	if daylight()<1.:
		super._bind_actor_shadows()
	else:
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
	var base:=WildernessArt.shadow_texture()
	var first:=base.get_height()
	for i in scenery_volumes.size():
		var prop:Dictionary=plan.scenery[i]
		var slot:=SCENERY_FIRST_SLOT+i
		var p:=Scenery.root(prop)
		var bounds:Rect2=scenery_volumes[i].bounds
		boxes[slot]=Vector4(p.x+bounds.position.x,p.y+bounds.position.y,p.x+bounds.end.x,p.y+bounds.end.y)
		heights[slot]=float(Scenery.meta(prop.kind).height)
		forms[slot]=Vector4(p.x,p.y,1.,0.) # the volume is already rotated into world plane
		kinds[slot]=first+i
		count=maxi(count,slot+1)
	light.set_shader_parameter("prop_shape_data",scenery_shadow_data if scenery_shadow_data!=null else base)
	light.set_shader_parameter("solid_prop_boxes",boxes)
	light.set_shader_parameter("solid_prop_heights",heights)
	light.set_shader_parameter("solid_prop_forms",forms)
	light.set_shader_parameter("solid_prop_kinds",kinds)
	light.set_shader_parameter("solid_prop_count",count)

func spawn_destructibles()->String:
	return "Wilderness scenery is fixed for this encounter."

func configure_paving(paving)->void:
	paving.generated_bounds=dungeon_bounds.grow(WildernessLayout.Geometry.TERRAIN_MARGIN)
	paving.generated_seed=int(wilderness.seed)
	paving.environment_theme=-1
	paving.wilderness_ground=WildernessArt.ground(plan,paving.generated_bounds)

func parked_pose()->Dictionary:
	if parked_idle.active():return HorseArt.inventory_pose(parked_idle.pose(parked_heading,horse_coat),inventory)
	if parked_graze_delay>0.:return HorseArt.inventory_pose(HorseArt.pose(parked_heading,false,0.,clock,horse_coat),inventory)
	return HorseArt.inventory_pose(HorseArt.unmounted_pose(parked_heading,parked_remaining>0.,parked_phase,clock,horse_coat),inventory)

func visible_props(view:Rect2)->Array:
	var result:Array=super.visible_props(view).filter(func(p):return p[1].kind not in ["camp","camp_cauldron_rear","camp_cauldron_front"])
	for index in plan.trees.size():
		var tree:Dictionary=plan.trees[index]
		var rect:=WildernessArt.tree_rect(tree)
		if rect.intersects(view.grow(10.)):
			result.append([tree.position,{"kind":"tree","tree":tree,"index":tree_slots[index],"sort_position":tree.position}])
	for i in plan.get("scenery",[]).size():
		var prop:Dictionary=plan.scenery[i]
		if Scenery.rect(prop).intersects(view.grow(10.)):
			var sort_at:=Vector2(prop.position.x,Scenery.footprint(prop).end.y)
			result.append([sort_at,{"kind":"outdoor_scenery","record":prop,"index":SCENERY_FIRST_SLOT+i,"sort_position":sort_at}])
	if parked_horse and HorseArt.rect(parked_position).intersects(view.grow(20.)):
		var pose:=parked_pose()
		result.append([parked_position,{"kind":"parked_horse","sort_position":parked_position,"pose":pose}])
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

func hive_active(hive:Dictionary)->bool:
	return not floor_state.broken.has(hive.id)

func hive_smoke(hive:Dictionary)->float:
	var amount:Variant=floor_state.get("hive_smoke",{}).get(hive.id,0.)
	return clampf(float(amount),0.,Hives.SMOKE_SECONDS) if (amount is float or amount is int) and is_finite(float(amount)) else 0.

func hive_smoked(hive:Dictionary)->bool:
	return hive_smoke(hive)>=Hives.SMOKE_SECONDS

func hive_reward_available(id:String)->bool:
	for hive:Dictionary in plan.get("hives",[]):
		if hive.id==id:return (not hive_active(hive) or hive_smoked(hive)) and not floor_state.opened.has(id)
	return false

func _held_censer()->bool:
	return not active_censer_hands().is_empty()

# Clear reachable ground and a nearby held thurible are sufficient; the
# hanging hive's timber host is not itself an impossible LOS endpoint.
# Leaving, stowing or being interrupted pauses progress. A completed
# intact hive never regenerates its reward or angry cloud on re-entry.
func _advance_hive_smoke(dt:float)->void:
	if dt<=0. or paused or hp<=0. or phase==Phase.DEAD or not _held_censer() or jump_height()>5.:return
	for hive:Dictionary in plan.get("hives",[]):
		if not hive_active(hive) or hive_smoked(hive):continue
		if player.distance_squared_to(hive.position)>Hives.SMOKE_RANGE*Hives.SMOKE_RANGE or not _clear_path(player,hive.position):continue
		var previous:=hive_smoke(hive)
		var next:=minf(Hives.SMOKE_SECONDS,previous+dt)
		floor_state.hive_smoke[hive.id]=next
		if next>=Hives.SMOKE_SECONDS:
			# Publish the final reward and dispersed-bee count atomically.
			# A failed save retries with a short bounded cooldown.
			if not expedition.checkpoint():floor_state.hive_smoke[hive.id]=maxf(0.,minf(previous,Hives.SMOKE_SECONDS-.5))
		painting.queue_redraw()

func _hive_count()->int:
	var count:=0
	for hive:Dictionary in plan.get("hives",[]):
		if hive_active(hive) and not hive_smoked(hive):count+=1
	return count

func spawn_random(sprite:="",at_player:=false)->String:
	# Leave the standing nests' reserved shader/actor slots intact.
	if enemies.size()>=MAX_ENEMIES-_hive_count():return "Enemy limit reached (%d)"%MAX_ENEMIES
	return super.spawn_random(sprite,at_player)

func dropped_loot()->Array:
	var result:=super.dropped_loot()
	for hive:Dictionary in plan.get("hives",[]):
		if hive_reward_available(hive.id):
			var prior:=result.find_custom(func(r):return r.id==hive.id)
			if prior>=0:result[prior]=hive
			else:result.append(hive)
	return result

func _hive_spawn_position(hive:Dictionary,radius:float)->Vector2:
	var ground:Vector2=hive.position
	for distance in range(0,129,8):
		for h in 16:
			var candidate:Vector2=(ground+Vector2.from_angle(h*TAU/16.)*distance).snapped(Vector2.ONE*2.)
			if candidate.distance_to(player)<radius+15. or not _actor_position_clear(candidate,radius):continue
			if enemies.any(func(e):return e.hp>0. and e.pos.distance_to(candidate)<e.radius+radius+2.):continue
			return candidate
	return Vector2.INF

func break_hive(hive:Dictionary)->bool:
	# Both reward and angry cloud are committed by the same save snapshot.
	if not hive_active(hive):return false
	if hive_smoked(hive):
		# The bees already left. Breaking the empty wax shell cannot
		# create another honeycomb or reconstruct an absent swarm.
		floor_state.broken[hive.id]=true
		floor_state.prop_hits[hive.id]=0
		painting.queue_redraw()
		return true
	if not EnemyKind.known("bee_swarm") or enemies.size()>=MAX_ENEMIES:return false
	var radius:=float(EnemyKind.profile("bee_swarm").radius)
	var at:=_hive_spawn_position(hive,radius)
	if not at.is_finite():return false
	var id:String="bees_"+hive.id
	var source:Dictionary={"id":id,"sprite":"bee_swarm","kind":"insect","position":at}
	var foe:=Devil.new()
	_configure_enemy(foe,"bee_swarm")
	foe.pos=at
	foe.mode="walk"
	foe.tactic="angry" # an attacked hive stays aggro even when its host blocks sight
	alerted_until[foe]=clock+3.2
	foe.facing=signf(player.x-at.x)
	foe.cooldown=.2
	enemies.append(foe)
	floor_state.spawned_enemies.append(source)
	enemy_source_by_id[id]=source
	actor_by_id[id]=foe
	floor_state.broken[hive.id]=true
	floor_state.prop_hits[hive.id]=0
	phase=Phase.FIGHT
	phase_time=0.
	# Tiny wax flecks, without new text or an extra loot reward.
	for i in 12:
		painting.sparks.append({"pos":Hives.rect(hive).get_center(),"v":Vector2.from_angle(i*TAU/12.)*42.+Vector2(0,-10),"t":.22,"color":Color("ab8745") if i%2 else Color("71603c"),"gold":false})
	painting.queue_redraw()
	return true

func _sweep(mounted_contacts:Dictionary={})->void:
	super._sweep(mounted_contacts)
	if _mace_recoiling() or painting.traced_id!=swing_id:return
	for hive:Dictionary in plan.get("hives",[]):
		if not hive_active(hive) or player.distance_squared_to(hive.position)>240.*240. or not _clear_path(player,hive.position):continue
		if not Hives.overlaps(painting,hive):continue
		if not break_hive(hive):continue
		var weapon:=_strike_weapon()
		if Cut.recoils(weapon):painting.impact_sparks(painting.prop_contact_point,direction,7 if weapon=="torch" else 9)
		if strike_condition_id!=swing_id:
			strike_condition_id=swing_id
			strike_condition_weapon=inventory.weapon_item()
			strike_condition_factor=inventory.weapon_multiplier(strike_condition_weapon)
		if sharpness_wear_swing!=swing_id:
			sharpness_wear_swing=swing_id
			inventory.wear_weapon(strike_condition_weapon)
		expedition.checkpoint()

func _draw_host_hives(pigment:RID,material:RID,host:String,host_index:int,slot:int)->void:
	for hive:Dictionary in plan.get("hives",[]):
		if hive.host==host and hive.host_index==host_index and hive_active(hive):Hives.draw(pigment,material,hive,slot,clock,hive_smoke(hive))

func draw_prop(canvas,foot:Vector2,data:Dictionary)->void:
	if data.kind=="parked_horse":
		canvas._draw_parked_horse(foot,data.pose)
		return
	if data.kind=="outdoor_scenery":
		var record:Dictionary=data.record
		var info:=Scenery.atlas(record.kind)
		if info.is_empty():return
		var dest:=Scenery.rect(record)
		var cell:=Scenery.source(record)
		RenderingServer.canvas_item_add_texture_rect_region(canvas.get_canvas_item(),dest,info.color.get_rid(),cell,Color(1.,1.,0.))
		RenderingServer.canvas_item_add_texture_rect_region(canvas.surface_canvas,dest,info.spec.get_rid(),cell,Color(float(data.index)/255.,1.,.235))
		_draw_host_hives(canvas.get_canvas_item(),canvas.surface_canvas,"fallen",int(data.index)-SCENERY_FIRST_SLOT,int(data.index))
		return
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
	_draw_host_hives(pigment,material,"tree",int(data.index)-TREE_FIRST_SLOT,int(data.index))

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
		if daylight()<=0. or not view.has_point(tree.position): continue
		var info:=WildernessArt.sun_shadow(int(tree.species),slot)
		# The pigment's snapped top-left and native anchor define the
		# identical origin for the shadow; never independently round a
		# fractional placement or reconstruct an approximate footprint.
		var art:=WildernessArt.tree(int(tree.species))
		var root:=WildernessArt.tree_rect(tree).position+Vector2(art.anchor)*2.
		canvas._submit_solar_shadow(root,["tree",tree.species],info)
	# The same opaque solar union receives actual canonical model surface
	# projections, keeping wheel/branch gaps and ground contact. No extra
	# circle/darkness layer is stacked below a scenery prop.
	for prop:Dictionary in plan.get("scenery",[]):
		if daylight()<=0. or not view.has_point(prop.position):continue
		var info:=Scenery.solar_shadow(prop,slot,solar)
		canvas._submit_solar_shadow(Scenery.root(prop),["outdoor_scenery",prop.kind,prop.heading],info)
	for hive:Dictionary in plan.get("hives",[]):
		if daylight()<=0. or not hive_active(hive) or not view.has_point(hive.position):continue
		var info:=Hives.solar(hive,slot,solar)
		if not info.is_empty():canvas._submit_solar_shadow(Hives.shadow_foot(hive),["hive",hive.id],info)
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

func is_calm()->bool:
	for foe in enemies:
		if foe.hp>0. and not foe.incidental_wildlife:return false
	return true

func exit_reachable()->bool:
	return is_calm()

func floor_title()->String:
	if wilderness.get("regional_encounter_v5",false):
		return {"forest":"Wilderness","plains":"Plains","road":"Roadside"}.get(plan.terrain,"Wilderness")
	return {"forest":"Wilderness — Forest","plains":"Wilderness — Plains","road":"Wilderness — Road"}.get(plan.terrain,"Wilderness")
