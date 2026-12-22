extends Node2D
# Static display list, shared world coordinates with the actors.
var rng := RandomNumberGenerator.new()
var wear:=1.
var ground_only := false
var relief: Node2D

# Record each flagstone in the same pass that chooses its width and course.
# R/G hold the tilt of its plane. B falls away on the bevel and in the joints.
func _slab(rect:Rect2, tone:Color) -> void:
	draw_rect(rect,tone)
	var id:=hash(Vector2i(rect.position))
	var tilt:=Color(.17+.66*(id&255)/255.,.17+.66*((id>>8)&255)/255.,.69+.30*((id>>16)&255)/255.)
	var canvas:=relief.get_canvas_item()
	RenderingServer.canvas_item_add_rect(canvas,rect,Color(tilt.r,tilt.g,.26))
	RenderingServer.canvas_item_add_rect(canvas,rect.grow(-2),tilt)

var marks_only := false
var generated_bounds := Rect2()
var generated_seed := 0
# A complete repeatable native pigment/material page for each new floor
# theme; legacy saves still use the original procedurally painted slabs.
var environment_theme := -1
const DEPTH_TILES := [
	preload("res://art/dungeon_props/depth_floor_0.png"),
	preload("res://art/dungeon_props/depth_floor_1.png"),
	preload("res://art/dungeon_props/depth_floor_2.png"),
]
const DEPTH_MATERIALS := [
	preload("res://art/dungeon_props/depth_floor_0_material.png"),
	preload("res://art/dungeon_props/depth_floor_1_material.png"),
	preload("res://art/dungeon_props/depth_floor_2_material.png"),
]

func _themed_floor() -> void:
	var pigment:Texture2D=DEPTH_TILES[environment_theme]
	var material:Texture2D=DEPTH_MATERIALS[environment_theme]
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	relief.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	# World extent is always even. Repeat the 128-texel samples at exactly
	# 2 world units per texel, clipped only by the static floor viewport.
	var pitch:=int(pigment.get_width()*2)
	var size:=Vector2(pigment.get_size())*2.
	for y in range(int(generated_bounds.position.y),int(generated_bounds.end.y),pitch):
		for x in range(int(generated_bounds.position.x),int(generated_bounds.end.x),pitch):
			var rect:=Rect2(Vector2(x,y),size)
			draw_texture_rect(pigment,rect,false)
			RenderingServer.canvas_item_add_texture_rect(relief.get_canvas_item(),rect,material.get_rid(),false)


func _generated_floor() -> void:
	var box := generated_bounds
	draw_rect(box, INK)
	rng.seed = generated_seed
	var y := box.position.y
	var row := 0
	while y < box.end.y:
		var x := box.position.x
		var step := 36. if row % 2 else 26.
		while x < box.end.x:
			var width := minf(box.end.x - x, step + rng.randi_range(0, 14) * 2.)
			var height := minf(box.end.y - y, 26.)
			if width > 8. and height > 6.:
				var slab := Rect2(x, y, width - 2., height - 2.)
				var tone: Color = STONE[rng.randi() % STONE.size()]
				_slab(slab, tone)
				draw_rect(Rect2(x + 2., y, width - 6., 2.), tone.lightened(.11))
				draw_rect(Rect2(x, y + height - 6., width - 2., 4.), tone.darkened(.24))
				_wear(slab)
			x += width
			step = 40.
		y += 26.
		row += 1
const Wear = preload("res://weathering.gd")

func _wear(rect:Rect2) -> void:
	if wear<=0.:return
	var flora:=Wear.stream(rect.position,83)
	if flora.randf()<.036*wear and rect.size.x<100.:
		Wear.puddle(self,relief.get_canvas_item(),rect,flora)
		return
	if Wear.stream(rect.position,11).randf()>.72*wear:return
	Wear.face(self,rect,31)
	if flora.randf()<.105*wear:
		Wear.sprout(self,Vector2(rect.position.x+rect.size.x*flora.randf_range(.15,.85),rect.position.y),flora)
	var local:=Wear.stream(rect.position,39)
	if local.randf()<.13*wear:
		Wear.grit(self,rect.get_center(),local,local.randi_range(2,7))

const INK := Color("171b20")
const STONE := [Color("454943"),Color("53534a"),Color("414a46"),Color("4e514b"),Color("454540")]

# Store the actual marks so later redraws leave earlier kills unchanged.
var remains: Array[Dictionary] = []

func _mark(p: Vector2, width: float, height: float, color: Color) -> void:
	var size := Vector2(maxf(2.,width),maxf(2.,height)).snapped(Vector2(2,2))
	remains.append({"rect":Rect2((p-size*.5).snapped(Vector2(2,2)),size),"color":color})

func bleed(at: Vector2, severity:float, hit:bool) -> void:
	var spread:=21. if hit else 4.
	var count:=28 if hit else 1+int(severity*4.)
	for i in count:
		var p := at+Vector2(randfn(0.,spread*.58),randfn(0.,spread*.35))
		var w := randf_range(2.,4.+severity*4.)*(2.2 if hit else .76)
		_mark(p,w,w*.69,Color("64171b",.85))
	if remains.size()>4800:
		remains=remains.slice(350)
	queue_redraw()

func spill(at: Vector2, axis: Vector2, large: bool) -> void:
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	var radius := dice.randf_range(26.,35.)*(1.46 if large else 1.)
	var center := at+axis*4.
	# Overlapping washes let the paving show through the thinner patches.
	for j in 6:
		var p := center+Vector2(dice.randfn()*radius*.38,dice.randfn()*radius*.22)
		var r := radius*dice.randf_range(.43,.86)
		for y in range(-int(r*.58),int(r*.58)+1,2):
			var span := 2.*sqrt(maxf(0.,r*r-y*y*2.9))+dice.randf_range(-2.,3.)
			_mark(p+Vector2(0,y),span,2,Color("50191b",.85) if j%2 else Color("64171b",.88))
	for j in dice.randi_range(17,34):
		var ray := axis.rotated(dice.randf_range(-2.5,2.5))
		var p := center+ray*Vector2(1.,.72)*radius*dice.randf_range(.6,2.2)
		_mark(p,dice.randf_range(1.,6.),dice.randf_range(1.,4.),Color("651319"))
	for j in dice.randi_range(5,11):
		var p := center+Vector2(dice.randfn()*radius*.68,dice.randfn()*radius*.41)
		var w := dice.randf_range(4.,10.)
		_mark(p,w,4,Color("811e21"))
		_mark(p-Vector2(1,2),w*.55,2,Color("aa5241") if j%3 else Color("bf9371"))
	queue_redraw()

func _draw() -> void:
	if marks_only:
		# Keep the registered liquid mask cached until another hit.
		var layer:=relief.get_canvas_item()
		RenderingServer.canvas_item_clear(layer)
		var base:=Color(.09,.24,.07)
		RenderingServer.canvas_item_add_rect(layer,Rect2(0,-2000,1728,2600),base)
		for mark in remains:
			draw_rect(mark.rect,mark.color)
			var rect:Rect2=mark.rect
			var wet:=base
			if mark.color.a<.99 or mark.color==Color("651319"):
				var seed_value:=hash(Vector2i(rect.position))
				var tilt:=.5+.32*((seed_value&255)/127.5-1.)
				wet=Color(clampf(rect.size.x/20.,.25,1.),tilt,.32)
			RenderingServer.canvas_item_add_rect(layer,rect,wet)
		return
	RenderingServer.canvas_item_clear(relief.get_canvas_item())
	if generated_bounds.has_area():
		if environment_theme>=0 and environment_theme<DEPTH_TILES.size(): _themed_floor()
		else: _generated_floor()
		return
	rng.seed = 1227
	draw_rect(Rect2(0,0,1728,600),Color("0c1012"))
	draw_rect(Rect2(26,136,1676,398),INK)
	for row in 15:
		var y := 138+row*26
		var x := 28-(row%2)*22
		while x<1680:
			var width := rng.randi_range(17,34)*2
			var tone: Color = STONE[rng.randi()%5]
			if x<548:
				tone *= Color(0.94,1.0,1.06)
			if x>1140:
				tone *= Color(1.05,0.87,0.82)
			_slab(Rect2(x,y,width-2,24),tone)
			draw_rect(Rect2(x+2,y,width-6,2),tone.lightened(0.1))
			draw_rect(Rect2(x,y+20,width-2,4),tone.darkened(0.23))
			if wear>0.:draw_rect(Rect2(x+width-6,y,6,4),INK)
			if rng.randf()<0.27:
				var p := Vector2(x+width/2,y)
				for k in 6:
					var v := p+Vector2(rng.randi_range(-2,1)*2,4)
					if wear>0.:draw_line(p,v,INK,2)
					p = v
			for i in rng.randi()%5:
				var blemish:=Rect2(x+rng.randi_range(2,width-10),y+rng.randi_range(4,17),rng.randi_range(2,7),2)
				if wear>0.:draw_rect(blemish,tone.darkened(0.26))
			_wear(Rect2(x,y,width-2,24))
			x += width
	# Three distinct floor plans. A burial wheel, a worn central runner and tombs.
	draw_rect(Rect2(774,142,100,384),Color("341e23"))
	for x in [778,784,862,868]:
		draw_rect(Rect2(x,142,2,384),Color("805437"))
	for i in 25:
		var y := 148+i*16
		for x in [792,856]:
			draw_polyline(PackedVector2Array([Vector2(x,y),Vector2(x+4,y+6),Vector2(x,y+12),Vector2(x-4,y+6),Vector2(x,y)]),Color("9b784b"),2)
	for i in 120:
		var x := 778+rng.randi_range(0,86)
		var y := 160+rng.randi_range(0,354)
		var blemish:=Rect2(x,y,rng.randi_range(3,14),rng.randi_range(2,6))
		if wear>0.:draw_rect(blemish,Color("241a1e"))
	_wheel(Vector2(276,224),84)
	_wheel(Vector2(1470,314),68)
	_wheel(Vector2(824,352),42)
	_north()
	# A broken arcade behind the giant, with a different rhythm on each side.
	if ground_only:
		return
	for i in range(16):
		if i in [7,8]:
			continue
		var x := 32+i*104
		for tier in 8:
			var y := 134-tier*18
			draw_rect(Rect2(x+(tier%2)*14,y,100,16),Color("33393a"))
		draw_rect(Rect2(x+12,68,76,80),Color("0b0e11"))
		draw_circle(Vector2(x+50,70),38,Color("0b0e11"))
		for r in [40,46]:
			draw_arc(Vector2(x+50,70),r,PI,TAU,19,Color("606451"),4)
		for j in 3:
			draw_rect(Rect2(x+28+j*20,50,4,94),Color("28252a"))
		for xx in [x,x+94]:
			draw_rect(Rect2(xx,44,10,106),Color("525143"))
			draw_rect(Rect2(xx,44,4,106),Color("777161"))
			draw_rect(Rect2(xx-4,138,20,12),Color("696652"))
		if i%4==0:
			var mast := Vector2(x+50,23)
			draw_colored_polygon(PackedVector2Array([mast+Vector2(-24,0),mast+Vector2(24,0),mast+Vector2(22,79),mast+Vector2(10,65),mast+Vector2(2,92),mast+Vector2(-24,75)]),Color("70222a"))
			draw_rect(Rect2(mast+Vector2(-2,20),Vector2(4,43)),Color("bd9455"))
			draw_rect(Rect2(mast+Vector2(-14,28),Vector2(28,4)),Color("bd9455"))
	for x in [8,1680]:
		draw_rect(Rect2(x,80,40,460),Color("26282a"))
	for i in range(42):
		draw_rect(Rect2(20+i*40,524,38,16),Color("575346"))
		draw_rect(Rect2(20+i*40,540,38,20),Color("26272c"))

func _north() -> void:
	# Sunk courses and a worn centre line connect the carpet to the nave.
	draw_rect(Rect2(28,-1950,1668,1540),Color("111716"))
	var colors := ["343b37","393f38","41463f","2b3130","3e403a"]
	for row in 38:
		var y:= -1946+row*40
		for col in 24:
			var x:=28+col*72-(row%2)*36
			var stone:=Color(colors[rng.randi()%5])
			_slab(Rect2(x,y,70,38),stone)
			draw_rect(Rect2(x+2,y,64,2),stone.lightened(.11))
			draw_rect(Rect2(x,y+34,70,4),stone.darkened(.32))
			for j in 4:
				var blemish:=Rect2(x+rng.randi_range(0,29)*2,y+rng.randi_range(1,15)*2,8,2)
				if wear>0.:draw_rect(blemish,stone.darkened(.28))
			if rng.randf()<.28:
				var p:=Vector2(x+20,y)
				for k in 8:
					var v:=p+Vector2(rng.randi_range(-2,3)*2,4)
					if wear>0.:draw_line(p,v,INK,2)
					p=v
			_wear(Rect2(x,y,70,38))
	# Concentric funerary pavement, broken spokes and inlaid brass studs.
	draw_set_transform(Vector2(824,-1100),0,Vector2(1.,.72))
	for radius in [428,434,454,462,604,614]:
		draw_arc(Vector2.ZERO,radius,0,TAU,128,Color("141918"),8)
		draw_arc(Vector2.ZERO,radius,0,TAU,128,Color("937447") if radius in [434,604] else Color("626356"),3)
	for j in 64:
		var d:=Vector2.from_angle(j*TAU/64.)
		var t:=d.orthogonal()
		draw_line(d*464,d*600,Color("151a19"),3)
		var q:=d*448
		draw_colored_polygon(PackedVector2Array([q-d*9,q+t*6,q+d*9,q-t*6]),Color("c39750"))
		if j%2==0:
			draw_line(d*478+t*26,d*580+t*26,Color("8c764b"),3)
			draw_line(d*502+t*14,d*502+t*38,Color("8c764b"),3)
	draw_set_transform(Vector2.ZERO)
	for x in [16,1678]:
		draw_rect(Rect2(x,-1950,40,1530),Color("242624"))
		for j in 24:
			draw_rect(Rect2(x,-1942+64*j,36,60),Color("494939"))
	for j in 26:
		draw_rect(Rect2(28+j*64,-1960,60,44),Color("515749"))
	draw_rect(Rect2(736,-426,176,584),INK)
	for j in 23:
		var y:= -420+j*26
		_slab(Rect2(740,y,168,24),Color("534e41"))
		draw_rect(Rect2(740,y,168,2),Color("88806c"))
		_wear(Rect2(740,y,168,24))
	for j in 39:
		var y:= -638+20*j
		draw_rect(Rect2(776,y,96,20),Color("392022") if j%2 else Color("321d20"))
		for x in [780,864]:
			draw_rect(Rect2(x,y,4,18),Color("936c42"))
			draw_rect(Rect2(x-2,y+4,8,4),Color("ce9d54"))
		var blemish:=Rect2(rng.randi_range(790,842),y+4,14,4)
		if wear>0.:draw_rect(blemish,Color("201819"))
	_wheel(Vector2(824,-580),65)
	_wheel(Vector2(824,-158),46)
	_wheel(Vector2(824,-1640),90)

func _wheel(center: Vector2, radius: float) -> void:
	draw_set_transform(center,0,Vector2(1,0.69))
	draw_circle(Vector2.ZERO,radius,Color("232728"))
	for ratio in [1.0,0.91,0.71,0.29,0.19]:
		draw_arc(Vector2.ZERO,radius*ratio,0,TAU,48,Color("997241"),3)
	for i in 16:
		var tip := Vector2.from_angle(PI*i/8)
		var side := tip.orthogonal()
		draw_colored_polygon(PackedVector2Array([tip*radius*0.25-side*4,tip*radius*(0.85 if i%2==0 else 0.62),tip*radius*0.25+side*4]),Color("b48e54"))
	draw_set_transform(Vector2.ZERO)
