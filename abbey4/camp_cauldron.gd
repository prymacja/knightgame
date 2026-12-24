extends RefCounted
## Native iron cooking rig, in the same hearth coordinate system as the
## existing 72x48 campsite decal and 36x30 turbulent flame. The three
## feet stand outside the rock ring; near legs have their own depth pass.
## This is decorative follower-dependent cooking art, not new inventory.
const Flame=preload("res://camp_flame.gd")
const Hair=preload("res://long_hair_art.gd")
# Re-authored at 75% of the original rig's linear extent, not scaled
# on screen: every bevel, bubble and chain link remains a native texel.
const SIZE:=Vector2i(36,54)
const HEARTH:=Vector2i(18,39)
const APEX:=Vector2i(0,-35)
const REAR_FOOT:=Vector2i(-10,-12) # the rear/left opening avoids every original flame frame
const LEFT_FOOT:=Vector2i(-14,13)
const RIGHT_FOOT:=Vector2i(14,12)
const FRONT_DEPTH:=13
const MOUTH_Y:=-17.
const FRONT_FLAME_HALF_WIDTH:=6
const FRONT_FLAME_TOP:=-8
const SOUP_PHASES:=12
const SOUP_FPS:=6.
const IRON:=[Color("292a28"),Color("393a37"),Color("4a4b46"),Color("656661"),Color("89877e")]
const HOT_IRON:=[Color("3a3027"),Color("504030"),Color("695440"),Color("80694c")]
const SOUP:=[Color("635332"),Color("77633a"),Color("92804d"),Color("ad9761")]
const SOOT:=Color("292821")
const OUTER_RIM:=Color("807b6b")
const RIM_SHADOW:=Color("3c3b35")
static var cached_back:Dictionary={}
static var cached_rear:Dictionary={}
static var cached_near:Dictionary={}
static var cached_bodies:Dictionary={}
static var cached_flame_front:Dictionary={}
static var source_texture:Texture2D
static var source_pixels:Image

# Same definition of an Elderly Woman as the hire roster (the shared elder
# body uses one of the female hairstyle IDs). Deceased followers do not cook.
static func has_cook(records:Array)->bool:
	for record in records:
		if not record is Dictionary or float(record.get("hp",0.))<=0.:continue
		var role:=str(record.get("role",""))
		if role in ["woman","nun"]:return true
		if role=="elder" and Hair.STYLES.has(record.get("look",{}).get("hairstyle","")):return true
	return false

static func phase_at(clock:float)->int:
	return posmod(floori(maxf(0.,clock)*SOUP_FPS),SOUP_PHASES)

static func _image()->Image:
	return Image.create_empty(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)

static func _put(image:Image,p:Vector2i,color:Color)->void:
	var at:=p+HEARTH
	if Rect2i(Vector2i.ZERO,image.get_size()).has_point(at):image.set_pixelv(at,color)

static func _rod(image:Image,a:Vector2i,b:Vector2i,near:bool,shade:=1)->void:
	var span:=b-a
	var count:=maxi(1,maxi(absi(span.x),absi(span.y)))
	var previous:=Vector2i(999,999)
	for i in count+1:
		var p:=Vector2i(Vector2(a).lerp(Vector2(b),float(i)/count).round())
		if p==previous:continue
		previous=p
		var lit:=shade+int(near)+int(posmod(i,9) in [1,2])
		_put(image,p,IRON[clampi(lit,0,4)])
		if near and i>1:
			# One native-width darker bevel; no thick black cartoon outline.
			_put(image,p+Vector2i(1 if b.x<0 else -1,0),IRON[1 if i%7 else 2])
	# Flattened, dirt-stained foot in the plane of the camp ground.
	if b!=APEX and b.y>=-19:
		_put(image,b,IRON[0])
		_put(image,b+Vector2i(-1,0),IRON[1])
		if near:_put(image,b+Vector2i(1,0),IRON[0])

static func _line(image:Image,a:Vector2i,b:Vector2i,color:Color)->void:
	var span:=b-a
	var count:=maxi(1,maxi(absi(span.x),absi(span.y)))
	for i in count+1:
		_put(image,Vector2i(Vector2(a).lerp(Vector2(b),float(i)/count).round()),color)

static func _lid(image:Image)->void:
	# Lifted lid leans against the rear/right mouth rim, its broad oval
	# face compressed in perspective. A small raised iron handle crowns it.
	var center:=Vector2(5,-23)
	var angle:=-.50
	for y in range(-28,-18):
		for x in range(-2,13):
			var local:=(Vector2(x,y)-center).rotated(-angle)
			var d:=Vector2(local.x/5.0,local.y/2.0).length_squared()
			if d>1.:continue
			var shade:=2+int(local.y<-.4)-int(local.x>1.8)
			if d>.72:shade=3 if local.y<0. else 1
			if posmod(x*9+y*7,19)==0:shade-=1
			_put(image,Vector2i(x,y),IRON[clampi(shade,0,4)])
	# Hinge and connected knob (not a detached pixel above the pot).
	_line(image,Vector2i(7,-21),Vector2i(7,-18),IRON[1])
	_put(image,Vector2i(4,-26),IRON[2]);_put(image,Vector2i(5,-26),IRON[3])
	_put(image,Vector2i(4,-25),IRON[1]);_put(image,Vector2i(5,-25),IRON[1])

static func _rear()->Image:
	var image:=_image()
	_rod(image,APEX,REAR_FOOT,false,0)
	return image

static func _back()->Image:
	var image:=_image()
	# Twisted iron eye and a short chain hang from tripod apex. Each
	# link touches the adjacent link; highlights occur only on iron.
	for y in range(-34,-24):
		var x:=int(posmod(y,4)==1)
		_put(image,Vector2i(x,y),IRON[2 if y%2==0 else 1])
		if posmod(y,4)==0:_put(image,Vector2i(1,y),IRON[3])
	_put(image,Vector2i(-1,-35),IRON[3]);_put(image,Vector2i(0,-36),IRON[2]);_put(image,Vector2i(1,-35),IRON[1])
	# The arch of the bail is 14 native pixels wide and rises eight,
	# fixed to the side lugs of the spherical iron belly.
	var previous:=Vector2i(-7,-16)
	for x in range(-7,8):
		var t:=float(x)/7.
		var p:=Vector2i(x,-16-roundi(sqrt(maxf(0.,1.-t*t))*8.))
		_line(image,previous,p,IRON[3 if x<0 else 2])
		previous=p
	_put(image,Vector2i(0,-25),IRON[3])
	_lid(image)
	return image

static func _near(right:bool)->Image:
	var image:=_image()
	_rod(image,APEX,RIGHT_FOOT if right else LEFT_FOOT,true,0 if right else 1)
	# The two near legs have slightly different ground depth; draw the
	# left leg last, including the shared fixture at their iron apex.
	if not right:
		_put(image,APEX+Vector2i(-1,0),IRON[3])
		_put(image,APEX+Vector2i(1,1),IRON[2])
	var glints:Array=[Vector2i(9,-5),Vector2i(11,2)] if right else [Vector2i(-9,-4),Vector2i(-10,-1)]
	for p:Vector2i in glints:
		if image.get_pixelv(p+HEARTH).a>.5:_put(image,p,HOT_IRON[2])
	return image

static func _mouth_distance(p:Vector2i)->float:
	return Vector2(float(p.x)/6.1,(float(p.y)-MOUTH_Y)/1.65).length_squared()

static func _body(phase:int)->Image:
	var image:=_image()
	# Vessel is squat and spherical with an undercut bowl. Rim and iron
	# bands describe the curvature rather than containing an outlined box.
	var widths:=[7,8,8,8,8,8,7,7,6,5,4,2]
	for row in widths.size():
		var y:=row+int(MOUTH_Y)
		var w:int=widths[row]
		for x in range(-w,w+1):
			var radial:=absf(float(x)/maxi(1,w))
			var normal_x:=float(x)/maxi(1,w)
			var light:=2+int(normal_x<-.10 and normal_x>-.82)-int(normal_x>.35)-int(radial>.84)
			if y in [-14,-11]:light+=1 if x<3 else 0
			if y in [-13,-10] and abs(x)>2:light-=1
			if posmod(x*13+y*7,23)==0:light-=1
			var c:Color=IRON[clampi(light,0,4)]
			if y>=-11:
				# Fire warms the convex bottom; keep the iron material dim.
				c=c.lerp(HOT_IRON[clampi(2-int(radial>.8),0,3)],.34)
			_put(image,Vector2i(x,y),c)
	# Side lugs, slightly protruding and correctly joined to the bail.
	for side in [-1,1]:
		_put(image,Vector2i(side*7,-16),IRON[1])
		_put(image,Vector2i(side*8,-16),IRON[2])
		_put(image,Vector2i(side*7,-15),IRON[3 if side<0 else 1])
	# The visible open ellipse is dark inside and has a liquid surface.
	# A thin stepped iron rim is lit along the far left and near lip.
	for y in range(-20,-13):
		for x in range(-8,9):
			var p:=Vector2i(x,y)
			var outer:=Vector2(float(x)/7.8,(float(y)-MOUTH_Y)/2.5).length_squared()
			if outer>1.:continue
			var inner:=_mouth_distance(p)
			if inner<=1.:
				var liquid:=1+int(x<-2)-int(inner>.78)
				if posmod(x*7+y*11,17)==0:liquid+=1
				_put(image,p,SOUP[clampi(liquid,0,3)])
			else:
				var rim:Color=IRON[3 if y<MOUTH_Y and x<1 else 2] if y<MOUTH_Y else OUTER_RIM.lerp(RIM_SHADOW,.55 if x>1 else .27)
				_put(image,p,rim)
	# Three offset simmer sites. Tiny bubbles expand and collapse at a
	# six-frame cadence, never change the mouth silhouette or swim outside it.
	for i in 3:
		var tick:=posmod(phase+i*4,SOUP_PHASES)
		if tick>5:continue
		var p:Vector2i=[Vector2i(-3,-17),Vector2i(0,-18),Vector2i(3,-17)][i]
		var cells:Array=[p]
		if tick in [2,3,4]:cells.append(p+Vector2i.RIGHT)
		if tick==3:cells.append(p+Vector2i.DOWN)
		for q:Vector2i in cells:
			if _mouth_distance(q)<=.85:_put(image,q,SOUP[3 if tick<=3 else 0])
		if tick in [3,4] and _mouth_distance(p)<=.85:_put(image,p,SOUP[0])
	# A short near lip closes the visible ellipse without painting over
	# the soup; it remains a metal bowl, not a hollow transparent mask.
	for x in range(-5,6):
		_put(image,Vector2i(x,-15-int(absi(x)>4)),IRON[3 if x<1 else 2])
	return image

static func _piece(image:Image,lift:float)->Dictionary:
	var used:=image.get_used_rect()
	if not used.has_area():return {}
	var crop:=image.get_region(used)
	var fine:=crop.duplicate() as Image
	fine.resize(crop.get_width()*2,crop.get_height()*2,Image.INTERPOLATE_NEAREST)
	return {"image":crop,"fine":fine,"texture":ImageTexture.create_from_image(crop),"offset":used.position-HEARTH,"lift":lift}

# Field camp RGB receives the same kind of local warmth as its nearby
# actors, while retaining the fixed relief key and dark iron midtones.
# Cache both ambient states on each small native piece, never per screen.
static func surface_layer(piece:Dictionary,daylight:bool)->Image:
	var key:="day" if daylight else "night"
	if not piece.has(key):
		var source:Image=piece.image
		var shaded:=source.duplicate() as Image
		var base:Vector2i=piece.offset
		for y in source.get_height():
			for x in source.get_width():
				var p:=Vector2i(x,y)
				var c:=source.get_pixelv(p)
				if c.a<=0.:continue
				var distance:=Vector2(p+base-Vector2i(0,-10)).length()
				var heat:=smoothstep(0.,1.,clampf(1.-distance/42.,0.,1.))
				var ambient:=Color(.96,.96,.90) if daylight else Color(.69,.72,.69)
				var tone:=ambient.lerp(Color(1.14,1.05,.94),heat)
				shaded.set_pixelv(p,Color(clampf(c.r*tone.r+.023*heat,0.,1.),clampf(c.g*tone.g+.010*heat,0.,1.),clampf(c.b*tone.b,0.,1.),c.a))
		shaded.resize(shaded.get_width()*2,shaded.get_height()*2,Image.INTERPOLATE_NEAREST)
		piece[key]=shaded
	return piece[key]

# Cache only the latest field-camp hour on each finite native animation
# cell; its time is frozen while camping and changes at a black fade.
static func surface_layer_at(piece:Dictionary,minutes:float)->Image:
	if piece.get("graded_minutes",-1.)==minutes and piece.has("graded"):return piece.graded
	var sky=preload("res://outdoor_light.gd")
	var source:Image=piece.image
	var shaded:=source.duplicate() as Image
	var ambient:=Color(.69,.72,.69).lerp(Color(.96,.96,.90),sky.sunlight(minutes))
	for y in source.get_height():
		for x in source.get_width():
			var p:=Vector2i(x,y)
			var c:=source.get_pixelv(p)
			if c.a<=0.:continue
			var distance:=Vector2(p+Vector2i(piece.offset)-Vector2i(0,-10)).length()
			var heat:=smoothstep(0.,1.,clampf(1.-distance/42.,0.,1.))
			var tone:=ambient.lerp(Color(1.14,1.05,.94),heat)
			var lit:=Color(clampf(c.r*tone.r+.023*heat,0.,1.),clampf(c.g*tone.g+.010*heat,0.,1.),clampf(c.b*tone.b,0.,1.),c.a)
			shaded.set_pixelv(p,sky.apply_grade(lit,minutes,heat))
	shaded.resize(shaded.get_width()*2,shaded.get_height()*2,Image.INTERPOLATE_NEAREST)
	piece["graded"]=shaded
	piece["graded_minutes"]=minutes
	return shaded

static func back()->Dictionary:
	if cached_back.is_empty():cached_back=_piece(_back(),0.)
	return cached_back

static func body(clock:float)->Dictionary:
	var phase:=phase_at(clock)
	if not cached_bodies.has(phase):cached_bodies[phase]=_piece(_body(phase),12.)
	return cached_bodies[phase]

static func rear()->Dictionary:
	if cached_rear.is_empty():
		cached_rear=_piece(_rear(),0.)
		cached_rear.depth=REAR_FOOT.y
	return cached_rear

static func near(right:bool)->Dictionary:
	if not cached_near.has(right):
		var piece:=_piece(_near(right),0.)
		piece.depth=RIGHT_FOOT.y if right else LEFT_FOOT.y
		cached_near[right]=piece
	return cached_near[right]

# Full conservative native canvas follows the hearth, including the
# raised tip, even if the fire's own ground anchor is outside the view.
static func world_bounds(foot:Vector2)->Rect2:
	return Rect2((foot-Vector2(HEARTH)*2.).snapped(Vector2(2,2)),Vector2(SIZE)*2.)

# Use the exact same animated flame pixels, not a second animated effect.
# Only the lower, narrow tongue region is composited again in front of the
# iron bowl, so the upper original flame stays behind it and the soup is
# never obscured. Both passes are aligned with the same hearth and clock.
static func front_flame(clock:float,seed:int)->Dictionary:
	var texture:=Flame.texture()
	if source_texture!=texture:
		source_texture=texture
		source_pixels=texture.get_image()
		cached_flame_front.clear()
	var region:=Flame.source_at(clock,seed)
	if cached_flame_front.has(region):return cached_flame_front[region]
	var image:=_image()
	for x in Flame.CELL.x:
		var local_x:=x-Flame.HEARTH.x
		if absi(local_x)>FRONT_FLAME_HALF_WIDTH:continue
		var lip:=FRONT_FLAME_TOP+1-int(posmod(local_x+5,5) in [1,2])
		for y in range(Flame.HEARTH.y+lip,Flame.CELL.y):
			var p:=Vector2i(x,y)+region.position
			var c:=source_pixels.get_pixelv(p)
			if c.a>.5:_put(image,Vector2i(local_x,y-Flame.HEARTH.y),c)
	var result:=_piece(image,0.)
	cached_flame_front[region]=result
	return result
