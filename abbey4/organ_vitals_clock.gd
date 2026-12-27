extends RefCounted
# One continuous phase schedules the existing recorded lub-dub and both
# native contractions. The two peaks measured in both recordings are at
# 0.02 and 0.24 s. The audio cue is requested exactly once per cycle.
const MIN_HEART_PERIOD:=.46
const MAX_HEART_PERIOD:=.92
var heart_phase:=0.
var since_beat:=INF
var beat_count:=0
var breathing_phase:=0.
var breathing_rate:=.26
var last_alive:=false

static func heart_period(blood:float)->float:
	return lerpf(MIN_HEART_PERIOD,MAX_HEART_PERIOD,clampf(blood,0.,1.))

func advance(dt:float,blood:float,spirits:float,exertion:float,active:bool,alive:bool)->bool:
	if not alive:
		heart_phase=0.;since_beat=INF;last_alive=false
		breathing_phase=0.;breathing_rate=.26
		return false
	if not active:return false
	# Don't emit a burst of overdue sounds on a large stalled frame.
	var delta:=maxf(0.,dt)
	var beat:=false
	if not last_alive:
		last_alive=true;heart_phase=0.;beat=true
	else:
		heart_phase+=delta/heart_period(blood)
		if heart_phase>=1.:
			heart_phase=fposmod(heart_phase,1.)
			beat=true
	if beat:
		since_beat=0.
		beat_count+=1
	else:since_beat+=delta
	var effort:=clampf(exertion,0.,1.)
	if effort>.05:effort=clampf(effort+(1.-clampf(spirits,0.,1.))*.28,0.,1.)
	breathing_rate=move_toward(breathing_rate,lerpf(.26,.86,effort),delta*.72)
	breathing_phase=fposmod(breathing_phase+breathing_rate*delta,1.)
	return beat

func heart_frame()->int:
	# The two audio impulses are part of one recording. The visible first
	# contraction starts in its dispatch frame; the second is smaller.
	if since_beat<.075:return 2
	if since_beat<.13:return 1
	if since_beat>=.215 and since_beat<.29:return 1
	return 0

func lungs_frame()->int:
	var inhale:float=.5-.5*cos(breathing_phase*TAU)
	return clampi(roundi(inhale*2.),0,2)
