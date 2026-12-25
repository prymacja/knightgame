extends RefCounted

## Cosmetic status only. The state belongs to the affected entity, not
## the HUD or an area effect. No contact or damage semantics.
const KEY:=&"stinky_status"
const PITCH:=2.
const COUNT:=4
# Seven native texels, not seven scaled screen pixels.
const RISE:=7.*PITCH
const INK:=Color("171610")
const WING:=Color("777061")

static func state(actor:Variant)->Dictionary:
	if actor is Dictionary:return actor.get(KEY,{})
	if actor is Object and is_instance_valid(actor):return actor.get_meta(KEY,{})
	return {}

static func active(actor:Variant)->bool:
	return not state(actor).is_empty()

# A stable seed can be supplied from a resident/encounter identity without
# consuming gameplay RNG. Reapplication preserves phase; clear removes it.
static func apply(actor:Variant,seed_value:int=0)->void:
	if active(actor):return
	var record:Dictionary={"elapsed":0., "seed":posmod(seed_value,65521)}
	if actor is Dictionary:actor[KEY]=record
	elif actor is Object and is_instance_valid(actor):actor.set_meta(KEY,record)

static func clear(actor:Variant)->void:
	if actor is Dictionary:actor.erase(KEY)
	elif actor is Object and is_instance_valid(actor) and actor.has_meta(KEY):actor.remove_meta(KEY)

static func advance(actor:Variant,dt:float)->void:
	var record:=state(actor)
	if not record.is_empty():
		record.elapsed=float(record.elapsed)+maxf(0.,dt)

# Independent phase, direction changes and flutter speed per fly; smooth
# perturbations avoid random respawning/teleporting points every frame.
# Fit the actual occupied sprite, including the much shorter prone body.
static func fly_position(record:Dictionary,body:Rect2,i:int)->Vector2:
	var t:=float(record.elapsed)
	var roll:=posmod(int(record.seed)*37+i*17389+319,65521)
	var phase:=float(roll)/65521.*TAU+float(i)*TAU/COUNT
	var turn:=1. if i%2==0 else -1.
	var angle:=phase+turn*t*(1.9+.43*float(i))+sin(t*(3.1+.48*i)+phase*1.7)*.53
	var pulse:=.88+.12*sin(t*(4.4+.68*i)+phase*.7)
	var center:=body.position+body.size*Vector2(.5,.43)-Vector2(0,RISE)
	var extent:=Vector2(maxf(12.,body.size.x*.53+4.),maxf(10.,body.size.y*.32+4.))
	var drift:=Vector2(sin(t*(5.2+.22*i)+phase*2.),cos(t*(4.8+.31*i)-phase))*2.4
	return (center+Vector2(cos(angle),sin(angle))*extent*pulse+drift).snapped(Vector2.ONE*PITCH)

# Shared pixel stream for simple settlement drawing and the paired dungeon
# pigment/material buffers. No RNG or per-emitter saved animation state.
static func pixels(record:Dictionary,body:Rect2)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	if record.is_empty() or not body.has_area():return result
	for i in COUNT:
		var at:=fly_position(record,body,i)
		# One native near-black body texel; an intermittent muted adjacent
		# wing pixel suggests a flutter, rather than a luminous particle.
		var flicker:=posmod(floori(float(record.elapsed)*11.+i*2.+float(int(record.seed)%7)),7)
		if flicker==0 or flicker==1:
			var side:float=1. if flicker==0 else -1.
			result.append({"position":at+Vector2(side*PITCH,-PITCH),"color":WING})
		result.append({"position":at,"color":INK})
	return result

static func draw(canvas:CanvasItem,actor:Variant,body:Rect2)->void:
	for pixel in pixels(state(actor),body):
		canvas.draw_rect(Rect2(pixel.position,Vector2.ONE*PITCH),pixel.color)
