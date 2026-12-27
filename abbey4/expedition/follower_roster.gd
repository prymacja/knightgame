extends RefCounted
# Recruitment is a run-owned, serialization-safe roster. Runtime positions,
# pose caches, attack clocks and textures belong to the current stage.
const Population=preload("res://settlement_population.gd")
const Rig=preload("res://wardrobe.gd")
const Names=preload("res://settlement_names.gd")
const Heraldry=preload("res://heraldry.gd")
const Gear=preload("res://equipment_data.gd")
const DogRig=preload("res://expedition/dog_follower_rig.gd")
const DOG_PRICE:=6
const DOG_NAME_LIMIT:=24
const MAX_PARTY:=8
const NEUTRAL_AFFINITY:=.5
const AFFINITY_LABELS:=["Hates you","Dislikes you","Neutral","Likes you","Loves you"]
static func affinity_of(record:Dictionary)->float:
	var raw:Variant=record.get("affinity",NEUTRAL_AFFINITY)
	if not (raw is float or raw is int) or not is_finite(float(raw)):return NEUTRAL_AFFINITY
	return clampf(float(raw),0.,1.)
static func affinity_label(value:float)->String:
	return AFFINITY_LABELS[clampi(roundi(value*4.),0,4)]
const ROLES:=["knight","woman","elder","priest","monk","nun","bard","dog"]
const BARD_TITLES:=Names.BARD_TITLES
const CATALOG_PATH:=Names.CATALOG_PATH
const NAME_POOL_PATH:=Names.NAME_POOL_PATH
const PREFIXES:=Names.PREFIXES
const FALLBACK_MEN:=Names.FALLBACK_MEN
const FALLBACK_WOMEN:=Names.FALLBACK_WOMEN
const FEES:={"woman":4,"elder":6,"priest":8,"monk":7,"nun":7,"bard":8}

# Temporary deterministic distribution; the future role design may replace
# these weights without rerolling skills already persisted with a follower.
const SKILLS:=["Combat","Cooking","Mending","Healing","Music"]
static func roll_skills(record:Dictionary)->Array[String]:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(str(record.get("id",""))+"-skills")
	var role:=str(record.get("role",""))
	var result:Array[String]=[]
	if role in ["knight","dog"]:return ["Combat"]
	if role=="bard":return ["Music"]
	if role in ["woman","nun"]:result.append("Cooking")
	elif role in ["elder","monk"] and rng.randf()<.35:result.append("Cooking")
	if rng.randf()<(.6 if role in ["woman","elder","nun"] else .25):result.append("Mending")
	if rng.randf()<(.65 if role in ["nun","monk","priest"] else .3):result.append("Healing")
	if rng.randf()<.2:result.append("Music")
	return result

static func skills_of(record:Dictionary)->Array[String]:
	var result:Array[String]=[]
	if record.get("role","")=="bard":return ["Music"]
	if record.get("role","")=="dog":return ["Combat"]
	if record.get("skills") is Array:
		for skill:String in SKILLS:
			if skill in record.skills or (skill=="Music" and "Bard" in record.skills):result.append(skill)
		return result
	return roll_skills(record)


static func name_pool(female:bool)->Array:return Names.name_pool(female)
static func female_name_role(role:String,look:Dictionary)->bool:return Names.female_name_role(role,look)

static func _pick(rng:RandomNumberGenerator,values:Array)->Variant:
	return values[rng.randi_range(0,values.size()-1)]

static func living(records:Array)->Array:
	return records.filter(func(record):return record is Dictionary and float(record.get("hp",0.))>0.)

static func make_offers(seed_value:int,town:=true,persistent_crests:=false)->Array[Dictionary]:
	var shape:=Population.new()
	shape.rng.seed=seed_value
	var rng:=shape.rng
	var roles:Array=["knight","woman","elder","priest","monk","nun","bard"] if town else ["woman","elder","priest","monk","nun"]
	var result:Array[Dictionary]=[]
	var names:Dictionary={}
	var cognomens:=Names.knight_titles()
	var cognomen_rng:=RandomNumberGenerator.new()
	var name_rng:=RandomNumberGenerator.new()
	name_rng.seed=seed_value ^ 0x4e414d45
	# Use an independent deterministic stream: titles never change preexisting
	# seeded equipment, names, armor or fees.
	cognomen_rng.seed=seed_value ^ 0x714b31
	for i in roles.size():
		var role:String=roles[i]
		var body:String=shape._body(role)
		var look:Dictionary=shape._look_for(role,"",town)
		var given:=Names.pick_name(role,look,names,name_rng)
		# Preserve the appearance RNG stream: the name draw used to occupy
		# one sample, so separate its larger historical pool from clothing.
		if role=="elder":rng.randi()
		rng.randi()
		names[given]=true
		var fee:int=int(FEES.get(role,12))
		if role=="knight":
			# Preserve native randomized equipment and guarantee a clothed,
			# visibly armed follower. Built-in crests do not overwrite
			# the town's ephemeral heraldry or the player's own design.
			look.crest=str(_pick(rng,Heraldry.HOUSES.keys()))
			fee=12+(4 if look.mail_layer!="" else 0)+(8 if look.chest!="" else 0)+(2 if look.head!="" else 0)
		var title:String=""
		if role=="knight":title=str(cognomens.pop_at(cognomen_rng.randi_range(0,cognomens.size()-1)))
		elif role=="bard":title=str(_pick(cognomen_rng,BARD_TITLES))
		var offer:Dictionary={"id":"offer-%d-%d"%[seed_value,i],"name":given,"cognomen":title,"role":role,"body":body,
			"look":look,"combat":role=="knight","hp":100.,"price":fee}
		offer.skills=roll_skills(offer)
		if role=="knight" and persistent_crests:
			# Preserve the exact wandering heraldry even after the settlement
			# rerolls on re-entry or the save is reloaded in a new process.
			offer.crest_origin={"seed":seed_value,"slot":i,"shape":look.crest}
			restore_crest(offer)
		result.append(offer)
	return result

# Tavern kennel stock uses a separate seed stream. Never perturb the seven
# human town or five village resident identities, their fees or equipment.
static func dog_offer(seed_value:int)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value ^ 0x444f474649
	var id:String=DogRig.IDS[rng.randi_range(0,DogRig.IDS.size()-1)]
	return {"id":"dog-offer-%d"%seed_value,"name":"Dog","cognomen":"","role":"dog","body":"dog","look":{"entity":id},"combat":true,"hp":100.,"price":DOG_PRICE,"skills":["Combat"],"name_pending":true}

static func dog_name(raw:String)->String:
	var name:=raw.strip_edges()
	if name.is_empty() or name.length()>DOG_NAME_LIMIT:return ""
	for i in name.length():
		var code:=name.unicode_at(i)
		if code<32 or (code>=127 and code<=159) or (code>=0x2028 and code<=0x202e) or (code>=0x2066 and code<=0x2069):return ""
	return name

static func name_dog(offer:Dictionary,raw:String)->Dictionary:
	var name:=dog_name(raw)
	if offer.get("role","")!="dog" or not validate(offer) or name.is_empty():return {}
	var named:=offer.duplicate(true)
	named.name=name
	named.name_pending=false
	return named

# Legacy hired clergy receive the same bare tonsure as new male clergy.
# This touches only their hair fields, never inventory, skills or identity.
static func restore_clergy_hair(record:Dictionary)->void:
	if record.get("role","") not in ["priest","monk"] or not record.get("look") is Dictionary:return
	record.look.hair=true
	record.look.beard=false
	record.look.tonsure=true
	record.look.very_long_hair=false

static func restore_crest(record:Dictionary)->void:
	var origin:Dictionary=record.get("crest_origin",{})
	if origin.is_empty():return
	var seed_value:int=int(origin.seed)
	var slot:int=int(origin.slot)
	var id:="town-knight-%d-%d"%[seed_value,slot]
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value ^ (0x419c31 + slot*1349)
	record.look.crest=Heraldry.town_crest(slot,rng,str(origin.shape),id)

static func release_offers(offers:Array)->void:
	for offer:Dictionary in offers:
		if offer.has("crest_origin"):
			Heraldry._cache.erase(str(offer.look.crest))

static func label(record:Dictionary)->String:return Names.label(record)

static func validate(record:Dictionary)->bool:
	if record.get("role","")=="dog":
		return record.get("body","")=="dog" and record.get("look") is Dictionary and record.look.get("entity","") in DogRig.IDS and record.look.size()==1 and record.get("id") is String and record.get("name") is String and not dog_name(record.name).is_empty() and record.get("price",0)==DOG_PRICE and bool(record.get("combat",false))
	return record.get("role","") in ROLES and record.get("body","") in ["male","female","elder"] and (record.role!="bard" or record.body=="male") and record.get("look") is Dictionary and record.get("id") is String and record.get("name") is String and record.get("price",0) is int and int(record.price)>0 and bool(record.get("combat",false))==(record.role=="knight")

static func recruit(run:Dictionary,offer:Dictionary)->Dictionary:
	if not validate(offer) or (offer.role=="dog" and bool(offer.get("name_pending",true))):return {}
	var records:Array=run.get_or_add("followers",[])
	if living(records).size()>=MAX_PARTY:return {}
	while records.size()>=MAX_PARTY:
		var dead:=records.find_custom(func(record):return float(record.get("hp",0.))<=0.)
		if dead<0:return {}
		records.remove_at(dead)
	var serial:int=int(run.get("follower_serial",0))
	run.follower_serial=serial+1
	var record:=offer.duplicate(true)
	record.erase("name_pending")
	record.skills=skills_of(offer)
	record.affinity=NEUTRAL_AFFINITY
	record.id="follower-%d"%serial
	records.append(record)
	return record
