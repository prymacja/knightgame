extends RefCounted

## Native gilded HUD vitals. All frame and fill texels use the menu's
## existing 2-screen-pixel pitch and pointed outline, with no free
## ornament dots. Full-resolution heraldry is the same one-pixel source
## as Character Creator; only its external silhouette rim is new.
const Menu=preload("res://menu_theme.gd")
const PITCH:=2.
const CREST_AT:=Vector2(12,12)
const CREST_SIZE:=76 # 64 * 1.2, rounded to the closest even logical extent
const CREST_RIM:=2
# Both bars share one x anchor and only two logical pixels between them.
# Additional native columns extend behind the reduced crest; meter pixel pitch is unchanged.
const HEALTH_Y:=14.
const STAMINA_Y:=36.
const UNDER_CREST:=12.
const HEALTH_SIZE:=Vector2i(104,10)
const STAMINA_SIZE:=Vector2i(83,10)
const HEALTH_TINT:=Color("9d332a")
const STAMINA_TINT:=Color("798d72")
const EDGE_INK:=Color("17140e")
const RIM_LIGHT:=Color("b49a65")
const RIM_SHADE:=Color("776043")
static var _meters:Dictionary={}

static func _inside(at:Vector2i,size:Vector2i)->bool:
	return Menu._pointed_mask(at,size,Menu.TAPER_NATIVE)

static func _border(at:Vector2i,size:Vector2i)->bool:
	if not _inside(at,size):return false
	for offset in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		if not _inside(at+offset,size):return true
	return false

static func _gutter(at:Vector2i,size:Vector2i)->bool:
	for offset in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		if _border(at+offset,size):return true
	return false

# Stable coarse clusters, overlaid with shorter engraved nicks. Coordinates
# are native meter texels, not a rescaled/floating screen noise field.
static func _grain(x:int,y:int,salt:int)->int:
	var n: int=x*92837111 ^ y*689287499 ^ salt*283923481
	n=(n ^ (n>>13))*1274126177
	return posmod(n ^ (n>>16),100)

static func _patina(x:int,y:int)->float:
	var band:=_grain(floori(x/5.0),floori(y/2.0),11)
	var leaf:=_grain(floori((x+1)/2.0),y,23)
	var speck:=_grain(x,y,47)
	if band<20 and leaf<76:return -.15
	if band>78 and leaf>23:return .12
	if speck<9:return -.08
	if speck>94:return .07
	return 0.

static func _pigment(ink:Color,amount:float)->Color:
	return ink.darkened(-amount) if amount<0. else ink.lightened(amount)

static func meter(size:Vector2i,tint:Color)->Dictionary:
	var key:=Vector3i(size.x,size.y,tint.to_rgba32())
	if _meters.has(key):return _meters[key]
	var frame:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	var fill:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	var empty:=Color("211d1a").lerp(tint.darkened(.78),.30)
	for y in size.y:
		for x in size.x:
			var at:=Vector2i(x,y)
			if not _inside(at,size):continue
			if _border(at,size):
				var upper:=not _inside(at+Vector2i.UP,size) or not _inside(at+Vector2i.LEFT,size)
				var rim:=RIM_LIGHT if upper else RIM_SHADE
				# Broken lengths of gilding rather than a perfectly smooth
				# rail: darkened tarnish, flaked bright foil and short nicks.
				var wear:=_grain(floori(x/3.0),y,71)
				var kiss:=_grain(x,y,89)
				if wear<23:rim=rim.darkened(.27)
				elif wear>72:rim=rim.lerp(Color("dec18d"),.37 if upper else .24)
				if kiss<10:rim=rim.darkened(.18)
				frame.set_pixelv(at,rim)
			elif _gutter(at,size):
				frame.set_pixelv(at,_pigment(EDGE_INK,_patina(x,y)*.16))
			else:
				var patch:=_patina(x,y)
				# Worn recessed cavity remains visibly darker than any
				# illuminated inlay: broadly mottled without false fill.
				frame.set_pixelv(at,_pigment(empty,patch*.22))
				# Forged red/green inlay: staggered glints and darker
				# horizontal folds keep the material rough without
				# disrupting the bar's precise silhouette or fill edge.
				var shade:=tint
				if y==2:shade=tint.lerp(Color("e5c4a0"),.40)
				elif y==3:shade=tint.lerp(Color("d4b28b"),.18)
				elif y>=size.y-3:shade=tint.darkened(.32)
				elif y==size.y-4:shade=tint.darkened(.14)
				var texture:=patch
				if y==2: texture*=.85
				if y>=size.y-3: texture*=.78
				shade=_pigment(shade,texture)
				fill.set_pixelv(at,shade)
	var result:Dictionary={"frame":ImageTexture.create_from_image(frame),"fill":ImageTexture.create_from_image(fill),"bounds":fill.get_used_rect()}
	_meters[key]=result
	return result

static func fill_region(art:Dictionary,value:float,hidden_cols:=0)->Rect2i:
	var bounds:Rect2i=art.bounds
	var hidden:=clampi(hidden_cols,0,maxi(0,bounds.size.x-1))
	# Hidden pixels do not consume the visible percentage. Even the
	# smallest positive reading has a visible native cell; zero stays empty.
	var exposed:=bounds.size.x-hidden
	var shown:=roundi(float(exposed)*clampf(value*.01,0.,1.))
	if value>0.:shown=maxi(1,shown)
	var columns:=hidden+shown if shown>0 else 0
	return Rect2i(bounds.position,Vector2i(columns,bounds.size.y))

static func draw_meter(canvas:CanvasItem,at:Vector2,size:Vector2i,value:float,tint:Color,hidden_cols:=0)->void:
	var art:=meter(size,tint)
	canvas.draw_texture_rect(art.frame,Rect2(at,Vector2(size)*PITCH),false)
	var region:=fill_region(art,value,hidden_cols)
	if region.has_area():
		canvas.draw_texture_rect_region(art.fill,Rect2(at+Vector2(region.position)*PITCH,Vector2(region.size)*PITCH),Rect2(region))

static func crest_display(source:Texture2D)->ImageTexture:
	# The headless renderer may return the texture backing Image itself.
	# Resampling that object would mutate the shared 128px Creator source.
	var image:=source.get_image().duplicate() as Image
	image.resize(CREST_SIZE,CREST_SIZE,Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)

static func crest_origin(source:Texture2D)->Vector2:
	return CREST_AT+(Vector2.ONE*CREST_SIZE-source.get_size())*.5

static func _right_edge(source:Image,rim:Image,origin:Vector2,y:int)->float:
	var right:=-INF
	var source_y:=y-roundi(origin.y)
	if source_y>=0 and source_y<source.get_height():
		for x in range(source.get_width()-1,-1,-1):
			if source.get_pixel(x,source_y).a>.5:
				right=origin.x+x+1.
				break
	var rim_y:=source_y+CREST_RIM
	if rim_y>=0 and rim_y<rim.get_height():
		for x in range(rim.get_width()-1,-1,-1):
			if rim.get_pixel(x,rim_y).a>.5:
				right=maxf(right,origin.x-CREST_RIM+x+1.)
				break
	return right

# Both native left caps must be inside the actual drawn shield on every
# occupied screen row, not just behind the 128px transparent bounding box.
# The same x anchor uses the narrowest row of the two bands.
static func vital_layout(source:Texture2D,rim_texture:Texture2D)->Dictionary:
	var image:=source.get_image()
	var rim:=rim_texture.get_image()
	var origin:=crest_origin(source)
	var right_min:=INF
	for y in range(int(HEALTH_Y),int(STAMINA_Y+STAMINA_SIZE.y*PITCH)):
		var edge:=_right_edge(image,rim,origin,y)
		if is_finite(edge):right_min=minf(right_min,edge)
	if not is_finite(right_min):right_min=CREST_AT.x+CREST_SIZE
	var x:=floorf((right_min-UNDER_CREST)/PITCH)*PITCH
	var result:Dictionary={}
	for row in [["health",HEALTH_Y,HEALTH_SIZE,HEALTH_TINT],["stamina",STAMINA_Y,STAMINA_SIZE,STAMINA_TINT]]:
		var y:float=row[1]
		var size:Vector2i=row[2]
		var position:=Vector2(x,y)
		var art:=meter(size,row[3])
		var edge:=_right_edge(image,rim,origin,roundi(y+size.y*PITCH*.5))
		if not is_finite(edge):edge=right_min
		var bounds:Rect2i=art.bounds
		var hidden:=clampi(ceili((edge-x-bounds.position.x*PITCH)/PITCH),0,bounds.size.x-1)
		result[row[0]]={"at":position,"hidden":hidden}
	return result

# Dilation of the exact source silhouette, never a stretched underlay.
# Only pixels outside the source receive decoration, so the registered
# miniature is not recolored or obscured by the rim.
static func crest_frame(source:Texture2D)->ImageTexture:
	# The headless renderer may return the texture backing Image itself.
	# Resampling that object would mutate the shared 128px Creator source.
	var image:=source.get_image().duplicate() as Image
	if image.get_format()!=Image.FORMAT_RGBA8:image.convert(Image.FORMAT_RGBA8)
	var extent:=image.get_size()
	var source_bytes:=image.get_data()
	var rim_size:=extent+Vector2i.ONE*CREST_RIM*2
	var out:=PackedByteArray()
	out.resize(rim_size.x*rim_size.y*4)
	var distance:=PackedByteArray()
	distance.resize(rim_size.x*rim_size.y)
	distance.fill(255)
	# Only the authored silhouette edge contributes. Interior pixels are
	# rejected by four byte comparisons, and each true edge stamps at
	# most 40 neighbouring cells. No full-image neighbour search.
	for y in extent.y:
		for x in extent.x:
			var at: int=(y*extent.x+x)*4+3
			if source_bytes[at]<128:continue
			if x>0 and x<extent.x-1 and y>0 and y<extent.y-1 and source_bytes[at-4]>=128 and source_bytes[at+4]>=128 and source_bytes[at-extent.x*4]>=128 and source_bytes[at+extent.x*4]>=128:continue
			for dy in range(-CREST_RIM,CREST_RIM+1):
				var radius:=CREST_RIM-absi(dy)
				for dx in range(-radius,radius+1):
					var d:=absi(dx)+absi(dy)
					if d==0:continue
					var px:=x+dx
					var py:=y+dy
					if px>=0 and py>=0 and px<extent.x and py<extent.y and source_bytes[(py*extent.x+px)*4+3]>=128:continue
					var index: int=(py+CREST_RIM)*rim_size.x+px+CREST_RIM
					if d>=distance[index]:continue
					distance[index]=d
					var ink:=EDGE_INK if d>1 else (RIM_LIGHT if dx+dy<0 else RIM_SHADE)
					out[index*4]=ink.r8
					out[index*4+1]=ink.g8
					out[index*4+2]=ink.b8
					out[index*4+3]=255
	return ImageTexture.create_from_image(Image.create_from_data(rim_size.x,rim_size.y,false,Image.FORMAT_RGBA8,out))
