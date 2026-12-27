extends RefCounted
## The native Fly clip begins planted, rises through four takeoff frames,
## loops through eight airborne wing beats, and lands in the last four.
## This one phase calculation drives physics, Studio Test and shadows.
const FRAMES:=16
const TAKEOFF:=4.
const LANDING:=12.
const FPS:=16.
const PECK_TIME:=1.15
const SPEED:=176.

static func advance(frame:float,dt:float,flee:bool)->float:
	var f:=clampf(frame,0.,float(FRAMES))
	if flee and f>=LANDING:f=TAKEOFF
	f+=maxf(0.,dt)*FPS
	if flee and f>=LANDING:f=TAKEOFF+fposmod(f-TAKEOFF,LANDING-TAKEOFF)
	return minf(f,float(FRAMES))

static func drive(frame:float)->float:
	# Gradual horizontal acceleration at takeoff and deceleration as
	# the talons reach down. Wings do not rapidly run while grounded.
	return smoothstep(0.,TAKEOFF,frame)*(1.-smoothstep(LANDING,float(FRAMES),frame))

static func airborne(frame:float)->bool:return frame>1. and frame<15.
