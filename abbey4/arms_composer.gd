extends RefCounted

# The shared studio geometry is baked into the catalog. All drawing stays
# local to Godot, including when a saved design is reopened without a browser.
const Pixel=preload("res://arms_pixel_art.gd")
const SIZE := Vector2i(200, 260)
const FULL := Rect2i(Vector2i.ZERO, SIZE)
static var _masks := {}
static var _art := {}
static var _cells := {}
static var _rims := {}

static func blank(size: Vector2i = SIZE) -> Image:
	var image := Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	return image

static func tone(value: Variant, geometry: Dictionary) -> Color:
	var s := str(value).to_lower()
	if s.begins_with("#") and Color.html_is_valid(s): return Color(s)
	return Color(geometry.palette.get(s,"#101010"))

static func key(kind: String, count: int, line: String = "straight") -> String:
	return "%s|%d|%s" % [kind,count,line]

static func mask(catalog: Dictionary, index: int) -> Image:
	if not _masks.has(index):
		var body: String=catalog.geometry.svg[index]
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="260" viewBox="0 0 100 130">'+body+'</svg>'
		var image:=Image.new()
		if image.load_svg_from_string(svg)!=OK: return blank()
		image.convert(Image.FORMAT_RGBA8)
		_masks[index]=image
	return _masks[index]

static func shape_key(kind: String, count: int, line: String, catalog: Dictionary) -> String:
	var g: Dictionary=catalog.geometry
	var available: Array=g.counts.get(kind,[8])
	var best:=int(available[0])
	for n in available:
		if absi(int(n)-count)<absi(best-count): best=int(n)
	var k:=key(kind,best,line)
	if not g.divisions.has(k) and not g.patterns.has(k): k=key(kind,best)
	return k

static func regions(field: Dictionary, catalog: Dictionary) -> Array:
	if field.get("kind","")=="quarterly" and field.get("boxes",[]) is Array and not field.get("boxes",[]).is_empty():
		return field.boxes.map(func(b):return {"box":b})
	var k:=shape_key(str(field.get("kind","solid")),int(field.get("count",8)),str(field.get("line","straight")),catalog)
	return catalog.geometry.divisions.get(k,[])

static func region_mask(region: Dictionary, catalog: Dictionary) -> Image:
	if region.has("svg"): return mask(catalog,int(region.svg))
	var b: Array=region.box
	var result:=blank()
	var rect:=Rect2i(roundi(float(b[0])*2),roundi(float(b[1])*2),
		roundi(float(b[2])*2),roundi(float(b[3])*2)).intersection(FULL)
	if rect.has_area(): result.fill_rect(rect,Color.WHITE)
	return result

static func colored(mask_image: Image, color: Color) -> Image:
	var result:=blank()
	var solid:=blank()
	solid.fill(color)
	result.blend_rect_mask(solid,mask_image,FULL,Vector2i.ZERO)
	return result

static func clipped(image: Image, stencil: Image) -> Image:
	var result:=blank()
	result.blend_rect_mask(image,stencil,FULL,Vector2i.ZERO)
	return result

static func over(dst: Image, src: Image, at: Vector2i) -> void:
	var r:=Rect2i(Vector2i.ZERO,src.get_size()).intersection(Rect2i(-at,dst.get_size()))
	if r.has_area(): dst.blend_rect(src,r,at+r.position)

static func field_mask(field: Dictionary, catalog: Dictionary) -> Image:
	var g: Dictionary=catalog.geometry
	var kind:=str(field.get("kind","solid"))
	var k:=shape_key(kind,int(field.get("count",8)),str(field.get("line","straight")),catalog)
	var result:=blank()
	var rs:=regions(field,catalog)
	if not rs.is_empty():
		for i in rs.size():
			var cols:=2 if kind.begins_with("tierced") else 2
			var columns:=2 if rs.size()==4 else (4 if rs.size()==16 else 3)
			var index: int=((i%columns)+int(i/columns))%2 if kind=="quarterly" else i%cols
			if index==1:
				var white:=region_mask(rs[i],catalog)
				result.blend_rect(white,FULL,Vector2i.ZERO)
	elif g.patterns.has(k):
		result=mask(catalog,int(g.patterns[k])).duplicate()
	if field.get("flip",false): result.flip_x()
	return result

static func artwork(id: String, color: Color, outline: Color, catalog: Dictionary, atlas: Image) -> Image:
	var cache_key:=id+"|"+color.to_html()+"|"+outline.to_html()
	if _art.has(cache_key): return _art[cache_key]
	var cell: Image
	if _cells.has(id): cell=_cells[id]
	else:
		for row in catalog.charges:
			if row.id!=id: continue
			var i:=int(row.index)
			cell=atlas.get_region(Pixel.rect(i))
			var used:=cell.get_used_rect()
			if used.has_area(): cell=cell.get_region(used)
			_cells[id]=cell
			break
	if cell==null: return Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	var result:=cell.duplicate() as Image
	for y in result.get_height():
		for x in result.get_width():
			var c:=result.get_pixel(x,y)
			if c.a<=0.: continue
			result.set_pixel(x,y,Pixel.charge_color(c,color,outline,false))

	if _art.size()>=128: _art.clear()
	_art[cache_key]=result
	return result

# Inset convex heater spans in composer coordinates (2 units per
# heraldic geometry unit). Ten pixels here yields about five native pixels
# after projection to the 128px shield. Cache once for all reference designs.
static var _safe_spans:Array[Vector2i]=[]
static func safe_spans(catalog:Dictionary) -> Array[Vector2i]:
	if not _safe_spans.is_empty(): return _safe_spans
	var shield:=mask(catalog,int(catalog.geometry.shield))
	var spans:Array[Vector2i]=[]
	for y in SIZE.y:
		var left:=SIZE.x
		var right:=-1
		for x in SIZE.x:
			if shield.get_pixel(x,y).a>=.5:
				left=mini(left,x)
				right=maxi(right,x)
		spans.append(Vector2i(left,right))
	for y in SIZE.y:
		if y<10 or y>=SIZE.y-10:
			_safe_spans.append(Vector2i(SIZE.x,-1))
			continue
		var left:=0
		var right:=SIZE.x-1
		for j in range(y-10,y+11):
			left=maxi(left,spans[j].x+10)
			right=mini(right,spans[j].y-10)
		_safe_spans.append(Vector2i(left,right))
	return _safe_spans

static func occupied_spans(tile:Image) -> Array[Vector2i]:
	var spans:Array[Vector2i]=[]
	for y in tile.get_height():
		var left:=tile.get_width()
		var right:=-1
		for x in tile.get_width():
			if tile.get_pixel(x,y).a>.0:
				left=mini(left,x)
				right=maxi(right,x)
		spans.append(Vector2i(left,right))
	return spans

static func group_fits(rows:Array[Vector2i],at:Vector2i,safe:Array[Vector2i]) -> bool:
	for y in rows.size():
		if rows[y].y<rows[y].x: continue
		var py:=at.y+y
		if py<0 or py>=SIZE.y: return false
		if rows[y].x+at.x<safe[py].x or rows[y].y+at.x>safe[py].y: return false
	return true

# Apply one uniform scale to the COMPLETE arrangement, not just the
# unfortunate bottom charge. Preserve the relative placement and size of
# all lions, boar heads, or other figures and never cut off their silhouettes.
static func fit_charge_group(group:Image,origin:Vector2i,catalog:Dictionary) -> Image:
	var safe:=safe_spans(catalog)
	var result:=blank()
	var center:=Vector2(origin)+Vector2(group.get_size())*.5
	var max_scale:=minf(1.,minf(float(SIZE.x-20)/group.get_width(),float(SIZE.y-20)/group.get_height()))
	for step in 90:
		var scale_factor:=max_scale*pow(.96,step)
		var size:=Vector2i(maxi(1,roundi(group.get_width()*scale_factor)),maxi(1,roundi(group.get_height()*scale_factor)))
		var tile:=group.duplicate() as Image
		tile.resize(size.x,size.y,Image.INTERPOLATE_NEAREST)
		var rows:=occupied_spans(tile)
		for shift in [0.,.10,.20,.35,.55,.80,1.]:
			var target:=center.lerp(Vector2(100,112),shift)
			var at:=Vector2i((target-Vector2(size)*.5).round())
			if group_fits(rows,at,safe):
				over(result,tile,at)
				return result
	return result

static func charge(layer: Dictionary, color: Color, outline: Color, catalog: Dictionary, atlas: Image) -> Image:
	var result:=blank()
	var count:=clampi(int(layer.get("count",1)),1,30)
	var layout:=str(layer.get("layout","center"))
	var layouts: Dictionary=catalog.geometry.layouts
	var k:="%s|%d" % [layout,count]
	if not layouts.has(k): k="%s|%d" % [layout,mini(count,24)]
	var boxes: Array=layouts.get(k,[])
	var art:=artwork(str(layer.get("art","")),color,outline,catalog,atlas)
	if art.is_empty(): return result
	var custom: Array=layer.get("box",[])
	var pieces:Array=[]
	var union:=Rect2i()
	for bounds in boxes:
		var b:=Rect2(float(bounds[0]),float(bounds[1]),float(bounds[2]),float(bounds[3]))
		if custom.size()==4:
			var region:=Rect2(float(custom[0]),float(custom[1]),float(custom[2]),float(custom[3]))
			if layout=="center" and boxes.size()==1:
				b=Rect2(region.position+region.size*.12,region.size*.76)
			else:
				b=Rect2(region.position+b.position/Vector2(100,130)*region.size,b.size/Vector2(100,130)*region.size)
		var target:=Vector2(maxf(1.,b.size.x*2.),maxf(1.,b.size.y*2.))
		var scale_factor:=minf(target.x/art.get_width(),target.y/art.get_height())
		var sz:=Vector2i(maxi(1,roundi(art.get_width()*scale_factor)),maxi(1,roundi(art.get_height()*scale_factor)))
		if layer.get("stretch",false): sz=Vector2i(target.round())
		# Bound allocations for imported custom fitting areas.
		sz=Vector2i(clampi(sz.x,1,400),clampi(sz.y,1,520))
		var tile:=art.duplicate() as Image
		tile.resize(sz.x,sz.y,Image.INTERPOLATE_NEAREST)
		if layer.get("flip",false): tile.flip_x()
		var angle:=deg_to_rad(float(layer.get("rotate",0)))
		var center: Vector2=(b.position+b.size*.5)*2.
		var at:=Vector2i((center-Vector2(sz)*.5).round())
		if absf(angle)>=.001:
			var radius:=ceili(Vector2(sz).length()*.5)
			var rotated:=blank(Vector2i(radius*2+2,radius*2+2))
			var mid:=Vector2(rotated.get_size())*.5
			for y in rotated.get_height():
				for x in rotated.get_width():
					var p: Vector2=(Vector2(x+.5,y+.5)-mid).rotated(-angle)+Vector2(sz)*.5
					if Rect2(Vector2.ZERO,Vector2(sz)).has_point(p):
						rotated.set_pixel(x,y,tile.get_pixelv(Vector2i(p)))
			tile=rotated
			at=Vector2i((center-mid).round())
		if layout=="semy":
			# Semé is a repeated field pattern, not a bounded group of
			# individual main charges. Clipped repeats are intentional.
			over(result,tile,at)
			continue
		var used:=tile.get_used_rect()
		if not used.has_area(): continue
		# Bound coordinates for externally authored/custom boxes.
		at.x=clampi(at.x,-SIZE.x*2,SIZE.x*3)
		at.y=clampi(at.y,-SIZE.y*2,SIZE.y*3)
		var r:=Rect2i(at+used.position,used.size)
		union=r if pieces.is_empty() else union.merge(r)
		pieces.append({"image":tile.get_region(used),"at":r.position})
	if layout=="semy" or pieces.is_empty(): return result
	var group:=blank(union.size)
	for piece in pieces:
		over(group,piece.image,piece.at-union.position)
	return fit_charge_group(group,union.position,catalog)

static func ordinary_mask(layer: Dictionary, catalog: Dictionary) -> Image:
	var g: Dictionary=catalog.geometry
	var kind:=str(layer.get("kind","fess"))
	if kind=="nordic-cross":
		var thickness:=clampi(int(layer.get("thickness",20)),3,40)
		var cache_key:="nordic-%d" % thickness
		if not _masks.has(cache_key):
			var t:=thickness*.5
			var d:="M%s -3H%sV%sH103V%sH%sV133H%sV%sH-3V%sH%sZ" % [
				35-t,35+t,55-t,55+t,35+t,35-t,55+t,55-t,35-t]
			var image:=Image.new()
			image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="200" height="260" viewBox="0 0 100 130"><path fill="white" d="'+d+'"/></svg>')
			image.convert(Image.FORMAT_RGBA8)
			_masks[cache_key]=image
		var result:Image=_masks[cache_key].duplicate()
		if layer.get("flip",false): result.flip_x()
		return result
	var count:=clampi(int(layer.get("count",1)),1,6)
	var line:=str(layer.get("line","straight"))
	var k:=key(kind,count,line)
	if not g.ordinaries.has(k): k=key(kind,1,line)
	if not g.ordinaries.has(k): k=key(kind,1)
	var result: Image=mask(catalog,int(g.ordinaries[k])).duplicate() if g.ordinaries.has(k) else blank()
	if layer.get("flip",false): result.flip_x()
	return result

static func expanded(stencil: Image, radius: int=2) -> Image:
	var source:=stencil.get_data()
	var output:=PackedByteArray()
	output.resize(SIZE.x*SIZE.y*4)
	for y in SIZE.y:
		for x in SIZE.x:
			var alpha:=0
			for j in range(maxi(0,y-radius),mini(SIZE.y,y+radius+1)):
				for i in range(maxi(0,x-radius),mini(SIZE.x,x+radius+1)):
					alpha=maxi(alpha,source[(j*SIZE.x+i)*4+3])
			if alpha:
				var p:=(y*SIZE.x+x)*4
				output[p]=255
				output[p+1]=255
				output[p+2]=255
				output[p+3]=alpha
	return Image.create_from_data(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8,output)

static func rim(stencil: Image, index: int) -> Image:
	if _rims.has(index): return _rims[index]
	var source:=stencil.get_data()
	var output:=PackedByteArray()
	output.resize(SIZE.x*SIZE.y*4)
	for y in SIZE.y:
		for x in SIZE.x:
			var p:=(y*SIZE.x+x)*4
			var outer:=int(source[p+3])
			if outer==0: continue
			var inner:=outer
			for j in range(y-2,y+3):
				for i in range(x-2,x+3):
					if i<0 or j<0 or i>=SIZE.x or j>=SIZE.y: inner=0
					else: inner=mini(inner,int(source[(j*SIZE.x+i)*4+3]))
			output[p]=255
			output[p+1]=255
			output[p+2]=255
			output[p+3]=outer-inner
	var result:=Image.create_from_data(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8,output)
	_rims[index]=result
	return result

static func render(design: Dictionary, catalog: Dictionary, atlas: Image, depth: int=0) -> Image:
	var result:=blank()
	if depth>5: return result
	var g: Dictionary=catalog.geometry
	var f: Dictionary=design.get("field",{})
	var kind:=str(f.get("kind","solid"))
	var colors: Array=f.get("colors",["argent","gules"])
	if colors.is_empty(): colors=["argent"]
	var c0:=tone(colors[0],g)
	var c1:=tone(colors[1] if colors.size()>1 else "gules",g)
	result.fill(c0)
	var rs:=regions(f,catalog)
	var field_stencil:=field_mask(f,catalog)
	if not rs.is_empty():
		for i in rs.size():
			var r: Dictionary=rs[i]
			var stencil:=region_mask(r,catalog)
			var cols:=2 if rs.size()==4 else (4 if rs.size()==16 else 3)
			var ci:=((i%cols)+int(i/cols))%2 if kind=="quarterly" else i%2
			if colors.size()>2: ci=i%colors.size()
			var parts: Array=f.get("parts",[])
			if not parts.is_empty():
				var part: Dictionary=parts[ci%parts.size()] if parts.size()==2 else parts[i%parts.size()]
				var sub:=render(part,catalog,atlas,depth+1)
				var b: Array=r.box
				var sz:=Vector2i(maxi(1,roundi(float(b[2])*2)),maxi(1,roundi(float(b[3])*2)))
				sub.resize(sz.x,sz.y,Image.INTERPOLATE_LANCZOS)
				var plane:=blank()
				over(plane,sub,Vector2i(roundi(float(b[0])*2),roundi(float(b[1])*2)))
				var cut:=clipped(plane,stencil)
				result.blend_rect(cut,FULL,Vector2i.ZERO)
			else:
				var part_color:=tone(colors[ci%colors.size()],g)
				var layer:=colored(stencil,part_color)
				result.blend_rect(layer,FULL,Vector2i.ZERO)
	elif kind=="semy":
		var repeat:={"art":f.get("charge","roundel"),"count":f.get("count",20),"layout":"semy"}
		result.blend_rect(charge(repeat,c1,Color("101010"),catalog,atlas),FULL,Vector2i.ZERO)
	else:
		result.blend_rect(colored(field_stencil,c1),FULL,Vector2i.ZERO)
	if f.get("flip",false) and not rs.is_empty(): result.flip_x()
	var outline:=tone(design.get("outline","#101010"),g)
	for layer in design.get("layers",[]):
		var painted:=blank()
		var type:=str(layer.get("type",""))
		if type=="ordinary":
			var stencil:=ordinary_mask(layer,catalog)
			var fill:=tone(layer.get("color","gules"),g)
			painted=colored(stencil,fill)
			var fur:=str(layer.fillPattern) if layer.get("fillPattern",null)!=null else ""
			if not fur.is_empty():
				var furs:={ "ermine":["argent","sable"],"ermines":["sable","argent"],
					"erminois":["or","sable"],"pean":["sable","or"] }
				var pair: Array=furs.get(fur,["argent","azure"])
				var body:=blank()
				body.fill(tone(pair[0],g))
				var fk: String={"ermines":"ermine","erminois":"ermine","pean":"ermine"}.get(fur,fur)
				var fm:=field_mask({"kind":fk,"count":8},catalog)
				body.blend_rect(colored(fm,tone(pair[1],g)),FULL,Vector2i.ZERO)
				painted=clipped(body,stencil)
			if layer.get("cotise",null) != null and str(layer.get("cotise",""))!="":
				var ck:="%s|%d" % [layer.get("kind",""),int(layer.get("count",1))]
				if g.cotises.has(ck):
					var trim:=colored(mask(catalog,int(g.cotises[ck])),tone(layer.cotise,g))
					painted.blend_rect(trim,FULL,Vector2i.ZERO)
			if layer.get("edgeColor",null)!=null:
				var edge:=colored(expanded(stencil),tone(layer.edgeColor,g))
				edge.blend_rect(painted,FULL,Vector2i.ZERO)
				painted=edge
		elif type=="charges":
			painted=charge(layer,tone(layer.get("color","gules"),g),outline,catalog,atlas)
		elif type=="escutcheon" and layer.get("design") is Dictionary:
			var b: Array=layer.get("box",[30,40,40,50])
			var inner:=render(layer.design,catalog,atlas,depth+1)
			inner=clipped(inner,mask(catalog,int(g.shield)))
			if layer.get("flip",false): inner.flip_x()
			inner.resize(maxi(1,roundi(float(b[2])*2)),maxi(1,roundi(float(b[3])*2)),Image.INTERPOLATE_LANCZOS)
			over(painted,inner,Vector2i(roundi(float(b[0])*2),roundi(float(b[1])*2)))
		if layer.get("counterchanged",false) and kind!="solid" and type in ["ordinary","charges"]:
			var alternate:=blank()
			if type=="charges":
				alternate=charge(layer,c0,outline,catalog,atlas)
				painted=charge(layer,c1,outline,catalog,atlas)
			else:
				alternate=colored(ordinary_mask(layer,catalog),c0)
				painted=colored(ordinary_mask(layer,catalog),c1)
			var overlay:=clipped(alternate,field_stencil)
			painted.blend_rect(overlay,FULL,Vector2i.ZERO)
		result.blend_rect(painted,FULL,Vector2i.ZERO)
	if design.get("flip",false): result.flip_x()
	return result

static func native_image(design: Dictionary, catalog: Dictionary, atlas: Image) -> Image:
	var image:=render(design,catalog,atlas)
	var index:=int(catalog.geometry.shield)
	var shield:=mask(catalog,index)
	image=clipped(image,shield)
	image.blend_rect(colored(rim(shield,index),tone(design.get("outline","#101010"),catalog.geometry)),FULL,Vector2i.ZERO)
	image.resize(98,128,Image.INTERPOLATE_NEAREST)
	var square:=blank(Vector2i(128,128))
	square.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i(15,0))
	return square

static func png(design: Dictionary, catalog: Dictionary, atlas: Image) -> String:
	return Pixel.encoded(Pixel.finish_composition(native_image(design,catalog,atlas)))
