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
const ALLOWED:=["bandit","dragon","drake","bear","boar","wolf","wolf_brown","wolf_black","wolf_white","dog","dog_brown","dog_black","dog_white","dog_blond","giant_snake","king_cobra","two_legged_snake","winged_snake","giant_rat","giant_rat_grey","giant_rat_black","giant_rat_white","giant_toad","bat_swarm","tranes"]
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
	"bear":"strong","dragon":"strong","drake":"strong","tranes":"medium",
}
const REGIONAL_LABELS={
	"bandits":"Bandits","brigands_dogs":"Bandits and dogs","wolves":"Wolves","rats":"Rats","bear":"Bear",
	"boars":"Boars","snakes":"Snakes","toads":"Giant toads","feral_dogs":"Feral dogs","bats":"Bat swarms",
	"dragon":"Amphisbaena","drake":"Drake","tranes":"Tranes",
}

static func regional_choices(terrain:String,tranes_enabled:=false)->Array:
	var choices:Array=REGIONAL.get(terrain,REGIONAL.plains).keys()
	if tranes_enabled and terrain=="forest":choices.append("tranes")
	return choices

static func regional_theme(seed_value:int,terrain:String,chosen:="",tranes_enabled:=false)->String:
	var weights:Dictionary=REGIONAL.get(terrain,REGIONAL.plains)
	if weights.has(chosen):return chosen
	# Explicit new encounter opt-in; its independent 4% forest draw
	# never shifts the old family RNG or any already-open saved encounter.
	if tranes_enabled and terrain=="forest" and (chosen=="tranes" or (chosen.is_empty() and _rng(seed_value,0x7472616e).randi_range(0,99)<4)):return "tranes"
	var rng:=_rng(seed_value,0x72656735)
	var roll:=rng.randi_range(0,99)
	for key:String in weights:
		roll-=int(weights[key])
		if roll<0:return key
	return str(weights.keys()[0])

static func generate_regional(seed_value:int,terrain:String,chosen:="",coat_variants:=true,serpent_groups:=true,tranes_enabled:=false)->Dictionary:
	var theme:=regional_theme(seed_value,terrain,chosen,tranes_enabled)
	return generate(seed_value,terrain,str(REGIONAL_MODES[theme]),coat_variants,theme,["giant_snake"] if terrain=="plains" else SNAKES,serpent_groups)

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

static func generate(seed_value:int,terrain:String,mode:String,coat_variants:=false,theme_override:="",snake_species:Array=SNAKES,serpent_groups:=false)->Dictionary:
	var rng:=_rng(seed_value,0x77696c64)
	if terrain not in MEDIUM:terrain="plains"
	if mode not in MODES:mode=difficulty(seed_value)
	var foes:Array=[]
	var theme:=""
	match mode:
		"strong":
			theme=theme_override if not theme_override.is_empty() else _pick(rng,STRONG[terrain])
			_add(foes,theme)
			# A rare forest dragon may hunt alone or have two serpent
			# companions. The independent roll does not change the dragon
			# selection/health stream or any other family.
			if serpent_groups and terrain=="forest" and theme in ["dragon","drake"]:
				var companions:=_rng(seed_value,0x736e6b39)
				if companions.randi_range(0,1)==0:
					for i in 2:_add(foes,_pick(companions,snake_species),.85)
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
				"tranes":
					for i in rng.randi_range(2,3):_add(foes,"tranes")
				"snakes":
					var main:=_pick(rng,snake_species)
					var count:=rng.randi_range(2,4)
					# Cap the combined family without rerolling old two/three
					# member rosters or changing which snakes are retained.
					if serpent_groups:count=mini(count,3)
					for i in count:_add(foes,main if i==0 or rng.randf()<.75 else _pick(rng,snake_species),.85)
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
const CROW_CHANCE:={"road":28,"plains":22,"forest":17}
const ACTOR_LIMIT:=12

static func is_incidental_source(foe:Dictionary)->bool:
	return bool(foe.get("incidental_wildlife",false)) or str(foe.get("sprite",""))=="killer_hare" and str(foe.get("id","")).begins_with("ambient_")

static func primary_foes(plan:Dictionary)->Array:
	return plan.enemies.filter(func(foe):return not is_incidental_source(foe))

static func allowed_encounter_sprite(id:String)->bool:
	return id in ALLOWED or id in AMBIENT_IDS or id in ["killer_hare","crow"]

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

static func place_incidental(seed_value:int,terrain:String,foes:Array,entry:Vector2,clear_area:Rect2,crows:=false)->Array:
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
		# Never replace the rare aggressive easter egg. Draw the optional
		# carrion bird after all prior draws from an independent stream.
		if crows and species!="killer_hare" and _rng(seed_value,0x63726f77+i).randi_range(0,99)<int(CROW_CHANCE.get(terrain,22)):
			species="crow"
		var record:Dictionary={"id":"ambient_%d_%02d"%[seed_value,i],"position":point,"sprite":species,"kind":"wild beast","hp_scale":1.,"incidental_wildlife":species!="killer_hare"}
		if species=="killer_hare":
			# Broad central ground guarantees a reachable, unoccluded
			# adjacent bone pile and irregular blood pools (not a collider).
			var site:Vector2=point+Vector2(60. if rng.randf()<.5 else -60.,12.)
			var safe:=clear_area.grow(-54.)
			record.ambush_site=site.clamp(safe.position,safe.end).snapped(Vector2(2,2))
		result.append(record)
	return result

# Three unequal, torn-edged native silhouettes. Rows are in native texels;
# widening happens by authoring additional cells, never scaling old stains.
const AMBUSH_POOL_ROWS:=[
	[Vector2i(-4,1),Vector2i(-7,4),Vector2i(-9,6),Vector2i(-8,8),Vector2i(-10,9),Vector2i(-9,7),Vector2i(-7,8),Vector2i(-5,5),Vector2i(-2,3)],
	[Vector2i(-2,4),Vector2i(-6,6),Vector2i(-7,9),Vector2i(-9,8),Vector2i(-8,10),Vector2i(-9,9),Vector2i(-6,7),Vector2i(-7,4),Vector2i(-3,2),Vector2i(-1,1)],
	[Vector2i(-4,1),Vector2i(-5,5),Vector2i(-8,7),Vector2i(-10,6),Vector2i(-9,9),Vector2i(-7,10),Vector2i(-8,8),Vector2i(-6,7),Vector2i(-4,3)],
]
const BONE_PILE_PATH:="res://art/dungeon_props/bone_pile.png"
static var bone_pile_rows:Array[Dictionary]=[]

# Convert the standalone pigment asset to horizontal spans only once,
# reusing the paired Paving ground-mark renderer and native contact index.
static func _bone_rows()->Array[Dictionary]:
	if not bone_pile_rows.is_empty():return bone_pile_rows
	var image:Image=load(BONE_PILE_PATH).get_image()
	var pivot:=Vector2(image.get_width()/2,image.get_height()/2)*2.
	for y in image.get_height():
		var x:=0
		while x<image.get_width():
			var pigment:=image.get_pixel(x,y)
			var end:=x+1
			while end<image.get_width() and image.get_pixel(end,y)==pigment:end+=1
			if pigment.a>0.:
				bone_pile_rows.append({"rect":Rect2(Vector2(x,y)*2.-pivot,Vector2(end-x,1)*2.),"color":pigment,"decorative":true})
			x=end
	return bone_pile_rows

static func ambush_marks(seed_value:int,foes:Array)->Array[Dictionary]:
	var marks:Array[Dictionary]=[]
	for foe:Dictionary in foes:
		if not foe.has("ambush_site"):continue
		var rng:=_rng(seed_value,hash(str(foe.id))^0x626f6e65)
		var at:Vector2=foe.ambush_site
		var offsets:=[Vector2(-30,-12),Vector2(28,16),Vector2(12,-24)]
		for i in AMBUSH_POOL_ROWS.size():
			var rows:Array=AMBUSH_POOL_ROWS[i]
			var center:Vector2=(at+offsets[i]).snapped(Vector2(2,2))
			var reverse:=rng.randi_range(0,1)==1
			for y in rows.size():
				var bounds:Vector2i=rows[y]
				if reverse:bounds=Vector2i(-bounds.y,-bounds.x)
				var rect:=Rect2(center+Vector2(bounds.x,y-rows.size()/2)*2.,Vector2(bounds.y-bounds.x+1,1)*2.)
				marks.append({"rect":rect,"color":Color("64171b",.88)})
				# Dark irregular interior pools, not repeated alternating stripes.
				if y in [2,3,4,5,6]:
					var inset:=rng.randi_range(2,4)
					var left:=bounds.x+inset
					var right:=bounds.y-rng.randi_range(2,5)
					if right>left:
						marks.append({"rect":Rect2(center+Vector2(left,y-rows.size()/2)*2.,Vector2(right-left+1,1)*2.),"color":Color("50191b",.80)})
		for row:Dictionary in _bone_rows():
			var mark:=row.duplicate()
			var rect:Rect2=mark.rect
			rect.position+=at.snapped(Vector2(2,2))
			mark.rect=rect
			marks.append(mark)
	return marks
