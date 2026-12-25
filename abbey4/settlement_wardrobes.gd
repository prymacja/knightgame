extends RefCounted

## Independent weighted *complete* wardrobe sets. Roles stay separate
## from social dress (never infer faith, health or hostility from a hat).
## Integer weights and a caller-owned RNG make sampling reproducible.
const Male=preload("res://wardrobe.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
const Cloth=preload("res://natural_cloth.gd")
const Garments=preload("res://garment_art.gd")
const WHITE_COWL:=Color("d4c8ae")
const BLACK:=Color("393735")
const HABITS:=["black","brown","white"]
const DECORATIVE_HATS:=["bycocket","straw_hat","calotte","pileus_cornutus","skullcap"]
# Entries are mutually exclusive outfit/headwear choices, not independent
# rolls that produce invisible/illegal layers. Optional down-cowl and
# mantle choices can be added only to compatible head/garment sets.
const TOWN_SETS:={"man":[["burgher_man",82],["peasant_man",18]],"woman":[["burgher_woman",82],["peasant_woman",18]]}
const VILLAGE_SETS:={"man":[["peasant_man",100]],"woman":[["peasant_woman",100]]}
const PEASANT_MAN_HEAD:=[["bare",16],["hood_up",25],["hood_down",25],["cap",10],["straw_hat",12],["bycocket",3],["calotte",2],["skullcap",7]]
const PEASANT_WOMAN_HEAD:=[["bare",17],["hood_up",25],["hood_down",25],["veil",10],["straw_hat",14],["bycocket",3],["calotte",3],["skullcap",3]]
const BURGHER_MAN_HEAD:=[["bycocket",49],["calotte",47],["bare",4]]
const BURGHER_WOMAN_HEAD:=[["hennin",25],["embroidered_cap",25],["bycocket",16],["calotte",13],["veil",18],["bare",3]]
const BURGHER_MAN_OUTER:=[["",50],["cape",20],["hood_down",20],["cloak_down",10]]
const BURGHER_WOMAN_OUTER:=[["",85],["cape",10],["hood_down",5]]
const PRIEST_OUTER:=[["",40],["hood_down",30],["cape",17],["cloak_down",13]]
const WOMEN_MATCH_CHANCE:=.85
const BEARDS:=[["none",40],["short",25],["medium",20],["long",15]]

static func weighted(rng:RandomNumberGenerator,rows:Array)->String:
	var total:=0
	for row:Array in rows:total+=int(row[1])
	var value:=rng.randi_range(1,total)
	for row:Array in rows:
		value-=int(row[1])
		if value<=0:return str(row[0])
	return str(rows[-1][0])

static func _pick(rng:RandomNumberGenerator,items:Array)->Variant:return items[rng.randi_range(0,items.size()-1)]
static func _dye(rng:RandomNumberGenerator)->Color:return Cloth.random_dye(rng)

static func _male(rng:RandomNumberGenerator)->Dictionary:
	var look:Dictionary=Male.DEFAULT.duplicate(true)
	look.merge({"skin":0,"tunic":true,"garment":"","cloth":_dye(rng),"hood":"","coif_layer":"","padding_layer":"","mail_layer":"","chest":"","head":"","surcoat":false,"cape":"","right_arm":"","left_arm":"","beard":rng.randf()<.5,"hair":rng.randf()<.9,"crest":""},true)
	look.hood_color=_dye(rng)
	look.hair_color=Color(_pick(rng,Male.BASIC_SWATCHES.hair_color))
	look.beard_color=look.hair_color
	return look

static func _female(rng:RandomNumberGenerator)->Dictionary:
	return {"skin":0,"hair":true,"hairstyle":_pick(rng,Hair.STYLES.keys()),"hair_color":Color(_pick(rng,Hair.SWATCHES)),"garment":"medieval_dress","cloth":_dye(rng),"apron":rng.randf()<.5,"hood":"","hood_color":_dye(rng),"headwear":"","headwear_color":_dye(rng),"veil":false,"veil_color":_dye(rng),"cape":""}

static func _male_head(look:Dictionary,head:String,rng:RandomNumberGenerator)->void:
	if head in DECORATIVE_HATS:
		look.head=head
		if head!="straw_hat":look.decorative_hat_color=_dye(rng)
	elif head in ["hood_up","hood_down","cap"]:look.hood=head

static func _female_head(look:Dictionary,head:String,rng:RandomNumberGenerator)->void:
	if head in DECORATIVE_HATS:
		look.headwear=head
		if head!="straw_hat":look.decorative_hat_color=_dye(rng)
	elif head in ["hennin","embroidered_cap"]:look.headwear=head
	elif head=="veil":look.veil=true
	elif head in ["hood_up","hood_down"]:
		look.hood=head
		if head=="hood_up":
			look.hood_color=WHITE_COWL
			look.veil=true

# Coordinate all selected dyeable head pieces together, without
# recoloring fixed straw, white raised cowl/linings, or the apron.
static func _coordinate_woman(look:Dictionary,rng:RandomNumberGenerator)->void:
	if rng.randf()>=WOMEN_MATCH_CHANCE:return
	if look.headwear in DECORATIVE_HATS and look.headwear!="straw_hat":
		look.decorative_hat_color=look.cloth
	elif look.headwear in ["hennin","embroidered_cap"]:
		look.headwear_color=look.cloth
	if look.veil:look.veil_color=look.cloth
	if look.hood=="hood_down":look.hood_color=look.cloth

static func _outer(look:Dictionary,item:String,dye:Color)->void:
	if item=="hood_down":
		look.hood="hood_down"
		look.hood_color=dye
	elif item=="cape":
		look.cape="cape";look.cape_color=dye
	elif item in ["cloak_down","cloak_up"]:
		look.cape=item;look.cloak_color=dye;look.hood=""

static func _civilian(role:String,town:bool,rng:RandomNumberGenerator,forced_set:="")->Dictionary:
	var table:Dictionary=TOWN_SETS if town else VILLAGE_SETS
	var kind:=forced_set if not forced_set.is_empty() else weighted(rng,table[role])
	var rich:=kind.begins_with("burgher")
	var look:Dictionary
	if role=="man":
		look=_male(rng)
		var head:=weighted(rng,BURGHER_MAN_HEAD if rich else PEASANT_MAN_HEAD)
		_male_head(look,head,rng)
		if rich:
			look.garment="fine_tunic" if rng.randf()<.82 else ""
			_outer(look,weighted(rng,BURGHER_MAN_OUTER),_dye(rng))
	else:
		look=_female(rng)
		_female_head(look,weighted(rng,BURGHER_WOMAN_HEAD if rich else PEASANT_WOMAN_HEAD),rng)
		if rich:
			look.garment="fine_dress" if rng.randf()<.82 else "medieval_dress"
			look.apron=rng.randf()<.08
			var outer:=weighted(rng,BURGHER_WOMAN_OUTER)
			# Existing integrated crowns already include a wimple, never
			# stack another head cloth. Convert that rare mantle to a cape.
			if outer=="hood_down" and look.headwear in ["hennin","embroidered_cap"]:outer="cape"
			_outer(look,outer,_dye(rng))
		_coordinate_woman(look,rng)
	look.wardrobe_set=kind
	return look

static func _elder(rng:RandomNumberGenerator,town:bool,bishop:bool)->Dictionary:
	var female:=not bishop and rng.randf()<.5
	var look:Dictionary={"skin":0,"garment":"bishop_vestments" if bishop else "coat","staff":"crozier" if bishop else "cane","cloth":_dye(rng),"hairstyle":_pick(rng,Hair.STYLES.keys() if female else Elder.MALE_HAIRSTYLES.keys()),"hair_color":Color(_pick(rng,["74716a","a7a196","c3b9a2","aaa59a"])),"beard_length":"none" if female else weighted(rng,BEARDS),"hood":"","head":"","headwear":"","coif_layer":"","veil":false}
	if bishop:
		look.hairstyle="tonsure"
		look.beard_length="none"
		look.head="mitre"
		look.wardrobe_set="bishop"
		return look
	look.hood_color=_dye(rng)
	var head:=weighted(rng,[["bare",45],["straw_hat",30],["hood_down",15],["calotte",10]] if not town else [["bare",38],["calotte",25],["bycocket",20],["skullcap",7],["straw_hat",10]])
	_male_head(look,head,rng)
	look.wardrobe_set="elder"
	return look

# Select chromatic natural cloth dyes; the existing fine-cloth finish
# enriches them like ordinary burgher clothing. Bards always wear a
# feathered bycocket and a fine tunic, with a different hat dye.
const BARD_DYES:=["ad9160","7a3731","575e41","445667"]
static func _bard(rng:RandomNumberGenerator)->Dictionary:
	var look:=_male(rng)
	var dye_index:=rng.randi_range(0,BARD_DYES.size()-1)
	look.cloth=Color(BARD_DYES[dye_index])
	look.decorative_hat_color=Color(BARD_DYES[(dye_index+rng.randi_range(1,BARD_DYES.size()-1))%BARD_DYES.size()])
	look.garment="fine_tunic"
	look.head="bycocket"
	look.hood=""
	look.cape=""
	look.wardrobe_set="burgher_bard"
	return look

static func roll(role:String,town:bool,rng:RandomNumberGenerator)->Dictionary:
	if role=="bard":return _bard(rng)
	if role in ["man","woman"]:return _civilian(role,town,rng)
	if role in ["burgher_man","burgher_woman","peasant_man","peasant_woman"]:
		return _civilian(role.get_slice("_",1),town,rng,role)
	if role in ["elder","bishop"]:return _elder(rng,town,role=="bishop")
	var look:Dictionary
	if role=="nun":
		look=_female(rng)
		var habit:="habit_"+str(_pick(rng,HABITS))
		var dye:=Garments.shade(habit,2)
		look.garment="nun_"+habit
		look.cloth=dye
		look.apron=true
		look.hood="hood_up"
		look.hood_color=WHITE_COWL
		look.veil=true
		look.veil_color=dye
		_outer(look,weighted(rng,[["",86],["cape",9],["cloak_down",5]]),dye)
	elif role=="monk":
		look=_male(rng)
		var color:=str(_pick(rng,HABITS))
		var dye:=Garments.shade("habit_"+color,2)
		look.garment="habit"
		look.habit_color=color
		look.hood="hood_up" if rng.randf()<.5 else "hood_down"
		look.hood_color=dye
		# A matching cloak replaces, rather than conflicts with, the cowl.
		# Its raised/down variant follows the same original 50/50 roll.
		var outer:=weighted(rng,[["",86],["cape",9],["cloak_down",5]])
		if outer=="cloak_down" and look.hood=="hood_up":outer="cloak_up"
		_outer(look,outer,dye)
	else:
		look=_male(rng)
		look.garment="cassock"
		if rng.randf()<.62:
			look.head="skullcap"
			look.decorative_hat_color=BLACK if rng.randf()<.5 else WHITE_COWL
		_outer(look,weighted(rng,PRIEST_OUTER),BLACK)
	if role in ["monk","priest"]:
		look.hair=true
		look.beard=false
		look.tonsure=true
	look.wardrobe_set=role
	return look
