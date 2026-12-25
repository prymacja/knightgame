extends RefCounted
## Gilded edges and restrained chased rivet-work on the existing iron
## geometry. All trim is native pigment/material, never an extra silhouette.
## Original save/catalog IDs intentionally identify these two fine items.
const HELMET:="reinforced_helm"
const PLATE:="reinforced_cuirass"
const RAMP:=[Color("5c492f"),Color("8b6a3d"),Color("ba9254"),Color("d9b677")]
# Reflective gold, not a luminous wick. Distinct from ordinary bronze
# fittings: steel dye may not recolor the gold when parts are composited.
const MATERIAL:=Color(.29,.83,.72,1.)

static func is_inlay(value:Color)->bool:
	return absf(value.r-MATERIAL.r)<.006 and absf(value.g-MATERIAL.g)<.006 and absf(value.b-MATERIAL.b)<.006

# Rows use the original local stamp coordinates before directional
# reflection/foreshortening. Preserve the helmet aperture, iron belt,
# edges of the skirt and all existing transparent openings.
static func marked(kind:String,x:int,y:int,w:int,h:int,fore:Vector2)->bool:
	var center:=float(w-1)*.5
	var d:=absf(float(x)-center)
	match kind:
		"helmet":
			if y==1:return d<=2.
			if y==6:return d<=1.
			if fore.y<-.5:return (y==3 and d<=.5) or (y==5 and is_equal_approx(d,1.))
			if absf(fore.x)>.95:return y==4 and x==2
			return (y==2 and d<=.5) or (y==5 and d<=.5)
		"plate":
			if y==1:return d<=1.5
			if y==2:return d>1.5 and d<=2.5
			# Thin chased central motif: compressed in silhouette/profile,
			# simpler rear spine bosses instead of a copy of the breast.
			if absf(fore.x)>.95:
				if y in [4,5,6]:return x==roundi(center)
			elif fore.y<-.3:
				if y in [4,6]:return d<=.5
				if y==5:return d>1. and d<=1.5
			else:
				if y in [4,6]:return d<=.5
				if y==5:return d<=1.5
			# Articulated skirt/fauld receives a shaped gilt border,
			# never converting the leather belt into a steel strip.
			if y==h-5:return d<=1.5
			if y==h-4:return d>1.5 and d<=2.5
		"shoulder":
			return (y==2 and x in [1,2,3]) or (y==4 and x==1)
		"knee":
			return y==1 and x in [0,1]
	return false

static func paint_stamp(ink:Image,material:Image,origin:Vector2i,at:Vector2,rows:Array,flip:int,scale:float,kind:String,fore:Vector2,mirrored:bool,far:bool)->void:
	var h:=rows.size()
	var w:int=rows[0].length()
	var target:=roundi(w*scale)
	for y in h:
		for i in target:
			var x:=floori((i+.5)*w/target)
			var original:String=rows[y][x]
			if original=="." or original=="k" or kind=="plate" and original in ["b","r","o"]:continue
			if not marked(kind,x,y,w,h,fore):continue
			var p:=at+Vector2((i-target/2)*flip,y-h/2)
			var point:=origin+Vector2i(p.round())
			if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(point) or ink.get_pixelv(point).a<.99:continue
			var local_x:=float(i-target/2)*flip*(-1 if mirrored else 1)
			# The reflection never flips the upper-left lighting. A far
			# shoulder is quieter, while occasional rivets catch the light.
			var level:=2-int(local_x>0.)-int(far)
			if local_x<0. and (y<=2 or kind=="plate" and y==5):level+=1
			var shade:Color=RAMP[clampi(level,0,3)]
			ink.set_pixelv(point,shade)
			material.set_pixelv(point,MATERIAL)
