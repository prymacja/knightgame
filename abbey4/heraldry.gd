extends RefCounted

# The studio and the built-in designs share one input: a transparent heater.
# Keep the undamaged pigments separate from the weathered menu illustration.
const CAPE_FIELDS:Image=preload("res://art/heraldry/cape_fields.res")
const HOUSES := {"cross":"Ash Cross", "keep":"Blackpine", "moon":"Vigil"}
const FIELDS := {"cross":Color("913b31"), "keep":Color("315846"), "moon":Color("344461")}
const CHARGES := {"cross":Color("e2d5ad"), "keep":Color("dbad5e"), "moon":Color("d4d7c7")}
static var _cache := {}

static func resolve(id: String) -> String:
	return id if HOUSES.has(id) or _cache.has(id) else "cross"

static func design(id: String) -> Dictionary:
	id = resolve(id)
	if not _cache.has(id):
		_cache[id] = from_image(_example(id))
		_cache[id].base_field_dye=FIELDS[id]
	return _cache[id]

static func shield_icon(id:String) -> Texture2D:
	if id!="": return design(id).icon
	if not _cache.has("blank"):
		var field:=_example("cross")
		for y in field.get_height():
			for x in field.get_width():
				if field.get_pixel(x,y).a>0.: field.set_pixel(x,y,Color("52493b"))
		_cache.blank=from_image(field)
	return _cache.blank.icon

# Personal display art is the exact 128px weathered Studio export, separate
# from the small pigment-voted shield, clothing and inventory masks.
static func presentation_icon(id:String)->Texture2D:
	var record:Dictionary
	var key:=resolve(id)
	if id.is_empty():
		shield_icon("")
		record=_cache.blank
	else:
		record=design(id)
	if record.has("presentation"):return record.presentation
	if not id.is_empty() and not HOUSES.has(key):return record.icon
	record.presentation=ImageTexture.create_from_image(_legacy_presentation("" if id.is_empty() else key))
	return record.presentation

# Older preset and blank crests have no persisted high-resolution PNG.
# Repaint their original analytic house emblems directly on the native
# Studio stencil rather than enlarging the miniature shield icon.
static func _legacy_presentation(id:String)->Image:
	var pixel=preload("res://arms_pixel_art.gd")
	var stencil:Image=pixel.stencil()
	var bounds:=stencil.get_used_rect()
	var art:=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	var field:Color=FIELDS.get(id,Color("52493b"))
	var charge:Color=CHARGES.get(id,field)
	for py in range(bounds.position.y,bounds.end.y):
		for px in range(bounds.position.x,bounds.end.x):
			if stencil.get_pixel(px,py).a<.5:continue
			var x:=float(px-bounds.position.x+.5)*33./bounds.size.x-16.5
			var y:=float(py-bounds.position.y+.5)*41./bounds.size.y-.5
			var a:=absf(x)
			var mark:=false
			match id:
				"cross":
					var b:=absf(y-17.)
					var arm:=maxf(a,b)
					mark=(arm<=12.5 and minf(a,b)<=1.5+arm*arm/30.) or absf(a-10.)+absf(b-10.)<=2.5
				"keep":
					mark=y>=4.5 and y<=13.5 and a<=12.5 and (y>=9.5 or a<=2.5 or a>=6.5)
					if y>=14.5 and y<=29.5:
						mark=a<=9.5 if y>=26.5 else a<=8.5
						if (absf(a-5.)<.6 and y<=18.5) or (y>=18.5 and a<=minf(4.5,y-17.5)):mark=false
					if absf(y-14.)<.5 and a<=12.5:mark=posmod(roundi(a),4)!=2
				"moon":
					var b:=absf(y-10.)
					mark=a+b<=4.5 or (minf(a,b)<=1.5 and maxf(a,b)<=6.5)
					mark=mark or (x*x+(y-18.)*(y-18.)<=156. and x*x+(y-12.)*(y-12.)>110.)
			art.set_pixel(px,py,charge if mark else field)
	return pixel.finish_composition(art)

static func register(data: Dictionary, preview:=false) -> String:
	var encoded: String=data.get("png","")
	if encoded.is_empty() or encoded.length()>200000 or not data.get("project") is Dictionary: return ""
	var id: String="preview" if preview else "custom-"+encoded.sha256_text()
	if not preview and _cache.has(id): return id
	var source:=Image.new()
	if source.load_png_from_buffer(Marshalls.base64_to_raw(encoded))!=OK: return ""
	if source.get_size()!=Vector2i(128,128): return ""
	var original:=source.duplicate() as Image
	# New native plates carry a separate unweathered pigment image. On
	# miniature shields and cloth, vote for actual tinctures, not the
	# studio engraving grain. Older saved payloads still use their PNG.
	var pigments:String=data.get("pigment_png","")
	if not pigments.is_empty() and pigments.length()<=200000:
		var flat:=Image.new()
		if flat.load_png_from_buffer(Marshalls.base64_to_raw(pigments))==OK and flat.get_size()==Vector2i(128,128):
			source=flat
	# Subdue saturated editor tinctures while keeping light/dark contrasts.
	for y in 128:
		for x in 128:
			var c:=source.get_pixel(x,y)
			if c.a==0.: continue
			source.set_pixel(x,y,_subdued(c))
	var result:=from_image(source)
	if result.is_empty(): return ""
	result.presentation=ImageTexture.create_from_image(original)
	var split:=_divided_surcoat(data.project,source.get_used_rect())
	if not split.is_empty(): result.surcoat_split=split
	_cape_projection(result,data.project,source)
	# Reuse the starter's exact field-only predominance rule. A tied
	# design chooses one tincture deterministically for this crest, not
	# anew on every frame, pose, inventory hover or reload.
	var tie_rng:=RandomNumberGenerator.new()
	tie_rng.seed=hash(encoded)
	result.simple_surcoat_dye=starter_surcoat_color({"arms":{"project":data.project}},tie_rng,result.dye)
	var field_colors:Variant=data.project.get("colors",{})
	var base_field:=str(field_colors.get("field","")) if field_colors is Dictionary else ""
	result.base_field_dye=_subdued(Color(base_field)) if Color.html_is_valid(base_field) else result.simple_surcoat_dye
	_cache[id]=result
	return id

static func _subdued(c:Color) -> Color:
	c=c.lerp(Color(c.v,c.v*.94,c.v*.82),.19)
	c*=.86
	c.a=1.
	return c

# Only the editor's simple two-field divisions change the whole garment.
# Ordinary bands, quarters, furs, semé and advanced/legacy compositions keep
# their existing behavior. Derive this at registration, not in the save schema.
static func _divided_surcoat(project:Dictionary,shield_bounds:Rect2i) -> Dictionary:
	if project.has("advanced") and project.advanced is Dictionary and not project.advanced.is_empty(): return {}
	var pattern:=str(project.get("pattern",""))
	if pattern not in ["perpale","perfess"]: return {}
	var inks:Variant=project.get("colors",{})
	if not inks is Dictionary: return {}
	var first_text:=str(inks.get("field",""))
	var second_text:=str(inks.get("pattern",""))
	if not Color.html_is_valid(first_text) or not Color.html_is_valid(second_text): return {}
	var first:=_subdued(Color(first_text))
	var second:=_subdued(Color(second_text))
	if first==second: return {}
	if pattern=="perpale" and project.get("flipPattern",false):
		var swap:=first
		first=second
		second=swap
	var split:Dictionary={"axis":"vertical" if pattern=="perpale" else "horizontal",
		"first":first,"second":second,"cloth":null,"breast":null}
	var charge_id:=str(project.get("charge",""))
	if charge_id.is_empty(): return split
	# The shield already contains both field pigments; repainting that
	# rectangle onto a curved surcoat would cause a mismatched panel when
	# the wearer turns. Keep only the ink/charge in the cloth overlay.
	var pixels=preload("res://arms_pixel_catalog.gd")
	var pixel=preload("res://arms_pixel_art.gd")
	var catalog:Dictionary=pixels.catalog()
	for row in catalog.charges:
		if row.id!=charge_id: continue
		var cell:Image=pixels.atlas().get_region(pixel.rect(int(row.index)))
		if project.get("flipCharge",false): cell.flip_x()
		var symbol_text:=str(inks.get("charge","#e2d5ad"))
		var outline_text:=str(inks.get("outline","#251f1b"))
		var symbol:=Color(symbol_text) if Color.html_is_valid(symbol_text) else Color("e2d5ad")
		var outline:=Color(outline_text) if Color.html_is_valid(outline_text) else Color("251f1b")
		for y in cell.get_height():
			for x in cell.get_width():
				var c:=cell.get_pixel(x,y)
				if c.a<=0.: continue
				cell.set_pixel(x,y,_subdued(pixel.charge_color(c,symbol,outline,false)))
		var cropped:=cell.get_region(shield_bounds)
		split.cloth=_reduce(cropped,9,9)
		split.breast=_reduce(cropped,9,7)
		split.inventory_breast=_reduce(cropped,14,13)
		return split
	# An unknown old charge ID should never erase a saved emblem.
	return {}

# Starter cloth follows field tinctures, not the charge or the weathered
# preview. The full rectangular native region plate avoids biasing per-fess
# or other equal fields toward the wider top of the tapered heater.
static func starter_surcoat_color(profile:Dictionary,rng:RandomNumberGenerator,fallback:Color)->Color:
	var arms:Variant=profile.get("arms",{})
	var project:Variant=arms.get("project",{}) if arms is Dictionary else {}
	if not project is Dictionary or project.is_empty():
		return FIELDS.get(str(profile.get("crest","")),fallback)
	var counts:Dictionary={}
	var advanced:Variant=project.get("advanced",{})
	if advanced is Dictionary and not advanced.is_empty():
		var composer=preload("res://arms_composer.gd")
		var pixels=preload("res://arms_pixel_catalog.gd")
		var fields:Dictionary=advanced.duplicate(true)
		# Imported compositions include separate charge and ordinary layers.
		# Count just the field itself (including its internal divisions).
		fields.layers=[]
		var image:Image=composer.render(fields,pixels.catalog(),pixels.atlas())
		for y in image.get_height():
			for x in image.get_width():
				var c:=image.get_pixel(x,y)
				if c.a>.5:counts[c]=int(counts.get(c,0))+1
	else:
		var inks:Variant=project.get("colors",{})
		if not inks is Dictionary:return fallback
		var field:=Color.from_string(str(inks.get("field","#913b31")),fallback)
		var pattern:=Color.from_string(str(inks.get("pattern","#dbad5e")),field)
		var third:=Color.from_string(str(inks.get("third","#28642f")),field)
		var colors: Array[Color]=[field,third,field,pattern]
		var indices:Dictionary=CAPE_FIELDS.get_meta("index")
		var id:=str(project.get("pattern","plain"))
		# These authored vectors divide the complete field into equal halves
		# by definition; tiny plate outlines/aliasing cannot break that tie.
		if id in ["perpale","perfess","quarterly","gyronny","persaltire","paly","barry","chequy"]:
			return _subdued(field if rng.randi_range(0,1)==0 else pattern)
		if not indices.has(id):return _subdued(field)
		var i:int=indices[id]
		var origin:=Vector2i(i%16,i/16)*Vector2i(32,40)
		for y in 40:
			for x in 32:
				var region:=clampi(roundi(CAPE_FIELDS.get_pixelv(origin+Vector2i(x,y)).r*3.),0,3)
				var c:Color=colors[region]
				counts[c]=int(counts.get(c,0))+1
	if counts.is_empty():return fallback
	var largest:=0
	var candidates:Array[Color]=[]
	for c:Color in counts:
		var count:int=counts[c]
		if count>largest:
			largest=count
			candidates.clear()
		if count==largest:candidates.append(c)
	return _subdued(candidates[rng.randi_range(0,candidates.size()-1)])

static func profile_id(profile: Dictionary) -> String:
	if profile.has("arms"):
		var id:=register(profile.arms)
		if id!="": return id
	return resolve(profile.crest) if profile.get("crest","")!="" else ""

static func starter(id: String) -> Dictionary:
	var key:=id if HOUSES.has(id) else "cross"
	var field: String="#"+FIELDS[key].to_html(false)
	var ink: String="#"+CHARGES[key].to_html(false)
	var art: String={"cross":"cross-formee","keep":"tower-1","moon":"crescent-1"}[key]
	var project:={"version":2,"name":HOUSES[key],"charge":art,
		"colors":{"field":field,"charge":ink,"outline":"#251f1b"}}
	if key=="moon":
		project.advanced={"field":{"kind":"solid","colors":[field]},"layers":[
			{"type":"charges","color":ink,"art":art,"box":[4,24,92,98]},
			{"type":"charges","color":ink,"art":"mullet-of-4-points-1","box":[30,5,40,44]}]}
	return project

static func _example(id: String) -> Image:
	var image := Image.create_empty(33,41,false,Image.FORMAT_RGBA8)
	for y in 41:
		for i in 33:
			var x := i-16
			var a := absi(x)
			if y > 19 and a > roundi(16.*sqrt(1.-pow((y-19.)/21.,2.))):
				continue
			var mark := false
			match id:
				"cross":
					var b := absi(y-17)
					var arm := maxi(a,b)
					mark = arm <= 12 and mini(a,b) <= 1 + arm*arm/30
					mark = mark or absi(a-10)+absi(b-10) <= 2
				"keep":
					# Battlements, arrow slits and an open, pointed gate.
					mark = y >= 5 and y <= 13 and a <= 12 and (y >= 10 or a <= 2 or a >= 7)
					if y >= 15 and y <= 29:
						mark = a <= (9 if y >= 27 else 8)
						if (a == 5 and y <= 18) or (y >= 19 and a <= mini(4,y-18)):
							mark = false
					if y == 14 and a <= 8: mark = a%4 != 2
				"moon":
					var b := absi(y-10)
					mark = a+b <= 4 or (mini(a,b) <= 1 and maxi(a,b) <= 6)
					mark = mark or (x*x+(y-18)*(y-18) <= 156 and x*x+(y-12)*(y-12) > 110)
			image.set_pixel(i,y,CHARGES[id] if mark else FIELDS[id])
	return image

# Settlement heraldry is transient. A town entry owns at most five slots;
# new colored designs replace only those slots, never player/custom crests.
static func town_crest(slot:int,rng:RandomNumberGenerator,shape:String="",persistent_id:="")->String:
	if slot<0 or slot>=5:return ""
	var keys:=HOUSES.keys()
	if not HOUSES.has(shape):shape=str(keys[rng.randi_range(0,keys.size()-1)])
	var source:=_example(shape)
	var field_colors:Array[Color]=[Color("913b31"),Color("315846"),Color("344461"),Color("5a3f63"),Color("292a2b"),Color("65472d")]
	var charge_colors:Array[Color]=[Color("dbad5e"),Color("e2d5ad"),Color("d4d7c7")]
	var first:=field_colors[rng.randi_range(0,field_colors.size()-1)]
	field_colors.erase(first)
	var second:=field_colors[rng.randi_range(0,field_colors.size()-1)]
	var charge:=charge_colors[rng.randi_range(0,charge_colors.size()-1)]
	var division:=rng.randi_range(0,3)
	for y in source.get_height():
		for x in source.get_width():
			var c:=source.get_pixel(x,y)
			if c.a<=0.:continue
			if c.to_rgba32()==CHARGES[shape].to_rgba32():
				source.set_pixel(x,y,charge)
			else:
				var use_second:bool=(division==1 and x>=16) or (division==2 and y>=18)
				source.set_pixel(x,y,second if use_second else first)
	var id:="town-knight-%d"%slot if persistent_id.is_empty() else persistent_id
	_cache[id]=from_image(source)
	var field:=Image.create_empty(32,40,false,Image.FORMAT_RGBA8)
	for y in 40:
		for x in 32:
			field.set_pixel(x,y,second if (division==1 and x>=16) or (division==2 and y>=18) else first)
	var glyph:=source.duplicate() as Image
	for y in glyph.get_height():
		for x in glyph.get_width():
			if glyph.get_pixel(x,y).to_rgba32()!=charge.to_rgba32():glyph.set_pixel(x,y,Color.TRANSPARENT)
	_cape_record(_cache[id],field,glyph.get_region(source.get_used_rect()))
	return id


# Crop transparent export padding, then vote for actual pigments within each
# cell. Averaging the colours themselves turns narrow charges into brown fog.
static func _reduce(source: Image, w: int, h: int) -> Image:
	var result := Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var votes := {}
			var best := 0
			var winner := Color.TRANSPARENT
			for j in 5:
				for i in 5:
					var c := source.get_pixel(int((x+(i+.5)/5.)*source.get_width()/w),
						int((y+(j+.5)/5.)*source.get_height()/h))
					if c.a < .5: continue
					c.a = 1.
					var weight := 3 if i == 2 and j == 2 else 1
					votes[c] = votes.get(c,0)+weight
					if votes[c] > best:
						best = votes[c]
						winner = c
			if best > 0: result.set_pixel(x,y,winner)
	return result

static func from_image(source: Image) -> Dictionary:
	if source == null or source.is_empty(): return {}
	var bounds := source.get_used_rect()
	if bounds.size.x < 7 or bounds.size.y < 9: return {}
	var cropped:=source.get_region(bounds)
	var field := _reduce(cropped,33,41)
	# Sample inside the rim. A large central charge can occupy more pixels
	# than the field itself, especially on a small shield.
	var dye := Color.TRANSPARENT
	var samples := {}
	var best := 0
	for y in range(2,25):
		for x in range(2,31):
			if y>3 and x>3 and x<29: continue
			var pigment := field.get_pixel(x,y)
			if pigment.a==0.: continue
			samples[pigment]=samples.get(pigment,0)+1
			if samples[pigment]>best:
				best=samples[pigment]
				dye=pigment
	if best==0: return {}
	var icon := field.duplicate() as Image
	for y in 41:
		for x in 33:
			var c := field.get_pixel(x,y)
			if c.a == 0.: continue
			var edge := false
			var relief := 0.
			for d in [Vector2i.UP,Vector2i.LEFT,Vector2i.DOWN,Vector2i.RIGHT]:
				var p := Vector2i(x,y)+Vector2i(d)
				if not Rect2i(0,0,33,41).has_point(p) or field.get_pixelv(p).a == 0.:
					edge = true
				elif field.get_pixelv(p) != c:
					relief += .12 if d.x+d.y < 0 else -.14
			var wear := posmod(x*73+y*37+x*y*11,97)
			var light := .94 if x < 15 else .75
			if (x+y)%2 == 0 and x >= 9 and x <= 20: light = .85
			if wear < 8: light -= .23
			if edge:
				c = Color("ac8756") if (x < 15 or y == 0) and wear > 15 else Color("624936")
			else:
				c *= light+relief
				c.a = 1.
			icon.set_pixel(x,y,c)
	var record:={"dye":dye, "icon":ImageTexture.create_from_image(icon), "shield":_reduce(cropped,9,13),
		"cloth":_reduce(cropped,9,9), "breast":_reduce(cropped,9,7),
		"inventory_shield":_reduce(cropped,22,25), "inventory_breast":_reduce(cropped,14,13), "cape":_reduce(cropped,13,16), "inventory_cape":_reduce(cropped,19,23)}
	# Legacy/emblem crests: identify the solid field, keeping charge pixels
	# transparent elsewhere rather than stamping a differently shaped field.
	var field_rect:=Image.create_empty(32,40,false,Image.FORMAT_RGBA8)
	field_rect.fill(dye)
	var glyph:=cropped.duplicate() as Image
	for y in glyph.get_height():
		for x in glyph.get_width():
			if glyph.get_pixel(x,y)==dye:glyph.set_pixel(x,y,Color.TRANSPARENT)
	_cape_record(record,field_rect,glyph)
	return record

static func _cape_record(record:Dictionary,field:Image,glyph:Image)->void:
	record.cape_field=field
	record.cape=_reduce(glyph,13,16)
	record.inventory_cape=_reduce(glyph,19,23)
	# Both garments consume the same rectangular design plane. Native
	# charge-only reductions remain separate from this background.
	record.surcoat_field=field
	record.surcoat_charge_front=_reduce(glyph,9,7)
	record.surcoat_charge_back=_reduce(glyph,9,9)
	record.inventory_surcoat_charge=_reduce(glyph,14,13)
	# Built-ins and procedural Town arms have no editor project; count
	# their actual field pigments, never the charge's painted area.
	var counts:Dictionary={}
	var best:=0
	var dominant:Array[Color]=[]
	for y in field.get_height():
		for x in field.get_width():
			var c:=field.get_pixel(x,y)
			if c.a>.5:counts[c]=int(counts.get(c,0))+1
	for c:Color in counts:
		var count:int=counts[c]
		if count>best:best=count;dominant.clear()
		if count==best:dominant.append(c)
	record.simple_surcoat_dye=record.dye if dominant.is_empty() else dominant[posmod(hash(field.get_data()),dominant.size())]

static func _cape_projection(record:Dictionary,project:Dictionary,source:Image)->void:
	var pixel=preload("res://arms_pixel_art.gd")
	var pixels=preload("res://arms_pixel_catalog.gd")
	var catalog:Dictionary=pixels.catalog()
	var advanced:Variant=project.get("advanced",{})
	if advanced is Dictionary and not advanced.is_empty():
		var composer=preload("res://arms_composer.gd")
		var field_design:Dictionary=advanced.duplicate(true)
		var layers:Array=field_design.get("layers",[])
		field_design.layers=layers.filter(func(layer):return layer.get("type","")=="ordinary")
		var full:Image=composer.render(advanced,catalog,pixels.atlas())
		var background:Image=composer.render(field_design,catalog,pixels.atlas())
		var glyph:=Image.create_empty(full.get_width(),full.get_height(),false,Image.FORMAT_RGBA8)
		for y in full.get_height():
			for x in full.get_width():
				var c:=full.get_pixel(x,y)
				var base:=background.get_pixel(x,y)
				if c.a>.5 and c!=base:glyph.set_pixel(x,y,_subdued(c))
				if base.a>.5:background.set_pixel(x,y,_subdued(base))
		_cape_record(record,_reduce(background,32,40),glyph)
		return
	var id:=str(project.get("pattern","plain"))
	var indices:Dictionary=CAPE_FIELDS.get_meta("index")
	if not indices.has(id):return
	var i:int=indices[id]
	var inks:Dictionary=project.get("colors",{})
	var colors:Array[Color]=[Color(inks.get("field","#913b31")),Color(inks.get("third","#28642f")),Color(inks.get("field","#913b31")),Color(inks.get("pattern","#dbad5e"))]
	var field:=Image.create_empty(32,40,false,Image.FORMAT_RGBA8)
	var cell:=Vector2i(i%16,i/16)*Vector2i(32,40)
	for y in 40:
		for x in 32:
			var region:=clampi(roundi(CAPE_FIELDS.get_pixelv(cell+Vector2i(31-x if project.get("flipPattern",false) else x,y)).r*3.),0,3)
			field.set_pixel(x,y,_subdued(colors[region]))
	var glyph:=Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
	for row in catalog.charges:
		if row.id!=str(project.get("charge","")):continue
		glyph=pixels.atlas().get_region(pixel.rect(int(row.index)))
		if project.get("flipCharge",false):glyph.flip_x()
		var symbol:=Color(inks.get("charge","#e2d5ad"))
		var outline:=Color(inks.get("outline","#251f1b"))
		for y in 128:
			for x in 128:
				var c:=glyph.get_pixel(x,y)
				if c.a>.5:glyph.set_pixel(x,y,_subdued(pixel.charge_color(c,symbol,outline,false)))
		break
	_cape_record(record,field,glyph.get_region(source.get_used_rect()))