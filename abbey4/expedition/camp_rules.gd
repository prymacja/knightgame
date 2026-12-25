extends RefCounted
## Provisional, deliberately simple progression rules. The player is never
## forced to sleep or affected by hunger; no morale/faith penalties yet.

static func morale_of(run:Dictionary)->float:
	var raw:Variant=run.get("morale",.5)
	return clampf(float(raw),0.,1.) if (raw is int or raw is float) and is_finite(float(raw)) else .5
static func music_morale(run:Dictionary)->float:
	return minf(1.,morale_of(run)+.1)

const DAY:=1440.
const DAWN:=360.
const DUSK:=1080.
const MIN_SLEEP:=240.
const HOUR:=60.

# Persist only the last meal timestamp and derive one day's normalized
# hunger when requested. It has no mechanical penalty at this stage.
static func hunger(run:Dictionary)->float:
	return clampf((float(run.get("minutes",DAWN))-float(run.get("last_meal",DAWN)))/DAY,0.,1.)

static func recovery_minutes(hp:float,stamina:float,awake_hours:float,rate:=1.)->float:
	# Four hours minimum; serious wounds can require over a day. Missing
	# HP dominates ordinary fatigue, while prolonged wakefulness still matters.
	var hours:=4.+.26*(100.-clampf(hp,0.,100.))+.08*(100.-clampf(stamina,0.,100.))+.18*maxf(0.,awake_hours-14.)
	return maxf(MIN_SLEEP,ceilf(hours*60./maxf(rate,1.)))

static func sleep_plan(minutes:float,hp:float,stamina:float,last_rest:float,rate:=1.)->Dictionary:
	var local:=fposmod(minutes,DAY)
	var dawn:=floorf(minutes/DAY)*DAY+DAWN
	if local>=DAWN:dawn+=DAY
	var recovery:=recovery_minutes(hp,stamina,maxf(0.,(minutes-last_rest)/HOUR),rate)
	var recovered_at:=minutes+recovery
	# During daytime, only enough need to carry recovery within two hours
	# of the upcoming dawn (or beyond) warrants an early night.
	var allowed:=local<DAWN or local>=DUSK or recovered_at>=dawn-2.*HOUR
	return {"allowed":allowed,"wake":maxf(dawn,recovered_at),"recovery":recovery}

const Gear=preload("res://equipment_data.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const FOOD:=["food","cooked_meat"]
const SHARP:=["sword","spear","halberd","battle_axe"]
const HERBS:=["yarrow","chamomile","sage","mugwort","betony","st_johns_wort","mandrake","dwarf_elder","vervain","valerian","hounds_tongue","henbane","centaury"]

static func count(inventory,run:Dictionary,id:String)->int:
	return int(run.get(id,0)) if id in Gear.PROVISIONS else inventory.material_count(id)

static func available(inventory,run:Dictionary,action:String)->Array:
	var owned:Array=inventory.body.values()+inventory.backpack+inventory.accessories
	var result:Array=[]
	match action:
		"eat":
			for id in FOOD:
				if count(inventory,run,id)>0:result.append(id)
		"cook":
			if count(inventory,run,"raw_meat")>0 and inventory.material_count("cooked_meat")<Gear.MAX_STACK: result.append("raw_meat")
		"follower_cook":
			for id in ["food","raw_meat"]:
				if count(inventory,run,id)>0:result.append(id)
		"sharpen","mend":
			for id:String in owned:
				if id.is_empty() or id in result:continue
				var base:=Gear.catalog_id(id)
				if inventory.condition_of(id)>=1.:continue
				if action=="sharpen" and base in SHARP:result.append(id)
				elif action=="mend" and Gear.CONDITION_KIND.get(base)=="Durability":result.append(id)
	return result

static func repair(inventory,id:String)->void:
	if inventory.gear_reserves.has(id): inventory.gear_reserves[id].condition=1.
	else:inventory.set_condition(id,1.,false)

static func consume(inventory,run:Dictionary,id:String)->bool:
	if count(inventory,run,id)<1:return false
	if id in Gear.PROVISIONS: run[id]=int(run[id])-1
	else:inventory.materials[id]=inventory.material_count(id)-1
	return true

static func recipes(inventory,run:Dictionary)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if count(inventory,run,"fuel")>0 and count(inventory,run,"bandage")>0 and inventory.material_count("flame_flask")<Gear.MAX_STACK:
		result.append({"id":"flame_flask","label":"Fire Flash","inputs":["fuel","bandage"]})
	for id:String in Gear.MATERIALS:
		if count(inventory,run,id)<1:continue
		var pendant:="pendant_rope_"+id
		if Gear.ITEMS.has(pendant) and inventory.gear_reserves.size()<Gear.MAX_GEAR_COPIES:
			result.append({"id":pendant,"label":Gear.item_info(pendant).label,"inputs":[id]})
		elif id in HERBS and inventory.material_count("ointment")<Gear.MAX_STACK:
			result.append({"id":"ointment","label":"Herbal Ointment — "+str(Gear.item_info(id).label),"inputs":[id]})
	return result

static func follower_can(follower:Dictionary,action:String)->bool:
	if float(follower.get("hp",0.))<=0.:return false
	var female:=Roster.female_name_role(str(follower.role),follower.look)
	var skill:=Roster.skills_of(follower)
	match action:
		"follower_cook":return female
		"mend":return "Mending" in skill
		"heal":return "Healing" in skill
		"sing":return "Music" in skill
		"confess":return follower.role=="priest"
	return false

static func follower_capacity(run:Dictionary,action:String)->int:
	var count_value:=0
	for follower:Dictionary in Roster.living(run.get("followers",[])):
		if follower_can(follower,action):count_value+=1
	return count_value
