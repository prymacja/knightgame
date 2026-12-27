extends RefCounted

# The old arena occupies three southern fighting rooms, a narrow passage,
# and the massive ossuary around the Regent. This hand-authored replacement
# retains that silhouette and original arena coordinates; only perimeter
# masonry and ordinary persistent floor features have been adapted.
const BOUNDS:=Rect2(52,-1924,1624,2434)
const WALLS: Array[Rect2]=[
	Rect2(52,-1924,1624,20),Rect2(52,-1904,20,1480),Rect2(1656,-1904,20,1480),
	Rect2(52,-424,662,34),Rect2(934,-424,742,34),
	Rect2(714,-424,36,600),Rect2(898,-424,36,600),
	Rect2(52,156,662,20),Rect2(934,156,742,20),
	Rect2(52,176,20,314),Rect2(1656,176,20,314),Rect2(52,490,1624,20),
	Rect2(548,176,40,116),Rect2(548,408,40,82),Rect2(1124,176,40,54)
]
const REGIONS: Array[Rect2]=[
	Rect2(52,-1924,1624,1534),Rect2(714,-424,220,600),Rect2(52,156,1624,354)
]
const ROCKS: Array[Vector3]=[
	Vector3(178,250,39),Vector3(432,416,46),Vector3(482,226,21),
	Vector3(736,252,31),Vector3(680,432,47),Vector3(1064,440,28),
	Vector3(1246,390,36),Vector3(1542,260,52),Vector3(1432,226,20)
]
const BOSS_ID:="foe_boss1_basilisk"
const BOSS_POSITION:=Vector2(470,-1560)
# Same iron stand/flame, triple ordinary brazier output. The broad arena
# radius was deliberately authored before the special power modifier.
const BRAZIER_POWER:=3.
const BRAZIER_RADIUS:=440.
const OSSUARY:=Rect2(72,-1904,1584,1480)
const ENTRY:=Vector2(310,205)
const EXIT:=Vector2(824,-1875)
const CAMP:=Vector2(390,261)
const ROOMS: Array[Vector2]=[
	Vector2(340,330),Vector2(844,350),Vector2(1370,345),
	Vector2(824,-110),Vector2(422,-1420),Vector2(1200,-890)
]
const DOORWAYS: Array[Vector2]=[Vector2(568,350),Vector2(1138,290),Vector2(824,176),Vector2(824,-390)]
const ENEMIES: Array[Dictionary]=[
	{"id":"foe_boss1_penitent_west","position":Vector2(633,348),"kind":"demon","sprite":"penitent","hp_scale":1.},
	{"id":"foe_boss1_penitent_east","position":Vector2(1056,283),"kind":"demon","sprite":"penitent","hp_scale":1.},
	{"id":"foe_boss1_cantor","position":Vector2(1460,390),"kind":"possessed","sprite":"cantor","hp_scale":1.},
	{"id":"foe_boss1_small_demon","position":Vector2(1360,-620),"kind":"demon","sprite":"small_demon","hp_scale":1.},
	{"id":"foe_boss1_penitent_ossuary","position":Vector2(340,-800),"kind":"demon","sprite":"penitent","hp_scale":1.},
	{"id":BOSS_ID,"position":BOSS_POSITION,"kind":"dragon","sprite":"basilisk","hp_scale":1.,"boss_one":true},
	{"id":"foe_boss1_amphisbaena","position":Vector2(1180,-1420),"kind":"dragon","sprite":"dragon","hp_scale":1.8}
]
const GATES: Array[Dictionary]=[
	{"kind":"entry","wall":7,"sill":Vector2(310,176),"position":ENTRY},
	{"kind":"exit","wall":0,"sill":Vector2(824,-1904),"position":EXIT}
]
const FIXTURES: Array[Dictionary]=[
	{"id":"boss1_torch_west","kind":"torch","wall":7,"sill":Vector2(474,176),"position":Vector2(474,205)},
	{"id":"boss1_torch_east","kind":"torch","wall":8,"sill":Vector2(1330,176),"position":Vector2(1330,205)},
	{"id":"boss1_torch_north","kind":"torch","wall":0,"sill":Vector2(1110,-1904),"position":Vector2(1110,-1875)},
	{"id":"boss1_brazier","kind":"brazier","wall":-1,"sill":Vector2(1040,-490),"position":Vector2(1040,-490)},
	# The former three-wick fixture keeps its stable ID and lit ledger.
	{"id":"boss1_candles","kind":"brazier","wall":-1,"sill":Vector2(300,-1460),"position":Vector2(300,-1460),"radius":BRAZIER_RADIUS,"arena":true,"boss_room_brazier":true},
	{"id":"boss1_brazier_northwest","kind":"brazier","wall":-1,"sill":Vector2(425,-1760),"position":Vector2(425,-1760),"radius":BRAZIER_RADIUS,"arena":true,"boss_room_brazier":true},
	{"id":"boss1_brazier_east","kind":"brazier","wall":-1,"sill":Vector2(690,-1460),"position":Vector2(690,-1460),"radius":BRAZIER_RADIUS,"arena":true,"boss_room_brazier":true}
]
const PROPS: Array[Dictionary]=[
	{"id":"cache_boss1_west","kind":"chest","heading":2,"position":Vector2(245,376),"cache":true},
	{"id":"boss1_crate","kind":"crate_stack_small","heading":5,"position":Vector2(140,393)},
	{"id":"boss1_barrel","kind":"barrel","heading":1,"position":Vector2(300,443)},
	{"id":"boss1_sarcophagus","kind":"sarcophagus","heading":2,"position":Vector2(1320,329)},
	{"id":"boss1_urn","kind":"urn","heading":5,"position":Vector2(1510,420)},
	{"id":"boss1_brazier_prop","kind":"brazier","heading":0,"position":Vector2(1040,-490),"fixture":"boss1_brazier"},
	{"id":"boss1_mineral","kind":"mineral_deposit","heading":0,"position":Vector2(340,-1200)},
	{"id":"boss1_urn_ossuary","kind":"urn","heading":1,"position":Vector2(1320,-1660)},
	{"id":"boss1_cocoon","kind":"spider_cocoon","heading":4,"position":Vector2(280,-1680)},
	{"id":"boss1_arena_west","kind":"brazier","heading":0,"position":Vector2(300,-1460),"fixture":"boss1_candles"},
	{"id":"boss1_arena_northwest","kind":"brazier","heading":0,"position":Vector2(425,-1760),"fixture":"boss1_brazier_northwest"},
	{"id":"boss1_arena_east","kind":"brazier","heading":0,"position":Vector2(690,-1460),"fixture":"boss1_brazier_east"}
]
