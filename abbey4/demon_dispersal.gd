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

# Key poses are species-specific even though the same native dither stamp
# bank supplies the overlapping follow-through. The fatal cell is never
# replaced by a rest or generic Fall drawing.
static func prepare(source:Image,anchor:Vector2,seed_value:int,species:="penitent")->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	if source.get_format()!=Image.FORMAT_RGBA8:
		source=source.duplicate()
		source.convert(Image.FORMAT_RGBA8)
	var occupied:Array[Dictionary]=[]
	var points:=PackedVector2Array()
	var bounds:=source.get_used_rect()
	var core:=Vector2(bounds.get_center())+Vector2.ONE*PAD
	var bottom:=float(bounds.end.y-1+PAD)
	var width:=maxf(1.,bounds.size.x*.5)
	var height:=maxf(1.,bounds.size.y-1.)
	for y in source.get_height():
		for x in source.get_width():
			var pigment:=source.get_pixel(x,y)
			if pigment.a<=.15:continue
			var p:=Vector2(x+PAD,y+PAD)
			points.append(p)
			var lateral:=clampf(absf(p.x-core.x)/width,0.,1.)
			var altitude:=clampf((bottom-p.y)/height,0.,1.)
			# Shared stable crumbling grain, with the leaper's outer limbs
			# and the caster's upper vestments lagging behind the main mass.
			var rank:=.23+.46*rng.randf()+.13*sin(float(x)*.40+float(y)*.28)+.11*sin(float(y)*.39)
			if species=="penitent":rank+=.17*lateral
			elif species=="cantor":rank+=.17*altitude
			occupied.append({"p":p,"ink":pigment,"rank":clampf(rank,.08,.96),"drift":rng.randf_range(-6.,6.),
				"rise":rng.randf_range(3.,16.),"lateral":lateral,"altitude":altitude})
	var puffs:Array[Dictionary]=[]
	if not points.is_empty():
		var count:=clampi(roundi(sqrt(float(points.size()))*.86),13,31)
		var size_bias:=clampf(sqrt(float(points.size()))/18.,.65,1.25)
		for i in count:
			var upper:=maxi(1,ceili(float(points.size())*.16))
			var p:=points[rng.randi_range(0,upper-1 if i%4==0 else points.size()-1)]
			var dense:=i%3==1
			var form:=rng.randf_range(.8,1.25)
			var dx:=rng.randf_range(-15.,15.)
			var dy:=rng.randf_range(10.,23.)
			var radius:=rng.randf_range(3.4,6.3)*size_bias
			var later:=rng.randf_range(.01,.20)
			var angle:=rng.randf_range(0.,TAU)
			match species:
				"small_demon":
					# Three overlapping coughs of shadow from the compressed
					# ground-hugging knot. Jets are little, irregular and low.
					var volley:=i%3
					p=Vector2(core.x+(p.x-core.x)*.45,lerpf(bottom,p.y,.35))
					dx=rng.randf_range(-3.,3.) if i%5==0 else signf(float(i%2)-.5)*rng.randf_range(7.,15.)*(.75+.13*volley)
					dy=rng.randf_range(6.,14.)+volley*2.
					radius=rng.randf_range(3.2,5.2)*size_bias
					later=.13 if i%5==0 else .14+volley*.085+rng.randf_range(0.,.055)
					form=1.15
				"cantor":
					# Narrow rising ribbons overlap: upper scrolls leave
					# first, the trailing hem follows through into the plume.
					var h:=clampf((bottom-p.y)/height,0.,1.)
					p.x=lerpf(p.x,core.x,.50 if dense else .34)
					dx=rng.randf_range(-3.5,3.5)
					dy=rng.randf_range(21.,30.)
					radius=rng.randf_range(2.7,4.7)*size_bias
					later=.045+(1.-h)*.18+rng.randf_range(0.,.04)
					angle=h*TAU+float(i%2)*PI
					form=rng.randf_range(.8,.96)
				_:
					# The crumpled leaper's shadow gathers below its chest,
					# but its long arms/legs string out into separate banks.
					if dense:p=core+Vector2(rng.randf_range(-3.,3.),rng.randf_range(1.,8.))*size_bias
					var flank:=signf(p.x-core.x)
					if flank==0.:flank=signf(float(i%2)-.5)
					dx=flank*rng.randf_range(11.,23.) if not dense else rng.randf_range(-9.,9.)
					dy=rng.randf_range(12.,23.) if i%4==0 else rng.randf_range(7.,16.)
					later=rng.randf_range(.11,.29) if not dense else rng.randf_range(.10,.19)
					form=rng.randf_range(1.02,1.25)
			puffs.append({"p":p,"dx":dx,"dy":dy,"phase":angle,"form":form,"radius":radius,"later":later})
	return {"anchor":anchor+Vector2.ONE*PAD,"size":source.get_size()+Vector2i(PAD*2,PAD*2),"source":source,
		"occupied":occupied,"puffs":puffs,"seed":seed_value,"extent":bounds,"species":species,"core":core,"bottom":bottom}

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
	# Exact original silhouette including low-alpha pixels at the instant
	# of death. Each species then moves through its own keyed shape.
	if t<=0.:
		var source:Image=data.source
		img.blit_rect(source,Rect2i(Vector2i.ZERO,source.get_size()),Vector2i.ONE*PAD)
		return img
	var species:String=data.species
	var core:Vector2=data.core
	var bottom:float=data.bottom
	var small:=species=="small_demon"
	var cantor:=species=="cantor"
	var body_decay:=smoothstep(.14,.46,t) if small else smoothstep(.10,.61,t) if not cantor else smoothstep(.07,.58,t)
	var cloud_fade:=smoothstep(.07,.22,t)*pow(1.-smoothstep(.48,1.,t),2.)
	var squash:=smoothstep(.025,.20,t)
	var fold:=smoothstep(.035,.31,t)
	var uncoil:=smoothstep(.06,.48,t)
	var flutter:=sin(t*TAU*9.)*(smoothstep(.07,.14,t)-smoothstep(.21,.32,t))*1.6
	var shadow_mix:=smoothstep(.035,.36,t)
	var flesh_fade:=1.-smoothstep(.25,.57,t) if small else 1.-smoothstep(.33,.66,t)
	for mote:Dictionary in data.occupied:
		if body_decay>float(mote.rank):continue
		var p:Vector2=mote.p
		var ink:Color=mote.ink
		var shadow:=SMOKE_MID.lerp(SMOKE_DARK,clampf(ink.v*.7,.0,1.))
		ink=ink.lerp(shadow,shadow_mix)
		ink.a=float(mote.ink.a)*flesh_fade
		var split:=smoothstep(.09,float(mote.rank)*.55+.23,t)
		var lateral:float=mote.lateral
		var altitude:float=mote.altitude
		var at:=p
		if small:
			# Shrivel into a bent, flared knot first; even the eyes descend
			# with the silhouette. Brief keyed judder precedes sputtering.
			at.x=core.x+(p.x-core.x)*(1.+.33*squash)+flutter+float(mote.drift)*split*.35
			at.y=lerpf(p.y,bottom,.64*squash)-float(mote.rise)*split*.20
		elif cantor:
			# Stretch vertically; one side winds up while the other lags.
			# High points are carried up sooner than the dragging hem.
			var twist:=sin(altitude*TAU*1.35-t*8.)*uncoil
			at.x=core.x+(p.x-core.x)*(1.-.33*uncoil)+twist*5.+float(mote.drift)*split*.23
			at.y=p.y-(8.+altitude*21.)*uncoil
		else:
			# Torso collapses down toward its native planted foot while
			# edge/limb pixels lag, stretch and eventually stream outward.
			var limb_lag:=smoothstep(.12,.43,t)*pow(lateral,1.5)
			at.x=core.x+(p.x-core.x)*(1.+.28*fold+.55*limb_lag)+float(mote.drift)*split*.55
			at.y=lerpf(p.y,bottom,fold*(.54-.25*lateral))-float(mote.rise)*limb_lag*.35
		_alpha_over(img,Vector2i(at.round()),ink)
	# Expanding irregular banks of smoke peel away from the dissolving
	# figure's very different silhouettes. Each density step samples the
	# same baked native dither; the profile alters motion, not simulation.
	for puff:Dictionary in data.puffs:
		var age:=clampf((t-float(puff.later))/(1.-float(puff.later)),0.,1.)
		var life:=smoothstep(0.,.16,age)*cloud_fade
		if small:life*=.91+.09*sin(age*PI*3.4+float(puff.phase))
		if life<.012:continue
		var spread:=smoothstep(.0,.84,age)
		var center:Vector2=puff.p
		var angle:float=puff.phase
		var radius:=float(puff.radius)*lerpf(.72,2.1,spread)
		if small:
			# Fast discrete lateral sputters with gradually lifting smoke.
			var burst:=1.-pow(1.-age,3.)
			center+=Vector2(float(puff.dx)*burst+sin(age*8.+angle)*burst*1.5,-float(puff.dy)*spread)
			radius*=lerpf(.82,1.,spread)
		elif cantor:
			# Tall corkscrew, not the leaper's wide falling clouds.
			center+=Vector2(float(puff.dx)*spread+sin(age*8.2+angle)*spread*8.,-float(puff.dy)*spread)
			radius*=lerpf(.86,1.04,spread)
		else:
			# First follow the sinking torso/limbs, then peel off sideways.
			center.y=lerpf(center.y,bottom,fold*.26)
			center+=Vector2(float(puff.dx)*spread+sin(age*4.8+angle)*spread*2.,-float(puff.dy)*spread)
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
