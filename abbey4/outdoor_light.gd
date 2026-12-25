extends RefCounted

const SolarCalendar=preload("res://expedition/run_calendar.gd")

# A shared grade based solely on campaign minutes, independent of the
# animation clock, menu pauses, daylight fissures and camera direction.
# Alpha is the strength (brightness wash); RGB is the photographic hue.
# Smoothstep interpolation keeps both its value and first derivative
# continuous at every anchor, including the midnight/day boundary.
const NIGHT_INK:=Color("0a183d")
const NIGHT_OPACITY:=.72
const NIGHT:=Color(NIGHT_INK.r,NIGHT_INK.g,NIGHT_INK.b,NIGHT_OPACITY)
const MORNING:=Color(.12,.14,.16,.28)
const SUNSET:=Color(.40,.13,.04,.29)
const DAY:=Color(0,0,0,0)
const KEYFRAMES:=[Vector2(0,0),Vector2(270,0),Vector2(330,1),Vector2(480,2),Vector2(960,2),Vector2(1020,3),Vector2(1140,0),Vector2(1440,0)]
const PALETTE:=[NIGHT,MORNING,DAY,SUNSET]

static func grade(minutes:float)->Color:
	if not is_finite(minutes):return DAY
	var now:=SolarCalendar.solar_minute(minutes)
	for index in range(1,KEYFRAMES.size()):
		var end:Vector2=KEYFRAMES[index]
		if now>end.x:continue
		var start:Vector2=KEYFRAMES[index-1]
		var a:Color=PALETTE[int(start.y)]
		var b:Color=PALETTE[int(end.y)]
		var amount:=smoothstep(start.x,end.x,now)
		if a==b or amount<=0.:return a
		if amount>=1.:return b
		# Interpolate premultiplied pigments so transparent daylight has
		# no concealed black color influencing dawn or sunset.
		var alpha:=lerpf(a.a,b.a,amount)
		if alpha<=0.:return DAY
		var rgb:Vector3=(Vector3(a.r,a.g,a.b)*a.a*(1.-amount)+Vector3(b.r,b.g,b.b)*b.a*amount)/alpha
		return Color(rgb.x,rgb.y,rgb.z,alpha)
	return NIGHT

# Direct sunlight fades separately from the atmospheric color wash. Light
# captured by a held lamp can still be warm at dusk and reveal its source.
static func sunlight(minutes:float)->float:
	if not is_finite(minutes):return 1.
	var hour:=SolarCalendar.solar_minute(minutes)/60.
	return smoothstep(5.5,8.,hour)*(1.-smoothstep(16.,19.,hour))

static func apply_grade(pigment:Color,minutes:float,exposure:=0.)->Color:
	return apply_tint(pigment,grade(minutes),exposure)

# Bulk native images have a single campaign minute; pass the exact
# interpolated atmospheric pigment once instead of recalculating it per texel.
static func apply_tint(pigment:Color,tint:Color,exposure:=0.)->Color:
	var strength:=tint.a*(1.-clampf(exposure,0.,1.))
	return Color(lerpf(pigment.r,tint.r,strength),lerpf(pigment.g,tint.g,strength),lerpf(pigment.b,tint.b,strength),pigment.a)
