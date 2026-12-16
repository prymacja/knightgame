extends Node3D
# Ground positions and heights are authored in the same units as the 2D game.
# Each obstruction is one coloured mesh with the matching collider index.
const PATINA = preload("res://patina.gdshader")
const PAVING = preload("res://paving.gd")
var game
var batch: SurfaceTool
var masonry: Array[ShaderMaterial] = []
var flames: Array[MeshInstance3D] = []
var rng := RandomNumberGenerator.new()
var paint_floor: SubViewport
var paving := PAVING.new()

func _begin() -> void:
	batch = SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)

func _face(a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	batch.set_normal(normal)
	batch.set_color(ink)
	for p in [a,b,c]:
		batch.add_vertex(p/30.)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,ink: Color) -> void:
	_face(a,b,c,ink)
	_face(a,c,d,ink)

func _box(x: float,z: float,y: float,w: float,d: float,h: float,ink: Color) -> void:
	var a := Vector3(x,y,z)
	var b := a+Vector3.RIGHT*w
	var c := b+Vector3.BACK*d
	var e := a+Vector3.BACK*d
	var up := Vector3.UP*h
	_quad(a+up,b+up,c+up,e+up,ink.lightened(.09))
	_quad(e+up,c+up,c,e,ink.darkened(.13))
	_quad(a+up,e+up,e,a,ink.darkened(.28))
	_quad(c+up,b+up,b,c,ink.darkened(.22))
	_quad(b+up,a+up,a,b,ink.darkened(.19))

func _finish(label: String,index := -1) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	mesh.mesh = batch.commit()
	var material := ShaderMaterial.new()
	material.shader = PATINA
	material.set_shader_parameter("unpainted",true)
	material.set_shader_parameter("blocker",index)
	mesh.material_override = material
	if index>=0:
		material.set_shader_parameter("tiles",paint_floor.get_texture())
		masonry.append(material)
	add_child(mesh)
	return mesh

func _ready() -> void:
	_build_floor()
	_arcade()
	for i in game.WALLS.size():
		_wall(game.WALLS[i],i)
	for i in game.ROCKS.size():
		_rock(game.ROCKS[i],game.WALLS.size()+i)
	_brazier(game.FIRES[0])

func spill(at: Vector2, axis: Vector2, large: bool) -> void:
	paving.spill(at,axis,large)
	paint_floor.render_target_update_mode = SubViewport.UPDATE_ONCE

func _build_floor() -> void:
	# The same deterministic floor engraving becomes the albedo of the nave.
	paint_floor = SubViewport.new()
	paint_floor.disable_3d = true
	paint_floor.size = Vector2i(864,1300)
	paint_floor.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(paint_floor)
	paint_floor.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(.5,.5))
	paving.position.y=2000.
	paving.ground_only = true
	paint_floor.add_child(paving)
	_begin()
	_box(10,110,-6,1708,426,5.6,Color.WHITE)
	_box(730,-426,-5,188,586,5,Color.WHITE)
	_box(16,-1960,-6,1702,1552,6,Color.WHITE)
	_box(774,-638,0,100,780,.34,Color.WHITE)
	# Replicate the flagstone courses and the runner as raised surfaces.
	for row in 15:
		for col in range(34):
			_box(26+col*50,138+row*26,-.38,49.5,25.8,.38,Color.WHITE)
	_box(774,142,0,100,384,.34,Color.WHITE)
	var plane := _finish("Flagstones")
	plane.material_override.set_shader_parameter("floor_tiles",true)
	plane.material_override.set_shader_parameter("tiles",paint_floor.get_texture())

func _arcade() -> void:
	_begin()
	for i in range(16):
		if i in [7,8]:
			continue
		var x := 32+i*104
		_box(x,112,-2,104,26,154,Color("14151b"))
		for j in 3:
			_box(x+28+j*20,139,0,4,5,97,Color("38383a"))
		for xx in [x,x+94]:
			_box(xx,130,0,10,14,103,Color("767565"))
			_box(xx-4,126,0,18,24,12,Color("968c6e"))
			_box(xx-3,126,91,16,24,9,Color("938665"))
		for j in 15:
			var a := PI+PI*j/15.
			var b := a+PI/15.-.012
			var start := Vector3(x+50,92,145)
			var da := Vector3(cos(a),-sin(a),0)
			var db := Vector3(cos(b),-sin(b),0)
			_quad(start+da*39,start+db*39,start+db*48,start+da*48,Color("696b5b"))
			_quad(start+da*48,start+db*48,start+db*48-Vector3.BACK*16,start+da*48-Vector3.BACK*16,Color("7d776d"))
		if i%4==0:
			_box(x+26,143,54,48,3,83,Color("822029"))
			_box(x+48,148,70,4,1,44,Color("c49b58"))
			_box(x+36,148,100,28,1,4,Color("c49b58"))
	for x in [8,1680]:
		_box(x,72,-3,40,468,40,Color("282932"))
	for i in range(42):
		_box(20+i*40,532,-18,38,27,34,Color("514f43"))
	_finish("Blind arcade")

func _wall(w: Rect2,index: int) -> void:
	_begin()
	rng.seed = int(w.position.x*5+w.position.y)
	var tones := [Color("504b44"),Color("665f51"),Color("444044"),Color("726e5e")]
	for k in range(0,int(w.size.x),32):
		var span := minf(w.size.x-k,32)
		var count := 4 if w.size.y>w.size.x else rng.randi_range(2,4)
		var x := w.position.x+k
		var height := 14*count
		_box(x,w.position.y,0,span,w.size.y-1,height-2,Color("1a191d"))
		for tier in count:
			var ink: Color = tones[rng.randi()%4]
			_box(x,w.position.y,tier*14,span-1.6,w.size.y,12,ink)
			_box(x,w.end.y-.3,tier*14+10,span-3,.9,2,ink.lightened(.135))
			if tier%2:
				_box(x+span*.38,w.end.y,tier*14,2,.4,12,Color("18171b"))
		for j in range(0,int(w.size.y),20):
			var depth := minf(20,w.size.y-j)
			var z := w.end.y-j-depth
			var ink: Color = tones[rng.randi()%4]
			_box(x,z,height-2,span-1.6,depth-1.5,2,ink)
			_box(x,z,height,span-3,2,.23,ink.lightened(.21))
			_box(x+2,z+4,height,minf(span-2,6),4,.3,ink.darkened(.36))
			if rng.randf()<.5:
				_box(x+2,z+7,height,minf(span-2,8),4,.35,Color("495637"))
		for j in 3:
			var xx := x+rng.randi_range(0,22)
			var zz := w.end.y+rng.randi_range(0,12)
			_box(xx,zz,0,rng.randi_range(4,12),6,4,tones[j])
	_finish("Wall"+str(index),index)

func _rock(r: Vector3, index: int) -> void:
	_begin()
	var p := Vector3(r.x,0,r.y)
	rng.seed = int(r.x)
	var edge := PackedVector3Array()
	var upper := PackedVector3Array()
	var shades := ["434444","343537","23272a","383934","495049","767566","999080","7e7b6c","6f6a63","515751","424545"]
	for i in 11:
		var dir := Vector2.from_angle(i*TAU/11.)
		var vec := Vector3(dir.x,0,dir.y)*r.z*rng.randf_range(.98,1.035)
		edge.append(p+vec)
		upper.append(p+vec*.76+Vector3.UP*r.z*(.52+.08*sin(i*1.6)))
	var peak := p+Vector3(-.21,.9,.03)*r.z
	for i in 11:
		var j := (i+1)%11
		var ink := Color(shades[i])
		_quad(edge[i],edge[j],upper[j],upper[i],ink.darkened(.23))
		_face(peak,upper[i],upper[j],ink.lightened(.05))
	_finish("Boulder"+str(index),index)

func _brazier(p: Vector2) -> void:
	_begin()
	var iron := Color("754b32")
	for s in [-1,1]:
		_box(p.x+s*9-2,p.y-3,0,4,6,23,iron)
	_box(p.x-12,p.y-5,0,24,10,4,iron)
	_box(p.x-14,p.y-5,19,28,10,8,iron)
	_box(p.x-16,p.y-6,26,32,12,3,Color("b3874e"))
	_finish("Coal basket")
	for i in 5:
		_begin()
		var tone := Color("ffac2e") if i%2 else Color("f66c16")
		for side in 5:
			var a := Vector2.from_angle(side*TAU/5.)*5
			var b := Vector2.from_angle((side+1)*TAU/5.)*5
			_face(Vector3(a.x,0,a.y),Vector3(b.x,0,b.y),Vector3(1,16,0),tone)
		var flame := _finish("Fire"+str(i))
		flame.position = Vector3(p.x+i*5-10,28,p.y+(i%2)*3)/30.
		flames.append(flame)

func animate(t: float) -> void:
	for i in masonry.size():
		masonry[i].set_shader_parameter("opacity",game.cover[i])
	for i in flames.size():
		var f := floorf(t*12.)*1.41+i*2.35
		flames[i].scale.y = (.6+.3*sin(f))+.38*(2-absi(i-2))
		flames[i].rotation.z = .24*sin(f)
