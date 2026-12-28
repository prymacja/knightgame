extends RefCounted
## Per-stage follower actors. Records are the sole persisted data; native
## rigs, paths, poses and enemy commitments live only on the active floor.
const Rig=preload("res://wardrobe.gd")
const VisibleRig=preload("res://expedition/follower_visual_rig.gd")
const ContactRig=preload("res://expedition/follower_contact_rig.gd")
const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Dog=preload("res://expedition/dog_follower_rig.gd")
const Kind=preload("res://enemy_kind.gd")
const Canid=preload("res://canid_tactics.gd")
const GroundDust=preload("res://ground_dust.gd")
const Gear=preload("res://equipment_data.gd")
const Blade=preload("res://blade.gd")
const HorseDrive=preload("res://horse_drive.gd")
const Burn=preload("res://burn_status.gd")
const DeathPose=preload("res://death_presentation.gd")
const MAX_FOLLOWERS:=8
const RADIUS:=11.
const LEASH:=170.
const CONTACT_TIME:=.53
class Actor:
	var record:Dictionary
	var index:int
	var pos:=Vector2.ZERO
	var facing:=Vector2.RIGHT
	var moving:=false
	var waiting:=false
	var walk_time:=0.
	var repath:=0.
	var waypoint:=Vector2.ZERO
	var goal:=Vector2.INF
	var target
	var attack_time:=-1.
	var dog_leap:=false
	var dog_leap_ready:=true
	var dog_leap_speed:=0.
	var dog_landing_slide:=Vector2.ZERO
	var recovery:=0.
	var death_remaining:=0.
	var hit:Dictionary={}
	var burn_remaining:=0.
	var burn_tick:=1.
	var hp:float:
		get:return float(record.get("hp",0.))
	var hit_stun:=0.
	var invulnerable:=0.
	var velocity:=Vector2.ZERO
	var rig
	var clip:="Idle"
	var frame:=0
	var weapon:="sword"
	var camp_position:=Vector2.INF
	var camp_rig=null
	var pose_signature:Array=[]
	var displayed_signature:Array=[]
	var trail_texture:ImageTexture
	var trail_frame:=-1
	var trail_signature:Array=[]
	func alive()->bool:
		return float(record.get("hp",0.))>0.
	func combat()->bool:
		return bool(record.get("combat",false))
	func dog()->bool:
		return record.get("body","")=="dog" and record.get("role","")=="dog"
var game
var actors:Array[Actor]=[]
var entry:=Vector2.ZERO
var initialized:=false
var contact:=ContactRig.new()
# Speculation is restricted to committed attacks, at most one exact
# future contact frame per quiet tick. No floor-entry or idle builds.
var prewarm_enabled:=true
var prewarm_builds:=0
var prewarm_usec:=0
const PREWARM_BUDGET_USEC:=2000

# Actor targets and hit keys own strong RefCounted references. Enemies
# also own their committed ally target, so releasing the stage array alone
# can leak both actors and their complete native rigs.
func release_combat_links()->void:
	for a in actors:
		a.target=null
		a.hit.clear()

func configure(host,records:Array,start:Vector2)->void:
	release_combat_links()
	game=host
	entry=start
	actors.clear()
	initialized=false
	for i in mini(records.size(),MAX_FOLLOWERS):
		var raw:Dictionary=records[i]
		var a:=Actor.new()
		a.record=raw
		Burn.restore(a,raw.get("burn_remaining",0.),raw.get("burn_tick",1.))
		a.index=i
		# Offset the eight independent walking phases and initial path queries.
		a.walk_time=fposmod(float(i)*2.37,8.)
		a.repath=float(i)*.047
		a.recovery=float(i)*.045
		a.waiting=not a.combat()
		a.pos=start
		# Historical dead roster entries are still identity records, but
		# the actual corpse belongs to its original floor; do not construct
		# an unused full visual rig on every subsequent stage load.
		if not a.alive():
			actors.append(a)
			continue
		_ensure_actor_rig(a)
		actors.append(a)

func _ensure_actor_rig(a:Actor)->void:
	if a.rig!=null:return
	match str(a.record.get("body","male")):
		"female": a.rig=Female.new()
		"elder","elderly": a.rig=Elder.new()
		"dog":a.rig=Dog.new();a.weapon="dog_bite"
		_: a.rig=VisibleRig.new()
	a.rig.look.merge(a.record.get("look",{}),true)
	if a.rig is Rig:
		a.rig.lantern_mounted=false
		a.rig.lantern_lit=false
		if a.combat():
			var right:String=a.rig.look.get("right_arm","")
			var left:String=a.rig.look.get("left_arm","")
			a.weapon=right if right in Gear.WEAPON_HANDS else left
			if a.weapon not in ["sword","spear","mace","halberd","battle_axe"]:
				a.weapon="sword"
				a.rig.look.right_arm="sword"
				if a.rig.look.left_arm in Gear.WEAPON_HANDS: a.rig.look.left_arm=""
		else:
			a.rig.look.right_arm=""
			a.rig.look.left_arm=""
func initialize()->void:
	if initialized: return
	initialized=true
	var placed:Array[Vector2]=[game.player]
	for a in actors:
		var root:Vector2=game.player if a.combat() else entry
		a.pos=_safe_place(root,a.index,placed)
		a.waypoint=a.pos
		placed.append(a.pos)
		if a.alive():_pose(a,"Idle",0,a.facing)
func _safe_place(center:Vector2,index:int,placed:Array[Vector2])->Vector2:
	var mounted:bool=game.player_mounted()
	var angle:float=game.mount_heading().angle()+PI if mounted else 0.
	var rings:Array=[74.,90.,110.,132.,154.] if mounted else [42.,54.,68.,82.,98.,116.,132.]
	for radius in rings:
		for i in 16:
			var p:Vector2=center+Vector2.from_angle(angle+(i+index*3)*TAU/16.)*radius
			if not game._actor_position_clear(p,RADIUS) or not game._clear_path(center,p): continue
			if placed.any(func(q):return p.distance_to(q)<34.): continue
			if mounted and not HorseDrive.follower_clear(p,game.player,game.mount_heading()):continue
			return p
	if mounted:
		# An old encounter may load with a rotated mount near scenery. Search
		# a larger ring instead of falling back under its muzzle.
		for radius:float in [176.,198.,220.]:
			for i in 16:
				var p:Vector2=game._resolve(game.player+Vector2.from_angle(angle+(i+index*3)*TAU/16.)*radius,RADIUS)
				if HorseDrive.follower_clear(p,game.player,game.mount_heading()) and not placed.any(func(q):return p.distance_to(q)<34.):return p
	return game._resolve(center+Vector2.from_angle(index*TAU/8.)*30.,RADIUS)
func _alive_enemies()->Array:
	return game.enemies.filter(func(e):return e.hp>0. and not e.incidental_wildlife and e.flight_state!="spared" and e.mode not in ["beg","helpless"])
func _combat_target(a:Actor)->Variant:
	var best=null
	var score:=INF
	for d in game.enemies:
		if d.hp<=0. or d.flight_state=="spared" or d.mode in ["beg","helpless"] or d.incidental_wildlife or d.creature=="bee_swarm" or (a.dog() and Kind.loose_swarm(d.creature)) or d.pos.distance_to(game.player)>LEASH+50. or d.pos.distance_to(a.pos)>LEASH: continue
		var distance:float=d.pos.distance_to(a.pos)
		var clear:bool=game._clear_path(a.pos,d.pos)
		var rank:=distance+(0. if clear else 48.)
		if rank<score:
			score=rank
			best=d
	return best
func find_actor(id:String)->Variant:
	for a in actors:
		if a.record.get("id","")==id:return a
	return null
func target_for_enemy(d,max_distance:=180.)->Variant:
	if actors.is_empty():return null
	# Player normally wins. Only nearby visible living combat followers
	# can pull an idle enemy; noncombat followers are never a target.
	var chosen=null
	var distance:float=d.pos.distance_to(game.player) if game._clear_path(d.pos,game.player) else INF
	for a in actors:
		if not a.alive() or not a.combat() or a.waiting: continue
		var gap:float=d.pos.distance_to(a.pos)
		if gap>max_distance or gap+8.>=distance or not game._clear_path(d.pos,a.pos):continue
		chosen=a
		distance=gap
	return chosen
func receive(d,a:Actor)->void:
	if a==null or not a.alive() or not a.combat() or a.invulnerable>0.:return
	if d.creature=="bee_swarm" and (d.mode in ["disperse","dead"] or a.rig.look.get("head","")=="beekeeper_hat"):return
	var raw:float=game._enemy_attack_damage(d)
	var armor:=str(a.rig.look.get("chest",""))
	var reduction:float=Gear.ITEMS.get(armor,{}).get("protection",0.)
	for key in ["padding_layer","mail_layer","head","coif_layer"]:
		var id:String=a.rig.look.get(key,"")
		if id!=armor: reduction+=float(Gear.ITEMS.get(id,{}).get("protection",0.))
	a.record.hp=maxf(0.,float(a.record.hp)-maxf(1.,raw*maxf(.25,1.-reduction)))
	a.invulnerable=.62
	game._sfx("bark" if a.dog() else "gasp",-16.-minf(24.,game.player.distance_to(a.pos)*.08),.86 if a.dog() else 1.)
	a.hit_stun=.28
	a.velocity=d.pos.direction_to(a.pos)*120.
	a.attack_time=-1.
	a.dog_leap_speed=0.
	a.dog_landing_slide=Vector2.ZERO
	a.recovery=.32
	a.target=null
	game.painting.bleed(a.pos,1.,true)
	game.painting.burst(a.pos-Vector2(0,12 if a.dog() else 22),d.pos.direction_to(a.pos),false)
	if not a.alive():_begin_death(a)
func _dog_profile(a:Actor,leap:bool)->Dictionary:
	return Kind.canine_attack_profile(Dog.variant(a.rig.look),leap)

func _dog_start(a:Actor,d)->bool:
	var distance:float=a.pos.distance_to(d.pos)
	var ordinary:=_dog_profile(a,false)
	var extra:=maxf(0.,float(d.radius)-11.)
	if distance>float(ordinary.contact)+extra+12.:a.dog_leap_ready=true
	if a.recovery>0. or not game._clear_path(a.pos,d.pos):return false
	var leap:=a.dog_leap_ready and distance>float(d.radius)+10.+8.
	var profile:=_dog_profile(a,leap)
	var axis:Vector2=a.pos.direction_to(d.pos)
	if leap:
		var travel:=minf(float(profile.leap_distance),maxf(0.,distance-float(d.radius)-10.))
		var landing:Vector2=a.pos+axis*travel
		# Same full-body corridor condition as ordinary canine attacks.
		if travel<=0. or not game._actor_position_clear(landing,10.) or not game._clear_path(a.pos,landing,9.5):
			leap=false
			profile=ordinary
	if distance>float(profile.trigger if leap else profile.contact)+extra or axis.is_zero_approx():return false
	a.facing=axis
	a.dog_leap=leap
	a.dog_leap_speed=0.
	a.dog_landing_slide=Vector2.ZERO
	a.dog_leap_ready=false
	a.hit.clear()
	a.attack_time=0.
	a.trail_texture=null
	a.trail_frame=-1
	_pose(a,"Leap" if leap else "Strike",0,a.facing)
	game._sfx("snarl",-18.-minf(24.,game.player.distance_to(a.pos)*.08))
	return true

func _dog_phase(profile:Dictionary,elapsed:float,leap:bool)->float:
	var phase:float=Canid.CONTACT_PHASE if leap else float(profile.contact_phase)
	return clampf(elapsed/float(profile.wind)*phase,0.,phase) if elapsed<=float(profile.wind) else clampf(lerpf(phase,1.,(elapsed-float(profile.wind))/float(profile.recover)),phase,1.)

# Shared by airborne travel and grounded follow-through. Every microstep
# tests the actual dog-sized footprint and the mounted rider's capsule,
# not just the intended landing point or the enemy originally pursued.
func _dog_sweep(a:Actor,axis:Vector2,distance:float)->float:
	var origin:=a.pos
	if distance<=.0001:return 0.
	var count:=maxi(1,ceili(distance/Canid.SWEEP_STEP))
	for i in count:
		var p:Vector2=a.pos+axis*(distance/count)
		if not game._actor_position_clear(p,10.) or not game._clear_path(a.pos,p,9.5):break
		if p.distance_to(game.player)<21. or (game.player_mounted() and not HorseDrive.follower_clear(p,game.player,game.mount_heading())):break
		var blocked:=false
		for other in actors:
			if other!=a and other.alive() and p.distance_to(other.pos)<21.:blocked=true;break
		if blocked:break
		for enemy in game.enemies:
			if enemy.hp>0. and not Kind.loose_swarm(enemy.creature) and p.distance_to(enemy.pos)<10.+float(enemy.radius)-.01:blocked=true;break
		if blocked:break
		a.pos=p
	return maxf(0.,(a.pos-origin).dot(axis))

func _dog_leap_step(a:Actor,d,profile:Dictionary,before:float,after:float,dt:float)->void:
	var requested:=float(profile.leap_distance)*maxf(0.,Canid.flight_progress(after)-Canid.flight_progress(before))
	# Keep the committed heading even when the target dies or moves away.
	# An extant target still limits contact-plane travel; physical blockers
	# (including other actors) always take precedence.
	if d!=null and d.hp>0.:
		requested=minf(requested,maxf(0.,Vector2(d.pos-a.pos).dot(a.facing)-float(d.radius)-10.))
	var moved:=_dog_sweep(a,a.facing,requested)
	var flight_time:=dt
	if after>Canid.LAND_PHASE and before<Canid.LAND_PHASE:
		flight_time*=clampf((Canid.LAND_PHASE-before)/maxf(after-before,.00001),0.,1.)
	if before<Canid.LAND_PHASE:
		a.dog_leap_speed=maxf(maxf(0.,a.dog_leap_speed-flight_time*GroundDust.LEAP_MEMORY_DECEL),moved/maxf(flight_time,.00001))
	if before<Canid.LAND_PHASE and after>=Canid.LAND_PHASE:
		game.painting._dust_pair(a.pos,a.facing,5.8,.68,"landing")
		a.dog_landing_slide=a.facing*minf(GroundDust.SLIDE_CAP,a.dog_leap_speed*.26)
		a.dog_leap_speed=0.
	if after>=Canid.LAND_PHASE and a.dog_landing_slide.length_squared()>.01:
		var grounded:=dt if before>=Canid.LAND_PHASE else maxf(0.,dt-flight_time)
		var prior:=a.dog_landing_slide.length()
		var duration:=minf(grounded,prior/GroundDust.SLIDE_DECEL)
		var next:=maxf(0.,prior-GroundDust.SLIDE_DECEL*duration)
		var travel:=(prior+next)*.5*duration
		var axis:=a.dog_landing_slide.normalized()
		var slide:=_dog_sweep(a,axis,travel)
		a.dog_landing_slide=axis*next if slide>=travel-.01 else Vector2.ZERO

func _dog_attack(a:Actor,dt:float)->void:
	var profile:=_dog_profile(a,a.dog_leap)
	var before:=a.attack_time
	var elapsed:=minf(float(profile.wind)+float(profile.recover),before+dt)
	a.attack_time=elapsed
	var phase:=_dog_phase(profile,elapsed,a.dog_leap)
	var old_phase:=_dog_phase(profile,before,a.dog_leap)
	var target=a.target
	if a.dog_leap:_dog_leap_step(a,target,profile,old_phase,phase,elapsed-before)
	var clip:="Leap" if a.dog_leap else "Strike"
	var frames:int=a.rig.frame_count(clip)
	_pose(a,clip,clampi(floori(phase*frames),0,frames-1),a.facing)
	# Exactly one authored canine contact attempt at the wind/recovery
	# boundary. An evading, occluded or already dead target is a miss.
	if before<float(profile.wind) and elapsed>=float(profile.wind) and target!=null and target.hp>0. and game.enemies.has(target) and not a.hit.has(target) and not target.incidental_wildlife and target.flight_state!="spared" and target.mode not in ["beg","helpless"] and not Kind.loose_swarm(target.creature):
		var offset:Vector2=target.pos-a.pos
		var reach:float=float(profile.contact)+maxf(0.,float(target.radius)-11.)
		if offset.length()<=reach and a.facing.dot(offset.normalized())>float(profile.alignment) and game._clear_path(a.pos,target.pos):
			a.hit[target]=true
			game.painting.follower_contact_point=a.pos+a.facing*minf(22.,offset.length())-Vector2(0,12.)
			game.apply_follower_hit(target,a.pos,a.facing,"dog_bite",1)
	if elapsed>=float(profile.wind)+float(profile.recover):
		a.attack_time=-1.
		a.dog_leap_speed=0.
		a.dog_landing_slide=Vector2.ZERO
		a.recovery=maxf(.12,float(profile.cooldown)-float(profile.recover))
		a.target=null

func _reach(a:Actor,d)->float:
	return (65. if a.weapon=="halberd" else (60. if a.weapon=="spear" else (42. if a.weapon=="mace" else 45.)))+float(d.radius)*.65
func _formation(a:Actor)->Vector2:
	var mounted:bool=game.player_mounted()
	var turn:Vector2=game.mount_heading() if mounted else game.direction.normalized()
	if turn==Vector2.ZERO:turn=Vector2.RIGHT
	var side:Vector2=turn.orthogonal()*(1. if a.index%2==0 else -1.)
	var rank:=floori(float(a.index)/2.)
	var p:Vector2=game.player-turn*(41.+rank*19.+(HorseDrive.FOLLOWER_LEAD if mounted else 0.))+side*(28.+float(rank%2)*10.)
	if not game._clear_path(game.player,p,5.) or not game._actor_position_clear(p,RADIUS): return a.pos if mounted else game.player
	return p
func _route(a:Actor,goal:Vector2,dt:float)->Vector2:
	if a.pos.distance_to(goal)<4.: return Vector2.ZERO
	if game._clear_path(a.pos,goal,RADIUS):
		a.repath=0.
		return a.pos.direction_to(goal)
	a.repath-=dt
	if a.repath<=0. or a.pos.distance_to(a.waypoint)<6. or a.goal.distance_to(goal)>24.:
		a.repath=.38
		a.goal=goal
		var grid:AStarGrid2D=game.grids.get(13)
		if grid==null: return a.pos.direction_to(goal)
		var route:Array=Array(grid.get_point_path(game._cell(a.pos,grid),game._cell(goal,grid),true))
		a.waypoint=a.pos
		for point:Vector2 in route:
			if game._clear_path(a.pos,point,RADIUS-1.): a.waypoint=point
			else:
				if a.waypoint==a.pos: a.waypoint=point
				break
		if route.size()<2 and game._clear_path(a.pos,goal,0.):a.waypoint=goal
	return a.pos.direction_to(a.waypoint)
func _move(a:Actor,goal:Vector2,dt:float,speed:float)->void:
	var axis:=_route(a,goal,dt)
	var step:=axis*speed*dt
	for b in actors:
		if b==a or not b.alive():continue
		var gap:Vector2=a.pos-b.pos
		if gap.length()<29. and gap.length_squared()>.01:
			step+=gap.normalized()*maxf(0.,29.-gap.length())*dt*4.
	var mounted:bool=game.player_mounted()
	var hero_root:Vector2=HorseDrive.nearest_body_point(a.pos,game.player,game.mount_heading()) if mounted else game.player
	var hero_gap:Vector2=a.pos-hero_root
	var gap_limit:float=HorseDrive.FOLLOWER_GAP+3. if mounted else 25.
	if hero_gap.length()<gap_limit and hero_gap.length_squared()>.01:step+=hero_gap.normalized()*maxf(0.,gap_limit-hero_gap.length())*dt*5.
	a.velocity=a.velocity.move_toward(Vector2.ZERO,dt*550.)
	step+=a.velocity*dt
	var old:=a.pos
	# A resolved four-unit ground microstep cannot cross a partition or
	# carry follower contact through an obstacle, even at low framerates.
	var steps:=maxi(1,ceili(step.length()/4.))
	for k in steps:
		var target:Vector2=game._resolve_actor(a.pos,a.pos+step/steps,RADIUS)
		if game._clear_path(a.pos,target,RADIUS-1.) and (not mounted or HorseDrive.follower_clear(target,game.player,game.mount_heading())):a.pos=target
	a.moving=old.distance_squared_to(a.pos)>.06
	if a.moving:
		a.facing=old.direction_to(a.pos)
		a.walk_time+=dt*8.
func _pose(a:Actor,clip:String,frame:int,axis:Vector2)->void:
	a.clip=clip
	a.frame=frame
	var heading:=posmod(roundi(axis.angle()*8./TAU),8)
	var signature:=[clip,frame,heading,axis if clip=="Jab" else Vector2.ZERO]
	if signature==a.pose_signature:return
	a.pose_signature=signature
func prepare_visual(a:Actor)->void:
	if a.pose_signature.is_empty():_pose(a,"Idle",0,a.facing)
	if a.displayed_signature==a.pose_signature:return
	# Spread noncritical walking/idle texture updates over adjacent draw
	# frames. Active attack art is never deferred.
	if not a.displayed_signature.is_empty() and a.clip in ["Idle","Walk"] and (Engine.get_process_frames()+a.index)%2!=0:return
	a.displayed_signature=a.pose_signature.duplicate()
	a.rig.render(a.clip,a.frame,int(a.pose_signature[2]),game.clock,Vector2(a.pose_signature[3]) if a.clip=="Jab" else Vector2.from_angle(float(a.pose_signature[2])*TAU/8.),1.,true)
func _contact_at(a:Actor,frame:int)->void:
	var left:bool=a.rig.look.left_arm==a.weapon and a.rig.look.right_arm!=a.weapon
	var offhand:String=a.rig.look.right_arm if left else a.rig.look.left_arm
	contact.build(a.weapon,offhand,left,frame,a.facing)
	if a.trail_frame!=frame or a.trail_signature!=contact.last_contact:
		a.trail_frame=frame
		a.trail_signature=contact.last_contact
		# Immutable cached ribbon is safe to share between simultaneous
		# followers. No per-actor upload on each identical native frame.
		a.trail_texture=contact.contact_texture()
func _attack(a:Actor,dt:float)->void:
	var before:=a.attack_time
	a.attack_time+=dt
	var frame:=clampi(floori(a.attack_time/CONTACT_TIME*14.),0,13)
	var prev_frame:=clampi(floori(before/CONTACT_TIME*14.),0,13)
	if prev_frame<4 and frame>=4:
		game._sfx("heavy" if a.weapon in ["mace","halberd","battle_axe"] else "slash",-18.-minf(24.,game.player.distance_to(a.pos)*.08),.91)
		game._sfx("effort",-20.-minf(24.,game.player.distance_to(a.pos)*.08),.86)
	var clip:="Jab" if a.weapon=="spear" else "Across"
	# Process each crossed native frame so a skipped tick cannot tunnel.
	for f in range(maxi(4,prev_frame),mini(9,frame)+1):
		_pose(a,clip,f,a.facing)
		_contact_at(a,f)
		var targets:Array=game.enemies
		if a.weapon=="mace":
			targets=targets.duplicate()
			targets.sort_custom(func(x,y):return a.pos.distance_squared_to(x.pos)<a.pos.distance_squared_to(y.pos))
		for d in targets:
			if d.hp<=0. or d.flight_state=="spared" or d.mode in ["beg","helpless"] or d.incidental_wildlife or d.creature=="bee_swarm" or a.hit.has(d) or a.pos.distance_to(d.pos)>105. or not game._clear_path(a.pos,d.pos):continue
			var zone:int=game.painting.follower_hit_zone(contact,a.pos,d)
			if zone<=0:continue
			a.hit[d]=true
			game.apply_follower_hit(d,a.pos,a.facing,a.weapon,zone)
			if a.weapon=="mace":
				a.attack_time=CONTACT_TIME
				break
		if a.weapon=="mace" and not a.hit.is_empty():break
	if a.attack_time>=CONTACT_TIME:
		a.attack_time=-1.
		a.recovery=.32
		a.target=null
	else:
		_pose(a,clip,frame,a.facing)
func _warm_committed_contact()->void:
	if not prewarm_enabled or not contact.cache_enabled or contact.contact_cache.size()>=ContactRig.CONTACT_CACHE_LIMIT:return
	var best:Array=[]
	var deadline:=INF
	# Attack facing is already committed and remains unchanged until
	# recovery. Select the earliest missing future exact frame across
	# all eight knights; never predict arbitrary idle aim angles.
	for a in actors:
		if not a.alive() or not a.combat() or a.dog() or a.waiting or a.hit_stun>0. or a.attack_time<0.:continue
		var next_frame:=maxi(4,floori(a.attack_time/CONTACT_TIME*14.)+1)
		var left:bool=a.rig.look.left_arm==a.weapon and a.rig.look.right_arm!=a.weapon
		var offhand:String=a.rig.look.right_arm if left else a.rig.look.left_arm
		for frame in range(next_frame,10):
			var remaining:=float(frame)*CONTACT_TIME/14.-a.attack_time
			if remaining>=deadline or remaining>.16:break
			var key:=contact.signature_for(a.weapon,offhand,left,frame,a.facing)
			if contact.contact_cache.has(key):continue
			best=[a.weapon,offhand,left,frame,a.facing];deadline=remaining
			break
	if best.is_empty():return
	var started:=Time.get_ticks_usec()
	contact.build(best[0],best[1],best[2],best[3],best[4])
	contact.contact_texture()
	prewarm_usec+=Time.get_ticks_usec()-started
	prewarm_builds+=1

func _clear_mount_overlap(a:Actor)->void:
	if not game.player_mounted() or HorseDrive.follower_clear(a.pos,game.player,game.mount_heading()):return
	# The rider can push followers out of the hooves' path, even when a
	# noncombatant is waiting or a knight is holding a committed attack.
	var axis:Vector2=game.mount_heading()
	var root:Vector2=HorseDrive.nearest_body_point(a.pos,game.player,axis)
	var offset:Vector2=a.pos-root
	if offset.length_squared()<.01:offset=axis.orthogonal()*(1. if a.index%2==0 else -1.)
	var best:Vector2=Vector2.INF
	var best_dist:=INF
	for turn in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.,PI]:
		var p:Vector2=game._resolve(root+offset.normalized().rotated(turn)*(HorseDrive.FOLLOWER_GAP+1.),RADIUS)
		if not HorseDrive.follower_clear(p,game.player,axis) or not game._clear_path(a.pos,p,RADIUS-1.):continue
		if actors.any(func(b):return a!=b and b.alive() and p.distance_to(b.pos)<25.):continue
		var distance:float=a.pos.distance_squared_to(p)
		if distance<best_dist:best=p;best_dist=distance
	if best==Vector2.INF:
		var placed:Array[Vector2]=[game.player]
		for other in actors:
			if other!=a and other.alive():placed.append(other.pos)
		best=_safe_place(game.player,a.index,placed)
	if best!=Vector2.INF:a.pos=best

func ignite(a:Actor)->void:
	if a.alive():Burn.ignite(a)

func _begin_death(a:Actor)->void:
	_ensure_actor_rig(a)
	if game.has_method("remember_fallen_follower"):game.remember_fallen_follower(a)
	a.death_remaining=DeathPose.duration("dog" if a.dog() else "human")
	a.velocity=Vector2.ZERO
	a.attack_time=-1.
	a.dog_landing_slide=Vector2.ZERO
	a.target=null
	a.moving=false
	Burn.clear(a)
	_pose(a,"Fall",0,a.facing)

func _tick_death(a:Actor,dt:float)->void:
	if a.death_remaining<=0.:return
	a.death_remaining=maxf(0.,a.death_remaining-dt)
	var frame:=clampi(floori(DeathPose.phase("dog",a.death_remaining)*a.rig.frame_count("Fall")),0,a.rig.frame_count("Fall")-1) if a.dog() else DeathPose.human_frame(DeathPose.elapsed("human",a.death_remaining))
	_pose(a,"Fall",frame,a.facing)

func advance_deaths(dt:float)->void:
	for a in actors:
		if not a.alive():_tick_death(a,dt)

func advance(dt:float)->void:
	if not initialized:initialize()
	if actors.is_empty():return
	var started:=Time.get_ticks_usec()
	var real_misses:=contact.cache_misses
	var calm:bool=game.is_calm()
	for a in actors:
		if not a.alive():
			_tick_death(a,dt)
			continue
		_ensure_actor_rig(a)
		var pulses:=Burn.advance(a,dt)
		if pulses>0:
			a.record.hp=maxf(0.,a.hp-float(pulses*Burn.PLAYER_DAMAGE))
			if not a.alive():_begin_death(a);continue
		_clear_mount_overlap(a)
		a.invulnerable=maxf(0.,a.invulnerable-dt)
		a.hit_stun=maxf(0.,a.hit_stun-dt)
		a.recovery=maxf(0.,a.recovery-dt)
		a.moving=false
		if a.waiting:
			if not calm:
				_pose(a,"Idle",0,a.facing)
				continue
			a.waiting=false
		if a.hit_stun>0.:
			_move(a,a.pos,dt,0.)
			_pose(a,"Recoil" if a.dog() else "Idle",clampi(floori((.28-a.hit_stun)/.28*4.),0,3) if a.dog() else 0,a.facing)
			continue
		if a.attack_time>=0.:
			if a.dog():_dog_attack(a,dt)
			else:_attack(a,dt)
			continue
		if a.combat() and a.pos.distance_to(game.player)<LEASH+40.:
			a.target=_combat_target(a)
			if a.target!=null:
				var d=a.target
				var distance:float=a.pos.distance_to(d.pos)
				if a.dog():
					if _dog_start(a,d):continue
					if distance>float(_dog_profile(a,false).contact)+maxf(0.,float(d.radius)-11.) or not game._clear_path(a.pos,d.pos):_move(a,d.pos,dt,128.)
					else:
						a.facing=a.pos.direction_to(d.pos)
						_pose(a,"Idle",0,a.facing)
						continue
				elif distance<=_reach(a,d) and game._clear_path(a.pos,d.pos):
					a.facing=a.pos.direction_to(d.pos)
					if a.recovery<=0.:
						a.hit.clear()
						a.trail_frame=-1
						a.attack_time=0.
						_pose(a,"Jab" if a.weapon=="spear" else "Across",0,a.facing)
						continue
					_pose(a,"Idle",0,a.facing)
					continue
				elif not a.dog():_move(a,d.pos,dt,112.)
		else:a.target=null
		if a.target==null or not a.combat():
			var goal:=_formation(a)
			if a.pos.distance_to(goal)>14.:
				var rate:=136. if a.dog() else 122. if a.combat() else (88. if a.record.get("body","")!="elder" else 74.)
				if a.pos.distance_to(game.player)>150.:rate=maxf(rate,120.)
				_move(a,goal,dt,rate)
		_pose(a,"Walk" if a.moving else "Idle",posmod(floori(a.walk_time),12 if a.dog() else 8) if a.moving else (posmod(floori(game.clock*4.),8) if a.dog() else 0),a.facing)
	# Do not stack speculative generation behind a real cold contact or
	# a costly routing/AI tick. One spare tick can warm one future frame.
	if contact.cache_misses==real_misses and Time.get_ticks_usec()-started<PREWARM_BUDGET_USEC:_warm_committed_contact()
func _camp_spot(center:Vector2,index:int,placed:Array[Vector2])->Vector2:
	# Seated knees and boots project toward the hearth. Start farther out
	# than combat placement, keeping lap/feet clear of the fire and tripod.
	for radius:float in [70.,85.,100.,116.,132.]:
		for i in 16:
			var p:=center+Vector2.from_angle((i+index*2)*TAU/16.)*radius
			if not game._actor_position_clear(p,RADIUS) or not game._clear_path(center,p): continue
			if placed.any(func(q):return p.distance_to(q)<42.):continue
			return p
	# Tight generated rooms still use the existing, wall-safe fallback.
	return _safe_place(center,index,placed)

func setup_camp(center:Vector2)->void:
	var placed:Array[Vector2]=[game.player]
	for a in actors:
		if not a.alive():continue
		a.camp_position=_camp_spot(center,a.index,placed)
		placed.append(a.camp_position)
func clear_camp()->void:
	for a in actors:a.camp_position=Vector2.INF
func render_entries()->Array:
	var result:Array=[]
	for a in actors:
		if not a.alive() and a.death_remaining<=0.:continue
		_ensure_actor_rig(a)
		var point:=a.pos
		var camping:bool=a.alive() and game.get("camp_zoom_active")==true and a.camp_position.is_finite()
		var model=a.rig
		if camping:
			point=a.camp_position
			var center:Vector2=game._fire_position()
			var facing:=point.direction_to(center)
			# Everyone sits facing the fire. Use a separate
			# display-only rig so the real equipped Knight look/pose and
			# persisted items never change as the player sits down.
			if a.camp_rig==null:
				match str(a.record.get("body","male")):
					"female":a.camp_rig=Female.new()
					"elder","elderly":a.camp_rig=Elder.new()
					"dog":a.camp_rig=Dog.new()
					_:a.camp_rig=VisibleRig.new()
				a.camp_rig.look=a.rig.look.duplicate(true)
				if a.camp_rig is Rig:
					a.camp_rig.look.right_arm=""
					a.camp_rig.look.left_arm=""
					a.camp_rig.lantern_mounted=false
			model=a.camp_rig
			var bard:bool=a.record.get("role","")=="bard"
			var camp_clock:float=float(game.get("camp_visual_clock")) if game.get("camp_visual_clock")!=null else game.clock
			model.render("Idle" if a.dog() else "SitLute" if bard else "Sit",posmod(floori(camp_clock*6.),8) if bard else (posmod(floori(camp_clock*3.),8) if a.dog() else 0),posmod(roundi(facing.angle()*8./TAU),8),camp_clock)
		result.append({"position":point,"index":a.index,"rig":model,"actor":a,"camp":camping})
	return result
func snapshot()->void:
	# record dictionaries are shared with the host's ordered run list;
	# keep sanitized numeric HP and never serialize temporary objects.
	for a in actors:
		a.record.hp=clampf(float(a.record.get("hp",0.)),0.,100.)
		a.record.burn_remaining=a.burn_remaining
		a.record.burn_tick=a.burn_tick
