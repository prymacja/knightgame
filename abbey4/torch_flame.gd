extends RefCounted

# One authored native flame loop shared by wall-mounted and hand-held torches.
# The pale core stays on the carried light anchor while the higher flame
# tips flicker. Each frame has the same 11 x 16 native texel footprint.
const ATLAS = preload("res://art/wall_torch_flame.png")
const CELL := Vector2i(11,16)
const CORE := Vector2i(5,12)
const FRAME_COUNT := 3
const FPS := 12.
static var _pigments: Image

static func frame_at(clock:float) -> int:
	return posmod(floori(clock*FPS),FRAME_COUNT)

static func pigments() -> Image:
	if _pigments==null:
		_pigments=ATLAS.get_image()
	return _pigments
