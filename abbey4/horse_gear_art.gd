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
	var falling:=page=="horse_fall"
	var cloth_crop:=Rect2i(Vector2i.ZERO,CELL) if falling else CLOTH_CROP
	var armor_crop:=Rect2i(Vector2i.ZERO,CELL) if falling else ARMOR_CROP
	var prefix:="fall_" if falling else ""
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
			var cell:=_map(prefix+"cloth").get_region(Rect2i(Vector2i(heading*cloth_crop.size.x,row*cloth_crop.size.y),cloth_crop.size))
			var bounds:=cell.get_used_rect()
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):
					var p:=cell.get_pixel(x,y)
					if p.a<=0.:continue
					var at:=Vector2i(x,y)+cloth_crop.position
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
			var cell:=_map(prefix+("armor_over_cloth" if look.cloth else "armor")).get_region(Rect2i(Vector2i(heading*armor_crop.size.x,row*armor_crop.size.y),armor_crop.size))
			var bounds:=cell.get_used_rect()
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):
					var p:=cell.get_pixel(x,y)
					if p.a<=0.:continue
					var at:=Vector2i(x,y)+armor_crop.position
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
	result.shadow_sheet=_shadow(prefix+("both" if look.cloth and look.armor else "cloth" if look.cloth else "armor"))
	result.shadow_region=Rect2(Vector2(heading*CELL.x,row*CELL.y),Vector2(CELL))
	return result

## Native 32px item icons: folded tack cloth versus blackened forged barding.
## Hand-authored steel texels: segmented neck lames, recessed eye, open saddle
## notch, rounded overlapping flank plates and a restrained hammer-pitted
## surface. Highlights occupy raised upper-left planes, not a uniform rim.
const BARDING_ICON_ROWS:=[
	"................................",
	"................................",
	"................................",
	"....................b...b.......",
	"....................bbbbe.......",
	"....................bdeffb......",
	"...................bbdeged......",
	"...................bbbeeefb.....",
	"..................bfdecdeef.....",
	"..................fdcbbaaefb....",
	".................eeddbbbdaeeb...",
	".................baeeeebccdeb...",
	"......bbbb......bdcaaaaabcrddb..",
	".....bfffcb.....bedddbbbbbccdb..",
	"....bfeeeecbb...baefeebabbbccb..",
	"...bfgeedcccb...ddaaaaacb.bbbb..",
	"...befecdccab..beddcccccbb......",
	"..beeedccecab..bdefeerabcb......",
	"..beeecccccabb.badecaacbcb......",
	"..beeecccccdbbbbbaaacecbb.......",
	"..bcerccccdddcebbcccdcbcb.......",
	"..baecccbddedcdefecccbbcb.......",
	"...bddddddeedcdcbccbbbcba.......",
	"...bdeeeeeefdddddbbbccca........",
	"...bdefeecbeddbbbbbccdba........",
	"...bddeededbbaccccccbaa.........",
	"....bberdbbdabccccraabb.........",
	".....bbbbddabbbaaaabb...........",
	"......bdbbbbb..bbbb.............",
	"................................",
	"................................",
	"................................",
]
const BARDING_ICON_PIGMENTS:={
	"a":"202927","b":"303c39","c":"414d49","d":"52615b",
	"e":"62736b","f":"7e8e82","g":"9aa396","r":"514c3f",
}

static func icon_image(item:String,dye:Color=DEFAULT_DYE,crest:String="")->Image:
	var image:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	if item=="horse_armor":
		for y in range(32):
			for x in range(32):
				var glyph:String=BARDING_ICON_ROWS[y][x]
				if glyph!=".":image.set_pixel(x,y,Color(BARDING_ICON_PIGMENTS[glyph]))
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
