extends RefCounted

## Light is a translucent native likeness; Dark retains its one-cell black
## inner contour. Preserve authored footprint and transparent holes.
enum State { NORMAL, LIGHT, DARK }
const INTERIOR_ALPHA:=.10 # Dark interior
const LIGHT_ALPHA:=.40 # More of the authored texture, no solid rim
const LIGHT_TAG:=87./255.
const DARK_TAG:=94./255.
const CARDINALS:=[Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]

static func active(state:int)->bool:return state==State.LIGHT or state==State.DARK
static func material_tag(state:int)->float:return LIGHT_TAG if state==State.LIGHT else DARK_TAG
static func occupied(source:Image,point:Vector2i)->bool:
	return Rect2i(Vector2i.ZERO,source.get_size()).has_point(point) and source.get_pixelv(point).a>=.42
static func contour(source:Image,point:Vector2i)->bool:
	if not occupied(source,point):return false
	for offset:Vector2i in CARDINALS:
		if not occupied(source,point+offset):return true
	return false
static func image(source:Image,state:int)->Image:
	if not active(state):return source
	var result:=Image.create_empty(source.get_width(),source.get_height(),false,Image.FORMAT_RGBA8)
	var light:=state==State.LIGHT
	var box:=source.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var point:=Vector2i(x,y)
			if not occupied(source,point):continue
			if not light and contour(source,point):result.set_pixelv(point,Color.BLACK)
			else:
				var tone:=source.get_pixelv(point)
				tone.a=LIGHT_ALPHA if light else INTERIOR_ALPHA
				result.set_pixelv(point,tone)
	return result
static func wardrobe_pixels(model,state:int)->Image:
	var native:=image(model.pixels,state)
	if not active(state):native=native.duplicate() as Image
	native.resize(native.get_width()*2,native.get_height()*2,Image.INTERPOLATE_NEAREST)
	return native
