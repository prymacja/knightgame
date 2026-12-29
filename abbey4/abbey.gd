extends Node2D
signal censer_swing_emitted(position:Vector2,fuel:String)
var censer_swing:=preload("res://censer_swing.gd").new(self)
const Bindings=preload("res://input_bindings.gd")

const Painting = preload("res://painting.gd")
const IncenseRuntime=preload("res://incense_runtime.gd")
var incense:IncenseRuntime
const ToadTongue=preload("res://toad_tongue.gd")
const EnemyKind = preload("res://enemy_kind.gd")
const Chief=preload("res://dog_chieftain.gd")
const WolfPack = preload("res://wolf_pack.gd")
const CanidTactics = preload("res://canid_tactics.gd")
const BatSwarm=preload("res://bat_swarm.gd")
const BeeSwarm=preload("res://bee_swarm.gd")
const AmbientIdle=preload("res://ambient_idle.gd")
const EnemyFacing=preload("res://enemy_facing.gd")
const DeathPose=preload("res://death_presentation.gd")
const Bandits = preload("res://bandit_enemy.gd")
const Skeletons=preload("res://skeleton_enemy.gd")
const BurnStatus=preload("res://burn_status.gd")
const PoisonStatus=preload("res://poison_status.gd")
const EnemyTactics=preload("res://enemy_tactics.gd")
const HealthRecovery = preload("res://health_recovery.gd")
const SwordRig = preload("res://wardrobe.gd")
const Overlay = preload("res://overlay.gd")
const LANTERN = preload("res://lantern.gdshader")
const VIEW := Vector2(640, 360)
const LIGHT_CELL := 2
const FIRES := [Vector2(390,236)]
const North = preload("res://north.gd")
const REGENT := North.REGENT
const BOUNDS := Rect2(52,-1924,1624,2434)
# Footprints of ceiling-height walls with openings between rooms.
const WALLS := [
	Rect2(548,110,40,182),Rect2(548,408,40,146),
	Rect2(1124,110,40,120),Rect2(1124,344,40,210),
	Rect2(588,260,116,32),Rect2(1020,344,104,34),
	Rect2(244,302,156,32),Rect2(148,388,36,142),
	Rect2(1324,212,42,148),Rect2(1460,390,168,36),
	Rect2(800,446,124,32),
	Rect2(714,-424,36,580),Rect2(898,-424,36,580),
	Rect2(8,-424,706,34),Rect2(934,-424,786,34)
]
const ROCKS := [
	Vector3(178,226,39),Vector3(432,416,46),Vector3(482,192,21),
	Vector3(736,236,36),Vector3(680,432,47),Vector3(738,454,19),
	Vector3(1064,470,28),Vector3(1246,390,36),Vector3(1542,226,52),
	Vector3(1596,262,24),Vector3(1432,176,20)
]
const WAVES := [
	[Vector2(633,348), Vector2(1056,283)],
	[Vector2(497,354), Vector2(1188,296), Vector2(914,398)],
	[Vector2(648,192), Vector2(1068,202), Vector2(856,284)]
]
enum Phase { READY, FIGHT, REST, WON, DEAD }

class Devil:
	var aetherial:=0 # visual-only, Normal by default
	var demon_disperse:Dictionary={} # transient death vapour, never saved
	var idol_collapse:Dictionary={} # local stone rubble, never saved
	var death_start_frame:=0
	var death_order:=-1
	var terminal_atlas_art:Dictionary={} # shared atlas crop only, not a saved texture
	var boss_one:=false # stable Boss-1 instance only; not a species flag
	# Chieftain-only committed choreography (saved by the floor ledger).
	var chief_move:="smash"
	var chief_serial:=0
	var chief_shield:=1.
	var chief_guard_wait:=0.
	var chief_dash_cooldown:=0.
	var chief_active_hit:=false
	var wound_seed:=0
	var pos: Vector2
	var velocity := Vector2.ZERO
	var facing := -1.0
	var turn_heading:=-1 # lazy native facing, independent of physical intent
	var turn_wait:=0.
	var hp := 3.
	var max_hp := 3.
	var landing_phase := -1.
	var landing_time := 0.
	# Measured flight speed and a finite post-touchdown impulse are saved
	# independently of ordinary damage knockback and contact timers.
	var leap_speed:=0.
	var landing_slide:=Vector2.ZERO
	var dust_distance:=18. # transient ground-effect cadence
	var hit_stun := 0.
	var elite := false
	var dragon := false
	var cantor := false
	var incidental_wildlife:=false # encounter-only huntable wildlife
	var charge_push:=false # swept knockback from a mounted polearm
	var creature := "" # drake / small_demon / bandit; legacy actors retain their flags
	var bandit_data:Dictionary={}
	var bandit_rig=null
	var bandit_body=null
	var skeleton_data:Dictionary={}
	var skeleton_rig=null
	var skeleton_body=null
	var mark := Vector2.ZERO
	var mode := "idle"
	var timer := 0.0
	var stagger_time := .19
	var stride := 0.0
	var hurt := 0.0
	var strike := Vector2.ZERO
	# Separate visual recoil heading from a previously committed attack.
	var recoil_facing := Vector2.ZERO
	var cooldown := 0.0
	var last_hit := -1
	var radius := 13.0
	var waypoint := Vector2.ZERO
	var repath := 0.0
	# Runtime ally target, deliberately absent from persisted enemy state.
	var ally_target=null
	var ally_mark:=Vector2.ZERO
	# A bear has one queued opposite-paw blow; the original save/attack
	# lifecycle and standard guard/stun can cancel it.
	var bear_followup:=false
	var bear_rear_interrupted:=false
	# Independent finite hive threat; persisted only for bees.
	var bee_lifetime:=BeeSwarm.LIFETIME
	var bee_stings:=BeeSwarm.STINGS
	# Fixed ground target and last physical tip contact; persist only for toads.
	var tongue_aim:=Vector2.INF
	var tongue_end:=Vector2.INF
	var tongue_height:=ToadTongue.TARGET_HEIGHT

	func leap_pose() -> float:
		# Enter the crouch over the first two ticks without delaying collision.
		var progress:=clampf(1.-timer/.30,0.,1.)
		return (.30+.46*progress)*smoothstep(0.,.11,progress)

	func landing_pose() -> float:
		# A shield can stop the launch while the demon is still crouched.
		# Uncoil from that exact pose instead of taking off after contact.
		var elapsed:=clampf(1.-landing_time/LANDING_TIME,0.,1.)
		if landing_phase<.30:
			# Point-blank blocks start at rest. Absorb the impact first.
			var compression:=lerpf(landing_phase,.30,smoothstep(0.,.32,elapsed))
			return compression*(1.-smoothstep(.32,1.,elapsed))
		if landing_phase<.40:
			return landing_phase*(1.-smoothstep(0.,1.,elapsed))
		# Keep moving through the apex, then ease into the resting pose.
		return lerpf(landing_phase,.999,elapsed*(1.35-.35*elapsed))

	var bleed_distance := 0.
	# Independent status and tactical intent (not the committed attack clip).
	var burn_remaining:=0.
	var burn_tick:=BurnStatus.PULSE_INTERVAL
	var poison_remaining:=0.
	var poison_tick:=PoisonStatus.PULSE_INTERVAL
	var tactic:=""
	var tactic_goal:=Vector2.INF
	var tactic_rethink:=0.
	var tactic_seed:=0
	var tactic_facing:=Vector2.ZERO
	# Persist individual adaptive behavior independent of temporary packs.
	# Indoor escape lifecycle. Route nodes are stage-local, while the
	# disposition/failure and mercy choice survive floor checkpoints.
	var flight_state:=""
	var flight_cornered:=false
	var flight_mercy_offered:=false
	var flight_lit:=false
	var flight_failures:=0
	var flight_last:=Vector2.INF
	var flight_wait:=0.
	var flight_path:=PackedVector2Array()
	var flight_index:=0
	var flee_failures:=0
	var flee_last:=Vector2.INF
	var flee_last_hp:=-1.
	var canid_warn_left:=-1.
	var canid_warn_clip:=""
	var canid_cower_left:=0.
	var canid_circle_time:=0.
	var canid_hunt_time:=0.
	var canid_leap_ready:=true
	var canid_leap:=false
	# Current non-attack clip is derived once per simulation tick.
	var canid_pose:=""
	var canid_pose_phase:=0.
	# Unsaved, cosmetic scheduler state (never part of the encounter ledger).
	var idle_action_clip:=""
	var idle_action_phase:=0.
	var idle_action_heading:=Vector2.ZERO
	var idle_action_wait:=-1.
	var idle_action_seed:=0
	var idle_action_serial:=0
	# Short, unsaved sensing cache avoids retracing penumbrae each tick.
	var light_probe_wait:=0.
	var light_probe_value:=0.

var tuning
var flow
var inventory = preload("res://equipment_data.gd").new()
var limitless := false
var settings: Dictionary
var last_walk := Vector2.ZERO
var queued_dir := Vector2.ZERO
var bleed_distance := 0.
const JUMP_SPEED_SCALE:=1.10
const JUMP_DISTANCE:=92.8*1.25
const JUMP_TIME := .54/JUMP_SPEED_SCALE
var jump_duration := JUMP_TIME
# Fatigue adds grounded preparation and landing; the ballistic timer remains
# fixed at the configured flight duration. Zero stamina still permits every action.
const MIN_EFFORT_RATE:=.32
const JUMP_PREP_BASE:=.24/JUMP_SPEED_SCALE
const JUMP_LAND_BASE:=.18/JUMP_SPEED_SCALE
var jump_prepare:=0.
var jump_prepare_total:=0.
var jump_landing:=0.
var jump_landing_total:=0.
var jump_effort_rate:=1.
var jump_queued_direction:=Vector2.ZERO
const LANDING_TIME := .32
const ATTACK_COST := 5.
const STAB_MULTIPLIER := 1.5
const STAB_COST := ATTACK_COST*STAB_MULTIPLIER
# Slash steel contacts: a solid body wound, or a grazing tip with more push.
const SWORD_BODY_DAMAGE := 1.
const SWORD_TIP_DAMAGE := .5
const SWORD_BODY_PUSH_SCALE := .55
const SWORD_TIP_PUSH_SCALE := 1.25
const MAX_ENEMIES := 12
var attack_held := false
var jump_speed := 0.
var painting
var follower_party=null
var wolf_pack:=WolfPack.new()
var hud
var light := ShaderMaterial.new()
# One world texel covers two game units in every camera preset.
var current_distance := -1
var zoom_distance := -1.
var zoom := ShaderMaterial.new()
var lit := SubViewport.new()
var view_size := VIEW
var world_buffer: SubViewport
var surface_buffer: SubViewport
var frame := SubViewport.new()
var display := TextureRect.new()
var camera := Vector2.ZERO
var player := Vector2(806, 328)
var direction := Vector2(0.52,-0.854)
var grids: Dictionary = {}
var exploration := false
var tube := ShaderMaterial.new()
var crt := true
var external_display := false
var direct_menu_display: CanvasLayer
var velocity := Vector2.ZERO
var impulse := Vector2.ZERO
var stride := 0.0
var hp := 100
var burn_remaining:=0.
var burn_tick:=BurnStatus.PULSE_INTERVAL
var poison_remaining:=0.
var poison_tick:=PoisonStatus.PULSE_INTERVAL
var diseased:=false
var health_recovery := HealthRecovery.new()
var stamina := 100.0
var phase := Phase.READY
var wave := 0
var phase_time := 0.0
var enemies: Array[Devil] = []
var clock := 0.0
const AtEase=preload("res://at_ease.gd")
var ease:=AtEase.new()

func at_ease_active()->bool:
	return not paused and hp>0 and not _ease_busy() and ease.active(inventory.body)

func _ease_busy()->bool:
	return throwables.active() or throwables.aiming or censer_swing.active() or not censer_swing.bindings_down.is_empty() or swing>0. or attack_pose_hold or attack_queue>0. or attack_held or dodge>0. or dodge_queue>0. or jump_grounded_busy() or guard or shieldless_aim or bash_remaining>0. or bash_queued or broken>0. or velocity.length_squared()>.01 or impulse.length_squared()>.01 or Bindings.held("guard") or Bindings.held("sneak")
var flame_offset := Vector2.ZERO
var flame_power := 1.

func _flicker(rate:float,seed_value:int) -> float:
	var t:=clock*rate
	var k:=floori(t)
	var fraction:=smoothstep(0.,1.,t-k)
	var a:=float(hash(Vector2i(k,seed_value))%1024)/512.-1.
	var b:=float(hash(Vector2i(k+1,seed_value))%1024)/512.-1.
	return lerpf(a,b,fraction)

func _lantern() -> void:
	var swell:=_flicker(1.65,19)*.15+_flicker(3.7,53)*.05+_flicker(6.2,13)*.018
	flame_power=1.+swell
	# Flicker changes the shared energy, never the player-centered light disk.
	flame_offset=Vector2.ZERO
	light.set_shader_parameter("wick",Vector3(flame_offset.x,flame_offset.y,flame_power))

# Combustion is raw status damage, not another strike. It cannot consume
# armor condition or be stopped by guard/parry/hit invulnerability.
func ignite_player(duration:=BurnStatus.DURATION)->bool:
	var newly:=BurnStatus.ignite(self,duration)
	if newly:_sfx("ember")
	return newly

func _sfx(cue:String,db:float=-15.,pitch:float=1.) -> void:
	if is_inside_tree():get_tree().call_group("soundscape","play",cue,db,pitch,.075,Vector2.ZERO)

func ignite_enemy(d:Devil,duration:=BurnStatus.DURATION)->bool:
	return d.creature not in ["skeleton","idol"] and d.mode!="dead" and not BeeSwarm.dispersing(d) and BurnStatus.ignite(d,duration)

# Poison is an independent venom status, not a physical strike.
func poison_player(duration:=PoisonStatus.DURATION)->bool:
	var newly:=PoisonStatus.apply(self,duration)
	if newly:_sfx("fizz")
	return newly

func _advance_player_poison(dt:float)->void:
	if hp<=0:
		PoisonStatus.clear(self)
		return
	var pulses:=PoisonStatus.advance(self,dt)
	if pulses<=0 or god_mode():return
	_cancel_quick_loadout()
	hp=maxi(0,hp-_mounted_hp_damage(float(pulses)*PoisonStatus.HUMAN_DAMAGE))
	if hp==0:
		PoisonStatus.clear(self)
		BurnStatus.clear(self)
		_cancel_bash()
		phase=Phase.DEAD
		phase_time=0.
func poison_enemy(d:Devil,duration:=PoisonStatus.DURATION)->bool:
	return d.creature!="idol" and d.mode!="dead" and not BeeSwarm.dispersing(d) and PoisonStatus.apply(d,duration)

func _advance_enemy_poison(d:Devil,dt:float)->void:
	if d.hp<=0. or d.mode=="dead":
		PoisonStatus.clear(d)
		return
	var pulses:=PoisonStatus.advance(d,dt)
	if pulses<=0:return
	d.hp=maxf(0.,d.hp-pulses*PoisonStatus.damage(d.max_hp))
	if d.hp<=0.:_finish_enemy_death(d,player.direction_to(d.pos))

func _mounted_hp_damage(damage:float)->int:
	if not player_mounted():return roundi(damage)
	# Barding protects the mounted rider after their own guard/armor:
	# preserve the original 50% reduction, then reduce the remainder 75%.
	return roundi(damage*.5*(.25 if inventory.has_method("horse_armored") and inventory.horse_armored() else 1.))

func _advance_player_burn(dt:float)->void:
	if hp<=0:
		BurnStatus.clear(self)
		return
	var pulses:=BurnStatus.advance(self,dt)
	if pulses<=0 or god_mode():return
	_cancel_quick_loadout()
	hp=maxi(0,hp-_mounted_hp_damage(float(pulses*BurnStatus.PLAYER_DAMAGE)))
	if hp==0:
		BurnStatus.clear(self)
		PoisonStatus.clear(self)
		_cancel_bash()
		phase=Phase.DEAD
		phase_time=0.

func _advance_enemy_burn(d:Devil,dt:float)->void:
	if d.hp<=0. or d.mode=="dead":
		BurnStatus.clear(d)
		return
	var pulses:=BurnStatus.advance(d,dt)
	if pulses<=0:return
	d.hp=maxf(0.,d.hp-pulses*BurnStatus.enemy_damage(d.max_hp))
	if d.hp<=0.:
		_finish_enemy_death(d,player.direction_to(d.pos))

# Fixed-size shared dynamic fixture list: one player + every enemy may
# burn simultaneously, with another source for each bandit-carried lamp.
# Nothing evicts a camp, wall fixture or roof aperture. Packed type and
# caster ID let the actual fixture shader ignore the emitting body only.
func _bind_dynamic_fire_lights()->void:
	var sources:=PackedVector4Array()
	var lit_bandits:=0
	if hp>0 and BurnStatus.active(self):
		var ground:=player.snapped(Vector2(2,2))
		var lift:=BurnStatus.EMITTER_HEIGHT+jump_height()
		if has_method("mount_rider_offset"):
			lift-=Vector2(call("mount_rider_offset")).y
		sources.append(Vector4(ground.x,ground.y,lift,0.))
	for index in mini(enemies.size(),MAX_ENEMIES):
		var actor:=enemies[index]
		if actor.hp<=0. or actor.mode=="dead":continue
		var ground:=actor.pos.snapped(Vector2(2,2))
		if BurnStatus.active(actor):
			sources.append(Vector4(ground.x,ground.y,BurnStatus.EMITTER_HEIGHT,float(index+1)))
		if actor.creature=="bandit" and has_method("bandit_light_item"):
			var item:String=call("bandit_light_item",actor)
			if item in ["torch","lantern"]:
				lit_bandits|=1<<index
				if not is_wilderness() or light_burn_seconds(1.)>0.:
					var kind:=1 if item=="torch" else 2
					sources.append(Vector4(ground.x,ground.y,39.,float(index+1+16*kind)))
	var fire_sources:=PackedVector4Array()
	var fire_power:=PackedFloat32Array()
	for zone:Dictionary in throwables.zones:
		if zone.id=="flame_flask":
			fire_sources.append(Vector4(zone.position.x,zone.position.y,16.,48.))
			fire_power.append(Throwables.fire_opacity(zone))
	light.set_shader_parameter("throwable_fire_count",fire_sources.size())
	fire_sources.resize(8)
	fire_power.resize(8)
	light.set_shader_parameter("throwable_fire_lights",fire_sources)
	light.set_shader_parameter("throwable_fire_power",fire_power)
	light.set_shader_parameter("bandit_lamp_sheets",lit_bandits)
	light.set_shader_parameter("dynamic_fixture_count",sources.size())
	sources.resize(25)
	light.set_shader_parameter("dynamic_fixture_lights",sources)

const Throwables=preload("res://throwables.gd")
var throwables:=Throwables.new()
const Rocket=preload("res://rocket.gd")
var rockets:=Rocket.new()

var swing := 0.0
var attack_effort_rate:=1.
var swing_id := 0
var strike_condition_id:=-1
var strike_condition_weapon:=""
var strike_condition_factor:=1.
# Alternate is an input property, not inferred from the animation clip
# (the mace also cycles ordinary overhead cuts).
var swing_alt:=false
var mace_recoil_swing:=-1
var mace_recoil_duration:=.18
var mace_recoil_phase:=0.
const MACE_HIT_COOLDOWN:=.18
var mace_hit_cooldown:=0.
var sharpness_wear_swing:=-1
var attack_linger_frames_left := 0
var attack_pose_hold := false
# A genuine flesh contact retires the stabbing hit mask immediately.
# The arm stays extended for a short actual-time hold, then withdraws.
const STAB_LODGED_SECONDS:=.24
const STAB_EXTENSION_PHASE:=.644
var stab_lodged_swing:=-1
var stab_hold_left:=0.
var stab_pending_target:Devil
var stab_pending_velocity:=Vector2.ZERO
var hold_direction := Vector2.RIGHT
const Cut = preload("res://blade.gd")
var cut := 0
var combo := false
var attack_queue := 0.0
var guard := false
var guard_age := 0.0
const SHIELD = preload("res://art/shield.png")
const SHIELD_ORIGIN := Vector2(28.5,-4.)
const WOODEN_ORIGIN := Vector2(19.5,-9.)
const BITE_WIND := .41
const CHANT := .65
const BLAST_RADIUS := 56.
const DOUBLE_TAP := .20 # RMB shield bash keeps its original window.
const ATTACK_DOUBLE_TAP := .30
# Special LMB gestures use the wider pre-release window; both gestures
# retain the original combat-speed adjustment.
const BASH_COST:=30.
const BASH_SECONDS:=.24
const BASH_WINDUP:=.025
const BASH_STEP_END:=.16
const BASH_STEP_SPEED:=255.
const BASH_CONTACT_MARGIN:=5.
var bash_tap_left:=0.
var bash_rmb_held:=false
var bash_released:=false
var bash_queued:=false
var bash_remaining:=0.
var bash_effort_rate:=1.
var bash_direction:=Vector2.RIGHT
var bash_shield:=""
var bash_hit_targets:Dictionary={}
var tap_left := 0.
var released_after_tap := false
var queued_stab := false
var slash_index := 0
var swing_duration := .49
const REPAIR_DELAY := 3.2
const SHIELD_LOCK := 5.
const WOOD_BARRIER := 65.
const WOOD_REPAIR_DELAY := 2.
const WOOD_SHIELD_LOCK := 3.
const CHEST := Vector2(0,29)
var shield_runs: Array[Rect2] = []
var weak_guard_runs: Array[Rect2] = []
var wooden_guard_runs: Array[Rect2] = []
var wooden_guard_mask: ImageTexture
var weak_guard_mask: ImageTexture
const WEAK_ORIGIN := Vector2(10.5,-13.)
var shieldless_aim := false
var shield_lock := 0.
var barrier := 100.0
var barrier_shown := 100.0
var repair_wait := 0.0
var broken := 0.0
var dodge := 0.0
var dash_dir := Vector2.ZERO
var invulnerable := 0.0
var flash := 0.0
var injury := 0.0
var parry := 0.0
var freeze := 0.0
var paused := false
var cursor := Vector2(504, 275)
var pointer := Vector2.ZERO
var obstacles: Array[Vector3] = []
var combo_window := 0.0
var dodge_queue := 0.0
var eruption := Vector2.ZERO
var eruption_time := 0.0
var mouse_in_window := true
var aimed := false
var cover: Array[float] = []

var walls: Array = WALLS
const DiagonalMasonry=preload("res://diagonal_masonry.gd")
var diagonal_walls:Dictionary={}
func wall_local_point(point:Vector2,index:int)->Vector2:
	return DiagonalMasonry.local(point,walls[index],diagonal_walls[index]) if diagonal_walls.has(index) else point
func wall_local_bounds(index:int)->Rect2:
	return DiagonalMasonry.local_box(diagonal_walls[index]) if diagonal_walls.has(index) else walls[index]
func wall_world_point(point:Vector2,index:int)->Vector2:
	return DiagonalMasonry.world(point,walls[index],diagonal_walls[index]) if diagonal_walls.has(index) else point
func wall_gap(point:Vector2,index:int)->float:
	var local:=wall_local_point(point,index)
	var box:=wall_local_bounds(index)
	return local.distance_to(local.clamp(box.position,box.end))
func bind_diagonal_walls(shader:ShaderMaterial)->void:
	var forms:=PackedVector4Array()
	forms.resize(15)
	var mask:=0
	for index:int in diagonal_walls:
		if index<0 or index>=15:continue
		forms[index]=diagonal_walls[index]
		mask|=1<<index
	shader.set_shader_parameter("diagonal_wall_mask",mask)
	shader.set_shader_parameter("diagonal_wall_forms",forms)
var rocks: Array = ROCKS
var fires: Array = FIRES
var dungeon_bounds := BOUNDS
var voids: Array = North.VOID
var has_regent := true
var stamina_cap := 100.

func wall_face_height() -> float:
	return 56.

func _update_cover(dt: float) -> void:
	# Blend both in space and time so walking past a corner or dashing
	# through the fade zone cannot switch an entire wall in a single frame.
	for i in cover.size():
		var gap: float
		var above: float
		var extent: float
		if i<walls.size():
			var wall: Rect2 = walls[i]
			gap = absf(player.x-wall.get_center().x)-wall.size.x*0.5
			above = wall.position.y-player.y
			extent = wall_face_height()+6.
		else:
			var rock: Vector3 = rocks[i-walls.size()]
			gap = absf(player.x-rock.x)-rock.z*0.83
			above = rock.y-player.y
			extent = rock.z*1.52
		var amount := (1.-smoothstep(4.,39.,gap))*smoothstep(-12.,10.,above)*(1.-smoothstep(extent-14.,extent+34.,above))
		var reduction := .75 if i<walls.size() else .79
		cover[i] = lerpf(cover[i],1.-amount*reduction,1.-exp(-dt*9.))

func _new_buffer() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW*2.)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE*0.5)
	return viewport

func lantern_shader()->Shader:
	return LANTERN

func _exit_tree()->void:
	# The expedition snapshots committed ally IDs before detaching its
	# stage. Break runtime-only reciprocal targets on teardown, not while
	# either participant is still fighting or while the save is written.
	if follower_party!=null:follower_party.release_combat_links()

func _ready() -> void:
	throwables.game=self
	rockets.game=self
	pointer=get_local_mouse_position()
	_read_guard_mask(SHIELD, SHIELD_ORIGIN, shield_runs)
	wooden_guard_mask = _make_wooden_guard()
	_read_guard_mask(wooden_guard_mask, WOODEN_ORIGIN, wooden_guard_runs)
	barrier = clampf(barrier,0.,guard_capacity())
	barrier_shown = clampf(barrier_shown,0.,guard_capacity())
	weak_guard_mask = _make_weak_guard()
	_read_guard_mask(weak_guard_mask, WEAK_ORIGIN, weak_guard_runs)
	cover.resize(walls.size()+rocks.size())
	cover.fill(1.)
	world_buffer = _new_buffer()
	surface_buffer = _new_buffer()
	painting = Painting.new()
	painting.game = self
	surface_buffer.add_child(painting.surfaces)
	world_buffer.add_child(painting)
	if painting.has_method("mount"):
		painting.mount(world_buffer,surface_buffer)
	lit.size=Vector2i(VIEW*2.)
	lit.disable_3d=true
	lit.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(lit)
	frame.size = lit.size
	frame.disable_3d = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(frame)
	display.size = VIEW*2.
	display.texture = world_buffer.get_texture()
	display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.shader = lantern_shader()
	light.set_shader_parameter("material_map", surface_buffer.get_texture())
	light.set_shader_parameter("campfire_power",1.65)
	light.set_shader_parameter("wall_height",wall_face_height())
	display.material = light
	lit.add_child(display)
	incense=IncenseRuntime.new()
	incense.setup(self)
	lit.add_child(incense)
	var crop:=TextureRect.new()
	crop.texture=lit.get_texture()
	crop.size=VIEW*2.
	crop.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	crop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	zoom.shader=preload("res://zoom.gdshader")
	crop.material=zoom
	frame.add_child(crop)
	hud = Overlay.new()
	hud.game = self
	frame.add_child(hud)
	var monitor := TextureRect.new()
	monitor.size = VIEW*2
	monitor.texture = frame.get_texture()
	monitor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	monitor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tube.shader = preload("res://tube.gdshader")
	if not external_display:
		monitor.material = tube
	add_child(monitor)
	if flow:
		tuning = flow.tuning
	else:
		tuning = preload("res://tuning.gd").new()
		tuning.game = self
		tuning.resume_requested.connect(resume_game)
		add_child(tuning)
		direct_menu_display = preload("res://screen_display.gd").new()
		direct_menu_display.hide()
		add_child(direct_menu_display)
	settings=tuning.values
	_register_obstacles()
	var wall_boxes := PackedVector4Array()
	for wall in walls:
		wall_boxes.append(Vector4(wall.position.x,wall.position.y,wall.end.x,wall.end.y))
	light.set_shader_parameter("walls",wall_boxes)
	bind_diagonal_walls(light)
	light.set_shader_parameter("rocks",PackedVector3Array(rocks))
	light.set_shader_parameter("fire", fires[0] if not fires.is_empty() else Vector2(-9000, -9000))
	if has_regent:
		North.bind_light(light)
	else:
		light.set_shader_parameter("regent", Vector2(-9000, -9000))
	_build_routes()
	_spawn()

func _register_obstacles() -> void:
	obstacles.clear()
	for rock in rocks:
		if rock.z > 0.:
			obstacles.append(rock)
	for p in fires:
		obstacles.append(Vector3(p.x, p.y, 10))

func _configure_enemy(d:Devil,sprite:String,bandit_seed:Variant=null,bandit_depth:=0,bandit_grade_cap:=2,prepare_resources:=true) -> void:
	d.creature=sprite if EnemyKind.known(sprite) else ""
	if d.creature=="crow":d.incidental_wildlife=true
	d.wound_seed=posmod(hash([sprite,bandit_seed]),16)
	d.dragon=sprite=="dragon"
	d.cantor=sprite=="cantor"
	d.elite=d.dragon or d.creature in ["drake","dog_chieftain"]
	# The authored boss must be identified before this one-time species
	# prewarm: its local physical clearance is not the ordinary Basilisk.
	var profile:=EnemyKind.combat_profile(d) if d.boss_one and d.creature=="basilisk" else EnemyKind.profile(d.creature)
	d.radius=float(profile.get("radius",18. if d.dragon else 13.))
	d.max_hp=float(profile.get("hp",7. if d.dragon else 3.))
	d.hp=d.max_hp
	if BeeSwarm.untouchable(d):
		d.bee_lifetime=BeeSwarm.LIFETIME
		d.bee_stings=BeeSwarm.STINGS
	if d.creature=="skeleton":
		d.mode="reanimate"
		d.timer=profile.reanimate
		if bandit_seed!=null:Skeletons.setup(d,int(bandit_seed),bandit_depth)
	d.cooldown=.9 if d.dragon or d.cantor else (.5 if not d.creature.is_empty() else 0.)
	if d.creature=="bandit":
		Bandits.setup(d,randi() if bandit_seed==null else int(bandit_seed),bandit_depth,bandit_grade_cap)
	if prepare_resources:_prepare_enemy_resources(d)

func _prepare_enemy_resources(d:Devil)->void:
	var profile:=EnemyKind.combat_profile(d) if d.boss_one and d.creature=="basilisk" else EnemyKind.profile(d.creature)
	# Prewarm the radius of every configured species, including legacy
	# enemies and debug spawns on a previously cleared floor. The static
	# arena still creates its two common radii; expeditions need only the
	# grids belonging to actual live actors.
	var radius:=int(d.radius)
	if painting!=null and not grids.has(radius): grids[radius]=_navigation_grid(radius)
	if not profile.is_empty():
		var path:="res://art/%s_turn"%d.creature
		if painting!=null and ResourceLoader.exists(path+".png") and ResourceLoader.exists(path+"_spec.png") and ResourceLoader.exists(path+".tres"):
			painting._creature_sheet(d.creature)

func _enemy_sprite(d:Devil)->String:
	return d.creature if not d.creature.is_empty() else ("dragon" if d.dragon else ("cantor" if d.cantor else "penitent"))

func _spawn() -> void:
	if limitless and wave >= WAVES.size():
		_spawn_limitless()
		return
	for source in WAVES[wave]:
		var d := Devil.new()
		d.pos = source
		# Keep a safe arrival lane if the knight moved to a spawn point between waves.
		if d.pos.distance_to(player) < 112:
			d.pos = Vector2(686,355) if player.x>848 else Vector2(1044,284)
		d.elite = wave == 2 and source.x == 856
		d.dragon = d.elite and painting.has_method("dragon_duel")
		d.cantor = (wave == 1 and source.x == 914) or (wave == 2 and source.x == 1068)
		if d.elite:
			d.hp = 7
			d.max_hp = d.hp
			d.radius = 18
		if wave==1 and source.x==497: _configure_enemy(d,"small_demon")
		elif wave==2 and source.x==648: _configure_enemy(d,"drake")
		d.pos = _resolve(d.pos,d.radius)
		d.facing = 1.0 if player.x > d.pos.x else -1.0
		d.stride = randf() * 5
		d.cooldown = .5 if not d.creature.is_empty() else (0.9 if d.cantor else (.55 if d.dragon else 0.))
		enemies.append(d)

func _spawn_limitless() -> void:
	var slots: Array = WAVES[0] + WAVES[1] + WAVES[2]
	slots.sort_custom(func(a: Vector2, b: Vector2):
		return a.distance_squared_to(player) > b.distance_squared_to(player)
	)
	var extra := wave - WAVES.size() + 1
	for i in mini(slots.size(), 3 + extra):
		var d := Devil.new()
		d.dragon = i == 0 or (extra >= 5 and i == 4)
		d.elite = d.dragon
		d.cantor = not d.dragon and i % 3 == 2
		d.radius = 18. if d.dragon else 13.
		if i==1: _configure_enemy(d,"small_demon")
		elif i==3 and extra>=2: _configure_enemy(d,"drake")
		d.pos = _resolve(slots[i], d.radius)
		d.facing = 1. if player.x > d.pos.x else -1.
		d.max_hp = float(EnemyKind.profile(d.creature).get("hp",7. if d.dragon else 3.)) + float(extra) * .75
		d.hp = d.max_hp
		d.cooldown = .65 if d.dragon or d.cantor or not d.creature.is_empty() else 0.
		enemies.append(d)

func set_limitless(enabled: bool) -> void:
	limitless = enabled
	if not enabled:
		return
	exploration = false
	if phase in [Phase.WON, Phase.REST]:
		_start_next_wave()
	elif phase == Phase.FIGHT and enemies.is_empty():
		_spawn()

func _start_next_wave() -> void:
	wave += 1
	_spawn()
	phase = Phase.FIGHT
	phase_time = 0.

# Reserve a separate material tag per enemy, including debug spawns.
func actor_tag(d: Devil) -> float:
	return .59+.027*enemies.find(d)

func spawn_random(sprite:="",at_player:=false) -> String:
	if enemies.size()>=MAX_ENEMIES:
		return "Enemy limit reached (%d)"%MAX_ENEMIES
	var sprites:=EnemyKind.spawn_ids()
	var kind:=randi_range(0,sprites.size()-1) if sprite.is_empty() else sprites.find(sprite)
	if kind<0: return "Unknown enemy"
	var d := Devil.new()
	_configure_enemy(d,sprites[kind])
	# Prefer a visible, unobstructed spot. Give the dragon room for its body.
	var start := direction.angle() if at_player else randf()*TAU
	var near:=62. if d.dragon else d.radius+13.
	for i in (224 if at_player else 96):
		var ray := Vector2.from_angle(start+(i%32)*TAU/32.)
		var target := player+ray*(near+floorf(i/32.)*16. if at_player else 168.-floorf(i/32.)*26.)
		if not at_player and absf(target.y-player.y+34.)>view_size.y*.5-29.:
			continue
		if _resolve(target,d.radius).distance_to(target)>.1 or not _actor_position_clear(target,d.radius) or not _clear_path(player,target):
			continue
		var clear := true
		for other in enemies:
			if target.distance_to(other.pos)<maxf(76. if d.elite or other.elite else 40.,d.radius+other.radius+8.):
				clear=false
				break
		if not clear:
			continue
		d.pos=target
		d.facing=-signf(ray.x)
		if d.creature=="bandit":d.bandit_data.face=d.pos.direction_to(player)
		d.stride=randf()*5.
		d.cooldown=.85 if d.dragon or d.cantor or not d.creature.is_empty() else 0.
		enemies.append(d)
		if phase!=Phase.FIGHT:
			phase=Phase.FIGHT
			phase_time=0.
		return "Spawned %s   |   Enemies  %d"%[EnemyKind.label(sprites[kind]),enemies.size()]
	return "No room nearby. Move to a more open area."

const QuickLoadouts=preload("res://quick_loadouts.gd")
var pending_loadout:=-1
var loadout_remaining:=0.
var loadout_start_hp:=0

func _loadout_busy()->bool:
	# Walk while changing, but never interrupt a weapon/guard/jump pose
	# or use a gear swap to gain an attack, block or hit-stun advantage.
	return throwables.active() or throwables.aiming or censer_swing.active() or not censer_swing.bindings_down.is_empty() or swing>0. or attack_pose_hold or attack_linger_frames_left>0 or attack_queue>0. or attack_held or not attack_bindings_down.is_empty() or dodge>0. or dodge_queue>0. or jump_grounded_busy() or guard or shieldless_aim or not guard_bindings_down.is_empty() or Bindings.held("guard") or bash_remaining>0. or bash_queued or broken>0. or freeze>0. or mace_hit_cooldown>0.

func _cancel_quick_loadout()->void:
	pending_loadout=-1
	loadout_remaining=0.

func _request_quick_loadout(index:int)->bool:
	_cancel_quick_loadout()
	if paused or hp<=0 or phase in [Phase.WON,Phase.DEAD] or _loadout_busy() or not inventory.can_apply_loadout(index): return false
	pending_loadout=index
	loadout_remaining=QuickLoadouts.SWITCH_DELAY
	loadout_start_hp=hp
	ease.reset()
	return true

func _loadout_interrupted()->bool:
	return paused or hp<=0 or hp<loadout_start_hp or phase in [Phase.WON,Phase.DEAD] or _loadout_busy()

func _advance_quick_loadout(dt:float)->void:
	if pending_loadout<0: return
	if _loadout_interrupted():
		_cancel_quick_loadout()
		return
	loadout_remaining=maxf(0.,loadout_remaining-dt)
	if loadout_remaining>.000001: return
	var index:=pending_loadout
	_cancel_quick_loadout()
	# Revalidate against live ownership. A torch may have gone out
	# during preparation. Never apply only a subset of a saved set.
	if inventory.apply_loadout(index):
		_sfx("buckle")
		barrier=clampf(barrier,0.,guard_capacity())
		barrier_shown=minf(barrier_shown,guard_capacity())
		ease.reset()

func _consume_quick_loadout(event:InputEvent)->bool:
	if paused or hp<=0 or phase in [Phase.WON,Phase.DEAD]: return false
	var index:=QuickLoadouts.input_slot(event)
	if index<0: return false
	var focus:=get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	# Existing remapped floor/global controls keep precedence. Never
	# invalidate an intentional number binding in an older controls file.
	for row:Array in Bindings.ACTIONS:
		if row[3] in ["floor","both","all"] and Bindings.matches(event,row[0]): return false
	_request_quick_loadout(index)
	get_viewport().set_input_as_handled()
	return true

func resume_game() -> void:
	ease.reset()
	paused=false
	tuning.visible=false

func pause_game() -> void:
	_cancel_quick_loadout()
	ease.reset()
	attack_bindings_down.clear()
	guard_bindings_down.clear()
	censer_swing.cancel_hold()
	throwables.clear_aim()
	paused = true
	cancel_mounted_charge()
	attack_held = false
	attack_queue = 0.
	tap_left = 0.
	queued_stab = false
	dodge_queue = 0.
	jump_prepare=0.
	jump_prepare_total=0.
	bash_tap_left=0.
	bash_released=false
	bash_rmb_held=false
	bash_queued=false
	_cancel_bash()

func _restart() -> void:
	if flow:
		flow.restart_dungeon()
	else:
		get_tree().reload_current_scene()

func jump_height() -> float:
	var t := clampf(dodge/jump_duration,0.,1.)
	return 8.*(1.-pow(2.*t-1.,4.))

func _set_distance(dt:float) -> void:
	current_distance=roundi(settings.distance)
	if zoom_distance<0. or absf(zoom_distance-current_distance)<.025:
		zoom_distance=current_distance
	else:
		zoom_distance=lerpf(zoom_distance,current_distance,1.-exp(-dt*26.))
	var span:float=(120.+6.*zoom_distance)/720.
	view_size=VIEW*4.*span
	zoom.set_shader_parameter("span",span)
	light.set_shader_parameter("span",span)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_ENTER:
		mouse_in_window = true
	elif what == NOTIFICATION_WM_MOUSE_EXIT:
		mouse_in_window = false
		censer_swing.cancel_hold()
		throwables.clear_aim()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		censer_swing.cancel_hold()
		throwables.clear_aim()
		# With GameFlow, the host owns Escape and focus-loss routing.
		if not flow and phase not in [Phase.WON,Phase.DEAD] and not paused:
			pause_game()
			tuning.show_pause()

# A held primary and alternate binding are one logical held action. Only
# the first physical press and last physical release can arm a double tap.
var attack_bindings_down:Dictionary={}
var guard_bindings_down:Dictionary={}
func _binding_edge(event:InputEvent,down:Dictionary)->bool:
	var token:=str(Bindings.token(event))
	if event.is_pressed():
		if paused: return false
		var first:=down.is_empty()
		down[token]=true
		return first
	down.erase(token)
	return down.is_empty()
func _input(event: InputEvent) -> void:
	if _consume_quick_loadout(event): return
	if pending_loadout>=0 and event.is_pressed() and not event.is_echo() and not Bindings.action_for(event,["attack","guard","dodge"]).is_empty():
		_cancel_quick_loadout()
	if AtEase.activity(event): ease.reset()
	if event is InputEventMouse:
		pointer=event.position
	if throwables.aiming and event.is_pressed() and not Bindings.action_for(event,["attack","guard","dodge"]).is_empty():
		get_viewport().set_input_as_handled()
		return
	if censer_swing.route(event):
		if not paused:get_viewport().set_input_as_handled()
		return
	if not paused and censer_swing.active() and event.is_pressed() and not Bindings.action_for(event,["attack","guard","dodge","throw"]).is_empty():
		get_viewport().set_input_as_handled()
		return
	# Committed mounted polearms keep the rider in charge stance until
	# the attack binding is released. Releases still clear other bindings.
	if mounted_polearm_mode() and attack_held and event.is_pressed() and not Bindings.action_for(event,["guard","dodge","throw"]).is_empty():
		get_viewport().set_input_as_handled()
		return
	if not paused and throwables.route(event):
		get_viewport().set_input_as_handled()
		return
	if (throwables.active() or throwables.aiming) and event.is_pressed() and not Bindings.action_for(event,["attack","guard","dodge"]).is_empty():
		get_viewport().set_input_as_handled()
		return
	if not paused and event.is_pressed() and not event.is_echo():
		if Bindings.matches(event,"zoom_in") or Bindings.matches(event,"zoom_out"):
			var step := -2 if Bindings.matches(event,"zoom_in") else 2
			tuning.sliders.distance.value=clampf(settings.distance+step,0.,100.)
			get_viewport().set_input_as_handled()
			return
	# Track physical right-button press/release independently of attacks.
	# Holding a button or pressing it repeatedly without release cannot
	# trigger another bash, and paused/equipment input never primes one.
	if Bindings.matches(event,"guard") and not event.is_echo() and _binding_edge(event,guard_bindings_down):
		if not event.is_pressed():
			bash_rmb_held=false
			bash_released=true
		elif not paused and phase not in [Phase.WON,Phase.DEAD] and not bash_rmb_held:
			bash_rmb_held=true
			if bash_remaining<=0. and inventory.can_guard():
				if bash_released and bash_tap_left>0.:
					bash_queued=true
					bash_tap_left=0.
				else:
					bash_tap_left=DOUBLE_TAP/maxf(1.,settings.attack_speed)
			else:
				bash_tap_left=0.
			bash_released=false
	# Latch the two actions independently before a GUI handler can consume
	# either event. Resolve them together in the next physics step.
	if Bindings.matches(event,"attack") and not event.is_echo() and _binding_edge(event,attack_bindings_down):
		if not event.is_pressed():
			var mounted_tap:=mounted_polearm_mode() and attack_held and not paused and mounted_charge_release_tap()
			attack_held=false
			cancel_mounted_charge()
			# A quick click is still the ordinary mounted weapon action;
			# only a completed held windup enters sustained contact.
			if mounted_tap and attack_queue<=0. and swing<=0.:
				attack_queue=.21+jump_landing+jump_prepare
				queued_stab=false
				tap_left=ATTACK_DOUBLE_TAP/maxf(1.,settings.attack_speed)
			released_after_tap=true
		elif not paused and not attack_held and inventory.can_attack():
			attack_held=true
			var weapon: String=inventory.weapon_item()
			if weapon=="rocket":
				attack_queue=.21+jump_landing+jump_prepare
				queued_stab=false
				tap_left=0.
				released_after_tap=false
				return
			var alternate_tap:=released_after_tap and tap_left>0. and (attack_queue>0. or (swing>Cut.release_time(_strike_weapon()) and not _mace_recoiling()))
			if mounted_polearm_mode() and not alternate_tap:
				# Hold lowers the polearm instead of immediately queuing a
				# repeating jab. A released brief tap is handled above.
				tap_left=0.
				released_after_tap=false
				return
			if alternate_tap:
				if attack_queue>0.:
					queued_stab=true
				elif not swing_alt and weapon==_strike_weapon():
					var extra:=Cut.attack_cost(weapon,true)-Cut.attack_cost(weapon,false)
					# The first press paid the ordinary attack cost.
					_spend_stamina(extra)
					swing_alt=true
					cut=Cut.attack_cut(weapon,true,slash_index)
					if weapon in ["spear","mace","halberd","battle_axe"]:
						# Convert only during windup. A charged mace
						# retains its deliberate overhead preparation.
						var elapsed:=maxf(0.,swing_duration-swing)
						swing_duration=Cut.attack_duration(weapon,true)
						swing=swing_duration-minf(elapsed,swing_duration-Cut.release_time(weapon)-.04)
					else:
						# Preserve original sword/torch quick stab timing.
						swing=minf(swing,.34)
				tap_left=0.
			else:
				var impact_delay:=mace_hit_cooldown if Cut.recoils(weapon) else 0.
				attack_queue=maxf(.21,swing/(settings.attack_speed*_active_effort(attack_effort_rate))+.04+settings.attack_linger_frames/60.+impact_delay+jump_landing+jump_prepare)
				queued_stab=false
				tap_left=ATTACK_DOUBLE_TAP/maxf(1.,settings.attack_speed)
			released_after_tap=false
	if Bindings.pressed(event,"dodge") and not paused:
		queued_dir=_move_vector()
		if queued_dir==Vector2.ZERO:
			queued_dir=last_walk if last_walk!=Vector2.ZERO else direction
		dodge_queue=.22+jump_landing

var placed_lights := PackedVector2Array()
var studio_rng := RandomNumberGenerator.new()

func _admin_key(code: int) -> bool:
	if paused or phase in [Phase.WON,Phase.DEAD]: return false
	if code==KEY_L and settings.get("light_placer",false):
		if placed_lights.size()==8: placed_lights.remove_at(0)
		placed_lights.append(player)
		return true
	if code==KEY_R and settings.get("guy_randomizer",false):
		var look:=preload("res://wardrobe.gd").random_look(studio_rng,"lantern" in inventory.accessories)
		var studio=preload("res://heraldry_studio.gd")
		var arms: Dictionary=studio.render_arms(studio.random_project())
		var crest:=preload("res://heraldry.gd").register(arms)
		if crest.is_empty(): return true
		if flow and flow.has_method("apply_admin_loadout"):
			flow.apply_admin_loadout(look,arms)
		elif inventory.equip_studio(look):
			inventory.appearance.crest=crest
			inventory.changed.emit()
		return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative.length_squared()>.01:
		aimed = true
	if event.is_pressed() and not event.is_echo():
		if Bindings.matches(event,"place_light") and _admin_key(KEY_L): return
		if Bindings.matches(event,"restart") and _admin_key(KEY_R): return
		match Bindings.action_for(event,["debug","crt","explore","fullscreen","pause","restart"]):
			"debug":
				if painting.has_method("dragon_duel"):
					if flow:
						flow.restart_dungeon(true)
					else:
						resume_game()
						painting.dragon_duel()
			"crt":
				crt = not crt
				tube.set_shader_parameter("enabled",crt)
			"explore":
				if not paused:
					if exploration:
						_restart()
					else:
						limitless = false
						exploration = true
						phase = Phase.FIGHT
						enemies.clear()
						hp = 100
						eruption_time = 0.0
			"fullscreen":
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			"pause":
				if flow:
					return
				if phase in [Phase.WON, Phase.DEAD]:
					get_tree().quit()
					return
				if paused:
					tuning.escape()
				else:
					pause_game()
					tuning.show_pause()
			"restart":
				_restart()

func _aim_offset() -> Vector2:
	# Aim in the same flat coordinates used by the CRT compositor.
	var uv := pointer/(VIEW*2.)-Vector2.ONE*.5
	return uv*view_size

func _move_vector() -> Vector2:
	return Vector2(
		int(Bindings.held("move_right")) - int(Bindings.held("move_left")),
		int(Bindings.held("move_down")) - int(Bindings.held("move_up"))
	).normalized()

const Styles = preload("res://styles/catalog.gd")
var arena_style := "Default"

func _sync_style() -> void:
	var chosen := Styles.valid_name(settings.get("style"))
	if arena_style!=chosen:
		arena_style = chosen
		zoom.shader = Styles.PRESETS[chosen][0]
		hud.set_arena_style(chosen)
		zoom.set_shader_parameter("span",view_size.x/(VIEW.x*4.))
		if chosen!="Default":
			zoom.set_shader_parameter("surfaces",surface_buffer.get_texture())
			zoom.set_shader_parameter("pigment",world_buffer.get_texture())
		hud.queue_redraw()
	if chosen!="Default":
		zoom.set_shader_parameter("origin",-painting.position*.5)

# Native model-derived occupancy is registered to the exact sprite frame,
# heading and snapped ground pivot. The small black demon uses a cylinder.
const SHADOW_VOXELS=preload("res://art/enemy_shadow_voxels.res")
var chief_receiver_texture:Texture2D
func _bind_actor_shadows() -> void:
	var bodies:=PackedVector4Array()
	var axes:=PackedVector4Array()
	var poses:=PackedInt32Array()
	bodies.resize(MAX_ENEMIES)
	axes.resize(MAX_ENEMIES)
	poses.resize(MAX_ENEMIES)
	var count:=0
	var soft_mask:=0
	var large_mask:=0
	var double_mask:=0
	var chief_receiver_slot:=-1
	var chief_receiver_origin:=Vector2.ZERO
	var chief_receiver_rect:=Vector4.ZERO
	var boss_receiver_origin:=Vector2.ZERO
	var boss_receiver_rect:=Vector4.ZERO
	var bee_fades:=PackedFloat32Array()
	bee_fades.resize(MAX_ENEMIES)
	var models:Dictionary=SHADOW_VOXELS.get_meta("models")
	for i in mini(enemies.size(),MAX_ENEMIES):
		var d:=enemies[i]
		## Defeated physical actors cast the matching native Fall pose.
		if (d.hp<=0. or d.mode=="dead") and (not DeathPose.visible(d) or EnemyKind.demon_actor(d)):continue
		var kind:=EnemyKind.family(_enemy_sprite(d))
		var center:Vector2=d.pos.snapped(Vector2(2,2))
		if kind=="bandit":
			var human:=Bandits.shadow_shape(d,clock)
			var face:Vector2=human.face
			bodies[i]=Vector4(center.x,center.y,18.,20.)
			axes[i]=Vector4(face.x,face.y,0.,float(human.height))
			poses[i]=int(human.pose)
		elif Skeletons.modular(d):
			var shape:=Skeletons.shadow_shape(d,clock,_enemy_target_point(d)-d.pos)
			var face:Vector2=shape.face
			bodies[i]=Vector4(center.x,center.y,18.,20.)
			axes[i]=Vector4(face.x,face.y,0.,float(shape.height))
			poses[i]=int(shape.pose)
		elif kind=="idol":
			bodies[i]=Vector4(center.x,center.y,16.,34.)
			axes[i]=Vector4(0.,1.,0.,lerpf(128.,12.,DeathPose.phase("idol",d.timer)) if d.mode=="dead" else 128.)
			poses[i]=0
		elif kind in ["small_demon","skeleton"]:
			bodies[i]=Vector4(center.x,center.y,d.radius*.95,d.radius*.95)
			var tall:=42. if kind=="small_demon" else (lerpf(7.,76.,1.-d.timer/1.4) if d.mode=="reanimate" else 76.)
			if d.mode=="dead":tall=lerpf(tall,8.,DeathPose.phase(kind,d.timer))
			axes[i]=Vector4(1,0,0,tall)
			poses[i]=-1
		else:
			var info:Dictionary=painting.enemy_shadow_pose(d)
			if kind in ["hare","doe","stag","crow","dragon","drake"] and d.mode=="dead" and not info.is_empty() and models.has(kind+"_fall"):
				var atlas:Resource=painting.ATLAS if kind=="dragon" else painting._creature_atlas(kind)
				info.frame-=int(atlas.get_meta("clips").Fall.x)
				kind+="_fall"
			elif AmbientIdle.SHADOW_START.has(kind) and not info.is_empty() and int(info.frame)>=int(AmbientIdle.SHADOW_START[kind]):
				info.frame=int(info.frame)-int(AmbientIdle.SHADOW_START[kind]);kind+="_idle"
			elif kind in ["wolf","dog"] and not info.is_empty() and int(info.frame)>=44:
				kind+="_actions";info.frame=int(info.frame)-44
			if not models.has(kind) or info.is_empty(): continue
			var model:Dictionary=models[kind]
			var frame:int=clampi(int(info.frame),0,model.bounds.size()-1)
			var box:Array=model.bounds[frame]
			var facing:=Vector2.RIGHT if EnemyKind.loose_swarm(kind) else Vector2.from_angle(float(info.heading)*TAU/8.)
			bodies[i]=Vector4(center.x,center.y,maxf(absf(box[0]),absf(box[3])),maxf(absf(box[1]),absf(box[4])))
			axes[i]=Vector4(facing.x,facing.y,box[2],box[5])
			poses[i]=int(model.first)+frame+1
			if EnemyKind.loose_swarm(kind):soft_mask|=1<<i
			if BeeSwarm.dispersing(d):bee_fades[i]=1.-BeeSwarm.opacity(d)
			if d.boss_one:
				large_mask|=1<<i
				# One exact pose/heading is shared by the pigment, normal,
				# receiver and shadow atlas. Never load the boss map for
				# ordinary basilisk actors.
				var atlas:Resource=painting._creature_sheet(d.creature).atlas
				var index:int=int(info.frame)*8+int(info.heading)
				var region:Rect2i=atlas.get_meta("cells")[index]
				var pivot:Vector2=atlas.get_meta("anchors")[index]
				boss_receiver_origin=center-pivot*6.
				boss_receiver_rect=Vector4(region.position.x,region.position.y,region.size.x,region.size.y)
			elif kind=="dog_chieftain":
				double_mask|=1<<i
				if chief_receiver_slot<0:
					chief_receiver_slot=i
					var atlas:Resource=painting._creature_atlas(kind)
					var index:int=int(info.frame)*8+int(info.heading)
					var region:Rect2i=atlas.get_meta("cells")[index]
					var pivot:Vector2=atlas.get_meta("anchors")[index]
					chief_receiver_origin=center-pivot*2.
					chief_receiver_rect=Vector4(region.position.x,region.position.y,region.size.x,region.size.y)
		count=i+1
	light.set_shader_parameter("actor_shadow_large_mask",large_mask)
	light.set_shader_parameter("actor_shadow_double_mask",double_mask)
	light.set_shader_parameter("chief_receiver_slot",chief_receiver_slot if large_mask==0 else -1)
	if large_mask!=0:
		light.set_shader_parameter("boss_receiver_atlas",load("res://art/basilisk_boss_receiver.png"))
		light.set_shader_parameter("boss_receiver_origin",boss_receiver_origin)
		light.set_shader_parameter("boss_receiver_rect",boss_receiver_rect)
	elif chief_receiver_slot>=0:
		if chief_receiver_texture==null:chief_receiver_texture=load("res://art/dog_chieftain_turn_receiver.png")
		light.set_shader_parameter("boss_receiver_atlas",chief_receiver_texture)
		light.set_shader_parameter("boss_receiver_origin",chief_receiver_origin)
		light.set_shader_parameter("boss_receiver_rect",chief_receiver_rect)
	light.set_shader_parameter("actor_shadow_count",count)
	light.set_shader_parameter("actor_shadow_body",bodies)
	light.set_shader_parameter("actor_shadow_axis",axes)
	light.set_shader_parameter("actor_shadow_pose",poses)
	light.set_shader_parameter("actor_shadow_soft_mask",soft_mask)
	light.set_shader_parameter("actor_shadow_bee_fade",bee_fades)
	light.set_shader_parameter("actor_shadow_voxels",SHADOW_VOXELS.get_meta("texture"))


# Floors may override presentation without changing the player position or
# any ordinary camera settings.
func presentation_camera(center:Vector2)->Vector2:return center

func _process(dt: float) -> void:
	if direct_menu_display:
		var paused_menu: bool = paused and tuning.visible
		direct_menu_display.present(crt and paused_menu and not is_instance_valid(tuning.studio_test),settings,true)
		tube.set_shader_parameter("strength",settings.tube_strength)
		tube.set_shader_parameter("enabled", crt and not paused_menu)
	if not paused:
		clock += minf(dt, 0.05)
		_update_cover(minf(dt,0.05))
		if zoom_distance!=settings.distance:
			_set_distance(dt)
		# Center the knight's body, including in corners and during a jump.
		var center:Vector2=presentation_camera((player_combat_foot()-Vector2(0,34.)).snapped(Vector2(2,2)))
		camera=center-view_size*.5
		painting.position=VIEW*2.-center
		painting.surfaces.position = painting.position
		if mouse_in_window:
			cursor = _aim_offset()+center
		_lantern()
		painting.set_wear(settings.wear)
		light.set_shader_parameter("wear",settings.wear)
		light.set_shader_parameter("brightness",settings.brightness)
		light.set_shader_parameter("saturation",settings.saturation)
		light.set_shader_parameter("dithering",settings.dithering)
		light.set_shader_parameter("global_light",settings.global_light)
		light.set_shader_parameter("highlight_enemies",settings.highlight_enemies)
		light.set_shader_parameter("show_exit_path",settings.show_exit_path)
		light.set_shader_parameter("clock", clock)
		light.set_shader_parameter("cover",PackedFloat32Array(cover))
		light.set_shader_parameter("player", player)
		light.set_shader_parameter("flash", flash)
		light.set_shader_parameter("injury", injury)
		light.set_shader_parameter("parry", parry)
		light.set_shader_parameter("eruption", eruption)
		light.set_shader_parameter("eruption_time", eruption_time)
		var figures := PackedVector2Array()
		var normals:=0
		var demon_eyes:=0
		for d in enemies:
			if d.boss_one or d.creature in ["drake","idol"] or (painting.directional and d.creature.is_empty() and not d.dragon and not d.cantor):
				normals|=1<<figures.size()
			if d.creature=="small_demon": demon_eyes|=1<<figures.size()
			figures.append(d.pos)
		light.set_shader_parameter("normal_sheets",normals)
		light.set_shader_parameter("small_demon_sheets",demon_eyes)
		while figures.size() < MAX_ENEMIES:
			figures.append(Vector2(-500,-500))
		light.set_shader_parameter("figures",figures)
		_bind_actor_shadows()
		_bind_dynamic_fire_lights()
		light.set_shader_parameter("camera", -painting.position)
		if painting.has_method("sync_world"):
			painting.sync_world(dt)
		painting.queue_redraw()
	if incense!=null:incense.sync_view()
	_sync_style()
	hud.queue_redraw()
	hud.reticle.queue_redraw()
	hud.markers.queue_redraw()

# Standalone Abbey and generated dungeon floors are underground.
func is_wilderness()->bool: return false

# Incense may drift around freestanding objects but cannot permeate
# solid walls, dungeon voids or the exterior of the current stage.
func incense_walkable(at:Vector2)->bool:
	if not at.is_finite() or not dungeon_bounds.has_point(at):return false
	for index in walls.size():
		if wall_local_bounds(index).has_point(wall_local_point(at,index)):return false
	for empty:Rect2 in voids:
		if empty.has_point(at):return false
	return true

# Conservative tile proof for the visual smoke clip. Exact point tests
# still handle every wall-touching or otherwise ambiguous tile.
func incense_rect_open(rect:Rect2)->bool:
	if not rect.has_area() or not dungeon_bounds.encloses(rect):return false
	for wall:Rect2 in walls:
		if wall.intersects(rect):return false
	for empty:Rect2 in voids:
		if empty.intersects(rect):return false
	return true

func incense_campaign_minutes()->float:return -1.
func incense_cycle_seconds()->float:return inventory.CALENDAR_DAY_SECONDS

# Future creature/fuel-specific avoidance can query the exact same
# spatial concentration as the rendered smoke. Ordinary AI does not
# opt in yet, so all existing navigation remains unchanged.
func incense_concentration(at:Vector2,fuel:String="")->float:
	return incense.field.sample(at,fuel) if incense!=null else 0.

func incense_avoidance_route(from:Vector2,to:Vector2,radius:float,fuel:String="",strength:=8.)->PackedVector2Array:
	var size:=maxi(1,ceili(radius))
	if not grids.has(size):grids[size]=_navigation_grid(size)
	var grid:AStarGrid2D=grids[size]
	var start:=_cell(from,grid)
	var goal:=_cell(to,grid)
	return incense.avoidance_route(grid,start,goal,fuel,strength) if incense!=null else grid.get_point_path(start,goal)

# A lit thurible is a carried source only while that hand is available.
# Preview rigs intentionally remain independent of expedition inventory.
func active_censer_hands()->Array:
	var hands:Array=[]
	for hand in ["right_arm","left_arm"]:
		var id:String=inventory.body.get(hand,"")
		if inventory.catalog_id(id)=="censer" and inventory.censer_lit(id) and (not throwables.active() or throwables.hand!=hand):
			hands.append(1 if hand=="right_arm" else -1)
	return hands

func censer_light_active()->bool:
	return hp>0. and not active_censer_hands().is_empty() and not inventory.has_torch_equipped() and not (has_method("camp_avatar_pose") and bool(get("camp_zoom_active")))

# Standalone demo has no campaign clock. Expedition overrides this; its
# actual calendar delta (including overland acceleration) owns consumption.
func censer_burn_days(dt:float)->float:
	return maxf(0.,dt)/inventory.CALENDAR_DAY_SECONDS

func light_burn_seconds(dt:float)->float:
	return 0. if is_wilderness() else dt

func lamp_fill_seconds()->float:
	return inventory.LANTERN_SECONDS

# Travel and wilderness may supply a mount without affecting dungeon rigs.
func player_mounted()->bool:return false
func mounted_polearm_mode()->bool:
	return player_mounted() and inventory.weapon_item() in ["spear","halberd"]
func mounted_charge_active()->bool:return false
func mounted_charge_pose_phase()->float:return 0.
func mounted_charge_release_tap()->bool:return false
func cancel_mounted_charge()->void:pass
func mount_rider_offset()->Vector2:return Vector2.ZERO
func mount_heading()->Vector2:return direction.normalized()
func horse_pose()->Dictionary:return {}
func player_combat_foot()->Vector2:
	var lift:=jump_height()*(1.-smoothstep(0.,.28,phase_time)) if hp<=0. else jump_height()
	return player-Vector2(0,lift)+mount_rider_offset()
func player_attack_speed_multiplier()->float:return 1.
func _movement_velocity(movement:Vector2,speed:float,dt:float)->Vector2:
	return velocity.move_toward(movement*speed,1300.*dt)
func _dodge_velocity(_movement:Vector2,_speed:float,dt:float)->Vector2:
	return dash_dir*jump_speed*minf(1.,dodge/dt)
func _resolve_player_motion(from:Vector2,delta:Vector2,_dt:float)->Vector2:
	return _resolve_player(from+delta)

func _physics_process(dt: float) -> void:
	if paused:
		_cancel_quick_loadout()
		return
	# Check at both ends: an already-busy animation can finish during
	# this tick, and a new contact/burn/attack can start within it. A
	# completed swap never precedes combat damage or item exhaustion on
	# the exact tick its timer expires. The wrapper also covers READY and
	# the early returns for hitstop, death, and wave transitions.
	if pending_loadout>=0 and _loadout_interrupted(): _cancel_quick_loadout()
	_combat_step(dt)
	if incense!=null:incense.tick(dt)
	_advance_quick_loadout(dt)

func death_reveal_active()->bool:
	return phase==Phase.DEAD and not paused and phase_time<DeathPose.HUMAN_ANIMATION

func _combat_step(dt:float)->void:
	tap_left = maxf(0.,tap_left-dt)
	bash_tap_left=maxf(0.,bash_tap_left-dt)
	if freeze > 0:
		freeze -= dt
		return
	phase_time += dt
	flash = move_toward(flash, 0, dt*7)
	parry = move_toward(parry, 0, dt*4)
	injury = move_toward(injury, 0, dt*2.7)
	eruption_time = maxf(0,eruption_time-dt)
	painting.advance(dt)
	if phase in [Phase.WON, Phase.DEAD]:
		if follower_party!=null:follower_party.advance_deaths(dt)
		for d in enemies:
			if DeathPose.visible(d):_devil(d,dt)
		throwables.clear_aim()
		censer_swing.clear()
		return
	throwables.advance(dt)
	rockets.advance(dt)
	_advance_player_burn(dt)
	if phase==Phase.DEAD:return
	_advance_player_poison(dt)
	if phase==Phase.DEAD:return
	for d in enemies:
		_advance_enemy_burn(d,dt)
		_advance_enemy_poison(d,dt)
		if d.creature=="bandit":Bandits.tick_light(self,d,dt)
	hp = health_recovery.advance(hp, dt)
	inventory.burn_lights(light_burn_seconds(dt),lamp_fill_seconds())
	var censer_days:=censer_burn_days(dt)
	if censer_days>0. and inventory.censer_active():
		inventory.burn_censer(censer_days,false,throwables.hand if throwables.active() else "")
	var movement := _move_vector()
	ease.advance(dt,_ease_busy() or movement!=Vector2.ZERO,inventory.body)
	if movement!=Vector2.ZERO and dodge<=0.:
		last_walk=movement
	var holding := Bindings.held("guard") and censer_swing.input_action()!="guard"
	if censer_swing.active():
		direction=censer_swing.axis
		holding=false
	elif throwables.active():
		direction=throwables.axis
		holding=false
	elif bash_remaining>0.:
		direction=bash_direction
	elif not _stab_contact_closed() and (swing<=0 or cut!=Cut.THRUST or dodge>0 or dodge_queue>0) and mouse_in_window and (aimed or phase != Phase.READY or holding or attack_queue > 0 or bash_queued):
		var aim_offset := _aim_offset()
		if aim_offset.length()>9.:
			direction = aim_offset.normalized()
	if phase == Phase.READY:
		if movement == Vector2.ZERO and not holding and attack_queue <= 0 and dodge_queue <= 0 and not bash_queued and not (mounted_polearm_mode() and attack_held):
			return
		phase = Phase.FIGHT
		phase_time = 0
	_knight(dt, movement, holding)
	if phase == Phase.REST and phase_time > 2.3:
		_start_next_wave()
	if phase != Phase.FIGHT:
		return
	if follower_party!=null: follower_party.advance(dt)
	wolf_pack.prepare(self,dt)
	tactical_plan_budget=1
	for d in enemies:
		var before:Vector2=d.pos
		_devil(d, dt)
		if AmbientIdle.supported(d):
			var target:=_enemy_target_point(d)
			var face:Vector2=target-d.pos
			if d.creature=="bandit":face=d.bandit_data.get("face",Vector2.RIGHT)
			elif EnemyKind.wildlife(d.creature):face=d.tactic_facing if d.tactic_facing.length_squared()>.01 else Vector2(d.facing,0.)
			AmbientIdle.advance(d,dt,before,target,EnemyFacing.presented(d,face),player)
		if phase == Phase.DEAD:
			tactical_plan_budget=-1
			return
	tactical_plan_budget=-1
	enemies = enemies.filter(func(d): return d.hp > 0 or d.timer > 0)
	if enemies.is_empty() and not exploration:
		if limitless:
			_start_next_wave()
			return
		phase = Phase.WON if wave >= WAVES.size()-1 else Phase.REST
		_sfx("bell" if phase==Phase.WON else "chime")
		phase_time = 0
		if phase == Phase.REST:
			hp = mini(100, hp+15)
			stamina = 100

func _push_box(pos: Vector2, wall: Rect2, radius: float) -> Vector2:
	var nearest := pos.clamp(wall.position,wall.end)
	var offset := pos-nearest
	if offset.length_squared() >= radius*radius:
		return pos
	if offset != Vector2.ZERO:
		return nearest + offset.normalized()*radius
	# A strong impulse can place a body just inside a corner.
	var edge := wall.grow(radius)
	var candidates := [Vector2(edge.position.x,pos.y),Vector2(edge.end.x,pos.y),Vector2(pos.x,edge.position.y),Vector2(pos.x,edge.end.y)]
	var best: Vector2 = candidates[0]
	for p in candidates:
		if pos.distance_squared_to(p)<pos.distance_squared_to(best):
			best = p
	return best

func _resolve_player(pos: Vector2) -> Vector2:
	return _resolve(pos,11.)

# Living actor contacts can include mobile obstacles without rebuilding static routes.
func _resolve_actor(_from:Vector2,target:Vector2,radius:float)->Vector2:
	return _resolve(target,radius)

func _actor_position_clear(pos:Vector2,radius:float)->bool:
	return _resolve(pos,radius).distance_squared_to(pos)<.04

# Flying debris uses the exact same resolver by default. Generated
# floors may reject a provably empty sector before the full collision walk.
func resolve_debris(goal:Vector2,_clear_cells:Dictionary)->Vector2:
	return _resolve(goal,2.)

func _resolve(pos: Vector2, radius: float) -> Vector2:
	pos = pos.clamp(dungeon_bounds.position,dungeon_bounds.end)
	if has_regent and pos.y< -480:
		# Boss-1 shares the ossuary geometry but now has real perimeter walls.
		# Resolve bones first, then ordinary collision rather than bypassing it.
		pos=North.resolve(pos,radius)
	for outside in voids:
		pos=_push_box(pos,outside,radius)
	for obstacle in obstacles:
		var center := Vector2(obstacle.x, obstacle.y)
		var delta := pos - center
		var clearance := radius + obstacle.z
		if delta.length_squared() < clearance*clearance:
			pos = center + (delta.normalized() if delta != Vector2.ZERO else Vector2.RIGHT)*clearance
	for index in walls.size():
		if diagonal_walls.has(index):
			# A non-contact must preserve the world coordinate exactly; rotating every
			# clear point there and back introduces drift (and invalidates the debris
			# empty-sector proof). Only transform back if the circle actually moved.
			var local:=wall_local_point(pos,index)
			var pushed:=_push_box(local,wall_local_bounds(index),radius)
			if pushed!=local:pos=wall_world_point(pushed,index)
		else:pos=_push_box(pos,walls[index],radius)
	return pos.clamp(dungeon_bounds.position, dungeon_bounds.end)

func _clear_path(a: Vector2, b: Vector2, margin := 0.0) -> bool:
	if has_regent and North.blocks(a,b,margin):
		return false
	# The exact closest-point test is unnecessary for rocks whose expanded
	# bounds cannot touch this finite segment. Include a small conservative pad.
	var broad:=Rect2(a,b-a).abs().grow(.01)
	for rock in obstacles:
		var p := Vector2(rock.x,rock.y)
		var clearance:float=rock.z+margin
		if not broad.grow(clearance+.01).has_point(p):continue
		if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p) < clearance:
			return false
	return _walls_clear(a,b,margin)

func _walls_clear(a: Vector2, b: Vector2, margin := 0.) -> bool:
	var axis := b-a
	if absf(axis.x)<0.0001:axis.x=0.0001
	if absf(axis.y)<0.0001:axis.y=0.0001
	var broad:=Rect2(a,b-a).abs().grow(.01)
	var wall_count:=walls.size()
	var padding:=margin+.01
	# No concatenated blocker array, and a point ray needs only one slab
	# test (the old two rounded-rectangle pads are identical at zero).
	for index in wall_count+voids.size():
		var box:Rect2=walls[index] if index<wall_count else voids[index-wall_count]
		if not box.grow(padding).intersects(broad):continue
		var origin:=a
		var delta:=axis
		var target:=b
		if index<wall_count and diagonal_walls.has(index):
			origin=wall_local_point(a,index)
			target=wall_local_point(b,index)
			delta=target-origin
			if absf(delta.x)<.0001:delta.x=.0001
			if absf(delta.y)<.0001:delta.y=.0001
			box=wall_local_bounds(index)
		var pad:=Vector2(margin,0.)
		var start:Vector2=(box.position-pad-origin)/delta
		var end:Vector2=(box.end+pad-origin)/delta
		var lo:=start.min(end)
		var hi:=start.max(end)
		if maxf(0.,maxf(lo.x,lo.y))<minf(1.,minf(hi.x,hi.y)):return false
		if margin==0.:continue
		pad=Vector2(0.,margin)
		start=(box.position-pad-origin)/delta
		end=(box.end+pad-origin)/delta
		lo=start.min(end)
		hi=start.max(end)
		if maxf(0.,maxf(lo.x,lo.y))<minf(1.,minf(hi.x,hi.y)):return false
		# Retain the rounded corners, including local rotated geometry.
		if margin>0.:
			for corner in [box.position,box.end,Vector2(box.position.x,box.end.y),Vector2(box.end.x,box.position.y)]:
				if Geometry2D.get_closest_point_to_segment(corner,origin,target).distance_to(corner)<margin:return false
	return true

func _build_routes() -> void:
	for radius in [13,18]:
		grids[radius] = _navigation_grid(radius)

func _navigation_grid(radius: int) -> AStarGrid2D:
	var routes := AStarGrid2D.new()
	# Anchor the grid on the boundary. The gap north of the large rock
	# only has two free units for the elite's centre.
	routes.cell_size = Vector2(8,8)
	routes.offset = dungeon_bounds.position
	routes.region = Rect2i(Vector2i.ZERO,Vector2i(dungeon_bounds.size/routes.cell_size)+Vector2i.ONE)
	routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	routes.update()
	for y in routes.region.size.y:
		for x in routes.region.size.x:
			var p := routes.get_point_position(Vector2i(x,y))
			var solid: bool = has_regent and (voids[0].has_point(p) or voids[1].has_point(p))
			routes.set_point_solid(Vector2i(x,y),solid or p.distance_to(_resolve(p,radius+.35))>.1)
	return routes

func _cell(p: Vector2,routes: AStarGrid2D) -> Vector2i:
	var cell := Vector2i(((p-routes.offset)/routes.cell_size).round())
	var nearest := cell
	var distance := INF
	for y in range(cell.y-3,cell.y+4):
		for x in range(cell.x-3,cell.x+4):
			var k := Vector2i(x,y)
			if routes.is_in_boundsv(k) and not routes.is_point_solid(k):
				var gap := p.distance_squared_to(routes.get_point_position(k))
				if gap < distance:
					nearest = k
					distance = gap
	return nearest

func god_mode() -> bool:
	return settings.godmode

# The effort rate is captured before paying the action's cost; a player with
# at least half the normal bar starts at the original rate. Exhaustion slows
# only windup/recovery, not the physical hit or the airborne jump.
func effort_rate()->float:
	return 1. if god_mode() else lerpf(MIN_EFFORT_RATE,1.,clampf(stamina/50.,0.,1.))

func _spend_stamina(cost:float)->void:
	if not god_mode():stamina=maxf(0.,stamina-cost)

func _active_effort(rate:float)->float:
	return 1. if god_mode() else rate

# Countdown clock, slow before and after the normal-speed contact interval.
# Split a crossing tick at its exact boundary instead of slowing contact.
func _effort_clock(remaining:float,delta:float,rate:float,start:float,finish:float)->float:
	if rate>=.999999:return maxf(0.,remaining-delta)
	if remaining>start:
		var duration:=(remaining-start)/rate
		if delta<=duration:return maxf(start,remaining-delta*rate)
		delta-=duration
		remaining=start
	if remaining>finish:
		var duration:=remaining-finish
		if delta<=duration:return maxf(finish,remaining-delta)
		delta-=duration
		remaining=finish
	return maxf(0.,remaining-delta*rate)

func jump_grounded_busy()->bool:
	return jump_prepare>0. or jump_landing>0.

# Grounded brace progress: crouch before launch, straighten after landing.
func jump_brace_phase()->float:
	if jump_prepare>0.:return clampf(1.-jump_prepare/maxf(.001,jump_prepare_total),0.,.999)
	if jump_landing>0.:return clampf(jump_landing/maxf(.001,jump_landing_total),0.,.999)
	return 0.

func _launch_jump()->void:
	_sfx("effort",-16.)
	jump_duration=JUMP_TIME/settings.jump_speed
	dodge=jump_duration
	dodge_queue=0.
	dash_dir=jump_queued_direction
	jump_speed=JUMP_DISTANCE*settings.jump_distance/jump_duration
	impulse=Vector2.ZERO
	invulnerable=maxf(invulnerable,jump_duration)
	_spend_stamina(settings.jump_cost)

func _knight(dt: float, movement: Vector2, holding: bool) -> void:
	# Finish contacts from the last rendered trail before another swing can
	# clear its mask or change its attack ID.
	if painting.traced_id==swing_id or not painting.touched.is_empty():
		_sweep()
		painting.traced_id=-1
		painting.touched.clear()
		painting.inner_touched.clear()
		painting.sword_touched.clear()
		painting.clear_head_contacts()
		painting.sword_motion=null
	var lodging:=_stab_lodged()
	var pose_locked:=attack_linger_frames_left>0 or lodging
	# Do not freeze velocity/ballistics in the air; the native arm hold is
	# independent of the jump arc. Grounded recovery remains committed.
	if lodging:
		stab_hold_left=maxf(0.,stab_hold_left-dt)
		attack_linger_frames_left=0
		if stab_hold_left<=0.:
			# Preserve each weapon's original physical impulse, but
			# apply it on the yank instead of pushing a lodged foe away
			# from the still-outstretched tip.
			if stab_pending_target!=null and stab_pending_target.hp>0. and stab_pending_target in enemies:
				stab_pending_target.velocity=stab_pending_velocity
			stab_pending_target=null
			stab_pending_velocity=Vector2.ZERO
	attack_pose_hold=pose_locked
	# Count in fixed physics ticks so the slider is stable at any display FPS.
	if pose_locked and attack_linger_frames_left>0:
		attack_linger_frames_left-=1
	if god_mode():
		hp=100
		stamina=100.
		stamina_cap=100.
	invulnerable = maxf(0,invulnerable-dt)
	broken = maxf(0,broken-dt)
	# A successful enemy impact has a brief recovery gap after recoil;
	# other weapons, missed swings and environmental strikes are unchanged.
	if not _mace_recoiling(): mace_hit_cooldown=maxf(0.,mace_hit_cooldown-dt)
	jump_landing=0. if god_mode() else maxf(0.,jump_landing-dt)
	if dodge>0. and dodge<=dt:
		_sfx("leather",-18.,.78)
		velocity=Vector2.ZERO
		jump_landing_total=JUMP_LAND_BASE*(1./_active_effort(jump_effort_rate)-1.)
		jump_landing=jump_landing_total
	dodge = maxf(0,dodge-dt)
	combo_window = maxf(0,combo_window-dt)
	shield_lock = maxf(0.,shield_lock-dt)
	repair_wait = maxf(0.,repair_wait-dt)
	# Barrier energy is shared across equipment changes: clamp to the worn
	# shield's capacity, never refill on swap. Permanent item condition is
	# separate and still requires the armorer when exhausted.
	var maximum_barrier := guard_capacity()
	barrier = clampf(barrier,0.,maximum_barrier)
	if repair_wait <= 0.:
		var wooden := inventory.shield_type(inventory.shield_item())=="wooden_shield"
		var rate := (40. if shield_lock>0. else 22.) if wooden else (25. if shield_lock>0. else 14.)
		barrier = minf(maximum_barrier,barrier+dt*rate)
	barrier_shown = move_toward(clampf(barrier_shown,0.,maximum_barrier),barrier,dt*360.)
	censer_swing.repeat_if_held()
	if bash_queued:
		bash_queued=false
		if not censer_swing.active() and not throwables.active() and not throwables.aiming and swing<=0. and not pose_locked and dodge<=0. and broken<=0. and shield_lock<=0. and barrier>0. and inventory.can_guard() and not jump_grounded_busy():
			_begin_bash()
	if bash_remaining>0.:
		_advance_bash(dt,movement)
		return
	var ready := holding and not censer_swing.active() and not throwables.active() and not throwables.aiming and swing <= 0 and not pose_locked and broken <= 0.
	var weak_guard: bool = inventory.has_weak_guard()
	var was_guarding:=guard
	guard = ready and shield_lock <= 0. and ((inventory.can_guard() and barrier > 0.) or weak_guard)
	if guard and not was_guarding:_sfx("leather",-20.)
	# Empty hands can aim, but only a real guard can intercept a hit.
	shieldless_aim = ready and not inventory.can_guard() and not weak_guard
	guard_age = guard_age + dt if guard else 0.0
	# A low-stamina jump braces while grounded and recovers after landing.
	# The stored direction and fixed flight clock never change with fatigue.
	if jump_prepare>0.:
		if broken>0.:
			jump_prepare=0.
		else:
			jump_prepare=0. if god_mode() else maxf(0.,jump_prepare-dt)
			if jump_prepare<=0.:_launch_jump()
	elif not lodging and not censer_swing.active() and not throwables.active() and not throwables.aiming and dodge_queue>0. and dodge<=0. and broken<=0. and jump_landing<=0.:
		jump_effort_rate=effort_rate()
		jump_queued_direction=queued_dir if queued_dir!=Vector2.ZERO else direction
		jump_prepare_total=JUMP_PREP_BASE*(1./jump_effort_rate-1.)
		jump_prepare=jump_prepare_total
		dodge_queue=0.
		if jump_prepare<=0.:_launch_jump()
	var attack_weapon: String = inventory.weapon_item()
	if queued_stab and attack_queue<=0.:
		queued_stab=false
	if attack_weapon=="rocket" and attack_queue>0. and not censer_swing.active() and not throwables.active() and not throwables.aiming and swing<=0. and not pose_locked and broken<=0. and jump_landing<=0. and jump_prepare<=0.:
		# One press spends only the directly equipped physical token. A
		# retained mouse-down cannot fire a spare or switch to a torch.
		attack_queue=0.
		attack_held=false
		queued_stab=false
		if rockets.fire():
			_cancel_quick_loadout()
			ease.reset()
			guard=false
			shieldless_aim=false
	var cost:=Cut.attack_cost(attack_weapon,queued_stab)
	if attack_weapon!="rocket" and not censer_swing.active() and not throwables.active() and not throwables.aiming and (attack_queue>0 or (attack_held and not mounted_polearm_mode())) and inventory.can_attack() and swing<=0 and not pose_locked and broken<=0 and (not Cut.recoils(attack_weapon) or mace_hit_cooldown<=0.) and jump_landing<=0.:
		attack_effort_rate=effort_rate()
		_spend_stamina(cost)
		combo = not combo and combo_window > 0
		swing_alt=queued_stab and attack_queue>0.
		cut=Cut.attack_cut(attack_weapon,swing_alt,slash_index)
		swing_duration=Cut.attack_duration(attack_weapon,swing_alt)
		swing = swing_duration
		stab_lodged_swing=-1
		stab_hold_left=0.
		stab_pending_target=null
		stab_pending_velocity=Vector2.ZERO
		attack_linger_frames_left=0
		attack_pose_hold=false
		queued_stab = false
		combo_window = 0.74
		attack_queue = 0
		painting.touched.clear()
		painting.inner_touched.clear()
		painting.sword_touched.clear()
		painting.clear_head_contacts()
		painting.sword_motion=null
		swing_id += 1
		strike_condition_id=swing_id
		strike_condition_weapon=inventory.weapon_item()
		strike_condition_factor=inventory.weapon_multiplier(strike_condition_weapon)
		guard = false
		shieldless_aim = false
	attack_queue = maxf(0,attack_queue-dt)
	if attack_queue<=0:
		queued_stab=false
	dodge_queue = maxf(0,dodge_queue-dt)
	if not censer_swing.active() and dodge <= 0 and broken <= 0 and swing <= 0 and not pose_locked and not jump_grounded_busy() and not mounted_charge_active():
		stamina = minf(stamina_cap,stamina+dt*(6 if guard else 30))
	var speed: float = 122.*settings.move_speed
	if throwables.active() or censer_swing.active():speed*=.55
	if guard or shieldless_aim:
		speed *= inventory.guard_speed_factor()
	if jump_grounded_busy() and not player_mounted():speed=0.
	if swing > 0:
		speed *= 0.32
		if lodging and dodge<=0. and not player_mounted(): speed=0.
		var previous := swing
		var recoil:=_mace_recoiling()
		var release_time:=Cut.release_time(_strike_weapon())
		# Pause at full extension. Preserve the fractional tick for recovery.
		# Recoil reverses only the interrupted motion and cannot enter a
		# subsequent strike/hold during this same attack.
		if not pose_locked:
			var endpoint:=release_time*(.126/.285 if cut==Cut.THRUST else .1824/.285)
			var rate:=_active_effort(attack_effort_rate)
			swing=maxf(0.,swing-dt*settings.attack_speed*rate) if recoil else _effort_clock(swing,dt*settings.attack_speed,rate,release_time,endpoint)
			if not recoil and not _stab_contact_closed() and previous>endpoint and swing<=endpoint:
				attack_linger_frames_left=roundi(settings.attack_linger_frames)
				hold_direction=direction
		attack_pose_hold=attack_linger_frames_left>0 or _stab_lodged()
		if not recoil and previous > release_time and swing <= release_time:
			var heavy:=_strike_weapon() in ["mace","battle_axe","halberd"]
			_sfx("heavy" if heavy else "slash",-9. if heavy else -12.,1.09 if cut==Cut.THRUST else .87)
			_sfx("strain" if heavy else "effort",-16.,1.12 if cut==Cut.THRUST else 1.)
			_sfx("linen",-19.,1.24 if cut==Cut.THRUST else 1.)
			if cut!=Cut.THRUST and not (Cut.charged_weapon(_strike_weapon()) and swing_alt):
				slash_index = (slash_index+1)%Cut.CLIPS.size()
			if dodge<=0. and not player_mounted():
				impulse += direction * (175. if cut==Cut.THRUST else 221.*float(settings.slash_step))
			flash = 0.48
		if not recoil and not _stab_contact_closed() and not Cut.recoils(_strike_weapon()) and DisplayServer.get_name()=="headless" and swing_phase()>=4./14.:
			painting.trace_headless()
			_sweep()
			painting.traced_id=-1
			painting.touched.clear()
			painting.inner_touched.clear()
			painting.sword_touched.clear()
			painting.clear_head_contacts()
			painting.sword_motion=null
	if dodge > 0:
		velocity = _dodge_velocity(movement,speed,dt)
		impulse = Vector2.ZERO
	else:
		velocity = _movement_velocity(movement,speed,dt)
	impulse = impulse.move_toward(Vector2.ZERO, 1050*dt)
	var previous_pos := player
	player = _resolve_player_motion(previous_pos,(velocity+impulse)*dt,dt)
	censer_swing.advance(dt)
	# Resolve mace contacts with the same exact pose masks in live and
	# headless physics, at the same snapped post-motion position the
	# renderer uses. A full future ribbon can no longer reach the screen
	# before the earliest new head impact starts recoil.
	if swing>0. and Cut.recoils(_strike_weapon()) and not _mace_recoiling() and swing_phase()>=4./14.:
		painting.trace_headless(true)
		_sweep()
		painting.traced_id=-1
		painting.touched.clear()
		painting.inner_touched.clear()
		painting.sword_touched.clear()
		painting.clear_head_contacts()
		painting.sword_motion=null
	if hp<100 and dodge<=0.:
		bleed_distance=_trail(previous_pos,player,bleed_distance,1.-hp/100.)
	if guard:
		for enemy in enemies:
			if enemy.hp>0:
				_separate_from_guard(enemy)
	stride += velocity.length()*dt*0.095

# The condition/weapon snapshot remains authoritative through a swing.
func _strike_weapon() -> String:
	return strike_condition_weapon if strike_condition_id==swing_id else inventory.weapon_item()

func _mace_recoiling() -> bool:
	return mace_recoil_swing==swing_id and swing>0.

func _head_hit_rank(d) -> int:
	var contact:Vector2i=painting.head_touched.get(d,Vector2i(-1,2147483647))
	return contact.y if contact.x==swing_id else 2147483647

func _start_mace_recoil(enemy) -> void:
	var phase_at_hit:=swing_phase()
	var rank:=_head_hit_rank(enemy)
	var sample:=clampi(roundi((phase_at_hit*14.-3.5)*SwordRig.HEAD_SAMPLES_PER_FRAME),0,6*SwordRig.HEAD_SAMPLES_PER_FRAME)
	if cut!=Cut.THRUST and rank<2147483647:
		var order:=posmod(rank,1024)
		# Older visible contact is encoded after fresh physical motion;
		# both retain their exact native path sample.
		sample=clampi(order if order<256 else order-256,0,6*SwordRig.HEAD_SAMPLES_PER_FRAME)
		phase_at_hit=(3.+float(sample)/SwordRig.HEAD_SAMPLES_PER_FRAME+.5)/14.
	# Torches already draw emissive flame wisps around the held head, not
	# a separate slash ribbon. A torch thrust recoils from its actual phase.
	if _strike_weapon()=="mace": painting.freeze_mace_impact(sample)
	mace_recoil_phase=clampf(phase_at_hit,3.5/14.,.98 if cut==Cut.THRUST else .705)
	mace_recoil_swing=swing_id
	mace_recoil_duration=.24 if swing_alt else .18
	mace_hit_cooldown=MACE_HIT_COOLDOWN
	swing=mace_recoil_duration
	attack_linger_frames_left=0
	attack_pose_hold=false
	hold_direction=direction
	# Mounted weapon recoil changes the visible hand/weapon only. Retain
	# any legitimate incoming enemy knockback already in the impulse channel.
	if not player_mounted():impulse=impulse*.18-direction*32. if dodge<=0. else Vector2.ZERO
	# The floor's prop pass and further render calls must not consume
	# any remaining samples from the interrupted swing.
	painting.tracing=false
	painting.traced_id=-1
	painting.sword_motion=null
	painting.bind_mace_impact()

func _stab_contact_closed()->bool:
	return swing>0. and stab_lodged_swing==swing_id

func _stab_lodged()->bool:
	return _stab_contact_closed() and stab_hold_left>0.

func _lodge_stab()->void:
	if _stab_contact_closed():return
	stab_lodged_swing=swing_id
	stab_hold_left=STAB_LODGED_SECONDS
	# The Jab is extended at pose 8. Keep the true animation clock ready
	# for the retracting fraction after the hold, not a second windup.
	swing=Cut.release_time(_strike_weapon())*(1.-(STAB_EXTENSION_PHASE-.285)/.715)
	attack_linger_frames_left=0
	attack_pose_hold=true
	hold_direction=direction
	if dodge<=0. and not player_mounted():
		impulse=Vector2.ZERO
		velocity=Vector2.ZERO
	painting.tracing=false
	painting.traced_id=-1
	painting.sword_motion=null

func swing_phase() -> float:
	# Baked attacks have 14 poses. Index 9 completes the stroke.
	if _mace_recoiling():
		return mace_recoil_phase*smoothstep(0.,1.,clampf(swing/mace_recoil_duration,0.,1.))
	if _stab_lodged():
		return STAB_EXTENSION_PHASE
	if attack_pose_hold:
		return .705
	var release_time:=Cut.release_time(_strike_weapon())
	if swing>release_time:
		return .285*(swing_duration-swing)/maxf(.001,swing_duration-release_time)
	if cut==Cut.THRUST:
		return .285+.715*(1.-swing/release_time)
	# Compress the six sweep poses into the first third of release.
	# Each trail frame still contains the arc swept since windup.
	var t:=1.-swing/release_time
	if t<.36:
		return lerpf(.286,.705,smoothstep(0.,.36,t))
	return lerpf(.705,.999,smoothstep(.36,1.,t))

func _sweep(mounted_contacts:Dictionary={}) -> void:
	var weapon:=_strike_weapon()
	if Cut.recoils(weapon) and mace_recoil_swing==swing_id: return
	if mounted_contacts.is_empty() and _stab_contact_closed():return
	var physical_stab:=mounted_contacts.is_empty() and cut==Cut.THRUST and weapon in ["sword","spear","halberd"]
	var targets:=enemies
	if physical_stab:
		targets=enemies.duplicate()
		targets.sort_custom(func(a,b):return player.distance_squared_to(a.pos)<player.distance_squared_to(b.pos))
	if Cut.recoils(weapon):
		# Enemy display order isn't hit order. Pick the earliest swept
		# head sample, including several newly crossed poses this tick.
		targets=enemies.duplicate()
		targets.sort_custom(func(a,b):
			var first:=_head_hit_rank(a)
			var second:=_head_hit_rank(b)
			return first<second or (first==second and player.distance_squared_to(a.pos)<player.distance_squared_to(b.pos)))
	for d in targets:
		if d.hp<=0 or BeeSwarm.untouchable(d) or d.last_hit==swing_id or painting.touched.get(d,-1)!=swing_id:
			continue
		var contact:Dictionary=mounted_contacts.get(d,{})
		var origin:Vector2=contact.get("position",player)
		var thrust_axis:Vector2=contact.get("axis",direction)
		var offset := d.pos-origin
		var inner_hit: bool=painting.inner_touched.get(d,-1)==swing_id
		var sword_contact:Vector2i=painting.sword_touched.get(d,Vector2i(-1,SwordRig.SwordZone.NONE))
		var sword_zone:int=sword_contact.y if sword_contact.x==swing_id else SwordRig.SwordZone.NONE
		if not _clear_path(origin,d.pos):
			continue
		d.last_hit = swing_id
		var sword_hit:bool=cut!=Cut.THRUST and sword_zone!=SwordRig.SwordZone.NONE
		var sword_tip:bool=sword_hit and sword_zone==SwordRig.SwordZone.TIP
		if strike_condition_id!=swing_id:
			strike_condition_id=swing_id
			strike_condition_weapon=inventory.weapon_item()
			strike_condition_factor=inventory.weapon_multiplier(strike_condition_weapon)
		var base_damage:float=(SWORD_TIP_DAMAGE if sword_tip else SWORD_BODY_DAMAGE) if sword_hit else (STAB_MULTIPLIER if cut==Cut.THRUST else 1.)
		if weapon=="spear": base_damage=Cut.SPEAR_THRUST_DAMAGE if cut==Cut.THRUST else Cut.SPEAR_SWEEP_DAMAGE
		elif weapon=="mace": base_damage=Cut.MACE_CHARGE_DAMAGE if swing_alt else Cut.MACE_DAMAGE
		elif weapon=="halberd": base_damage=Cut.SPEAR_THRUST_DAMAGE if cut==Cut.THRUST else SWORD_BODY_DAMAGE
		elif weapon=="battle_axe": base_damage=Cut.AXE_CHARGE_DAMAGE if swing_alt else Cut.AXE_DAMAGE
		var applied_damage:=base_damage*strike_condition_factor
		if has_method("player_attack_speed_multiplier"):applied_damage*=float(call("player_attack_speed_multiplier"))
		var blocked:=false
		if d.creature=="bandit" and d.mode!="helpless":
			var protection:Dictionary=Bandits.incoming(self,d,applied_damage,origin)
			applied_damage=protection.damage
			blocked=protection.blocked
		if d.creature=="dog_chieftain":
			var protection:Dictionary=Chief.incoming(self,d,applied_damage,origin)
			applied_damage=protection.damage
			blocked=protection.blocked
		if _skeleton_blocks(d,origin):
			_guard_sound(Skeletons.shield(d))
			blocked=true
			applied_damage=0.
			if Skeletons.modular(d):Skeletons.wear_shield(d)
		elif Skeletons.modular(d):applied_damage=Skeletons.armor_damage(d,applied_damage)
		applied_damage=d.hp if d.mode=="helpless" else EnemyKind.weapon_strike_damage(d.creature,d.hp,applied_damage,blocked)
		d.hp-=applied_damage
		if not blocked and applied_damage>0.:_sfx("blunt" if d.creature=="idol" or weapon in ["mace","torch"] else "cut")
		if weapon=="torch" and applied_damage>0. and not blocked and d.hp>0.:ignite_enemy(d)
		# One condition expenditure per successful swing, not per target.
		if sharpness_wear_swing!=swing_id:
			sharpness_wear_swing=swing_id
			inventory.wear_weapon(strike_condition_weapon)
		if blocked:
			painting.impact_sparks(painting.contact_points.get(d,d.pos-Vector2(0,22)),offset.normalized(),8)
			if Cut.recoils(weapon):
				_start_mace_recoil(d)
				break
			continue
		if d.creature=="idol":
			# Temporary stone target: authentic native contact, but no
			# flesh effects, stagger, lodged blade or displacement.
			painting.impact_sparks(painting.contact_points.get(d,d.pos-Vector2(0,22)),offset.normalized(),8)
			if d.hp<=0.:_finish_enemy_death(d,offset.normalized())
			if Cut.recoils(weapon):
				_start_mace_recoil(d)
				break
			continue
		var axis:=thrust_axis if cut==Cut.THRUST else (offset.normalized()*.65+Vector2(-direction.y,direction.x)*(.75 if cut%2==0 else -.75)).normalized()
		if d.hp>0. and EnemyKind.bleeds(d): painting.bleed(d.pos,1.,true)
		d.hurt = 0.12
		var force: float = 304.*settings.stab_push if cut==Cut.THRUST else 165.*settings.slash_push
		if weapon=="spear":
			force=Cut.SPEAR_THRUST_PUSH*settings.stab_push if cut==Cut.THRUST else Cut.SPEAR_SWEEP_PUSH*settings.slash_push
		elif weapon=="mace":
			force=(Cut.MACE_CHARGE_PUSH if swing_alt else Cut.MACE_PUSH)*settings.slash_push
		elif weapon=="halberd":
			force=Cut.HALBERD_THRUST_PUSH*settings.stab_push if cut==Cut.THRUST else 165.*settings.slash_push
		elif weapon=="battle_axe":
			force=(Cut.AXE_CHARGE_PUSH if swing_alt else Cut.AXE_PUSH)*settings.slash_push
		# Refresh the lockout through the next held swing, but preserve
		# committed attacks, including flight velocity and casting timers.
		# Earliest Rise contact precedes the reverse cut by up to
		# three extra pose ticks at base speed.
		d.hit_stun=maxf(.32,.56/settings.attack_speed+settings.attack_linger_frames/60.)
		var committed:=d.mode in ["wind","lunge","chant"] or (Skeletons.modular(d) and d.mode in ["dormant","reanimate"])
		if sword_hit: force*=SWORD_TIP_PUSH_SCALE if sword_tip else SWORD_BODY_PUSH_SCALE
		if not contact.is_empty() and applied_damage>0. and d.hp>0.:
			# A real charge hit visibly carries its target forward, even
			# during a committed enemy attack. Preserve their attack timer
			# rather than silently deleting it; only the shove is stronger.
			d.velocity=thrust_axis*Cut.MOUNTED_POLEARM_PUSH*settings.stab_push*1.40*(.65 if d.elite else 1.)
			d.charge_push=d.velocity.length_squared()>1.
		elif not committed and (inner_hit or sword_hit or weapon in ["mace","spear","halberd","battle_axe","torch"] or physical_stab):
			var push:Vector2=(direction if cut==Cut.THRUST else offset.normalized())*force*(.55 if d.elite else 1.)
			if physical_stab and dodge<=0. and not player_mounted() and d.hp>0.:
				stab_pending_target=d
				stab_pending_velocity=push
				d.velocity=Vector2.ZERO
			else:d.velocity=push
		if d.hp <= 0:
			_finish_enemy_death(d,axis)
		elif not committed and not EnemyTactics.wounded_toad_in_air(d) and d.landing_time<=0. and d.mode!="stagger":
			_capture_creature_recoil(d)
			d.landing_phase=-1.
			d.mode = "stagger"
			d.timer = STAB_LODGED_SECONDS+.19 if physical_stab else .19
			d.stagger_time = d.timer
		if d.hp>0. and EnemyKind.bleeds(d):painting.burst(d.pos-Vector2(0,22),axis,false)
		if physical_stab and applied_damage>0.:
			_lodge_stab()
			break
		if Cut.recoils(weapon):
			# Contact comes from the actual intersecting native weapon/foe
			# pixel, not the enemy's center. A successful strike alone sparks.
			painting.impact_sparks(painting.contact_points.get(d,d.pos-Vector2(0,22)),axis,9 if weapon=="mace" else 7)
			if weapon=="mace":
				parry=maxf(parry,.68 if swing_alt else .4)
				flash=maxf(flash,.68 if swing_alt else .48)
			_start_mace_recoil(d)
			break


# Capture the actual presented heading BEFORE changing the clip. An idle
# or walking creature may still store an unrelated historic attack vector.
# The single-use fantasy projectile enters the same actor defenses/death
# path as an ordinary player strike, without a melee sweep or trail.
func apply_rocket_hit(d:Devil,origin:Vector2,axis:Vector2,point:Vector2)->void:
	if d.hp<=0. or d.mode=="dead" or BeeSwarm.untouchable(d):return
	var damage:=Rocket.Damage
	if _skeleton_blocks(d,origin):
		_guard_sound(Skeletons.shield(d))
		if Skeletons.modular(d):Skeletons.wear_shield(d)
		painting.impact_sparks(point-Vector2(0,22),axis,8)
		return
	if d.creature=="bandit" and d.mode!="helpless":
		var protection:Dictionary=Bandits.incoming(self,d,damage,origin)
		if protection.blocked:
			painting.impact_sparks(point-Vector2(0,22),axis,8)
			return
		damage=protection.damage
	if d.creature=="dog_chieftain":
		var protection:Dictionary=Chief.incoming(self,d,damage,origin)
		if protection.blocked:
			painting.impact_sparks(point-Vector2(0,22),axis,8)
			return
		damage=protection.damage
	if Skeletons.modular(d):damage=Skeletons.armor_damage(d,damage)
	damage=d.hp if d.mode=="helpless" else EnemyKind.weapon_strike_damage(d.creature,d.hp,damage)
	d.hp-=damage
	if damage<=0.:return
	_sfx("blunt",-14.)
	painting.impact_sparks(point-Vector2(0,22),axis,7)
	d.hurt=.12
	d.hit_stun=maxf(d.hit_stun,.32)
	if d.hp<=0.:
		_finish_enemy_death(d,axis)
	else:
		if EnemyKind.bleeds(d):painting.bleed(d.pos,1.,true)
		if d.mode not in ["wind","lunge","chant","reanimate","dormant","stagger"] and d.landing_time<=0. and not EnemyTactics.wounded_toad_in_air(d):
			_capture_creature_recoil(d)
			d.mode="stagger"
			d.timer=.19
			d.stagger_time=d.timer

func apply_follower_hit(d:Devil,origin:Vector2,axis:Vector2,weapon:String,zone:int)->void:
	if d.hp<=0. or d.mode=="dead" or BeeSwarm.untouchable(d) or not _clear_path(origin,d.pos):return
	var tip:=weapon=="sword" and zone==SwordRig.SwordZone.TIP
	var damage:=SWORD_TIP_DAMAGE if tip else SWORD_BODY_DAMAGE
	if weapon=="spear":damage=Cut.SPEAR_THRUST_DAMAGE
	elif weapon=="mace":damage=Cut.MACE_DAMAGE
	elif weapon=="halberd":damage=SWORD_BODY_DAMAGE
	elif weapon=="battle_axe":damage=Cut.AXE_DAMAGE
	elif weapon=="dog_bite":damage=float(EnemyKind.profile("dog").damage)/Bandits.DAMAGE_UNIT
	var applied_damage:=damage*.76
	if _skeleton_blocks(d,origin):
		_guard_sound(Skeletons.shield(d))
		if Skeletons.modular(d):Skeletons.wear_shield(d)
		painting.impact_sparks(painting.follower_contact_point,axis,8)
		return
	if d.creature=="bandit" and d.mode!="helpless":
		var protection:Dictionary=Bandits.incoming(self,d,applied_damage,origin)
		if protection.blocked:
			painting.impact_sparks(painting.follower_contact_point,axis,8)
			return
		applied_damage=protection.damage
	if d.creature=="dog_chieftain":
		var protection:Dictionary=Chief.incoming(self,d,applied_damage,origin)
		if protection.blocked:
			painting.impact_sparks(painting.follower_contact_point,axis,8)
			return
		applied_damage=protection.damage
	if Skeletons.modular(d):applied_damage=Skeletons.armor_damage(d,applied_damage)
	applied_damage=d.hp if d.mode=="helpless" else EnemyKind.weapon_strike_damage(d.creature,d.hp,applied_damage)
	d.hp-=applied_damage
	if d.creature=="idol":
		if applied_damage>0.:painting.impact_sparks(painting.follower_contact_point,axis,8)
		if d.hp<=0.:_finish_enemy_death(d,axis)
		return
	if applied_damage>0.:_sfx("blunt" if weapon in ["mace","torch","dog_bite"] else "cut",-18.)
	if weapon=="torch" and applied_damage>0. and d.hp>0.:ignite_enemy(d)
	d.hurt=.12
	d.hit_stun=maxf(d.hit_stun,.32)
	var committed:=d.mode in ["wind","lunge","chant"] or (Skeletons.modular(d) and d.mode in ["dormant","reanimate"])
	if not committed:
		d.velocity=axis*(Cut.SPEAR_THRUST_PUSH if weapon=="spear" else (34. if weapon=="dog_bite" else (125. if tip else 78.)))*(.55 if d.elite else 1.)
	if d.hp<=0.:
		_finish_enemy_death(d,axis)
	else:
		if EnemyKind.bleeds(d):painting.bleed(d.pos,1.,true)
		if not committed and not EnemyTactics.wounded_toad_in_air(d) and d.landing_time<=0. and d.mode!="stagger":
			_capture_creature_recoil(d)
			d.mode="stagger"
			d.timer=.19
			d.stagger_time=d.timer
		if EnemyKind.bleeds(d):painting.burst(d.pos-Vector2(0,22),axis,false)
	if weapon=="mace":painting.impact_sparks(painting.follower_contact_point,axis,9)

func _capture_creature_recoil(d:Devil)->void:
	if d.creature.is_empty() or d.creature=="idol": return
	var pose:Dictionary=Bandits.pose(d,clock) if d.creature=="bandit" else painting.creature_pose(d)
	d.recoil_facing=Vector2(pose.facing).normalized()
	if d.creature=="bear":
		d.bear_followup=false
		d.bear_rear_interrupted=str(pose.clip)=="Strike" and float(pose.phase)>=.20 and float(pose.phase)<10./12.

# Use the actual presented bearing even for passive creatures, legacy dragons,
# seated cultists and modular skeletons. Never retarget a falling actor.
func _capture_death_heading(d:Devil)->void:
	if d.creature=="idol":return
	var pose:Dictionary
	if Skeletons.modular(d):pose=Skeletons.pose(d,clock,_enemy_target_point(d)-d.pos)
	elif d.creature=="bandit":pose=Bandits.pose(d,clock)
	elif d.dragon:pose=painting.enemy_shadow_pose(d)
	elif d.creature.is_empty():pose=painting.turning_enemy_pose(d)
	else:pose=painting.creature_pose(d)
	var face:Vector2=pose.get("facing",Vector2.from_angle(float(pose.get("heading",0))*TAU/8.))
	if face.length_squared()<.01:face=Vector2(d.facing,0.)
	d.recoil_facing=face.normalized()

# A kill ends physical combat immediately. The native collapse plays
# independently before the old death-site/loot presentation takes over.
func _finish_enemy_death(d:Devil,axis:Vector2)->void:
	if d.mode=="dead": return
	if BeeSwarm.untouchable(d):
		BeeSwarm.begin(d,_enemy_target_point(d))
		return
	BurnStatus.clear(d)
	PoisonStatus.clear(d)
	_capture_death_heading(d)
	if d.creature=="bandit":
		if d.bandit_data.get("idol_worship",false):d.death_start_frame=12
		elif d.mode in ["beg","helpless"] or (d.bandit_data.get("camp_wait",false) and d.bandit_data.get("camp_pose","") in ["Sit","SitLute"]):d.death_start_frame=4
	if EnemyKind.demon_actor(d):painting.begin_demon_dispersal(d)
	elif d.creature=="idol":painting.begin_idol_collapse(d)
	elif d.creature=="skeleton":painting.spill_bones(d,axis)
	elif EnemyKind.bleeds(d) and d.creature!="bat_swarm":painting.death_blood(d,axis)
	if d.creature=="bandit":painting.release_bandit_masks(d)
	if Skeletons.modular(d):painting.release_skeleton_masks(d)
	# Physical contact ends immediately; the visible collapse still owns its rig.
	d.bandit_body=null
	d.skeleton_body=null
	d.mode="dead"
	if is_inside_tree():
		get_tree().call_group("soundscape","creature",self,d,true)
	d.timer=preload("res://demon_dispersal.gd").DURATION if EnemyKind.demon_actor(d) else DeathPose.duration(_enemy_sprite(d),d.boss_one)
	d.velocity=Vector2.ZERO
	d.landing_slide=Vector2.ZERO
	d.landing_time=0.
	d.idle_action_clip=""
	d.hp=0.
	painting.remember_fallen_body(d)
	_enemy_killed(d,axis)

# Arena retains its original immediate kill reward; expedition overrides
# this hook to leave persistent, collectible dropped loot instead.
func _enemy_killed(d:Devil,_axis:Vector2)->void:
	inventory.award_gold(int(EnemyKind.profile(d.creature).get("gold",15 if d.dragon else (8 if d.cantor else 5))))

# Medium wooden shield. Authored at 39 x 17 native texels, not a
# resized iron mask. The narrower sides and 52-world-unit tip sit
# between the 21 x 10 buckler/weak arc and 57 x 24 iron arc.
func _make_wooden_guard() -> ImageTexture:
	var mask := Image.create_empty(39,17,false,Image.FORMAT_RGBA8)
	# Inclusive spans on the left half, mirrored around the central texel.
	# Variable stroke thickness and a pointed nose match the iron silhouette.
	var rows := [Vector2i(0,0),Vector2i(0,1),Vector2i(1,2),Vector2i(1,3),
		Vector2i(2,4),Vector2i(3,5),Vector2i(4,6),Vector2i(5,7),
		Vector2i(6,9),Vector2i(8,11),Vector2i(10,13),Vector2i(12,15),
		Vector2i(14,19),Vector2i(15,19),Vector2i(17,19),Vector2i(18,19),Vector2i(19,19)]
	for y in rows.size():
		for x in range(rows[y].x,rows[y].y+1):
			mask.set_pixel(x,y,Color("eeddb8"))
			mask.set_pixel(38-x,y,Color("eeddb8"))
	return ImageTexture.create_from_image(mask)

# Equipment identity remains available for presentation/inventory only. An
# exhausted shield stays physically equipped, but ordinary guard uses shield_item().
func equipped_shield() -> String:
	for item: String in [inventory.body.right_arm,inventory.body.left_arm]:
		if item in inventory.SHIELDS: return item
	return ""

func guard_capacity(item := "") -> float:
	if item=="": item=inventory.shield_item()
	return WOOD_BARRIER if inventory.shield_type(item)=="wooden_shield" else 100.

# Rendering and collision select the same authored texture/anchor.
func guard_texture(item: String) -> Texture2D:
	item=inventory.shield_type(item)
	if item=="wooden_shield": return wooden_guard_mask
	return SHIELD if item=="shield" else weak_guard_mask

func guard_origin(item: String) -> Vector2:
	item=inventory.shield_type(item)
	if item=="wooden_shield": return WOODEN_ORIGIN
	return SHIELD_ORIGIN if item=="shield" else WEAK_ORIGIN

# A compact arc with a 46-unit tip, authored directly on the same grid
# as the shield. The outer arms taper to a single native texel.
func _make_weak_guard() -> ImageTexture:
	var mask := Image.create_empty(21,10,false,Image.FORMAT_RGBA8)
	var rows := ["#...................#", ".##...............##.",
		"..###...........###..", "....###.......###....", "......#########......",
		".......#######.......", "........#####........", ".........###.........",
		"..........#..........", "..........#.........."]
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x]=="#":
				mask.set_pixel(x,y,Color("eeddb8"))
	return ImageTexture.create_from_image(mask)

# Read the exact silhouette once. The HUD uses the same scale and origin.
func _read_guard_mask(texture: Texture2D, origin: Vector2, runs: Array[Rect2]) -> void:
	var mask := texture.get_image()
	for y in mask.get_height():
		var start := -1
		for x in mask.get_width()+1:
			var solid := x<mask.get_width() and mask.get_pixel(x,y).a>.5
			if solid and start<0:
				start=x
			elif not solid and start>=0:
				runs.append(Rect2((Vector2(start,y)-origin)*LIGHT_CELL,Vector2(x-start,1)*LIGHT_CELL))
				start=-1

func guard_runs() -> Array[Rect2]:
	return _guard_runs_for(inventory.shield_item())

func _guard_runs_for(item:String) -> Array[Rect2]:
	match inventory.shield_type(item):
		"wooden_shield": return wooden_guard_runs
		"shield": return shield_runs
		_: return weak_guard_runs

func shield_pose() -> bool:
	return (guard or bash_remaining>0.) and inventory.can_guard()

## A bash is an authored shield silhouette moving over the floor, not a
## free-area attack. Snapshot the facing and exact shield once per move.
func _begin_bash()->void:
	_sfx("strain",-14.)
	bash_shield=inventory.shield_item()
	bash_direction=direction.normalized() if direction.length_squared()>.01 else Vector2.RIGHT
	direction=bash_direction
	bash_remaining=BASH_SECONDS
	bash_effort_rate=effort_rate()
	bash_hit_targets.clear()
	guard=false
	guard_age=0.
	shieldless_aim=false
	if not player_mounted():velocity=Vector2.ZERO
	impulse=Vector2.ZERO
	attack_queue=0.
	queued_stab=false
	dodge_queue=0.
	tap_left=0.
	attack_held=false
	_spend_stamina(BASH_COST)

func _cancel_bash()->void:
	if bash_remaining>0.:
		if not player_mounted():velocity=Vector2.ZERO
	bash_remaining=0.
	bash_shield=""
	bash_hit_targets.clear()

func bash_reticle_alpha()->float:
	if bash_remaining<=0.: return 0.
	var elapsed:=BASH_SECONDS-bash_remaining
	# On release fade after the actual contact sweep. If RMB stays held,
	# keep this same reticle up as the knight returns to ordinary guard.
	var envelope:=smoothstep(0.,.04,elapsed)
	return envelope if bash_rmb_held else envelope*(1.-smoothstep(BASH_STEP_END-.035,BASH_STEP_END+.055,elapsed))

func bash_push_speed(item:String)->float:
	match inventory.shield_type(item):
		"buckler": return 245.
		"wooden_shield": return 355.
		_: return 485.

# Ground-space equivalent of the exact native guard pixels already used
# for guard collision. A circle may contact any opaque run or a small
# outer margin, not the entire rectangle around the mask or a broad cone.
func _bash_contact(d:Devil)->Dictionary:
	var offset:=d.pos-player
	if offset.dot(bash_direction)<=0. or not _clear_path(player,d.pos): return {}
	var local:=offset.rotated(PI*.5-bash_direction.angle())
	var nearest:=Vector2.ZERO
	var distance:=INF
	for run in _guard_runs_for(bash_shield):
		var at:=local.clamp(run.position,run.end)
		var gap:=local.distance_squared_to(at)
		if gap<distance:
			distance=gap
			nearest=at
	if distance>pow(d.radius+BASH_CONTACT_MARGIN,2): return {}
	return {"impact":nearest.rotated(bash_direction.angle()-PI*.5)}

func _bash_contacts()->void:
	for d:Devil in enemies:
		if d.hp<=0. or BeeSwarm.untouchable(d) or bash_hit_targets.has(d): continue
		# Broad-phase cull only; the precise expanded guard pixels decide.
		if player.distance_squared_to(d.pos)>pow(85.+d.radius,2): continue
		var hit:=_bash_contact(d)
		if hit.is_empty(): continue
		bash_hit_targets[d]=true
		_sfx("blunt")
		_sfx("buckle",-14.,.76)
		var away:=player.direction_to(d.pos)
		var knockback:=(bash_direction*.7+away*.3).normalized()
		var speed:=bash_push_speed(bash_shield)*(.8 if d.elite else 1.)
		var airborne_phase:=CanidTactics.interrupted_phase(d)
		_capture_creature_recoil(d)
		d.mode="stagger"
		d.timer=maxf(.34,speed/720.+.12)
		d.stagger_time=d.timer
		d.hit_stun=maxf(d.hit_stun,d.timer)
		d.landing_phase=airborne_phase
		d.landing_time=CanidTactics.BLOCK_LAND_SECONDS if airborne_phase>=0. else 0.
		d.velocity=knockback*speed
		# More intense than a perfect block, and never for an empty
		# swing; reuse the existing light and physical pixel sparks.
		parry=maxf(parry,1.7)
		var point:Vector2=player_combat_foot()-CHEST+hit.impact
		painting.impact_sparks(point,knockback,38)

func _bash_move(_dt:float,travel_time:float,_movement:Vector2)->void:
	# Short, resolved ground steps are bounded to 4 units. A wall or prop
	# consumes the movement rather than teleporting around its corner.
	if travel_time>0.:
		_bash_contacts()
		var distance:=BASH_STEP_SPEED*travel_time
		while distance>.001:
			var step:=minf(4.,distance)
			var next:=_resolve_player(player+bash_direction*step)
			var actual:=next-player
			if actual.dot(bash_direction)<=.005 or actual.length()>step+.04 or absf(actual.cross(bash_direction))>.06 or not _clear_path(player,next,10.5):
				break
			player=next
			distance-=step
			_bash_contacts()

func _advance_bash(dt:float,movement:=Vector2.ZERO)->void:
	if inventory.shield_item()!=bash_shield or broken>0. or hp<=0:
		_cancel_bash()
		if player_mounted():_bash_move(dt,0.,movement)
		return
	guard=false
	guard_age=0.
	shieldless_aim=false
	direction=bash_direction
	attack_queue=0.
	dodge_queue=0.
	queued_stab=false
	var elapsed:=BASH_SECONDS-bash_remaining
	var next_remaining:=_effort_clock(bash_remaining,dt,_active_effort(bash_effort_rate),BASH_SECONDS-BASH_WINDUP,BASH_SECONDS-BASH_STEP_END)
	var next_elapsed:=BASH_SECONDS-next_remaining
	var travel_time:=maxf(0.,minf(next_elapsed,BASH_STEP_END)-maxf(elapsed,BASH_WINDUP))
	var before:=player
	_bash_move(dt,travel_time,movement)
	velocity=(player-before)/maxf(dt,.00001)
	stride+=velocity.length()*dt*.095
	impulse=Vector2.ZERO
	if hp<100: bleed_distance=_trail(before,player,bleed_distance,1.-hp/100.)
	bash_remaining=next_remaining
	if bash_remaining<=0.001:
		_cancel_bash()
		if not player_mounted():velocity=Vector2.ZERO

func _contact_distance(ray: Vector2, radius: float) -> float:
	if not guard or not (inventory.can_guard() or inventory.has_weak_guard()) or ray.dot(direction)<=0.:
		return 0.
	return _guard_ray_distance(ray,radius,direction,inventory.shield_item())

func _guard_ray_distance(ray:Vector2,radius:float,facing:Vector2,item:String)->float:
	if ray.dot(facing)<=0.:return 0.
	var local := ray.normalized().rotated(PI*.5-facing.angle())
	if local.y<.00001:
		return 0.
	var outer := 0.
	# Ray exit against the rectangular pixel runs expanded by a circular
	# enemy body. Check straight sides and the four rounded corners.
	for run in _guard_runs_for(item):
		var low := run.position
		var high := run.end
		var along := (high.y+radius)/local.y
		if along*local.x>=low.x and along*local.x<=high.x:
			outer=maxf(outer,along)
		if absf(local.x)>.00001:
			var across := ((high.x+radius) if local.x>0. else (low.x-radius))/local.x
			if across*local.y>=low.y and across*local.y<=high.y:
				outer=maxf(outer,across)
		for p in [low,high,Vector2(high.x,low.y),Vector2(low.x,high.y)]:
			var distance := absf(local.cross(p))
			if distance<radius:
				outer=maxf(outer,local.dot(p)+sqrt(radius*radius-distance*distance))
	return outer

func _separate_from_guard(d: Devil) -> void:
	# A dispersing swarm cannot shove the rider or be pushed by its guard.
	if BeeSwarm.dispersing(d) or d.creature=="idol" or d.bandit_data.get("idol_worship",false):return
	var offset := d.pos-player
	if offset.length_squared()>80.*80. or not _clear_path(player,d.pos):
		return
	var ray := offset.normalized() if offset.length_squared()>.001 else direction
	var stand := _contact_distance(ray,d.radius)
	if stand<=offset.length():
		return
	var target := player+ray*stand
	var next := _resolve_actor(d.pos,target,d.radius)
	var clearance := maxf(0.,d.radius-.5)
	# If resolution jumps to the far side of a partition, reject it even
	# when the target's centre is walkable. Enemy radius must clear too.
	if _clear_path(d.pos,next,clearance) and _clear_path(player,next):
		d.pos = next
	else:
		# Approach in small legal steps, without tunnelling through corners
		# or props. If no room remains, the bounded player retreat below
		# absorbs the shortfall instead of launching the trapped enemy.
		for i in 20:
			var step := _resolve_actor(d.pos,d.pos.move_toward(target,4.),d.radius)
			if step.distance_to(d.pos)>6. or not _clear_path(d.pos,step,clearance) or not _clear_path(player,step) or step.is_equal_approx(d.pos):
				break
			d.pos = step
	var shortfall := stand-(d.pos-player).dot(ray)
	if shortfall>.1:
		player = _resolve_player(player-ray*minf(4.,shortfall))
	d.velocity -= ray*minf(0.,d.velocity.dot(ray))

func _approach(d: Devil,target:Vector2=Vector2.INF) -> Vector2:
	if target==Vector2.INF:target=player
	if _clear_path(d.pos,target,d.radius):
		d.repath = 0.
		return d.pos.direction_to(target)
	if d.repath <= 0 or d.pos.distance_to(d.waypoint)<6:
		d.repath = 0.25
		var radius:=int(d.radius)
		# Normally prewarmed at species setup; this fallback covers an
		# externally configured actor or a reset navigation registry.
		if not grids.has(radius): grids[radius]=_navigation_grid(radius)
		var routes: AStarGrid2D = grids[radius]
		var path := routes.get_point_path(_cell(d.pos,routes),_cell(target,routes),true)
		d.waypoint = target
		for point in path:
			if not _clear_path(d.pos,point,d.radius-1.0):
				if d.waypoint == target:
					d.waypoint = point
				break
			d.waypoint = point
		if path.size() < 2:
			d.waypoint = target
	return d.pos.direction_to(d.waypoint)

func _trail(start:Vector2, end:Vector2, distance:float, severity:float) -> float:
	distance+=start.distance_to(end)
	var spacing:=lerpf(58.,9.,sqrt(severity))
	if distance>=spacing:
		painting.bleed(end,severity,false)
		return 0.
	return distance

# One expensive tactical route search per simulation tick, independent of
# normal contact/recovery. Twelve newly alerted foes cannot plan at once.
var tactical_plan_budget:=-1
func claim_tactical_plan()->bool:
	if tactical_plan_budget<0:return true
	if tactical_plan_budget==0:return false
	tactical_plan_budget-=1
	return true

const GroundDust=preload("res://ground_dust.gd")

func _leap_airborne(d:Devil)->bool:
	if CanidTactics.is_canid(d) and d.canid_leap:
		var phase:=CanidTactics.interrupted_phase(d)
		return phase>=CanidTactics.LAUNCH_PHASE and phase<CanidTactics.LAND_PHASE
	if not EnemyTactics.penitent(d):return false
	if d.mode=="lunge":return d.leap_pose()>=.40
	if d.mode in ["recover","stagger"] and d.landing_phase>=0.:
		return d.landing_phase>=.40 and d.landing_time>0. and d.landing_pose()<.86
	if d.mode=="recover":
		# A whiff uses the original uninterrupted recovery pose.
		return lerpf(.76,1.,1.-d.timer/.47)<.86
	return false

func _observe_leap_speed(d:Devil,from:Vector2,dt:float)->void:
	var speed:=maxf(0.,(d.pos-from).dot(d.strike.normalized())/maxf(dt,.00001))
	d.leap_speed=maxf(maxf(0.,d.leap_speed-dt*GroundDust.LEAP_MEMORY_DECEL),speed)

func _devil(d: Devil, dt: float) -> void:
	if d.mode=="dead" or d.hp<=0.:
		d.timer=maxf(0.,d.timer-dt)
		if d.timer<=0.:
			d.demon_disperse.clear()
			painting.release_offscreen_terminal_art(d)
		return
	var airborne:=_leap_airborne(d)
	_devil_step(d,dt)
	if d.hp>0.:
		if airborne and not _leap_airborne(d):
			painting.landing_dust(d)
			# A real guard or bash rebound never introduces a new forward
			# push. Unblocked creatures keep only a little earned momentum.
			if d.mode=="recover" and d.hit_stun<=0. and d.velocity.dot(d.strike)>=-.01:
				d.landing_slide=d.strike.normalized()*minf(GroundDust.SLIDE_CAP,d.leap_speed*.26)
			d.leap_speed=0.
		EnemyFacing.advance(d,dt,_enemy_target_point(d)-d.pos)

func _devil_step(d: Devil, dt: float) -> void:
	if BeeSwarm.untouchable(d):BeeSwarm.normalize_tactics(d)
	elif not EnemyKind.wildlife(d.creature):EnemyTactics.update_wounded(d,self)
	d.canid_pose=""
	d.tactic_rethink=maxf(0.,d.tactic_rethink-dt)
	var pace:=1.
	if d.mode in ["wind","lunge","chant"]:
		pace=settings.enemy_attack*EnemyTactics.attack_rate(d)
	elif d.mode=="recover":
		pace=EnemyTactics.recovery_rate(d)/settings.enemy_recovery
	var previous_timer:=d.timer
	d.timer = maxf(d.timer-dt*pace,0)
	d.cooldown = maxf(d.cooldown-dt*EnemyTactics.cooldown_rate(d)/settings.enemy_recovery,0)
	d.hit_stun=maxf(0.,d.hit_stun-dt)
	d.landing_time=maxf(0.,d.landing_time-dt)
	d.repath -= dt
	d.hurt = maxf(d.hurt-dt,0)
	if d.hp <= 0:
		return
	if BeeSwarm.untouchable(d):
		if not BeeSwarm.dispersing(d):
			d.bee_lifetime=maxf(0.,d.bee_lifetime-dt)
			if d.bee_lifetime<=0. or d.bee_stings<=0:BeeSwarm.begin(d,_enemy_target_point(d))
		if BeeSwarm.dispersing(d):
			var retreat:=BeeSwarm.advance_fade(d,dt)
			if d.hp>0.:_advance_enemy_walk(d,dt,retreat)
			return
	if EnemyKind.wildlife(d.creature):
		if d.creature=="stag" and _stag_charge(d,dt,pace):return
		_passive_wildlife(d,dt)
		return
	# Commit to the chosen living combat ally through wind/lunge/chant;
	# a defeated ally leaves the original target point, never retargets
	# the player midway through an enemy attack.
	if d.mode in ["idle","walk"]:
		var next=follower_party.target_for_enemy(d) if follower_party!=null else null
		if WolfPack.is_wolf(d):next=wolf_pack.target_for(d,next)
		if next!=d.ally_target:d.repath=0.
		d.ally_target=next
	var target:=_enemy_target_point(d)
	if d.ally_target!=null and d.ally_target.alive():d.ally_mark=target
	if d.creature=="dog_chieftain":
		Chief.advance(self,d,dt,target,previous_timer)
		return
	var to_player := target-d.pos
	var dist := to_player.length()
	var shield_range := _contact_distance(-to_player.normalized(),d.radius) if d.ally_target==null else 0.
	if EnemyKind.loose_swarm(d.creature):
		# A flock moves through the ordinary swept terrain resolver but
		# does not push the knight away as one imaginary solid body.
		var cloud_walk:=BatSwarm.advance(self,d,dt,target,shield_range)
		_advance_enemy_walk(d,dt,cloud_walk)
		return
	if d.creature=="bandit":
		var bandit_walk:Vector2=Bandits.advance(self,d,dt,target,shield_range)
		var from:=_advance_enemy_walk(d,dt,bandit_walk)
		_separate_enemy_body(d)
		_enemy_bleed_move(d,from)
		return
	var canid:=CanidTactics.is_canid(d)
	if canid and d.mode in ["idle","walk"]:CanidTactics.reset_distance(d,dist)
	var profile:=Skeletons.profile(d) if Skeletons.modular(d) else EnemyKind.combat_profile(d)
	var reach := float(profile.get("trigger",86. if d.dragon else EnemyTactics.LEAPER_REACH if EnemyTactics.penitent(d) else 116.))
	var leap_planned:=false
	if canid and d.mode in ["idle","walk"]:
		leap_planned=CanidTactics.wants_leap(d,dist)
		if not leap_planned:
			profile=EnemyKind.canine_attack_profile(d.creature,false)
			reach=float(profile.trigger)
	var advance_origin:=d.pos
	var walk := Vector2.ZERO
	var tactical:Dictionary={}
	if d.mode in ["idle","walk"] and d.hit_stun<=0.:
		# Committed flee and warning/cower decisions take precedence over a
		# hunting slot. Enraged wildlife cannot be held back by its pack.
		if CanidTactics.is_canid(d):
			EnemyTactics.initialize(d,self)
			tactical=CanidTactics.intent(self,d,target,dt)
		if EnemyTactics.wounded_toad_in_air(d):
			# Finish a wounded toad's existing ballistic hop with its
			# committed heading. Then continue ordinary combat, not panic.
			var drift:Vector2=d.tactic_facing.normalized()*float(profile.speed)*float(settings.enemy_speed)
			tactical={"movement":drift}
		if tactical.is_empty():tactical=EnemyTactics.intent(self,d,target,reach)
		if tactical.is_empty() and WolfPack.is_wolf(d) and d.tactic not in ["flee","enraged"]:
			tactical=wolf_pack.intent(self,d,target,reach)
			if wolf_pack.has_group(d) and d.canid_warn_left==0. and dist<WolfPack.APPROACH_DISTANCE:
				d.canid_hunt_time=minf(4.,d.canid_hunt_time+dt)
		# Warning/circling wolves do not need an unused leap corridor
		# probe each tick. Test full-body clearance only for an available
		# attack; if the landing is blocked, try a close bite or navigate.
		if tactical.is_empty() and leap_planned and d.cooldown<=0. and dist<=maxf(reach,shield_range+2.) and not CanidTactics.leap_path_clear(self,d,target,profile):
			leap_planned=false
			profile=EnemyKind.canine_attack_profile(d.creature,false)
			reach=float(profile.trigger)
	match d.mode:
		"idle", "walk":
			if absf(to_player.x)>2:
				d.facing = signf(to_player.x)
			if d.hit_stun>0.:
				# Disable intent only. Separation and impulse decay still run.
				# A wounded airborne toad can recoil from a real strike via
				# its ordinary impulse without teleporting its sprite to idle.
				if EnemyTactics.wounded_toad_in_air(d):
					d.stride+=dt*float(profile.stride)*settings.enemy_speed
					walk=d.tactic_facing.normalized()*float(profile.speed)*float(settings.enemy_speed)
				else:d.mode="idle"
			elif not tactical.is_empty():
				walk=Vector2(tactical.movement)
				if walk.length_squared()>.01:
					if d.creature=="giant_toad" and d.mode!="walk":d.stride=0.
					d.mode="walk"
					if absf(walk.x)>2.:d.facing=signf(walk.x)
					d.stride += dt*float(profile.get("stride",6. if d.elite else 3.65))*settings.enemy_speed
					if bool(tactical.get("stalk",false)):
						CanidTactics.stalking(d,walk,target,dt)
						d.canid_pose_phase=fposmod(d.stride*1.5/TAU,1.)
				elif d.creature=="giant_toad" and d.mode=="walk" and EnemyKind.hop_landing_pending(d.stride*1.5/TAU):
					d.stride+=dt*float(profile.stride)*settings.enemy_speed
				else:d.mode="idle"
			elif d.creature=="giant_toad" and d.mode=="walk" and EnemyKind.hop_landing_pending(d.stride*1.5/TAU):
				# Finish the authored flight and landing before a new bite
				# or grounded idle. Never snap an airborne pose to the floor.
				d.stride+=dt*float(profile.stride)*settings.enemy_speed
				if dist>maxf(float(profile.contact),shield_range+.25):
					walk=_approach(d,target)*EnemyTactics.ordinary_speed(d,float(profile.speed)+6*wave)*settings.enemy_speed
			elif d.cantor and dist < 208 and _clear_path(d.pos,target):
				if d.cooldown <= 0:
					d.mode = "chant"
					d.timer = CHANT
					d.mark = target
				else:
					d.mode = "idle"
			elif not d.cantor and dist <= maxf(reach,shield_range+2.) and d.cooldown <= 0 and _clear_path(d.pos,target,d.radius if EnemyTactics.penitent(d) else 0.):
				d.mode = "wind" if d.dragon or not profile.is_empty() else "lunge"
				if canid:
					CanidTactics.commit_attack(d,leap_planned)
					profile=EnemyKind.combat_profile(d)
				d.timer = float(profile.get("wind",BITE_WIND if d.dragon else .30))
				pace=settings.enemy_attack*EnemyTactics.attack_rate(d)
				d.landing_phase=-1.
				d.leap_speed=0.
				d.landing_slide=Vector2.ZERO
				d.strike = to_player.normalized()
				if d.creature=="giant_toad":
					d.tongue_aim=ToadTongue.committed_target(d.pos,target)
					d.tongue_end=d.tongue_aim
					d.tongue_height=ToadTongue.TARGET_HEIGHT
				if WolfPack.is_wolf(d):wolf_pack.note_bite(d)
			elif dist > maxf(float(profile.get("contact",76. if d.dragon else 24.)),shield_range+.25) or not _clear_path(d.pos,target):
				if d.creature=="giant_toad" and d.mode!="walk":d.stride=0.
				d.mode = "walk"
				walk = _approach(d,target)*EnemyTactics.ordinary_speed(d,float(profile.get("speed",52.)) + 6*wave)*settings.enemy_speed
				d.stride += dt*float(profile.get("stride",6. if d.elite else 3.65))*settings.enemy_speed
			else:
				d.mode = "idle"
		"chant":
			if d.timer <= 0:
				eruption = d.mark
				_sfx("quake",-11.-minf(24.,player.distance_to(eruption)*.07))
				eruption_time = 0.34
				d.mode = "recover"
				d.timer = 0.47
				d.cooldown = 1.66
				if target.distance_to(d.mark) <= BLAST_RADIUS and _clear_path(d.mark,target):
					_receive_enemy_target(d)
		"wind":
			if d.creature=="giant_toad":
				# The lock is created on attack start. Legacy in-flight records
				# have only the committed facing; reconstruct along that ray.
				if not d.tongue_aim.is_finite():d.tongue_aim=d.pos+d.strike*minf(ToadTongue.REACH,dist)
				if d.timer<=0.:
					var result:=ToadTongue.contact(self,d,target)
					d.tongue_end=result.end
					d.tongue_height=result.height
					d.mode="recover";d.timer=profile.recover;d.cooldown=profile.cooldown
					if result.hit:_receive_enemy_target(d,result.get("guard_hit",Vector2.INF))
				elif ToadTongue.extension(ToadTongue.strike_phase("wind",d.timer))>.025:
					# Render the live physical interception already during the
					# extension, so the actual hit does not snap the tip backward.
					var result:=ToadTongue.contact(self,d,target)
					d.tongue_end=result.end;d.tongue_height=result.height
			elif d.creature in ["basilisk","drake"] and _intercept_extended_guard(d,previous_timer,float(profile.wind)):
				# The mouth has already physically met the raised shield during
				# its descent. Do not let the late body ray replace that block.
				pass
			elif canid and d.canid_leap:
				# Real body flight starts on authored takeoff, not the planted
				# warning/crouch. Resolve the final fraction before testing the
				# bite, including a tick crossing the frame boundary.
				var before_leap:=d.pos
				CanidTactics.advance_leap(self,d,target,profile,CanidTactics.wind_phase(profile,previous_timer),CanidTactics.wind_phase(profile,d.timer))
				_observe_leap_speed(d,before_leap,dt)
				if d.timer<=0.:
					d.mode="recover";d.timer=profile.recover;d.cooldown=profile.cooldown
					d.landing_time=CanidTactics.landing_remaining(profile,d.timer,EnemyTactics.recovery_rate(d)/settings.enemy_recovery)
					var offset:Vector2=target-d.pos
					var biting_range:=_contact_distance(-offset.normalized(),d.radius) if d.ally_target==null else 0.
					if offset.length()<=maxf(float(profile.contact),biting_range+5.) and d.strike.dot(offset.normalized())>float(profile.alignment) and _clear_path(d.pos,target):
						_receive_enemy_target(d)
						if d.mode=="stagger":
							# A real block stops forward flight but the visible
							# body descends through the remaining native frames.
							d.landing_phase=CanidTactics.CONTACT_PHASE
							d.landing_time=CanidTactics.BLOCK_LAND_SECONDS
			elif not profile.is_empty():
				# Each authored impact frame has exactly one contact attempt.
				# The bear's first stroke opens a queued opposite-paw stroke
				# during recovery; all ordinary profiles retain one contact.
				if d.timer<=0.:
					d.mode="recover"
					d.timer=profile.recover
					d.cooldown=profile.cooldown
					if d.creature=="bear":d.bear_followup=true
					if dist<=maxf(float(profile.contact),shield_range+5.) and d.strike.dot(to_player.normalized())>float(profile.alignment) and _clear_path(d.pos,target):
						_receive_enemy_target(d)
				elif EnemyKind.assault_hare(d.creature):
					# Commit the spring toward the original bearing; cap travel
					# at the target's body and let normal collision sweep it.
					if d.timer<float(profile.wind)*.72:
						var available:=maxf(0.,to_player.dot(d.strike)-d.radius-11.)
						walk=d.strike*minf(float(profile.attack_step)*pace,available/maxf(dt,.00001))
				elif (EnemyKind.bear_wind_step(profile,d.timer) if d.creature=="bear" else d.timer<float(profile.wind)*.4):
					walk=d.strike*float(profile.attack_step)*pace
			elif d.timer <= 0:
				d.mode = "lunge"
				d.timer = .21
				d.velocity = d.strike*230
		"lunge":
			if d.dragon and d.timer < .135:
				d.mode = "recover"
				d.timer = 0.47
				d.cooldown = 1.12
				if dist <= 115. and d.strike.dot(to_player.normalized()) > .37 and _clear_path(target,d.pos):
					_receive_enemy_target(d)
		"dormant":
			if dist<165. and _clear_path(d.pos,target):
				d.mode="reanimate"
				d.timer=profile.reanimate
		"reanimate", "guard":
			if d.timer<=0.:d.mode="idle"
		"stagger", "recover":
			if canid and d.canid_leap and d.mode=="recover":
				# Keep moving along the original bearing through frame 8 and
				# land on 9. There is no second damage attempt in recovery.
				var previous_phase:=CanidTactics.recovery_phase(profile,previous_timer)
				var before_leap:=d.pos
				CanidTactics.advance_leap(self,d,target,profile,previous_phase,CanidTactics.recovery_phase(profile,d.timer))
				if previous_phase<CanidTactics.LAND_PHASE:_observe_leap_speed(d,before_leap,dt)
				d.landing_time=CanidTactics.landing_remaining(profile,d.timer,pace)
			if d.creature=="bear" and d.mode=="recover" and d.bear_followup:
				if _intercept_extended_guard(d,previous_timer,float(profile.wind)):
					d.bear_followup=false
				else:
					var second_at:float=float(profile.recover)-float(profile.second_contact_delay)
					# Crossing the actual frame boundary consumes the queued
					# strike, even on a whiff or through a save/re-entry. Do not
					# bypass the shared shield, armor or invulnerability path.
					if previous_timer>second_at and d.timer<=second_at:
						d.bear_followup=false
						if dist<=maxf(float(profile.contact),shield_range+5.) and d.strike.dot(to_player.normalized())>float(profile.alignment) and _clear_path(d.pos,target):
							_receive_enemy_target(d)
			if d.timer <= 0 and d.landing_time<=0.:
				if d.creature=="skeleton" and d.mode=="recover" and dist<reach*1.35 and (not Skeletons.modular(d) or Skeletons.shield(d)!=""):
					d.mode="guard"
					d.timer=profile.guard
					d.strike=to_player.normalized()
				else:d.mode="idle"
	if d.creature=="giant_toad" and d.mode not in ["wind","recover"]:
		d.tongue_aim=Vector2.INF;d.tongue_end=Vector2.INF
	var leaping:=d.mode=="lunge" and not d.dragon and profile.is_empty()
	if leaping:
		var progress:=clampf(1.-d.timer/.30,0.,1.)
		walk=d.strike*pace*(125.+250.*sin(PI*progress))*EnemyTactics.LEAPER_FLIGHT_SCALE
	# Toad locomotion is a launch, flight and planted recovery, not
	# constant sliding on a hop sprite. Preserve average speed over a
	# complete gait cycle and use the ordinary swept actor resolver.
	if EnemyKind.new_creature(d.creature) and d.mode=="walk" and walk.length_squared()>.01:
		# The eight-direction animal gait follows the real navigated
		# tangent around walls, rather than moonwalking toward its target.
		d.tactic_facing=walk.normalized()
	if (d.creature=="giant_toad" or EnemyKind.assault_hare(d.creature)) and d.mode=="walk":
		var gait:=fposmod(d.stride*1.5/TAU,1.)
		walk*=EnemyKind.hare_drive(gait) if EnemyKind.assault_hare(d.creature) else EnemyKind.hop_drive(gait)
	var before := _advance_enemy_walk(d,dt,walk)
	if leaping:_observe_leap_speed(d,before,dt)
	if d.creature=="giant_toad" and d.mode in ["wind","recover"] and d.tongue_end.is_finite() and before!=d.pos:
		d.tongue_end=ToadTongue.clip_terrain(self,d.pos,ToadTongue.committed_target(d.pos,d.tongue_end))
	if leaping:
		var offset:=target-d.pos
		var distance:=offset.length()
		var ray:=offset.normalized()
		var barrier_range:=_contact_distance(-ray,d.radius) if d.ally_target==null else 0.
		# Reach grows as the forearms extend. Test before body separation
		# can push the attacker back out of contact with the reticle.
		var extension:=24.*smoothstep(.0,.105,.30-d.timer)
		var contact:=distance<=maxf(d.radius+11.,barrier_range)+extension
		if contact and ray.dot(d.strike)>.12 and _clear_path(d.pos,target):
			# Preserve the airborne pose and heading while collision response
			# takes effect immediately, including a block or timed parry.
			d.landing_phase=d.leap_pose()
			d.landing_time=LANDING_TIME
			d.mode="recover"
			d.timer=.47
			d.cooldown=1.12
			d.velocity=d.strike*156.
			_receive_enemy_target(d)
		elif d.timer<=0.:
			d.mode="recover"
			d.timer=.47
			d.cooldown=1.12
			d.velocity=d.strike*198.
	_separate_enemy_body(d)
	_enemy_bleed_move(d,advance_origin if canid else before)

# Untamed deer and hare flee from distant players; only a closely
# threatened stag can interrupt escape with a defensive horn charge.
# The stag lowers its head before driving in a committed direction. No
# nav steering during the rush; an evasive player can sidestep it. All
# terrain, guard, armor and damage handling is the ordinary arena path.
func _stag_charge(d:Devil,dt:float,pace:float)->bool:
	var profile:=EnemyKind.profile("stag")
	if d.mode=="stagger":
		_advance_enemy_walk(d,dt,Vector2.ZERO)
		_separate_enemy_body(d)
		if d.timer<=0.:d.mode="idle"
		return true
	if d.mode=="recover":
		_advance_enemy_walk(d,dt,Vector2.ZERO)
		_separate_enemy_body(d)
		if d.timer<=0.:d.mode="idle"
		return true
	if d.mode=="wind":
		var elapsed:float=float(profile.wind)-d.timer
		if elapsed>=float(profile.charge_start):
			# Stop the center before the player body. Horns reach farther
			# than the hoof collision; the exact shared guard ray can stop
			# the charge earlier. Never push through the opposing actor.
			var toward:Vector2=player-d.pos
			var projected:float=toward.dot(d.strike)
			var across:float=absf(toward.cross(d.strike))
			var step:float=float(profile.attack_step)*pace
			if across<d.radius+11. and projected>=0.:
				step=minf(step,maxf(0.,projected-d.radius-11.)/maxf(dt,.00001))
			_advance_enemy_walk(d,dt,d.strike*step)
			_separate_enemy_body(d)
			var gap:Vector2=player-d.pos
			var guard_range:=_contact_distance(-gap.normalized(),d.radius)
			var in_reach:bool=gap.length()<=maxf(float(profile.contact),guard_range+5.)
			if in_reach and absf(gap.cross(d.strike))<=29. and d.strike.dot(gap.normalized())>float(profile.alignment) and _clear_path(d.pos,player):
				d.mode="recover";d.timer=profile.recover;d.cooldown=profile.cooldown
				_receive_enemy_target(d)
				return true
		else:
			_advance_enemy_walk(d,dt,Vector2.ZERO)
			_separate_enemy_body(d)
		if d.timer<=0.:
			d.mode="recover";d.timer=profile.recover;d.cooldown=profile.cooldown
		return true
	if d.hit_stun>0.:
		d.mode="idle"
		_advance_enemy_walk(d,dt,Vector2.ZERO)
		_separate_enemy_body(d)
		return true
	if d.mode not in ["idle","walk"] or d.cooldown>0.:return false
	var gap:Vector2=player-d.pos
	var threat_range:float=profile.wounded_trigger if d.hp<d.max_hp-.05 else profile.trigger
	if gap.length()>threat_range or not _clear_path(d.pos,player):return false
	# Incidental huntable stags prefer flight even at close quarters.
	# An unwounded one charges only if every plausible escape is blocked.
	if d.incidental_wildlife and d.hp>=d.max_hp-.05:
		var away:=gap.normalized()*-1.
		for offset:float in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.]:
			if _actor_position_clear(d.pos+away.rotated(offset)*maxf(18.,d.radius*1.4),d.radius):return false
	d.ally_target=null
	d.mode="wind";d.timer=profile.wind
	d.strike=gap.normalized() if gap.length_squared()>.01 else Vector2.RIGHT
	d.tactic_facing=d.strike
	return true

func _crow_flee(d:Devil,dt:float)->void:
	var gap:float=d.pos.distance_to(player)
	var flee:=gap<160. or (d.mode=="walk" and gap<235.)
	# Keep the ordinary collision plane and never pass through a tree or
	# dungeon wall. Small air paths can choose a clear tangent around it.
	var Flight=preload("res://crow_flight.gd")
	if d.mode!="walk" and not flee:
		d.mode="idle"
		_advance_enemy_walk(d,dt,Vector2.ZERO)
		return
	if d.mode!="walk":
		d.stride=0.
		d.mode="walk"
	var steer:Vector2=d.tactic_facing
	if flee:
		var away:=player.direction_to(d.pos)
		if away.is_zero_approx():away=Vector2.RIGHT
		steer=Vector2.ZERO
		for offset:float in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.,PI*.75,-PI*.75]:
			var axis:=away.rotated(offset)
			if _actor_position_clear(d.pos+axis*12.,d.radius) and _clear_path(d.pos,d.pos+axis*12.,d.radius):
				steer=axis
				break
		# Fly a committed tangent, not through an obstacle, and land if
		# every available direction is blocked.
		if steer.is_zero_approx():flee=false
		else:d.tactic_facing=steer
	if steer.is_zero_approx():steer=Vector2(d.facing,0.)
	d.stride=Flight.advance(d.stride,dt,flee)
	var speed:float=Flight.SPEED*float(settings.enemy_speed)*Flight.drive(d.stride)
	_advance_enemy_walk(d,dt,steer*speed)
	if d.stride>=Flight.FRAMES:
		d.mode="idle"
		d.stride=0.

func _passive_wildlife(d:Devil,dt:float)->void:
	if d.creature=="crow":
		_crow_flee(d,dt)
		return
	var gap:float=d.pos.distance_to(player)
	var flee:=gap<160. or d.mode=="walk" and gap<235.
	if not flee:
		d.mode="idle"
		_advance_enemy_walk(d,dt,Vector2.ZERO)
		return
	var away:Vector2=player.direction_to(d.pos)
	if away==Vector2.ZERO:away=Vector2.RIGHT
	var profile:=EnemyKind.profile(d.creature)
	var speed:=float(profile.speed)*float(settings.enemy_speed)
	var steer:=away
	# Pick a nearby navigable tangent if the direct escape hits terrain.
	for offset:float in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.,PI*.75,-PI*.75]:
		var direction:=away.rotated(offset)
		if _actor_position_clear(d.pos+direction*maxf(8.,d.radius*.7),d.radius):
			steer=direction
			break
	d.mode="walk"
	d.tactic_facing=steer
	if d.creature=="hare":
		d.stride+=dt*float(profile.stride)*float(settings.enemy_speed)
		_advance_enemy_walk(d,dt,steer*speed*EnemyKind.hare_drive(d.stride*1.5/TAU))
	else:
		# Like the mount, advance normal gallop phase from resolved
		# forward travel, never from a blocked theoretical velocity.
		var before:=_advance_enemy_walk(d,dt,steer*speed)
		var travel:=clampf((d.pos-before).dot(steer),0.,speed*dt)
		d.stride+=travel/float(profile.speed)*float(profile.stride)
		if travel<.001:d.mode="idle"

func _advance_enemy_walk(d:Devil,dt:float,walk:Vector2)->Vector2:
	var separate := Vector2.ZERO
	# The bee cloud is not a solid body in either direction of separation.
	# All ordinary actors retain the original forces and ordering.
	if d.creature!="bee_swarm":
		for other in enemies:
			if other == d or other.hp <= 0. or other.creature=="bee_swarm":
				continue
			var offset := d.pos-other.pos
			separate += offset.normalized() * maxf(0, d.radius+other.radius+8-offset.length()) * 6
	var impact_speed:=d.velocity.length()
	var impact_axis:=d.velocity.normalized()
	var ground_impact:=impact_speed>=55. and (d.hit_stun>0. or d.mode=="stagger" or d.charge_push) and not _leap_airborne(d) and not EnemyKind.loose_swarm(d.creature)
	d.velocity = d.velocity.move_toward(Vector2.ZERO,dt*(490. if d.landing_time>0. and d.mode=="stagger" else 720.))
	var before := d.pos
	var delta:Vector2=(walk+d.velocity+separate)*dt
	if d.charge_push:
		# Stronger charge impulses keep the whole living body outside
		# obstacles throughout the step, never just at the endpoint.
		var steps:=maxi(1,ceili(delta.length()/3.))
		var step:=delta/float(steps)
		for i in steps:
			var goal:Vector2=d.pos+step
			if not _actor_position_clear(goal,d.radius) or not _clear_path(d.pos,goal,maxf(0.,d.radius-.5)):
				d.velocity=Vector2.ZERO
				break
			d.pos=goal
		if d.velocity.length_squared()<1.:d.charge_push=false
	else:d.pos = _resolve_actor(d.pos,d.pos + delta,d.radius)
	var slide_origin:=d.pos
	var slide_axis:=d.landing_slide.normalized()
	if d.landing_slide.length_squared()>.01:
		if d.mode!="recover" or d.hit_stun>0. or _leap_airborne(d) or d.velocity.dot(slide_axis)<-.01:
			d.landing_slide=Vector2.ZERO
		else:
			var prior:=d.landing_slide.length()
			var duration:=minf(dt,prior/GroundDust.SLIDE_DECEL)
			var next:=maxf(0.,prior-GroundDust.SLIDE_DECEL*duration)
			var travel:=(prior+next)*.5*duration
			CanidTactics.sweep_body(self,d,slide_axis*travel)
			d.landing_slide=slide_axis*next if slide_origin.distance_to(d.pos)>=travel-.01 else Vector2.ZERO
	if slide_origin.distance_squared_to(d.pos)>.0001:
		painting.enemy_impulse_dust(d,slide_origin,d.pos,slide_axis,true,"slide")
	else:
		painting.enemy_impulse_dust(d,before,slide_origin,impact_axis,ground_impact,"knockback")
	return before

func _separate_enemy_body(d:Devil)->void:
	var space := 60.0 if d.dragon else d.radius+11.
	if d.pos.distance_to(player) < space and _clear_path(player,d.pos):
		var away := player.direction_to(d.pos)
		var player_separation := player + (away if away!=Vector2.ZERO else Vector2.RIGHT)*space
		if _clear_path(d.pos,player_separation):
			d.pos = _resolve_actor(d.pos,player_separation,d.radius)
	if d.ally_target!=null and d.ally_target.alive() and d.pos.distance_to(d.ally_target.pos)<space and _clear_path(d.ally_target.pos,d.pos):
		var away:Vector2=d.ally_target.pos.direction_to(d.pos)
		var separation:Vector2=d.ally_target.pos+(away if away!=Vector2.ZERO else Vector2.RIGHT)*space
		if _clear_path(d.pos,separation):d.pos=_resolve_actor(d.pos,separation,d.radius)
	if guard:
		_separate_from_guard(d)

func _guard_sound(item:String)->void:
	_sfx("wood" if inventory.shield_type(item)=="wooden_shield" else "steel",-11.)

func _skeleton_blocks(d:Devil,origin:Vector2)->bool:
	return d.creature=="skeleton" and (not Skeletons.modular(d) or Skeletons.shield(d)!="") and d.mode=="guard" and d.timer<.43 and d.timer>.085 and d.strike.dot((origin-d.pos).normalized())>.45

func _enemy_bleed_move(d:Devil,before:Vector2)->void:
	if not EnemyKind.bleeds(d):return
	var damage := clampf(1.-d.hp/d.max_hp, 0., 1.)
	if damage>0.:
		d.bleed_distance=_trail(before,d.pos,d.bleed_distance,damage)

func _enemy_target_point(d:Devil)->Vector2:
	if d.ally_target==null:return player
	return d.ally_target.pos if d.ally_target.alive() else d.ally_mark

func _receive_enemy_target(d:Devil,guard_hit:=Vector2.INF)->void:
	if d.ally_target==null:_receive(d,guard_hit)
	elif follower_party!=null:follower_party.receive(d,d.ally_target)

func _enemy_attack_damage(d:Devil)->float:
	if d.creature=="dog_chieftain":return Chief.damage(d)
	return Bandits.attack_damage(d) if d.creature=="bandit" else float(Skeletons.profile(d).damage) if Skeletons.modular(d) else float(EnemyKind.profile(d.creature).get("damage",28. if d.elite else 16.))

func bandit_light_item(d:Devil)->String:
	return Bandits.light_item(d) if d.creature=="bandit" else ""

func _intercept_extended_guard(d:Devil,previous:float,wind:float)->bool:
	var hit:=preload("res://basilisk_guard.gd").interception(self,d,previous,wind)
	if not hit.is_finite():return false
	if d.creature!="bear":d.cooldown=float(EnemyKind.combat_profile(d).cooldown)
	_receive(d,hit)
	return true

func _receive(d: Devil, guard_hit:=Vector2.INF) -> void:
	# From takeoff through the last airborne tick, even a raised guard
	# cannot consume stamina/condition or transmit a physical hit.
	if dodge>0.:return
	if BeeSwarm.untouchable(d) and (BeeSwarm.dispersing(d) or d.mode=="dead" or inventory.body.head=="beekeeper_hat"):return
	var raw_damage:float=_enemy_attack_damage(d)
	if invulnerable > 0 and not guard:
		return
	var toward := (d.pos-player).normalized()
	if (guard_hit.is_finite() and guard and (inventory.can_guard() or inventory.has_weak_guard())) or _contact_distance(toward,d.radius)>0.:
		var weak: bool = inventory.has_weak_guard()
		var perfect := not weak and guard_age <= 0.22
		var shield_item: String = inventory.shield_item()
		var wooden := inventory.shield_type(shield_item)=="wooden_shield"
		# Capture this reticle before wear can destroy the equipped shield.
		var impact_runs := guard_runs()
		if not weak:
			# Same block/parry costs as iron on a smaller wooden pool; don't
			# multiply the temporary cost by the separate permanent wear rate.
			barrier = maxf(0.,minf(barrier,guard_capacity(shield_item))-(8. if perfect else 34.))
			inventory.wear_shield(shield_item,perfect)
			repair_wait = WOOD_REPAIR_DELAY if wooden else REPAIR_DELAY
		_capture_creature_recoil(d)
		d.mode = "stagger"
		d.timer = 1.05 if perfect else 0.36
		d.stagger_time = d.timer
		d.velocity = toward*(162 if perfect else 92)
		impulse = -toward*(55. if perfect else 128.)
		parry = 1 if perfect else 0.4
		_guard_sound(shield_item)
		_sfx("leather" if wooden else "buckle",-13.,.84)
		if perfect:_sfx("chime",-15.)
		if weak or barrier <= 0 or not inventory.can_guard():
			shield_lock = WOOD_SHIELD_LOCK if wooden else SHIELD_LOCK
			guard_age = 0.
			if not weak:
				repair_wait = .6 if wooden else 1.
			broken = .45
			guard = false
		var to_local := PI*.5-direction.angle()
		var target := toward.rotated(to_local)*65.
		var impact := guard_hit if guard_hit.is_finite() else Vector2.ZERO
		if not guard_hit.is_finite():
			for run in impact_runs:
				var point := target.clamp(run.position,run.end)
				if point.distance_squared_to(target)<impact.distance_squared_to(target):
					impact=point
		painting.impact_sparks(player_combat_foot()-CHEST+impact.rotated(-to_local),toward,19)
		# A weapon + held light can deflect one blow without a shield,
		# but only absorbs 75% of its raw force. The remaining quarter
		# passes through the ordinary armor/damage path; no shield wears.
		if weak:
			_apply_hit_damage(raw_damage*.25,toward,d)
		return
	if invulnerable>0.:return
	impulse=-toward*(276. if not d.dragon and not d.cantor else 182.)
	# Capture intact coverage before this bite can wear or break armor.
	# Real shield blocks, weak deflections, invulnerability and God Mode
	# all return before introducing venom. No random draw for other foes.
	var venom:=false
	if not god_mode() and d.creature in PoisonStatus.VENOMOUS:
		venom=PoisonStatus.bite_succeeds(d.creature,inventory,randf())
	_apply_hit_damage(raw_damage,toward,d)
	if venom and hp>0:poison_player()

func _apply_hit_damage(raw_damage:float,toward:Vector2,d:Devil)->void:
	if dodge>0.:return
	if BeeSwarm.untouchable(d) and (BeeSwarm.dispersing(d) or d.mode=="dead" or inventory.body.head=="beekeeper_hat"):return
	# A landed hit cannot be evaded by completing an equipment swap on
	# this frame. Cancel before applying damage/wear to the current gear.
	_cancel_quick_loadout()
	var protection:float=inventory.damage_multiplier()
	inventory.wear_armor(raw_damage)
	if god_mode():return
	# An ordinary landed hit interrupts the grounded bash; keep its knockback.
	_cancel_bash()
	hp = maxi(0,hp-_mounted_hp_damage(raw_damage * protection))
	_sfx("gasp",-11.,.84)
	_sfx("blunt",-12.)
	painting.bleed(player,1.-hp/100.,true)
	invulnerable = 0.62
	injury = 1
	freeze = .07 if d.dragon or d.cantor else 0.
	painting.burst(player-Vector2(0,25),-toward,false)
	if hp == 0:
		BurnStatus.clear(self)
		PoisonStatus.clear(self)
		phase = Phase.DEAD
		phase_time = 0
