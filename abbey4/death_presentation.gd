extends RefCounted
## Finite presentation only. HP becomes zero immediately and all existing
## reward, hit, collision and persistence code still sees a defeated actor.
const Human=preload("res://iron_rig.gd")
const HUMAN_ANIMATION:=Human.FALL_DURATION
const FINAL_HOLD:=.48
static func animation(id:String,boss:=false)->float:
	if id=="bandit" or id=="human":return HUMAN_ANIMATION
	if boss:return 1.80
	match id:
		"idol":return 1.65
		"dog_chieftain":return 1.8
		"bear":return 1.85
		"dragon":return 1.75
		"drake":return 1.65
		"basilisk","stag":return 1.55
		"doe","winged_snake","boar":return 1.35
		"king_cobra":return 1.40
		"two_legged_snake":return 1.24
		"giant_snake":return 1.05
		"tranes","wolf","wolf_brown","wolf_black","wolf_white":return 1.15
		"dog","dog_brown","dog_black","dog_white","dog_blond":return 1.05
		"hare":return .78
		"killer_hare":return .95
		"crow":return .70
		"giant_rat","giant_rat_grey","giant_rat_black","giant_rat_white":return .90
		"giant_toad":return 1.15
		"bat_swarm":return 1.25
		"skeleton":return .85
	return 1.05
static func duration(id:String,boss:=false)->float:
	if id=="bee_swarm":return 0.
	return animation(id,boss)+FINAL_HOLD
static func elapsed(id:String,remaining:float,boss:=false)->float:
	return maxf(0.,duration(id,boss)-remaining)
static func phase(id:String,remaining:float,boss:=false)->float:
	return clampf(elapsed(id,remaining,boss)/animation(id,boss),0.,.999999)
static func visible(actor)->bool:
	return actor.mode=="dead" and actor.timer>0.
static func human_frame(seconds:float)->int:
	return Human.fall_frame(seconds)

# Studio's scrubber is measured in authored cells. Convert its fractional
# frame to the same uneven gameplay clock, then back, so the kneeling
# beats and the final collapse play at the intended speed in both views.
static func preview_clock(frame_clock:float,dt:float)->float:
	var last:=Human.HUMAN_FALL_FRAMES-1
	var first:=clampi(floori(frame_clock),0,last)
	if first>=last:return float(last)
	var beats:=Human.FALL_BEATS
	var age:=lerpf(float(beats[first]),float(beats[first+1]),fposmod(frame_clock,1.))+maxf(0.,dt)
	var frame:=human_frame(age)
	if frame>=last:return float(last)
	return float(frame)+(age-float(beats[frame]))/(float(beats[frame+1])-float(beats[frame]))

static func human_age(seconds:float,starting_frame:int)->float:
	return seconds+float(Human.FALL_BEATS[clampi(starting_frame,0,Human.HUMAN_FALL_FRAMES-1)])
