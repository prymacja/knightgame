extends RefCounted
## Registered native coverings. The model bake resolves gear against the
## actual horse's depth in every pose. RGB stores cloth light/UV rather
## than separate dye atlases; both maps store explicit foreground bits.
const Natural=preload("res://natural_cloth.gd")
const Heraldry=preload("res://heraldry.gd")
const DEFAULT_DYE:=Color("7a3731")
const ITEMS:=["horse_caparison","heraldic_caparison","horse_armor"]
const CELL:=Vector2i(88,76)
const CLOTH_CROP:=Rect2i(12,8,64,56)
const ARMOR_CROP:=Rect2i(12,8,64,56)
const PAGE_OFFSETS:={"horse_turn":0,"horse_grazing":16,"horse_idle_actions":28}
const FABRIC:=Color8(4,53,8)
const STEEL:=Color8(65,180,25)
const STEEL_EDGE:=Color8(54,157,22)
static var _maps:Dictionary={}
static var _shadows:Dictionary={}
static var _sources:Dictionary={}
static var _poses:Dictionary={}
static var _clock:=0

static func _map(key:String)->Image:
	if not _maps.has(key):
		var tex:Texture2D=load("res://art/horse_gear_"+key+".png")
		_maps[key]=tex.get_image()
	return _maps[key]

static func _source(tex:Texture2D)->Image:
	var id:=tex.get_instance_id()
	if not _sources.has(id):
		if _sources.size()>=8:_sources.erase(_sources.keys()[0])
		_sources[id]=tex.get_image()
	return _sources[id]

static func _shadow(key:String)->Texture2D:
	if not _shadows.has(key):_shadows[key]=load("res://art/horse_gear_shadow_"+key+".png")
	return _shadows[key]

static func selection(gear:Dictionary,appearance:Dictionary)->Dictionary:
	var cap:=str(gear.get("caparison",""))
	var armored:=str(gear.get("armor",""))=="horse_armor"
	var dye:Color=appearance.get("horse_caparison_color",DEFAULT_DYE)
	var crest:=str(appearance.get("crest",""))
	return {"cloth":cap in ["horse_caparison","heraldic_caparison"],"heraldic":cap=="heraldic_caparison","armor":armored,"dye":dye,"crest":crest}

static func _record(look:Dictionary)->Dictionary:
	var id:String=look.crest
	if not look.heraldic or id.is_empty() or Heraldry.resolve(id)!=id:return {}
	return Heraldry.design(id)

static func _sample(image:Image,u:float,v:float)->Color:
	return image.get_pixel(clampi(floori(u*image.get_width()),0,image.get_width()-1),clampi(floori(v*image.get_height()),0,image.get_height()-1))

static func pigment(look:Dictionary,record:Dictionary,u:float,v:float,exposure:float)->Color:
	var dye:Color=look.dye
	# The caparison is a field-only textile. Its full geometric UVs
	# extend the background pattern over body and hood; the heraldic
	# charge is deliberately not painted on either cloth or EQ item.
	if not record.is_empty():dye=_sample(record.cape_field,u,v)
	return Color(clampf(dye.r*exposure,0.,1.),clampf(dye.g*exposure,0.,1.),clampf(dye.b*exposure,0.,1.))

static func _cached(key:Array)->Dictionary:
	if not _poses.has(key):return {}
	_clock+=1
	_poses[key].used=_clock
	return _poses[key]

static func _store(key:Array,value:Dictionary)->void:
	_clock+=1;value.used=_clock
	if _poses.size()>=128:
		var oldest:Variant=null;var least:=2147483647
		for k in _poses:
			if int(_poses[k].used)<least:least=int(_poses[k].used);oldest=k
		_poses.erase(oldest)
	_poses[key]=value

static func compose(state:Dictionary,gear:Dictionary,appearance:Dictionary)->Dictionary:
	var look:=selection(gear,appearance)
	if not look.cloth and not look.armor:return state
	var page:=str(state.get("page","horse_turn"))
	var row:=int(PAGE_OFFSETS.get(page,0))+int(state.region.position.y)/CELL.y
	var heading:int=state.side
	var record:=_record(look)
	var field_id:int=record.cape_field.get_instance_id() if not record.is_empty() else 0
	var base:Texture2D=state.texture
	var key:=[base.get_instance_id(),row,heading,look.cloth,look.armor,look.dye.to_rgba32(),field_id,state.tall_neck]
	var cached:=_cached(key)
	if cached.is_empty():
		var native:=Rect2i(state.region)
		var color:=_source(base).get_region(native)
		var material:=_source(state.material).get_region(native)
		var front:Image=null;var front_material:Image=null
		var profile_hood:Dictionary={}
		if state.tall_neck:
			var native_fore:=Rect2i(state.get("fore_region",state.region))
			front=_source(state.foreground).get_region(native_fore)
			front_material=_source(state.fore_material).get_region(native_fore)
		if look.cloth:
			var cell:=_map("cloth").get_region(Rect2i(Vector2i(heading*CLOTH_CROP.size.x,row*CLOTH_CROP.size.y),CLOTH_CROP.size))
			var bounds:=cell.get_used_rect()
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):
					var p:=cell.get_pixel(x,y)
					if p.a<=0.:continue
					var at:=Vector2i(x,y)+CLOTH_CROP.position
					var ink:=pigment(look,record,p.g,p.b,p.r*1.6)
					var cloth_code:=roundi(p.a*255.)-128
					if heading in [0,4] and (cloth_code&1)!=0:profile_hood[at]=true
					color.set_pixelv(at,ink)
					material.set_pixelv(at,FABRIC)
					if front!=null:
						# Native code bit 1 distinguishes hood from barrel;
						# bit 2 is the real mounted near-head foreground.
						var in_front:bool=(cloth_code&2)!=0
						front.set_pixelv(at,ink if in_front else Color.TRANSPARENT)
						front_material.set_pixelv(at,FABRIC if in_front else Color.TRANSPARENT)
		if look.armor:
			var cell:=_map("armor_over_cloth" if look.cloth else "armor").get_region(Rect2i(Vector2i(heading*ARMOR_CROP.size.x,row*ARMOR_CROP.size.y),ARMOR_CROP.size))
			var bounds:=cell.get_used_rect()
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):
					var p:=cell.get_pixel(x,y)
					if p.a<=0.:continue
					var at:=Vector2i(x,y)+ARMOR_CROP.position
					var code:=roundi(p.a*255.)-128
					profile_hood.erase(at)
					var response:=STEEL_EDGE if code&1 else STEEL
					p.a=1.;color.set_pixelv(at,p);material.set_pixelv(at,response)
					if front!=null:
						front.set_pixelv(at,p if code&2 else Color.TRANSPARENT)
						front_material.set_pixelv(at,response if code&2 else Color.TRANSPARENT)
		cached={"texture":ImageTexture.create_from_image(color),"material":ImageTexture.create_from_image(material)}
		if not profile_hood.is_empty():
			var points:=PackedVector2Array()
			for at:Vector2i in profile_hood:points.append(Vector2(at))
			cached.profile_hood=points
		if front!=null:
			cached.foreground=ImageTexture.create_from_image(front)
			cached.fore_material=ImageTexture.create_from_image(front_material)
		_store(key,cached)
	var result:=state.duplicate()
	result.profile_gear=int(look.cloth)+2*int(look.armor)
	result.merge(cached,true)
	result.region=Rect2(Vector2.ZERO,Vector2(CELL));result.fore_region=result.region
	result.shadow_sheet=_shadow("both" if look.cloth and look.armor else "cloth" if look.cloth else "armor")
	result.shadow_region=Rect2(Vector2(heading*CELL.x,row*CELL.y),Vector2(CELL))
	return result

## Native 32px item icons: folded tack cloth versus a compact steel bard
## with the characteristic tapered shaffron and overlapping curved lames.
static func _poly(image:Image,points:PackedVector2Array,fill:Color)->void:
	for y in image.get_height():
		for x in image.get_width():
			if Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),points):image.set_pixel(x,y,fill)

static func icon_image(item:String,dye:Color=DEFAULT_DYE,crest:String="")->Image:
	var image:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	if item=="horse_armor":
		# Readable side silhouette inspired by equine equipment inventory
		# icons: a broad empty bard beneath a curved articulated shaffron,
		# rather than detached plates. Original 32px plate geometry.
		var dark:=Color("53564f");var mid:=Color("76796e");var light:=Color("a3a597");var bright:=Color("c3c0ac")
		_poly(image,PackedVector2Array([Vector2(3,19),Vector2(7,15),Vector2(13,15),Vector2(16,16),Vector2(20,15),Vector2(22,18),Vector2(21,26),Vector2(17,29),Vector2(7,29),Vector2(3,26)]),dark)
		# Rump and flank panels meet a real saddle gap, with offset rims
		# and a narrow restrained glint running along the metal bend.
		_poly(image,PackedVector2Array([Vector2(4,20),Vector2(7,16),Vector2(11,16),Vector2(12,22),Vector2(10,27),Vector2(5,27)]),mid)
		_poly(image,PackedVector2Array([Vector2(4,20),Vector2(7,16),Vector2(9,16),Vector2(7,23),Vector2(5,24)]),light)
		_poly(image,PackedVector2Array([Vector2(12,18),Vector2(16,17),Vector2(20,18),Vector2(19,25),Vector2(16,27),Vector2(12,26)]),mid)
		_poly(image,PackedVector2Array([Vector2(13,18),Vector2(16,17),Vector2(18,18),Vector2(16,22),Vector2(13,22)]),light)
		# Curved stacked neck lames turn up into the hollow head plate.
		_poly(image,PackedVector2Array([Vector2(15,18),Vector2(17,10),Vector2(21,5),Vector2(25,6),Vector2(25,12),Vector2(23,18),Vector2(20,22),Vector2(17,23)]),mid)
		_poly(image,PackedVector2Array([Vector2(16,17),Vector2(18,10),Vector2(21,6),Vector2(23,6),Vector2(22,11),Vector2(19,17),Vector2(18,20)]),light)
		_poly(image,PackedVector2Array([Vector2(18,19),Vector2(21,16),Vector2(23,16),Vector2(21,20),Vector2(19,22)]),dark)
		for y in [11,14,17]:
			var x:int=21-(int(y)-11)/3
			image.set_pixel(x,y,dark);image.set_pixel(x+1,y,dark);image.set_pixel(x-1,y-1,light)
		# Tapering open-face shaffron with eye aperture and nose ridge.
		_poly(image,PackedVector2Array([Vector2(21,6),Vector2(22,3),Vector2(24,5),Vector2(26,4),Vector2(27,8),Vector2(29,10),Vector2(30,14),Vector2(27,15),Vector2(24,13),Vector2(22,11)]),mid)
		_poly(image,PackedVector2Array([Vector2(22,6),Vector2(22,4),Vector2(24,6),Vector2(26,6),Vector2(27,9),Vector2(29,11),Vector2(29,13),Vector2(26,12),Vector2(23,9)]),light)
		image.set_pixel(23,6,bright);image.set_pixel(25,7,bright)
		image.set_pixel(25,10,Color.TRANSPARENT);image.set_pixel(26,10,dark)
		image.set_pixel(27,13,dark);image.set_pixel(28,14,dark)
		# Open saddle notch, not a helmet shape. Keep its curved edges lit.
		for y in range(15,18):
			for x in range(10,15):image.set_pixel(x,y,Color.TRANSPARENT)
		image.set_pixel(9,17,light);image.set_pixel(14,18,light)
		image.set_pixel(7,26,light);image.set_pixel(17,26,light)
		# Architectural plate seams and folded underside, rather than a
		# flat horse-shaped silhouette. All highlights remain on the metal.
		var recess:=Color("41453e")
		for at:Vector2i in [Vector2i(10,19),Vector2i(10,20),Vector2i(11,21),Vector2i(11,22),Vector2i(10,23),Vector2i(10,24),Vector2i(9,25),Vector2i(10,26),Vector2i(11,27),Vector2i(12,27),Vector2i(15,23),Vector2i(16,24),Vector2i(17,24),Vector2i(18,23),Vector2i(19,22),Vector2i(20,21)]:
			if image.get_pixelv(at).a>0.:image.set_pixelv(at,recess)
		for at:Vector2i in [Vector2i(6,19),Vector2i(7,18),Vector2i(7,23),Vector2i(8,24),Vector2i(12,23),Vector2i(13,23),Vector2i(15,25),Vector2i(16,25),Vector2i(18,22),Vector2i(19,19)]:
			if image.get_pixelv(at).a>0.:image.set_pixelv(at,light)
		for at:Vector2i in [Vector2i(7,19),Vector2i(15,19),Vector2i(19,16),Vector2i(24,7)]:
			if image.get_pixelv(at).a>0.:image.set_pixelv(at,bright)
		return image
	var look:={"dye":dye,"heraldic":item=="heraldic_caparison","crest":crest}
	var record:=_record(look)
	var shape:=PackedVector2Array([Vector2(4,5),Vector2(12,3),Vector2(27,8),Vector2(28,22),Vector2(24,29),Vector2(13,26),Vector2(4,22),Vector2(2,12)])
	for y in range(3,30):
		for x in range(2,29):
			if not Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),shape):continue
			# Saddle gap cutout in the folded upper textile, broad folds
			# and a narrow hem. No detached pixels or dark outline.
			if x in range(13,19) and y in range(3,9):continue
			var u:=float(x-2)/26.;var v:=float(y-3)/26.
			var tone:=.83+.20*sin((u*4.2+v*.45)*PI)-.18*v+.09*(1.-u)
			if not Geometry2D.is_point_in_polygon(Vector2(x+.5,y+1.5),shape):tone*=.65
			image.set_pixel(x,y,pigment(look,record,u,v,tone))
	return image
