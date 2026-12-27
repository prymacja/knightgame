extends RefCounted
## A stylized fantasy inventory and sprite token. All dimensions below
## are native art texels, not physical measurements.
static var flight_cache:Dictionary={}

static func image(heading:int,span:int=21,half_length:float=7.,ember:=false)->Image:
	var result:=Image.create_empty(span,span,false,Image.FORMAT_RGBA8)
	var center:=Vector2.ONE*float(span-1)*.5
	var forward:=Vector2.from_angle(float(heading)*TAU/8.)
	var side:=forward.orthogonal()
	for y in span:
		for x in span:
			var p:=Vector2(x,y)-center
			var u:=p.dot(forward);var v:=p.dot(side)
			var width:=2.5 if u<half_length-3. else maxf(.5,(half_length+.5-u)*.6)
			if u>=-half_length and u<=half_length and absf(v)<width:
				var color:=Color("695044")
				if u>half_length-3.:color=Color("a1987d") if v<.4 else Color("534b40")
				elif absf(u+2.)<.6 or absf(u-3.)<.6:color=Color("9a885e") if v<.1 else Color("66583b")
				elif v<-.4:color=Color("b18a62")
				elif v>1.:color=Color("45352e")
				elif posmod(x+2*y,3)==0:color=Color("7d6248")
				result.set_pixel(x,y,color)
			elif ember and u<-half_length and u>=-half_length-3. and absf(v)<1.5:
				result.set_pixel(x,y,Color("d4ac64") if u>-half_length-1.6 else Color("915230"))
	return result

static func icon_image()->Image:
	return image(7,32,12.,false)

static func flight(heading:int)->Texture2D:
	if not flight_cache.has(heading):flight_cache[heading]=ImageTexture.create_from_image(image(heading,23,7.,true))
	return flight_cache[heading]

static func paint(pigment:Image,material:Image,origin:Vector2i,grip:Vector2,facing:Vector2,far:bool)->void:
	var heading:=posmod(roundi(facing.angle()*8./TAU),8)
	var sprite:=image(heading,21,7.,false)
	var top:=origin+Vector2i(grip.round())-Vector2i(10,10)
	for y in sprite.get_height():
		for x in sprite.get_width():
			var color:=sprite.get_pixel(x,y)
			var at:=top+Vector2i(x,y)
			if color.a<=0. or not Rect2i(Vector2i.ZERO,pigment.get_size()).has_point(at):continue
			pigment.set_pixelv(at,color.darkened(.17) if far else color)
			material.set_pixelv(at,Color(.42,.38,0.))
