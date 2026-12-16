extends RefCounted

const REGENT := Vector2(824,-1100)
const VOID := [Rect2(0,-390,714,546),Rect2(934,-390,794,546)]
# Low bones are capsules in floor coordinates, relative to the spine.
# The skull and upper ribs overhang otherwise navigable stone.
const BONES := [
	[Vector2(-94,-18),Vector2(98,-18),54.],
	[Vector2(-104,-16),Vector2(-116,6),25.],
	[Vector2(102,-16),Vector2(109,5),25.],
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
	var limbs := PackedVector4Array()
	var widths := PackedFloat32Array()
	for bone in BONES:
		limbs.append(Vector4(bone[0].x,bone[0].y,bone[1].x,bone[1].y))
		widths.append(bone[2])
	light.set_shader_parameter("limbs",limbs)
	light.set_shader_parameter("widths",widths)

static func resolve(pos:Vector2, radius:float) -> Vector2:
	var local := pos-REGENT
	if absf(local.x)<380. and absf(local.y)<180.:
		for pass_index in 3:
			for bone in BONES:
				var contact := Geometry2D.get_closest_point_to_segment(local,bone[0],bone[1])
				var offset := local-contact
				var r: float = radius+bone[2]
				if offset.length_squared()<r*r:
					local=contact+(offset.normalized() if offset!=Vector2.ZERO else Vector2.DOWN)*r
	return REGENT+local

static func blocks(a:Vector2,b:Vector2,margin:float) -> bool:
	if Rect2(a,b-a).abs().grow(margin+1.).intersects(Rect2(REGENT-Vector2(340,98),Vector2(680,240))):
		for bone in BONES:
			var hit := Geometry2D.get_closest_points_between_segments(a-REGENT,b-REGENT,bone[0],bone[1])
			if hit[0].distance_to(hit[1])<bone[2]+margin:
				return true
	return false
