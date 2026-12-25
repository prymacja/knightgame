extends RefCounted
# Historical naming and display rules shared by residents and recruitment.
const Hair=preload("res://long_hair_art.gd")
const BARD_TITLES:=["The Musician","The Bard","The Merrymaker","The Poet","The Minstrel","The Singer"]
const CATALOG_PATH:="res://data/character_creator.json"
const NAME_POOL_PATH:="res://data/hire_names.json"
const PREFIXES:={"knight":"Sir","priest":"Father","monk":"Brother","nun":"Sister","bishop":"Bishop"}
const FALLBACK_MEN:=["Adalbert","Benedict","Hugh","Martin","Peter","Thomas","Stephen","Matthew","Nicholas","Gregory","Anselm","Simon","Andrew","Edmund","Herman","Bernard"]
const FALLBACK_WOMEN:=["Agnes","Cecilia","Matilda","Margaret","Clare","Isabel","Adelaide","Brigid","Agatha","Barbara","Elizabeth","Katherine","Lucy","Joan"]

static var historical_names:Dictionary={}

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

static func knight_titles()->Array:
	var catalog:Variant=JSON.parse_string(FileAccess.get_file_as_string(CATALOG_PATH))
	var titles:Array=catalog.get("cognomens",{}).get("generic",[]).duplicate() if catalog is Dictionary else []
	return titles if titles.size()>=3 else ["The Brave","The Bold","The Guard"]

static func pick_name(role:String,look:Dictionary,used:Dictionary,rng:RandomNumberGenerator)->String:
	var pool:=name_pool(female_name_role(role,look))
	var choices:=pool.filter(func(n):return not used.has(n))
	var available:=choices if not choices.is_empty() else pool
	return str(available[rng.randi_range(0,available.size()-1)])

static func label(record:Dictionary)->String:
	var given:=str(record.get("name",""))
	var role:=str(record.get("role",""))
	var prefix:=str(PREFIXES.get(role,""))
	var title:=str(record.get("cognomen","")) if role in ["knight","bard"] else ""
	return ("%s %s %s"%[prefix,given,title]).strip_edges()

