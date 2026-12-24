extends RefCounted
## A detached editor for the exact native enemy sheets used by Painting.
## Integer atlas cells, direction stride and per-frame ground pivots are
## retained. Palette controls never replace the production atlas or relief.
const ENEMIES:={
	"penitent":{"label":"Grinning Penitent","sheet":"penitent_turn","speed":78.,"attack":"Strike","attack_time":.77,"palette":{"Flesh":"a29a68","Horns and claws":"af6434","Scales":"597765"}},
	"cantor":{"label":"Cantor","sheet":"cantor_turn","speed":68.,"attack":"Chant","attack_time":1.12,"palette":{"Bone":"bcb08a","Vestments":"822d43","Gold":"a4873c"}},
	"dragon":{"label":"Amphisbaena","sheet":"amphisbaena","speed":65.,"attack":"Bite","attack_time":.955,"palette":{"Scales":"587c62","Horns and talons":"bda363","Wing membranes":"75743a"}},
	"drake":{"label":"Drake","sheet":"drake_turn","speed":56.,"attack":"Strike","attack_time":1.26,"palette":{"Scales":"65735c","Horns and talons":"e6d39a","Wing membranes":"913128","Eyes":"ff6419","Underside":"b69560"}},
	"small_demon":{"label":"Small Demon","sheet":"small_demon_turn","speed":83.,"attack":"Strike","attack_time":.64,"palette":{}},
	"warden":{"label":"Warden","sheet":"warden_turn","speed":72.,"attack":"Cut","attack_time":.58,"palette":{"Steel":"93958b","Gold":"a9954b","Cloth":"77392c","Leather":"565343"}},
	"skeleton":{"label":"Skeleton Warrior","sheet":"skeleton_turn","speed":72.,"attack":"Strike","attack_time":1.17,"palette":{"Bone":"c8b68c","Wood":"82603e","Steel":"9ca09c"}},
}
const PALETTE_FILE:="user://studio-enemy-palettes.cfg"
const ORDER:=["Idle","Walk","Run","Strike","Bite","Chant","Cut","Return","Guard","Step","Recoil","Fall","Reanimate"]
var look:Dictionary={"entity":"penitent","palette":{}}
var last:Array=[]
var clips:Dictionary={}
var sheet:Image
var relief:Image
var material_ids:Image
var region:=Rect2i()
var anchor:=Vector2.ZERO
var native_pixels:Image
var native_material:Image
var loaded:=""
var extent:=Rect2i()
var atlas:Resource
var stride:=8

static func ids()->Array:
	var result:=[]
	for id in ENEMIES:
		if ResourceLoader.exists("res://art/"+str(ENEMIES[id].sheet)+".tres"):result.append(id)
	return result

static func default_palette(id:String)->Dictionary:
	return ENEMIES[id].palette.duplicate(true) if ENEMIES.has(id) else {}

static func presets(id:String)->Dictionary:
	var file:=ConfigFile.new()
	if file.load(PALETTE_FILE)!=OK or not file.has_section(id):return {}
	var result:Dictionary={}
	for name in file.get_section_keys(id):
		var value:Variant=file.get_value(id,name,{})
		if value is Dictionary:result[name]=value
	return result

static func save_palette(id:String,raw_name:String,palette:Dictionary)->bool:
	var name:=raw_name.strip_edges()
	if name.is_empty() or name.length()>64 or not ENEMIES.has(id) or name.contains("=") or name.contains("\n") or name.contains("\r") or name.contains("[") or name.contains("]"):return false
	var file:=ConfigFile.new()
	var error:=file.load(PALETTE_FILE)
	if error!=OK and error!=ERR_FILE_NOT_FOUND:return false
	var clean:=default_palette(id)
	for key in clean:
		var c:=Color.from_string(str(palette.get(key,clean[key])),Color(clean[key]))
		clean[key]=c.to_html(false)
	file.set_value(id,name,clean)
	return file.save(PALETTE_FILE)==OK

func select_entity(id:String)->void:
	look={"entity":id,"palette":default_palette(id)}
	last=[]
	_prepare()

func _prepare()->void:
	var id:String=look.entity
	if loaded==id:return
	loaded=id
	var path:="res://art/"+str(ENEMIES[id].sheet)
	atlas=load(path+".tres")
	var pigment:Texture2D=load(path+".png")
	var spec:Texture2D=load(path+"_spec.png")
	sheet=pigment.get_image()
	relief=spec.get_image()
	if sheet.is_compressed():sheet.decompress()
	if relief.is_compressed():relief.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	relief.convert(Image.FORMAT_RGBA8)
	material_ids=null
	if ResourceLoader.exists(path+"_palette.png"):
		var tags:Texture2D=load(path+"_palette.png")
		material_ids=tags.get_image()
		if material_ids.is_compressed():material_ids.decompress()
		material_ids.convert(Image.FORMAT_RGBA8)
		if material_ids.get_size()!=sheet.get_size():material_ids=null
	stride=int(atlas.get_meta("directions",16))
	clips={}
	var spans:Dictionary=atlas.get_meta("clips")
	for clip in ORDER:
		if spans.has(clip):clips[clip]=int(spans[clip].y)
	for clip in spans:
		if not clips.has(clip):clips[clip]=int(spans[clip].y)
	var cells:Array=atlas.get_meta("cells")
	var pivots:PackedVector2Array=atlas.get_meta("anchors")
	extent=Rect2i()
	for i in cells.size():
		var box:=Rect2i(-Vector2i(pivots[i]),Vector2i(cells[i].size))
		extent=extent.merge(box) if extent.has_area() else box

func motions()->Dictionary:
	_prepare()
	return clips

func action()->String:return str(ENEMIES[look.entity].attack)
func action_time()->float:return float(ENEMIES[look.entity].attack_time)
func speed()->float:return float(ENEMIES[look.entity].speed)

func fps(clip:String)->float:
	var id:String=look.entity
	var count:float=clips.get(clip,1)
	if clip==action():return count/action_time()
	if clip=="Idle":return count/(2.5 if id=="dragon" else 1.78 if id in ["cantor","penitent"] else 1.6)
	if clip=="Walk":return count/1.05
	if clip=="Guard":return count/.52
	if clip=="Reanimate":return count/1.4
	if clip=="Recoil":return count/.38
	if clip=="Fall":return count/.55
	return maxf(1.,count/.50)

# Pigment-group masks are authored from the baked garment/scale ramps for
# legacy atlases without material IDs. Dark inks and highlights retain
# their original luminance; the physical Drake has actual geometry IDs.
static func pigment_group(id:String,c:Color)->String:
	if c.a<.01:return ""
	var rg:=c.r-c.g
	var gb:=c.g-c.b
	match id:
		"penitent":
			if rg>.075 and c.r>c.g*1.22:return "Horns and claws"
			if c.g>c.r*1.09 and c.g>c.b*1.05:return "Scales"
			return "Flesh"
		"cantor":
			if rg>.045 and c.b>c.g*1.10:return "Vestments"
			if rg>.022 and gb>.08 and c.r>c.b*1.7:return "Gold"
			return "Bone" if c.v>.24 else "Vestments"
		"dragon":
			if c.g>c.r*1.07 and c.g>c.b:return "Scales"
			if c.r>c.g*1.04 and c.g>c.b*1.32 and c.v>.43:return "Horns and talons"
			return "Wing membranes"
		"warden":
			if rg>.055 and c.r>c.g*1.32:return "Cloth"
			if c.r>c.b*1.35 and c.g>c.b*1.22 and c.v>.32:return "Gold"
			return "Steel" if c.v>.32 else "Leather"
	return ""

func _group_at(c:Color,at:Vector2i)->String:
	var id:String=look.entity
	if material_ids!=null:
		var tags:=material_ids.get_pixelv(at)
		if not tags.a>0.:return ""
		if id=="drake":
			var idx:=roundi(tags.r*255.)
			return ENEMIES[id].palette.keys()[idx-1] if idx>=1 and idx<=5 else ""
		if id=="skeleton":
			return "Bone" if tags.r>tags.g and tags.r>tags.b else "Wood" if tags.g>tags.b else "Steel"
	return pigment_group(id,c)

static func shifted(c:Color,base:Color,target:Color)->Color:
	# Preserve the original value ordering/dither and native alpha. Relative
	# brightness supports deliberate dark palettes without flattening highlights.
	var value:=c.v/maxf(.05,base.v)*target.v
	var saturation:=target.s*lerpf(.62,1.,clampf(c.s/maxf(.1,base.s),0.,1.))
	var tint:=Color.from_hsv(target.h,saturation,clampf(value,0.,1.),c.a)
	if c.v<.075:
		tint=c.lerp(tint,smoothstep(.02,.075,c.v));tint.a=c.a
	return tint

func render(clip:String,frame:int,heading:int,_clock:float=0.)->bool:
	_prepare()
	var signature:=[look.duplicate(true),clip,frame,heading]
	if signature==last:return false
	last=signature
	var span:Vector2i=atlas.get_meta("clips").get(clip,atlas.get_meta("clips")["Idle"])
	var index:=(span.x+clampi(frame,0,span.y-1))*stride+posmod(heading,8)*stride/8
	region=atlas.get_meta("cells")[index]
	anchor=atlas.get_meta("anchors")[index]
	native_pixels=sheet.get_region(region)
	native_material=relief.get_region(region)
	var base:=default_palette(look.entity)
	var changes:Dictionary={}
	for key in base:
		var original:=Color(base[key])
		var target:=Color.from_string(str(look.palette.get(key,base[key])),original)
		if target.to_html(false)!=original.to_html(false):changes[key]=target
	if not changes.is_empty():
		for y in native_pixels.get_height():
			for x in native_pixels.get_width():
				var p:=Vector2i(x,y)
				var c:=native_pixels.get_pixelv(p)
				if c.a==0.:continue
				var key:=_group_at(c,region.position+p)
				if changes.has(key):native_pixels.set_pixelv(p,shifted(c,Color(base[key]),changes[key]))
	return true

func fine_pixels()->Image:return native_pixels
