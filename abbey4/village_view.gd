extends "res://travel_view.gd"

# Placeholder interior. All five overland villages share this local layout,
# but their IDs and precise world-return positions are recorded separately.
# The eastern POI is Village D, a dedicated leper sprite/AI test population.
const LEPER_TEST_ID:="east"
const LEPER_TEST_ENTRY:=Vector2(600,510)

static func entry_position(id:String)->Vector2:
	return LEPER_TEST_ENTRY if id==LEPER_TEST_ID else Vector2(416,500)
const VILLAGE_LANDMARKS := [
	{"position": Vector2(540, 324), "label": "Provisioner", "prompt": "Buy provisions?", "destination": "supplies"},
	{"position": Vector2(380, 540), "label": "Village path", "prompt": "Return to the world map?", "destination": "world"},
	{"position": Vector2(846, 396), "label": "Tavern", "prompt": "Enter the tavern?", "destination": "tavern"},
]
var village_label := "Village"
var village_id:=""

func is_leper_testing()->bool:return village_id==LEPER_TEST_ID

func _ready() -> void:
	mode = "village"
	super()
	landmarks = VILLAGE_LANDMARKS.duplicate(true)
	_populate_settlement(-1,is_leper_testing())

func _settlement_scenery()->Array[Dictionary]:
	var houses:Array[Dictionary]=[]
	for record:Array in [[Vector2(478,292),124.,Color("594736")],[Vector2(216,342),112.,Color("554634")],[Vector2(778,362),136.,Color("68503a")],[Vector2(1010,262),112.,Color("504837")]]:
		var at:Vector2=record[0]
		var width:float=record[1]
		houses.append({"at":at,"width":width,"roof":record[2],"bounds":Rect2(at-Vector2(8,92),Vector2(width+16,104))})
	return houses

func _draw_settlement_scenery(scenery:Dictionary)->void:
	_house(scenery.at,scenery.width,scenery.roof)

func _house(at: Vector2, width: float, roof: Color) -> void:
	# Native two-world-unit texels, not enlarged versions of the tiny
	# overland buildings. The facades are placeholders for later art.
	var height := 48.
	draw_rect(Rect2(at - Vector2(6,0), Vector2(width + 12, 12)), Color("292c22"))
	draw_rect(Rect2(at - Vector2(0,height),Vector2(width,height)), Color("6b6046"))
	draw_rect(Rect2(at - Vector2(0,8),Vector2(width,8)), Color("433b2b"))
	for x in range(0,int(width),24):
		draw_rect(Rect2(at + Vector2(x,-height),Vector2(4,height)), Color("383125"))
	draw_rect(Rect2(at + Vector2(0,-height),Vector2(width,4)), Color("443a2b"))
	draw_rect(Rect2(at + Vector2(width * .5-12,-28), Vector2(24,28)), Color("24251e"))
	draw_rect(Rect2(at + Vector2(width * .5-10,-26), Vector2(4,26)), Color("504332"))
	for y in range(0,42,2):
		var margin := floorf((width*.5+8)*float(y)/42./2.)*2.
		var shade:=roof.darkened(.24) if y%6==0 else roof
		draw_rect(Rect2(at+Vector2(-8+margin,-height-y-2),Vector2(width+16-2*margin,2)),shade)

func _draw() -> void:
	if size.x <= 0. or size.y <= 0.: return
	var scale_factor := size / MAP_SIZE
	draw_set_transform(-camera_offset * scale_factor,0.,scale_factor)
	draw_rect(Rect2(Vector2.ZERO,map_extent),Color("414638"))
	for index in texture_marks.size():
		var point := texture_marks[index].snapped(Vector2(2,2))
		draw_rect(Rect2(point,Vector2(2+2*(index%3),2)),Color("515341") if index%3==0 else Color("343a2f"))
	# A broad dirt track connects the exit, provisioner and tavern.
	draw_rect(Rect2(352,470,220,82),Color("59533e"))
	draw_rect(Rect2(510,330,62,220),Color("59533e"))
	draw_rect(Rect2(352,550,48,70),Color("59533e"))
	draw_rect(Rect2(560,470,310,52),Color("59533e"))
	draw_rect(Rect2(818,404,52,118),Color("59533e"))
	for point in texture_marks:
		if Rect2(352,470,220,82).has_point(point) or Rect2(510,330,62,220).has_point(point) or Rect2(560,470,310,52).has_point(point) or Rect2(818,404,52,118).has_point(point):
			draw_rect(Rect2(point.snapped(Vector2(2,2)),Vector2(4,2)),Color("686047"))
	_draw_settlement()
	draw_set_transform(Vector2.ZERO,0.,scale_factor)
	_draw_environment_tint()
	draw_set_transform(-camera_offset*scale_factor,0.,scale_factor)
	_draw_settlement_labels()
	draw_set_transform(Vector2.ZERO,0.,scale_factor)
	_draw_map_heading(village_label,Vector2(640,80))
	_draw_travel_hint()
	if show_instructions:
		_draw_centered("WASD or arrows to move",Vector2(640,682),19,TEXT)
