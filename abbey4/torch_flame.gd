extends RefCounted

# Six authored native flame cells, shared by mounted and carried torches.
# The core stays fixed while the flame leans, forks and collapses.
const ATLAS = preload("res://art/wall_torch_flame.png")
const SPARKS = preload("res://art/torch_sparks.png")
const CELL := Vector2i(11,16)
const CORE := Vector2i(5,12)
const FRAME_COUNT := 6
const FPS := 14.
# A reserved low-green hero material subtype marks flame pigment only.
# Keep the pale source/core distinguishable for world-space spark births.
const HOT_MATERIAL := Color(.1,.03,1.)
const TONGUE_MATERIAL := Color(.1,.03,.85)
const SLOT := .44
const MAX_AGE := 1.35
static var _pigments: Image

# Compact torchhead and hand-authored native trajectories for each screen
# direction of motion. The center is the unchanged visual flame core; long
# tongues bend away from travel and rise as they cool. These are native
# pixel offsets, not rotations or rescaled samples of the steady flame.
const STRIKE_HEAD := [
	"...o...",
	"..ogo..",
	".ogwgo.",
	".ggwgg.",
	"ogwWwgo",
	".ogwgo.",
	"..ogo..",
]
const STRIKE_PALETTE := {
	"r":Color("9f3c21"), "o":Color("e76728"), "g":Color("ffb849"),
	"w":Color("ffe6a1"), "W":Color("fff4d4"),
}
# E, SE, S, SW, W, NW, N, NE motion respectively.
const STRIKE_TAILS := [
	[Vector2i(-2,0),Vector2i(-3,-1),Vector2i(-4,-1),Vector2i(-5,-1),Vector2i(-6,-2),Vector2i(-7,-2),Vector2i(-8,-3)],
	[Vector2i(-2,-2),Vector2i(-3,-3),Vector2i(-4,-4),Vector2i(-4,-5),Vector2i(-5,-6),Vector2i(-6,-7),Vector2i(-7,-8)],
	[Vector2i(0,-2),Vector2i(0,-3),Vector2i(-1,-4),Vector2i(-1,-5),Vector2i(-2,-6),Vector2i(-1,-7),Vector2i(-2,-8)],
	[Vector2i(2,-2),Vector2i(3,-3),Vector2i(4,-4),Vector2i(4,-5),Vector2i(5,-6),Vector2i(6,-7),Vector2i(7,-8)],
	[Vector2i(2,0),Vector2i(3,-1),Vector2i(4,-1),Vector2i(5,-1),Vector2i(6,-2),Vector2i(7,-2),Vector2i(8,-3)],
	[Vector2i(2,2),Vector2i(3,3),Vector2i(4,4),Vector2i(5,4),Vector2i(6,4),Vector2i(7,3),Vector2i(8,3)],
	[Vector2i(0,2),Vector2i(0,3),Vector2i(1,4),Vector2i(1,5),Vector2i(2,6),Vector2i(3,6),Vector2i(3,5)],
	[Vector2i(-2,2),Vector2i(-3,3),Vector2i(-4,4),Vector2i(-5,4),Vector2i(-6,4),Vector2i(-7,3),Vector2i(-8,3)],
]

# The six independent flame ticks vary the tongue length and hot fragments.
# Wind-up/recovery retain a short tail rather than a full standing flame.
static func strike_pixels(motion:Vector2, phase:int, tick:int) -> Dictionary:
	var heading:=posmod(roundi(motion.angle()*8./TAU),8)
	var tail:Array=STRIKE_TAILS[heading]
	var extent:=mini(tail.size(),4+int(tick in [1,2,4])+int(tick in [2,5])+int(phase>=4 and phase<=9))
	var result:Dictionary={}
	for i in range(extent-1,-1,-1):
		var p:Vector2i=tail[i]
		var side:=Vector2i(Vector2(motion.normalized().orthogonal()).round())
		if i<4:
			result[p+side]="o" if i<2 else "r"
			result[p-side]="r"
		result[p]="g" if i<2 else ("o" if i<extent-1 else "r")
	for y in STRIKE_HEAD.size():
		for x in STRIKE_HEAD[y].length():
			var c:String=STRIKE_HEAD[y][x]
			if c!=".":
				result[Vector2i(x-3,y-4)]=c
	# Separate one-texel fork remains in the same part/depth, not a light.
	if tick in [1,4] and extent>=5:
		result[tail[extent-1]+Vector2i(0,-2)]="o"
	return result


static func frame_at(clock:float) -> int:
	return posmod(floori(clock*FPS),FRAME_COUNT)

static func pigments() -> Image:
	if _pigments==null:
		_pigments=ATLAS.get_image()
	return _pigments

# Independent seeded, jittered births. Neither render frequency nor combat RNG
# affects emission. A skipped slot means no spark; some torches go quiet briefly.
static func event(seed:int,slot:int) -> Dictionary:
	return Emitter.event(seed,slot)

static func sample(particle:Dictionary,clock:float,origin:Vector2) -> Dictionary:
	return Emitter.sample(particle,clock,origin)

# A fixed wall flame can evaluate the few live particles directly. Positions
# stay attached to its projected wick as the virtual eye moves.
static func mounted_sparks(clock:float,seed:int,origin:Vector2) -> Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for slot in range(maxi(0,floori((clock-MAX_AGE)/SLOT)),floori(clock/SLOT)+1):
		var p:=event(seed,slot)
		if not p.is_empty():
			var s:=sample(p,clock,origin)
			if not s.is_empty(): result.append(s)
	return result

# Moving flames capture their world position at the birth time. The ember is
# then independent of the hand, so walking/turning leaves a brief floating trail.
class Emitter:
	static func event(seed:int,slot:int) -> Dictionary:
		var rng:=RandomNumberGenerator.new()
		rng.seed=hash(Vector2i(seed,slot))
		if rng.randf()>.58: return {}
		return {"birth":(float(slot)+rng.randf_range(.10,.90))*SLOT,
			"life":rng.randf_range(.75,MAX_AGE), "offset":Vector2(rng.randf_range(-4.,4.),-10.),
			"velocity":Vector2(rng.randf_range(-6.,6.),rng.randf_range(-21.,-13.)),
			"phase":rng.randf_range(0.,TAU)}

	static func sample(particle:Dictionary,clock:float,origin:Vector2) -> Dictionary:
		var age:float=clock-particle.birth
		if age<0. or age>=particle.life: return {}
		var phase:float=particle.phase
		var drift:=Vector2((sin(phase+age*3.)-sin(phase))*2.,0.)
		var pos:Vector2=origin+particle.offset+particle.velocity*age+drift
		return {"position":pos.snapped(Vector2(2,2)),"tone":mini(3,floori(age/particle.life*4.))}
	var seed:int
	var previous_clock:float=-1.
	var previous_origin:=Vector2.ZERO
	var previous_ground:=0.
	var was_active:=false
	var live:Array[Dictionary]=[]
	func _init(id:int) -> void:
		seed=id
	func update(clock:float,origin:Vector2,active:bool,ground_y:=0.) -> Array[Dictionary]:
		if previous_clock<0. or clock<previous_clock or clock-previous_clock>MAX_AGE:
			live.clear()
			previous_clock=clock
			previous_origin=origin
			previous_ground=ground_y
			was_active=active
		if active and was_active and clock>previous_clock:
			for slot in range(maxi(0,floori(previous_clock/SLOT)),floori(clock/SLOT)+1):
				var p:=event(seed,slot)
				if p.is_empty() or p.birth<=previous_clock or p.birth>clock: continue
				var blend:float=(p.birth-previous_clock)/(clock-previous_clock)
				p.origin=previous_origin.lerp(origin,blend)
				p.ground_y=lerpf(previous_ground,ground_y,blend)
				live.append(p)
		var result:Array[Dictionary]=[]
		for i in range(live.size()-1,-1,-1):
			var s:=sample(live[i],clock,live[i].origin)
			if s.is_empty(): live.remove_at(i)
			else:
				s.lift=maxf(0.,live[i].ground_y-s.position.y)
				result.append(s)
		previous_clock=clock
		previous_origin=origin
		previous_ground=ground_y
		was_active=active
		return result
