extends RefCounted
# Runtime-only inactivity, never part of a run save.
const DELAY:=10.
const WEAPONS:=["sword","spear","mace","halberd","battle_axe"]
const CEREMONIAL:=["crozier","censer"]
var seconds:=0.

static func supported(body:Dictionary)->bool:
	return body.get("left_arm","") in WEAPONS+CEREMONIAL or body.get("right_arm","") in WEAPONS+CEREMONIAL

static func activity(event:InputEvent)->bool:
	if event is InputEventMouseMotion: return event.relative.length_squared()>0.
	return event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>.15)

func reset()->void:
	seconds=0.

func advance(dt:float, busy:bool, body:Dictionary)->void:
	if busy or not supported(body): reset()
	else: seconds=minf(DELAY+1.,seconds+maxf(0.,dt))

func active(body:Dictionary)->bool:
	return seconds>DELAY and supported(body)
