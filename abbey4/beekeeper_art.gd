extends RefCounted
## A short horizontal wicker cylinder. Project its circular ends and length
## independently: a front view reads round, a profile exposes woven staves.
const ID:="beekeeper_hat"
const RAMP:=["51422c","6d5739","887047","a48a5c","bda477"]
const WICKER:=Color(.025,.31,0.,1.)

static func paint(ink:Image,mat:Image,o:Vector2i,neck:Vector2,fore:Vector2,raised:bool=false,female:bool=false)->void:
	var size:=.92 if female else 1.
	var center:=neck+Vector2(0,-1.)
	# North-facing cloth covers the rear cylinder. The front cap on a
	# diagonal may only show its narrow outward edge past the hood.
	if raised and fore.y<-.9:return
	_cylinder(ink,mat,o,center,fore,4.7*size,4.6*size,3.8*size,raised)

# An opaque wicker lining fills the hood's actual opening. This is
# drawn beneath the cloth to avoid skin leaking through its profile rim.
static func paint_core(ink:Image,mat:Image,o:Vector2i,neck:Vector2,fore:Vector2,female:bool=false)->void:
	if fore.y<-.4:return
	var size:=.92 if female else 1.
	var center:=neck+Vector2(0,-1.)
	_cylinder(ink,mat,o,center,fore,3.8*size,4.0*size,1.8*size,false)

static func _dot(ink:Image,mat:Image,p:Vector2i,level:int)->void:
	if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(p):return
	ink.set_pixelv(p,Color(RAMP[clampi(level,0,4)]))
	if mat!=null:mat.set_pixelv(p,WICKER)

static func _cylinder(ink:Image,mat:Image,o:Vector2i,center:Vector2,fore:Vector2,rx:float,ry:float,depth:float,raised:bool)->void:
	var n:=fore.normalized()
	var axis:=Vector2(n.x,n.y*.48)
	# Vertical circular end projects to a narrow ellipse when edge-on.
	var width:=rx*maxf(.29,absf(n.y))
	var face:=center+axis*(depth+(.8 if raised else .5))
	var back:=center-axis*depth*.65
	var front_visible:=n.y>=-.2
	# Sweep cross sections through the side surface. The interior face is
	# occluded by this solid wicker shell; draw the nearest end last.
	if not raised or front_visible:
		var start:=back if front_visible else face
		if raised:start=center+axis*depth*.45
		var finish:=face if front_visible else back
		var steps:=maxi(2,ceili(start.distance_to(finish)*2.))
		for step in range(steps+1):
			var c:=start.lerp(finish,float(step)/steps)
			for y in range(floori(c.y-ry),ceili(c.y+ry)+1):
				for x in range(floori(c.x-width),ceili(c.x+width)+1):
					var u:float=(float(x)-c.x)/width
					var v:float=(float(y)-c.y)/ry
					if u*u+v*v>1.:continue
					var level:=1-int(v>.68)+int(v<.40)+int(v<-.28)
					if posmod(x+y*2,4)==0:level-=1
					if posmod(x-y,5)==0 and v<.4:level+=1
					_dot(ink,mat,o+Vector2i(x,y),level)
	# In a raised hood the shell is concealed. Draw only the forward
	# mesh where it can be seen, never through the back of the hood.
	if raised and not front_visible:return
	var c:=face if front_visible else back
	for y in range(floori(c.y-ry),ceili(c.y+ry)+1):
		for x in range(floori(c.x-width),ceili(c.x+width)+1):
			var u:float=(float(x)-c.x)/width
			var v:float=(float(y)-c.y)/ry
			var rho:=sqrt(u*u+v*v)
			if rho>1.:continue
			var level:=2+int(v<-.28)-int(v>.35)
			if rho>.72:
				level=3 if u+v<-.3 else 1
			elif front_visible:
				# Alternating wicker strands, subdued shadow between them.
				var weave:=posmod(roundi(rho*rx)+posmod(x+y,2),3)
				level+=int(weave==0)-int(weave==2)
			elif posmod(x-y,4)==0:
				level-=1
			_dot(ink,mat,o+Vector2i(x,y),level)

static func icon_image()->Image:
	var art:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	_cylinder(art,null,Vector2i.ZERO,Vector2(15,15),Vector2(.58,.82),9.2,10.2,8.0,false)
	return art
