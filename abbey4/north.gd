extends RefCounted

const REGENT := Vector2(824,-1100)
const VOID := [Rect2(0,-390,714,546),Rect2(934,-390,794,546)]
# Low bones are capsules in floor coordinates, relative to the spine.
# The skull and upper ribs overhang otherwise navigable stone.
const BONES := [
	# The two lowest ribs rest on the ground. Walk through the open
	# sternum to the spine, which still stops motion and melee.
	[Vector2(-38,-100),Vector2(36,-100),19.],
	[Vector2(-103,-60),Vector2(-110,5),20.],
	[Vector2(101,-62),Vector2(106,4),20.],
	[Vector2(-161,-9),Vector2(-192,32),18.],
	[Vector2(202,-8),Vector2(240,26),18.],
	[Vector2(-192,32),Vector2(-165,53),21.],
	[Vector2(240,26),Vector2(189,53),20.],
	[Vector2(-166,56),Vector2(-254,82),18.],
	[Vector2(-239,76),Vector2(-307,102),10.],
	[Vector2(-222,78),Vector2(-261,108),12.],
	[Vector2(-192,76),Vector2(-211,111),13.],
	[Vector2(-159,59),Vector2(-146,84),11.],
	[Vector2(188,53),Vector2(149,75),23.],
	[Vector2(157,65),Vector2(74,94),13.],
	[Vector2(164,74),Vector2(114,113),13.],
	[Vector2(194,67),Vector2(190,112),13.],
	[Vector2(203,63),Vector2(258,102),13.],
	[Vector2(219,61),Vector2(309,96),11.]
]

static func bind_light(light: ShaderMaterial) -> void:
	light.set_shader_parameter("regent",REGENT)

static func resolve(pos:Vector2, radius:float) -> Vector2:
	var local := pos-REGENT
	if absf(local.x)<380. and absf(local.y)<180.:
		for pass_index in 3:
			var before:=local
			for bone in BONES:
				var contact := Geometry2D.get_closest_point_to_segment(local,bone[0],bone[1])
				var offset := local-contact
				var r: float = radius+bone[2]
				if offset.length_squared()<r*r:
					local=contact+(offset.normalized() if offset!=Vector2.ZERO else Vector2.DOWN)*r
			# A deterministic complete sweep at a fixed point cannot move
			# on subsequent passes. Retain all three for unresolved overlap.
			if local==before:break
	return REGENT+local

static func blocks(a:Vector2,b:Vector2,margin:float) -> bool:
	if Rect2(a,b-a).abs().grow(margin+1.).intersects(Rect2(REGENT-Vector2(340,132),Vector2(680,274))):
		for bone in BONES:
			var hit := Geometry2D.get_closest_points_between_segments(a-REGENT,b-REGENT,bone[0],bone[1])
			if hit[0].distance_to(hit[1])<bone[2]+margin:
				return true
	return false
