extends RefCounted

# A separate stream per piece keeps a changed wall from rerolling
# distant paving. Change SEED to generate another set of defects.
const SEED := 59377
const SHALE := Color("222421")
const CHIP := Color("777468")
const MOSS := Color("37422a")

static func stream(point:Vector2,salt:int) -> RandomNumberGenerator:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector3i(roundi(point.x),roundi(point.y),SEED+salt))
	return rng

static func grit(canvas:Node2D,at:Vector2,rng:RandomNumberGenerator,count:int) -> void:
	for i in count:
		var p:=at+Vector2(rng.randi_range(-8,8),rng.randi_range(-4,4))*2.
		var size:=rng.randi_range(1,3)*2
		canvas.draw_rect(Rect2(p,Vector2(size+2,4)),SHALE)
		canvas.draw_rect(Rect2(p,Vector2(size,2)),CHIP.darkened(rng.randf()*.46))

static func fissure(canvas:Node2D,at:Vector2,rng:RandomNumberGenerator,length:int) -> void:
	var p:=at
	var bias:=rng.randi_range(-1,1)
	for j in length:
		var next:=p+Vector2((bias+rng.randi_range(-1,1))*2,2)
		if j%3==1:
			canvas.draw_line(p+Vector2.RIGHT*2.,next+Vector2.RIGHT*2.,Color(CHIP,.54),2.)
		canvas.draw_line(p,next,SHALE,2.)
		if rng.randf()<.18:
			canvas.draw_line(next,next+Vector2(rng.randi_range(-3,3)*2,4),SHALE,2.)
		p=next

static func face(canvas:Node2D,rect:Rect2,salt:int) -> void:
	var rng:=stream(rect.position,salt)
	if rect.size.x<10.:
		return
	# Chipped corners and short broken edges. Keep cracks on this course.
	if rng.randf()<.52:
		var p:=rect.position if rng.randf()<.5 else Vector2(rect.end.x-6.,rect.position.y)
		canvas.draw_rect(Rect2(p,Vector2(6,2)),SHALE)
		canvas.draw_rect(Rect2(p+Vector2(2,2),Vector2(2,2)),SHALE)
	if rng.randf()<.24:
		fissure(canvas,Vector2(rect.get_center().x,rect.position.y),rng,mini(6,int(rect.size.y/2)))
	if rng.randf()<.32:
		var center:=Vector2(rect.position.x+rng.randf()*rect.size.x,rect.end.y-2.)
		for i in rng.randi_range(4,11):
			var p:=center+Vector2(rng.randi_range(-4,4),rng.randi_range(-2,0))*2.
			canvas.draw_rect(Rect2(p,Vector2(4,2)),MOSS.lightened(rng.randf()*.09))

static func web(canvas:Node2D,origin:Vector2,reach:Vector2) -> void:
	var silk:=Color(.78,.76,.63,.54)
	var last:=Vector2.ZERO
	for i in 6:
		var t:=i/5.
		var spoke:=reach*Vector2(pow(1.-t,1.55),pow(t,1.55))
		canvas.draw_line(origin,origin+spoke,silk,1.45)
		if i>0:
			for ring in [.43,.73,1.]:
				var a:Vector2=origin+last*ring
				var b:Vector2=origin+spoke*ring
				var low:=a.lerp(b,.5)+Vector2(0,2.)
				canvas.draw_line(a,low,silk,1.5)
				canvas.draw_line(low,b,silk,1.5)
		last=spoke

# Leaf shapes on the same two-unit grid as the masonry. Muted sage
# catches the lantern along a broken vein. Green pigment stays matte.
static func leaf(canvas:Node2D,p:Vector2,v:Vector2,rng:RandomNumberGenerator) -> void:
	var mid:=p+v*.54
	var width:=v.normalized().orthogonal()*rng.randf_range(2.,3.8)
	var tint:=Color("425432").lightened(rng.randf()*.09)
	canvas.draw_colored_polygon(PackedVector2Array([p,mid-width,p+v,mid+width]),tint)
	canvas.draw_line(p,p+v*.8,Color("263524"),2.)
	canvas.draw_line(mid+width,p+v,Color("829155"),1.8)

static func sprout(canvas:Node2D,p:Vector2,rng:RandomNumberGenerator) -> void:
	# Spread fine roots out of the same crevice as the leaf rosette.
	var side:float=rng.randf_range(-1.,1.)
	for k in rng.randi_range(1,3):
		var axis:=1 if (side>0.)==(k%2==0) else -1
		var point:=p
		var steps:=rng.randi_range(4,9)
		for j in steps:
			var end:=point+Vector2(axis*rng.randi_range(1,3)*2,rng.randi_range(-1,2)*2)
			canvas.draw_line(point,end,Color("221e19"),3.6 if j<3 else 2.)
			canvas.draw_line(point-Vector2(0,2),end-Vector2(0,2),Color("705539") if j<3 else Color("503b29"),1.7)
			if j==3:
				canvas.draw_line(end,end+Vector2(axis*6,6),Color("33271d"),2.)
			point=end
	for j in rng.randi_range(5,9):
		var foot:=p+Vector2(rng.randi_range(-3,3)*2,0)
		var v:=Vector2.UP.rotated(rng.randf_range(-1.3,1.3))*rng.randf_range(7.,16.)
		canvas.draw_line(foot,foot+v*.45,Color("29331c"),2.)
		leaf(canvas,foot+v*.24,v*.76,rng)

static func vines(canvas:Node2D,face:Rect2,rng:RandomNumberGenerator) -> void:
	# Short runners enter the top joint, then fork or trail over a course.
	var base:=rng.randf_range(face.position.x+9.,face.end.x-9.)
	for k in rng.randi_range(2,4):
		var point:=Vector2(base+rng.randf_range(-7.,7.),face.position.y)
		var drift:=rng.randf_range(-2.,2.)
		for j in rng.randi_range(5,9):
			var next:=point+Vector2(drift+rng.randf_range(-3.,3.),6.)
			next.x=clampf(next.x,face.position.x+6.,face.end.x-6.)
			canvas.draw_line(point+Vector2(2,0),next+Vector2(2,0),Color("19211b"),3.)
			canvas.draw_line(point,next,Color("63673e"),2.)
			if rng.randf()<.79:
				var axis:=1 if (j+k)%2 else -1
				leaf(canvas,next,Vector2(axis*rng.randf_range(4.,8.),rng.randf_range(4.,8.)),rng)
			point=next

# Shallow water collects in irregular depressions. Red below .1 in the
# slab map is reserved for water. Green stores ripple tilt, blue depth.
# Shared row recipe; preserve the original RNG order, line rectangles,
# highlights and paired material values for both baked and thrown pools.
static func puddle_rows(rect:Rect2,rng:RandomNumberGenerator)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var radius:=minf(rect.size.x*.43,32.)
	var rows:=int(rect.size.y*.24)
	if rows<=0:return result
	var skew:=rng.randf_range(-.37,.37)
	var notch:=rng.randf_range(-.55,.55)
	var center:=rect.get_center().snapped(Vector2(2,2))
	var drift:=0.
	for j in range(-rows,rows+1):
		var t:=float(j)/float(rows)
		var w:=radius*sqrt(maxf(0.,1.-t*t))*(.64+.36*smoothstep(.0,.39,absf(t-notch)))
		drift=clampf(drift+rng.randf_range(-2.,2.),-4.,4.)
		var mid:=center.x+drift+t*skew*radius
		var left:=maxf(rect.position.x,mid-w+rng.randf_range(-3.,4.))
		var right:=minf(rect.end.x,mid+w+rng.randf_range(-4.,3.))
		var line:=Rect2(Vector2(left,center.y+2*j).snapped(Vector2(2,2)),Vector2(roundf((right-left)*.5)*2.,2))
		if line.size.x<4.:continue
		var slope:=rng.randf_range(.24,.76)
		var shine:=Rect2(line.position+Vector2(2.,0.),Vector2(line.size.x*.4,2.)) if rng.randf()<.34 else Rect2()
		result.append({"line":line,"material":Color(.02,slope,.92-.26*absf(t)),"shine":shine})
	return result

static func puddle(canvas:Node2D,material:RID,rect:Rect2,rng:RandomNumberGenerator) -> void:
	for row:Dictionary in puddle_rows(rect,rng):
		var line:Rect2=row.line
		canvas.draw_rect(line,Color("232e2e"))
		# Register the exact painted row for ground-contact liquid queries.
		if canvas.has_method("register_water_rect"):canvas.register_water_rect(line)
		canvas.draw_rect(Rect2(line.position,Vector2(2,2)),Color("657069"))
		RenderingServer.canvas_item_add_rect(material,line,row.material)
		var shine:Rect2=row.shine
		if shine.has_area():
			canvas.draw_rect(shine,Color("4c6059"))
			RenderingServer.canvas_item_add_rect(material,shine,Color(.02,.72,1.))
