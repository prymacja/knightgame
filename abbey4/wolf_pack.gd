extends RefCounted
## Collective pursuit: nearby wolves share prey, keep a safe circle, and
## take turns advancing through the existing native bite state machine.
## Inspired by Muro et al. (2011) and MacNulty et al. (2012); no rigid
## hierarchy or permanent alpha, and no new collision/damage paths.
const Kind=preload("res://enemy_kind.gd")
const NEIGHBOR:=205.
const RING:=76.
const APPROACH_DISTANCE:=150.
const PLAN_INTERVAL:=.28
const BITE_GAP:=.64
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
	for d in game.enemies:
		if d.hp>0. and is_wolf(d):alive.append(d)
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
		if not _ready(pack.lead) or clock>=pack.lead_until:
			pack.lead=_choose_lead(game,pack)
			pack.lead_until=clock+.65

func _ready(d)->bool:
	return d!=null and d.hp>0. and d.mode in ["idle","walk"] and d.cooldown<=.001 and d.hit_stun<=.001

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
		var pack:Dictionary={"members":linked,"ally":prey,"slots":{},"goals":{},"lead":null,"lead_until":0.,"next_bite":next_bite}
		if unchanged:
			pack.slots=previous.slots;pack.goals=previous.goals;pack.lead=previous.lead;pack.lead_until=previous.lead_until
		else:
			var target:Vector2=prey.pos if prey!=null else game.player
			pack.slots=_slots(linked,target)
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
		var score:=-radial.length()+24.*clampf(clock-float(last_bite.get(d,clock-4.)),0.,4.)
		# A visible route and an exposed flank are more rewarding than a
		# wolf which would have to run around an opaque obstacle.
		if game._clear_path(d.pos,target):score+=100.
		if pack.ally==null and game.guard and radial.length_squared()>1.:
			score-=maxf(0.,radial.normalized().dot(Vector2(game.direction)))*28.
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

func intent(game,d,target:Vector2,reach:float)->Dictionary:
	if not has_group(d):return {}
	var pack:Dictionary=group_for[d]
	if pack.lead==d and clock>=pack.next_bite:
		# Return to the ordinary bite, windup and contact code. The
		# permission is consumed only when it actually starts a windup.
		return {}
	var radial:Vector2=d.pos-target
	var distance:=radial.length()
	var speed:=float(Kind.profile(d.creature).speed+6.*game.wave)*float(game.settings.enemy_speed)
	# Initially pursue together. A leading animal tempers speed briefly
	# rather than racing all the way into the prey before the pack arrives.
	if distance>APPROACH_DISTANCE:
		var lag:=0.
		for other in pack.members:lag=maxf(lag,other.pos.distance_to(target)-distance)
		return {"movement":game._approach(d,target)*speed*lerpf(1.,.72,clampf(lag/100.,0.,1.))}
	var radius:=maxf(RING,reach+12.)
	if pack.ally==null and game.guard and distance>1.:
		radius=maxf(radius,float(game._contact_distance(radial.normalized(),d.radius))+9.)
	var angle:=float(pack.slots.get(d,radial.angle()))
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
		for offset:float in [0.,.32,-.32,.62,-.62]:
			var candidate:=target+Vector2.from_angle(towards+offset)*radius
			if game._actor_position_clear(candidate,d.radius) and game._clear_path(candidate,target) and game._clear_path(d.pos,candidate,d.radius):
				planned=candidate;break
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
	return {"movement":d.pos.direction_to(goal)*speed*.93}
