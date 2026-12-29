extends RefCounted

# Distinct recovered monsters. All distances are native world units;
# the shared arena locomotion, physical guard, armor and hit-stun rules
# remain the same for every enemy.
const PROFILES := {
	"dog_chieftain":{"label":"Dog-Headed Chieftain","radius":24.,"hp":24.,"speed":82.,"stride":3.8,"gold":25,"gore":1.8,"damage":34.,"alignment":.72,"wind":.83,"recover":.83,"cooldown":.55,"trigger":180.,"contact":127.25,"attack_step":82.,"contact_phase":.60},
	"idol":{"label":"Idol","radius":28.,"hp":18.,"speed":0.,"stride":0.,"gold":0,"gore":0.,"damage":0.},
	"tranes":{"label":"Tranes","radius":10.,"hp":3.6,"speed":122.,"stride":7.4,"gold":0,"gore":.68,"damage":20.,"alignment":.62,"wind":.48,"recover":.46,"cooldown":.88,"trigger":66.,"contact":44.,"attack_step":132.,"contact_phase":.5},
	"killer_hare":{"label":"Killer White Hare","radius":6.,"hp":9.5,"speed":148.,"stride":9.2,"gold":0,"gore":.32,"damage":32.,"alignment":.60,"wind":.32,"recover":.35,"cooldown":.50,"trigger":62.,"contact":35.,"attack_step":190.,"contact_phase":.5},
	"crow":{"label":"Raven","radius":4.,"hp":.55,"speed":176.,"stride":16.,"gold":0,"gore":.17,"damage":0.,"passive":true},
	"hare":{"label":"Hare","radius":5.,"hp":.7,"speed":132.,"stride":9.2,"gold":0,"gore":.28,"damage":0.,"passive":true},
	"doe":{"label":"Doe","radius":15.,"hp":2.4,"speed":146.,"stride":8.4,"gold":0,"gore":.90,"damage":0.,"passive":true},
	"stag":{"label":"Stag","radius":17.,"hp":3.,"speed":143.,"stride":8.4,"gold":0,"gore":1.10,"damage":18.,"wind":.70,"recover":.48,"cooldown":2.20,"alignment":.82,"contact":56.,"trigger":82.,"wounded_trigger":106.,"attack_step":185.,"contact_phase":12./18.,"charge_start":.235},
	"skeleton":{"label":"Skeleton Warrior","radius":11.,"hp":3.25,"speed":55.,"stride":4.1,"alignment":.66,"wind":.62,"recover":.55,"cooldown":1.25,"trigger":58.,"contact":48.,"attack_step":75.,"contact_phase":.5,"damage":16.,"gold":5,"guard":.52,"reanimate":1.4},
	"bandit":{"label":"Bandit","radius":11.,"hp":35.,"speed":72.,"damage":12.,"gold":3},
	"drake":{"label":"Drake","radius":20.,"hp":8.,"speed":56.,"stride":3.1,"alignment":.72,"wind":.62,"recover":.64,"cooldown":1.46,"trigger":82.,"contact":70.,"attack_step":96.,"contact_phase":.552,"damage":26.,"gold":13},
	"small_demon":{"label":"Small Demon","radius":10.,"hp":2.5,"speed":83.,"stride":5.5,"alignment":.78,"wind":.28,"recover":.36,"cooldown":.82,"trigger":47.0,"contact":35.0,"attack_step":118.,"contact_phase":.5,"damage":12.,"gold":4},
	# New native wildlife and bestiary creatures. Contact phase matches the
	# authored forward bite/gore/swipe frame; all distances are world units.
	"wolf":{"label":"Wolf (Grey)","radius":13.,"hp":2.4,"speed":91.,"stride":6.8,"alignment":.57,"wind":.37,"recover":.43,"cooldown":1.02,"trigger":58.,"contact":52.,"attack_step":86.,"contact_phase":.55,"damage":14.,"gold":0,"gore":.90},
	"dog":{"label":"Dog (Grey)","radius":10.,"hp":1.8,"speed":84.,"stride":6.9,"alignment":.60,"wind":.32,"recover":.35,"cooldown":.87,"trigger":46.,"contact":38.,"attack_step":88.,"contact_phase":.55,"damage":9.,"gold":0,"gore":.65},
	"basilisk":{"label":"Basilisk","radius":23.,"hp":14.,"speed":55.,"stride":3.25,"alignment":.72,"wind":.84,"recover":.84,"cooldown":1.70,"trigger":92.,"contact":78.,"attack_step":78.,"contact_phase":.5,"damage":27.,"gold":18,"gore":1.5},
	"giant_snake":{"label":"Giant Snake","radius":12.,"hp":2.7,"speed":61.,"stride":2.65,"alignment":.65,"wind":.61,"recover":.54,"cooldown":1.21,"trigger":60.,"contact":54.,"attack_step":45.,"contact_phase":.5,"damage":17.,"gold":0,"gore":.86},
	"king_cobra":{"label":"King Cobra","radius":12.,"hp":2.9,"speed":61.,"stride":2.65,"alignment":.65,"wind":.61,"recover":.54,"cooldown":1.21,"trigger":60.,"contact":54.,"attack_step":45.,"contact_phase":.5,"damage":17.,"gold":0,"gore":.86},
	"two_legged_snake":{"label":"Two-Legged Snake","radius":13.,"hp":4.1,"speed":64.,"stride":2.65,"alignment":.64,"wind":.60,"recover":.56,"cooldown":1.23,"trigger":62.,"contact":55.,"attack_step":50.,"contact_phase":.5,"damage":19.,"gold":0,"gore":.94},
	"winged_snake":{"label":"Winged Snake","radius":14.,"hp":4.4,"speed":64.,"stride":2.65,"alignment":.64,"wind":.68,"recover":.61,"cooldown":1.34,"trigger":65.,"contact":57.,"attack_step":50.,"contact_phase":.5,"damage":20.,"gold":0,"gore":1.},
	"bear":{"label":"Bear","radius":22.,"hp":8.5,"speed":54.,"stride":3.9,"alignment":.49,"wind":.70,"recover":.96,"cooldown":1.60,"trigger":66.,"contact":52.,"attack_step":90.,"contact_phase":5./12.,"second_contact_delay":.65,"second_contact_phase":9./12.,"damage":14.,"gold":0,"gore":1.55},
	"boar":{"label":"Boar","radius":17.,"hp":3.,"speed":78.,"stride":5.8,"alignment":.69,"wind":.52,"recover":.59,"cooldown":1.28,"trigger":72.,"contact":62.,"attack_step":130.,"contact_phase":.5,"damage":22.,"gold":0,"gore":1.15},
	"giant_rat":{"label":"Giant Rat","radius":10.,"hp":0.85,"speed":98.,"stride":7.6,"alignment":.58,"wind":.30,"recover":.34,"cooldown":.82,"trigger":44.,"contact":37.,"attack_step":94.,"contact_phase":.5,"damage":10.,"gold":0,"gore":.65},
	"giant_toad":{"label":"Giant Toad","radius":11.,"hp":2.6,"speed":65.,"stride":5.5,"alignment":.60,"wind":.60,"recover":.58,"cooldown":1.25,"trigger":102.,"contact":102.,"attack_step":0.,"contact_phase":.5,"damage":12.,"gold":0,"gore":.75,"hop":true},
	"bee_swarm":{"label":"Swarm of Bees","radius":10.,"hp":2.,"speed":106.,"stride":9.,"alignment":.0,"wind":.37,"recover":.33,"cooldown":.48,"trigger":32.,"contact":30.,"attack_step":0.,"contact_phase":.5,"damage":2.,"gold":0,"gore":.12},
	"bat_swarm":{"label":"Swarm of Bats","radius":12.,"hp":2.3,"speed":94.,"stride":9.,"alignment":.0,"wind":.48,"recover":.36,"cooldown":.48,"trigger":34.,"contact":32.,"attack_step":0.,"contact_phase":.5,"damage":3.,"gold":0,"gore":.42},
}

const BOSS_IDS:=["dog_chieftain"]
const WILDLIFE_IDS:=["hare","doe","stag","crow"]
const PASSIVE_IDS:=["hare","doe","crow"]
const LEGACY_IDS:=["penitent","cantor","dragon","drake","small_demon","skeleton","bandit"]
const NEW_IDS:=["wolf","wolf_brown","wolf_black","wolf_white","dog","dog_brown","dog_black","dog_white","dog_blond","giant_snake","king_cobra","two_legged_snake","winged_snake","bear","boar","giant_rat","giant_rat_grey","giant_rat_black","giant_rat_white","bat_swarm","giant_toad","bee_swarm","basilisk","killer_hare","tranes"]
const VARIANTS:={
	"giant_rat_grey":["giant_rat","Giant Rat (Dark Grey)"],"giant_rat_black":["giant_rat","Giant Rat (Black)"],"giant_rat_white":["giant_rat","Giant Rat (White)"],
	"wolf_brown":["wolf","Wolf (Brown)"],"wolf_black":["wolf","Wolf (Black)"],"wolf_white":["wolf","Wolf (White)"],
	"dog_brown":["dog","Dog (Brown)"],"dog_black":["dog","Dog (Black)"],"dog_white":["dog","Dog (White)"],"dog_blond":["dog","Dog (Blond)"],
}
const LEGACY_LABELS:={"penitent":"Leaping Demon","cantor":"Sorcerer Demon","dragon":"Amphisbaena"}

static func family(id:String)->String:
	return str(VARIANTS[id][0]) if VARIANTS.has(id) else id

static func profile(id:String)->Dictionary:
	return PROFILES.get(family(id),{})

static func label(id:String)->String:
	if VARIANTS.has(id):return VARIANTS[id][1]
	return str(PROFILES.get(id,{}).get("label",LEGACY_LABELS.get(id,id.capitalize())))

static func known(id:String)->bool:
	return PROFILES.has(id) or VARIANTS.has(id)

static func new_creature(id:String)->bool:return id in NEW_IDS

# Hunting rule is applied only after a genuine unblocked weapon
# contact. It does not change hit geometry, armor, status or other species.
static func weapon_strike_damage(id:String,hp:float,damage:float,blocked:=false)->float:
	return maxf(hp,damage) if family(id) in ["hare","crow","giant_rat"] and not blocked and hp>0. and damage>0. else damage

# Previously visited floors recorded absolute health, but not maximum
# health (skeletons have their own older migration). Rebase only the
# explicitly retuned flesh families by the original wound proportion.
# Defeated actors stay defeated and repeated restores preserve new data.
const LEGACY_BALANCE_HP:={"bandit":100.,"wolf":3.1,"dog":2.2,"giant_snake":3.6,"king_cobra":4.,"boar":5.5,"giant_rat":2.4,"giant_toad":3.3,"doe":3.5,"stag":4.3}
static func health_retuned(id:String)->bool:return LEGACY_BALANCE_HP.has(family(id))

static func restored_health(id:String,record:Dictionary,maximum:float,scale:float)->float:
	if record.is_empty():return maximum
	var previous:=float(record.get("balance_max_hp",float(LEGACY_BALANCE_HP.get(family(id),maximum))*scale))
	return clampf(float(record.get("hp",previous))/maxf(.001,previous),0.,1.)*maximum

# The three apparition families are not physical flesh. The legacy leaper
# and caster use an empty creature field, distinguished from the dragon
# by its flag; explicit modern/studio IDs share this identical rule.
static func demon(id:String)->bool:return id in ["penitent","cantor","small_demon"]

static func demon_actor(d)->bool:
	return demon(d.creature) or (d.creature.is_empty() and not d.dragon)

static func bleeds(d)->bool:
	return not demon_actor(d) and d.creature not in ["skeleton","bee_swarm","idol"]

static func passive(id:String)->bool:return id in PASSIVE_IDS

static func wildlife(id:String)->bool:return id in WILDLIFE_IDS

static func loose_swarm(id:String)->bool:return id in ["bat_swarm","bee_swarm"]

# Mythical winged and two-legged serpents, dragons and demons are not
# classified as wildlife. Giant natural animals and loose real swarms are.
static func natural_animal(id:String)->bool:
	return wildlife(id) or family(id) in ["wolf","dog","giant_snake","king_cobra","bear","boar","giant_rat","giant_toad","bat_swarm","bee_swarm"]

static func canid(id:String)->bool:
	return family(id) in ["wolf","dog"]

# The first pounce and successive grounded bites share the existing contact
# pipeline, but have distinct clocks. Idle/walk predict the NEXT strike;
# wind/recovery use the already committed strike even across save/re-entry.
static var _canid_attack_profiles:Dictionary={}
static func canine_attack_profile(id:String,leap:bool)->Dictionary:
	var kind:=family(id)
	var base:=profile(id)
	if kind not in ["wolf","dog"]:return base
	# Drawing, timing and contact share immutable family tables. Dogs keep
	# their ordinary bite; both families now have real pouncing approaches.
	if not _canid_attack_profiles.has(kind):
		var jump:=base.duplicate()
		var bite:=base.duplicate()
		if kind=="wolf":
			jump.merge({"wind":.54,"recover":.46,"cooldown":1.02,"trigger":98.,"leap_distance":92.,"contact_phase":7./12.},true)
			bite.merge({"wind":.22,"recover":.25,"cooldown":.48,"trigger":float(base.contact)+4.,"attack_step":58.},true)
		else:
			jump.merge({"wind":.48,"recover":.39,"cooldown":.95,"trigger":76.,"leap_distance":68.,"contact_phase":7./12.},true)
		_canid_attack_profiles[kind]=[jump,bite]
	return _canid_attack_profiles[kind][0 if leap else 1]

# Only the stable authored ossuary actor sets boss_one. Keep every other
# Basilisk's movement, Studio timing and contact profile untouched.
static var _boss_one_profile:Dictionary={}
static func combat_profile(d)->Dictionary:
	if d.creature=="basilisk" and d.boss_one:
		if _boss_one_profile.is_empty():
			_boss_one_profile=profile("basilisk").duplicate()
			_boss_one_profile.merge({"radius":58.,"speed":83.,"stride":1.65,"wind":.67,"recover":.61,"cooldown":1.15,"trigger":218.,"contact":196.,"attack_step":92.},true)
		return _boss_one_profile
	if not canid(d.creature):return profile(d.creature)
	var leap:bool=d.canid_leap if d.mode in ["wind","recover"] else d.canid_leap_ready
	return canine_attack_profile(d.creature,leap)

# Giant toad gait: frame 0 planted, 1 crouch, 2 takeoff, 3-5
# airborne, 6 landing and 7 rest. Horizontal motion peaks in flight;
# normalizing the half-sine preserves the mean ground movement speed.
static func assault_hare(id:String)->bool:return id in ["killer_hare","tranes"]

static func hare_drive(phase:float)->float:
	var x:=fposmod(phase,1.)
	return maxf(0.,sin(PI*clampf((x-.13)/.68,0.,1.))*PI/(2.*.68))

static func hop_landing_pending(phase:float)->bool:
	var gait:=fposmod(phase,1.)
	return gait>.22 and gait<.94

static func hop_drive(phase:float)->float:
	return maxf(0.,sin(PI*clampf((fposmod(phase,1.)-.22)/.58,0.,1.))*PI/(2.*.58))

# The bear's recovery contains a second, independently committed paw
# stroke. Piecewise timing maps both runtime hit instants onto the exact
# authored native frame, not onto a uniformly rescaled clip.
static func strike_recovery_phase(profile:Dictionary,elapsed:float)->float:
	var contact:float=profile.contact_phase
	var recover:float=profile.recover
	if not profile.has("second_contact_delay"):
		return lerpf(contact,1.,clampf(elapsed/recover,0.,1.))
	var second:float=profile.second_contact_delay
	var phase:float=profile.second_contact_phase
	if elapsed<second:return lerpf(contact,phase,clampf(elapsed/second,0.,1.))
	return lerpf(phase,1.,clampf((elapsed-second)/(recover-second),0.,1.))

static func bear_wind_step(profile:Dictionary,timer:float)->bool:
	# Short approach while all four paws are down/gathering; the hind pair
	# remain planted for the rise, two swipes and descent.
	return timer>float(profile.wind)*.66

static func atlas_available(id:String)->bool:
	var path:="res://art/%s_turn"%id
	return ResourceLoader.exists(path+".png") and ResourceLoader.exists(path+"_spec.png") and ResourceLoader.exists(path+".tres")

static func spawn_ids()->Array:
	var ids:=LEGACY_IDS.duplicate()
	for id:String in NEW_IDS+WILDLIFE_IDS+BOSS_IDS:
		if atlas_available(id):ids.append(id)
	return ids

static func clearance(id:String)->float:
	match id:
		"dog_chieftain": return 32.
		"drake": return 28.
		"small_demon": return 15.
		"bandit": return 18.
		"dragon": return 26.
	if new_creature(id) or wildlife(id):return float(profile(id).radius)+8.
	return 18.
