extends Node2D
# Static display list, shared world coordinates with the actors.
var rng := RandomNumberGenerator.new()
var wear:=1.
var ground_only := false
var relief: Node2D
# A dedicated server item is not cleared by the Node2D initial draw notification.
# Keep the static pigment and material pages bake-once, without a second redraw.
var paired_material_canvas:=RID()
# The append-only blood/debris ledger has its own persistent, paired
# CanvasItems. A hit appends only the new commands; it never redraws
# thousands of earlier native marks unless the bounded ledger is pruned.
var stain_pigment_canvas:=RID()
var painted_stain_count:=-1
var painted_stain_first:Dictionary={}
var painted_stain_tail:Dictionary={}

func _stain_canvas()->RID:
	if not stain_pigment_canvas.is_valid():
		stain_pigment_canvas=RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(stain_pigment_canvas,get_canvas_item())
		RenderingServer.canvas_item_set_default_texture_filter(stain_pigment_canvas,RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	return stain_pigment_canvas

func _material_canvas()->RID:
	if not paired_material_canvas.is_valid():
		paired_material_canvas=RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(paired_material_canvas,relief.get_canvas_item())
		RenderingServer.canvas_item_set_default_texture_filter(paired_material_canvas,RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	return paired_material_canvas

func _exit_tree()->void:
	if stain_pigment_canvas.is_valid():
		RenderingServer.free_rid(stain_pigment_canvas)
		stain_pigment_canvas=RID()
	if paired_material_canvas.is_valid():
		RenderingServer.free_rid(paired_material_canvas)
		paired_material_canvas=RID()

# Record each flagstone in the same pass that chooses its width and course.
# R/G hold the tilt of its plane. B falls away on the bevel and in the joints.
func _slab(rect:Rect2, tone:Color) -> void:
	draw_rect(rect,tone)
	var id:=hash(Vector2i(rect.position))
	var tilt:=Color(.17+.66*(id&255)/255.,.17+.66*((id>>8)&255)/255.,.69+.30*((id>>16)&255)/255.)
	var canvas:=_material_canvas()
	RenderingServer.canvas_item_add_rect(canvas,rect,Color(tilt.r,tilt.g,.26))
	RenderingServer.canvas_item_add_rect(canvas,rect.grow(-2),tilt)

var marks_only := false
var generated_bounds := Rect2()
var generated_seed := 0
var floor_regions:Array=[]
# A complete repeatable native pigment/material page for each new floor
# theme; legacy saves still use the original procedurally painted slabs.
var environment_theme := -1
# Optional pre-baked native wilderness ground; never affects dungeon floors.
var wilderness_ground:Texture2D
# Decorative water is baked with its paired exact material rows.
var roof_fissures:Array=[]

func _draw_roof_puddles()->void:
	for fissure:Dictionary in roof_fissures:
		for pool:Dictionary in fissure.puddles:
			var center:Vector2=pool.position
			var extent:Vector2=pool.extent
			var dice:=RandomNumberGenerator.new()
			dice.seed=int(pool.seed)
			Wear.puddle(self,_material_canvas(),Rect2(center-extent*.5,extent),dice)
const LIQUID_BIN:=32.
var water_rows:Array[Rect2]=[]
var water_bins:Dictionary={}
var blood_bins:Dictionary={}
var indexed_blood_count:=-1
var indexed_blood_first:Dictionary={}
var indexed_blood_tail:Dictionary={}
var themed_water_material:Image
var themed_water_pigment:Image
var themed_water_index:=-1

func _liquid_bin(point:Vector2)->Vector2i:
	return Vector2i((point/LIQUID_BIN).floor())

func _index_rect(index:Dictionary,rect:Rect2,value:Variant)->void:
	if not rect.has_area(): return
	var first:=_liquid_bin(rect.position)
	var last:=_liquid_bin(rect.end-Vector2(.01,.01))
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var key:=Vector2i(x,y)
			if not index.has(key): index[key]=[]
			index[key].append(value)

func register_water_rect(rect:Rect2)->void:
	water_rows.append(rect)
	_index_rect(water_bins,rect,rect)

var thrown_water
func water_at(point:Vector2)->bool:
	if thrown_water!=null and thrown_water.water_at(point):return true
	if not floor_regions.is_empty() and not floor_regions.any(func(r):return r.has_point(point)):return false
	# Hand-authored arena inlays are painted after the original weathered
	# slabs. They hide pooled water beneath them, just as shader pigment
	# masking excludes red carpet from the water reflectance branch.
	if not generated_bounds.has_area():
		if Rect2(774,142,100,384).has_point(point) or Rect2(776,-638,96,780).has_point(point): return false
	for rect:Rect2 in water_bins.get(_liquid_bin(point),[]):
		if rect.has_point(point): return true
	# New floor themes use repeating authored material maps instead of
	# the procedural slab rows. Read their native texel once per theme.
	if environment_theme<0 or environment_theme>=DEPTH_MATERIALS.size() or not generated_bounds.has_point(point): return false
	if themed_water_index!=environment_theme:
		themed_water_index=environment_theme
		themed_water_material=DEPTH_MATERIALS[environment_theme].get_image()
		themed_water_pigment=DEPTH_TILES[environment_theme].get_image()
	if themed_water_material==null or themed_water_pigment==null: return false
	var size:=themed_water_material.get_size()
	if size.x<=0 or size.y<=0: return false
	var local:=Vector2i(((point-generated_bounds.position)*.5).floor())
	var texel:=Vector2i(posmod(local.x,size.x),posmod(local.y,size.y))
	var tag:=themed_water_material.get_pixelv(texel)
	var pigment:=themed_water_pigment.get_pixelv(texel)
	return tag.r<.1 and tag.b>.55 and pigment.r<=pigment.g and pigment.r*.299+pigment.g*.587+pigment.b*.114>.10

func mark_is_wet(mark:Dictionary)->bool:
	var pigment:Color=mark.color
	return pigment.a<.99 or pigment==Color("651319")

func sync_blood_index()->void:
	# Normal combat only appends marks; index those incrementally. A prune
	# or replacement (save resume, arena reset) invalidates the first or
	# formerly last mark. Keep queries local even on long bloodied runs.
	var size:=remains.size()
	if indexed_blood_count<0 or indexed_blood_count>size or (indexed_blood_count>0 and (remains[0]!=indexed_blood_first or remains[indexed_blood_count-1]!=indexed_blood_tail)):
		blood_bins.clear()
		for mark:Dictionary in permanent_remains:_index_rect(blood_bins,mark.rect,mark)
		indexed_blood_count=0
	for i in range(indexed_blood_count,size):
		var mark:=remains[i]
		_index_rect(blood_bins,mark.rect,mark)
	indexed_blood_count=size
	indexed_blood_first=remains[0] if size>0 else {}
	indexed_blood_tail=remains[-1] if size>0 else {}

func wet_blood_at(point:Vector2)->bool:
	sync_blood_index()
	var nearby:Array=blood_bins.get(_liquid_bin(point),[])
	for i in range(nearby.size()-1,-1,-1):
		var mark:Dictionary=nearby[i]
		var rect:Rect2=mark.rect
		if rect.has_point(point): return mark_is_wet(mark)
	return false

func blood_puddle_at(point:Vector2)->bool:
	# Tiny isolated spatter and dried highlights do not make a footstep
	# splash. Require actual wet pigment around the contact point.
	if not wet_blood_at(point): return false
	var coverage:=1
	for offset:Vector2 in [Vector2(4,0),Vector2(-4,0),Vector2(0,4),Vector2(0,-4)]:
		if wet_blood_at(point+offset): coverage+=1
	return coverage>=3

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
	# World extent is always even. Upper/middle use genuinely larger seamless
	# native fields, with the original 2 world units per texel; deep retains
	# its original page. Both pigment and exact materials use identical UVs.
	var size:=Vector2(pigment.get_size())*2.
	for y in range(int(generated_bounds.position.y),int(generated_bounds.end.y),int(size.y)):
		for x in range(int(generated_bounds.position.x),int(generated_bounds.end.x),int(size.x)):
			var rect:=Rect2(Vector2(x,y),size)
			var regions:Array=floor_regions if not floor_regions.is_empty() else [generated_bounds]
			for region:Rect2 in regions:
				var piece:=rect.intersection(region).intersection(generated_bounds)
				if not piece.has_area():continue
				var src:=Rect2((piece.position-rect.position)*.5,piece.size*.5)
				draw_texture_rect_region(pigment,piece,src)
				RenderingServer.canvas_item_add_texture_rect_region(_material_canvas(),piece,material.get_rid(),src)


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
		Wear.puddle(self,_material_canvas(),rect,flora)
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
# Seed-derived ambient encounter traces are never in the saved dynamic
# hit/debris quota. They remain the static prefix through every redraw.
var permanent_remains:Array[Dictionary]=[]

func _mark(p: Vector2, width: float, height: float, color: Color,decorative:=false) -> void:
	var size := Vector2(maxf(2.,width),maxf(2.,height)).snapped(Vector2(2,2))
	var mark:Dictionary={"rect":Rect2((p-size*.5).snapped(Vector2(2,2)),size),"color":color}
	if decorative: mark["decorative"]=true
	remains.append(mark)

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

# Return the exact visual pool dimensions to the detached gore fragments;
# the washes, droplets, colors and random stream remain unchanged.
func spill(at: Vector2, axis: Vector2, large: bool, size_scale:=1.) -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	var radius := dice.randf_range(26.,35.)*(1.46 if large else 1.)*size_scale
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
	return {"center":center,"radius":radius}

func _draw_stain(layer:RID,pigment_layer:RID,mark:Dictionary,base:Color)->void:
	var rect:Rect2=mark.rect
	RenderingServer.canvas_item_add_rect(pigment_layer,rect,mark.color)
	var wet:=base
	if mark_is_wet(mark):
		var seed_value:=hash(Vector2i(rect.position))
		var tilt:=.5+.32*((seed_value&255)/127.5-1.)
		wet=Color(clampf(rect.size.x/20.,.25,1.),tilt,.32)
	RenderingServer.canvas_item_add_rect(layer,rect,wet)

func _draw() -> void:
	if marks_only:
		sync_blood_index()
		var layer:=_material_canvas()
		var pigment_layer:=_stain_canvas()
		var base:=Color(.09,.24,.07)
		var size:=remains.size()
		# Save resume, reset, or pruning invalidates old commands. The
		# normal hit/footstep path only appends, retaining exact draw order.
		if painted_stain_count<0 or painted_stain_count>size or (painted_stain_count>0 and (remains[0]!=painted_stain_first or remains[painted_stain_count-1]!=painted_stain_tail)):
			RenderingServer.canvas_item_clear(layer)
			RenderingServer.canvas_item_clear(pigment_layer)
			RenderingServer.canvas_item_add_rect(layer,Rect2(0,-2000,1728,2600),base)
			painted_stain_count=0
			for mark:Dictionary in permanent_remains:_draw_stain(layer,pigment_layer,mark,base)
		for i in range(painted_stain_count,size):
			_draw_stain(layer,pigment_layer,remains[i],base)
		painted_stain_count=size
		painted_stain_first=remains[0] if size>0 else {}
		painted_stain_tail=remains[-1] if size>0 else {}
		return
	water_rows.clear()
	water_bins.clear()
	RenderingServer.canvas_item_clear(_material_canvas())
	if generated_bounds.has_area():
		if wilderness_ground!=null:
			texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
			draw_texture_rect(wilderness_ground,generated_bounds,false)
			RenderingServer.canvas_item_add_rect(_material_canvas(),generated_bounds,Color(.5,.46,.10))
			return
		if not floor_regions.is_empty(): draw_rect(generated_bounds,Color.BLACK)
		if environment_theme>=0 and environment_theme<DEPTH_TILES.size(): _themed_floor()
		else: _generated_floor()
		_draw_roof_puddles()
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
