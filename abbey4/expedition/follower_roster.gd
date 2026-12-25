extends RefCounted
# Recruitment is a run-owned, serialization-safe roster. Runtime positions,
# pose caches, attack clocks and textures belong to the current stage.
const Population=preload("res://settlement_population.gd")
const Rig=preload("res://wardrobe.gd")
const Hair=preload("res://long_hair_art.gd")
const Heraldry=preload("res://heraldry.gd")
const Gear=preload("res://equipment_data.gd")
const MAX_PARTY:=8
const NEUTRAL_AFFINITY:=.5
const AFFINITY_LABELS:=["Hates you","Dislikes you","Neutral","Likes you","Loves you"]
static func affinity_of(record:Dictionary)->float:
	var raw:Variant=record.get("affinity",NEUTRAL_AFFINITY)
	if not (raw is float or raw is int) or not is_finite(float(raw)):return NEUTRAL_AFFINITY
	return clampf(float(raw),0.,1.)
static func affinity_label(value:float)->String:
	return AFFINITY_LABELS[clampi(roundi(value*4.),0,4)]
const ROLES:=["knight","woman","elder","priest","monk","nun","bard"]
const BARD_TITLES:=["The Musician","The Bard","The Merrymaker","The Poet","The Minstrel","The Singer"]
const CATALOG_PATH:="res://data/character_creator.json"
const NAME_POOL_PATH:="res://data/hire_names.json"
const PREFIXES:={"knight":"Sir","priest":"Father","monk":"Brother","nun":"Sister"}
const FALLBACK_MEN:=["Adalbert","Benedict","Hugh","Martin","Peter","Thomas","Stephen","Matthew","Nicholas","Gregory","Anselm","Simon","Andrew","Edmund","Herman","Bernard"]
const FALLBACK_WOMEN:=["Agnes","Cecilia","Matilda","Margaret","Clare","Isabel","Adelaide","Brigid","Agatha","Barbara","Elizabeth","Katherine","Lucy","Joan"]
const FEES:={"woman":4,"elder":6,"priest":8,"monk":7,"nun":7,"bard":8}

static var historical_names:Dictionary={}
# Temporary deterministic distribution; the future role design may replace
# these weights without rerolling skills already persisted with a follower.
const SKILLS:=["Combat","Cooking","Mending","Healing","Music"]
static func roll_skills(record:Dictionary)->Array[String]:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(str(record.get("id",""))+"-skills")
	var role:=str(record.get("role",""))
	var result:Array[String]=[]
	if role=="knight":return ["Combat"]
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
	if record.get("skills") is Array:
		for skill:String in SKILLS:
			if skill in record.skills or (skill=="Music" and "Bard" in record.skills):result.append(skill)
		return result
	return roll_skills(record)


static func name_pool(female:bool)->Array:
	if historical_names.is_empty():
		var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(NAME_POOL_PATH))
		if parsed is Dictionary:historical_names=parsed
	var key:="female" if female else "male"
	var pool:Variant=historical_names.get(key,[])
	return pool if pool is Array and not pool.is_empty() else (FALLBACK_WOMEN if female else FALLBACK_MEN)

static func female_name_role(role:String,look:Dictionary)->bool:
	# The elderly body is shared by sexes; its chosen hairstyle carries
	# the intended gender, rather than mistakenly naming every elder female.
	return role in ["woman","nun"] or (role=="elder" and Hair.STYLES.has(look.get("hairstyle","")))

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
	var catalog:Variant=JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	var cognomens:Array=catalog.get("cognomens",{}).get("generic",[]).duplicate() if catalog is Dictionary else []
	if cognomens.size()<3:cognomens=["The Brave","The Bold","The Guard"]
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
		var female:=female_name_role(role,look)
		var pool:=name_pool(female)
		var choices:=pool.filter(func(n):return not names.has(n))
		var given:String=_pick(name_rng,choices if not choices.is_empty() else pool)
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

static func label(record:Dictionary)->String:
	var given:=str(record.get("name",""))
	var role:=str(record.get("role",""))
	var prefix:=str(PREFIXES.get(role,""))
	var title:=str(record.get("cognomen","")) if role in ["knight","bard"] else ""
	return ("%s %s %s"%[prefix,given,title]).strip_edges()

static func validate(record:Dictionary)->bool:
	return record.get("role","") in ROLES and record.get("body","") in ["male","female","elder"] and (record.role!="bard" or record.body=="male") and record.get("look") is Dictionary and record.get("id") is String and record.get("name") is String and record.get("price",0) is int and int(record.price)>0 and bool(record.get("combat",false))==(record.role=="knight")

static func recruit(run:Dictionary,offer:Dictionary)->Dictionary:
	if not validate(offer):return {}
	var records:Array=run.get_or_add("followers",[])
	if living(records).size()>=MAX_PARTY:return {}
	while records.size()>=MAX_PARTY:
		var dead:=records.find_custom(func(record):return float(record.get("hp",0.))<=0.)
		if dead<0:return {}
		records.remove_at(dead)
	var serial:int=int(run.get("follower_serial",0))
	run.follower_serial=serial+1
	var record:=offer.duplicate(true)
	record.skills=skills_of(offer)
	record.affinity=NEUTRAL_AFFINITY
	record.id="follower-%d"%serial
	records.append(record)
	return record
