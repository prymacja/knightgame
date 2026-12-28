extends RefCounted
## A slain apparition loses its actual native silhouette into rising charcoal
## vapour. No solid cast shadows, material tags, blood, or persistent marks.
## All positions are in the same one-texel/2-world-unit grid as the live art.
const DURATION:=1.25
const FRAMES:=18
const PAD:=42
const SMOKE_DARK:=Color("161418")
const SMOKE_MID:=Color("302c2e")
const STAMP_RADII:=[2.,3.5,5.,6.5,8.,10.,12.,14.,17.]
const STAMP_CELL:=Vector2i(48,36)
const STAMP_COLUMNS:=18
const STAMP_LEVELS:=15
static var _smoke_atlas:Image

static func prepare(source:Image,anchor:Vector2,seed_value:int)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var occupied:Array[Dictionary]=[]
	var points:=PackedVector2Array()
	for y in source.get_height():
		for x in source.get_width():
			var pigment:=source.get_pixel(x,y)
			if pigment.a<=.15:continue
			var p:=Vector2(x+PAD,y+PAD)
			points.append(p)
			# Closely neighboring texels crumble in successive sheets
			# instead of flickering independently at each rendered frame.
			var rank:=clampf(.23+.50*rng.randf()+.13*sin(float(x)*.40+float(y)*.28)+.11*sin(float(y)*.39),.08,.96)
			occupied.append({"p":p,"ink":pigment,"rank":rank,"drift":rng.randf_range(-6.,6.),"rise":rng.randf_range(3.,16.)})
	var puffs:Array[Dictionary]=[]
	var bounds:=source.get_used_rect()
	if not points.is_empty():
		var count:=clampi(roundi(sqrt(float(points.size()))*.86),13,31)
		var core:=Vector2(bounds.get_center())+Vector2.ONE*PAD
		var size_bias:=clampf(sqrt(float(points.size()))/18.,.65,1.25)
		for i in count:
			var upper:=maxi(1,ceili(float(points.size())*.16))
			var p:=points[rng.randi_range(0,upper-1 if i%4==0 else points.size()-1)]
			var dense:=i%3==1
			if dense:p=core+Vector2(rng.randf_range(-2.,2.),rng.randf_range(-3.,3.))*size_bias
			var form:=rng.randf_range(.8,1.25)
			puffs.append({"p":p,"dx":rng.randf_range(-8.,8.) if dense else rng.randf_range(-15.,15.),"dy":rng.randf_range(18.,26.) if i%4==0 else rng.randf_range(10.,23.),
				"phase":rng.randf_range(0.,TAU),"form":form,"radius":rng.randf_range(3.4,6.3)*size_bias,
				"later":rng.randf_range(.01,.20)})
	return {"anchor":anchor+Vector2.ONE*PAD,"size":source.get_size()+Vector2i(PAD*2,PAD*2),
		"occupied":occupied,"puffs":puffs,"seed":seed_value,"extent":bounds}

static func _alpha_over(image:Image,p:Vector2i,ink:Color)->void:
	if p.x<0 or p.y<0 or p.x>=image.get_width() or p.y>=image.get_height():return
	# Overlapping motes contribute density, not additive glowing values.
	var old:=image.get_pixelv(p)
	var a:=ink.a+old.a*(1.-ink.a)
	if a<=.001:return
	var color:=(Vector3(ink.r,ink.g,ink.b)*ink.a+Vector3(old.r,old.g,old.b)*old.a*(1.-ink.a))/a
	image.set_pixelv(p,Color(color.x,color.y,color.z,a))

static func frame(data:Dictionary,progress:float)->Image:
	var extent:Vector2i=data.size
	var img:=Image.create_empty(extent.x,extent.y,false,Image.FORMAT_RGBA8)
	var t:=clampf(progress,0.,1.)
	if t>=1.:return img
	var body_decay:=smoothstep(.0,.56,t)
	var cloud_fade:=smoothstep(.0,.13,t)*pow(1.-smoothstep(.48,1.,t),2.)
	# Keep the fatal pose legible at the first keyframe, then darken and
	# draw cells upward out of that very silhouette before it evaporates.
	for mote:Dictionary in data.occupied:
		if body_decay>float(mote.rank):continue
		var p:Vector2=mote.p
		var ink:Color=mote.ink
		var shadow:=SMOKE_MID.lerp(SMOKE_DARK,clampf(ink.v*.7,.0,1.))
		ink=ink.lerp(shadow,smoothstep(.03,.38,t))
		ink.a=float(mote.ink.a)*(1.-smoothstep(.29,.62,t))
		var split:=smoothstep(.05,float(mote.rank)*.55+.18,t)
		var drift:=Vector2(float(mote.drift)*split,-float(mote.rise)*split*.64)
		_alpha_over(img,Vector2i((p+drift).round()),ink)
	# Expanding irregular banks of smoke peel away from the dissolving
	# figure. Clustering around sampled body cells also preserves scale for
	# the diminutive Small Demon. Four-tone native stipple, never a blur.
	for puff:Dictionary in data.puffs:
		var age:=clampf((t-float(puff.later))/(1.-float(puff.later)),0.,1.)
		var life:=smoothstep(0.,.20,age)*cloud_fade
		if life<.012:continue
		var spread:=smoothstep(.0,.88,age)
		var center:Vector2=Vector2(puff.p)+Vector2(float(puff.dx)*spread+sin(age*4.8+float(puff.phase))*spread*2.,-float(puff.dy)*spread)
		var radius:=float(puff.radius)*lerpf(.72,2.1,spread)
		var level:=clampi(roundi(life*STAMP_LEVELS),0,STAMP_LEVELS)
		if level<=0:continue
		if _smoke_atlas==null:
			var path:="res://art/demon_smoke.png"
			# Source checkouts can read the original RGBA bytes; exported
			# builds use the matching lossless imported image.
			_smoke_atlas=Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else load(path).get_image()
			if _smoke_atlas.is_compressed():_smoke_atlas.decompress()
			_smoke_atlas.convert(Image.FORMAT_RGBA8)
		var nearest:=0
		for i in STAMP_RADII.size():
			if absf(radius-float(STAMP_RADII[i]))<absf(radius-float(STAMP_RADII[nearest])):nearest=i
		var form:=0 if float(puff.form)<.91 else 2 if float(puff.form)>1.13 else (3 if float(puff.phase)>PI else 1)
		var index:=(form*STAMP_RADII.size()+nearest)*STAMP_LEVELS+level-1
		var region:=Rect2i(Vector2i(index%STAMP_COLUMNS,index/STAMP_COLUMNS)*STAMP_CELL,STAMP_CELL)
		# Native dither cells are baked in distinct sizes, forms and fade
		# steps. Godot's C++ compositor replaces thousands of script pixel
		# operations when several apparitions disperse together.
		img.blend_rect(_smoke_atlas,region,Vector2i(center.round())-STAMP_CELL/2)
	return img

static func texture_frame(data:Dictionary,progress:float)->Texture2D:
	var i:=clampi(floori(progress*FRAMES),0,FRAMES-1)
	if int(data.get("frame",-1))!=i or not data.has("texture"):
		data.frame=i
		var img:=frame(data,float(i)/(FRAMES-1))
		data.image=img
		if data.has("texture"):data.texture.update(img)
		else:data.texture=ImageTexture.create_from_image(img)
	return data.texture
