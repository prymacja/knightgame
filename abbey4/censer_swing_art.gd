extends RefCounted
## A broad transverse two-chain thurible swing. The same quantized
## horizontal arc describes the native pose, contact and smoke release.
const Clerical=preload("res://clerical_hand_art.gd")
const CLIPS:=["CenserSwingRight","CenserSwingLeft"]
const FRAMES:=14
const FPS:=12.
const FRAME_TIME:=1./FPS
const ACTIVE_FIRST:=4
const ACTIVE_LAST:=10
const RELEASE_FRAME:=7
const CHAIN_LENGTH:=16.
# Wind out to the anatomical hand's own side, sweep across the front
# at approximately constant height, then lower the vessel as it returns.
const TILT:= [0.,.20,.52,.94,1.22,1.24,1.26,1.26,1.26,1.24,1.22,.84,.38,0.]
const ANGLES:= [1.32,1.47,1.58,1.58,1.50,1.17,.65,0.,-.65,-1.17,-1.50,-1.28,-.35,1.32]

static func clip(hand:String)->String:return CLIPS[1] if hand=="left_arm" else CLIPS[0]
static func label(id:String)->String:return "Swing censer (left)" if id==CLIPS[1] else "Swing censer (right)"
static func side_for(id:String)->int:return -1 if id==CLIPS[1] else 1
static func native_axis(axis:Vector2)->Vector2:
	return Vector2.from_angle(roundf(axis.angle()*8./TAU)*TAU/8.)

static func arc(fore:Vector2,side:int,frame:int)->Vector2:
	return fore.rotated(float(side)*float(ANGLES[clampi(frame,0,FRAMES-1)]))

static func ground_native(fore:Vector2,side:int,frame:int)->Vector2:
	frame=clampi(frame,0,FRAMES-1)
	var gr:=Vector2(-fore.y,fore.x)*Vector2(1.,.51)*side
	var gf:=fore*Vector2(1.,.51)
	var direction:=arc(fore,side,frame)*Vector2(1.,.51)
	# At the midpoint the hand travels across the front, not upwards.
	# Near-horizontal chains stay taut at the same physical length.
	return gr*3.5+gf*3.5+direction*(7.+CHAIN_LENGTH*sin(float(TILT[frame])))

static func ground_world(axis:Vector2,hand:String,frame:int)->Vector2:
	return ground_native(native_axis(axis),-1 if hand=="left_arm" else 1,frame).round()*2.

static func arm_pose(shoulder:Vector2,j:Dictionary,side:int)->Dictionary:
	var frame:=clampi(int(j.frame),0,FRAMES-1)
	var idle:=Clerical.arm_pose("censer",shoulder,j,side)
	var fore:Vector2=j.fore
	var outward:=Vector2(j.right)*Vector2(1.,.51)*side
	var direction:=arc(fore,side,frame)*Vector2(1.,.51)
	var target_ground:=ground_native(fore,side,frame)
	var tilt:=float(TILT[frame])
	var blend:=smoothstep(0.,3.,float(frame))*(1.-smoothstep(10.,13.,float(frame)))
	# Constant shoulder-relative hand level through the stroke; the
	# projected bowl is the corresponding horizontal chain offset,
	# minus its unprojected suspended height.
	var height:=19.+CHAIN_LENGTH*cos(tilt)*-1.
	var center:=target_ground+Vector2.UP*height
	var wrist:=center-direction*(CHAIN_LENGTH*sin(tilt))+Vector2.UP*(CHAIN_LENGTH*cos(tilt))
	var elbow:=shoulder.lerp(wrist,.50)+outward*1.6+Vector2.DOWN*3.0
	var idle_center:=Clerical.censer_center(idle.grip,idle.ground.y,0)
	center=Vector2(idle_center).lerp(center,blend)
	wrist=Vector2(idle.grip).lerp(wrist,blend)
	elbow=Vector2(idle.elbow).lerp(elbow,blend)
	return {"elbow":elbow,"grip":wrist,"ground":target_ground,"center":center.round()}

static func front(j:Dictionary,side:int)->bool:
	var frame:=clampi(int(j.frame),0,FRAMES-1)
	return float(j.right.y)*side*.55+arc(j.fore,side,frame).y*.9+float(j.fore.y)*.45>-.03
