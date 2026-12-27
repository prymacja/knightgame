extends RefCounted

## Native 32x32 inventory illustrations. Atlas order is stable, matching
## asset_sources/item_icons/bake.py and art/item_icons/manifest.json.
## Heraldic equipment projects native crest samples onto inventory silhouettes.
## The inventory cells already use nearest filtering and integer magnification.
const NATIVE_SIZE := 32
const COLUMNS := 8
const ATLAS: Texture2D = preload("res://art/item_icons/items.png")
const IDS := [
	"sword","greatsword","spear","mace","shield","wooden_shield","buckler","torch",
	"lantern","helmet","reinforced_helm","nasal","cap","coif","chestplate","reinforced_cuirass",
	"tunic","gambeson","mail","surcoat","copper_ring","food","fuel","potion",
	"toadstool","chanterelle","brown_mushroom","yarrow","chamomile","sage","incense","grimoire",
	"sealed_scroll","bandage","water_bottle","blood_bottle","ointment","ceramic_bowl","diamond","amethyst",
	"ruby","emerald","amber","raw_meat","cooked_meat","gold",
	"agate","bezoar","chalazia","coral","emery","eumetis","fire_stones","haematite",
	"heliotrope","jasper","nusae","onyx","pontica","pyrites","sapphire","sarcophagus",
	"sard","sardonyx","sideritis","thirsitis","topaz","turquoise",
]
# "fuel" is the existing legacy oil save key; both label paths use one oil art.
const ALIASES := {"oil":"fuel","rations":"food","plain_shield":"shield","plain_wooden_shield":"wooden_shield","plain_surcoat":"surcoat","simple_surcoat":"surcoat"}
const Heraldry = preload("res://heraldry.gd")
const Garments = preload("res://garment_art.gd")
const RoundShield = preload("res://round_shield_art.gd")
const JewelryArt=preload("res://jewelry_art.gd")
const HerbArt=preload("res://herb_art.gd")
const WeaponArt=preload("res://pole_weapon_art.gd")
const ClericalArt=preload("res://clerical_hand_art.gd")
var icons: Dictionary = {}

var crest := ""
var cloth := Color("68735b")
var padding_color:=Color("b8a37e")
var surcoat_color:=cloth
var habit_color:="brown"
var hood_color:=Color("625040")
const HorseGearArt=preload("res://horse_gear_art.gd")
const CapeArt=preload("res://cape_art.gd")
const CloakArt=preload("res://cloak_art.gd")
const SurcoatArt=preload("res://surcoat_art.gd")
const Dyes=preload("res://item_dyes.gd")
const Bascinet=preload("res://bascinet_art.gd")
const DecorativeHat=preload("res://decorative_hat_art.gd")
var cape_color:=CapeArt.DEFAULT_DYE
var cloak_color:=Color("625040")
var horse_caparison_color:=HorseGearArt.DEFAULT_DYE
var decorative_hat_color:=DecorativeHat.DEFAULT_DYE
var bascinet_finish:=Bascinet.DEFAULT_FINISH
var configured := false
var dynamic_icons: Dictionary = {}
var design_key := 0

func configure(style: Dictionary) -> void:
	var next_crest := str(style.get("crest",""))
	if Heraldry.resolve(next_crest)!=next_crest: next_crest=""
	var next_cloth: Color = style.get("cloth",Color("68735b"))
	var next_padding:Color=style.get("padding",Color("b8a37e"))
	var next_surcoat:Color=style.get("surcoat_color",next_cloth)
	var next_habit:=Garments.habit_color("habit",style.get("habit_color","brown"))
	var next_hood: Color=style.get("hood_color",Color("625040"))
	var next_cape:Color=style.get("cape_color",CapeArt.DEFAULT_DYE)
	var next_cloak:Color=style.get("cloak_color",Color("625040"))
	var next_horse:Color=style.get("horse_caparison_color",HorseGearArt.DEFAULT_DYE)
	var next_hat:Color=style.get("decorative_hat_color",DecorativeHat.DEFAULT_DYE)
	var next_finish:Color=Bascinet.selected_finish(style)
	var next_key := 0
	if not next_crest.is_empty():
		var record:=Heraldry.design(next_crest)
		next_key = hash([record.inventory_shield.get_data(),record.inventory_cape.get_data(),record.cape_field.get_data(),record.inventory_surcoat_charge.get_data(),record.simple_surcoat_dye,record.get("base_field_dye",record.simple_surcoat_dye)])
	if next_crest!=crest or next_cloth!=cloth or next_padding!=padding_color or next_surcoat!=surcoat_color or next_hood!=hood_color or next_cape!=cape_color or next_cloak!=cloak_color or next_horse!=horse_caparison_color or next_hat!=decorative_hat_color or next_finish!=bascinet_finish or next_habit!=habit_color or next_key!=design_key or not configured:
		dynamic_icons.clear()
	crest=next_crest
	cloth=next_cloth
	padding_color=next_padding
	surcoat_color=next_surcoat
	hood_color=next_hood
	cape_color=next_cape
	cloak_color=next_cloak
	horse_caparison_color=next_horse
	decorative_hat_color=next_hat
	bascinet_finish=next_finish
	habit_color=next_habit
	design_key=next_key
	configured=true

# Equip/spawner variants use their own physical dye without mutating the
# shared catalogue style. Preserve the native garment silhouettes and trim.
func icon_variant(item:String,value:Variant,lantern_lit:=true)->Texture2D:
	if not Dyes.valid(item,value):return icon(item,lantern_lit)
	if item in ["tunic","gambeson"]:
		if value==Dyes.default_value(item):return _atlas_icon(item)
	else:
		var active={"fine_tunic":cloth,"hood_up":hood_color,"hood_down":hood_color,"cloak_down":cloak_color,"cloak_up":cloak_color,"cape":cape_color,"horse_caparison":horse_caparison_color,"habit":habit_color,"plain_surcoat":surcoat_color}
		if active.get(item)==value or (item in DecorativeHat.DYEABLE and value==decorative_hat_color) or (item in Bascinet.IDS and value==bascinet_finish):return icon(item,lantern_lit)
	var key:="dye:"+item+":"+str(value)
	if dynamic_icons.has(key):return dynamic_icons[key]
	var result:Texture2D
	match item:
		"tunic","gambeson":
			var source:AtlasTexture=_atlas_icon(item)
			var art:Image=source.atlas.get_image().get_region(Rect2i(source.region))
			var fabric:Array=["0d160f","202d1f","394d32","667b4c","95a373","c3ca99"] if item=="tunic" else ["19160d","3e3421","6a5434","988053","c0a36e","e8c995"]
			var reference:=Color("68735b") if item=="tunic" else Color("b8a37e")
			var tones:Array=fabric
			var pigment:Color=preload("res://natural_cloth.gd").finish(value) if item=="tunic" else value
			for y in art.get_height():
				for x in art.get_width():
					var pixel:=art.get_pixel(x,y)
					if pixel.a<=0. or not pixel.to_html(false) in tones:continue
					var col:Color=pigment*clampf(pixel.get_luminance()/reference.get_luminance(),.12,1.5)
					col.a=pixel.a
					art.set_pixel(x,y,col)
			result=ImageTexture.create_from_image(art)
		"fine_tunic":result=ImageTexture.create_from_image(preload("res://fine_cloth_art.gd").icon_image(value))
		"hood_up","hood_down":result=ImageTexture.create_from_image(Garments.hood_icon(value,false))
		"cloak_up","cloak_down":result=ImageTexture.create_from_image(CloakArt.icon_image(value,item=="cloak_up"))
		"cape":result=ImageTexture.create_from_image(CapeArt.icon_image(value,""))
		"horse_caparison":result=ImageTexture.create_from_image(HorseGearArt.icon_image(item,value,crest))
		"habit":result=ImageTexture.create_from_image(Garments.icon_image("habit_"+str(value)))
		"plain_surcoat":result=_heraldic_icon(item,value)
		_:
			if item in Bascinet.IDS:result=ImageTexture.create_from_image(Bascinet.icon_image(item,crest,value))
			elif item in DecorativeHat.DYEABLE:result=ImageTexture.create_from_image(DecorativeHat.icon_image(item,value))
			else:return icon(item,lantern_lit)
	dynamic_icons[key]=result
	return result

func icon(item: String,lantern_lit:=true) -> Texture2D:
	if item=="rocket":
		if not icons.has(item):icons[item]=ImageTexture.create_from_image(preload("res://rocket_art.gd").icon_image())
		return icons[item]
	if item=="lute":
		if not icons.has(item):icons[item]=ImageTexture.create_from_image(preload("res://lute_art.gd").icon_image())
		return icons[item]
	if item.is_empty(): return null
	if item in Bascinet.IDS:
		if not dynamic_icons.has(item):dynamic_icons[item]=ImageTexture.create_from_image(Bascinet.icon_image(item,crest,bascinet_finish))
		return dynamic_icons[item]
	if item in DecorativeHat.IDS:
		if not dynamic_icons.has(item):dynamic_icons[item]=ImageTexture.create_from_image(DecorativeHat.icon_image(item,decorative_hat_color))
		return dynamic_icons[item]
	if item=="tunic" or (configured and item=="gambeson"):return icon_variant(item,cloth if item=="tunic" else padding_color)
	if item in HorseGearArt.ITEMS:
		if not dynamic_icons.has(item):dynamic_icons[item]=ImageTexture.create_from_image(HorseGearArt.icon_image(item,horse_caparison_color,crest))
		return dynamic_icons[item]
	if item in ClericalArt.ITEMS:
		if not icons.has(item):icons[item]=ImageTexture.create_from_image(ClericalArt.icon_image(item))
		return icons[item]
	if item=="fine_tunic":
		if not dynamic_icons.has(item):dynamic_icons[item]=ImageTexture.create_from_image(preload("res://fine_cloth_art.gd").icon_image(cloth))
		return dynamic_icons[item]
	if item=="beekeeper_hat":
		if not icons.has(item):icons[item]=ImageTexture.create_from_image(preload("res://beekeeper_art.gd").icon_image())
		return icons[item]
	if item in ["honeycomb","key"]:
		if not icons.has(item):icons[item]=load("res://art/item_icons/"+item+".png")
		return icons[item]
	if item in ["cloak_up","cloak_down"]:
		if not dynamic_icons.has(item):
			var image:Image=CloakArt.icon_image(cloak_color,item=="cloak_up")
			dynamic_icons[item]=ImageTexture.create_from_image(image)
		return dynamic_icons[item]
	if item in CapeArt.ITEMS:
		if not dynamic_icons.has(item):dynamic_icons[item]=ImageTexture.create_from_image(CapeArt.icon_image(cape_color,crest if item=="heraldic_cape" else ""))
		return dynamic_icons[item]
	if item in ["gunpowder","bomb","holy_hand_grenade"]:
		if not icons.has(item):icons[item]=ImageTexture.create_from_image(preload("res://throwable_art.gd").icon_image(item))
		return icons[item]
	if item=="poison_flask":
		if not icons.has(item):icons[item]=ImageTexture.create_from_image(_poison_flask())
		return icons[item]
	if item=="flame_flask":
		if not icons.has(item):icons[item]=ImageTexture.create_from_image(_flame_flask())
		return icons[item]
	if item in ["halberd","battle_axe"]:
		if not icons.has(item):icons[item]=ImageTexture.create_from_image(WeaponArt.icon_image(item))
		return icons[item]
	if JewelryArt.index_of(item)>=0:
		if not icons.has(item):icons[item]=JewelryArt.icon(item)
		return icons[item]
	if HerbArt.index_of(item)>=0:
		if not icons.has(item):icons[item]=HerbArt.icon(item)
		return icons[item]
	if item=="lantern" and not lantern_lit:
		if not icons.has("lantern_unlit"): icons["lantern_unlit"]=_unlit_lantern_icon()
		return icons["lantern_unlit"]
	if item=="round_wooden_shield":
		if not icons.has(item): icons[item]=ImageTexture.create_from_image(RoundShield.icon_image())
		return icons[item]
	if item in ["hood_up","hood_down"]:
		# One physical cowl; inventory art is always its raised silhouette.
		if not dynamic_icons.has("hood_up"):
			dynamic_icons["hood_up"]=ImageTexture.create_from_image(Garments.hood_icon(hood_color,false))
		return dynamic_icons["hood_up"]
	if item=="habit":
		var key:="habit_"+habit_color
		if not icons.has(key):icons[key]=ImageTexture.create_from_image(Garments.icon_image(key))
		return icons[key]
	if Garments.special(item) or item=="mitre":
		if not icons.has(item): icons[item]=ImageTexture.create_from_image(Garments.icon_image(item))
		return icons[item]
	var heraldic_shield := item in ["shield","wooden_shield"] and configured and not crest.is_empty()
	var coat := item in [SurcoatArt.PLAIN,SurcoatArt.SIMPLE] or (item==SurcoatArt.DETAILED and configured)
	if heraldic_shield or coat:
		if not dynamic_icons.has(item):
			dynamic_icons[item]=_heraldic_icon(item)
		return dynamic_icons[item]
	return _atlas_icon(item)

# Retain every authored frame/iron/handle pixel. The two glass panes
# lose the interior flame and emission, not their metal struts or outline.
func _unlit_lantern_icon()->ImageTexture:
	var texture:AtlasTexture=_atlas_icon("lantern")
	var image:=texture.atlas.get_image().get_region(Rect2i(texture.region))
	for y in range(13,25):
		for x in range(10,22):
			# The native bars are at x=9,16,22, and their dark right rims.
			if x in [10,16,17,21]: continue
			var c:=image.get_pixel(x,y)
			if c.a<=0.: continue
			image.set_pixel(x,y,Color("36332b") if (x+y)%5!=0 else Color("4a4435"))
	return ImageTexture.create_from_image(image)

func _heraldic_icon(item: String,dye:Variant=null) -> ImageTexture:
	var texture: AtlasTexture = _atlas_icon(item)
	var original := texture.atlas.get_image().get_region(Rect2i(texture.region))
	var result := original.duplicate() as Image
	var heraldic := item!="plain_surcoat" and not crest.is_empty()
	var design := Heraldry.design(crest) if heraldic else {}
	var coat := item in SurcoatArt.ITEMS
	var used:=original.get_used_rect()
	for y in NATIVE_SIZE:
		var left := NATIVE_SIZE
		var right := -1
		for x in NATIVE_SIZE:
			if original.get_pixel(x,y).a>0.:
				left=mini(left,x)
				right=maxi(right,x)
		for x in range(left,right+1):
			var base := original.get_pixel(x,y)
			if base.a<=0.: continue
			var pigment := cloth
			var shade := 1.
			if coat:
				# Keep garment folds at native resolution, recolor only cloth.
				pigment=design.get("dye",surcoat_color if dye==null else dye)
				if item==SurcoatArt.SIMPLE:pigment=design.get("simple_surcoat_dye",pigment)
				elif item==SurcoatArt.DETAILED and not design.is_empty():
					var u:float=(float(x-left)+.5)/maxf(1.,right-left+1.)
					var v:float=(float(y-used.position.y)+.5)/maxf(1.,used.size.y)
					pigment=SurcoatArt.field_color(design,pigment,u,v)
					if x>=9 and x<23 and y>=7 and y<20:
						var plate:Image=design.get("inventory_surcoat_charge")
						if plate!=null:
							var sample:=plate.get_pixel(x-9,y-7)
							if sample.a>0.:pigment=sample
				shade=clampf(base.v/(.72 if x<16 else .57),.22,1.30)
			else:
				# Both heater plates retain the original wood/iron rim.
				if x<left+2 or x>right-2 or y<6 or y>28: continue
				var inside:=true
				for dy in [-1,0,1]:
					for dx in [-1,0,1]:
						if not Rect2i(Vector2i.ZERO,original.get_size()).has_point(Vector2i(x+dx,y+dy)) or original.get_pixel(x+dx,y+dy).a<=0.:inside=false
				if not inside:continue
				var plate: Image = design.inventory_shield
				pigment=plate.get_pixel(clampi(x-5,0,21),clampi(y-5,0,24))
				if pigment.a<=0.: pigment=design.dye
				shade=(.99 if x<15 else .81)+clampf(base.v-.42,-.22,.16)
			var wear := posmod(x*73+y*37+x*y*11,97)
			if wear<7: shade*=.80
			var colored := pigment*shade
			colored.a=base.a
			result.set_pixel(x,y,colored)
	return ImageTexture.create_from_image(result)

func _atlas_icon(item: String) -> Texture2D:
	var canonical: String = ALIASES.get(item,item)
	if icons.has(canonical): return icons[canonical]
	var index := IDS.find(canonical)
	if index < 0: return null
	var texture := AtlasTexture.new()
	texture.atlas = ATLAS
	texture.region = Rect2(index%COLUMNS*NATIVE_SIZE,index/COLUMNS*NATIVE_SIZE,NATIVE_SIZE,NATIVE_SIZE)
	texture.filter_clip = true
	icons[canonical] = texture
	return texture

# A distinct 32-native-texel crafted flask, preserving the original oil
# bottle's glass geometry and upper-left lighting. A folded cloth fuse
# replaces the stopper; no flame is drawn on the stored (unlit) item.
func _flame_flask()->Image:
	var index:=IDS.find("fuel")
	var image:=ATLAS.get_image().get_region(Rect2i(Vector2i(index%COLUMNS,index/COLUMNS)*NATIVE_SIZE,Vector2i(NATIVE_SIZE,NATIVE_SIZE)))
	for y in range(12,30):
		for x in image.get_width():
			var pixel:=image.get_pixel(x,y)
			if pixel.a>.5 and pixel.r>pixel.g*1.08 and pixel.g>pixel.b*1.15:
				# Retain the oil's material ramp but shift toward amber/rust.
				image.set_pixel(x,y,Color(pixel.r,minf(pixel.g*.76,pixel.r),pixel.b*.70,pixel.a))
	# Cloth wrapped around and hanging along the bottle neck. All clusters
	# remain connected to the existing glass; no free-floating sparks.
	var cloth:=[Color("564936"),Color("8c8063"),Color("b0a081"),Color("d2c19a")]
	for y:int in range(1,7):
		for x:int in range(10,22):
			if y<4 and (x<11 or x>19):continue
			if y==1 and x>16:continue
			var rank:=clampi(2-int((x-12)/4)+int(y<3),0,3)
			image.set_pixel(x,y,cloth[rank])
	for y:int in range(6,11):
		var edge:=21+(y-6)/2
		for x:int in range(19,edge+1):
			image.set_pixel(x,y,cloth[1 if x==edge else 2])
	return image

# Keep the existing native glass and cork silhouette. Only the four blue
# liquid/refraction ramps become shaded olive-green poison.
func _poison_flask()->Image:
	var index:=IDS.find("water_bottle")
	var image:=ATLAS.get_image().get_region(Rect2i(Vector2i(index%COLUMNS,index/COLUMNS)*NATIVE_SIZE,Vector2i(NATIVE_SIZE,NATIVE_SIZE)))
	for y in image.get_height():
		for x in image.get_width():
			var pixel:=image.get_pixel(x,y)
			if pixel.a>.5 and pixel.b>pixel.g*1.005 and pixel.g>pixel.r*1.1:
				image.set_pixel(x,y,Color(pixel.r*.95,minf(1.,pixel.g*1.12),pixel.b*.52,pixel.a))
	return image
