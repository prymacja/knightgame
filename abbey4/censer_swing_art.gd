extends RefCounted
## A short two-chain thurible swing; anatomical handedness and the
## projected world ground contact share a single finite arc.
const Clerical=preload("res://clerical_hand_art.gd")
const CLIPS:=["CenserSwingRight","CenserSwingLeft"]
const FRAMES:=10
const FPS:=16.
const ACTIVE_FIRST:=3
const ACTIVE_LAST:=6
const RELEASE_FRAME:=5
const CHAIN_LENGTH:=16.
const TILT:= [0.,.24,.68,1.08,1.22,1.22,1.02,.68,.26,0.]
const ANGLES:= [1.4,1.9,1.9,1.45,.75,0.,-.82,-1.2,-1.25,1.4]

static func clip(hand:String)->String:return CLIPS[1] if hand=="left_arm" else CLIPS[0]
static func label(id:String)->String:return "Swing censer (left)" if id==CLIPS[1] else "Swing censer (right)"
static func side_for(id:String)->int:return -1 if id==CLIPS[1] else 1
static func native_axis(axis:Vector2)->Vector2:
	return Vector2.from_angle(roundf(axis.angle()*8./TAU)*TAU/8.)

static func arc(fore:Vector2,side:int,frame:int)->Vector2:
	return fore.rotated(float(side)*float(ANGLES[clampi(frame,0,9)]))

# The bowl centre's projected native ground offset, independent of
# physical height. World ground coordinates use two units per texel.
static func ground_native(fore:Vector2,side:int,frame:int)->Vector2:
	frame=clampi(frame,0,9)
	var gr:=Vector2(-fore.y,fore.x)*Vector2(1.,.51)*side
	var gf:=fore*Vector2(1.,.51)
	var direction:=arc(fore,side,frame)*Vector2(1.,.51)
	var active:=sin(float(frame)*PI/9.)
	var wrist:=gr*lerpf(7.5,4.0,active)+gf*lerpf(4.5,8.,active)
	return wrist+direction*(CHAIN_LENGTH*sin(float(TILT[frame])))

static func ground_world(axis:Vector2,hand:String,frame:int)->Vector2:
	return ground_native(native_axis(axis),-1 if hand=="left_arm" else 1,frame).round()*2.

static func arm_pose(shoulder:Vector2,j:Dictionary,side:int)->Dictionary:
	var frame:=clampi(int(j.frame),0,9)
	var idle:=Clerical.arm_pose("censer",shoulder,j,side)
	var fore:Vector2=j.fore
	var outward:=Vector2(j.right)*Vector2(1.,.51)*side
	var gf:=fore*Vector2(1.,.51)
	var active:=sin(float(frame)*PI/9.)
	var wrist:Vector2=Vector2(idle.grip).lerp(shoulder+gf*7.+outward*.8+Vector2.DOWN*2.,active)
	var elbow:Vector2=Vector2(idle.elbow).lerp(shoulder.lerp(wrist,.50)+outward*1.6+Vector2.DOWN*3.3,active)
	var target_ground:=ground_native(fore,side,frame)
	var center:=Vector2(target_ground.x,target_ground.y)+Vector2.UP*(17.+CHAIN_LENGTH*(1.-cos(float(TILT[frame])))-11.)
	# Preserve the familiar grounded idle pendant and smoothly blend in
	# and out of the outward projected contact arc. Restrict its actual
	# chain separation rather than stretching arbitrarily frame to frame.
	var idle_center:=Clerical.censer_center(idle.grip,idle.ground.y,0)
	center=Vector2(idle_center).lerp(center,smoothstep(0.,2.,float(frame))*(1.-smoothstep(7.,9.,float(frame))))
	var delta:=center-wrist
	if delta.length()>CHAIN_LENGTH+1.:
		wrist=center-delta.normalized()*(CHAIN_LENGTH+1.)
		elbow=shoulder.lerp(wrist,.49)+outward*1.6+Vector2.DOWN*3.3
	return {"elbow":elbow,"grip":wrist,"ground":target_ground,"center":center.round()}

static func front(j:Dictionary,side:int)->bool:
	var frame:=clampi(int(j.frame),0,9)
	# Body-local arc direction determines the depth of the moving vessel;
	# the near arm naturally stays visible as it passes either flank.
	return float(j.right.y)*side*.55+arc(j.fore,side,frame).y*.9+float(j.fore.y)*.45>-.03
