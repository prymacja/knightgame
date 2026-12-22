extends "res://wardrobe.gd"

# Render isolated parts at a fixed angle, independent of the current pose.
const LOAF := [
	"....gggoooo....","..ggwoggoogo...",".gwooggooggor..",
	".googggooggorr.","ogogggogggorrrb","ogoooooooorrbbb",
	"roooooorrrrbbbb",".rrrrrrrbbbbbb.","...bbbbbbbbb..."]
const LOGS := [
	".........oorr..",".......oorrrrb.",".....ogrrrrbb..","...ogrroobb..or",
	".oggorbb...oorr","ogwgrb...oogrrb","ogorgb.ogrrrbb.","rogrbogoorrbb..",
	".bbbggorrbb....","...gwgrbb......","...gorgb.......","...rogb........"]
const SIGNET := [
	"...oggo...","..ogrrgo..",".ggrobror.","ogrbbbrrob","go......rr",
	"gr......ob","oo......rb",".go....rr.",".roggoorr.","...rrrb..."]

var icons := {}
var palette_key := []

func configure(style: Dictionary) -> void:
	var next := [style.cloth,style.padding,style.steel,style.crest]
	if next != palette_key:
		palette_key=next
		icons.clear()
		look=style.duplicate()
		j={"fore":Vector2.DOWN,"torso":Vector2.ZERO}

func icon(item: String) -> Texture2D:
	if item=="": return null
	if icons.has(item): return icons[item]
	sheet.fill(Color.TRANSPARENT)
	var center:=Vector2.ZERO
	match item:
		"food": stamp(center,LOAF)
		"fuel": stamp(center,["..rrr..","..oro..","..ttt..",".ogroo.","ogggoro","ogwworo","ogggoro",".orrro.","..rrr.."])
		"potion": stamp(center,["..ooo..","..trt..","..mmt..",".stpts.","rpggpro","rrgoro.","rrroorr",".rrrro.","..rrr.."])
		"copper_ring": stamp(center,SIGNET)
		"helmet","reinforced_helm":
			stamp(center,HELM)
			if item=="reinforced_helm":
				stroke(Vector2(-3,-2),Vector2(3,-2),"o")
				pixel(Vector2(-2,-2),"g")
		"nasal":
			stamp(center,NASAL)
			stroke(Vector2(0,2),Vector2(0,6),"m")
			stroke(Vector2(0,2),Vector2(0,4),"p")
		"cap":
			dye=Color("855338")
			fabric=true
			stamp(center,CAP)
			fabric=false
		"coif": stamp(center,MAIL_OPEN)
		"chestplate","reinforced_cuirass":
			stamp(center,PLATE)
			for side in [-1,1]:
				stamp(Vector2(5*side,-4),PAULDRON,side)
			for y in range(-10,10):
				for x in range(-8,9):
					var p:=origin+Vector2i(x,y)
					sheet.set_pixelv(p,sheet.get_pixelv(p)*(look.steel/Color("969692")))
			if item=="reinforced_cuirass":
				for side in [-1,1]: stroke(Vector2(2*side,-5),Vector2(0,-2),"o")
		"tunic","gambeson","mail","surcoat":
			fabric=item!="mail"
			dye=surcoat_dye() if item=="surcoat" else look.padding if item=="gambeson" else look.cloth
			if item=="tunic":
				for side in [-1,1]: limb(Vector2(side*4,-1),Vector2(side*8,8),false)
			coat(item)
			fabric=false
			belt()
		"spear":
			stroke(Vector2(-10,10),Vector2(7,-7),"r",2)
			stroke(Vector2(-10,10),Vector2(7,-7),"o")
			stamp(Vector2(8,-8),["....lp","..lpmt",".lpmt.","lpmt..","mmt...","ss...."])
		_:
			var axis:=Vector2(12,-12)
			if item=="greatsword":
				axis=Vector2(16,-16)
				stroke(Vector2(-6,6),center,"r",2)
				stroke(Vector2(-3,-3),Vector2(3,3),"o")
			held("sword" if item=="greatsword" else item,center,axis,false)
			if item=="wooden_shield":
				for x in range(-5,6): pixel(Vector2(x,-9),"o" if x%3 else "r")
				for side in [-1,1]: stroke(Vector2(6*side,-8),Vector2(6*side,0),"r")
	var box:=sheet.get_used_rect()
	if not box.has_area(): return null
	var icon_image:=sheet.get_region(box)
	if not stamps.is_empty():
		icon_image.resize(box.size.x*2,box.size.y*2,Image.INTERPOLATE_NEAREST)
		for p in stamps:
			if not box.has_point(p): continue
			for i in 4: icon_image.set_pixelv((p-box.position)*2+Vector2i(i%2,i/2),stamps[p][i])
		stamps={}
	icons[item]=ImageTexture.create_from_image(icon_image)
	return icons[item]
