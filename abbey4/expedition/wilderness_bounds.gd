extends RefCounted
# Shared lightweight geometry contract; the picker can calculate its
# terrain extent without synchronously parsing the procedural layout graph.
const LEGACY:=Rect2(240,-260,1152,712)
const WIDE:=Rect2(0,-408,1632,1008)
const CLEAR_MIDDLE_SIZE:=Vector2(940,500)
const TERRAIN_MARGIN:=192.
