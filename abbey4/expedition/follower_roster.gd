extends RefCounted
# Recruitment is a run-owned, serialization-safe roster. Runtime positions,
# pose caches, attack clocks and textures belong to the current stage.
const Population=preload("res://settlement_population.gd")
const Rig=preload("res://wardrobe.gd")
const Hair=preload("res://long_hair_art.gd")
const Heraldry=preload("res://heraldry.gd")
const Gear=preload("res://equipment_data.gd")
const MAX_PARTY:=8
const ROLES:=["knight","woman","elder","priest","monk","nun"]
const LABELS:={"knight":"Knight","woman":"Peasant woman","elder":"Elderly woman","priest":"Priest","monk":"Monk","nun":"Nun"}
const MEN:=["Adalbert","Benedict","Hugh","Martin","Peter","Thomas","Stephen","Matthew","Nicholas","Gregory","Anselm","Simon","Andrew","Edmund","Herman","Bernard"]
const WOMEN:=["Agnes","Cecilia","Matilda","Margaret","Clare","Isabel","Adelaide","Brigid","Agatha","Barbara","Elizabeth","Katherine","Lucy","Joan"]
const FEES:={"woman":4,"elder":6,"priest":8,"monk":7,"nun":7}

static func _pick(rng:RandomNumberGenerator,values:Array)->Variant:
	return values[rng.randi_range(0,values.size()-1)]

static func living(records:Array)->Array:
	return records.filter(func(record):return record is Dictionary and float(record.get("hp",0.))>0.)

static func make_offers(seed_value:int)->Array[Dictionary]:
	var shape:=Population.new()
	shape.rng.seed=seed_value
	var rng:=shape.rng
	var roles:Array=["knight","knight","knight","woman","elder","priest","monk","nun"]
	var result:Array[Dictionary]=[]
	var names:Dictionary={}
	for i in roles.size():
		var role:String=roles[i]
		var body:String=shape._body(role)
		var look:Dictionary=shape._look_for(role)
		if role=="elder":look.hairstyle=_pick(rng,Hair.STYLES.keys())
		var female:=role in ["woman","elder","nun"]
		var pool:=WOMEN if female else MEN
		var choices:=pool.filter(func(n):return not names.has(n))
		var given:String=_pick(rng,choices if not choices.is_empty() else pool)
		names[given]=true
		var fee:int=int(FEES.get(role,12))
		if role=="knight":
			# Preserve native randomized equipment and guarantee a clothed,
			# visibly armed follower. Built-in crests do not overwrite
			# the town's ephemeral heraldry or the player's own design.
			look.crest=str(_pick(rng,Heraldry.HOUSES.keys()))
			if i==0:
				look.chest=""
				look.mail_layer=""
				look.padding_layer="gambeson"
			elif i==1:
				look.chest=""
				look.mail_layer="mail"
			else:look.chest="chestplate"
			fee=12+(4 if look.mail_layer!="" else 0)+(8 if look.chest!="" else 0)+(2 if look.head!="" else 0)
		result.append({"id":"offer-%d-%d"%[seed_value,i],"name":given,"role":role,"body":body,
			"look":look,"combat":role=="knight","hp":100.,"price":fee})
	return result

static func label(record:Dictionary)->String:
	var result:="%s  |  %s"%[record.name,LABELS.get(record.role,"Follower")]
	if record.combat:
		var look:Dictionary=record.look
		var weapons:Array=[]
		for hand in [look.get("right_arm",""),look.get("left_arm","")]:
			if Gear.ITEMS.has(hand):weapons.append(str(Gear.ITEMS[hand].label))
		var armor:String=str(look.get("chest",""))
		if armor=="": armor=str(look.get("mail_layer",""))
		if armor=="": armor=str(look.get("padding_layer",""))
		if Gear.ITEMS.has(armor):weapons.append(str(Gear.ITEMS[armor].label))
		if not weapons.is_empty():result+="  |  "+", ".join(weapons)
	return result

static func validate(record:Dictionary)->bool:
	return record.get("role","") in ROLES and record.get("body","") in ["male","female","elder"] and record.get("look") is Dictionary and record.get("id") is String and record.get("name") is String and record.get("price",0) is int and int(record.price)>0 and bool(record.get("combat",false))==(record.role=="knight")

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
	record.id="follower-%d"%serial
	records.append(record)
	return record
