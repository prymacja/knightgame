extends "res://travel_view.gd"

# All five overland villages share the authored settlement layout,
# but their IDs and precise world-return positions are recorded separately.
# The eastern POI is Village D, a dedicated leper sprite/AI test population.
const LEPER_TEST_ID:="east"
const LEPER_TEST_ENTRY:=Vector2(600,510)

static func entry_position(id:String)->Vector2:
	var authored:=SettlementLayout.entry("village",id==LEPER_TEST_ID)
	return authored if authored.is_finite() else (LEPER_TEST_ENTRY if id==LEPER_TEST_ID else Vector2(416,500))
const VILLAGE_LANDMARKS := [
	{"position": Vector2(540, 324), "label": "Provisioner", "prompt": "Buy provisions?", "destination": "supplies"},
	{"position": Vector2(380, 540), "label": "Village path", "prompt": "Return to the world map?", "destination": "world"},
	{"position": Vector2(846, 396), "label": "Tavern", "prompt": "Enter the tavern?", "destination": "tavern"},
]
var village_label := "Village"
var village_id:=""

func is_leper_testing()->bool:return village_id==LEPER_TEST_ID

func _ready()->void:
	mode="village"
	super()

func _local_landmarks()->Array:return native_layout.landmarks.duplicate(true) if not native_layout.is_empty() else VILLAGE_LANDMARKS.duplicate(true)
func _legacy_sites()->Array:return VILLAGE_LANDMARKS.duplicate(true)
func _settlement_title()->String:return village_label
func _leper_test()->bool:return is_leper_testing()
func _make_settlement_scenery()->Array[Dictionary]:
	if not native_layout.is_empty():return super()
	var houses:Array[Dictionary]=[]
	for record:Array in [[Vector2(478,292),124.,Color("594736")],[Vector2(216,342),112.,Color("554634")],[Vector2(778,362),136.,Color("68503a")],[Vector2(1010,262),112.,Color("504837")],
		[Vector2(1380,375),124.,Color("594736")],[Vector2(1680,360),112.,Color("554634")],[Vector2(2070,375),136.,Color("68503a")],[Vector2(1840,950),124.,Color("504837")],[Vector2(1450,980),112.,Color("68503a")],[Vector2(1000,1120),124.,Color("594736")],[Vector2(480,1040),112.,Color("554634")]]:
		houses.append(_house_record(record[0],record[1],record[2]))
	return houses

func _road_rects()->Array:
	return [Rect2(352,470,220,82),Rect2(510,304,62,246),Rect2(352,550,48,70),Rect2(560,470,1700,52),Rect2(818,374,52,148),
		Rect2(1410,387,62,103),Rect2(1710,372,62,118),Rect2(2110,387,62,103),Rect2(1720,522,62,530),Rect2(460,1050,1530,62),Rect2(1500,992,48,88),Rect2(1880,962,48,118)]
