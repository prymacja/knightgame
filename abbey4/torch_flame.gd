extends RefCounted

# Six authored native flame cells, shared by mounted and carried torches.
# The core stays fixed while the flame leans, forks and collapses.
const ATLAS = preload("res://art/wall_torch_flame.png")
const SPARKS = preload("res://art/torch_sparks.png")
const CELL := Vector2i(11,16)
const CORE := Vector2i(5,12)
const FRAME_COUNT := 6
const FPS := 14.
const SLOT := .44
const MAX_AGE := 1.35
static var _pigments: Image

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
