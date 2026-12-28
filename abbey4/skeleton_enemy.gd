extends RefCounted
## Poorly equipped animated bones use the same detached modular Wardrobe
## rig as the Studio, but retain skeleton-specific slow melee and assembly.
const EnemyFacing=preload("res://enemy_facing.gd")
const Rig=preload("res://expedition/follower_visual_rig.gd")
const BodyRig=preload("res://bandit_body_rig.gd")
const Bandits=preload("res://bandit_enemy.gd")
const Gear=preload("res://equipment_data.gd")
const Kind=preload("res://enemy_kind.gd")
const Cloth=preload("res://natural_cloth.gd")
const REACHES={"sword":48.,"spear":76.,"mace":43.,"battle_axe":46.}
const DAMAGE={"sword":16.,"spear":17.,"mace":18.,"battle_axe":16.}
# Before the health rebalance, every saved skeleton was based on 4.5 HP.
const PRE_BALANCE_HP:=4.5
const JEWELS=["ring_gold_ruby","pendant_gold_emerald","ring_silver_diamond","pendant_silver_amethyst","ring_gold_diamond"]

static func roll(seed_value:int,depth:int)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var look:Dictionary=Rig.DEFAULT.duplicate(true)
	look.merge({"skeleton":true,"hair":false,"beard":false,"skin":0,"tunic":false,"garment":"","hood":"","coif_layer":"","head":"","padding_layer":"","mail_layer":"","chest":"","surcoat":false,"plain_surcoat":true,"crest":"","right_arm":"","left_arm":"","cape":"","cloth":Cloth.random_dye(rng)},true)
	var grade_roll:=rng.randf()
	var grade:=2 if grade_roll<.035+maxi(0,depth-3)*.008 else 1 if grade_roll<.18+maxi(0,depth-3)*.014 else 0
	var weapon_roll:=rng.randf()
	var weapon:="sword" if weapon_roll<.75 else "spear" if weapon_roll<.87 else "mace" if weapon_roll<.96 else "battle_axe"
	var helmet:=rng.randf()
	if helmet<.64:look.head="nasal" if rng.randf()<.70 else "helmet"
	if rng.randf()<.15:look.coif_layer="coif"
	if rng.randf()<.18:look.tunic=true;look.garment="tattered_robes"
	if grade>=1:
		if rng.randf()<.62:look.padding_layer="gambeson"
		if grade==2 or rng.randf()<.32:look.mail_layer="mail"
		if grade==2 and rng.randf()<.55:look.chest="chestplate"
		if rng.randf()<.22:look.surcoat=true
	var shield:=""
	if rng.randf()<[.28,.53,.78][grade]:
		shield=["buckler","round_wooden_shield","plain_wooden_shield"][rng.randi_range(0,2)]
	var left:=rng.randf()<.18
	look.right_arm=shield if left else weapon
	look.left_arm=weapon if left else shield
	var items:Array[String]=[]
	for key in ["right_arm","left_arm","head","coif_layer","padding_layer","mail_layer","chest"]:
		var id:String=look[key]
		if id!="" and Gear.ITEMS.has(id) and id not in items:items.append(id)
	if look.surcoat:items.append("plain_surcoat")
	var condition:Dictionary={}
	for id in items:
		if Gear.CONDITION_KIND.has(id):condition[id]=rng.randf_range(.04,[.29,.37,.45][grade])
	var provisions:Dictionary={}
	if rng.randf()<.30:provisions.gold=rng.randi_range(1,3)
	return {"seed":seed_value,"depth":depth,"look":look,"grade":grade,"gear":items,"condition":condition,"provisions":provisions,"weapon":weapon,"shield":shield,"left":left}

static func setup(d,seed_value:int,depth:int)->void:
	d.skeleton_data=roll(seed_value,depth)
	d.skeleton_rig=null
	d.skeleton_body=null
	d.strike=Vector2.from_angle(float(posmod(hash(seed_value),8))*TAU/8.)

# Optional per-record cap distinguishes prior saves from the new balance
# without changing floor generation, IDs, or the save format. Preserve
# wounds proportionally, so an old near-dead skeleton is never healed.
static func restored_health(saved:Dictionary,current_max:float,source_scale:float)->float:
	var amount:=float(saved.get("hp",current_max))
	if not saved.has("hp"):return current_max
	var prior:=float(saved.get("skeleton_max_hp",PRE_BALANCE_HP*source_scale))
	if not is_finite(prior) or prior<=0.:prior=current_max
	if prior!=current_max:amount*=current_max/prior
	return clampf(amount,0.,current_max)

static func modular(d)->bool:
	return d.creature=="skeleton" and not d.skeleton_data.is_empty()

static func shield(d)->String:
	var item:String=d.skeleton_data.get("shield","")
	return item if item in Gear.SHIELDS and float(d.skeleton_data.condition.get(item,1.))>0. else ""

static func profile(d)->Dictionary:
	var p:=Kind.profile("skeleton").duplicate()
	var weapon:String=d.skeleton_data.weapon
	p.contact=REACHES.get(weapon,48.)
	p.trigger=p.contact+10.
	p.damage=DAMAGE.get(weapon,16.)
	return p

static func wear_shield(d)->void:
	var item:=shield(d)
	if item=="":return
	var cost:=.018/5. if Gear.shield_type(item) in ["shield","wooden_shield"] else .018
	var condition:=maxf(0.,float(d.skeleton_data.condition.get(item,1.))-cost)
	d.skeleton_data.condition[item]=condition
	if condition<=0.:
		var hand:="right_arm" if d.skeleton_data.left else "left_arm"
		d.skeleton_data.look[hand]=""
		d.skeleton_data.gear.erase(item)
		d.skeleton_data.condition.erase(item)
		d.skeleton_data.shield=""

static func armor_damage(d,raw:float)->float:
	var protection:=1.
	for id in ["chestplate","mail","gambeson","helmet","nasal","coif"]:
		if id in d.skeleton_data.gear and float(d.skeleton_data.condition.get(id,1.))>0.:
			protection*={"chestplate":.73,"mail":.85,"gambeson":.91,"helmet":.91,"nasal":.94,"coif":.96}[id]
	# Rusted gear still protects; the outermost layer pays condition.
	for id in ["chestplate","mail","gambeson","helmet","nasal","coif"]:
		if id in d.skeleton_data.gear and d.skeleton_data.condition.has(id):
			var value:=maxf(0.,float(d.skeleton_data.condition[id])-raw*.018)
			d.skeleton_data.condition[id]=value
			if value<=0.:
				for field in ["chest","mail_layer","padding_layer","head","coif_layer"]:
					if d.skeleton_data.look[field]==id:d.skeleton_data.look[field]=""
				d.skeleton_data.gear.erase(id)
				d.skeleton_data.condition.erase(id)
			break
	return raw*protection

static func pose(d,clock:float,aim:Vector2)->Dictionary:
	var facing:=EnemyFacing.presented(d,aim if aim.length_squared()>.01 else Vector2(d.facing,0.))
	if d.mode in ["wind","recover","guard","reanimate","dormant"] and d.strike.length_squared()>.01:facing=d.strike
	elif d.mode=="stagger" and d.recoil_facing.length_squared()>.01:facing=d.recoil_facing
	var clip:="Idle"
	var frame:=posmod(floori(clock*3.+float(posmod(int(d.skeleton_data.seed),4))),4)
	match d.mode:
		"walk":
			clip="Walk"
			frame=posmod(floori(d.stride*2.),8)
		"wind","recover":
			clip="Jab" if d.skeleton_data.weapon=="spear" else "Across"
			frame=clampi(floori((1.-d.timer/.62)*10.),0,9) if d.mode=="wind" else clampi(9+floori((1.-d.timer/.55)*5.),9,13)
		"guard":
			clip="Guard"
			frame=0
		"dormant":
			clip="Reanimate"
			frame=0
		"reanimate":
			clip="Reanimate"
			frame=clampi(floori((1.-d.timer/1.4)*14.),0,13)
		"stagger":frame=2
		"dead":
			clip="Fall"
			frame=clampi(floori(preload("res://death_presentation.gd").phase("skeleton",d.timer)*8.),0,7)
			if d.recoil_facing.length_squared()>.01:facing=d.recoil_facing
	return {"clip":clip,"frame":frame,"facing":facing,"heading":posmod(roundi(facing.angle()*8./TAU),8)}

static func render(d,clock:float,aim:Vector2,body_only:=false,guard_shield:=false):
	var model=d.skeleton_body if body_only else d.skeleton_rig
	if model==null:
		model=BodyRig.new() if body_only else Rig.new()
		if body_only:d.skeleton_body=model
		else:d.skeleton_rig=model
	if body_only:model.use_guard_shield(guard_shield)
	if model.look!=d.skeleton_data.look:model.look=d.skeleton_data.look.duplicate(true)
	var p:=pose(d,clock,aim)
	model.render(p.clip,p.frame,p.heading,clock,p.facing,1.,false)
	return model

static func shadow_shape(d,clock:float,aim:Vector2)->Dictionary:
	var p:=pose(d,clock,aim)
	var stance:=1 if p.clip=="Walk" else 2 if p.clip in ["Across","Jab"] else 3 if p.clip=="Guard" else 0
	var height:=72.
	if p.clip=="Reanimate":height=lerpf(9.,72.,smoothstep(0.,1.,float(p.frame)/13.))
	if p.clip=="Fall":return {"face":Vector2.from_angle(float(p.heading)*TAU/8.),"height":lerpf(72.,8.,float(p.frame)/7.),"pose":-1}
	var side:=0
	if shield(d)!="":side=2 if bool(d.skeleton_data.left) else 1
	return {"face":Vector2.from_angle(float(p.heading)*TAU/8.),"height":height,"pose":-14-stance-4*side}

static func loot_from(data:Dictionary)->Dictionary:
	return Bandits.loot_from(data)

static func fallen(seed_value:int,depth:int)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var data:=roll(seed_value,depth)
	# Deeper explorers carried valuables even though their actual gear is
	# ruined; loot is generated once and independent of ambient actors.
	var loot:Dictionary={"gold":rng.randi_range(14,26)+depth,JEWELS[rng.randi_range(0,JEWELS.size()-1)]:1}
	if rng.randf()<.28:
		var second:String=JEWELS[rng.randi_range(0,JEWELS.size()-1)]
		loot[second]=int(loot.get(second,0))+1
	return {"look":data.look,"loot":loot,"seed":seed_value,"heading":rng.randi_range(0,7)}

static func remains_texture(data:Dictionary)->Texture2D:
	var model:=Rig.new()
	model.look=data.look.duplicate(true)
	model.render("Fall",7,int(data.heading))
	return ImageTexture.create_from_image(model.pixels)
