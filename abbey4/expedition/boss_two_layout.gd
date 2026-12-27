extends RefCounted

# Developer staging only. Stable independent floor, no authored final
# boss attacks or reward balance yet. All coordinates are native world units.
const BOSS_ID:="foe_boss2_idol"
const BOSS_POSITION:=Vector2(824,-126)
const BOUNDS:=Rect2(392,-422,864,912)
const SANCTUM:=Rect2(412,-402,824,872)
const ENTRY:=Vector2(824,438)
const EXIT:=Vector2(824,-371)
const CAMP:=Vector2(1096,356)
const WALLS:Array[Rect2]=[
	Rect2(392,-422,864,20),Rect2(392,-402,20,872),Rect2(1236,-402,20,872),Rect2(392,470,864,20)
]
const REGIONS:Array[Rect2]=[BOUNDS]
const GATES:Array[Dictionary]=[
	{"kind":"entry","wall":3,"sill":Vector2(824,470),"position":ENTRY,"normal":Vector2.UP},
	{"kind":"exit","wall":0,"sill":Vector2(824,-402),"position":EXIT,"normal":Vector2.DOWN}
]
# Existing boss-room triple output braziers illuminate the worship circle;
# two ordinary braziers announce the entrance without bleaching the altar.
const FIXTURES:Array[Dictionary]=[
	{"id":"boss2_west_brazier","kind":"brazier","wall":-1,"position":Vector2(668,-210),"sill":Vector2(668,-210),"radius":440.,"arena":true,"boss_room_brazier":true},
	{"id":"boss2_east_brazier","kind":"brazier","wall":-1,"position":Vector2(980,-210),"sill":Vector2(980,-210),"radius":440.,"arena":true,"boss_room_brazier":true},
	{"id":"boss2_southwest_brazier","kind":"brazier","wall":-1,"position":Vector2(748,-22),"sill":Vector2(748,-22),"radius":440.,"arena":true,"boss_room_brazier":true},
	{"id":"boss2_southeast_brazier","kind":"brazier","wall":-1,"position":Vector2(900,-22),"sill":Vector2(900,-22),"radius":440.,"arena":true,"boss_room_brazier":true},
	{"id":"boss2_entry_west","kind":"brazier","wall":-1,"position":Vector2(732,346),"sill":Vector2(732,346),"radius":260.,"arena":true},
	{"id":"boss2_entry_east","kind":"brazier","wall":-1,"position":Vector2(916,346),"sill":Vector2(916,346),"radius":260.,"arena":true}
]
# A ring with a wider front arc and an unobstructed central approach.
const WORSHIPPERS:Array[Vector2]=[
	Vector2(742,-238),Vector2(906,-238),Vector2(692,-92),Vector2(956,-92),
	Vector2(680,32),Vector2(968,32),Vector2(754,172),Vector2(894,172)
]
static func enemies()->Array[Dictionary]:
	var result:Array[Dictionary]=[{"id":BOSS_ID,"position":BOSS_POSITION,"kind":"idol","sprite":"idol","hp_scale":1.}]
	for i in WORSHIPPERS.size():
		result.append({"id":"foe_boss2_cultist_%d"%i,"position":WORSHIPPERS[i],"kind":"cultist","sprite":"bandit","bandit_seed":4002+i,"bandit_grade_cap":0,"idol_worship":true})
	return result
