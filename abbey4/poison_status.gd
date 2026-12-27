extends RefCounted
## Independent venom damage for enemies and the hero. Refreshes duration but preserves the independent
## pulse phase; overlapping pools therefore cannot stack or accelerate ticks.
const DURATION:=6.
const PULSE_INTERVAL:=1.
const NORMAL_DAMAGE:=.20
const HUMAN_DAMAGE:=3.
const OVERLAY_MARKER:=8.

static func active(actor)->bool:return actor.poison_remaining>0.

static func apply(actor,duration:=DURATION)->bool:
	if actor.hp<=0. or not is_finite(duration) or duration<=0.:return false
	var newly:=not active(actor)
	if newly:actor.poison_tick=PULSE_INTERVAL
	actor.poison_remaining=maxf(actor.poison_remaining,duration)
	return newly

static func clear(actor)->void:
	actor.poison_remaining=0.
	actor.poison_tick=PULSE_INTERVAL

static func advance(actor,dt:float)->int:
	if not active(actor) or dt<=0. or not is_finite(dt):return 0
	var elapsed:=minf(actor.poison_remaining,dt)
	actor.poison_remaining=maxf(0.,actor.poison_remaining-elapsed)
	actor.poison_tick-=elapsed
	var pulses:=0
	while actor.poison_tick<=.000001:
		pulses+=1
		actor.poison_tick+=PULSE_INTERVAL
	if actor.poison_remaining<.000001:clear(actor)
	return pulses

static func damage(maximum:float)->float:
	return HUMAN_DAMAGE if maximum>12. else NORMAL_DAMAGE

static func restore(actor,remaining:Variant,tick:Variant)->void:
	clear(actor)
	if actor.hp<=0. or not (remaining is float or remaining is int) or not (tick is float or tick is int):return
	if not is_finite(float(remaining)) or not is_finite(float(tick)):return
	actor.poison_remaining=clampf(float(remaining),0.,DURATION)
	if actor.poison_remaining>0.:actor.poison_tick=clampf(float(tick),.000001,PULSE_INTERVAL)

# Only the four snake species carry venom (not either dragon). Natural
# protection is measured from worn armor, never inventory or a shield.
const VENOMOUS:=["giant_snake","two_legged_snake","winged_snake","king_cobra"]
# Each actual worn layer reduces exposed bite routes. Mail/padding are
# permeable whereas plate chiefly leaves gaps at joints; chestplate and
# bucket helm together yield .08 × .65 = 5.2%. Layering still matters,
# and a five-percent floor retains rare exposed gaps in a full outfit.
const BITE_EXPOSURE:={"cap":.93,"gambeson":.80,"mail":.50,"coif":.80,"nasal":.72,"helmet":.65,"reinforced_helm":.55,"bascinet":.60,"plumed_bascinet":.60,"chestplate":.08,"reinforced_cuirass":.065}
static func bite_chance(sprite:String,inventory)->float:
	if sprite not in VENOMOUS:return 0.
	var chance:=1.
	var worn:Dictionary=inventory._wear_state().body
	for slot in inventory.HEAD_LAYERS+inventory.BODY_LAYERS:
		var item:String=worn.get(slot,"")
		if item in BITE_EXPOSURE and inventory.condition_of(item)>0.:
			chance*=float(BITE_EXPOSURE[item])
	return maxf(.05,chance)

static func bite_succeeds(sprite:String,inventory,roll:float)->bool:
	var chance:=bite_chance(sprite,inventory)
	return chance>0. and (chance>=1. or roll<chance)
