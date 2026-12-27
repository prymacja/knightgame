extends RefCounted
## Collective pursuit: nearby wolves share prey, keep a safe circle, and
## take turns advancing through the existing native bite state machine.
## Inspired by Muro et al. (2011) and MacNulty et al. (2012); no rigid
## hierarchy or permanent alpha, and no new collision/damage paths.
const Kind=preload("res://enemy_kind.gd")
const Canid=preload("res://canid_tactics.gd")
const NEIGHBOR:=205.
const RING:=76.
const APPROACH_DISTANCE:=150.
const PLAN_INTERVAL:=.28
const BITE_GAP:=.64
const ORBIT_RATE:=.48
const BURST_SECONDS:=3.2
var wolves:Array=[]
var groups:Array=[]
var group_for:Dictionary={}
var last_bite:Dictionary={}
var clock:=0.
var reconsider:=0.

static func is_wolf(d)->bool:
	return Kind.family(d.creature)=="wolf"

func prepare(game,dt:float)->void:
	clock+=dt
	reconsider-=dt
	var alive:Array=[]
	# Underground, an unlit wolf has not entered combat and must not
	# occupy a ring slot or reserve the turn of an illuminated packmate.
	# The standalone combat fixture and outdoor encounters have no such gate.
	var needs_discovery:bool=game.has_method("wolf_pack_requires_discovery") and game.wolf_pack_requires_discovery()
	for d in game.enemies:
		if d.hp>0. and is_wolf(d) and (not needs_discovery or d.flight_lit) and d.tactic not in ["flee","enraged"]:alive.append(d)
	for d in last_bite.keys():
		if d not in alive:last_bite.erase(d)
	if alive.size()<2:
		wolves=alive;groups.clear();group_for.clear();reconsider=0.
		return
	if alive!=wolves or reconsider<=0.:
		# Keep all new route work bounded by the existing twelve-enemy cap;
		# no more frequent expensive group searches during high frame rates.
		_rebuild(game,alive)
		reconsider=PLAN_INTERVAL
	for pack:Dictionary in groups:
		if pack.ally!=null and not pack.ally.alive():
			pack.ally=null;pack.lead=null;reconsider=0.
		var attacking:=false
		for d in pack.members:
			if d.hp>0. and d.mode in ["wind","lunge"]:attacking=true;break
		if attacking or clock<pack.next_bite:
			pack.lead=null
			continue
		# A committed pounce reserves a brief close-range biting burst;
		# other wolves hold their circle. A shove, retreat, or death releases
		# that reservation immediately and cannot stall the whole pack.
		var burst=pack.burst
		if burst!=null and (burst.hp<=0. or burst.hit_stun>0. or burst.mode=="stagger" or clock>=float(pack.burst_until) or burst.pos.distance_to(_target(game,pack))>86.):
			pack.burst=null;pack.burst_left=0
		if pack.burst!=null:
			pack.lead=pack.burst if _ready(pack.burst) else null
			pack.lead_until=clock+.9
		elif not _ready(pack.lead) or clock>=pack.lead_until:
			pack.lead=_choose_lead(game,pack)
			pack.lead_until=clock+1.15

func _ready(d)->bool:
	return d!=null and d.hp>0. and d.mode in ["idle","walk"] and d.cooldown<=.001 and d.hit_stun<=.001 and d.canid_warn_left==0. and d.tactic not in ["flee","enraged"]

func _rebuild(game,alive:Array)->void:
	var old:Dictionary=group_for.duplicate()
	wolves=alive
	groups=[];group_for={}
	var pending:Array=alive.duplicate()
	while not pending.is_empty():
		var linked:Array=[pending.pop_front()]
		var i:=0
		while i<linked.size():
			var a=linked[i];i+=1
			for j in range(pending.size()-1,-1,-1):
				var b=pending[j]
				if a.pos.distance_squared_to(b.pos)<=NEIGHBOR*NEIGHBOR and game._clear_path(a.pos,b.pos):linked.append(pending.pop_at(j))
		if linked.size()<2:continue
		var center:=Vector2.ZERO
		for d in linked:center+=Vector2(d.pos)
		center/=float(linked.size())
		var prey=_select_prey(game,linked,center)
		var previous:Dictionary=old.get(linked[0],{})
		var unchanged:bool=not previous.is_empty() and previous.members.size()==linked.size() and linked.all(func(d):return d in previous.members) and previous.ally==prey
		var next_bite:=0.
		# Merge/split packs cannot reset a bite gap to obtain a free strike.
		for d in linked:
			next_bite=maxf(maxf(next_bite,float(old.get(d,{}).get("next_bite",0.))),float(last_bite.get(d,-INF))+BITE_GAP)
		var pack:Dictionary={"members":linked,"ally":prey,"slots":{},"goals":{},"lead":null,"lead_until":0.,"next_bite":next_bite,"orbit_start":clock,"orbit_sign":1.,"burst":null,"burst_left":0,"burst_until":0.}
		if unchanged:
			for field in ["slots","goals","lead","lead_until","orbit_start","orbit_sign","burst","burst_left","burst_until"]:
				pack[field]=previous[field]
		else:
			var target:Vector2=prey.pos if prey!=null else game.player
			pack.slots=_slots(linked,target)
			pack.orbit_sign=-1. if posmod(hash(Vector2i(linked[0].pos.round())),2)==0 else 1.
		groups.append(pack)
		for d in linked:group_for[d]=pack

func _select_prey(game,members:Array,center:Vector2):
	if game.follower_party==null:return null
	# Vote for the same nearby visible combatant. Player is the default,
	# ties prefer the nearer prey; noncombatants cannot become prey.
	var scores:Dictionary={}
	for d in members:
		var a=game.follower_party.target_for_enemy(d)
		scores[a]=int(scores.get(a,0))+1
	var chosen=null
	var best:=-INF
	for a in scores:
		var pos:Vector2=a.pos if a!=null else game.player
		var score:=float(scores[a])*1000.-minf(center.distance_to(pos),500.)
		if score>best:best=score;chosen=a
	return chosen

func _slots(members:Array,target:Vector2)->Dictionary:
	# Preserve angular ordering, spacing naturally rather than crossing
	# through prey or assigning immutable alpha/flanker ranks.
	var ordered:Array=members.duplicate()
	ordered.sort_custom(func(a,b):return (Vector2(a.pos)-target).angle()<(Vector2(b.pos)-target).angle())
	var count:=ordered.size()
	var gap:=TAU/float(count)
	var sum:=0.
	for i in count:sum+=(Vector2(ordered[i].pos)-target).angle()-gap*float(i)
	var initial:=sum/float(count)
	var result:Dictionary={}
	for i in count:result[ordered[i]]=initial+gap*float(i)
	return result

func _target(game,pack:Dictionary)->Vector2:
	return pack.ally.pos if pack.ally!=null and pack.ally.alive() else game.player

func _choose_lead(game,pack:Dictionary):
	var target:=_target(game,pack)
	var best:=-INF
	var chosen=null
	for d in pack.members:
		if not _ready(d):continue
		var radial:Vector2=d.pos-target
		if radial.length()>APPROACH_DISTANCE:continue
		# Give the initial stalking gait time to read, unless prey has
		# closed the gap itself (or a narrow path cannot support an orbit).
		if d.canid_circle_time<Canid.STALK_SECONDS and radial.length()>50. and d.canid_warn_left==0. and d.canid_hunt_time<2.1:continue
		var score:=-radial.length()+24.*clampf(clock-float(last_bite.get(d,clock-4.)),0.,4.)
		# A visible route and an exposed flank are more rewarding than a
		# wolf which would have to run around an opaque obstacle.
		if game._clear_path(d.pos,target):score+=100.
		if pack.ally==null and radial.length_squared()>1.:
			# Prefer a rear approach even when the player is not guarding;
			# a forward shield makes that opening still more attractive.
			score-=radial.normalized().dot(Vector2(game.direction))*(74. if game.guard else 48.)
		if score>best:best=score;chosen=d
	return chosen

func has_group(d)->bool:
	return group_for.has(d)

func target_for(d,fallback):
	if not has_group(d):return fallback
	var ally=group_for[d].ally
	return ally if ally==null or ally.alive() else fallback

func note_bite(d)->void:
	last_bite[d]=clock
	if not has_group(d):return
	var pack:Dictionary=group_for[d]
	pack.next_bite=clock+BITE_GAP
	pack.lead=null
	if d.canid_leap:
		pack.burst=d;pack.burst_left=2;pack.burst_until=clock+BURST_SECONDS
	elif pack.burst==d:
		pack.burst_left=int(pack.burst_left)-1
		if int(pack.burst_left)<=0:pack.burst=null

func intent(game,d,target:Vector2,reach:float)->Dictionary:
	if not has_group(d):return {}
	var pack:Dictionary=group_for[d]
	if pack.lead==d and clock>=pack.next_bite:
		# Return to the ordinary bite, windup and contact code. The
		# permission is consumed only when it actually starts a windup.
		return {}
	if pack.burst==d and float(pack.burst_until)>clock:
		# Hold the grounded biting distance during cooldown, rather than
		# moonwalking out to the circle and jumping again on every bite.
		var gap:float=d.pos.distance_to(target)
		if gap>float(Kind.profile(d.creature).contact):
			return {"movement":game._approach(d,target)*float(Kind.profile(d.creature).speed)*float(game.settings.enemy_speed)}
		return {"movement":Vector2.ZERO}
	var radial:Vector2=d.pos-target
	var distance:=radial.length()
	var speed:=float(Kind.profile(d.creature).speed+6.*game.wave)*float(game.settings.enemy_speed)
	# Initially pursue together. A leading animal tempers speed briefly
	# rather than racing all the way into the prey before the pack arrives.
	if distance>APPROACH_DISTANCE:
		var lag:=0.
		for other in pack.members:lag=maxf(lag,other.pos.distance_to(target)-distance)
		return {"movement":game._approach(d,target)*speed*lerpf(1.,.72,clampf(lag/100.,0.,1.))}
	# Different individual distances yield a loose, moving ring.
	var radius:=maxf(RING+float(posmod(d.tactic_seed,21)),minf(reach,82.)+8.)+float(posmod(d.tactic_seed,13))
	var min_ring:=66.
	if pack.ally==null and game.guard and distance>1.:
		min_ring=maxf(min_ring,float(game._contact_distance(radial.normalized(),d.radius))+9.)
	radius=maxf(radius,min_ring)
	var angle:=float(pack.slots.get(d,radial.angle()))+(clock-float(pack.orbit_start))*ORBIT_RATE*float(pack.orbit_sign)
	var error:=wrapf(angle-radial.angle(),-PI,PI)
	# Follow an arc around prey; never traverse its body to reach a slot.
	var towards:=radial.angle()+clampf(error,-.50,.50) if distance<radius*1.6 else angle
	# Clearance probes are expensive on a densely furnished generated
	# floor. Cache the legal arc waypoint; the actual swept movement
	# resolver runs every physics tick. Recheck on a modest clock (or
	# earlier if the prey visibly relocates) rather than five rays/tick.
	var cached:Dictionary=pack.goals.get(d,{})
	if cached.is_empty() or clock>=float(cached.until) or (clock>=float(cached.min_until) and target.distance_squared_to(cached.target)>12.*12.):
		var planned:=Vector2.INF
		# A wall can cut across the preferred wide orbit. Try the same
		# angular slot at two shorter safe radii before giving up and
		# walking radially in: otherwise multiple wolves pile up at one
		# accessible point on a narrow ring. Still only one cached plan.
		for candidate_radius:float in [radius,maxf(min_ring,radius-14.),maxf(min_ring,radius-28.)]:
			for offset:float in [0.,.32,-.32]:
				var candidate:=target+Vector2.from_angle(towards+offset)*candidate_radius
				if game._actor_position_clear(candidate,d.radius) and game._clear_path(candidate,target) and game._clear_path(d.pos,candidate,d.radius):
					planned=candidate;break
			if planned.is_finite():break
		cached={"goal":planned,"target":target,"until":clock+.20,"min_until":clock+.10}
		pack.goals[d]=cached
	var goal:Vector2=cached.goal
	if not goal.is_finite():
		# Narrow corridors may not contain a full ring. No wall tunneling,
		# no useless A* for impossible flanks; wait at a safe distance.
		if distance>radius+8.:return {"movement":game._approach(d,target)*speed*.82}
		if distance<radius-8. and distance>1.:
			var away:Vector2=d.pos+radial.normalized()*minf(24.,radius-distance)
			if game._actor_position_clear(away,d.radius) and game._clear_path(d.pos,away,d.radius):return {"movement":radial.normalized()*speed*.88}
		return {"movement":Vector2.ZERO}
	if d.pos.distance_to(goal)<7.:return {"movement":Vector2.ZERO}
	return {"movement":d.pos.direction_to(goal)*speed*.83,"stalk":true}
