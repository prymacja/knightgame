extends RefCounted
## Woven gold edging on existing native cloth silhouettes (not solid metal).
const TUNIC:="fine_tunic"
const DRESS:="fine_dress"
const GOLD:=[Color("74603c"),Color("aa8951"),Color("d4b577"),Color("e7cc91")]
const MAT:=Color(.028,.37,.025,1.)
const BUCKLE_MAT:=Color(.15,.55,.09,1.)
const ICON_ATLAS:Texture2D=preload("res://art/item_icons/items.png")

static func gold(level:int)->Color:
	return GOLD[clampi(level,0,GOLD.size()-1)]

static func dot(ink:Image,mat:Image,o:Vector2i,p:Vector2,level:int,buckle:=false,edge:=false)->void:
	var q:=o+Vector2i(p.round())
	if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q):return
	if not edge and ink.get_pixelv(q).a<=0.:return
	ink.set_pixelv(q,gold(level))
	if mat!=null:mat.set_pixelv(q,BUCKLE_MAT if buckle else MAT)

# Recolour only already rasterized sleeve pixels, one native transverse
# band just above the wrist. The actual forearm direction sets the cuff
# plane, so it remains attached through attacks, prayer, sitting and riding.
static func cuff(ink:Image,mat:Image,o:Vector2i,a:Vector2,b:Vector2,far:bool,mirrored:=false,from_wrist:=1.35,slim:=false)->void:
	var axis:=a.direction_to(b)
	if axis==Vector2.ZERO:return
	var center:=b-axis*minf(from_wrist,a.distance_to(b)*.60)
	for y in range(floori(center.y)-3,ceili(center.y)+4):
		for x in range(floori(center.x)-3,ceili(center.x)+4):
			var p:=Vector2(x,y)
			var delta:=p-center
			if absf(delta.dot(axis))>(.52 if slim else .72) or absf(delta.dot(axis.orthogonal()))>(.89 if slim else 2.05):continue
			var q:=o+Vector2i(x,y)
			if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q):continue
			if ink.get_pixelv(q).a<=0.:continue
			var level:=2-int(far)+int(delta.x*(-1. if mirrored else 1.)<-.25)-int(delta.y>.45)
			dot(ink,mat,o,p,level)

static func icon_image(dye:Color)->Image:
	dye=preload("res://natural_cloth.gd").finish(dye,true)
	var native:=ICON_ATLAS.get_image().get_region(Rect2i(0,64,32,32))
	var art:=native.duplicate()
	for y in range(32):
		for x in range(32):
			var src:=native.get_pixel(x,y)
			if src.a<=0.:continue
			var tone:=src.get_luminance()/Color("68735b").get_luminance()
			var c:=dye*tone
			c.a=src.a
			art.set_pixel(x,y,c)
			# Retain the neck opening; embroider its rim, not the void.
			var collar:=false
			if y>=4 and y<=10 and x>=9 and x<=22 and src.get_luminance()>.21:
				for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					var q:Vector2i=Vector2i(x,y)+d
					var near:=native.get_pixelv(q)
					if q.x>=11 and q.x<=20 and q.y>=4 and q.y<=9 and near.a>0. and near.get_luminance()<.18:collar=true
			var belt:=y==17 and x>=10 and x<=21
			# Each band follows the authored bottom edge of its own panel.
			var below:=native.get_pixel(x,y+1).a if y<31 else 0.
			var below2:=native.get_pixel(x,y+2).a if y<30 else 0.
			var cuff_edge:=y>=12 and y<=20 and (x<=7 or x>=24) and (below==0. or below2==0.)
			var hem:=y>=24 and x>=9 and x<=23 and (below==0. or below2==0.)
			if collar or belt or cuff_edge or hem:
				var level:=2-int(x>16)-int(src.get_luminance()<.18)
				if belt:
					level=2-int(x>=20)
					if x in [15,16,17]:level=3
				art.set_pixel(x,y,gold(level))
	# One native texel at each end of the bottom band completes the wider hem.
	art.set_pixel(11,28,gold(1))
	art.set_pixel(21,28,gold(0))
	return art
