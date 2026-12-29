extends RefCounted
## The Chieftain's dedicated authored combat choreography. All distances
## are game-world units at the native two-unit texel pitch. Motion uses
## the same physical body sweep and damage/guard paths as ordinary foes.
const Facing=preload("res://enemy_facing.gd")
const Sweep=preload("res://canid_tactics.gd")
const Death=preload("res://death_presentation.gd")
const CONTACT_PHASE:=.60 # authored Smash/Stab native frame 6 of 10
const DASH_PHASE:=.75 # authored Dash frame 6 of 8, planted recovery
const STALK_DISTANCE:=215.
const STALK_SPEED:=46.
const STALK_GAP:=108.
const APPROACH_SPEED:=82.
const SHIELD:="wooden_shield"
const DASH_COOLDOWN:=3.4
const GUARD_STAGGER:=.22
const GUARD_GAP:=.39
const ATLAS_PATH:="res://art/dog_chieftain_turn.tres"
static var _atlas:Resource
# Wind (to contact) and recovery are deliberately different clocks. The
# heavy blade is held up, accelerates in a short drive and settles low.
# Contact support is a finite forward capsule, not a circular AoE or body
# teleport. Its final reach and width follow the native authored blade.
const MOVES:={
	"smash":{"wind":.83,"recover":.83,"travel":44.,"launch":.37,"finish":.60,"reach":104.,"near":45.12,"side_near":26.,"side_tip":30.7,"width":18.,"damage":34.,"cooldown":.55,"trigger":145.},
	"stab":{"wind":.59,"recover":.69,"travel":58.,"launch":.34,"finish":.60,"reach":127.25,"near":59.25,"side_near":16.,"side_tip":16.,"width":7.,"damage":26.,"cooldown":.48,"trigger":180.},
	"dash":{"wind":.37,"recover":.40,"travel":-76.,"launch":.16,"finish":.73,"damage":0.,"cooldown":.42}
}

static func attack_profile(move:String)->Dictionary:
	return MOVES.get(move,MOVES.smash)

static func action_phase(move:String,mode:String,timer:float)->float:
	var p:=attack_profile(move)
	var cut:=DASH_PHASE if move=="dash" else CONTACT_PHASE
	if mode=="wind":return clampf((1.-timer/float(p.wind))*cut,0.,cut)
	return clampf(lerpf(cut,1.,1.-timer/float(p.recover)),cut,.999999)

# Motion is a cumulative signed displacement, independent of fixed tick,
# rate tuning or render FPS. Apply only the newly crossed interval once.
static func _travel(move:String,phase:float)->float:
	var p:=attack_profile(move)
	return float(p.travel)*smoothstep(float(p.launch),float(p.finish),phase)

# Detached Studio/Test use the same timeline and cumulative drive; no
# synthetic attack animation timing or invented root-motion distances.
static func preview_duration(clip:String)->float:
	var name:=clip.to_lower()
	if name in MOVES:return float(MOVES[name].wind)+float(MOVES[name].recover)
	match name:
		"walk","stalk","guard":return 1.15
		"recoil":return .48
		"fall":return Death.animation("dog_chieftain")
		_:return 1.8

static func preview_phase(clip:String,elapsed:float)->float:
	var name:=clip.to_lower()
	if name in MOVES:
		var p:Dictionary=MOVES[name]
		return action_phase(name,"wind",float(p.wind)-elapsed) if elapsed<float(p.wind) else action_phase(name,"recover",float(p.wind)+float(p.recover)-elapsed)
	return clampf(elapsed/preview_duration(clip),0.,.999999)

static func preview_age(clip:String,phase:float)->float:
	var name:=clip.to_lower()
	var p:=clampf(phase,0.,1.)
	if name in MOVES:
		var attack:Dictionary=MOVES[name]
		var cut:=DASH_PHASE if name=="dash" else CONTACT_PHASE
		return p/cut*float(attack.wind) if p<=cut else float(attack.wind)+(p-cut)/(1.-cut)*float(attack.recover)
	return p*preview_duration(clip)

static func preview_step(clip:String,elapsed:float)->float:
	var name:=clip.to_lower()
	return _travel(name,preview_phase(clip,elapsed)) if name in MOVES else 0.

static func _facing(d)->Vector2:
	var axis:Vector2=d.tactic_facing if d.tactic_facing.length_squared()>.01 else Vector2(d.facing,0.)
	if d.mode in ["wind","recover"] and d.strike.length_squared()>.01:axis=d.strike
	elif d.mode in ["stagger","dead"] and d.recoil_facing.length_squared()>.01:axis=d.recoil_facing
	if axis.length_squared()<.01:axis=Vector2.RIGHT
	return Facing.presented(d,axis).normalized()

static func visual(d,clock:float)->Dictionary:
	var clip:="Idle"
	var phase:=fposmod(clock/1.8,1.)
	var axis:=_facing(d)
	match d.mode:
		"dead":
			clip="Fall"
			phase=Death.phase("dog_chieftain",d.timer)
		"stagger":
			clip="Recoil"
			phase=1.-d.timer/maxf(.001,d.stagger_time)
		"wind","recover":
			clip=d.chief_move.capitalize() if d.chief_move in MOVES else "Smash"
			phase=action_phase(d.chief_move,d.mode,d.timer)
		"walk","idle":
			if d.tactic=="chief_stalk" and d.chief_shield>0. and d.chief_guard_wait<=.001 and d.hit_stun<=.001:
				clip="Stalk"
				phase=fposmod(d.stride,1.)
			elif d.mode=="walk":
				clip="Walk"
				phase=fposmod(d.stride,1.)
	return {"clip":clip,"phase":clampf(phase,0.,.999999),"facing":axis}

static func damage(d)->float:
	return float(attack_profile(d.chief_move).damage)

static func guarding(d)->bool:
	return d.mode in ["idle","walk"] and d.tactic=="chief_stalk" and d.chief_shield>.001 and d.chief_guard_wait<=.001 and d.hit_stun<=.001

# Shared player/companion/projectile contact has already proved that a
# visible actor pixel was reached. Only the exact presented front shield
# geometry can arrest that hit. Flanking, telegraph/recovery and a depleted
# shield are genuine openings. Blocking briefly recoils, never loops an
# invulnerable idle guard.
static func incoming(game,d,raw:float,origin:Vector2)->Dictionary:
	var toward:Vector2=d.pos.direction_to(origin)
	var face:=_facing(d)
	if guarding(d) and toward.dot(face)>.40 and game._guard_ray_distance(toward,11.,face,SHIELD)>0.:
		game._guard_sound(SHIELD)
		d.chief_shield=maxf(0.,d.chief_shield-.085)
		d.chief_guard_wait=GUARD_GAP
		d.mode="stagger"
		d.timer=GUARD_STAGGER
		d.stagger_time=d.timer
		d.hit_stun=maxf(d.hit_stun,GUARD_STAGGER)
		d.recoil_facing=face
		d.velocity=-toward*42.
		return {"damage":0.,"blocked":true}
	return {"damage":raw,"blocked":false}

static func _axis(direction:Vector2)->Vector2:
	return Vector2.from_angle(float(Facing.heading(direction))*TAU/8.) if direction.length_squared()>.01 else Vector2.RIGHT

static func _valid_retreat(game,d,face:Vector2)->bool:
	var end:Vector2=d.pos-face*absf(float(MOVES.dash.travel))
	return game.dungeon_bounds.grow(-d.radius).has_point(end) and game._actor_position_clear(end,d.radius) and game._clear_path(d.pos,end,maxf(0.,d.radius-.5))

static func _commit(d,move:String,face:Vector2)->void:
	d.chief_move=move
	d.chief_active_hit=false
	d.chief_serial+=1
	d.mode="wind"
	d.timer=float(attack_profile(move).wind)
	d.strike=face
	d.tactic_facing=face
	d.tactic=""
	d.velocity=Vector2.ZERO
	d.landing_slide=Vector2.ZERO
	d.landing_time=0.
	d.landing_phase=-1.
	if move=="dash":d.chief_dash_cooldown=DASH_COOLDOWN
	Facing.adopt(d,face)

# The blunt descent is wide and short; the thrust is longer and narrow.
# Ground support must face the actual discrete atlas weapon. Test the
# finite segment against the physical opposing body and real terrain.
static func _support_at(origin:Vector2,axis:Vector2,move:String,target:Vector2,target_radius:float)->bool:
	if move not in ["smash","stab"]:return false
	var p:=attack_profile(move)
	if (target-origin).dot(axis)<=0.:return false
	# The anatomical right is the screen-plane perpendicular to heading.
	# Use the actual frame-six ground projection of the native polearm
	# rather than inventing a symmetric centre-line sweep.
	var side:=axis.orthogonal()
	var from:=origin+axis*float(p.near)+side*float(p.side_near)
	var end:=origin+axis*float(p.reach)+side*float(p.side_tip)
	return target.distance_squared_to(Geometry2D.get_closest_point_to_segment(target,from,end))<=pow(float(p.width)+target_radius,2.)

static func contact_at(d,target:Vector2,target_radius:=11.)->bool:
	return _support_at(d.pos,d.strike,d.chief_move,target,target_radius)

static func _likely_hit(d,face:Vector2,move:String,target:Vector2)->bool:
	# Only commit a plausible attack against the CURRENT target position;
	# it is still free to move away after the windup starts. A target near
	# a directional-sector seam cannot trap the boss in repeated whiffs.
	var p:=attack_profile(move)
	var gap:Vector2=target-d.pos
	var travel:=minf(float(p.travel),maxf(0.,gap.dot(face)-d.radius-11.))
	return gap.length()<=float(p.trigger) and _support_at(d.pos+face*travel,face,move,target,11.)

# A raised reticle may meet the polearm before the body is reached. Use
# the actual run envelope and ordinary guard response for wear/parry.
# Exact authored weapon tip and grip screen offsets. These are native
# offsets from the per-cell ground pivot (including height projection).
# Only inspect the active frame's distal steel, never the whole sprite.
static func weapon_segment(d)->PackedVector2Array:
	if d.chief_move not in ["smash","stab"]:return PackedVector2Array()
	if _atlas==null and ResourceLoader.exists(ATLAS_PATH):_atlas=load(ATLAS_PATH)
	if _atlas==null or not _atlas.has_meta("weapon_tips") or not _atlas.has_meta("grips"):return PackedVector2Array()
	var clips:Dictionary=_atlas.get_meta("clips")
	var index: int=(int(clips[d.chief_move.capitalize()].x)+6)*8+Facing.heading(d.strike)
	var tips:PackedVector2Array=_atlas.get_meta("weapon_tips")
	var grips:PackedVector2Array=_atlas.get_meta("grips")
	if index<0 or index>=tips.size() or index>=grips.size():return PackedVector2Array()
	var origin:Vector2=d.pos.snapped(Vector2(2,2))
	var tip:=origin+tips[index]*2.
	var grip:=origin+grips[index]*2.
	return PackedVector2Array([grip.lerp(tip,.55 if d.chief_move=="smash" else .65),tip])

static func _guard_contact(game,d)->Vector2:
	if d.ally_target!=null or not game.guard or not (game.inventory.can_guard() or game.inventory.has_weak_guard()):return Vector2.INF
	var ray:Vector2=game.player.direction_to(d.pos)
	if ray.dot(game.direction)<=0. or d.strike.dot(-ray)<=.45 or not game._clear_path(d.pos,game.player):return Vector2.INF
	var profile:=attack_profile(d.chief_move)
	if d.pos.distance_to(game.player)>float(profile.reach)+80.:return Vector2.INF
	var segment:=weapon_segment(d)
	if not segment.is_empty():
		var anchor:Vector2=game.player_combat_foot()-game.CHEST
		var rotation:float=PI*.5-game.direction.angle()
		var runs:Array[Rect2]=game.guard_runs()
		var samples:=maxi(1,ceili(segment[0].distance_to(segment[1])/2.))
		var thickness:=7. if d.chief_move=="smash" else 4.
		for i in samples+1:
			var local:Vector2=(segment[0].lerp(segment[1],float(i)/samples)-anchor).rotated(rotation)
			if local.y<=0.:continue
			for run:Rect2 in runs:
				var hit:=local.clamp(run.position,run.end)
				if hit.distance_squared_to(local)<=thickness*thickness:return hit
		return Vector2.INF
	# The standalone source-only simulation may precede importing the
	# authored atlas. A genuine ordinary reticle contact remains valid.
	var reach:float=game._contact_distance(ray,0.)
	if reach<=0.:return Vector2.INF
	var point:Vector2=game.player+ray*reach
	if not contact_at(d,point,0.) or not game._clear_path(d.pos,point):return Vector2.INF
	var local:Vector2=(point-game.player).rotated(PI*.5-game.direction.angle())
	var closest:=Vector2.INF
	var distance:=INF
	for run:Rect2 in game.guard_runs():
		var hit:=local.clamp(run.position,run.end)
		if hit.distance_squared_to(local)<distance:closest=hit;distance=hit.distance_squared_to(local)
	return closest

static func _impact(game,d,target:Vector2)->void:
	if d.chief_active_hit:return
	d.chief_active_hit=true # consume on strike, whiff, dodge or parry
	if d.chief_move=="dash":return
	if d.chief_move=="smash":game._sfx("quake",-18.,1.16)
	var guard_hit:=_guard_contact(game,d)
	if guard_hit.is_finite():
		game._receive_enemy_target(d,guard_hit)
		return
	if contact_at(d,target) and game._clear_path(d.pos,target):game._receive_enemy_target(d)

# Use the common timer/impulse update in Abbey, but never its ordinary
# animal windup or pursuit decision for this boss.
static func advance(game,d,dt:float,target:Vector2,previous_timer:float)->void:
	d.chief_guard_wait=maxf(0.,d.chief_guard_wait-dt)
	d.chief_dash_cooldown=maxf(0.,d.chief_dash_cooldown-dt)
	var before:Vector2=d.pos
	var gap:Vector2=target-d.pos
	var distance:=gap.length()
	var face:=_axis(gap)
	if d.mode=="wind":
		var prev:=action_phase(d.chief_move,"wind",previous_timer)
		var next:=action_phase(d.chief_move,"wind",d.timer)
		var drive:=_travel(d.chief_move,next)-_travel(d.chief_move,prev)
		# Collision includes player, committed ally, walls, props, other
		# living bodies. No travel credit is carried across a blocked step.
		game._advance_enemy_walk(d,dt,Vector2.ZERO)
		if absf(drive)>.0001:Sweep.sweep_body(game,d,d.strike*drive)
		if d.timer<=.000001:
			var p:=attack_profile(d.chief_move)
			d.mode="recover"
			d.timer=float(p.recover)
			d.cooldown=float(p.recover)+float(p.cooldown)
			d.chief_guard_wait=maxf(d.chief_guard_wait,float(p.recover))
			_impact(game,d,target)
	elif d.mode in ["recover","stagger"]:
		game._advance_enemy_walk(d,dt,Vector2.ZERO)
		if d.timer<=.000001:
			d.mode="idle"
			d.tactic=""
	elif d.hit_stun>0.:
		d.mode="idle"
		d.tactic=""
		game._advance_enemy_walk(d,dt,Vector2.ZERO)
	else:
		var direct:bool=game._clear_path(d.pos,target)
		var attack:=""
		if direct and d.cooldown<=.001 and distance<=float(MOVES.stab.trigger):
			# Every third commitment may create a genuine retreat opening
			# when crowded. Otherwise alternate heavy and thrust; at long
			# range lead with the longer weapon. Never simply chain dashes.
			if distance<90. and d.chief_dash_cooldown<=.001 and d.chief_serial%3==2 and _valid_retreat(game,d,face):attack="dash"
			else:
				var prefer_stab:bool=distance>float(MOVES.smash.trigger) or d.chief_serial%2==1
				var first:="stab" if prefer_stab else "smash"
				var second:="smash" if prefer_stab else "stab"
				if _likely_hit(d,face,first,target):attack=first
				elif _likely_hit(d,face,second,target):attack=second
		if not attack.is_empty():
			_commit(d,attack,face)
			game._advance_enemy_walk(d,dt,Vector2.ZERO)
		else:
			var toward:Vector2=gap.normalized()
			var stalk:bool=distance<=STALK_DISTANCE and d.chief_shield>0. and d.chief_guard_wait<=.001
			var walk:=Vector2.ZERO
			d.tactic="chief_stalk" if stalk else ""
			if direct and distance<=STALK_GAP:
				# Circle toward a new polearm angle even after losing the
				# shield. A player standing inside the weapon's near radius
				# must not permanently pin an unguarded boss into idle.
				var side:=toward.orthogonal()*(1. if d.chief_serial%2==0 else -1.)
				var back:=.24 if stalk else .62
				var steer:Vector2=(side-toward*back).normalized()
				if not game._actor_position_clear(d.pos+steer*10.,d.radius) or not game._clear_path(d.pos,d.pos+steer*10.,d.radius-.5):steer=(-side-toward*back).normalized()
				if game._actor_position_clear(d.pos+steer*10.,d.radius) and game._clear_path(d.pos,d.pos+steer*10.,d.radius-.5):walk=steer*(STALK_SPEED if stalk else APPROACH_SPEED*.72)
			elif distance>STALK_GAP or not direct:
				walk=game._approach(d,target)*(STALK_SPEED if stalk else APPROACH_SPEED)
			d.tactic_facing=toward if direct and (stalk or distance<=STALK_GAP) else walk.normalized() if walk.length_squared()>.01 else toward
			d.mode="walk" if walk.length_squared()>.01 else "idle"
			var speed:float=game.settings.enemy_speed
			var started:Vector2=game._advance_enemy_walk(d,dt,walk*speed)
			d.stride=fposmod(d.stride+started.distance_to(d.pos)/(56. if stalk else 84.),1.)
	game._separate_enemy_body(d)
	game._enemy_bleed_move(d,before)
