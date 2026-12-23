extends RefCounted

## Shared dungeon contact-shadow geometry. Disk rows reproduce the
## original native 2-world-unit stepped ellipse, never a flat rectangle.
## The surface mask composites both dungeon layers first, then fades the
## complete silhouette to one quarter opacity. Cached native pixels are
## reused for every actor and the field-camp image compositor.
const CELL:=2
const PLAYER_SIZE:=15.
const FOLLOWER_SIZE:=12.
const ASPECT:=Vector2(1.,.34)
const OUTER_SCALE:=1.25
const OUTER_ALPHA:=.37
const INNER_ALPHA:=.62
const SURFACE_FADE:=.25
const MASK_EXTENT:=Vector2i(24,12)
const MASK_PIVOT:=MASK_EXTENT/2
static var _images:Dictionary={}
static var _textures:Dictionary={}

static func disk_rows(center:Vector2,radius:Vector2,cell:int)->Array[Rect2]:
	var rows:Array[Rect2]=[]
	var half_cell:=cell*.5
	for y in range(floori((center.y-radius.y)/cell)*cell,ceili(center.y+radius.y),cell):
		var dy:float=(y+half_cell-center.y)/radius.y
		if absf(dy)>=1.:continue
		var width:float=radius.x*sqrt(1.-dy*dy)
		var x:float=roundf((center.x-width)/cell)*cell
		var span:float=roundf((center.x+width)/cell)*cell-x
		if span>0.:rows.append(Rect2(x,y,span,cell))
	return rows

static func mask(size:float=PLAYER_SIZE)->Image:
	if _images.has(size):return _images[size]
	var image:=Image.create_empty(MASK_EXTENT.x,MASK_EXTENT.y,false,Image.FORMAT_RGBA8)
	var center:=Vector2(MASK_PIVOT)*CELL
	for scale_alpha:Array in [[OUTER_SCALE,OUTER_ALPHA],[1.,INNER_ALPHA]]:
		for row:Rect2 in disk_rows(center,ASPECT*size*float(scale_alpha[0]),CELL):
			var native:=Rect2i(Vector2i(row.position/CELL),Vector2i(row.size/CELL))
			for y in range(native.position.y,native.end.y):
				for x in range(native.position.x,native.end.x):
					var before:=image.get_pixel(x,y).a
					var combined:=1.-(1.-before)*(1.-float(scale_alpha[1]))
					image.set_pixel(x,y,Color(0,0,0,combined))
	for y in MASK_EXTENT.y:
		for x in MASK_EXTENT.x:
			var alpha:=image.get_pixel(x,y).a*SURFACE_FADE
			image.set_pixel(x,y,Color(0,0,0,alpha))
	_images[size]=image
	return image

static func texture(size:float=PLAYER_SIZE)->ImageTexture:
	if not _textures.has(size):_textures[size]=ImageTexture.create_from_image(mask(size))
	return _textures[size]

static func draw(canvas:CanvasItem,feet:Vector2,size:float=PLAYER_SIZE)->void:
	var foot:=feet.snapped(Vector2.ONE*CELL)
	canvas.draw_texture_rect(texture(size),Rect2(foot-Vector2(MASK_PIVOT)*CELL,Vector2(MASK_EXTENT)*CELL),false)

static func stamp(target:Image,feet:Vector2i,size:float=PLAYER_SIZE,pixel_scale:=1)->void:
	var image:=mask(size)
	var origin:Vector2i=(feet-MASK_PIVOT)*pixel_scale
	var bounds:=Rect2i(Vector2i.ZERO,target.get_size())
	for y in MASK_EXTENT.y:
		for x in MASK_EXTENT.x:
			var shade:=image.get_pixel(x,y)
			if shade.a<=0.:continue
			for dx in pixel_scale:
				for dy in pixel_scale:
					var at:=origin+Vector2i(x*pixel_scale+dx,y*pixel_scale+dy)
					if bounds.has_point(at):target.set_pixelv(at,target.get_pixelv(at).blend(shade))
