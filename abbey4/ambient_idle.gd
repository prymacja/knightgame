extends RefCounted
## Purely cosmetic, interruptible one-shots. The ordinary AI always runs
## first; this scheduler never consumes tactical RNG or changes a mode,
## cooldown, position, damage, path, save record or animation speed.
const Kind=preload("res://enemy_kind.gd")
const OPTIONS:={
	"cynocephalus":{"IdleYawn":1.5},
	"crow":{"Peck":1.15},
	"hare":{"Idle Dig":1.8,"Idle Alert":2.4},
	"doe":{"Idle Paw":1.8},
	"stag":{"Idle Paw":1.8},
	"wolf":{"Idle Yawn":1.6},
	"dog":{"Idle Yawn":1.6},
	"bear":{"Idle Yawn":1.8},
	"boar":{"Idle Root":2.4},
	"giant_rat":{"Idle Groom":2.4},
}
# Native atlas offsets are fixed by the appended action clips. Keep the
# earlier model/pose indices unchanged in the shared shadow atlas.
const SHADOW_START:={"hare":18,"doe":18,"stag":36,"wolf":100,"dog":100,"bear":48,"boar":48,"giant_rat":38}
const MIN_SAFE_DISTANCE:=160.

static func family(d)->String:
	if d.creature=="bandit":
		return "cynocephalus" if d.bandit_data.get("look",{}).get("cynocephalus",false) else ""
	return Kind.family(d.creature)

static func supported(d)->bool:
	return OPTIONS.has(family(d))

static func _roll(d,salt:int)->float:
	return float(posmod(hash([d.idle_action_seed,d.idle_action_serial,salt]),100003))/100003.

static func _next_wait(d)->void:
	d.idle_action_serial+=1
	d.idle_action_wait=lerpf(2.,6.,_roll(d,1)) if family(d)=="crow" else lerpf(7.,19.,_roll(d,1))

static func clear(d)->void:
	d.idle_action_clip=""
	d.idle_action_phase=0.
	d.idle_action_heading=Vector2.ZERO

static func active(d)->bool:
	# A hit may have changed the mode earlier in this frame, before
	# the scheduler ticks. Refuse the cosmetic pose immediately.
	return not d.idle_action_clip.is_empty() and OPTIONS.get(family(d),{}).has(d.idle_action_clip) and d.mode=="idle" and d.hp>0. and d.hit_stun<=0. and d.hurt<=0. and d.burn_remaining<=0. and d.poison_remaining<=0. and d.canid_pose.is_empty()

static func advance(d,dt:float,before:Vector2,threat:Vector2,heading:Vector2,player:Vector2)->void:
	var kind:=family(d)
	if not OPTIONS.has(kind):return
	if not d.idle_action_clip.is_empty() and not OPTIONS[kind].has(d.idle_action_clip):
		clear(d)
		d.idle_action_wait=-1.
	var gap:float=d.pos.distance_squared_to(threat)
	var eligible:bool=d.mode=="idle" and d.hp>0. and d.hit_stun<=0. and d.hurt<=0. and d.velocity.length_squared()<.25 and before.distance_squared_to(d.pos)<.0625 and d.burn_remaining<=0. and d.poison_remaining<=0. and d.canid_pose.is_empty() and d.tactic not in ["flee","enraged","angry","shadow"] and gap>MIN_SAFE_DISTANCE*MIN_SAFE_DISTANCE and d.pos.distance_squared_to(player)>MIN_SAFE_DISTANCE*MIN_SAFE_DISTANCE
	if not eligible:
		if d.idle_action_wait>=0. or not d.idle_action_clip.is_empty():
			clear(d)
			# Resume waiting only after another uninterrupted idle period,
			# rather than playing immediately after a fight or movement.
			d.idle_action_wait=-1.
		return
	if d.idle_action_wait<0.:
		if d.idle_action_seed==0:
			d.idle_action_seed=hash([kind,d.pos.snapped(Vector2(2,2)),d.max_hp])
		_next_wait(d)
	var step:=clampf(dt,0.,.1)
	if active(d):
		var duration:=float(OPTIONS[kind][d.idle_action_clip])
		d.idle_action_phase+=step/duration
		if d.idle_action_phase>=1.:
			clear(d)
			_next_wait(d)
		return
	d.idle_action_wait-=step
	if d.idle_action_wait>0.:return
	var clips:Array=OPTIONS[kind].keys()
	d.idle_action_clip=clips[mini(clips.size()-1,floori(_roll(d,2)*clips.size()))]
	d.idle_action_phase=0.
	d.idle_action_wait=0.
	d.idle_action_heading=heading.normalized() if heading.length_squared()>.01 else Vector2(d.facing,0.).normalized()
	if d.idle_action_heading.is_zero_approx():d.idle_action_heading=Vector2.RIGHT
