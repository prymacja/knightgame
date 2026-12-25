extends RefCounted
## Versioned, seed-local wilderness roster. Families are selected as a
## plausible hunting party rather than independent unrelated spawn rolls.
## Strength classes describe the composition, not a global stat slider.
const Kind=preload("res://enemy_kind.gd")
const MODES:=["strong","medium","swarm"]
const WOLVES:=["wolf","wolf_brown","wolf_black","wolf_white"]
const RATS:=["giant_rat","giant_rat_grey","giant_rat_black","giant_rat_white"]
const COAT_WEIGHTS:=[50,30,15,5]
const DOGS:=["dog","dog_brown","dog_black","dog_white","dog_blond"]
const SNAKES:=["giant_snake","giant_snake","king_cobra","two_legged_snake","winged_snake"]
const ALLOWED:=["bandit","dragon","drake","bear","boar","wolf","wolf_brown","wolf_black","wolf_white","dog","dog_brown","dog_black","dog_white","dog_blond","giant_snake","king_cobra","two_legged_snake","winged_snake","giant_rat","giant_rat_grey","giant_rat_black","giant_rat_white","giant_toad","bat_swarm"]
const MEDIUM:={
	"road":["bandits","bandits","bandits","brigands_dogs","brigands_dogs","wolves","boars","snakes"],
	"forest":["wolves","wolves","wolves","boars","boars","bandits","brigands_dogs","snakes"],
	"plains":["wolves","wolves","boars","boars","snakes","snakes","bandits","brigands_dogs"],
}
const SWARMS:={
	"road":["rats","rats","rats","rats","feral_dogs"],
	"forest":["rats","rats","rats","toads","bats"],
	"plains":["rats","rats","rats","rats","toads"],
}
const STRONG:={
	"road":["bear","bear","bear","dragon","drake"],
	"forest":["bear","bear","bear","bear","dragon","drake"],
	"plains":["bear","bear","dragon","dragon","drake"],
}

# Version-five regional encounter weights, normalized to 100 per
# environment. Pick a family first, then its established count/HP tier.
# This intentionally leaves the older v2/v3 difficulty-first seeds intact.
const REGIONAL={
	"road":{"bandits":52,"brigands_dogs":35,"wolves":6,"rats":5,"bear":2},
	"plains":{"wolves":21,"boars":21,"snakes":21,"toads":10,"feral_dogs":10,"rats":10,"bandits":5,"brigands_dogs":2},
	"forest":{"wolves":25,"boars":18,"snakes":24,"bear":12,"toads":7,"feral_dogs":6,"bats":4,"dragon":3,"drake":1},
}
const REGIONAL_MODES={
	"bandits":"medium","brigands_dogs":"medium","wolves":"medium","boars":"medium","snakes":"medium",
	"rats":"swarm","feral_dogs":"swarm","toads":"swarm","bats":"swarm",
	"bear":"strong","dragon":"strong","drake":"strong",
}
const REGIONAL_LABELS={
	"bandits":"Bandits","brigands_dogs":"Bandits and dogs","wolves":"Wolves","rats":"Rats","bear":"Bear",
	"boars":"Boars","snakes":"Snakes","toads":"Giant toads","feral_dogs":"Feral dogs","bats":"Bat swarms",
	"dragon":"Amphisbaena","drake":"Drake",
}

static func regional_choices(terrain:String)->Array:
	return REGIONAL.get(terrain,REGIONAL.plains).keys()

static func regional_theme(seed_value:int,terrain:String,chosen:="")->String:
	var weights:Dictionary=REGIONAL.get(terrain,REGIONAL.plains)
	if weights.has(chosen):return chosen
	var rng:=_rng(seed_value,0x72656735)
	var roll:=rng.randi_range(0,99)
	for key:String in weights:
		roll-=int(weights[key])
		if roll<0:return key
	return str(weights.keys()[0])

static func generate_regional(seed_value:int,terrain:String,chosen:="",coat_variants:=true)->Dictionary:
	var theme:=regional_theme(seed_value,terrain,chosen)
	return generate(seed_value,terrain,str(REGIONAL_MODES[theme]),coat_variants,theme,["giant_snake"] if terrain=="plains" else SNAKES)

static func _rng(seed_value:int,salt:int)->RandomNumberGenerator:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(seed_value,salt))
	return rng

static func difficulty(seed_value:int)->String:
	var roll:=_rng(seed_value,0x64696666).randf()
	return "strong" if roll<.26 else ("medium" if roll<.73 else "swarm")

static func _pick(rng:RandomNumberGenerator,values:Array)->String:
	return str(values[rng.randi_range(0,values.size()-1)])

static func _add(foes:Array,sprite:String,scale:=1.)->void:
	var kind:="bandit" if sprite=="bandit" else (sprite if sprite in ["dragon","drake"] else "wild beast")
	var spec:Dictionary={"sprite":sprite,"kind":kind,"hp_scale":scale}
	if sprite=="bandit":spec.merge({"bandit_depth":0,"bandit_grade_cap":0})
	foes.append(spec)

static func generate(seed_value:int,terrain:String,mode:String,coat_variants:=false,theme_override:="",snake_species:Array=SNAKES)->Dictionary:
	var rng:=_rng(seed_value,0x77696c64)
	if terrain not in MEDIUM:terrain="plains"
	if mode not in MODES:mode=difficulty(seed_value)
	var foes:Array=[]
	var theme:=""
	match mode:
		"strong":
			theme=theme_override if not theme_override.is_empty() else _pick(rng,STRONG[terrain])
			_add(foes,theme)
		"medium":
			theme=theme_override if not theme_override.is_empty() else _pick(rng,MEDIUM[terrain])
			match theme:
				"bandits":
					for i in rng.randi_range(2,3):_add(foes,"bandit",rng.randf_range(.55,.70))
				"brigands_dogs":
					for i in rng.randi_range(1,2):_add(foes,"bandit",rng.randf_range(.55,.65))
					for i in rng.randi_range(2,3):_add(foes,_pick(rng,DOGS),.9)
				"wolves":
					for i in rng.randi_range(3,5):_add(foes,_pick(rng,WOLVES))
				"boars":
					for i in rng.randi_range(2,3):_add(foes,"boar",.85)
				"snakes":
					var main:=_pick(rng,snake_species)
					for i in rng.randi_range(2,4):_add(foes,main if i==0 or rng.randf()<.75 else _pick(rng,snake_species),.85)
		"swarm":
			theme=theme_override if not theme_override.is_empty() else _pick(rng,SWARMS[terrain])
			match theme:
				"rats":
					for i in rng.randi_range(7,12):_add(foes,"giant_rat",rng.randf_range(.56,.72))
				"feral_dogs":
					for i in rng.randi_range(6,9):_add(foes,_pick(rng,DOGS),.70)
				"toads":
					for i in rng.randi_range(6,9):_add(foes,"giant_toad",.60)
				"bats":
					# Each entry is itself a whole cloud, not an individual bat.
					for i in rng.randi_range(4,6):_add(foes,"bat_swarm",.85)
	if coat_variants:_assign_coats(seed_value,theme,foes)
	for i in foes.size():
		var spec:Dictionary=foes[i]
		spec.id="wildlife_%d_%02d"%[seed_value,i]
		if spec.sprite=="bandit":spec.bandit_seed=hash(Vector3i(seed_value,i,0x626e64))
	return {"difficulty":mode,"theme":theme,"foes":foes}


# Coat selection is deliberately independent of original roster, HP and
# placement streams. Previous active encounter seeds keep their old coats.
static func _weighted_coat(rng:RandomNumberGenerator,ids:Array,excluded:="")->String:
	var total:=0
	for i in ids.size():
		if ids[i]!=excluded:total+=COAT_WEIGHTS[i]
	var roll:=rng.randi_range(0,total-1)
	for i in ids.size():
		if ids[i]==excluded:continue
		roll-=COAT_WEIGHTS[i]
		if roll<0:return ids[i]
	return ids[0]

static func _assign_coats(seed_value:int,theme:String,foes:Array)->void:
	var rng:=_rng(seed_value,0x636f6174)
	if theme=="rats":
		# Individual rolls create naturalistic mixed swarms.
		for foe:Dictionary in foes:foe.sprite=_weighted_coat(rng,RATS)
	elif theme=="wolves":
		# A related pack usually shares a coat, with at most one different
		# individual; rare coats remain rare even when selected as outliers.
		var dominant:=_weighted_coat(rng,WOLVES)
		for foe:Dictionary in foes:foe.sprite=dominant
		if rng.randf()<.25:
			foes[rng.randi_range(0,foes.size()-1)].sprite=_weighted_coat(rng,WOLVES,dominant)

static func place(roster:Dictionary,anchor:Vector2,axis:Vector2,seed_value:int)->Array:
	var rng:=_rng(seed_value,0x7061636b)
	var foes:Array=roster.foes.duplicate(true)
	if foes.size()==1:foes[0].position=anchor;return foes
	# Seeded irregular packing rather than military ranks: wolves and
	# rats should look like a real group of animals. Every accepted site
	# has a generous individual footprint, and all remain near the pack.
	var count:=foes.size()
	var length:=58. if count<=5 else 94.
	var width:=66. if count<=5 else 104.
	var points:Array[Vector2]=[]
	# A dense greedy packing can get stuck near the last point. Retry
	# the whole small group with a slightly looser footprint rather than
	# routinely falling back to obvious straight ranks for twelve rats.
	for retry in 6:
		points.clear()
		for i in count:
			var point:=Vector2.INF
			for attempt in 100:
				var phi:=rng.randf_range(0.,TAU)
				var disk:=sqrt(rng.randf())
				var candidate:Vector2=(anchor+axis*cos(phi)*(length+3.*retry)*disk+axis.orthogonal()*sin(phi)*(width+4.*retry)*disk).snapped(Vector2(2,2))
				var clear:=true
				for j in points.size():
					if candidate.distance_to(points[j])<maxf(39.,radius(foes[i].sprite)+radius(foes[j].sprite)+12.):clear=false;break
				if clear:point=candidate;break
			if not point.is_finite():break
			points.append(point)
		if points.size()==count:break
	if points.size()==count:
		for i in count:foes[i].position=points[i]
		return foes
	# Bounded deterministic fallback guarantees the requested population;
	# never silently discard the twelfth rat after a crowded random roll.
	var cols:=4 if count>=7 else mini(3,count)
	var rows:=ceili(float(count)/float(cols))
	for i in count:
		var row:=i/cols
		var row_count:=mini(cols,count-row*cols)
		var side:=(float(i%cols)-float(row_count-1)*.5)*50.+rng.randf_range(-6.,6.)
		var front:=(float(row)-float(rows-1)*.5)*48.+rng.randf_range(-6.,6.)
		foes[i].position=(anchor+axis*front+axis.orthogonal()*side).snapped(Vector2(2,2))
	return foes

static func radius(sprite:String)->float:
	return float(Kind.profile(sprite).get("radius",18. if sprite=="dragon" else 13.))

# Incidental huntable wildlife is an independent v8 overlay, never a new
# difficulty family. Twelve ordinary hostiles always retain all slots.
const AMBIENT_CHANCE:={"road":12,"plains":30,"forest":38}
const AMBIENT_SPECIES:={"road":[65,25,10],"plains":[50,32,18],"forest":[40,40,20]}
const AMBIENT_IDS:=["hare","doe","stag"]
const ACTOR_LIMIT:=12

static func is_incidental_source(foe:Dictionary)->bool:
	return bool(foe.get("incidental_wildlife",false)) or str(foe.get("sprite",""))=="killer_hare" and str(foe.get("id","")).begins_with("ambient_")

static func primary_foes(plan:Dictionary)->Array:
	return plan.enemies.filter(func(foe):return not is_incidental_source(foe))

static func allowed_encounter_sprite(id:String)->bool:
	return id in ALLOWED or id in AMBIENT_IDS or id=="killer_hare"

static func ambient_species(rng:RandomNumberGenerator,terrain:String)->String:
	var roll:=rng.randi_range(0,99)
	var weights:Array=AMBIENT_SPECIES.get(terrain,AMBIENT_SPECIES.plains)
	for i in weights.size():
		roll-=int(weights[i])
		if roll<0:return AMBIENT_IDS[i]
	return "stag"

# Called only after a normal hare has been selected and its spawn site
# actually exists. A discrete integer draw gives one of precisely 100.
static func hare_variant(rng:RandomNumberGenerator)->String:
	return "killer_hare" if rng.randi_range(0,99)==0 else "hare"

static func place_incidental(seed_value:int,terrain:String,foes:Array,entry:Vector2,clear_area:Rect2)->Array:
	var remaining:=ACTOR_LIMIT-foes.size()
	if remaining<=0 or clear_area.size.x<180. or clear_area.size.y<160.:return []
	var rng:=_rng(seed_value,0x77696c38)
	if rng.randi_range(0,99)>=int(AMBIENT_CHANCE.get(terrain,AMBIENT_CHANCE.plains)):return []
	var count:=mini(remaining,2 if terrain!="road" and rng.randf()<.28 else 1)
	var result:Array=[]
	# Placement happens before species selection and reserves the largest
	# deer radius; every selected hare has a real site before its 1% draw.
	var inside:=clear_area.grow(-75.)
	for i in count:
		var point:=Vector2.INF
		for attempt in 100:
			var candidate:=Vector2(rng.randf_range(inside.position.x,inside.end.x),rng.randf_range(inside.position.y,inside.end.y)).snapped(Vector2(2,2))
			if candidate.distance_to(entry)<180.:continue
			if foes.any(func(foe):return candidate.distance_to(foe.position)<maxf(105.,radius(foe.sprite)+48.)):continue
			if result.any(func(animal):return candidate.distance_to(animal.position)<100.):continue
			point=candidate;break
		if not point.is_finite():continue
		var species:=ambient_species(rng,terrain)
		if species=="hare":species=hare_variant(rng)
		var record:Dictionary={"id":"ambient_%d_%02d"%[seed_value,i],"position":point,"sprite":species,"kind":"wild beast","hp_scale":1.,"incidental_wildlife":species!="killer_hare"}
		if species=="killer_hare":
			# Broad central ground guarantees a reachable, unoccluded
			# adjacent bone pile and small blood pools (not a collider).
			record.ambush_site=point+Vector2(44. if rng.randf()<.5 else -44.,12.)
		result.append(record)
	return result

# Existing Paving pigment/material marks at exact native two-unit pitch.
# A damaged little pile of yellowed coarse bones over three irregular
# separate puddles, not a second loot/prop source.
static func ambush_marks(seed_value:int,foes:Array)->Array[Dictionary]:
	var marks:Array[Dictionary]=[]
	for foe:Dictionary in foes:
		if not foe.has("ambush_site"):continue
		var rng:=_rng(seed_value,hash(str(foe.id))^0x626f6e65)
		var at:Vector2=foe.ambush_site
		for offset:Vector2 in [Vector2(-20,-8),Vector2(14,8),Vector2(6,-14)]:
			var radius_x:=rng.randi_range(6,10)
			var radius_y:=rng.randi_range(4,6)
			for y in range(-radius_y,radius_y+1,2):
				var half:=sqrt(maxf(0.,1.-pow(float(y)/float(radius_y+1),2.)))*radius_x
				var width:=maxf(2.,2.*half+rng.randf_range(-2.,2.))
				var size:=Vector2(width,2.).snapped(Vector2(2,2))
				var p:Vector2=(at+offset+Vector2(0,y)-size*.5).snapped(Vector2(2,2))
				marks.append({"rect":Rect2(p,size),"color":Color("64171b",.85) if y%4==0 else Color("50191b",.88)})
		for i in 12:
			var center:Vector2=(at+Vector2(rng.randf_range(-12.,12.),rng.randf_range(-8.,8.))).snapped(Vector2(2,2))
			var direction:=Vector2.from_angle(rng.randf_range(0.,TAU))
			var length:=rng.randi_range(2,4)
			var ink:=Color("ad9971").darkened(rng.randf_range(.05,.29))
			var cells:Dictionary={}
			for j in range(-length,length+1):
				var pixel:Vector2=(center+direction*float(j)*2.).snapped(Vector2(2,2))
				cells[pixel]=ink
				if abs(j)==length:cells[pixel+direction.orthogonal().snapped(Vector2.ONE)*2.]=ink.darkened(.12)
			for pixel:Vector2 in cells:
				marks.append({"rect":Rect2(pixel,Vector2(2,2)),"color":cells[pixel],"decorative":true})
	return marks
