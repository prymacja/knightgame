extends RefCounted
## A detached editor for the exact native enemy sheets used by Painting.
## Integer atlas cells, direction stride and per-frame ground pivots are
## retained. Palette controls never replace the production atlas or relief.
const Kind=preload("res://enemy_kind.gd")
const Aetherial=preload("res://aetherial_art.gd")
const DemonDispersal=preload("res://demon_dispersal.gd")
const Chief=preload("res://dog_chieftain.gd")
const ENEMIES:={
	"dog_chieftain":{"label":"Dog-Headed Chieftain","sheet":"dog_chieftain_turn","speed":64.,"attack":"Smash","attack_time":1.65,"palette":{"Fur":"715b43","Eyes":"bc2a25","Wood and leather":"58412a","Iron":"706f64","Wool":"496239"}},
	"crow":{"label":"Raven","sheet":"crow_turn","speed":176.,"attack":"","attack_time":0.,"palette":{}},
	"hare":{"label":"Hare","sheet":"hare_turn","speed":132.,"attack":"","attack_time":0.,"palette":{}},
	"killer_hare":{"label":"Killer White Hare","sheet":"killer_hare_turn","speed":148.,"attack":"Strike","attack_time":.67,"palette":{}},
	"tranes":{"label":"Tranes","sheet":"tranes_turn","speed":122.,"attack":"Strike","attack_time":.94,"palette":{"Fur":"90462b","Eyes":"977134","Teeth and claws":"c9b084","Helmet":"676b65"}},
	"doe":{"label":"Doe","sheet":"doe_turn","speed":146.,"attack":"","attack_time":0.,"palette":{}},
	"stag":{"label":"Stag","sheet":"stag_turn","speed":143.,"attack":"Charge","attack_time":1.18,"palette":{}},
	"penitent":{"label":"Leaping Demon","sheet":"penitent_turn","speed":78.,"attack":"Strike","attack_time":.77,"palette":{"Flesh":"a29a68","Horns and claws":"af6434","Scales":"597765"}},
	"cantor":{"label":"Sorcerer Demon","sheet":"cantor_turn","speed":68.,"attack":"Chant","attack_time":1.12,"palette":{"Bone":"bcb08a","Vestments":"822d43","Gold":"a4873c"}},
	"dragon":{"label":"Amphisbaena","sheet":"amphisbaena","speed":65.,"attack":"Bite","attack_time":.955,"palette":{"Scales":"587c62","Horns and talons":"bda363","Wing membranes":"75743a"}},
	"drake":{"label":"Drake","sheet":"drake_turn","speed":56.,"attack":"Strike","attack_time":1.26,"palette":{"Scales":"65735c","Horns and talons":"e6d39a","Wing membranes":"913128","Eyes":"ff6419","Underside":"b69560"}},
	"small_demon":{"label":"Small Demon","sheet":"small_demon_turn","speed":83.,"attack":"Strike","attack_time":.64,"palette":{}},
	"skeleton":{"label":"Skeleton Warrior","sheet":"skeleton_turn","speed":72.,"attack":"Strike","attack_time":1.17,"palette":{}},
	"wolf":{"label":"Wolf (Grey)","sheet":"wolf_turn","speed":91.0,"attack":"Strike","attack_time":0.47,"palette":{"Fur":"6e6d5b","Eyes":"cb2b26","Teeth and claws":"b9aa86"}},
	"wolf_brown":{"label":"Wolf (Brown)","sheet":"wolf_brown_turn","speed":91.0,"attack":"Strike","attack_time":0.47,"palette":{"Fur":"7b5e43","Eyes":"cb2b26","Teeth and claws":"b9aa86"}},
	"wolf_black":{"label":"Wolf (Black)","sheet":"wolf_black_turn","speed":91.0,"attack":"Strike","attack_time":0.47,"palette":{"Fur":"363631","Eyes":"dd3028","Teeth and claws":"b9aa86"}},
	"wolf_white":{"label":"Wolf (White)","sheet":"wolf_white_turn","speed":91.0,"attack":"Strike","attack_time":0.47,"palette":{"Fur":"a5a08b","Eyes":"c62925","Teeth and claws":"c1b492"}},
	"dog":{"label":"Dog (Grey)","sheet":"dog_turn","speed":84.0,"attack":"Strike","attack_time":0.67,"palette":{"Fur":"767160","Eyes":"312b22","Teeth and claws":"b5a884"}},
	"dog_brown":{"label":"Dog (Brown)","sheet":"dog_brown_turn","speed":84.0,"attack":"Strike","attack_time":0.67,"palette":{"Fur":"845734","Eyes":"27221b","Teeth and claws":"b5a884"}},
	"dog_black":{"label":"Dog (Black)","sheet":"dog_black_turn","speed":84.0,"attack":"Strike","attack_time":0.67,"palette":{"Fur":"393931","Eyes":"b89750","Teeth and claws":"b5a884"}},
	"dog_white":{"label":"Dog (White)","sheet":"dog_white_turn","speed":84.0,"attack":"Strike","attack_time":0.67,"palette":{"Fur":"aca890","Eyes":"2a241d","Teeth and claws":"bfb38e"}},
	"dog_blond":{"label":"Dog (Blond)","sheet":"dog_blond_turn","speed":84.0,"attack":"Strike","attack_time":0.67,"palette":{"Fur":"a78451","Eyes":"2c231a","Teeth and claws":"bdab86"}},
	"basilisk":{"label":"Basilisk","sheet":"basilisk_turn","speed":55.,"attack":"Strike","attack_time":1.68,"palette":{"Scales":"5d6440","Eyes":"f4c041","Underside":"ad8b54","Teeth and claws":"c9a15b","Comb":"882d21"}},
	"giant_snake":{"label":"Giant Snake","sheet":"giant_snake_turn","speed":61.0,"attack":"Strike","attack_time":1.15,"palette":{"Scales":"656c42","Eyes":"d59425","Underside":"b39762","Teeth and claws":"bba777"}},
	"king_cobra":{"label":"King Cobra","sheet":"king_cobra_turn","speed":61.0,"attack":"Strike","attack_time":1.15,"palette":{"Scales":"5d5c37","Eyes":"d59425","Underside":"bb9d65","Teeth and claws":"bba777"}},
	"two_legged_snake":{"label":"Two-Legged Snake","sheet":"two_legged_snake_turn","speed":64.0,"attack":"Strike","attack_time":1.16,"palette":{"Scales":"5a6a4a","Eyes":"d59425","Underside":"ad925b","Teeth and claws":"bba777"}},
	"winged_snake":{"label":"Winged Snake","sheet":"winged_snake_turn","speed":64.0,"attack":"Strike","attack_time":1.29,"palette":{"Scales":"616442","Eyes":"d59425","Underside":"ae8e5b","Teeth and claws":"bba777","Wing membranes":"7d503d"}},
	"bear":{"label":"Bear","sheet":"bear_turn","speed":54.0,"attack":"Strike","attack_time":1.66,"palette":{"Fur":"5f4c35","Eyes":"382218","Teeth and claws":"524839"}},
	"boar":{"label":"Boar","sheet":"boar_turn","speed":78.0,"attack":"Strike","attack_time":1.11,"palette":{"Fur":"58503d","Eyes":"382218","Teeth and claws":"a18f6b"}},
	"giant_rat":{"label":"Giant Rat","sheet":"giant_rat_turn","speed":98.0,"attack":"Strike","attack_time":0.64,"palette":{"Body":"655545","Eyes":"3f251d","Underside":"89765c","Teeth and claws":"b5a477"}},
	"giant_rat_grey":{"label":"Giant Rat (Dark Grey)","sheet":"giant_rat_grey_turn","speed":98.0,"attack":"Strike","attack_time":0.64,"palette":{"Body":"4b4a43","Eyes":"3f251d","Underside":"736e61","Teeth and claws":"b5a477"}},
	"giant_rat_black":{"label":"Giant Rat (Black)","sheet":"giant_rat_black_turn","speed":98.0,"attack":"Strike","attack_time":0.64,"palette":{"Body":"282723","Eyes":"3f251d","Underside":"4c4841","Teeth and claws":"b5a477"}},
	"giant_rat_white":{"label":"Giant Rat (White)","sheet":"giant_rat_white_turn","speed":98.0,"attack":"Strike","attack_time":0.64,"palette":{"Body":"a49d89","Eyes":"3f251d","Underside":"b0a892","Teeth and claws":"b5a477"}},
	"bee_swarm":{"label":"Swarm of Bees","sheet":"bee_swarm_turn","speed":106.0,"attack":"Strike","attack_time":0.70,"palette":{}},
	"bat_swarm":{"label":"Swarm of Bats","sheet":"bat_swarm_turn","speed":94.0,"attack":"Strike","attack_time":0.84,"palette":{}},
	"giant_toad":{"label":"Giant Toad","sheet":"giant_toad_turn","speed":65.0,"attack":"Strike","attack_time":1.18,"palette":{"Body":"616e43","Eyes":"ae893d","Underside":"988756","Teeth and claws":"b5a477"}},
}
# Studio-only grouping. The production IDs remain exact atlas/spawn IDs.
const COLOR_VARIANTS:={
	"wolf":{"wolf":"Grey","wolf_brown":"Brown","wolf_black":"Black","wolf_white":"White"},
	"dog":{"dog":"Grey","dog_brown":"Brown","dog_black":"Black","dog_white":"White","dog_blond":"Blond"},
	"giant_rat":{"giant_rat":"Brown","giant_rat_grey":"Dark Grey","giant_rat_black":"Black","giant_rat_white":"White"},
}
const SPECIES_LABELS:={"wolf":"Wolf","dog":"Dog","giant_rat":"Giant Rat"}

static func species(id:String)->String:
	for family in COLOR_VARIANTS:
		if COLOR_VARIANTS[family].has(id):return family
	return id

static func species_ids()->Array:
	return ids().filter(func(id):return species(id)==id)

static func species_label(id:String)->String:
	return str(SPECIES_LABELS.get(id,ENEMIES[id].label))

static func variants(id:String)->Dictionary:
	var available:=ids()
	var result:Dictionary={}
	for variant in COLOR_VARIANTS.get(species(id),{}):
		if variant in available:result[variant]=COLOR_VARIANTS[species(id)][variant]
	return result

const PALETTE_FILE:="user://studio-enemy-palettes.cfg"
const ORDER:=["Idle","Peck","Fly","Idle Yawn","Idle Root","Idle Groom","Idle Dig","Idle Alert","Idle Paw","Walk","Run","Stalk","Smash","Stab","Dash","Strike","Bite","Chant","Cut","Return","Guard","Step","Bow","Play","StalkLeft","StalkRight","Leap","Recoil","Fall","Reanimate"]
var look:Dictionary={"entity":"penitent","palette":{}}
var last:Array=[]
var clips:Dictionary={}
# Default palette presentation samples the production texture directly.
# Material and pigment CPU copies are acquired only by actual pixel editors
# or explicit image consumers, not merely by browsing/animating.
var _sheet:Image
var _relief:Image
var _material_ids:Image
var _palette_checked:=false
var _native_pixels:Image
var _native_material:Image
var _source_path:=""
var sheet:Image:
	get:
		if _sheet==null and preview_atlas!=null:_sheet=_decoded_image(preview_atlas.atlas)
		return _sheet
var relief:Image:
	get:
		if _relief==null and not _source_path.is_empty():_relief=_decoded_image(load(_source_path+"_spec.png"))
		return _relief
var material_ids:Image:
	get:
		if not _palette_checked and not _source_path.is_empty():
			_palette_checked=true
			if ResourceLoader.exists(_source_path+"_palette.png"):
				_material_ids=_decoded_image(load(_source_path+"_palette.png"))
				if _material_ids.get_size()!=Vector2i(preview_atlas.atlas.get_size()):_material_ids=null
		return _material_ids
var region:=Rect2i()
var anchor:=Vector2.ZERO
var native_pixels:Image:
	get:
		if _native_pixels==null and region.has_area():_native_pixels=sheet.get_region(region)
		return _native_pixels
var native_material:Image:
	get:
		if _native_material==null and region.has_area():_native_material=relief.get_region(region)
		return _native_material
# Studio and Test share one ground-registered native canvas. With the
# original palette, sample the production atlas directly: no transient
# GPU uploads, texture recreation, or control resizing per animation
# frame. The palette editor retains its one reusable upload for edits.
var _stable_preview:Image
var _preview_dirty:=false
var _preview_observed:=false
var stable_preview:Image:
	get:
		# Once requested, keep the same live image updated for any
		# external holder. Ordinary preview-only users never copy it.
		_preview_observed=true
		_update_cpu_preview()
		return _stable_preview
var preview_atlas:AtlasTexture
var recolor_texture:ImageTexture
var presented_texture:Texture2D
var _demon_cloud:Dictionary={}
var _demon_key:Array=[]
var _demon_preview:=false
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

static func _decoded_image(texture:Texture2D)->Image:
	var result:=texture.get_image()
	if result.is_compressed():result.decompress()
	result.convert(Image.FORMAT_RGBA8)
	return result

func _prepare()->void:
	var id:String=look.entity
	if loaded==id:return
	loaded=id
	_demon_cloud.clear();_demon_key.clear();_demon_preview=false
	var path:="res://art/"+str(ENEMIES[id].sheet)
	atlas=load(path+".tres")
	var pigment:Texture2D=load(path+".png")
	preview_atlas=AtlasTexture.new()
	preview_atlas.atlas=pigment
	preview_atlas.filter_clip=true
	recolor_texture=null
	presented_texture=null
	_source_path=path
	_sheet=null;_relief=null;_material_ids=null;_palette_checked=false
	_native_pixels=null;_native_material=null
	region=Rect2i();anchor=Vector2.ZERO
	_preview_dirty=false;_preview_observed=false
	stride=int(atlas.get_meta("directions",16))
	clips={}
	var spans:Dictionary=atlas.get_meta("clips")
	for clip in ORDER:
		if spans.has(clip):clips[clip]=int(spans[clip].y)
	for clip in spans:
		if not clips.has(clip):clips[clip]=int(spans[clip].y)
	if id=="dog_chieftain":clips.erase("Strike") # Smash is its authored name
	if Kind.demon(id):clips["Fall"]=DemonDispersal.FRAMES
	var cells:Array=atlas.get_meta("cells")
	var pivots:PackedVector2Array=atlas.get_meta("anchors")
	extent=Rect2i()
	for i in cells.size():
		var box:=Rect2i(-Vector2i(pivots[i]),Vector2i(cells[i].size))
		extent=extent.merge(box) if extent.has_area() else box
	_stable_preview=Image.create_empty(extent.size.x,extent.size.y,false,Image.FORMAT_RGBA8)

func motions()->Dictionary:
	_prepare()
	return clips

# The first supported spectral sheet entity is the Leaping Demon. Other
# entity previews ignore stale or unsupported spectral values.
func aetherial_state()->int:
	return Aetherial.State.DARK if look.entity=="penitent" and look.get("aetherial",0)==Aetherial.State.DARK else Aetherial.State.NORMAL

func action()->String:return str(ENEMIES[look.entity].attack)
func action_time()->float:return Chief.preview_duration("Smash") if look.entity=="dog_chieftain" else float(ENEMIES[look.entity].attack_time)
func speed()->float:return float(Kind.profile("dog_chieftain").speed) if look.entity=="dog_chieftain" else float(ENEMIES[look.entity].speed)

func fps(clip:String)->float:
	var id:String=look.entity
	var count:float=clips.get(clip,1)
	if id=="dog_chieftain":return count/Chief.preview_duration(clip)
	if clip==action():return count/action_time()
	if clip=="Fly" and id=="crow":return 16.
	if clip=="Peck" and id=="crow":return count/1.15
	if (Kind.wildlife(id) or Kind.assault_hare(id)) and clip=="Run":return count*float(Kind.profile(id).stride)*1.5/TAU
	if clip=="Idle":return count/(2.5 if id=="dragon" else 1.78 if id in ["cantor","penitent"] else 1.6)
	if clip=="Idle Yawn":return count/(1.8 if id=="bear" else 1.6)
	if clip in ["Idle Root","Idle Groom","Idle Alert"]:return count/2.4
	if clip in ["Idle Dig","Idle Paw"]:return count/1.8
	if clip in ["Walk","StalkLeft","StalkRight"]:
		# Share the game gait's phase rate for newly authored creatures.
		if Kind.loose_swarm(id):return count/1.6
		if Kind.new_creature(id):return count*float(Kind.profile(id).stride)*1.5/TAU
		return count/1.05
	if clip=="Bow":return count/.88
	if clip=="Play":return count/1.14
	if clip=="Leap":return count/1.0
	if clip=="Guard":return count/.52
	if clip=="Reanimate":return count/1.4
	if clip=="Recoil":return count/.38
	if clip=="Fall":return count/DemonDispersal.DURATION if Kind.demon(id) else count/preload("res://death_presentation.gd").animation(id)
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
	if Kind.new_creature(id) and not ENEMIES[id].palette.is_empty():
		# Material-key images, when present, override this restrained fallback.
		# Keep tiny bright eyes and pale teeth outside simple body recolors.
		if c.r>c.g*1.35 and c.r>c.b*1.35 and c.r>.42 and ENEMIES[id].palette.has("Eyes"):return "Eyes"
		if c.v>.54 and c.s<.26 and ENEMIES[id].palette.has("Teeth and claws"):return "Teeth and claws"
		return str(ENEMIES[id].palette.keys()[0])
	return ""

func _group_at(c:Color,at:Vector2i)->String:
	var id:String=look.entity
	var ids_image:=material_ids
	if ids_image!=null:
		var tags:=ids_image.get_pixelv(at)
		if not tags.a>0.:return ""
		if id in ["drake","dog_chieftain"] or Kind.new_creature(id):
			var idx:=roundi(tags.r*255.)
			var keys:Array=ENEMIES[id].palette.keys()
			return str(keys[idx-1]) if idx>=1 and idx<=keys.size() else ""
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
	if clip=="Fall" and Kind.demon(look.entity):
		var key:=[look.duplicate(true),heading]
		if _demon_key!=key:
			# Test starts from the actual presented live pose; Studio direct
			# selection/heading change falls back to the same native Idle cell.
			if last.is_empty() or last[0]!=look or last[1]=="Fall" or int(last[3])!=heading:
				render("Idle",0,heading,_clock)
			var ink:=native_pixels
			if Aetherial.active(aetherial_state()):ink=Aetherial.image(ink,aetherial_state())
			_demon_cloud=DemonDispersal.prepare(ink,anchor,hash([look.entity,heading]),look.entity)
			_demon_key=key
		_demon_preview=true
		last=signature
		presented_texture=DemonDispersal.texture_frame(_demon_cloud,float(frame)/(DemonDispersal.FRAMES-1))
		return true
	_demon_preview=false
	_demon_key.clear()
	last=signature
	var span:Vector2i=atlas.get_meta("clips").get(clip,atlas.get_meta("clips")["Idle"])
	var index:=(span.x+clampi(frame,0,span.y-1))*stride+posmod(heading,8)*stride/8
	region=atlas.get_meta("cells")[index]
	anchor=atlas.get_meta("anchors")[index]
	_native_pixels=null;_native_material=null
	_preview_dirty=true
	var base:=default_palette(look.entity)
	var changes:Dictionary={}
	for key in base:
		var original:=Color(base[key])
		var target:=Color.from_string(str(look.palette.get(key,base[key])),original)
		if target.to_html(false)!=original.to_html(false):changes[key]=target
	if not changes.is_empty():
		var ink:=native_pixels
		for y in ink.get_height():
			for x in ink.get_width():
				var p:=Vector2i(x,y)
				var c:=ink.get_pixelv(p)
				if c.a==0.:continue
				var key:=_group_at(c,region.position+p)
				if changes.has(key):ink.set_pixelv(p,shifted(c,Color(base[key]),changes[key]))
	# Original palette Normal retains the untouched GPU atlas fast path.
	# Recolored or spectral previews share one reusable padded texture.
	var transformed:=not changes.is_empty() or Aetherial.active(aetherial_state())
	if transformed or _preview_observed:_update_cpu_preview()
	var offset:=Vector2i(display_anchor()-anchor)
	if not transformed:
		# AtlasTexture adds the exact transparent margins without
		# allocating a new image or touching the production texture.
		preview_atlas.region=Rect2(region)
		preview_atlas.margin=Rect2(Vector2(offset),Vector2(extent.size-region.size))
		presented_texture=preview_atlas
	else:
		if recolor_texture==null:recolor_texture=ImageTexture.create_from_image(_stable_preview)
		else:recolor_texture.update(_stable_preview)
		presented_texture=recolor_texture
	return true

func _update_cpu_preview()->void:
	if not _preview_dirty or _stable_preview==null:return
	_preview_dirty=false
	var ink:=native_pixels
	if ink==null:return
	# Apply the shared native spectral transform after any palette edit,
	# leaving the exact pigment crop, relief and atlas ownership untouched.
	if Aetherial.active(aetherial_state()):ink=Aetherial.image(ink,aetherial_state())
	_stable_preview.fill(Color.TRANSPARENT)
	# Undo only the transparent atlas trim at the existing world pivot.
	var offset:=Vector2i(display_anchor()-anchor)
	_stable_preview.blit_rect(ink,Rect2i(Vector2i.ZERO,ink.get_size()),offset)

func display_anchor()->Vector2:
	return _demon_cloud.anchor if _demon_preview else -Vector2(extent.position) if _stable_preview!=null else anchor
func display_bounds()->Rect2i:
	if not _demon_preview:return extent
	var body:Rect2i=_demon_cloud.extent
	var origin:=Vector2i(-Vector2(_demon_cloud.anchor)+Vector2.ONE*DemonDispersal.PAD)+body.position
	return extent.merge(Rect2i(origin-Vector2i(28,38),body.size+Vector2i(56,44)))
func display_pixels()->Image:
	return _demon_cloud.image if _demon_preview else stable_preview if _stable_preview!=null else native_pixels
func display_texture()->Texture2D:return presented_texture
func fine_pixels()->Image:return _demon_cloud.image if _demon_preview else native_pixels
