extends RefCounted

## Shared natural cloth choices for generic garments and procedural people.
## Warm linen, charcoal wool and muted plant-dye pigments remain readable
## at native texel pitch. Arbitrary previously saved dye colors are legal.
const NAMES:=["Brown","Beige / yellow","White","Black","Red","Green","Blue","Grey"]
const SWATCHES:=["69503a","ad9160","d4c8ae","393735","7a3731","575e41","445667","777671"]
const DEFAULT_RATES:=[.43,.61,.80,1.,1.21]
const DRESS_RATES:=[.46,.65,.84,1.05,1.26]

static func shade(base:Color,level:int,rates:Array=DEFAULT_RATES)->Color:
	var t:float=rates[clampi(level,0,rates.size()-1)]
	return Color(clampf(base.r*t,0.,1.),clampf(base.g*t,0.,1.),clampf(base.b*t,0.,1.))

static func ramp(base:Color,rates:Array=DEFAULT_RATES)->Array:
	var result:Array=[]
	for i in rates.size(): result.append(shade(base,i,rates))
	return result

static func random_dye(rng:RandomNumberGenerator)->Color:
	return Color(SWATCHES[rng.randi_range(0,SWATCHES.size()-1)])


# Cloth quality is a presentation property, not a new dye or a change
# to physical item identity. Keep neutral wool/linen colors unchanged.
static func finish(base:Color,fine:bool=false)->Color:
	var strength:=smoothstep(.22,.42,base.s)
	if strength<=0.:return base
	if fine:
		return Color.from_hsv(base.h,minf(.88,base.s*(1.+.38*strength)),minf(1.,base.v*(1.+.16*strength)),base.a)
	var neutral:=Color(base.get_luminance(),base.get_luminance(),base.get_luminance(),base.a)
	return base.lerp(neutral,.48*strength)
