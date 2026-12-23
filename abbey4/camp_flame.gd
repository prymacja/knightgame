extends RefCounted
# Ragged Flare: four coherent turbulent flame sequences share a common seam. The selected
# bank varies deterministically by world seed and elapsed time, never
# immediately repeating. Every frame follows one regular timebase; the
# baked variation changes the shape, not the clock's direction or speed.
const ATLAS=preload("res://art/dungeon_props/flame_candidates/camp_flame_flare.png")
const CELL:=Vector2i(36,30)
const HEARTH:=Vector2i(18,26)
const FPS:=21.
const BANK_LENGTH:=48
const BANKS:=4
const COLS:=16
const SPARK_OFFSETS:=[Vector2(-14,-16),Vector2(-10,-28),Vector2(-4,-36),Vector2(0,-18),Vector2(4,-30),Vector2(10,-21),Vector2(14,-12)]
const Torch=preload("res://torch_flame.gd")

# Optional test-session preview only; gameplay always uses ATLAS unless a
# dedicated preview script explicitly supplies a candidate texture.
static var preview_atlas:Texture2D

static func texture()->Texture2D:
	return preview_atlas if preview_atlas!=null else ATLAS

static func bank_at(epoch:int,seed:int)->int:
	# Two interleaved pairs prevent even accidental adjacent repeats.
	return 2*posmod(hash(Vector2i(seed,epoch)),2)+posmod(epoch,2)

static func tick_at(clock:float)->int:
	# One stable authored frame per tick. The surface compositor and live
	# dungeon both use this exact selection, without cadence warping.
	return maxi(0,floori(clock*FPS+.000001))

static func source_for_tick(tick:int,seed:int)->Rect2i:
	var epoch:=floori(float(tick)/BANK_LENGTH)
	var frame:=bank_at(epoch,seed)*BANK_LENGTH+posmod(tick,BANK_LENGTH)
	return rect_at(frame)

static func source_at(clock:float,seed:int)->Rect2i:
	return source_for_tick(tick_at(clock),seed)

static func rect_at(frame:int)->Rect2i:
	return Rect2i(Vector2i(posmod(frame,COLS)*CELL.x,floori(float(frame)/COLS)*CELL.y),CELL)

static func sparks(clock:float,seed:int,origin:Vector2)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for index in SPARK_OFFSETS.size():
		var offset:Vector2=SPARK_OFFSETS[index]
		result.append_array(Torch.mounted_sparks(clock,hash(Vector2i(seed,index)),origin+offset))
	return result
