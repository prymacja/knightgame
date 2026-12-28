extends RefCounted
## Finite presentation only. HP becomes zero immediately and all existing
## reward, hit, collision and persistence code still sees a defeated actor.
const Human=preload("res://iron_rig.gd")
const HUMAN_ANIMATION:=Human.FALL_DURATION
const FINAL_HOLD:=.48
static func animation(id:String,boss:=false)->float:
	if id=="bandit" or id=="human":return HUMAN_ANIMATION
	if boss or id=="idol":return 1.65
	match id:
		"bear","dragon","drake","basilisk","stag","doe":return 1.35
		"hare","killer_hare","tranes","crow","giant_rat","giant_rat_grey","giant_rat_black","giant_rat_white","giant_toad","bat_swarm":return .78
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
	var first:=clampi(floori(frame_clock),0,7)
	if first>=7:return 7.
	var beats:=Human.FALL_BEATS
	var age:=lerpf(float(beats[first]),float(beats[first+1]),fposmod(frame_clock,1.))+maxf(0.,dt)
	var frame:=human_frame(age)
	if frame>=7:return 7.
	return float(frame)+(age-float(beats[frame]))/(float(beats[frame+1])-float(beats[frame]))
