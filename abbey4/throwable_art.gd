extends RefCounted
## Native hand/flight and inventory pigment. No shared atlas or rescaling:
## held objects are authored at 7x9; inventory objects at 32x32.
const BOMB=["...f...","..ss...","..mm...",".lmmms.","lMMmdms","lMmmdds","mMdddms",".mddms.","..sss.."]
const HOLY=["...h...","..hhh..","...h...","..gGg..",".gGmgg.","gMmMgGs","gGMMdgs",".gmdgs.","..sss.."]
static func held_image(id:String,lit:=true)->Image:
	var image:=Image.create_empty(7,9,false,Image.FORMAT_RGBA8)
	var holy:=id=="holy_hand_grenade"
	var palette:Dictionary={"s":Color("282622"),"l":Color("9b9b8c"),"M":Color("696b60"),"m":Color("464943"),"d":Color("303530"),"f":Color("e6a14a") if lit else Color("8b7352")}
	if holy:palette={"s":Color("59432a"),"g":Color("a88d4c"),"G":Color("e4c67f"),"M":Color("c2a15c"),"m":Color("98703f"),"d":Color("665034"),"h":Color("d4b674")}
	var rows:Array=HOLY if holy else BOMB
	for y in rows.size():
		for x in rows[y].length():
			var k:String=rows[y][x]
			if palette.has(k):image.set_pixel(x,y,palette[k])
	return image

static func icon_image(id:String)->Image:
	var image:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	if id=="gunpowder":
		# Irregular low mound of dark grains on an unobtrusive earth shadow.
		for y in range(13,27):
			for x in range(4,28):
				var v:=Vector2((x-15.5)/11.,(y-20.)/6.)
				var grain:=posmod(hash(Vector2i(x,y)),100)
				if v.length_squared()>.95+float(grain)/500.:continue
				var light:=clampf(1.-(x+y-17.)/31.,0.,1.)
				var index:=clampi(floori(light*3.+float(grain%7)/6.),0,4)
				image.set_pixel(x,y,Color(["272824","353731","45473e","59594d","737064"][index]))
		for p in [Vector2i(5,23),Vector2i(7,26),Vector2i(26,23),Vector2i(24,27),Vector2i(3,25)]:image.set_pixelv(p,Color("424237"))
		return image
	var holy:=id=="holy_hand_grenade"
	# Uneven spherical body with restrained dither along the dark plane.
	for y in range(10,29):
		for x in range(5,27):
			var v:=Vector2((x-15.5)/10.3,(y-19.)/9.3)
			var r:=v.length_squared()
			if r>1.:continue
			var z:=sqrt(maxf(0.,1.-r))
			var light:=clampf(z*.58-v.x*.36-v.y*.40,0.,1.)
			var grain:=float(posmod(hash(Vector2i(x,y)),7))/28.
			var colors:= ["4a3825","6d5431","937241","b79855","d4b56d","ecd18a"] if holy else ["252723","363a32","494c43","606358","7c7e70","9e9d8b"]
			var shade:=clampi(floori((light+grain)*5.),0,5)
			if r>.87:shade=maxi(0,shade-1)
			image.set_pixel(x,y,Color(colors[shade]))
			if holy and (x in [14,15,16] or y in [17,18]):
				image.set_pixel(x,y,Color("c7a969") if shade>1 else Color("826536"))
	if holy:
		# Distinct ornamental gold orb; enamel cross above a gilded crown.
		image.fill_rect(Rect2i(13,8,6,3),Color("a5864b"))
		image.fill_rect(Rect2i(15,2,2,9),Color("e3c782"))
		image.fill_rect(Rect2i(11,5,10,2),Color("b99a5c"))
		image.fill_rect(Rect2i(12,5,7,1),Color("e8cf93"))
	else:
		image.fill_rect(Rect2i(13,8,6,3),Color("555346"))
		image.fill_rect(Rect2i(15,5,2,4),Color("9a7650"))
		image.set_pixel(17,4,Color("c69a50"));image.set_pixel(18,3,Color("e5b467"))
	return image
