extends Node2D
# Bake once at the native pixel scale. Each crop remains independent for
# y-sorting, cover opacity and blocker identity as the knight moves.
const Wear = preload('res://weathering.gd')
var game
var wall_height: float
var wall_height_scale: float
var strip_y := 0.
var colors: SubViewport
var relief: SubViewport
var materials := Node2D.new()
var surface_canvas := materials.get_canvas_item()
var crops: Array[Rect2]=[]
var bounds: Array[Rect2]=[]

static func page(owner_node:Node, size:Vector2i) -> SubViewport:
	var vp:=SubViewport.new()
	vp.size=size
	vp.disable_3d=true
	vp.transparent_bg=true
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	owner_node.add_child(vp)
	vp.canvas_transform=Transform2D.IDENTITY.scaled(Vector2.ONE*.5)
	return vp

func build(owner_node:Node, controller:Node) -> void:
	game=controller
	wall_height=game.wall_face_height()
	wall_height_scale=maxf(100.,wall_height+16.)
	for wall in game.walls:
		bounds.append(Rect2(wall.position-Vector2(6,wall_height+4.),wall.size+Vector2(36,wall_height+24.)))
	for r in game.rocks:
		if r.z <= 0.:
			bounds.append(Rect2(Vector2(r.x,r.y),Vector2.ZERO))
			continue
		var outer:=ceilf(r.z*.75)*2.+8.
		bounds.append(Rect2(Vector2(r.x,r.y)-Vector2.ONE*outer,Vector2.ONE*outer*2.))
	var cursor:=Vector2(2,2)
	var below:=2.
	for box in bounds:
		if cursor.x+box.size.x>2046:
			cursor=Vector2(2,below)
		crops.append(Rect2(cursor*.5,box.size*.5))
		cursor.x+=box.size.x+4.
		below=maxf(below,cursor.y+box.size.y+4.)
	if game.has_method("draw_wall_details"):
		strip_y = below + wall_height + 32.
		below = strip_y + 12.
	var size:=Vector2i(1024,ceili(below*.5))
	relief=page(owner_node,size)
	relief.add_child(materials)
	colors=page(owner_node,size)
	colors.add_child(self)

func _draw() -> void:
	RenderingServer.canvas_item_clear(surface_canvas)
	for i in bounds.size():
		if not bounds[i].has_area():
			continue
		var offset:=crops[i].position*2.-bounds[i].position
		draw_set_transform(offset)
		RenderingServer.canvas_item_add_set_transform(surface_canvas,Transform2D(0.,offset))
		if i<game.walls.size():
			_wall(game.walls[i])
		else:
			var r:Vector3=game.rocks[i-game.walls.size()]
			_rock(Vector2(r.x,r.y),r.z)

	if strip_y>0.:
		# A seamless-width course for side faces and the upper storeys.
		draw_set_transform(Vector2.ZERO)
		RenderingServer.canvas_item_add_set_transform(surface_canvas,Transform2D.IDENTITY)
		_wall(Rect2(0,strip_y-20.,1024.,20.),true)

func _receiver(points: PackedVector2Array, heights: Array, id: int, relief := 1.) -> void:
	# Store actual height and the collider index at the exact painted contour.
	var colors := PackedColorArray()
	var scale := wall_height_scale if id<game.walls.size() else 100.
	for z in heights:
		colors.append(Color(z/scale,(id+1)/32.,.94+.06*relief))
	RenderingServer.canvas_item_add_polygon(surface_canvas,points,colors)

# Height and blocker channels retain their original meaning. The upper
# range of blue records a second, fine height field for mortar and chips.
func _brick(rect: Rect2, top: float, base: float, id: int, level: float) -> void:
	if not rect.has_area():
		return
	var p := rect.position
	var q := rect.end
	_receiver(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),[top,top,base,base],id,level)

func gate_surface(arch: PackedVector2Array, sill: float, wall: int) -> void:
	# Replace the hidden brick normals and mortar with a continuous gate plane.
	var heights := []
	for point in arch:
		heights.append(sill-point.y)
	_receiver(arch,heights,wall,.34)

func _wall(w: Rect2, strip := false) -> void:
	var rng:=Wear.stream(w.position,7)
	var bottom:=w.end.y
	var index:int=0 if strip else game.walls.find(w)
	var top:=bottom-wall_height
	var tones := [Color("504b44"),Color("665f51"),Color("444044"),Color("726e5e")]
	# Keep physical courses and the registered wall heights unchanged.
	# Catacomb masonry is ashen violet-brown; deep broken slate is cool.
	var environment := int(game.dungeon_environment_theme()) if game.has_method("dungeon_environment_theme") else -1
	if environment==1:
		tones=[Color("494046"),Color("63524f"),Color("3c353d"),Color("776254")]
	elif environment==2:
		tones=[Color("39484a"),Color("465553"),Color("26343a"),Color("576460")]
	var ceiling := Rect2(w.position-Vector2(0,wall_height),w.size)
	_brick(ceiling,wall_height_scale,wall_height_scale,index,0.)
	draw_rect(ceiling,Color.BLACK)
	var face:=Rect2(w.position.x,top,w.size.x,wall_height)
	_brick(face,wall_height,0.,index,0.)
	draw_rect(face,Color("20211f"))
	# Stagger joints, varying the length and wear of each block.
	for tier in roundi(wall_height/14.):
		var y:=bottom-14.*(tier+1)
		var x:=w.position.x
		while x<w.end.x:
			var span:=float(rng.randi_range(8,23)*2) if environment==2 else float(rng.randi_range(12,19)*2)
			if tier%2 and x==w.position.x:
				span=14.
			if w.end.x-x<span+10.:
				span=w.end.x-x
			var rect:=Rect2(x,y,span-2.,12.)
			if environment==2 and Wear.stream(rect.position,71).randf()<.26: rect=rect.grow_individual(0.,0.,-2.,0.)
			var tone:Color=tones[rng.randi()%tones.size()].darkened(rng.randf_range(.06,.27))
			var relief:=rng.randf_range(.59,.96)
			_brick(rect,bottom-y,bottom-y-12.,index,relief)
			draw_rect(rect,tone)
			var lip:=Rect2(x+2.,y,span-6.,2.)
			_brick(lip,bottom-y,bottom-y-2.,index,1.)
			draw_rect(lip,tone.lightened(.12))
			draw_rect(Rect2(x,y+8.,span-2.,4.),tone.darkened(.24))
			if Wear.stream(rect.position,15).randf()<game.settings.wear*.8:Wear.face(self,rect,9)
			x+=span
	if game.settings.wear>0.:
		for j in roundi(maxi(1,int(w.size.x/46.))*game.settings.wear):
			Wear.grit(self,Vector2(rng.randf_range(w.position.x+8.,w.end.x-8.),bottom+6.),rng,rng.randi_range(4,10))
		var plants:=Wear.stream(w.position,112)
		for j in maxi(1,roundi(w.size.x/94.)):
			var joint:=Vector2(w.position.x+plants.randf_range(8.,w.size.x-8.),bottom)
			if plants.randf()<.61*game.settings.wear:
				Wear.sprout(self,joint,plants)
			var section:=Rect2(w.position.x+94.*j,top,minf(94.,w.size.x-j*94.),wall_height)
			if section.size.x>24. and plants.randf()<.72*game.settings.wear:
				Wear.vines(self,section,plants)
		if rng.randf()<.56*game.settings.wear:
			var left:=rng.randf()<.5
			var point:=Vector2(w.position.x if left else w.end.x,top)
			Wear.web(self,point,Vector2(minf(w.size.x,42.)*(1 if left else -1),rng.randf_range(28,52)))
	if not strip and game.has_method("draw_wall_details"):
		game.draw_wall_details(self,index)

static func rock_outline(p: Vector2,r: float,rng: RandomNumberGenerator) -> PackedVector2Array:
	var edge:=PackedVector2Array()
	for i in 11:
		var ray := Vector2.from_angle(i*TAU/11)
		edge.append((p+Vector2(0,-r*0.21)+ray*Vector2(1.0,1.12)*r*rng.randf_range(0.98,1.035)).snapped(Vector2(2,2)))
	return edge

func _rock(p: Vector2, r: float) -> void:
	var rng:=Wear.stream(p,17)
	var edge := rock_outline(p,r,rng)
	var index: int = game.rocks.find(Vector3(p.x,p.y,r))+game.walls.size()
	var alpha: float = 1.
	var apex := p-Vector2(0.21,0.77)*r
	var shades := ["434444","343537","23272a","383934","495049","767566","999080","7e7b6c","6f6a63","515751","424545"]
	for i in 11:
		var a := edge[i]
		var b := edge[(i+1)%11]
		var c := Color(shades[i])
		_receiver(PackedVector2Array([a,b,apex]),[maxf(0,(p.y-a.y)*.26),maxf(0,(p.y-b.y)*.26),r*.85],index)
		draw_colored_polygon(PackedVector2Array([a,b,apex]),Color(c,alpha))
		# Keep the edge on the lit facet, inside the material silhouette.
		draw_line(a.move_toward(apex,2.),b.move_toward(apex,2.),c.darkened(.18),2)
		if i%2==0:
			draw_line(a,a.lerp(apex,0.5),Color(c.darkened(0.44),alpha),2)
	if game.settings.wear<=0.:return
	var scale_by:=r/38.
	Wear.fissure(self,p+Vector2(-.12,-.83)*r,rng,maxi(3,int(r*.45)))
	for j in roundi(3.*game.settings.wear):
		var q:=p+Vector2(rng.randf_range(-.67,.67),rng.randf_range(-.7,.32))*r
		for fleck in rng.randi_range(5,15):
			var k:=q+Vector2(rng.randf_range(-8,8),rng.randf_range(-6,6))*scale_by
			draw_rect(Rect2(k,Vector2(4,2)),Wear.MOSS.lightened(rng.randf()*.14))
	Wear.grit(self,p+Vector2(.23,.89)*r,rng,rng.randi_range(5,12))
	if rng.randf()<.46*game.settings.wear:
		Wear.sprout(self,p+Vector2(-.45,.75)*r,rng)
