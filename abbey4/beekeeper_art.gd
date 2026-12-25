extends RefCounted
## A short horizontal wicker cylinder. Project its circular ends and length
## independently: a front view reads round, a profile exposes woven staves.
const ID:="beekeeper_hat"
const RAMP:=["51422c","6d5739","887047","a48a5c","bda477"]
const WICKER:=Color(.025,.31,0.,1.)

static func paint(ink:Image,mat:Image,o:Vector2i,neck:Vector2,fore:Vector2,raised:bool=false,female:bool=false)->void:
	var size:=.92 if female else 1.
	var center:=neck+Vector2(0,-1.)
	if raised:
		# The wicker screen is strapped flush to the cowl aperture. A
		# true profile shows the thickness of the rim, not a second
		# cylinder extending a head-length forward through the cloth.
		_raised_screen(ink,mat,o,neck,fore,size)
		return
	_cylinder(ink,mat,o,center,fore,4.7*size,4.6*size,3.8*size,false)

static func _raised_screen(ink:Image,mat:Image,o:Vector2i,neck:Vector2,fore:Vector2,size:float)->void:
	var axis:=fore.normalized()
	# The front face is hidden by the cowl in all three rear headings.
	# The upright screen is round from the south and foreshortens to
	# an almost edge-on rim in a true side view.
	if axis.y<-.4:return
	var center:=neck.round()+Vector2(axis.x*3.75*size,-.65+axis.y*.65)
	var width:=maxf(.75,3.95*size*axis.y)
	var height:=4.15*size
	if absf(axis.x)>.95:
		# A thin wicker rim protrudes just beyond the hood's edge. The
		# front lip is a single column; the second column is visible
		# only in the middle where the circular edge is broadest.
		var edge:=roundi(neck.x)+roundi(axis.x*3.9*size)
		var front:=edge+int(signf(axis.x))
		for row in range(-4,4):
			var y:=roundi(neck.y)+row
			_dot(ink,mat,o+Vector2i(edge,y),2+int(row<-1)-int(row>1))
			if row in [-2,-1,0,1,2]:_dot(ink,mat,o+Vector2i(front,y),3-int(posmod(row,3)==1))
		return
	for y in range(floori(center.y-height),ceili(center.y+height)+ 1):
		for x in range(floori(center.x-width),ceili(center.x+width)+1):
			var u:float=(float(x)-center.x)/width
			var v:float=(float(y)-center.y)/height
			var rho:=sqrt(u*u+v*v)
			if rho>1.:continue
			var level:=2+int(v<-.28)-int(v>.45)
			if rho>.74:
				level=3 if u+v<-.28 else 1
			else:
				level+=int(posmod(x+y*2,4)==0)-int(posmod(x-y,3)==0)
			_dot(ink,mat,o+Vector2i(x,y),level)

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
