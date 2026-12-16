extends RefCounted

# A sweep always covers this sector. Only travel order and elevation change.
const REACH := 73.
const STAB_REACH := 124.
const HALF_ANGLE := 1.51
const CLIPS := ["Across","Reverse","Rise","RiseReverse","FallCut","FallReverse"]
const THRUST := 6

static func azimuth(cut:int, t:float) -> float:
	return lerpf(-HALF_ANGLE,HALF_ANGLE,t)*(1. if cut%2==0 else -1.)

static func lift(cut:int, t:float) -> float:
	if cut<2 or cut==THRUST:
		return 0.
	return (2.*t-1.)*(1. if cut<4 else -1.)

static func projected(cut:int, t:float, fore:Vector2) -> Vector2:
	# The weapon passes above or below the horizontal plane by five art pixels.
	return fore.rotated(azimuth(cut,t))+Vector2.UP*(lift(cut,t)*10./REACH)
