extends RefCounted

## Condition icons authored at 20 native square texels. The drawn row
## is exactly 40 logical pixels tall, fitting the paired vitals inlays.
## No inactive placeholders and no animation affecting UI pixel pitch.
const NATIVE_SIZE:=20
const PITCH:=2.
const SIZE:=NATIVE_SIZE*PITCH
const SPACING:=4.
const ICONS:Dictionary={
	"burning":preload("res://art/status_icons/burning.png"),
	"diseased":preload("res://art/status_icons/diseased.png"),
	"poisoned":preload("res://art/status_icons/poisoned.png"),
}
const ORDER:=["burning","diseased","poisoned"]

static func active(burning:bool,diseased:bool,poisoned:bool)->Array[String]:
	var ids:Array[String]=[]
	if burning:ids.append(ORDER[0])
	if diseased:ids.append(ORDER[1])
	if poisoned:ids.append(ORDER[2])
	return ids

static func actor_active(actor)->Array[String]:
	if actor.hp<=0.:return []
	return active(actor.burn_remaining>0.,actor.diseased,actor.poison_remaining>0.)

static func cells(at:Vector2,ids:Array[String])->Array[Rect2]:
	var result:Array[Rect2]=[]
	var start:=at.snapped(Vector2.ONE*PITCH)
	for i in ids.size():
		result.append(Rect2(start+Vector2(float(i)*(SIZE+SPACING),0.),Vector2.ONE*SIZE))
	return result

static func draw(canvas:CanvasItem,at:Vector2,ids:Array[String])->void:
	var boxes:=cells(at,ids)
	for i in ids.size():
		canvas.draw_texture_rect(ICONS[ids[i]],boxes[i],false)
