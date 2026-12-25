extends RefCounted

## The detached Angel is luminous by nature, not an equipped flame. Both
## flat-pigment previews share a native, strictly white illumination recipe.
## Each field is cached once; only the Test ground anchor moves. There is
## no TIME, equipment condition, flame clock, particle or heading input.
const NATIVE_SIZE:=Vector2i(177,145)
const STUDIO_SIZE:=Vector2i(99,91)
const STUDIO_OPACITY:=.38
const WORLD_PITCH:=2.
const WORLD_HEIGHT:=39.
const BAYER:=[0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
static var _texture:ImageTexture
static var _studio_texture:ImageTexture

static func texture()->ImageTexture:
	if _texture==null:_texture=_build(NATIVE_SIZE)
	return _texture

static func studio_texture()->ImageTexture:
	if _studio_texture==null:_studio_texture=_build(STUDIO_SIZE)
	return _studio_texture

static func _build(native_size:Vector2i)->ImageTexture:
	var pixels:=Image.create_empty(native_size.x,native_size.y,false,Image.FORMAT_RGBA8)
	var midpoint:=Vector2(native_size-Vector2i.ONE)*.5
	for y in native_size.y:
		for x in native_size.x:
			var radius:=((Vector2(x,y)-midpoint)/midpoint).length()
			# Strong white inner light, gently falling through the native
			# ordered bands. No detached rings or additive stacking.
			var power:=pow(1.-smoothstep(.08,1.,radius),1.25)
			if power<=0.:continue
			var levels:=48.
			var threshold:float=(float(BAYER[(y%4)*4+x%4])+.5)/16.
			var alpha:=floorf(power*levels+threshold)/levels
			if alpha>0.:pixels.set_pixel(x,y,Color(1.,1.,1.,alpha))
	return ImageTexture.create_from_image(pixels)

# An art editor is not the world. The smaller restrained preview field
# preserves the native pitch, fades entirely inside its stage, and keeps
# pale feather edge clusters distinguishable from the background.
static func studio_bounds(stage_size:Vector2,pitch:float)->Rect2:
	var extent:=Vector2(STUDIO_SIZE)*pitch
	return Rect2((stage_size*.5-extent*.5).snapped(Vector2.ONE*pitch),extent)

# Native pitch is 2 world units, or 4 display units in Sprite Studio. The
# field's centre is at fixed torso height, irrespective of pose or facing.
static func bounds(foot:Vector2,pitch:float)->Rect2:
	var snapped_foot:=foot.snapped(Vector2.ONE*pitch)
	var center:=snapped_foot-Vector2(0.,WORLD_HEIGHT*pitch/WORLD_PITCH)
	var extent:=Vector2(NATIVE_SIZE)*pitch
	return Rect2((center-extent*.5).snapped(Vector2.ONE*pitch),extent)
