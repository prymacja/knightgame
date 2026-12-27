extends Node2D
# Bake once at the native pixel scale. Each crop remains independent for
# y-sorting, cover opacity and blocker identity as the knight moves.
const Wear = preload('res://weathering.gd')
const Paving = preload("res://paving.gd")
# Every themed wall samples the SAME native floor pigment and relief page in
# its physical surface plane (horizontal distance, downward from elevation).
var environment_theme := -1
var strip_height := 112.
const THEMED_STRIP_TEXELS:=128 # physical projection stays 256 world units
var wall_pigment: Texture2D
var wall_material: Texture2D
static var _registered_tiles: Dictionary = {}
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
# At most two gates on the three faces that do not use the baked south crop.
var stair_patches:Array[Dictionary]=[]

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
	environment_theme=int(game.dungeon_environment_theme()) if game.has_method("dungeon_environment_theme") else -1
	if environment_theme>=0 and environment_theme<Paving.DEPTH_TILES.size():
		wall_pigment=Paving.DEPTH_TILES[environment_theme]
		wall_material=registered_wall_tile(environment_theme,wall_height_scale)
		# The side-face strip carries the whole repeat, not a 112-unit
		# slice which would restart the catacomb pattern at the lintel.
		strip_height=THEMED_STRIP_TEXELS*2.
		texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		materials.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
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
		strip_y = below + strip_height + 32.
		below = strip_y + 12.
	if game.has_method("side_stair_gates"):
		# Native-grid, alpha-masked UV patches. Transparent texels fall
		# back to the *original* shared side strip in the ray shader.
		var patch_y:=ceilf(below*.5)*2.
		for gate:Dictionary in game.side_stair_gates():
			stair_patches.append({"gate":gate,"atlas":Vector2(40.+80.*stair_patches.size(),patch_y+112.)})
		if not stair_patches.is_empty():below=patch_y+120.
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
		if wall_pigment:
			_themed_face(Rect2(0,strip_y-strip_height,1024.,strip_height),0)
		else:
			_wall(Rect2(0,strip_y-20.,1024.,20.),true)
	for patch:Dictionary in stair_patches:
		var gate:Dictionary=patch.gate
		var along:float=gate.sill.x if gate.normal.x==0. else gate.sill.y
		var offset:Vector2=patch.atlas-Vector2(along,0.)
		draw_set_transform(offset)
		RenderingServer.canvas_item_add_set_transform(surface_canvas,Transform2D(0.,offset))
		game.draw_gate_art(self,gate,Vector2(along,0.))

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

# Build a registered wall tile from the exact authored floor relief.
# B retains mortar/bevel samples for the projection shader's gradients,
# R is physical elevation and G is modulated by wall ID at draw time.
# Share the prebuilt page across all walls/floors of a given theme.
static func registered_wall_tile(theme:int, height_scale:float=128.) -> Texture2D:
	var key:=Vector2i(theme,roundi(height_scale))
	if _registered_tiles.has(key): return _registered_tiles[key]
	var source:Image=Paving.DEPTH_MATERIALS[theme].get_image()
	if source.is_compressed(): source.decompress()
	source=source.get_region(Rect2i(0,source.get_height()-THEMED_STRIP_TEXELS,source.get_width(),THEMED_STRIP_TEXELS))
	source.convert(Image.FORMAT_RGBA8)
	var bytes:=source.get_data()
	var width:=source.get_width()
	var height:=source.get_height()
	for y in height:
		var elevation:=clampi(roundi((height-y-.5)*2./height_scale*255.),0,255)
		for x in width:
			var index:int=(y*width+x)*4
			bytes[index]=elevation
			bytes[index+1]=255
			bytes[index+2]=240+roundi(15.*bytes[index+2]/255.)
	var page:=Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,bytes)
	var tex:=ImageTexture.create_from_image(page)
	_registered_tiles[key]=tex
	return tex

# Map clipped pieces of the 128-texel-high strip onto an aligned wall face;
# x is the shared world coordinate, y runs down to the physical sill.
# The same phase is used by the full-height side/lintel strip.
static func tiled_face_regions(face:Rect2, period:Vector2i) -> Array[Dictionary]:
	var regions:Array[Dictionary]=[]
	var y:=int(face.position.y)
	var bottom:=int(face.end.y)
	while y<bottom:
		var sy:=posmod(y-bottom,period.y*2)
		var height:=mini(bottom-y,period.y*2-sy)
		var x:=int(face.position.x)
		while x<int(face.end.x):
			var sx:=posmod(x,period.x*2)
			var width:=mini(int(face.end.x)-x,period.x*2-sx)
			var dest:=Rect2(Vector2(x,y),Vector2(width,height))
			var src:=Rect2(Vector2(sx,sy)*.5,Vector2(width,height)*.5)
			regions.append({"dest":dest,"source":src})
			x+=width
		y+=height
	return regions

func _themed_face(face:Rect2,index:int) -> void:
	for region:Dictionary in tiled_face_regions(face,Vector2i(wall_pigment.get_width(),THEMED_STRIP_TEXELS)):
		# Use the exact same bottom strip of the enlarged native floor field.
		# Vertical elevation is registered separately on the 128px map.
		var pigment_source:Rect2=region.source
		pigment_source.position.y+=wall_pigment.get_height()-THEMED_STRIP_TEXELS
		draw_texture_rect_region(wall_pigment,region.dest,pigment_source)
		RenderingServer.canvas_item_add_texture_rect_region(surface_canvas,region.dest,wall_material.get_rid(),region.source,Color(1.,(index+1)/32.,1.))

func _wall(w: Rect2, strip := false) -> void:
	var rng:=Wear.stream(w.position,7)
	var bottom:=w.end.y
	var index:int=0 if strip else game.walls.find(w)
	var top:=bottom-wall_height
	var tones := [Color("504b44"),Color("665f51"),Color("444044"),Color("726e5e")]
	var ceiling := Rect2(w.position-Vector2(0,wall_height),w.size)
	_brick(ceiling,wall_height_scale,wall_height_scale,index,0.)
	draw_rect(ceiling,Color.BLACK)
	var face:=Rect2(w.position.x,top,w.size.x,wall_height)
	_brick(face,wall_height,0.,index,0.)
	draw_rect(face,Color("20211f"))
	if wall_pigment:
		_themed_face(face,index)
		if not strip and game.has_method("draw_wall_details"):
			game.draw_wall_details(self,index)
		return
	# Stagger joints, varying the length and wear of each block.
	for tier in roundi(wall_height/14.):
		var y:=bottom-14.*(tier+1)
		var x:=w.position.x
		while x<w.end.x:
			var span:=float(rng.randi_range(12,19)*2)
			if tier%2 and x==w.position.x:
				span=14.
			if w.end.x-x<span+10.:
				span=w.end.x-x
			var rect:=Rect2(x,y,span-2.,12.)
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
		# No rooted plants or hanging vines on wall faces by default.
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
