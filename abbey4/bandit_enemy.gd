extends RefCounted
## Human brigands wear the same native modular wardrobe as the player.
## Persist only their independent gear and decision clocks; visual rigs and
## weapon/body masks are stage-local, never written to a save file.
const EnemyFacing=preload("res://enemy_facing.gd")
const Rig=preload("res://wardrobe.gd")
const Gear=preload("res://equipment_data.gd")
const Cloth=preload("res://natural_cloth.gd")
const Blade=preload("res://blade.gd")
const VisibleRig=preload("res://expedition/follower_visual_rig.gd")
const BodyRig=preload("res://bandit_body_rig.gd")
const VITALITY:=100.
const DAMAGE_UNIT:=10. # native blade units -> ordinary human health points
const FLEE_HP:=.24
const BRAVE_PERCENT:=80
const GUARD_ENGAGEMENT:=88.
const REACHES:={"sword":64.,"spear":94.,"mace":48.,"battle_axe":49.}
const RAW_STRIKE:={"sword":12.,"spear":14.,"mace":15.,"battle_axe":13.}
const GUARD_DURATION:=.56
const ARMOR=["reinforced_cuirass","chestplate","mail","gambeson","reinforced_helm","bascinet","plumed_bascinet","helmet","nasal","coif","cap"]
const GENERIC_CLOTHING=["tunic","hood_up","hood_down"]

# Separate stable hash leaves the existing outfit and provision RNG stream
# entirely unchanged. Older saves derive this same classification by seed.
static func brave_seed(seed_value:int)->bool:
	return posmod(hash(Vector2i(seed_value,0x62726176)),100)<BRAVE_PERCENT

static func brave(d)->bool:
	return bool(d.bandit_data.get("brave",brave_seed(int(d.bandit_data.get("seed",0)))))

static func panics(d)->bool:
	return d.hp>0. and d.hp<=d.max_hp*FLEE_HP and not brave(d) and not d.flight_cornered and d.flight_state not in ["spared","escaped"]

# Existing saved panic state is only meaningful for a cowardly bandit.
# Clear its old escape navigation without replacing its gear or RNG state.
static func normalize_morale(d)->void:
	if d.mode=="flee" and not panics(d):
		d.mode="idle"
		d.bandit_data.flee_goal=Vector2.INF
		d.bandit_data.flank_clock=0.
		d.repath=0.

static func roll(seed_value:int,depth:=0,grade_cap:=2)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var grade_roll:=rng.randf()
	var grade:=2 if grade_roll<.045+float(depth)*.015 else (1 if grade_roll<.22+float(depth)*.035 else 0)
	grade=mini(grade,clampi(grade_cap,0,2))
	var look:Dictionary=Rig.DEFAULT.duplicate(true)
	look.merge({"skin":0,"tunic":true,"garment":"","cloth":Cloth.random_dye(rng),"hood":"","coif_layer":"","padding_layer":"","mail_layer":"","chest":"","head":"","surcoat":false,"plain_surcoat":true,"crest":"","right_arm":"","left_arm":"","beard":rng.randf()<.58,"hair":rng.randf()<.94},true)
	look.hair_color=Color(Rig.BASIC_SWATCHES.hair_color[rng.randi_range(0,Rig.BASIC_SWATCHES.hair_color.size()-1)])
	look.beard_color=look.hair_color
	look.hood_color=Cloth.random_dye(rng)
	var hood_roll:=rng.randf()
	if hood_roll<.25:look.hood="hood_up"
	elif hood_roll<.50:look.hood="hood_down"
	elif hood_roll<.72:look.hood="cap"
	var weapon: String
	var weapon_roll:=rng.randf()
	if weapon_roll<.40:weapon="sword"
	elif weapon_roll<.74:weapon="spear"
	elif weapon_roll<(.94 if grade==0 else .85):weapon="mace"
	else:weapon="battle_axe"
	var shield:=""
	var offhand:=""
	if rng.randf()<[.23,.62,.86][grade]:
		var shields:Array=["plain_wooden_shield","round_wooden_shield","buckler"] if grade<2 else ["plain_wooden_shield","round_wooden_shield","buckler","plain_shield"]
		shield=shields[rng.randi_range(0,shields.size()-1)]
		offhand=shield
	elif rng.randf()<.24:
		offhand="torch" if rng.randf()<.84 else "lantern"
	var left:=rng.randf()<.18
	look.right_arm=offhand if left else weapon
	look.left_arm=weapon if left else offhand
	if grade>=1:
		look.padding_layer="gambeson"
		if grade==2 or rng.randf()<.32:look.mail_layer="mail"
		if grade==2 and rng.randf()<.38:look.chest="chestplate"
		if rng.randf()<.6:
			look.coif_layer="coif"
			if grade==2 or rng.randf()<.34:look.head="nasal" if rng.randf()<.78 else "helmet"
		if rng.randf()<.30+float(grade)*.12:look.surcoat=true
		look.padding=Color(Rig.BASIC_SWATCHES.padding[rng.randi_range(0,Rig.BASIC_SWATCHES.padding.size()-1)])
		look.steel=Color(Rig.BASIC_SWATCHES.steel[rng.randi_range(0,Rig.BASIC_SWATCHES.steel.size()-1)])
	var items:Array[String]=[]
	for key:String in ["right_arm","left_arm","hood","head","coif_layer","padding_layer","mail_layer","chest"]:
		var id:String=look.get(key,"")
		if id!="" and id not in GENERIC_CLOTHING and id in Gear.ITEMS and id not in items:items.append(id)
	if look.surcoat:items.append("plain_surcoat")
	var condition:Dictionary={}
	for id in items:
		if Gear.CONDITION_KIND.has(id):
			# Gear is already abused; condition and exact loadout survive death.
			condition[id]=rng.randf_range(.06,.27 if grade==0 else (.36 if grade==1 else .49))
	# Carried lamps still have enough fuel to illuminate their small hideout.
	# They use up that finite supply during the active dungeon, not on pause.
	if offhand in ["torch","lantern"]:condition[offhand]=rng.randf_range(.26,.65)
	var provisions:Dictionary={}
	if rng.randf()<.30:provisions.gold=rng.randi_range(1,2+grade)
	if rng.randf()<.24:provisions.food=1
	if offhand!="torch" and rng.randf()<.11:provisions.torch=1;condition.torch=1.
	if rng.randf()<.16:provisions.fuel=1
	return {"seed":seed_value,"grade":grade,"brave":brave_seed(seed_value),"look":look,"gear":items,"condition":condition,"provisions":provisions,"weapon":weapon,"shield":shield,"left":left,"face":Vector2.RIGHT,"rng_serial":0,"guard_seen":"","guard_delay":-1.,"guard_lock":0.,"guard_rethink":0.,"flank_clock":0.,"flank_offset":Vector2.ZERO,"flee_goal":Vector2.INF,"attack_elapsed":0.,"attack_hit":false,"last_frame":-1,"wind_duration":.58,"recover_duration":.44,"recoil_frame":-1,"strike_condition":-1.,"prewarm_frame":4,"guards":0,"hits":0}

static func setup(d,seed_value:int,depth:=0,grade_cap:=2) -> void:
	d.bandit_data=roll(seed_value,depth,grade_cap)
	d.bandit_rig=null
	d.bandit_body=null
	d.bandit_data.face=Vector2.from_angle(float(posmod(hash(seed_value),8))*TAU/8.)

# Canine bandits use precisely the existing taller male rig. Ordinary
# human helmets/cowls cannot fit; never hide gear that could later drop.
static func apply_cynocephalus(d)->void:
	var data:Dictionary=d.bandit_data
	data.look.cynocephalus=true
	data.look.skin=2
	data.look.hair=false
	data.look.beard=false
	for slot:String in ["head","hood","coif_layer"]:
		var item:String=data.look.get(slot,"")
		if item!="":
			data.gear.erase(item)
			data.condition.erase(item)
			data.look[slot]=""

static func current_condition(d,item:String)->float:
	return clampf(float(d.bandit_data.condition.get(item,1.)),0.,1.) if Gear.CONDITION_KIND.has(item) else 1.

static func weapon(d)->String:
	return str(d.bandit_data.get("weapon","sword"))

static func shield(d)->String:
	var item:=str(d.bandit_data.get("shield",""))
	return item if item in Gear.SHIELDS and current_condition(d,item)>0. else ""

static func light_item(d)->String:
	if d.hp<=0. or d.bandit_data.is_empty() or d.mode in ["beg","helpless"] or d.bandit_data.get("camp_wait",false):return ""
	for id:String in [d.bandit_data.look.right_arm,d.bandit_data.look.left_arm]:
		if id in ["torch","lantern"] and current_condition(d,id)>0.:return id
	return ""

static func tick_light(game,d,dt:float)->void:
	var lamp:=light_item(d)
	var burn_seconds:float=game.light_burn_seconds(dt)
	if lamp!="" and burn_seconds>0.:
		d.bandit_data.condition[lamp]=maxf(0.,current_condition(d,lamp)-burn_seconds/(Gear.TORCH_SECONDS if lamp=="torch" else game.lamp_fill_seconds()))
		if lamp=="torch" and current_condition(d,lamp)<=0.:
			# As on the player, burnt-away torches no longer exist or drop.
			if d.bandit_data.look.left_arm==lamp:d.bandit_data.look.left_arm=""
			if d.bandit_data.look.right_arm==lamp:d.bandit_data.look.right_arm=""
			d.bandit_data.gear.erase(lamp)
			d.bandit_data.condition.erase(lamp)

static func offhand(d)->String:
	return str(d.bandit_data.look.right_arm if d.bandit_data.left else d.bandit_data.look.left_arm)

static func attack_damage(d)->float:
	var item:=weapon(d)
	var condition:=current_condition(d,item)
	if d.mode=="wind" and float(d.bandit_data.get("strike_condition",-1.))>=0.:condition=float(d.bandit_data.strike_condition)
	return float(RAW_STRIKE.get(item,12.))*(.5+.5*condition if item in Gear.SHARP_ITEMS else 1.)*(1.+float(d.bandit_data.get("grade",0))*.06)

static func _roll_unit(d)->float:
	var serial:=int(d.bandit_data.rng_serial)
	d.bandit_data.rng_serial=serial+1
	return float(posmod(hash(Vector2i(int(d.bandit_data.seed),serial)),100003))/100003.

static func wear_weapon(d)->void:
	var item:=weapon(d)
	if item in Gear.CONDITION_KIND:
		d.bandit_data.condition[item]=maxf(0.,current_condition(d,item)-(.01 if item=="mace" else .02))

# A successful front block intercepts the already registered weapon/body
# contact, with the same ray geometry as the player's chosen guard type.
static func incoming(game,d,raw:float,origin:Vector2)->Dictionary:
	var item:=shield(d)
	var toward:Vector2=d.pos.direction_to(origin)
	if d.mode=="guard" and item!="" and toward.length_squared()>.01 and game._guard_ray_distance(toward,11.,d.bandit_data.face,item)>0.:
		game._guard_sound(item)
		var cost:=Gear.shield_wear_cost(item,false)
		d.bandit_data.condition[item]=maxf(0.,current_condition(d,item)-cost)
		d.bandit_data.guards+=1
		d.velocity=-toward*42.
		if current_condition(d,item)<=0.:
			d.mode="stagger"
			d.timer=.30
			d.stagger_time=.30
			d.recoil_facing=d.bandit_data.face
		return {"damage":0.,"blocked":true}
	var raw_human:=raw*DAMAGE_UNIT
	var protection:=1.5
	for armor:String in ARMOR:
		if armor in d.bandit_data.gear and current_condition(d,armor)>0.:
			protection-=float(Gear.ITEMS.get(armor,{}).get("protection",0.))
	for armor:String in Gear.ARMOR_PRIORITY:
		if armor in d.bandit_data.gear and current_condition(d,armor)>0.:
			d.bandit_data.condition[armor]=maxf(0.,current_condition(d,armor)-Gear.armor_wear_cost(armor,raw_human))
			break
	return {"damage":raw_human*maxf(.25,protection),"blocked":false}

static func _facing(d)->Vector2:
	var axis:Vector2=d.bandit_data.get("face",Vector2.RIGHT)
	return axis.normalized() if axis.length_squared()>.001 else Vector2.RIGHT

# Compute a stable, distinct ring destination for nearby living fighters.
# The first member anchors the ring to its present bearing; greedily
# assign all remaining slots by angular distance. Recompute on a staggered
# clock, not on every tick. Blocked slots fall back to reachable flanks.
static func flank_offset(game,d,target:Vector2)->Vector2:
	var group:Array=[]
	for other in game.enemies:
		if other.creature=="bandit" and other.hp>0. and not panics(other) and other.pos.distance_to(target)<250. and other.ally_target==d.ally_target:
			group.append(other)
	if group.size()<2 or d not in group:return Vector2.ZERO
	group.sort_custom(func(a,b):return int(a.bandit_data.seed)<int(b.bandit_data.seed))
	var start:float=(group[0].pos-target).angle()
	var slots:Array[float]=[]
	for i in group.size():slots.append(start+TAU*float(i)/float(group.size()))
	var assignments:Dictionary={}
	# Assign leader to its starting slot; everyone else takes the remaining
	# least angular-motion destination, preserving opposite-side space.
	assignments[group[0]]=slots.pop_front()
	var waiting:=group.slice(1)
	while not slots.is_empty() and not waiting.is_empty():
		var best_actor:=0
		var best_slot:=0
		var best:=INF
		for i in waiting.size():
			var bearing:float=(waiting[i].pos-target).angle()
			for j in slots.size():
				var score:=absf(wrapf(slots[j]-bearing,-PI,PI))
				if score<best:
					best=score;best_actor=i;best_slot=j
		assignments[waiting.pop_at(best_actor)]=slots.pop_at(best_slot)
	var desired:float=assignments.get(d,start)
	var radius:float=maxf(34.,float(REACHES.get(weapon(d),60.))-9.)
	for angle:float in [0.,.34,-.34,.68,-.68]:
		var offset:=Vector2.from_angle(desired+angle)*radius
		var point:=target+offset
		if game._resolve(point,d.radius).distance_to(point)<3. and game._clear_path(point,target):return offset
	return Vector2.ZERO

static func _flank_walk(game,d,target:Vector2,offset:Vector2)->Vector2:
	var goal:=target+offset
	var radial:Vector2=d.pos-target
	if offset.length_squared()<1.:return game._approach(d,target)
	var error:=wrapf(offset.angle()-radial.angle(),-PI,PI)
	# Cross a ring tangentially rather than walking through the player.
	if radial.length()<offset.length()*1.7 and absf(error)>.53 and radial.length()>4.:
		var step:=target+Vector2.from_angle(radial.angle()+clampf(error,-.65,.65))*offset.length()
		if game._resolve(step,d.radius).distance_to(step)<3. and game._clear_path(d.pos,step,d.radius):goal=step
	return game._approach(d,goal)

static func _flee_goal(game,d,target:Vector2)->Vector2:
	var away:=target.direction_to(d.pos)
	if away.length_squared()<.01:away=-_facing(d)
	var best:Vector2=d.pos
	var score:=-INF
	for reach:float in [118.,76.,44.]:
		for side:float in [0.,.55,-.55,1.05,-1.05,1.55,-1.55,2.1,-2.1]:
			var candidate:Vector2=game._resolve(d.pos+away.rotated(side)*reach,d.radius)
			if candidate.distance_to(d.pos)<8. or not game._clear_path(d.pos,candidate,d.radius):continue
			var rank:float=candidate.distance_to(target)+candidate.distance_to(d.pos)*.10-absf(side)*9.
			if rank>score:
				score=rank;best=candidate
		if score>0.:break
	return best

static func _incoming_signal(game,d,target:Vector2)->String:
	var axis:=target.direction_to(d.pos)
	if d.ally_target==null:
		if (game.swing>0. or game.attack_pose_hold) and d.last_hit!=game.swing_id and target.distance_to(d.pos)<124. and Vector2(game.direction).dot(axis)>.25 and game._clear_path(target,d.pos):
			return "hero:%d"%game.swing_id
	else:
		var ally=d.ally_target
		if ally.alive() and ally.attack_time>=0. and not ally.hit.has(d) and ally.target==d and ally.facing.dot(axis)>.25 and game._clear_path(target,d.pos):
			return "ally:"+str(ally.record.get("id",""))
	return ""

# Raise a real authored shield, never a hidden immunity. A committed
# wind/recovery is handled before this code and cannot be cancelled by it.
static func _raise_guard(d,target:Vector2)->void:
	var data:Dictionary=d.bandit_data
	data.guard_delay=-1.
	data.face=d.pos.direction_to(target)
	d.mode="guard"
	d.timer=GUARD_DURATION
	# A deliberate opening after defense allows a real counterattack.
	data.guard_lock=GUARD_DURATION+.52
	data.guard_rethink=maxf(float(data.get("guard_rethink",0.)),1.65)

static func _react_guard(game,d,dt:float,target:Vector2)->bool:
	var data:Dictionary=d.bandit_data
	if shield(d)=="":
		data.guard_delay=-1.
		return false
	var attack_signal:=_incoming_signal(game,d,target)
	if attack_signal=="":
		data.guard_delay=-1.
		data.guard_seen=""
	if data.guard_lock>0.:
		data.guard_delay=-1.
		if attack_signal!="":data.guard_seen=attack_signal
		return false
	if attack_signal!="":
		if data.guard_seen!=attack_signal:
			data.guard_seen=attack_signal
			# One imperfect early read per swing. The shorter reaction
			# window leaves most prepared fighters time to oppose even a
			# quick thrust, but not a guaranteed or instantaneous block.
			if _roll_unit(d)<.82+float(data.grade)*.055:
				data.guard_delay=lerpf(.035,.105,_roll_unit(d))
			else:data.guard_delay=-1.
		if data.guard_delay<0.:return false
		data.guard_delay=maxf(0.,data.guard_delay-dt)
		if data.guard_delay>0.:
			# Do not immediately begin a windup while preparing a block.
			d.mode="idle"
			return true
		_raise_guard(d,target)
		return true
	# At close, clear fighting range a shield carrier can deliberately
	# adopt a brief ready stance BEFORE a strike is visible. This makes
	# defense apparent in ordinary gameplay rather than depending on a
	# lucky late reaction. Bounded rethink; unsuccessful reads can attack.
	if data.guard_rethink<=0. and d.pos.distance_squared_to(target)<=GUARD_ENGAGEMENT*GUARD_ENGAGEMENT and game._clear_path(d.pos,target):
		data.guard_rethink=1.55+_roll_unit(d)*.55
		if _roll_unit(d)<.76+float(data.grade)*.055:
			_raise_guard(d,target)
			return true
	return false

static func wind_frame(d)->int:
	return clampi(floori((1.-d.timer/maxf(.001,float(d.bandit_data.wind_duration)))*10.),0,9)

const DogIdle=preload("res://cynocephalus_art.gd")

static func pose(d,clock:float)->Dictionary:
	var data:Dictionary=d.bandit_data
	if d.mode=="dead":
		var face:Vector2=d.recoil_facing if d.recoil_facing.length_squared()>.01 else data.face
		var death=preload("res://death_presentation.gd")
		return {"clip":"Fall","frame":death.human_frame(death.human_age(death.elapsed("bandit",d.timer),d.death_start_frame)),"facing":face,"heading":posmod(roundi(face.angle()*8./TAU),8)}
	if data.get("idol_worship",false):
		var face:Vector2=data.face
		return {"clip":"Prostration","frame":8,"facing":face,"heading":posmod(roundi(face.angle()*8./TAU),8)}
	if data.get("camp_wait",false) and d.mode=="idle" and d.hp>0.:
		var facing:=EnemyFacing.presented(d,d.pos.direction_to(data.camp_site))
		var clip:String=str(data.get("camp_pose","Sit"))
		return {"clip":clip,"frame":posmod(floori(clock*6.),8) if clip=="SitLute" else 0,"facing":facing,"heading":posmod(roundi(facing.angle()*8./TAU),8)}
	var face:=EnemyFacing.presented(d,_facing(d))
	var clip:="Idle"
	var frame:=int(clock*3.+float(posmod(int(data.get("seed",0)),4)))%4
	match d.mode:
		"walk","flee":
			clip="Walk"
			frame=posmod(floori(d.stride),8)
		"beg","helpless":
			clip="Pray"
			frame=0
		"guard":
			clip="Guard"
			frame=0
		"wind","recover":
			clip="Jab" if weapon(d)=="spear" else "Across"
			frame=wind_frame(d) if d.mode=="wind" else clampi(10+floori((1.-d.timer/maxf(.001,float(data.recover_duration)))*4.),10,13)
			if d.mode=="recover" and int(data.get("recoil_frame",-1))>=0:
				frame=clampi(roundi(lerpf(0.,float(data.recoil_frame),d.timer/float(data.recover_duration))),0,9)
			if d.strike.length_squared()>.01:face=d.strike
		"stagger","dead":
			frame=2
			if d.recoil_facing.length_squared()>.01:face=d.recoil_facing
	# The shared runtime drives this only for eligible stationary canine
	# bandits. Keep the physical body idle and lock the aim during the
	# finite head movement; every render path samples the same frame.
	if d.mode=="idle" and DogIdle.active(data.look) and "idle_action_clip" in d:
		var action:=str(d.idle_action_clip)
		if DogIdle.IDLE_CLIPS.has(action):
			clip=action
			frame=clampi(floori(float(d.idle_action_phase)*DogIdle.IDLE_CLIPS[action]),0,DogIdle.IDLE_CLIPS[action]-1)
			if Vector2(d.idle_action_heading).length_squared()>.01:face=d.idle_action_heading
	return {"clip":clip,"frame":frame,"facing":face,"heading":posmod(roundi(face.angle()*8./TAU),8)}

# The modular native rig has no Blender mesh. Represent its actual body
# proportions as oriented articulated volumes, rather than a demon cylinder.
# Negative codes reserve -1 for the original black demon.
static func shadow_shape(d,clock:float)->Dictionary:
	var p:=pose(d,clock)
	var stance:=0
	var height:=72.
	if p.clip=="Prostration":return {"face":Vector2.from_angle(float(p.heading)*TAU/8.),"height":23.,"pose":0}
	if p.clip=="Fall":
		height=[72.,70.,62.,55.,49.,44.,53.,47.,42.,37.,35.,27.,21.,17.,13.,13.][int(p.frame)]
		if bool(d.bandit_data.look.get("cynocephalus",false)):height+=5. if int(p.frame)<10 else 1.
		return {"face":Vector2.from_angle(float(p.heading)*TAU/8.),"height":height,"pose":-1}
	if p.clip=="Pray":height=46.
	elif p.clip=="Walk":stance=1
	elif p.clip in ["Across","Jab"]:
		stance=2
		height=72.-16.*smoothstep(3.,6.,float(p.frame))*(1.-smoothstep(8.,13.,float(p.frame)))
	elif p.clip=="Guard":stance=3
	elif p.clip in ["Sit","SitLute"]:height=51.
	if bool(d.bandit_data.look.get("cynocephalus",false)):height+=10.
	var side:=0
	if not d.bandit_data.get("camp_wait",false) and str(d.bandit_data.get("shield","")) in Gear.SHIELDS:side=2 if bool(d.bandit_data.left) else 1
	return {"face":Vector2.from_angle(float(p.heading)*TAU/8.),"height":height,"pose":-2-stance-4*side}

static func render(d,clock:float,body_only:=false,guard_shield:=false):
	var model=d.bandit_body if body_only else d.bandit_rig
	if model==null:
		model=BodyRig.new() if body_only else VisibleRig.new()
		if body_only:d.bandit_body=model
		else:d.bandit_rig=model
	if body_only:model.use_guard_shield(guard_shield)
	var look:Dictionary=d.bandit_data.look
	if d.mode in ["beg","helpless"]:
		look=look.duplicate(true);look.left_arm="";look.right_arm=""
	elif d.bandit_data.get("camp_wait",false):
		look=look.duplicate(true)
		# The inventory keeps its physical gear; only the calm visible
		# look is stowed. Standing sentries may keep their weapon ready.
		if d.bandit_data.get("camp_pose","Sit")!="Idle":
			look.right_arm="";look.left_arm=""
		else:
			if look.right_arm in ["torch","lantern"]:look.right_arm=""
			if look.left_arm in ["torch","lantern"]:look.left_arm=""
	if model.look!=look:model.look=look.duplicate(true)
	# The expired torch has a spent shaft, not an endlessly bright flame.
	# The lantern can remain held with its original unlit art.
	if light_item(d)!="torch":
		if model.look.right_arm=="torch":model.look.right_arm=""
		if model.look.left_arm=="torch":model.look.left_arm=""
	model.lantern_mounted=false
	model.lantern_lit=light_item(d)=="lantern"
	var p:=pose(d,clock)
	model.render(p.clip,p.frame,p.heading,clock,p.facing,1.,false)
	return model

# Advance intent using the host's ordinary timer, navigation, physical
# movement/separation, shield interaction and death pipeline.
static func advance(game,d,dt:float,target:Vector2,shield_range:float)->Vector2:
	var data:Dictionary=d.bandit_data
	data.guard_lock=maxf(0.,float(data.guard_lock)-dt)
	data.guard_rethink=maxf(0.,float(data.get("guard_rethink",0.))-dt)
	data.flank_clock-=dt
	var dist:float=d.pos.distance_to(target)
	var toward:Vector2=d.pos.direction_to(target)
	var reach:float=REACHES.get(weapon(d),64.)
	var speed:float=86.4*game.settings.enemy_speed
	if d.mode=="wind":
		var frame:=wind_frame(d)
		if frame>=4 and int(data.last_frame)<4:
			game._sfx("heavy" if weapon(d) in ["mace","battle_axe","halberd"] else "slash",-17.-minf(24.,game.player.distance_to(d.pos)*.08),.84)
		# Windup is a genuine telegraph and a CPU preparation window. Warm
		# at most one future contact raster per host tick across the squad.
		if frame<4 and int(data.get("prewarm_frame",4))<=9:
			if game.painting.prewarm_bandit_contact(d,int(data.get("prewarm_frame",4))):data.prewarm_frame=int(data.get("prewarm_frame",4))+1
		if not data.attack_hit:
			for f in range(maxi(4,int(data.last_frame)+1),mini(9,frame)+1):
				var contact:Dictionary=game.painting.bandit_attack_witness(d,f)
				if contact.hit:
					data.attack_hit=true
					data.hits+=1
					wear_weapon(d)
					game._receive_enemy_target(d,contact.guard_hit)
					if weapon(d)=="mace" and d.mode=="wind":
						data.recoil_frame=f
						d.mode="recover"
						d.timer=data.recover_duration
						d.cooldown=.82+_roll_unit(d)*.46
					break
		if d.mode=="wind" and data.attack_hit and frame>int(data.last_frame):game.painting.bandit_trail_frame(d,frame)
		data.last_frame=frame
		if d.mode!="wind":return Vector2.ZERO # real player guard may stagger the bandit
		if d.timer<=0.:
			d.mode="recover"
			d.timer=data.recover_duration
			d.cooldown=.74+_roll_unit(d)*.46
		return d.strike*(18.*game.settings.enemy_attack) if frame in [5,6,7] and dist>28. else Vector2.ZERO
	if d.mode in ["stagger","recover"]:
		if d.timer>0.:return Vector2.ZERO
		d.mode="idle"
	if panics(d):
		if d.hit_stun>0.:return Vector2.ZERO
		d.mode="flee"
		if data.flank_clock<=0. or not Vector2(data.flee_goal).is_finite() or d.pos.distance_to(data.flee_goal)<10.:
			data.flank_clock=.30+_roll_unit(d)*.30
			data.flee_goal=_flee_goal(game,d,target)
		var walk:Vector2=game._approach(d,data.flee_goal)
		if walk.length_squared()>.01:data.face=walk
		d.stride+=dt*8.
		return walk*(speed*1.35)
	normalize_morale(d)
	if d.mode=="guard":
		if d.timer>0. and shield(d)!="":return Vector2.ZERO
		d.mode="idle"
	if d.hit_stun>0.:
		d.mode="idle"
		return Vector2.ZERO
	if toward.length_squared()>.001:data.face=toward
	if _react_guard(game,d,dt,target):return Vector2.ZERO
	if data.flank_clock<=0.:
		data.flank_clock=.38+_roll_unit(d)*.28
		data.flank_offset=flank_offset(game,d,target)
	var flank:Vector2=data.flank_offset
	var misplaced:=false
	if flank.length_squared()>1. and dist>1.:
		misplaced=absf(wrapf((d.pos-target).angle()-flank.angle(),-PI,PI))>.82
	var crowded:=false
	var strikes:=0
	for other in game.enemies:
		if other==d or other.creature!="bandit" or other.hp<=0. or other.ally_target!=d.ally_target or other.pos.distance_to(target)>145.:continue
		if other.mode=="wind":strikes+=1
		if absf(wrapf((other.pos-target).angle()-(d.pos-target).angle(),-PI,PI))<.8:crowded=true
	if d.cooldown<=0. and strikes<2 and dist<=maxf(reach,shield_range+4.) and game._clear_path(d.pos,target) and (not misplaced or not crowded):
		d.strike=toward if toward.length_squared()>.001 else _facing(d)
		data.face=d.strike
		data.attack_hit=false
		data.recoil_frame=-1
		data.strike_condition=current_condition(d,weapon(d))
		data.prewarm_frame=4
		data.last_frame=-1
		data.wind_duration=.54+_roll_unit(d)*.15
		data.recover_duration=.36+_roll_unit(d)*.15
		d.timer=data.wind_duration
		d.mode="wind"
		return Vector2.ZERO
	var goal_dist:float=flank.length() if flank.length_squared()>1. else maxf(31.,reach-8.)
	if misplaced or dist>maxf(goal_dist,shield_range+.25) or not game._clear_path(d.pos,target):
		d.mode="walk"
		var walk:=_flank_walk(game,d,target,flank) if flank.length_squared()>1. else Vector2(game._approach(d,target))
		if walk.length_squared()>.01:data.face=walk
		d.stride+=dt*6.6*game.settings.enemy_speed
		return walk*speed
	d.mode="idle"
	return Vector2.ZERO

# The new drop is still a physical item even if the enemy used it until
# blunt or almost broken. Do not repair worn gear during combat, and
# preserve actual fuel (a lamp's oil is not structural durability).
static func drop_condition(id:String,value:float)->float:
	return clampf(value,0. if id in ["torch","lantern"] else .05,1.)

static func loot_from(data:Dictionary)->Dictionary:
	var items:Dictionary={}
	var condition:Dictionary={}
	for id:String in data.get("gear",[]):
		if id in GENERIC_CLOTHING or id not in Gear.ITEMS:continue
		items[id]=1
		if Gear.CONDITION_KIND.has(id):condition[id]=drop_condition(id,float(data.get("condition",{}).get(id,1.)))
	for id:String in data.get("provisions",{}):
		if id=="gold" or id in Gear.ITEMS or id in Gear.PROVISIONS or Gear.MATERIALS.has(id):
			items[id]=int(items.get(id,0))+int(data.provisions[id])
			if Gear.CONDITION_KIND.has(id):condition[id]=drop_condition(id,float(data.get("condition",{}).get(id,1.)))
	return {"loot":items,"condition":condition}
