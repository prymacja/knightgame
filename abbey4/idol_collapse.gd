extends RefCounted
## The developer statue is stone, not an organic actor. Local native
## fragments loosen and settle into a low irregular pile (no blood).
const ANCHOR:=Vector2i(68,86)
const PAD:=Vector2i(40,23)
const SIZE:=Vector2i(136,116)
const FRAMES:=12
static func prepare(ink:Image,material:Image,seed_value:int)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var pieces:Array=[]
	for y in range(0,ink.get_height(),7):
		for x in range(0,ink.get_width(),6):
			var area:=Rect2i(x,y,mini(6,ink.get_width()-x),mini(7,ink.get_height()-y))
			var px:=ink.get_region(area)
			if px.get_used_rect().has_area():
				var height:=maxf(0.,63.-float(y))
				var outward:float=signf(float(x)-28.)
				var target:=Vector2(float(x)+outward*height*.38+rng.randf_range(-6.,6.),55.+rng.randf_range(-7.,9.))
				pieces.append({"ink":px,"spec":material.get_region(area),"source":Vector2(x,y),"target":target,"delay":rng.randf_range(.04,.20)+height*.0015})
	return {"pieces":pieces,"cache":{}}

static func frame(data:Dictionary,phase:float)->Dictionary:
	var index:=clampi(floori(phase*FRAMES),0,FRAMES-1)
	if data.cache.has(index):return data.cache[index]
	var t:=float(index)/(FRAMES-1)
	var ink:=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	var spec:=Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
	# Upper fragments are painted after the lower plinth and settle on top.
	for i in range(data.pieces.size()-1,-1,-1):
		var piece:Dictionary=data.pieces[i]
		var p:=clampf((t-float(piece.delay))/(1.-float(piece.delay)),0.,1.)
		var start:Vector2=piece.source;var target:Vector2=piece.target
		var shifted:=Vector2(lerpf(start.x,target.x,smoothstep(0.,1.,p)),lerpf(start.y,target.y,p*p))
		var pos:=Vector2i(shifted.round())+PAD
		var src:=Rect2i(Vector2i.ZERO,piece.ink.get_size())
		ink.blit_rect_mask(piece.ink,piece.ink,src,pos)
		spec.blit_rect_mask(piece.spec,piece.ink,src,pos)
	var result:Dictionary={"ink":ImageTexture.create_from_image(ink),"spec":ImageTexture.create_from_image(spec)}
	data.cache[index]=result
	return result
