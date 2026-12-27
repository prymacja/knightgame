extends RefCounted

## Horse input, momentum and contact scaling use world units, fixed times,
## and no changes to the rider's equipment, stamina or attack choreography.
const PRICE:=40
const WORLD_SPEED_RATIO:=2.45
const SETTLEMENT_SPEED_RATIO:=1.22
const SETTLEMENT_ASPECT:=Vector2(1.,.58)
const SETTLEMENT_HALF_LENGTH:=26.
const SETTLEMENT_BODY_RADIUS:=21.
const REMOUNT_RANGE:=56.
const GRAZE_DELAY:=3.

# Identical projected ground capsule to the existing mounted pedestrian
# contact. Missing horse positions are represented by Vector2.INF.
static func settlement_gap(at:Vector2,center:Vector2,axis:Vector2)->float:
	if not center.is_finite():return INF
	var fore:Vector2=(axis/SETTLEMENT_ASPECT).normalized()
	var p:Vector2=(at-center)/SETTLEMENT_ASPECT
	return (p-fore*clampf(p.dot(fore),-SETTLEMENT_HALF_LENGTH,SETTLEMENT_HALF_LENGTH)).length()

const TOP_SPEED:=362.
const ACCELERATION:=292.
const COAST_DECEL:=148.
const TURN_DECEL:=302.
const TURN_SPEED:=70.
const RAM_THRESHOLD:=216.
const ARMOR_SPEED_FACTOR:=.88
const ARMOR_ACCEL_FACTOR:=.85
const ARMOR_RAM_FACTOR:=1.5
const STRIDE_DISTANCE:=124.
const BODY_RADIUS:=14.
const END_RADIUS:=10.
const HALF_LENGTH:=20.
const RAM_FRONT:=30.
# Followers need visual clearance for muzzle and tail as well as hoof collision.
const FOLLOWER_HALF_LENGTH:=42.
const FOLLOWER_GAP:=29.
const FOLLOWER_LEAD:=44.

static func nearest_body_point(at:Vector2,center:Vector2,axis:Vector2)->Vector2:
	return Geometry2D.get_closest_point_to_segment(at,center-axis*FOLLOWER_HALF_LENGTH,center+axis*FOLLOWER_HALF_LENGTH)

static func follower_clear(at:Vector2,center:Vector2,axis:Vector2)->bool:
	return nearest_body_point(at,center,axis).distance_to(at)>=FOLLOWER_GAP-.1

var heading:=Vector2.DOWN
var speed:=0.
var actual_speed:=0.
var gait_phase:=0.
# Visual braking is derived from real accepted previous momentum, never a
# second accelerator or a new source of charge damage.
var braking:=false
var rammed:Dictionary={}

func reset(axis:=Vector2.DOWN)->void:
	heading=axis.normalized() if axis.length_squared()>.001 else Vector2.DOWN
	speed=0.
	actual_speed=0.
	gait_phase=0.
	braking=false
	rammed.clear()

func advance(movement:Vector2,dt:float,tuning:=1.,guarding:=false,armored:=false)->Vector2:
	if dt<=0.:return heading*speed
	var strength:=minf(1.,movement.length())
	var tuning_scale:=clampf(tuning,.15,4.)
	var maximum:=TOP_SPEED*tuning_scale*(ARMOR_SPEED_FACTOR if armored else 1.)
	if strength<.001:
		braking=(braking or speed>=maximum*.58) and speed>28.*tuning_scale
		speed=move_toward(speed,0.,COAST_DECEL*tuning_scale*dt)
		return heading*speed
	var target:=movement.normalized()
	var angle:=absf(angle_difference(heading.angle(),target.angle()))
	braking=angle>1.18 and (braking or speed>=maximum*.58) and speed>28.*tuning_scale
	# A U-turn cannot teleport momentum to the opposite direction. At
	# charge speed, brake through a larger turning arc. At low speed the
	# mounted actor can reposition normally with a tighter steering arc.
	var blend:=smoothstep(20.*tuning_scale,maximum,speed)
	var turn_rate:=lerpf(7.5,1.42,blend)
	var next_angle:=rotate_toward(heading.angle(),target.angle(),turn_rate*dt)
	heading=Vector2.from_angle(next_angle)
	var alignment:=maxf(0.,heading.dot(target))
	var goal:=lerpf(TURN_SPEED*tuning_scale,maximum,smoothstep(.35,.995,alignment))*strength
	if angle>1.18:goal=minf(goal,TURN_SPEED*tuning_scale)
	if guarding:goal*=.82
	var rate:=ACCELERATION*(ARMOR_ACCEL_FACTOR if armored else 1.) if speed<goal else TURN_DECEL
	speed=move_toward(speed,goal,rate*tuning_scale*dt)
	return heading*speed

func stop()->void:
	speed=0.
	actual_speed=0.
	braking=false

func resolved(before:Vector2,after:Vector2,dt:float)->void:
	var delta:=after-before
	gait_phase=fposmod(gait_phase+delta.length()/STRIDE_DISTANCE,1.)
	# Neither knockback nor the ordinary weapon lunge can inflate mounted
	# damage: use the resolved driven component, not impulse or a blocked
	# theoretical gallop. Obstacle contact itself retires momentum.
	actual_speed=clampf(delta.dot(heading)/maxf(dt,.00001),0.,speed)
	if speed>0. and actual_speed<speed*.72:speed=actual_speed

static func attack_scale(driven_speed:float,tuning:=1.)->float:
	return 1.+1.05*smoothstep(0.,TOP_SPEED*maxf(tuning,.15),maxf(0.,driven_speed))

static func ram_damage(driven_speed:float,tuning:=1.,armored:=false)->float:
	var scale:=maxf(tuning,.15)
	var cap:=TOP_SPEED*scale*(ARMOR_SPEED_FACTOR if armored else 1.)
	return lerpf(.55,1.24,smoothstep(RAM_THRESHOLD*scale,cap,driven_speed))*(ARMOR_RAM_FACTOR if armored else 1.)

# A pass lives until the body has actually left contact. A stationary
# horse cannot keep damaging an enemy even if it is next to the muzzle.
func release_away(enemies:Array,center:Vector2)->void:
	for actor in rammed.keys():
		if not actor in enemies or actor.hp<=0. or actor.pos.distance_to(center)>maxf(70.,RAM_FRONT+actor.radius+END_RADIUS+14.):
			rammed.erase(actor)

func crossed(actor,near:Vector2,far:Vector2,tuning:=1.)->bool:
	if rammed.has(actor) or actual_speed<RAM_THRESHOLD*maxf(tuning,.15) or actor.hp<=0.:return false
	var front_before:=near+heading*RAM_FRONT
	var front_after:=far+heading*RAM_FRONT
	if (actor.pos-near).dot(heading)<0.:return false
	return Geometry2D.get_closest_point_to_segment(actor.pos,front_before,front_after).distance_to(actor.pos)<=actor.radius+END_RADIUS
