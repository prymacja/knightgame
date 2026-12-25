extends RefCounted
## Cosmetic one-shots. Own random stream; no gameplay or seed mutation.
const Art=preload("res://horse_art.gd")
const GESTURES:=["Paw","Head shake","Tail flick"]
var rng:=RandomNumberGenerator.new()
var wait:=0.
var gesture:=""
var phase:=""
var elapsed:=0.
var from_graze:=false
var last:=""

func _init()->void:
	rng.randomize()
	reset()

func reset()->void:
	gesture="";phase="";elapsed=0.;from_graze=false
	wait=rng.randf_range(12.,27.)

func active()->bool:return not gesture.is_empty()

func begin(action:String,grazing:bool)->void:
	if action not in GESTURES:return
	gesture=action;last=action;from_graze=grazing
	phase="raise" if grazing else "gesture";elapsed=0.

func advance(dt:float,busy:bool,grazing:bool,mounted:=false)->void:
	if busy:
		# Accumulate stationary time between short grazing strolls, but
		# committed gestures immediately relinquish control on movement.
		if active():reset()
		return
	if dt<=0.:return
	if not active():
		wait-=dt
		if wait>0.:return
		var candidates:Array=GESTURES.filter(func(a):return a!=last)
		begin("Tail flick" if mounted else str(candidates[rng.randi_range(0,candidates.size()-1)]),grazing)
		return
	elapsed+=dt
	var clip:=gesture if phase=="gesture" else "Raise"
	var duration:=float(Art.ACTION_FRAMES[clip])/float(Art.ACTION_FPS[clip])
	if elapsed<duration:return
	elapsed=0.
	if phase=="raise":phase="gesture"
	elif phase=="gesture" and from_graze:phase="lower"
	else:reset()

func pose(axis:Vector2,coat:Variant)->Dictionary:
	if not active():return {}
	var clip:=gesture if phase=="gesture" else "Raise"
	var count:=int(Art.ACTION_FRAMES[clip])
	var frame:=clampi(floori(elapsed*float(Art.ACTION_FPS[clip])),0,count-1)
	if phase=="lower":frame=count-1-frame
	return Art.action_pose(axis,clip,frame,coat)
