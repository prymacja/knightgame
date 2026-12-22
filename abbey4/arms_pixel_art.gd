extends RefCounted
## Native 128px heraldic pigment plates. The pattern cell stores region identity
## in the high bits and a small relief value in the low bits; the charge cell
## stores the historic silhouette and a recolorable engraved value ramp.
const CELL := 128
const COLUMNS := 16
const PAGE_ROWS := 2
const PAGE_CELLS := COLUMNS * PAGE_ROWS
const BAYER := [0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]

static func rect(index:int) -> Rect2i:
	return Rect2i(index%COLUMNS*CELL,index/COLUMNS*CELL,CELL,CELL)

static func stencil() -> Image:
	var art:=Image.new()
	art.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="-2 -2 104 134"><path fill="white" d="M0 0H100V64Q98 98 50 130Q2 98 0 64Z"/></svg>',4.)
	art.resize(CELL,CELL,Image.INTERPOLATE_LANCZOS)
	art.convert(Image.FORMAT_RGBA8)
	for y in CELL:
		for x in CELL:
			art.set_pixel(x,y,Color.WHITE if art.get_pixel(x,y).a>=.5 else Color.TRANSPARENT)
	return art

static func clearance(stencil_image:Image, margin:int=5) -> Image:
	var safe:=Image.create_empty(CELL,CELL,false,Image.FORMAT_RGBA8)
	for y in range(margin,CELL-margin):
		for x in range(margin,CELL-margin):
			var inside:=true
			for jy in range(-margin,margin+1):
				for jx in range(-margin,margin+1):
					if stencil_image.get_pixel(x+jx,y+jy).a<.5:
						inside=false
						break
				if not inside: break
			if inside: safe.set_pixel(x,y,Color.WHITE)
	return safe

static func hash_cell(x:int,y:int,salt:int=0) -> int:
	return posmod((x*73+y*137+x*y*19+salt*271) ^ ((x*21+y*37+salt)*13),997)

static func stipple(x:int,y:int) -> float:
	return (BAYER[(y%4)*4+x%4]+.5)/16.

# A restrained, directional field finish: broad stepped shading, sparse
# clustered wear, and a narrow engraved rim; no simulated CRT baked in.
static func grain(x:int,y:int,sx:int,sy:int,salt:int) -> float:
	var fx:=float(x)/sx
	var fy:=float(y)/sy
	var ix:=floori(fx)
	var iy:=floori(fy)
	var tx:=smoothstep(0.,1.,fx-ix)
	var ty:=smoothstep(0.,1.,fy-iy)
	var a:=lerpf(hash_cell(ix,iy,salt)/997.,hash_cell(ix+1,iy,salt)/997.,tx)
	var b:=lerpf(hash_cell(ix,iy+1,salt)/997.,hash_cell(ix+1,iy+1,salt)/997.,tx)
	return lerpf(a,b,ty)

static func surface_value(x:int,y:int,salt:int=0) -> int:
	var light:=1.0 - .20*float(x)/127. - .12*float(y)/127.
	light-=.07*float(absi(x-61))/64.
	# Interpolated irregular stains rather than a square patch grid.
	# Coarse and fine frequencies make up worn vellum/leather grain.
	light+=(grain(x,y,13,19,salt)-.5)*.13
	light+=(grain(x,y,7,5,salt+6)-.5)*.065
	if hash_cell(x,y,salt)<23: light-=.12
	# Occasional slanted two/three-pixel abrasion, not universal noise.
	if hash_cell(x/3,(y+x/3)/2,salt+2)<14 and (x+y)%4!=0: light-=.10
	return clampi(floori((light-.53)*18.+stipple(x,y)),0,9)

static func pattern_region(c:Color,third:bool) -> int:
	if c.r<.25: return 0
	if third and c.r<.43: return 1
	return 2 if c.r<.75 else 3

static func pattern_plate(svg_body:String,third:bool,salt:int,shield:Image) -> Image:
	var source:=Image.new()
	var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="-2 -2 104 134">'+svg_body+'</svg>'
	assert(source.load_svg_from_string(svg,4.)==OK)
	source.resize(CELL,CELL,Image.INTERPOLATE_NEAREST)
	source.convert(Image.FORMAT_RGBA8)
	var result:=Image.create_empty(CELL,CELL,false,Image.FORMAT_RGBA8)
	for y in CELL:
		for x in CELL:
			if shield.get_pixel(x,y).a<.5: continue
			var c:=source.get_pixel(x,y)
			var region:=pattern_region(c,third)
			# The heater's outer one-pixel carved edge is distinct from the
			# divisions and ordinaries, which retain their legal geometry.
			var edge:=false
			for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var p:Vector2i=Vector2i(x,y)+d
				if not Rect2i(0,0,CELL,CELL).has_point(p) or shield.get_pixelv(p).a<.5:
					edge=true
					break
			if edge: region=0
			var value:=surface_value(x,y,salt)
			var bases:=[12,72,120,228]
			var encoded:int=bases[region]+value*2
			result.set_pixel(x,y,Color8(encoded,encoded,encoded))
	return result

static func region_of(v:int) -> int:
	if v<48: return 0
	if v<104: return 1
	if v<200: return 2
	return 3

static func pattern_color(v:int,colors:Array,weathered:bool) -> Color:
	var region:=region_of(v)
	var col:Color=colors[region]
	if not weathered: return col
	var base:int=[12,72,120,228][region]
	var level:=clampi((v-base)/2,0,9)
	var factor:=.63+float(level)*.047
	# Mix a little dirty warm neutral into the selected pigment, without
	# converting distinct heraldic tinctures to the same hue.
	var neutral:=Color(col.get_luminance()*.91,col.get_luminance()*.86,col.get_luminance()*.70)
	var result:=col.lerp(neutral,.12)*factor
	if region==0 and level>=7: result=col.lightened(.045)
	result.a=1.
	return result

static func fits(tile:Image,at:Vector2i,safe:Image) -> bool:
	var size:=tile.get_size()
	if at.x<0 or at.y<0 or at.x+size.x>CELL or at.y+size.y>CELL: return false
	for y in size.y:
		for x in size.x:
			if tile.get_pixel(x,y).a<.40: continue
			if safe.get_pixel(x+at.x,y+at.y).a<.5 or safe.get_pixel(CELL-1-x-at.x,y+at.y).a<.5:
				return false
	return true

# Maximize each individual charge's occupied shield area. Unlike fixed
# rectangles, the actual silhouette can extend down into the tapered point.
# Permit the reflected design too. Never crop, stretch, or erase parts.
static func fit_charge(source:Image,safe:Image,center:Vector2) -> Image:
	var bounds:=source.get_used_rect()
	if not bounds.has_area(): return Image.create_empty(CELL,CELL,false,Image.FORMAT_RGBA8)
	var crop:=source.get_region(bounds)
	crop.convert(Image.FORMAT_RGBA8)
	var aspect:=float(crop.get_width())/crop.get_height()
	var rough:=crop.duplicate() as Image
	var test_size:=Vector2i(maxi(1,roundi(160.*minf(aspect,1.))),maxi(1,roundi(160.*minf(1./aspect,1.))))
	rough.resize(test_size.x,test_size.y,Image.INTERPOLATE_LANCZOS)
	var size:=Vector2i.ONE
	var at:=Vector2i.ZERO
	var found:=false
	# Optical center is inherited from the source measurements; prefer a
	# slightly high placement and search downward only when useful.
	for extent in range(116,7,-1):
		size=Vector2i(maxi(1,roundi(extent*minf(aspect,1.))),maxi(1,roundi(extent*minf(1./aspect,1.))))
		var test:=rough.duplicate() as Image
		test.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		var cx:=clampi(roundi(64.-size.x*center.x),0,CELL-size.x)
		for cy in [54,51,57,48,60,45,63,66,69]:
			var py:=clampi(roundi(cy-size.y*center.y),0,CELL-size.y)
			for px in [cx,roundi((CELL-size.x)*.5),cx-2,cx+2]:
				at=Vector2i(px,py)
				if fits(test,at,safe):
					found=true
					break
			if found: break
		if found: break
	assert(found,"No safe shield placement for charge")
	# Resample the original at the chosen dimensions once for the final
	# historical plate. In rare cases the rough pass differs at a thin edge;
	# shrink by one pixel if needed, rather than clipping the artwork.
	var tile:=crop.duplicate() as Image
	tile.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	while not fits(tile,at,safe):
		var smaller:=Vector2i(maxi(size.x-2,1),maxi(size.y-2,1))
		at+=(size-smaller)/2
		size=smaller
		tile=crop.duplicate() as Image
		tile.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	var result:=Image.create_empty(CELL,CELL,false,Image.FORMAT_RGBA8)
	result.blit_rect(tile,Rect2i(Vector2i.ZERO,size),at)
	return result

static func charge_plate(source:Image,safe:Image,center:Vector2,salt:int) -> Image:
	var fitted:=fit_charge(source,safe,center)
	var result:=Image.create_empty(CELL,CELL,false,Image.FORMAT_RGBA8)
	for y in CELL:
		for x in CELL:
			var c:=fitted.get_pixel(x,y)
			if c.a<.40: continue
			var lum:=c.get_luminance()
			var left:=fitted.get_pixel(maxi(x-1,0),y)
			var right:=fitted.get_pixel(mini(x+1,CELL-1),y)
			var above:=fitted.get_pixel(x,maxi(y-1,0))
			var below:=fitted.get_pixel(x,mini(y+1,CELL-1))
			var dark_edge:=(right.a<.4 or below.a<.4 or minf(right.get_luminance(),below.get_luminance())<.18)
			var lit_edge:=(left.a<.4 or above.a<.4)
			var light:=float(surface_value(x,y,salt))/9.
			# Preserve historic ink, holes, posture and fine contours. Build
			# relief only in the original pigment, with six discrete values
			# and ordered stipple at the transitions.
			var v:=clampf(lum*(.73+.24*light),0.,1.)
			if lum>.35:
				if dark_edge and not lit_edge: v-=.15
				if lit_edge: v+=.075
				if hash_cell(x/3,(y+x/3)/2,salt+3)<25: v-=.11
			var step:=clampi(floori(v*6.+stipple(x,y)),0,6)
			var gray:=(28.+float(step)*27.)/255.
			var pigment:=Color(gray,gray,gray,1.)
			if c.s>.085:
				# Preserve deliberately polychrome historical details.
				var shade:=.57+float(step)*.075
				pigment=Color.from_hsv(roundf(c.h*24.)/24.,roundf(c.s*4.)/4.*.77,maxf(.13,c.v*shade),1.)
			result.set_pixel(x,y,pigment)
	return result

static func charge_color(c:Color,symbol:Color,ink:Color,weathered:bool=true) -> Color:
	if c.s>.085: return c
	var t:=clampf((c.v-.11)/.635,0.,1.)
	if not weathered:
		t=0. if t<.24 else (.60 if t<.57 else 1.)
	# If Sable is the charge and the outline is also almost black, leave
	# legible engraved highlights rather than rendering a flat silhouette.
	if symbol.get_luminance()<.035 and ink.get_luminance()<.035:
		ink=Color("888276")
	var result:=ink.lerp(symbol,t)
	result.a=1.
	return result

static func encoded(image:Image) -> String:
	return Marshalls.raw_to_base64(image.save_png_to_buffer())

# Imported advanced compositions retain their vector-backed arrangement; the
# final 128px painted plate is finished with the same discrete surface ramp.
static func finish_composition(source:Image) -> Image:
	var result:=source.duplicate() as Image
	for y in result.get_height():
		for x in result.get_width():
			var c:=result.get_pixel(x,y)
			if c.a<.5:
				result.set_pixel(x,y,Color.TRANSPARENT)
				continue
			var v:=surface_value(x,y,11)
			var neutral:=Color(c.get_luminance()*.91,c.get_luminance()*.86,c.get_luminance()*.70)
			c=c.lerp(neutral,.12)*(.63+v*.047)
			c.a=1.
			result.set_pixel(x,y,c)
	return result
