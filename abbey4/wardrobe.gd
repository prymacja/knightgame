extends "res://iron_rig.gd"

const Heraldry = preload("res://heraldry.gd")
const GarmentArt = preload("res://garment_art.gd")
const ClericalArt=preload("res://clerical_hand_art.gd")
const CenserSwingArt=preload("res://censer_swing_art.gd")
const FineArt=preload("res://fine_cloth_art.gd")
const Devotion=preload("res://devotional_pose.gd")
const LuteArt=preload("res://lute_art.gd")
const CynocephalusArt=preload("res://cynocephalus_art.gd")
const AngelArt=preload("res://angel_art.gd")
const AngelRobe=preload("res://angel_robe_art.gd")
const BascinetArt=preload("res://bascinet_art.gd")
const DecorativeHat=preload("res://decorative_hat_art.gd")
const JewelryArt=preload("res://jewelry_art.gd")
const NaturalCloth = preload("res://natural_cloth.gd")
const CapeArt=preload("res://cape_art.gd")
const CloakArt=preload("res://cloak_art.gd")
const FineArmorArt=preload("res://fine_armor_art.gd")
const SurcoatArt=preload("res://surcoat_art.gd")
const BONE_RAMP := [Color("514735"),Color("76664d"),Color("988666"),Color("b3a17b"),Color("c9b68c")]
const SKIN := [Color("c19d81"),Color("986747"),Color("644334")]
# Three native texels of extra skull height plus two of longer legs.
# The native art grid, feet origin, torso, arms and gear plates are unchanged.
const CYN_BODY_LIFT:=2.
var cyn_idle_clip:=""
var cyn_idle_frame:=0
var angel_wing_phase:=Vector2.ZERO
const THROW_CLIPS:=["ThrowRight","ThrowLeft"]
const FlaskArt=preload("res://throwables.gd")
var throw_flask:=""
const LIGHTS := ["torch","lantern"]
const HEATERS := ["shield","wooden_shield","plain_shield","plain_wooden_shield","round_wooden_shield"]
const SHIELDS := HEATERS+["buckler"]
const WEAPONS := ["sword","spear","mace","halberd","battle_axe"]
const POLE_WEAPONS := ["spear","halberd"]
const AXE_WEAPONS := ["halberd","battle_axe"]
const HEAD_WEAPONS := ["mace","spear","halberd","battle_axe","torch"]
const CHARGED_HEAD_WEAPONS := ["mace","battle_axe"]
const AIMED_WEAPONS := ["sword","spear","halberd"]
const PoleWeaponArt = preload("res://pole_weapon_art.gd")
# The randomizer uses exactly the same finite swatches as Sprite Studio.
const BASIC_SWATCHES := {
	"hair_color":["211d1a","664332","a18255","aaa59a","85878a"],
	"beard_color":["211d1a","664332","a18255","aaa59a","85878a"],
	"cloth":NaturalCloth.SWATCHES,
	"hood_color":NaturalCloth.SWATCHES,"cape_color":NaturalCloth.SWATCHES,"cloak_color":NaturalCloth.SWATCHES,
	"padding":["b8a37e","89563e","727661","69605d"],
	"steel":BascinetArt.Dyes.STEEL_SWATCHES,
}
const DEFAULT := {
	"skin":0,"hair":true,"beard":true,"hair_color":Color("50392b"),"beard_color":Color("50392b"),
	"tunic":false,"garment":"","habit_color":"brown","hood":"","coif_layer":"","padding_layer":"","mail_layer":"","hood_color":Color("625040"),"decorative_hat_color":DecorativeHat.DEFAULT_DYE,"cloth":Color("68735b"),"padding":Color("b8a37e"),"steel":Color("969692"),
	"chest":"chestplate","head":"helmet","surcoat":false,"cape":"","cape_color":CapeArt.DEFAULT_DYE,"cloak_color":CloakArt.DEFAULT_DYE,
	"right_arm":"sword","left_arm":"shield","raise":0,"crest":"","plain_wooden_shield":false,"plain_surcoat":false
}
const FACE := ["..222..",".23332.",".23222.",".11011.",".21212.",".12221.","..111.."]
const HAIR := [".23321.","2322221","21...11","1.....1"]
const BEARD := ["1.....1","12.1.21",".22211.",".12111.","..111.."]
const CAP := ["..232..",".23321.","2322221","2111111","1.....1"]
const NAPE := ["..332..",".34332.","2433321","2322211","1222210","0111100","..010.."]
const NASAL := ["...m...","..lmt..",".lpmtss","lpmtsts","pmtssns","trrorrr"]
const MAIL_BACK := ["..pmt..",".plmts.","mtpmtst","ptmttsn","tmtstns","ststssn",".tstsn.","ststssn","nssnsnn"]
const MAIL_OPEN := ["..pmt..",".plmts.","mtpmtst","ptnnnss","t.....s","s.....n","t.....s","st...sn","ns...nn"]
const LAMP := ["..o..",".r.r.","ogogo","rhahr","rgwgr","rohgr","ororo"]
const TorchFlame = preload("res://torch_flame.gd")
const MACE := [".mtm.","pmotp","tmomt",".tst."]
const BUCKLER := ["..lpm..",".ptttt.","lttmtts","ptmpmts","mttmtts",".tstts.","..sss.."]
# Native eleven-texel interior of a plain oak heater. The iron rim stays
# in the real projected shield silhouette; ordinary boards, black seams,
# old chips and four rivets are painted at the same texel pitch. Iron boss
# marks use the shared steel palette, never masquerade as wood.
const WOOD_FRONT := [
	"AAZAABUABAA",
	"AZZAABUABZA",
	"AAZAcBUABAA",
	"cAZABBUABAA",
	"AAZABBUABAc",
	"AAZAAAUABAA",
	"AZZAAtmABAA",
	"AAZAtlmtBAA",
	"AAZApsmtBAA",
	"AAZAtstABAA",
	"AZZAABUABAA",
	"AAZAcBUABAc",
	"AAZAABUABAA",
	"AAZAABUABAA",
	"AAZAABUABAA",
	"AAZAcBUABAA",
	"AAZAABUABAA",
]
const WOOD_RAMP := {"A":"76563c","B":"4a352a","U":"916a46","Z":"31251d","c":"a18050"}

const RAMP:="nstmplh"
# Rear plate preserves the original stamp outline and belt; the spine
# seam and broad shoulder plates replace the frontal breastplate emboss.
const REAR_PLATE:=[
	"...stss...",
	"..tsnts...",
	".snstmtss.",
	"nstmpttssn",
	"sttmplmtsn",
	"ntmptmttsn",
	".tmpmttsn.",
	".stmptssn.",
	".nmtstnnn.",
	".nsstnnn..",
	"..nbrrob..",
	".mtstssnn.",
	".mmtstnnn.",
	"pmtssnsnnn",
	"mmttsnknnn",
	"ttsnnnknnn",
	"ssn.nk.nns",
	"n...n...nn"]
# The profile has a narrow raised front panel and a receding rear panel,
# without cutting away the outer silhouette or exposing skin.
const PROFILE_PLATE:=[
	"...stss...",
	"..tsnnts..",
	".snstttsn.",
	"nsttmpttsn",
	"sttmmptsnn",
	"ntmplmtsnn",
	".tmpmtsnn.",
	".stptssnn.",
	".nmssnknn.",
	".nsnnknn..",
	"..nbrrob..",
	".mtstssnn.",
	".mmtstnnn.",
	"pmtssnsnnn",
	"mmttsnknnn",
	"ttsnnnknnn",
	"ssn.nk.nns",
	"n...n...nn"]

# The approved B artwork is the default across the shared rig. A is retained
# only for explicit comparison/audit, never as an ordinary UI setting.
var legacy_normal_shading:=false
var cached_legacy_normal_shading:=false
var cached_reflection:=false
# Keep each handedness's authored native frames in its own bounded bank.
# The shared 48-page cap applies to both banks together, preserving the
# existing memory budget even when wandering NPCs alternate handedness.
var alternate_sheets:Dictionary={}

var mounted_heading:=-1 # -1 is the ordinary on-foot pose
var mount_cape_frame:=-1 # Bounded authored horse gait phase for cape motion
var mount_stirrups:=PackedVector2Array() # exact baked native offsets relative to rider anchor
var look := DEFAULT.duplicate()
# Serialize only actual mutable appearance/palette changes. The snapshots
# are deep copies so in-place dye, gear or diagnostic material edits keep
# invalidating exactly like the old per-pose serialization.
var signature_look:Dictionary={}
var signature_colors:Dictionary={}
var signature_metal:Dictionary={}
var signature_appearance:=PackedByteArray()
var signature_palette:=PackedByteArray()
var art: ImageTexture
var spec: ImageTexture
var pixels := Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var relief := pixels.duplicate()
# Native shoulder-cape coverage for the foreground upper arm. Rigid
# pauldrons sit inside the tailored cape; forearms, hands and weapons
# retain their normal independent depth and may cross its fabric.
var hood_overlap:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var hood_blocks_upper:=false
var cape_overlap:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
var cape_overlap_ready:=false
# Keep the doubled crest diagnostic plane for exact occlusion audits.
# Painted cells follow each part; visible pigment stays on the native grid.
var detail:=Image.create_empty(288,324,false,Image.FORMAT_RGBA8)
var stamps:={}
var visible_stamps:={}
# Strike depth is resolved only on the visible shield and its supporting arm.
# Retain the normal shoulder/body/head occlusion everywhere else, including
# rear-facing poses where the striking arm is anatomically on the far side.
const BODY_LAYER := 0
const STRIKE_LAYER := 1
const SHIELD_LAYER := 2
var strike_depth := false
var depth_layer := BODY_LAYER
var strike_ink: Dictionary = {}
var shield_visible: Dictionary = {}
# Exact final shield-face coverage, separate from the strike-depth support
# arm/weapon map. Every opaque later part erases its covered texels.
# The resulting one-bit plane is consulted only for a southern sword sweep.
var shield_face_pixels:Dictionary={}
var shield_cover_mask:=Image.create_empty(144,162,false,Image.FORMAT_L8)
var shield_cover_texture:=ImageTexture.create_from_image(shield_cover_mask)
var trail_front_shield:=false
# Mounted SW-left / mirrored SE-right shields are physically in front
# of the horse head. Reuse the final, post-occlusion shield-face pixels
# in a tiny second pigment/material pass, not the entire rider.
var mounted_shield_box:=Rect2i()
var mounted_shield_art:ImageTexture
var mounted_shield_spec:ImageTexture
var mounted_shield_pixels:Image
var mounted_shield_material:Image
# Track only exact visible far-side polearm or crozier pigment cells.
# Scoped to the two requested profile views; no extra per-part work elsewhere.
var profile_item: String=""
var profile_hand:=0
var profile_visible_item:Dictionary={}
var profile_pose_revision:=0
var profile_overlay_key:Array=[]
var profile_overlay:Dictionary={}


func fine_pixels() -> Image:
	var result:=pixels.duplicate() as Image
	result.resize(288,324,Image.INTERPOLATE_NEAREST)
	return result

# Sample the centre of one native world texel. Keep a repeated diagnostic
# stamp for existing occlusion and material audits, never sub-texel detail.
func _native_crest(at:Vector2i,badge:Image,u:float,v:float,light:float,base:Color) -> void:
	var width:=badge.get_width()
	var col:=clampi(floori(u),0,width-1)
	var row:=clampi(floori(v),0,badge.get_height()-1)
	var c:=badge.get_pixel(width-1-col if mirror else col,row)
	if c.a==0.: c=base
	c=(c*light).clamp()
	c.a=1.
	stamps[at]=PackedColorArray([c,c,c,c])
	sheet.set_pixelv(at,c)

var sheets := {}
# Shared, transparent part atlas pages. Local banks are aliases, never owners.
const SHARED_PAGE_LIMIT := 384
const SHARED_BYTE_LIMIT := 32*1024*1024
static var shared_pages:Dictionary={}
static var shared_rigs:Array[WeakRef]=[]
static var shared_bytes:int=0
static var shared_hits:int=0
static var shared_misses:int=0
static var shared_tick:int=0
var share_parts:bool=true # independent/reference renderer for regression tools
var part_context:Array=[]
var part_common_context:Array=[]
var part_context_generation:int=0
var part_bindings:Dictionary={}
var last := []
var skeleton_assembly:=1.
var flame_frame := 0
var censer_sway:=0
var clerical_arm_poses:Dictionary={}
var censer_cores:Dictionary={}
var key: Vector3i
var j: Dictionary
var dye := Color.WHITE
var fabric := false
var skin_layer := false
var wicks := PackedVector2Array()
# Visual flame cores by anatomical hand, independent of stable lighting anchors.
var torch_cores: Dictionary = {}
# Unoccluded virtual self-light points by anatomical hand (0 = backpost).
# These illuminate only the actor material, never physical visibility rays.
var self_light_cores: Dictionary = {}
var attack_light := false
var sweep_texture: ImageTexture
# The collision mask (spark) and visible pigment have identical support;
# only sword slashes receive the remastered ink. Keep CPU contact data intact.
var sweep_pigments: Image
# Disjoint, native collision classes in the same grid as spark and the art.
# Body wins when projected samples of the moving blade overlap the tip.
enum SwordZone { NONE, BODY, TIP }
const SWORD_TIP_START := .76
const SWORD_SAMPLES_PER_FRAME := 32
# Cache compact canonical stroke samples shared by ground, air, clothing
# and reflected rigs. Each packed int holds native pixel index, zone, and
# radial position. Only the newly traversed samples need rasterization.
static var sword_path_cache:Dictionary={}
# Bounded canonical frame cache covers a full six-cut cycle in one heading;
# reflect a private copy so another actor/frame cannot mutate shared art.
const SWORD_FRAME_CACHE_LIMIT := 80
static var sword_frame_cache:Dictionary={}
static var sword_base_cache:Dictionary={}
static var head_base_cache:Dictionary={}
static var head_frame_cache:Dictionary={}
static var charge_wake_bases:Dictionary={}
const HEAD_FRAME_CACHE_LIMIT:=96
const ATTACK_GEOMETRY_PATH:="res://art/attack_geometry.res"
static var attack_geometry_loaded:=false

# Pure geometry is baked once from the same analytic paths used for
# physical hits. Missing resource (e.g. a source-only checkout) falls
# back to the exact original on-demand calculations.
static func load_attack_geometry()->void:
	if attack_geometry_loaded:return
	attack_geometry_loaded=true
	if not ResourceLoader.exists(ATTACK_GEOMETRY_PATH):return
	var data:=load(ATTACK_GEOMETRY_PATH) as Resource
	if data==null or data.get_meta("version",0)!=3:return
	sword_path_cache=data.get_meta("sword_paths",{})
	head_path_cache=data.get_meta("head_paths",{})
	head_geometry_cache=data.get_meta("head_geometry",{})
	sword_base_cache=data.get_meta("sword_bases",{})
	head_base_cache=data.get_meta("head_bases",{})
	charge_wake_bases=data.get_meta("charge_wake_bases",{})
# Visual preference, quantized for the pose and canonical frame caches.
var sword_tatter_percent:=0
var lantern_lit:=true
var lantern_mounted:=false
# Visual wick location only, never the light/shadow source.
var mounted_wick:=Vector2.INF
var sword_regions: Image
var sword_age: PackedByteArray
var sword_radial: PackedByteArray
var sword_pixels: PackedInt32Array
var split_sword_sweep := false
var weathered_mace_sweep:=false
var tip_only_sweep:=false
# Explicit live gesture; ordinary FallCut and charge share the same body pose.
var charged_mace:=false
var charge_wake_deferred:=false
# Genuine head silhouettes, not arbitrary shaft ribbons. The canonical
# trajectory is shared by the authored weapon pixels and hit samples.
const HEAD_SAMPLES_PER_FRAME := 32
static var head_path_cache:Dictionary={}
static var head_geometry_cache:Dictionary={}
# Latest retained canonical sample (the lingering ink). The first fresh
# sample for a cell is separately encoded in the one-shot motion plane.
var mace_samples:Dictionary={}
# Exact sparse coordinates of the newly traversed head-motion plane.
# They are emitted along with the same L8 rank image for actor contacts.
var tip_motion_cells:=PackedInt32Array()
# Bounding rectangle of the exact one-shot motion plane, already mirrored
# to displayed native coordinates. Broad-phase only; never a hurtbox.
var motion_bounds:=Rect2i()

func _extend_motion_bounds(index:int,width:int)->void:
	var at:=Vector2i(index%width,index/width)
	var point:=Rect2i(at,Vector2i.ONE)
	motion_bounds=point if not motion_bounds.has_area() else motion_bounds.merge(point)
var primary_arm_pose:Dictionary={}
# Continuous world-space aim reflected into canonical weapon space.
# Published world-space pose inputs, independent of the private cache-key layout.
var rendered_aim:=Vector2.ZERO
var rendered_settle:=1.
var thrust_aim:=Vector2.ZERO
var thrust_settle:=1.
# Reused, fixed-size part page for the continually changing held blade.
# No per-angle sheets accumulate; body/arm/fist still use baked caches.
var aimed_part:Parts
var strike_grip := Vector2.ZERO
var strike_tip := Vector2.ZERO
var torch_angle := 0.
var mirror := false
var cover_pose := false
var raised_mask := 0
var primary := ""
var secondary := ""
const REVERSED := {"Across":"Reverse","Reverse":"Across","Rise":"RiseReverse","RiseReverse":"Rise","FallCut":"FallReverse","FallReverse":"FallCut"}


# Each sheet grows on demand, packing only the occupied pixels of a part.
class Parts:
	var frames := {}
	var ink := Image.create_empty(256,32,false,Image.FORMAT_RGBA8)
	var map := ink.duplicate()
	var cursor := Vector2i.ZERO
	var bottom := 0
	var identity:Array=[]
	var last_touch:int=0
	var shared:bool=false
	func byte_size()->int:
		return ink.get_width()*ink.get_height()*8
	func add(id: Vector3i,a: Image,b: Image) -> void:
		var box := a.get_used_rect()
		if cursor.x+box.size.x>256: cursor=Vector2i(0,bottom)
		bottom=maxi(bottom,cursor.y+box.size.y)
		while bottom>ink.get_height():
			# Godot's larger crop preserves the existing top-left pixels.
			# Grow in place; a second full atlas copy, bounds scan and
			# redundant blit only repeated work on a cold animation page.
			for page in [ink,map]:page.crop(256,page.get_height()*2)
		frames[id]=[Rect2i(cursor,box.size),box.position]
		for pair in [[ink,a],[map,b]]:
			pair[0].blit_rect(pair[1],box,cursor)
		cursor.x+=box.size.x

# Complex parts depend on more than the displayed item name. Use complete
# appearance/pose context for them; only audited anatomy-only parts can share
# across unrelated outfits. Exact Color values avoid integer HTML tint aliasing.
func _shared_identity(name:String,color:Color,cloth:bool)->Array:
	var common:=name in ["coif","bucket","face","beard","cap","nasal","mitre","body","neck","legs","greaves","boots","tunic","hem","belt","plate","rest body","rest neck","rest tunic","rest plate","rest belt","tunic fine","hem fine","belt fine","rest tunic fine","rest belt fine"] or name.begins_with("hair") or name.begins_with("garment body ") or name.begins_with("garment hem ") or name.begins_with("rest garment ")
	if name=="bucket" and top_head()==FineArmorArt.HELMET:common=false
	if name in ["plate","rest plate","greaves"] and visible_chest()==FineArmorArt.PLATE:common=false
	return [name,color,cloth,part_common_context if common else part_context,look.skin if name in ["body","legs"] else -1]

static func _prune_part_pages(protected:Array)->void:
	while shared_pages.size()>SHARED_PAGE_LIMIT or shared_bytes>SHARED_BYTE_LIMIT:
		var oldest:Array=[]
		var oldest_tick:=9223372036854775807
		for candidate:Array in shared_pages:
			if candidate!=protected and shared_pages[candidate].last_touch<oldest_tick:
				oldest=candidate
				oldest_tick=shared_pages[candidate].last_touch
		if oldest.is_empty():break
		var victim:Parts=shared_pages[oldest]
		shared_pages.erase(oldest)
		shared_bytes-=victim.byte_size()
		# Aliases held by active rigs must not retain evicted atlas memory.
		for i in range(shared_rigs.size()-1,-1,-1):
			var rig=shared_rigs[i].get_ref()
			if rig==null:
				shared_rigs.remove_at(i)
				continue
			for bank in [rig.sheets,rig.alternate_sheets]:
				for id in bank.keys():
					if is_same(bank[id],victim):bank.erase(id)

static func part_cache_metrics()->Dictionary:
	var count:=0
	for page:Parts in shared_pages.values():count+=page.frames.size()
	return {"pages":shared_pages.size(),"bytes":shared_bytes,"frames":count,"hits":shared_hits,"misses":shared_misses}

static func clear_shared_part_cache()->void:
	for ref:WeakRef in shared_rigs:
		var rig=ref.get_ref()
		if rig!=null:
			rig.sheets.clear()
			rig.alternate_sheets.clear()
	shared_pages.clear()
	shared_bytes=0
	shared_hits=0
	shared_misses=0
	shared_tick=0
func _init() -> void:
	super()
	load_attack_geometry()
	for ink in WOOD_RAMP:
		colors[ink]=Color(WOOD_RAMP[ink])
		metal[ink]=Color(.025,.39,.04,1.)
	modular=true
	origin=ANCHOR
	for i in range(shared_rigs.size()-1,-1,-1):
		if shared_rigs[i].get_ref()==null:shared_rigs.remove_at(i)
	shared_rigs.append(weakref(self))
	sheet=pixels.duplicate()
	surface=pixels.duplicate()
	spark=pixels.duplicate()
	sweep_pigments=spark
	sword_regions=Image.create_empty(spark.get_width(),spark.get_height(),false,Image.FORMAT_L8)
	sweep_texture=ImageTexture.create_from_image(spark)
	art=ImageTexture.create_from_image(pixels)
	spec=ImageTexture.create_from_image(relief)

# Canonical equipment slots remain independent for the studio/save model.
# Direct legacy look assignments are still resolved by ID for old rigs/tests.
func has_padding() -> bool:
	return look.padding_layer=="gambeson" or look.chest=="gambeson"

func has_mail() -> bool:
	return look.mail_layer=="mail" or look.chest=="mail"

func visible_chest() -> String:
	if look.chest in ["chestplate","reinforced_cuirass"]: return look.chest
	if has_mail(): return "mail"
	if has_padding(): return "gambeson"
	return ""

func has_coif() -> bool:
	return look.head!="golden_crown" and not CynocephalusArt.active(look) and (look.coif_layer=="coif" or look.head=="coif")

func has_cap() -> bool:
	return look.head!="golden_crown" and not CynocephalusArt.active(look) and (look.hood=="cap" or look.head=="cap")

func has_hood_cape() -> bool:
	return look.head!="golden_crown" and not CynocephalusArt.active(look) and look.hood in ["hood_up","hood_down"] and not has_cap() and not CloakArt.active(look)

func top_head() -> String:
	if CloakArt.raised(look) and look.head in ["mitre"]+DecorativeHat.IDS:return ""
	return look.head if not CynocephalusArt.active(look) and look.head in ["helmet","reinforced_helm","nasal","mitre","beekeeper_hat"]+BascinetArt.IDS+DecorativeHat.IDS else ""

func equip(body: Dictionary,accessories: Array = []) -> void:
	lantern_mounted="lantern" in accessories
	var neckwear:=JewelryArt.equipped_neckwear(accessories,preload("res://equipment_data.gd").ITEMS)
	look.erase("cross_pendant")
	look.erase("gem_pendant")
	if neckwear.begins_with("cross_"):look.cross_pendant=neckwear.trim_prefix("cross_")
	elif JewelryArt.is_gem_pendant(neckwear):look.gem_pendant=neckwear
	for slot in ["right_arm","left_arm"]:
		look[slot]=body.get(slot,"")
	look.hood=str(body.get("hood",""))
	look.coif_layer=str(body.get("coif_layer",""))
	look.padding_layer=str(body.get("padding",""))
	look.mail_layer=str(body.get("mail_layer",""))
	# Normalize old callers that wrote the former top slots directly.
	# This is a render snapshot only: never mutate inventory or its ownership.
	var helmet:=str(body.get("head",""))
	if helmet=="cap":
		look.hood="cap"
		helmet=""
	elif helmet=="coif":
		look.coif_layer="coif"
		helmet=""
	look.head=helmet
	var cuirass:=str(body.get("chest",""))
	if cuirass=="gambeson":
		look.padding_layer="gambeson"
		cuirass=""
	elif cuirass=="mail":
		look.mail_layer="mail"
		cuirass=""
	look.chest=cuirass
	var garment:=str(body.get("under",""))
	look.garment=garment if GarmentArt.special(garment) or garment==FineArt.TUNIC else ""
	look.tunic=garment=="tunic" or not look.garment.is_empty()
	SurcoatArt.set_type(look,str(body.get("outer","")))
	look.cape=str(body.get("cape",""))

func _serialized_pose_state()->Array:
	if signature_appearance.is_empty() or signature_look!=look:
		signature_look=look.duplicate(true)
		signature_appearance=var_to_bytes(look)
	if signature_palette.is_empty() or signature_colors!=colors or signature_metal!=metal:
		signature_colors=colors.duplicate(true)
		signature_metal=metal.duplicate(true)
		signature_palette=var_to_bytes([colors,metal])
	return [signature_appearance,signature_palette]

func render(clip: String,frame: int,heading: int,clock:float=0.,aim:=Vector2.ZERO,settle:=1.,build_charge_wake:=true,build_trail:=true) -> bool:
	build_trail=build_trail or not clip.ends_with("Jab")
	# Angel is the modular male anatomy with taller legs, natural skin,
	# and the three authored very-long hair colors, not a rescaled sprite.
	if AngelArt.active(look):
		look.hair=true;look.very_long_hair=true;look.beard=false
		if look.has("tonsure"):look.tonsure=false
		if look.has("cynocephalus"):look.cynocephalus=false
		if look.has("skeleton"):look.skeleton=false
		if look.hair_color.to_html(false) not in AngelArt.HAIR_SWATCHES:look.hair_color=Color(AngelArt.HAIR_SWATCHES[0])
		angel_wing_phase=AngelArt.motion(clip,frame,bool(look.get("wing_open",false)))
		if clip=="Fall":
			# Independent wing catch, flutter and a limp grounded fan.
			var i:=clampi(frame,0,HUMAN_FALL_FRAMES-1)
			angel_wing_phase=Vector2([.08,.42,.55,.32,.28,.22,.35,.20,.28,.46,.58,.40,.37,.31,.42,.42][i],[.10,.28,.12,-.2,.0,-.16,.22,-.18,.06,.10,-.31,-.23,-.08,.10,-.13,-.13][i])
	else:angel_wing_phase=Vector2.ZERO
	if AngelArt.CLIPS.has(clip):
		clip="Idle"
		frame=0
	if CynocephalusArt.active(look):look.skin=2
	# Special dog-head motions deliberately preserve the original Idle
	# body/weapon/cape pose and native coordinate system. Only the head
	# cache identity incorporates the action frame.
	cyn_idle_clip=""
	cyn_idle_frame=0
	if CynocephalusArt.IDLE_CLIPS.has(clip):
		if CynocephalusArt.active(look):
			cyn_idle_clip=clip
			cyn_idle_frame=clampi(frame,0,CynocephalusArt.IDLE_CLIPS[clip]-1)
		clip="Idle"
		frame=0
	skeleton_assembly=1.
	if skeletal() and clip in ["Reanimate","Fall"]:
		skeleton_assembly=clampf(float(frame)/13.,0.,1.) if clip=="Reanimate" else 1.-clampf(float(frame)/7.,0.,1.)
		clip="Idle"
		frame=0
	# Flame time is independent of the body animation (including stationary
	# guard, idle, and attack recovery). Other equipment ignores it.
	var ceremonial:bool=look.right_arm in ClericalArt.ITEMS or look.left_arm in ClericalArt.ITEMS
	var real_weapon:bool=look.right_arm in WEAPONS+["torch"] or look.left_arm in WEAPONS+["torch"]
	# Studio may browse arbitrary motions; a ceremonial-only outfit has
	# no strike or trail, even when a caller requests an attack clip.
	if ceremonial and not real_weapon and clip.trim_prefix("Air") in Blade.CLIPS+["Jab"]:
		clip="Idle"
		frame=0
	if clip=="AtEase" and not (look.right_arm in WEAPONS or look.left_arm in WEAPONS or ceremonial):clip="Idle"
	var devotional:=Devotion.CLIPS.has(clip)
	var lute_pose:=LuteArt.CLIPS.has(clip)
	var dying:=clip=="Fall"
	var resting:bool=(clip in REST_CLIPS and clip!="AtEase") or devotional or lute_pose or dying
	var next_flame:=TorchFlame.frame_at(clock) if (not resting or clip==Devotion.TAUNT) and "torch" in [look.right_arm,look.left_arm] else 0
	var next_censer:=ClericalArt.sway(clock) if not resting and clip not in CenserSwingArt.CLIPS and "censer" in [look.right_arm,look.left_arm] else 0
	var directed:Vector2=aim.normalized() if clip.ends_with("Jab") and (look.left_arm in AIMED_WEAPONS or look.right_arm in AIMED_WEAPONS) else Vector2.ZERO
	var final_settle:=clampf(settle,0.,1.) if clip.ends_with("Jab") and frame==13 and directed!=Vector2.ZERO else 1.
	var reflected:bool=not resting and (look.right_arm in SHIELDS or (look.left_arm in WEAPONS and look.right_arm not in WEAPONS) or (look.left_arm=="torch" and look.right_arm not in WEAPONS) or (look.left_arm in ClericalArt.ITEMS and look.right_arm not in WEAPONS+["torch"]+ClericalArt.ITEMS))
	if legacy_normal_shading!=cached_legacy_normal_shading:
		sheets.clear()
		alternate_sheets.clear()
		cached_legacy_normal_shading=legacy_normal_shading
		cached_reflection=reflected
	elif not legacy_normal_shading and reflected!=cached_reflection:
		var old_bank:=sheets
		sheets=alternate_sheets
		alternate_sheets=old_bank
		cached_reflection=reflected
	# Crest registration replaces the image objects, even for an edited existing ID.
	var crest_revision:Array=[]
	if look.crest!="" and Heraldry.resolve(look.crest)==look.crest:
		var record:=Heraldry.design(look.crest)
		for field:String in ["shield","cloth","breast","cape","cape_field","surcoat_charge_front","surcoat_charge_back"]:
			var image:Image=record[field]
			crest_revision.append(image.get_instance_id())
		crest_revision.append(record.dye)
		crest_revision.append(record.simple_surcoat_dye)
		crest_revision.append(record.get("base_field_dye",record.simple_surcoat_dye))
	var serialized:=_serialized_pose_state()
	var appearance:PackedByteArray=serialized[0]
	var palette:PackedByteArray=serialized[1]
	var state := [clip,frame,heading,throw_flask if clip in THROW_CLIPS else "",skeleton_assembly,appearance,next_flame,next_censer,sword_tatter_percent,lantern_lit,lantern_mounted,charged_mace,directed,final_settle,legacy_normal_shading,crest_revision,palette,share_parts,mounted_heading,mount_stirrups,mount_cape_frame if CapeArt.active(look) or CloakArt.active(look) else -1]
	if not build_trail:state.append("held-no-trail")
	var dog_pose:=CynocephalusArt.idle_pose_key(cyn_idle_clip,cyn_idle_frame)
	if not dog_pose.is_empty():state.append(dog_pose)
	if AngelArt.active(look):state.append(angel_wing_phase)
	if state==last:
		if build_charge_wake and charge_wake_deferred: _finish_charge_wake()
		return false
	last=state
	profile_pose_revision+=1
	profile_visible_item.clear()
	profile_item=""
	profile_hand=0
	if mounted_heading==4 and look.right_arm in POLE_WEAPONS or mounted_heading==0 and look.left_arm in POLE_WEAPONS:
		profile_item="polearm"
		profile_hand=1 if mounted_heading==4 else -1
	elif heading==4 and look.right_arm=="crozier" or heading==0 and look.left_arm=="crozier":
		profile_item="crozier"
		profile_hand=1 if heading==4 else -1
	rendered_aim=directed
	rendered_settle=final_settle
	charge_wake_deferred=false
	flame_frame=next_flame
	censer_sway=next_censer
	clerical_arm_poses.clear()
	censer_cores.clear()
	wicks.clear()
	torch_cores.clear()
	self_light_cores.clear()
	mounted_wick=Vector2.INF
	# Solve handedness in one canonical pose space. Reflect the heading and
	# reverse swing azimuth together to retain the original world-space sweep.
	mirror=reflected
	primary="" if resting and clip!=Devotion.TAUNT else (look.left_arm if mirror else look.right_arm)
	secondary="" if resting and clip!=Devotion.TAUNT else (look.right_arm if mirror else look.left_arm)
	# Ceremonial implements have carry/at-ease only, never a raised taunt.
	if clip==Devotion.TAUNT:
		if primary in ClericalArt.ITEMS:primary=""
		if secondary in ClericalArt.ITEMS:secondary=""
	thrust_aim=Vector2(-directed.x,directed.y) if mirror else directed
	thrust_settle=final_settle
	raised_mask=int(look.raise)
	var common_context:=[mirror,legacy_normal_shading,origin,palette,CynocephalusArt.active(look),skeletal(),AngelArt.active(look)]
	var complete_context:=[common_context,appearance,crest_revision,lantern_lit,lantern_mounted,primary,secondary,raised_mask,share_parts]
	if complete_context!=part_context:
		part_common_context=common_context
		part_context=complete_context
		part_context_generation+=1
		part_bindings.clear()
	if mirror:
		heading=posmod(4-heading,8)
		if raised_mask in [1,2]: raised_mask=3-raised_mask
		var base:=clip.trim_prefix("Air")
		if REVERSED.has(base): clip=clip.trim_suffix(base)+REVERSED[base]
	key=Vector3i(CLIPS.size()+REST_CLIPS.size()+GROUND_CLIPS.size()+THROW_CLIPS.find(clip) if clip in THROW_CLIPS else CLIPS.size()+REST_CLIPS.size()+GROUND_CLIPS.keys().find(clip) if clip in GROUND_CLIPS else CLIPS.size()+REST_CLIPS.keys().find(clip) if clip in REST_CLIPS else CLIPS.keys().find(clip),frame,heading)
	if devotional:key=Vector3i(CLIPS.size()+REST_CLIPS.size()+GROUND_CLIPS.size()+THROW_CLIPS.size()+Devotion.CLIPS.keys().find(clip),frame,heading)
	if lute_pose:key=Vector3i(CLIPS.size()+REST_CLIPS.size()+GROUND_CLIPS.size()+THROW_CLIPS.size()+Devotion.CLIPS.size()+LuteArt.CLIPS.keys().find(clip),frame,heading)
	if clip in CenserSwingArt.CLIPS:key=Vector3i(CLIPS.size()+REST_CLIPS.size()+GROUND_CLIPS.size()+THROW_CLIPS.size()+Devotion.CLIPS.size()+LuteArt.CLIPS.size()+CenserSwingArt.CLIPS.find(clip),frame,heading)
	pixels.fill(Color.TRANSPARENT)
	relief.fill(Color.TRANSPARENT)
	visible_stamps.clear()
	strike_ink.clear()
	shield_visible.clear()
	shield_face_pixels.clear()
	trail_front_shield=false
	depth_layer=BODY_LAYER
	if lute_pose:lute_dress(clip,frame,heading*2)
	elif devotional:devotional_dress(clip,frame,heading*2)
	elif dying: rest_dress(fall_joints(frame,heading*2,false,false,"angel" if AngelArt.active(look) else "cynocephalus" if CynocephalusArt.active(look) else "male"))
	elif resting: rest_dress(rest_joints(clip,frame,heading*2))
	else: pose(clip,frame,heading*2)
	if dying:Devotion.clean_death_fragments(pixels,relief)
	detail.fill(Color.TRANSPARENT)
	for at in visible_stamps:
		for i in 4:
			detail.set_pixelv(at*2+Vector2i(i%2,i/2),visible_stamps[at][i])
	if mirror: detail.flip_x()
	# The doubled crest plane is a CPU diagnostic only. Native pigment is
	# already complete; no renderer samples a separate detail texture.
	split_sword_sweep=j.cut and primary=="sword" and j.clip!="Jab"
	# Authored headings, not the mouse angle, determine sprite depth.
	# Keep the separate hit/contact masks unchanged. Reflect the render
	# plane with the exact same transform as the assembled actor.
	trail_front_shield=split_sword_sweep and j.fore.y>.3 and secondary in SHIELDS
	if trail_front_shield:
		shield_cover_mask.fill(Color.BLACK)
		for p:Vector2i in shield_face_pixels:
			var at:=Vector2i(shield_cover_mask.get_width()-1-p.x,p.y) if mirror else p
			shield_cover_mask.set_pixelv(at,Color.WHITE)
		shield_cover_texture.update(shield_cover_mask)
	weathered_mace_sweep=j.cut and primary in ["mace","battle_axe","halberd"] and j.clip!="Jab"
	tip_only_sweep=j.cut and primary in HEAD_WEAPONS and j.clip!="Jab"
	mace_samples.clear()
	if j.cut:
		if not build_trail:
			# Held mounted polearms use an independent physical corridor.
			# The invisible ribbon must not consume raster or GPU uploads.
			spark.fill(Color.TRANSPARENT)
			sweep_pigments=spark
		elif j.clip=="Jab": _paint_thrust()
		elif split_sword_sweep: _prepare_sword_sweep()
		elif tip_only_sweep:
			_prepare_head_sweep(build_charge_wake)
		else: _paint_sweep()
	if mirror:
		pixels.flip_x()
		relief.flip_x()
		if j.cut and build_trail: spark.flip_x()
		if split_sword_sweep:
			sword_regions.flip_x()
			sweep_pigments.flip_x()
		elif tip_only_sweep and primary in CHARGED_HEAD_WEAPONS and charged_mace and not charge_wake_deferred:
			sweep_pigments.flip_x()
		for i in wicks.size(): wicks[i].x=-wicks[i].x
		for hand in torch_cores: torch_cores[hand].x=-torch_cores[hand].x
		for hand in censer_cores:censer_cores[hand].position.x=-censer_cores[hand].position.x
		for hand in self_light_cores: self_light_cores[hand].x=-self_light_cores[hand].x
		if mounted_wick.is_finite(): mounted_wick.x=-mounted_wick.x
	if mounted_wick.is_finite():
		var at:=Vector2i(Vector2(ANCHOR)+mounted_wick.floor())
		if relief.get_pixelv(at).b>.99: wicks.append(mounted_wick)
		else: mounted_wick=Vector2.INF
	# Only emit from a core actually visible after all body layers composite.
	for hand in torch_cores.keys():
		var at:=Vector2i(Vector2(ANCHOR)+Vector2(torch_cores[hand]).floor())
		if not Rect2i(Vector2i.ZERO,relief.get_size()).has_point(at) or relief.get_pixelv(at).b<.99:
			torch_cores.erase(hand)
	if j.cut and build_trail:
		if charge_wake_deferred:
			# Actual head contact remains available; this temporary core
			# is never presented as the full charged effect.
			sweep_pigments=spark
		else:
			if not split_sword_sweep and not (tip_only_sweep and primary in CHARGED_HEAD_WEAPONS and charged_mace): sweep_pigments=spark
			sweep_texture.update(sweep_pigments)
	_build_mounted_shield_overlay()
	art.update(pixels)
	spec.update(relief)
	return true

func _build_mounted_shield_overlay()->void:
	mounted_shield_box=Rect2i()
	if not ((mounted_heading==3 and look.left_arm in SHIELDS) or (mounted_heading==1 and look.right_arm in SHIELDS)):return
	if shield_face_pixels.is_empty():return
	# Reflected poses keep a canonical coverage map. The visible pigment
	# and material are already reflected, and strike crossings erased.
	var points:=PackedVector2Array()
	for raw:Vector2i in shield_face_pixels:
		var p:=Vector2i(pixels.get_width()-1-raw.x,raw.y) if mirror else raw
		if pixels.get_pixelv(p).a<.99:continue
		var cell:=Rect2i(p,Vector2i.ONE)
		mounted_shield_box=mounted_shield_box.merge(cell) if mounted_shield_box.has_area() else cell
		points.append(Vector2(p))
	if not mounted_shield_box.has_area():return
	var ink:=Image.create_empty(mounted_shield_box.size.x,mounted_shield_box.size.y,false,Image.FORMAT_RGBA8)
	var mat:=Image.create_empty(ink.get_width(),ink.get_height(),false,Image.FORMAT_RGBA8)
	for point:Vector2 in points:
		var p:=Vector2i(point)
		var at:=p-mounted_shield_box.position
		ink.set_pixelv(at,pixels.get_pixelv(p))
		mat.set_pixelv(at,relief.get_pixelv(p))
	mounted_shield_pixels=ink
	mounted_shield_material=mat
	if mounted_shield_art==null or Vector2i(mounted_shield_art.get_size())!=mounted_shield_box.size:
		mounted_shield_art=ImageTexture.create_from_image(ink)
		mounted_shield_spec=ImageTexture.create_from_image(mat)
	else:
		mounted_shield_art.update(ink)
		mounted_shield_spec.update(mat)

func mounted_shield_rect(foot:Vector2)->Rect2:
	return Rect2(foot.snapped(Vector2(2,2))+(Vector2(mounted_shield_box.position)-Vector2(ANCHOR))*2.,Vector2(mounted_shield_box.size)*2.)

func _fine_stamp(at:Vector2,rows:Array,flip:int,width:float,far:bool)->void:
	if look.head!=FineArmorArt.HELMET and look.chest!=FineArmorArt.PLATE:return
	var kind:=""
	if look.head==FineArmorArt.HELMET and rows in [HELM,PROFILE,QUARTER,BACK]:kind="helmet"
	elif look.chest==FineArmorArt.PLATE:
		if rows in [PLATE,EASE_PLATE_FRONT,EASE_PLATE_BACK,EASE_PLATE_PROFILE]:kind="plate"
		elif rows==PAULDRON:kind="shoulder"
		elif rows==KNEE:kind="knee"
	if kind!="":
		FineArmorArt.paint_stamp(sheet,surface,origin,at,rows,flip,width,kind,j.fore,mirror,far)

func stamp(p:Vector2,rows:Array,flip:=1,width:=1.,shade:=false)->void:
	# Leave pose-specific planted artwork, heraldry, grip, visor apertures,
	# fine shield lips, wood and non-metal stamps exactly as authored.
	if legacy_normal_shading or j.get("clip","")=="AtEase" or rows not in [HELM,PROFILE,QUARTER,BACK,PLATE,PAULDRON,KNEE]:
		super(p,rows,flip,width,shade)
		_fine_stamp(p,rows,flip,width,shade)
		return
	var source:=rows
	if rows==PLATE:
		if j.fore.y<-.3: source=REAR_PLATE
		elif absf(j.fore.x)>.95: source=PROFILE_PLATE
	# Anatomical shape turns with the rig; illumination does not. Repaint
	# native palette steps in local projected coordinates before composing,
	# preserving material tags, transparent cells and cavity/surcoat inks.
	var h:int=source.size()
	var w:int=source[0].length()
	var target:=roundi(w*width)
	for y in h:
		for x in target:
			var index:=floori((x+.5)*w/target)
			var original:String=rows[y][index]
			# South breastplate has one recessed axilla texel on the old
			# even-width stamp. Fill its mirrored partner at the same height.
			if rows==PLATE and j.fore.y>.999 and y==8 and index==w-1:original="n"
			if original==".": continue
			var code:String=source[y][index]
			if code==".": code=original
			if code==".": continue
			var screen_x:=float(x+.5)/target
			if flip<0: screen_x=1.-screen_x
			if mirror: screen_x=1.-screen_x
			# Retain material edges and hard recessed apertures as drawn,
			# but derive highlight ridges from screen-space left.
			var rank:=RAMP.find(code)
			if rank>=1:
				var upper:=1.-float(y)/maxf(1.,h-1.)
				var old_left:=float(x+.5)/target
				# Correct the authored left-side ramp for mirrored panels;
				# a stronger upper shoulder glint provides curved volume.
				var direction:=roundi((old_left-screen_x)*2.8)
				var ridge:=1 if screen_x<.40 and upper>.48 and rank>=2 else 0
				var recess:=-1 if screen_x>.72 and upper<.62 and rank>=2 else 0
				rank=clampi(rank+direction+ridge+recess,1,6)
				code=RAMP[rank]
			if shade:
				code={"h":"p","l":"m","p":"t","m":"s","t":"n","g":"o","w":"m"}.get(code,code)
			var point:=p+Vector2((x-target/2)*flip,y-h/2)
			pixel(point,code)
			if not fabric:
				if shade: original={"h":"p","l":"m","p":"t","m":"s","t":"n","g":"o","w":"m"}.get(original,original)
				surface.set_pixelv(origin+Vector2i(point.round()),metal[original])
	_fine_stamp(p,rows,flip,width,shade)

func limb(a:Vector2,b:Vector2,far:bool)->void:
	if legacy_normal_shading or j.get("clip","")=="AtEase":
		super(a,b,far)
		return
	# Full left/right stroke footprint remains unchanged. Place the metal
	# ridge (or dyed sleeve's brighter fabric thread) on screen left.
	var lit:=Vector2.RIGHT if mirror else Vector2.LEFT
	var dark:=-lit
	stroke(a,b,"n",3)
	stroke(a+dark,b+dark,"s" if far else "n")
	stroke(a,b,"s" if far else "t")
	stroke(a+lit,b+lit,"t" if far else "m")
	stroke(a+lit,a.lerp(b,.43)+lit,"m" if far else "p")
	pixel(a.lerp(b,.64)+lit,"s")

func pixel(p: Vector2,code: String) -> void:
	if not fabric:
		super(p,code)
		return
	var tone: float=float(code)*.21 if code.is_valid_int() else colors[code].v
	var pigment:=dye
	if skin_layer:
		# Dye only pixels already occupied by the pelvis and upper thighs.
		var local:=Vector2i(p.round())-Vector2i(j.hip.round())
		if local.y>=-1 and local.y<=2 and absi(local.x)<=4:
			pigment=Color("4c3021") if look.skin==0 else Color("fff7df")
	var color := pigment*(.24+tone*1.22)
	color.a=1.
	sheet.set_pixelv(origin+Vector2i(p.round()),color)
	surface.set_pixelv(origin+Vector2i(p.round()),Color(.018,.28,0.))

func part(name: String,draw: Callable,color := Color.WHITE,cloth := false,shield_part:=false) -> void:
	var profile_part:bool=profile_hand!=0 and name.begins_with("heldarm%d"%(profile_hand*(-1 if mirror else 1))) and (name.contains("spear") or name.contains("halberd") if profile_item=="polearm" else name.contains("crozier"))
	if mounted_heading>=0 and (CapeArt.active(look) or CloakArt.active(look)) and (name.begins_with("cape back") or name.begins_with("upper") or name.begins_with("near shield arm")):
		name+="#cape-riding%d:%d"%[mounted_heading,mount_cape_frame]
	var id := name+"@"+color.to_html()+("ease"+str(mirror) if j.clip=="AtEase" else "")
	var transient:bool=name.begins_with("heldarm1") and j.clip=="Jab" and primary in AIMED_WEAPONS
	var page:Parts
	if transient:
		# Only the thrust weapon pixels depend on the exact mouse angle;
		# recycle a one-part page without retaining infinitely many angles.
		if aimed_part==null: aimed_part=Parts.new()
		page=aimed_part
		page.frames.clear()
		page.cursor=Vector2i.ZERO
		page.bottom=0
	else:
		# Same outfit/lighting/hand state and local name: do not hash the
		# complete variant key for every limb on every animation frame.
		if sheets.has(id) and part_bindings.get(id,-1)==part_context_generation and sheets[id].identity[1]==color and sheets[id].identity[2]==cloth:
			page=sheets[id]
		else:
			var identity:=_shared_identity(name,color,cloth)
			if share_parts:
				if shared_pages.has(identity):
					page=shared_pages[identity]
				else:
					page=Parts.new()
					page.shared=true
					page.identity=identity
					shared_pages[identity]=page
					shared_bytes+=page.byte_size()
					shared_tick+=1
					page.last_touch=shared_tick
					_prune_part_pages(identity)
			else:
				if sheets.has(id) and not sheets[id].shared and sheets[id].identity==identity:page=sheets[id]
				else:
					page=Parts.new()
					page.identity=identity
			if not sheets.has(id) and sheets.size()+alternate_sheets.size()>=48:
				if not alternate_sheets.is_empty():alternate_sheets.erase(alternate_sheets.keys()[0])
				else:
					part_bindings.erase(sheets.keys()[0])
					sheets.erase(sheets.keys()[0])
			sheets[id]=page
			part_bindings[id]=part_context_generation
		if share_parts:
			shared_tick+=1
			page.last_touch=shared_tick
	if share_parts and not transient:
		if page.frames.has(key):shared_hits+=1
		else:shared_misses+=1
	if not page.frames.has(key):
		sheet.fill(Color.TRANSPARENT)
		surface.fill(Color.TRANSPARENT)
		dye=color
		fabric=cloth
		skin_layer=name in ["body","legs"] or name.begins_with("ride bare") or name.begins_with("ride outer bare")
		stamps={}
		draw.call()
		skin_layer=false
		fabric=false
		if not cloth and color!=Color.WHITE:
			var preserve_inlay:bool=look.chest==FineArmorArt.PLATE or look.head==FineArmorArt.HELMET
			var box:=sheet.get_used_rect()
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var c:=sheet.get_pixel(x,y)
					if c.a>0. and (not preserve_inlay or not FineArmorArt.is_inlay(surface.get_pixel(x,y))):sheet.set_pixel(x,y,c*color)
		if j.has("bow") and (Devotion.upper_part(name) or (j.get("death",false) and name.begins_with("angel white robe"))):
			Devotion.warp(sheet,surface,origin,j.bow,Devotion.head_part(name))
			stamps.clear()
		var before:=page.byte_size()
		page.add(key,sheet,surface)
		page.frames[key].append(stamps)
		if share_parts and not transient:
			shared_bytes+=page.byte_size()-before
			if page.byte_size()>before:_prune_part_pages(page.identity)
	var cell: Array=page.frames[key]
	if skeleton_assembly<1.:
		_assembly_part(page,cell,name)
		return
	var covered:=Rect2i(cell[1],cell[0].size)
	# Fall warps cached upper-body plates into their physical collapsed
	# silhouette. Clip neckwear only after that projection, to the actual
	# assembled chest, not to the unrelated upright source coordinates.
	# This operation stays out of the shared part cache so a different
	# coat or a different render order cannot leave a detached jewel.
	if j.get("death",false) and name.begins_with("worn ") and not skeletal():
		for y in range(covered.position.y,covered.end.y):
			for x in range(covered.position.x,covered.end.x):
				var at:=Vector2i(x,y)
				var src:Vector2i=at-covered.position+cell[0].position
				if pixels.get_pixelv(at).a>0. and page.ink.get_pixelv(src).a>0.:
					pixels.set_pixelv(at,page.ink.get_pixelv(src))
					relief.set_pixelv(at,page.map.get_pixelv(src))
					visible_stamps.erase(at)
		return
	for at in visible_stamps.keys():
		if covered.has_point(at) and page.ink.get_pixelv(at-covered.position+cell[0].position).a>0.:
			visible_stamps.erase(at)
	visible_stamps.merge(cell[2],true)
	pixels.blit_rect_mask(page.ink,page.ink,cell[0],cell[1])
	relief.blit_rect_mask(page.map,page.ink,cell[0],cell[1])
	if profile_part:
		for y in range(covered.position.y,covered.end.y):
			for x in range(covered.position.x,covered.end.x):
				var at:=Vector2i(x,y)
				var src:Vector2i=at-covered.position+cell[0].position
				if page.ink.get_pixelv(src).a>0.:
					profile_visible_item[at]=[page.ink.get_pixelv(src),page.map.get_pixelv(src)]
	elif not profile_visible_item.is_empty():
		for at:Vector2i in profile_visible_item.keys():
			if covered.has_point(at) and page.ink.get_pixelv(at-covered.position+cell[0].position).a>0.:
				profile_visible_item.erase(at)
	if shield_part:
		for y in range(covered.position.y,covered.end.y):
			for x in range(covered.position.x,covered.end.x):
				var at:=Vector2i(x,y)
				if page.ink.get_pixelv(at-covered.position+cell[0].position).a>0.:
					shield_face_pixels[at]=true
	elif not shield_face_pixels.is_empty():
		for at:Vector2i in shield_face_pixels.keys():
			if covered.has_point(at) and page.ink.get_pixelv(at-covered.position+cell[0].position).a>0.:
				shield_face_pixels.erase(at)
	if strike_depth and (depth_layer!=BODY_LAYER or not shield_visible.is_empty()):
		for y in range(covered.position.y,covered.end.y):
			for x in range(covered.position.x,covered.end.x):
				var at:=Vector2i(x,y)
				var src:Vector2i=at-covered.position+cell[0].position
				var pigment:=page.ink.get_pixelv(src)
				if pigment.a==0.: continue
				if depth_layer==SHIELD_LAYER:
					shield_visible[at]=true
				else:
					shield_visible.erase(at)
					if depth_layer==STRIKE_LAYER:
						strike_ink[at]=[pigment,page.map.get_pixelv(src)]

# Grounded rigid bone/gear fragments travel from the compact heap back
# to their actual selected Wardrobe part anchors; no fixed sword or shield
# sheet is substituted. Reverse the same motion for collapse.
func _assembly_part(page:Parts,cell:Array,name:String)->void:
	var region:Rect2i=cell[0]
	if not region.has_area():return
	var dimensions:=Vector2(region.size)
	var center:=Vector2(cell[1])+dimensions*.5
	var seed:=posmod(hash(name),367)
	var delay:=clampf((float(ANCHOR.y)-center.y)*.012,0.,.42)
	var progress:=clampf((skeleton_assembly-delay)/(1.-delay),0.,1.)
	progress=progress*progress*(3.-2.*progress)
	var base_angle:float=(1. if seed%2==0 else -1.)*(PI*.5 if dimensions.y>dimensions.x*1.35 else .32)
	var flat:=1.
	if name.begins_with("held") or name.begins_with("east front bowl") or name.begins_with("rear bowl"):
		# Orient long held weapons by their actual major axis, not the shape
		# of the rectangular atlas cell; shields lie face-up in the heap.
		var xx:=0.;var yy:=0.;var xy:=0.
		for sy in region.size.y:
			for sx in region.size.x:
				if page.ink.get_pixelv(region.position+Vector2i(sx,sy)).a<=0.:continue
				var q:=Vector2(sx,sy)-dimensions*.5
				xx+=q.x*q.x;yy+=q.y*q.y;xy+=q.x*q.y
		var inertia:=sqrt(pow(xx-yy,2.)+4.*xy*xy)/maxf(1.,xx+yy)
		if inertia>.55:base_angle=-.5*atan2(2.*xy,xx-yy)+(.12 if seed%2==0 else -.12)
		else:flat=lerpf(.43,1.,progress)
	var angle:=base_angle*(1.-progress)
	var half_height:float=(absf(sin(angle))*dimensions.x+absf(cos(angle))*dimensions.y)*.5*flat
	var half_width:float=(absf(cos(angle))*dimensions.x+absf(sin(angle))*dimensions.y)*.5
	var visible_bottom:=-INF
	for sy in region.size.y:
		for sx in region.size.x:
			if page.ink.get_pixelv(region.position+Vector2i(sx,sy)).a>0.:
				visible_bottom=maxf(visible_bottom,(Vector2(sx+.5,sy+.5)-dimensions*.5).rotated(angle).y*flat+.5)
	if not is_finite(visible_bottom):return
	var scatter:=float(seed%19)-9.
	if name.begins_with("held") or name.begins_with("east front bowl") or name.begins_with("rear bowl"):
		var shield_fragment:=name.contains("shield") or name.contains("buckler") or name.contains("bowl")
		scatter=12. if shield_fragment else -10.
	var ground:=Vector2(ANCHOR)+Vector2(scatter,float(seed%5)-2.-visible_bottom)
	var place:=ground.lerp(center,progress)
	var box:=Rect2i(Vector2i((place-Vector2(half_width,half_height)-Vector2.ONE).floor()),Vector2i((Vector2(half_width,half_height)*2.+Vector2.ONE*2.).ceil()))
	box=box.intersection(Rect2i(Vector2i.ZERO,pixels.get_size()))
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var local:=Vector2(x,y)+Vector2(.5,.5)-place
			local.y/=flat
			var src:=Vector2i((local.rotated(-angle)+dimensions*.5).floor())
			if not Rect2i(Vector2i.ZERO,region.size).has_point(src):continue
			src+=region.position
			var ink:=page.ink.get_pixelv(src)
			if ink.a<=0.:continue
			pixels.set_pixel(x,y,ink)
			relief.set_pixel(x,y,page.map.get_pixelv(src))

# A weapon passing across a visible shield must cover its paint and relief
# together, including the half-texel heraldry; never resurrect a hidden crest.
func resolve_strike_depth() -> void:
	if not strike_depth: return
	for at in shield_visible:
		if not strike_ink.has(at): continue
		var layer:Array=strike_ink[at]
		pixels.set_pixelv(at,layer[0])
		relief.set_pixelv(at,layer[1])
		visible_stamps.erase(at)
		shield_face_pixels.erase(at)

func ease_light_x()->float:
	return 1. if mirror else -1.

# Solid native plates and connected, screen-lit limbs. All colors remain
# the existing Wardrobe ramps/material encoding, never a post-render tint.
func ease_limb(a:Vector2,b:Vector2,far:bool)->void:
	var light:=Vector2(ease_light_x(),0)
	stroke(a,b,"s",3)
	stroke(a,b,"t" if not far else "s")
	stroke(a+light,b+light,"m" if not far else "t")
	stroke(a+light,a.lerp(b,.40)+light,"p" if not far else "m")
	stroke(a-light,b-light,"s" if not far else "n")

func ease_stamp(at:Vector2,rows:Array,flip:=1,width:=1.,far:=false)->void:
	var h:=rows.size()
	var w:int=rows[0].length()
	var target:=roundi(w*width)
	for y in h:
		for i in target:
			var code:String=rows[y][floori((i+.5)*w/target)]
			if code==".":continue
			var x:float=float((i-target/2)*flip)
			if code in ["t","m","p","l","h"]:
				# Retain a continuous upper-left broad reflection and two
				# levels below it rather than reflecting old baked highlights.
				var level:=3+int(x*ease_light_x()>=0)+int(y<maxi(2,h/3))-int(y>=h*.72)-int(far)
				code="knstmplh"[clampi(level,2,6)]
			pixel(at+Vector2(x,y-h/2),code)
	_fine_stamp(at,rows,flip,width,far)

func ease_foot_across()->Vector2:
	var across:=Vector2(j.right.x*3.8,j.right.y*1.6)
	if absf(across.x)<1.6:across.x=signf(j.fore.x)*1.6
	return across

func ease_foot_contact(side:int)->Vector2:
	return Vector2(0,-2.5)+ease_foot_across()*side

func ease_legs()->void:
	var across:=ease_foot_across()
	var near:int=j.near
	for side in [-near,near]:
		var foot:Vector2=ease_foot_contact(side)
		var root:Vector2=j.hip+across*side*.53
		var knee:=root.lerp(foot,.53)+Vector2(j.fore.x*.35,0)
		var ankle:Vector2=foot+Vector2.UP
		var toe:Vector2=foot+Vector2(j.fore.x*2.1,j.fore.y*.55)
		var far:bool=side!=near
		if bare_bone_legs():
			bone_leg(root,knee,ankle,toe,far)
			continue
		ease_limb(root,knee,far)
		ease_limb(knee,ankle,far)
		if j.fore.y>.1 or absf(j.fore.x)>.95:ease_stamp(knee,KNEE,1,1.,far)
		else:stroke(knee+Vector2(ease_light_x(),0),knee-Vector2(ease_light_x(),0),"t" if far else "m")
		stroke(ankle,toe,"s",2)
		stroke(ankle+Vector2(ease_light_x(),0),toe,"m" if not far else "t")
		pixel(toe,"t")

func _mounted_axis()->Vector2:
	var axis:=Vector2.from_angle(mounted_heading*TAU/8.)
	if mirror:axis.x*=-1.
	return axis

func ride_legs(front_only:=false)->void:
	# Read the exact stirrup projections of the baked 3D saddle. The legs
	# remain anchored to those irons even while the rider aims independently.
	var axis:=_mounted_axis()
	var fore:=axis*Vector2(1.,.51)
	var across:=Vector2(-axis.y,axis.x)*Vector2(1.,.51)
	var feet:=mount_stirrups.duplicate()
	if feet.size()!=2:
		feet=PackedVector2Array([Vector2(0,-6.)+fore*1.7-across*7.,Vector2(0,-6.)+fore*1.7+across*7.])
	elif mirror:
		feet[0]=Vector2(-feet[0].x,feet[0].y)
		feet[1]=Vector2(-feet[1].x,feet[1].y)
	var middle:Vector2=(feet[0]+feet[1])*.5
	var near:=0 if feet[0].y>feet[1].y else 1
	for index in [1-near,near]:
		var far:bool=index!=near and absf(axis.x)>.6
		if far:continue # the barrel hides the far calf in side and diagonal poses
		var ankle:Vector2=feet[index]-Vector2(0,1.)
		var spread:Vector2=ankle-middle
		var hip:Vector2=j.hip+spread*.39
		var knee:Vector2=hip.lerp(ankle,.60)+fore*3.1+spread*.25
		var toe:Vector2=ankle+fore*2.15+Vector2.DOWN*1.2
		if bare_bone_legs():
			bone_leg(hip,knee,ankle,toe,far,front_only)
			continue
		if not front_only:limb(hip,knee,far)
		else:knee=knee.lerp(ankle,.18)
		limb(knee,ankle,far)
		stroke(ankle,toe,"t",2)
		stroke(ankle+Vector2.LEFT,toe,"m" if not far else "s")
# The jump keeps its existing tucked knee and foot destinations; only the
# elongated upper leg starts higher. The lower legs retain their native
# plates and the same contact anchor as the man.
func air_legs(hip:Vector2,fore:Vector2,right:Vector2)->void:
	if bare_bone_legs():
		var side:=signf(fore.x) if absf(fore.x)>.1 else -signf(right.x)
		var near:=fore.y-right.y*.55>=0.
		for raised in [not near,near]:
			var far:bool=raised!=near
			var root:=hip+Vector2(side*2. if raised else -side*2.,right.y*.38)
			if not raised:leg(root,hip+Vector2(-side*(3.+2.*absf(fore.x)),13.),fore,far,.1)
			else:
				var knee:=hip+Vector2(side*(6.+2.*absf(fore.x)),fore.y-1.5)
				var heel:=hip+Vector2(side*(4.-3.*absf(fore.x)),7.)
				bone_leg(root,knee,heel,heel+Vector2(fore.x*2.,1.+fore.y),far)
		return
	if not CynocephalusArt.active(look) and not AngelArt.active(look):
		super(hip,fore,right)
		return
	var body_lift:=5. if AngelArt.active(look) else CYN_BODY_LIFT
	var flank:=Vector2(right.x,right.y*.38)
	var side:=signf(fore.x) if absf(fore.x)>.1 else -signf(right.x)
	var lead:=hip+Vector2(side*(6.+2.*absf(fore.x)),fore.y-1.5-body_lift*.5)
	var heel:=hip+Vector2(side*(4.-3.*absf(fore.x)),7.)
	var back:=hip+Vector2(-side*(3.+2.*absf(fore.x)),13.)
	var raised_near:=fore.y-right.y*.55>=0.
	var raised_hip:=hip+Vector2.UP*body_lift
	for raised in [not raised_near,raised_near]:
		var far:bool=raised!=raised_near
		if not raised:
			leg(raised_hip+Vector2(-side*2.,flank.y),back,fore,far,.1)
			continue
		var root:=raised_hip+Vector2(side*2.,-flank.y)
		limb(root,lead,far)
		stroke(root+Vector2.UP,lead+Vector2.UP,"s" if far else "m")
		limb(lead,heel,far)
		stamp(lead,KNEE,1,1.4,false)
		stroke(lead+Vector2.UP,lead+Vector2.UP+Vector2.LEFT,"l" if not far else "m")
		var toe:=heel+Vector2(fore.x*3.,2.+fore.y)
		stroke(heel,toe,"n",3)
		stroke(heel+Vector2.LEFT,toe,"t")
		pixel(heel+Vector2.LEFT,"m")

func skeletal()->bool:
	return bool(look.get("skeleton",false))

func bare_bones()->bool:
	return skeletal() and not look.tunic and visible_chest()==""

func bare_bone_legs()->bool:
	return skeletal() and not look.tunic and visible_chest() not in ["chestplate","reinforced_cuirass"]

# Native anatomical pigment and matching rough bone material; never use
# the nude human pelvis dye or clothing palette for bare bones.
func bone_pixel(p:Vector2,tone:int)->void:
	var at:=origin+Vector2i(p.round())
	if Rect2i(Vector2i.ZERO,sheet.get_size()).has_point(at):
		sheet.set_pixelv(at,BONE_RAMP[clampi(tone,0,4)])
		surface.set_pixelv(at,Color(.025,.40,.0,1.))

func bone_line(a:Vector2,b:Vector2,tone:int)->void:
	var steps:=maxi(1,ceili(a.distance_to(b)*1.5))
	for i in range(steps+1):bone_pixel(a.lerp(b,float(i)/steps),tone)

func bone_segment(a:Vector2,b:Vector2,far:bool,double:=false)->void:
	var left:=Vector2.RIGHT if mirror else Vector2.LEFT
	var shade:=2 if far else 3
	bone_line(a,b,shade)
	if double:
		# Two forearm/shin bones, separated at midshaft where pitch permits.
		var apart:=(b-a).orthogonal().normalized()
		if apart.length_squared()<.2:apart=left
		bone_line(a+apart,b+apart,shade-1)
	if not far and a.distance_to(b)>5.:
		bone_line(a.lerp(b,.12),a.lerp(b,.40),shade+1)
	for end in [a,b]:
		bone_pixel(end+left,mini(shade+1,4))
		bone_pixel(end-left,shade-1)
		bone_pixel(end,shade)

func bone_hand(p:Vector2,far:=false)->void:
	var left:=Vector2.RIGHT if mirror else Vector2.LEFT
	bone_line(p+Vector2.UP,p+Vector2.DOWN,2 if far else 3)
	bone_pixel(p+left,3)
	bone_pixel(p+Vector2.DOWN-left,1)

func bone_leg(root:Vector2,knee:Vector2,ankle:Vector2,toe:Vector2,far:bool,lower_only:=false)->void:
	if not lower_only:bone_segment(root,knee,far)
	bone_segment(knee,ankle,far,true)
	bone_line(ankle,toe,2 if far else 3)
	bone_pixel(toe+Vector2.LEFT,2)
	bone_pixel(ankle+Vector2.LEFT,3)

func bone_body()->void:
	var ribs:Vector2=j.torso
	var pelvis:Vector2=j.hip
	var across:Vector2=j.right
	var width:=maxf(.42,absf(across.x))
	var left:=Vector2.RIGHT if mirror else Vector2.LEFT
	var rear:bool=j.fore.y<-.3
	# Sternum/spine and arched, separated rib pairs, tapering toward waist.
	bone_line(ribs+Vector2.UP*3,pelvis,2)
	for y in range(0,7,2):
		var center:=ribs+Vector2(0,y)
		var radius:float=[3.,4.3,3.8,2.7][y/2]*width
		for side in [-1,1]:
			var edge:=center+Vector2(side*radius,across.y*side*1.1)
			var crest:=center.lerp(edge,.65)+Vector2.UP*.45
			bone_line(center+Vector2.DOWN*.8,crest,3 if side==int(left.x) else 2)
			bone_line(crest,edge,2 if side!=int(left.x) else 3)
		if rear:bone_pixel(center,4)
		elif absf(j.fore.x)<.8:bone_pixel(center+Vector2.DOWN,3)
	# Collar bones and pelvic girdle: visibly different from cylinders.
	for side in [-1,1]:
		var shoulder:Vector2=j.hand if side==1 else j.off
		bone_line(ribs+Vector2.UP*2,shoulder,3 if side==j.near else 2)
		bone_pixel(shoulder+left,3 if side==j.near else 1)
		if rear:
			bone_line(shoulder.lerp(ribs,.28)+Vector2.DOWN, ribs+across*side*1.6+Vector2.DOWN*2,2)
		var wing:Vector2=pelvis+across*side*2.7+Vector2.UP
		bone_line(pelvis+Vector2.UP*2,wing,3)
		bone_line(wing,pelvis+Vector2.DOWN*2,2)
		bone_pixel(wing+left,4 if side==j.near else 2)
	bone_pixel(pelvis+Vector2.UP,2)
	bone_pixel(pelvis+Vector2.DOWN*2,2)

func bone_neck()->void:
	bone_line(j.torso+Vector2.UP*2,j.neck,3)
	bone_pixel(j.neck+Vector2.DOWN,2)

func bone_skull(n:Vector2)->void:
	# Master plates share the rig's ordinary head anchor and native pitch.
	# Front/rear-quarter and profile are foreshortened rather than turning a face decal.
	var rear:bool=j.fore.y<-.35
	var profile:bool=absf(j.fore.x)>.95
	var diagonal:bool=absf(j.fore.x)>.35 and not profile
	var rows:Array
	if rear:
		rows=["..343..",".34432.","3443321","3433321",".33321.",".23231.","..22..."]
	elif profile:
		rows=[".343...", "34432..","344432.","3431043",".230233","..21032","...232."]
	elif diagonal:
		rows=["..343..",".34432.","3443321","3402032",".230232",".233321","..242.."]
	else:
		rows=["..343..",".34432.","3443321","3020202",".31013.",".33332.","..242.."]
	var flip:=1 if not (profile or diagonal) or j.fore.x>=0. else -1
	for y in rows.size():
		var row:String=rows[y]
		for x in row.length():
			if row[x]==".":continue
			var screen_x:float=float(x-3)*flip
			var tone:=int(row[x])
			if tone>=2 and (profile or diagonal) and flip==-1:
				tone=clampi(tone+int(screen_x<0.)-int(screen_x>0.),1,4)
			bone_pixel(n+Vector2(screen_x,y-3),tone)

func leg(root:Vector2,foot:Vector2,fore:Vector2,far:bool,crouch:float)->void:
	if not bare_bone_legs():
		super(root,foot,fore,far,crouch)
		return
	var knee:=root.lerp(foot,.5)+Vector2(fore.x*(1.3+2.6*crouch),fore.y-crouch)
	bone_leg(root,knee,foot+Vector2.UP,foot+Vector2(fore.x*2.,fore.y),far)

func legs() -> void:
	if mounted_heading>=0:
		ride_legs()
		return
	if j.clip=="AtEase":
		ease_legs()
		return
	if j.jump:
		air_legs(Vector2(0,-16.),j.fore,j.right)
		return
	var travel: Vector2=j.fore*j.gait*(5.2 if j.walk else 2.4)
	if j.side==12: travel*=.62
	for signum in [-j.near,j.near]:
		var toe: Vector2=Vector2(0,-2)+signum*(j.stance+travel)
		if j.walk or (j.guard and not j.clip in GROUND_CLIPS):
			toe+=Vector2.UP*maxf(0.,signum*cos(j.frame*TAU/8.))*(3. if j.walk else 1.5)
		var root: Vector2=j.hip+j.right*signum*2.2
		var foot: Vector2=toe+j.fore*j.fallen*6.
		if skin_layer and not skeletal():
			var thigh: Vector2=root.lerp(foot,.36)+Vector2(j.fore.x,j.fore.y*.6)
			stroke(root,thigh,"s",4)
			stroke(root+Vector2.LEFT,thigh+Vector2.LEFT,"t",2)
		leg(root,foot,j.fore,signum!=j.near,j.crouch)

# The torso narrows under the ribs. Outer layers replace hidden cloth
# rather than relying on independently rounded silhouettes to coincide.
const CHEST := [2,3,4,4,4,4,3,3,3,3,3,3,4,4,4,5,5,5,4]
const EASE_PLATE_FRONT := ["...ttt...","..ttmtt..",".ttmmttt.","stmmmttts","stmmmttts",".stmmtts.",".sttttts.","..sttts..","..tttts..","..ttstt..","..brorb..",".ttstttt.",".ttstttt.","sttstttts","sttstttts",".tts.stt.",".ts...st."]
const EASE_PLATE_BACK := ["...ttt...","..ttmtt..",".ttmtttt.","sttmtmtts","sttmtmtts",".ttmtmtt.",".ttmtmtt.","..tmtmt..","..ttttt..","..ttttt..","..brorb..",".ttttttt.",".ttttttt.","sttttttts","sttttttts",".tts.stt.",".ts...st."]
const EASE_PLATE_PROFILE := ["..ttt..",".ttmtt.",".ttmtt.","stmmtts","stmmtts",".ttmtts",".ttttts","..tttts","..ttts.","..ttts.","..bror.",".ttttt.",".ttttt.","sttttts","sttttts",".tt.tt.",".s...s."]
func ease_plate()->void:
	var profile:bool=absf(j.fore.x)>.95
	var rear:bool=j.fore.y<-.3
	var rows:Array=EASE_PLATE_PROFILE if profile else EASE_PLATE_BACK if rear else EASE_PLATE_FRONT
	var width:=.89 if absf(j.fore.x)>.3 and not profile else 1.
	ease_stamp(j.torso+Vector2(0,4),rows,j.flip,width)
	if rear and not profile:
		stroke(j.torso+Vector2(0,-1),j.torso+Vector2(0,4),"t")
		stroke(j.torso+Vector2(ease_light_x(),0),j.torso+Vector2(ease_light_x(),3),"p")
		stroke(j.torso+Vector2(-2,4),j.torso+Vector2(2,4),"t")
	# Screen-oriented shoulder/collar highlights and rear nape band.
	stroke(j.torso+Vector2(0,-2),j.neck,"s",3)
	stroke(j.torso+Vector2(ease_light_x(),-2),j.neck+Vector2(ease_light_x(),1),"t")

func body() -> void:
	if skeletal():
		bone_body()
		return
	# Follow the ribcage down to the actual hip joint, including attack lean.
	var ribs: Vector2=j.torso
	var hip: Vector2=j.hip
	for side in [-1,1]:
		stroke(hip,hip+j.right*side*2.2,"s",4)
		stroke(ribs,ribs+j.right*side*4.,"t",3)
	var rise:=maxi(1,roundi(hip.y-ribs.y))
	for y in range(-4,rise+4):
		var t:=clampf(float(y)/rise,0.,1.)
		var center:=ribs.lerp(hip,t)
		var w:=4 if y<4 else 3
		if y< -2 or y>=rise+3: w=2
		if absf(j.fore.x)>.95: w=maxi(2,w-1)
		for x in range(-w,w+1):
			var tone:=5-absi(x+1)/2-int(x==w)-int(y< -2)
			if y==3 or y==rise-2: tone-=1
			if y>=rise: tone-=int(abs(x)>1)
			if j.fore.y<-.4 and x==0: tone-=1
			pixel(Vector2(center.x+x,ribs.y+y),"knstmpl"[clampi(tone,1,6)])

func surcoat_dye() -> Color:
	return SurcoatArt.dye(look)

func tunic_dye()->Color:
	return NaturalCloth.finish(look.cloth,garment_id()==FineArt.TUNIC)

func coat(kind: String) -> void:
	var fine:=garment_id()==FineArt.TUNIC and kind in ["tunic","hem"]
	var mail := kind=="mail"
	var quilt := kind=="gambeson"
	var badge: Image
	# The top belt stitch is row 9. Reserve two rows below the visor,
	# keeping the hem of the front design flush with that stitch.
	var first_row:=0 if j.fore.y<-.3 else 2
	var design:Dictionary={}
	if kind=="surcoat" and SurcoatArt.type_for(look)==SurcoatArt.DETAILED:
		design=SurcoatArt.design(look)
		if not design.is_empty():badge=design.get("surcoat_charge_back" if first_row==0 else "surcoat_charge_front")
	var base:=dye
	var height := 15 if mail or quilt else 19
	# The layered gambeson hem and mail skirt are visible below the
	# overlying rings/cuirass rather than sharing an identical outline.
	if quilt and has_mail(): height=16
	if mail and visible_chest() in ["chestplate","reinforced_cuirass"]: height=18
	if kind=="surcoat": height=21
	for y in range(15 if kind=="hem" else 0,height):
		var w: int=CHEST[mini(y,18)]
		if quilt or mail or kind=="surcoat": w+=1
		if absf(j.fore.x)>.95 and w>2: w-=1
		if fine and y==height-1:w+=1
		for x in range(-w,w+1):
			if kind=="surcoat" and y>=15:
				# A front vent opens over the knees and turns with the body.
				var seam:=roundi(j.fore.x*w)
				if j.fore.y>.3 and absi(x-seam)<=(y-15)/3: continue
			var p: Vector2=j.torso+Vector2(x,y-4)
			if mounted_heading>=0 and y>=12:
				# Lower cloth folds over a bent thigh rather than standing straight.
				var axis:=_mounted_axis()
				p+=Vector2(axis.x*.36,-.31+axis.y*.13)*(y-12.)
			if j.get("rest",false) and y>=10:
				p+=(Vector2(0.,-(y-10)*(.65 if j.seated else .35))+Vector2(j.ground_fore)*(y-10)*.45)*float(j.rest_t)
			var tone:=clampi(5-absi(x+1)/2-int(y>7)-int(x==w)-int(y==0),1,6)
			if mail:
				# Alternating links follow the curved ribcage and drape.
				var course:=y+int(absi(x)>2)
				var link:=posmod(x+course/2,3)
				tone+=1 if link==0 and course%2==0 else -1 if link==1 else 0
				if y in [7,11,14]: tone-=1
			elif quilt:
				if posmod(x+y,4)==0 or posmod(x-y,4)==0: tone-=1
			elif kind=="surcoat" and y>10:
				var fold:=posmod(x+roundi(j.fore.x*2.),4)
				if fold==0: tone-=2
				if fold==1 or y==19: tone+=1
				if y==20: tone-=1
			else:
				if y>11 and (x+5)%4==1: tone-=1
				if y==17: tone+=1
			# Plain wool folds are softly shaded, not cut by a black panel.
			# Keep the dyed textile hue on both edges (also after mirroring).
			if kind in ["tunic","hem"]:
				tone=clampi(tone,3,6)
			var code: String="knstmplh"[clampi(tone,0,6)]
			var cloth_dye:=base
			if not design.is_empty():
				cloth_dye=SurcoatArt.field_color(design,base,SurcoatArt.field_u(x,w,j.right,mirror),(float(y)+.5)/height)
				dye=cloth_dye
			pixel(p,code)
			if fine:
				# Collar follows the foreshortened neck; the hem uses the
				# exact lower coat row in standing, seated and mounted poses.
				var cx:=roundi(j.fore.x*1.35)
				var collar:bool=(y==0 and abs(x-cx)<=2)
				if j.fore.y>=-.3 and not (j.has("bow") and j.bow.bend>.65 and j.fore.y>.3):
					# A shallow V trim continues below the head plate so
					# the collar remains legible even in the frontal view.
					collar=collar or (y in [1,2,3] and abs(x-cx)==2) or (y==4 and abs(x-cx)==1) or (y==5 and x==cx)
				if collar or y==height-1:
					var light_x:=x*(-1 if mirror else 1)
					FineArt.dot(sheet,surface,origin,p,2+int(light_x<0)-int(light_x>=2)-int(y==height-1 and posmod(x,4)==1))
			if badge!=null and y>=first_row and y<9:
				# Project the visible breast or back panel around the torso.
				# The rear panel turns the other way across a diagonal.
				var turn:=atan2(j.fore.x,j.fore.y)
				if j.fore.y<-.3: turn=wrapf(turn+PI,-PI,PI)
				# Keep one UV radius for the whole breast/back panel.
				# Using the changing garment row width moved the same
				# source column sideways on the diagonal views, splitting
				# narrow vertical charges at a chest contour step.
				var panel_radius:=4.5 if absf(j.fore.x)>.95 else 5.5
				var angle:=asin(clampf(float(x)/panel_radius,-.999,.999))-turn
				if absf(angle)<=PI/3.:
					var u:float=(.5+sin(angle)*.511111)*badge.get_width()
					var v:float=(y-first_row+.5)*badge.get_height()/float(9-first_row)
					_native_crest(origin+Vector2i(p.round()),badge,u,v,.24+colors[code].v*1.22,cloth_dye)
	dye=base

# Anatomically attached field colors across the whole garment. For a vertical
# division sample the camera-facing surface of a round torso: its visible
# right-hand half changes smoothly with the eight directions and is reversed
# on the back. Mirrored weapon handedness reflects pose space, not the arms.
func divided_dye(split:Dictionary,x:int,w:int,y:int,height:int) -> Color:
	if split.axis=="horizontal":
		return split.first if y*2<height else split.second
	var u:=clampf(float(x)/(w+.5),-.999,.999)
	var near:=sqrt(maxf(0.,1.-u*u))
	var body_right:Vector2=j.right
	var anatomical_right:=body_right.x*u+body_right.y*near
	if mirror: anatomical_right=-anatomical_right
	return split.first if anatomical_right>=0. else split.second

func belt() -> void:
	var p: Vector2=j.torso+Vector2(0,6)
	var w:=3 if absf(j.fore.x)>.95 else 4
	# Fine tunic has a narrow single-texel belt, not a gilded version of
	# the thick leather belt stroke. Other outer layers keep their belt.
	if garment_id()==FineArt.TUNIC and visible_chest()=="" and not look.surcoat:
		w-=1
		for x in range(-w,w+1):
			FineArt.dot(sheet,surface,origin,p+Vector2(x,0),2-int(x*(-1 if mirror else 1)>1),false,true)
		if j.fore.y>-.4:
			FineArt.dot(sheet,surface,origin,p+Vector2(roundf(j.fore.x*w),0),3,true)
		return
	stroke(p-Vector2(w,0),p+Vector2(w,0),"b",2)
	stroke(p-Vector2(w,0),p+Vector2(w,0),"r")
	if j.fore.y>-.4:
		pixel(p+Vector2(roundf(j.fore.x*w),0),"o")

func draw_coif(n:Vector2,flip:int,rear:bool,profile:bool)->void:
	part("coif",func():
		stamp(n,MAIL_BACK if rear else MAIL_OPEN,flip)
		if profile:
			stamp(n+Vector2(-2*flip,1),["tmt","sts","tst","sns","nsn"],flip)
		)

const EASE_NASAL_FRONT := ["...m...","..tmt..",".tmmtt.","tmmmmts","ttmmmtt","sstmtts"]
const EASE_NASAL_QUARTER := ["...m...","..tmtt.",".tmmtt.","tmmmtts","ttmttts","sstmtts"]
const EASE_NASAL_SIDE := ["..mm...",".tmmtt.",".tmmmtt","ttmmmts","tttmtts",".ssmtts"]
const EASE_NASAL_BACK := ["..mmm..",".tmmmtt","ttmmmtt","ttmmmtt","sttttts",".sttts."]
func ease_nasal(n:Vector2,flip:int,rear:bool,profile:bool)->void:
	var rows:Array=EASE_NASAL_BACK if rear else EASE_NASAL_SIDE if profile else EASE_NASAL_QUARTER if absf(j.fore.x)>.3 else EASE_NASAL_FRONT
	ease_stamp(n+Vector2(0,-3),rows,flip)
	if not rear:
		var bar:=n+Vector2(roundf(j.fore.x*2.5),-.5)
		stroke(bar,bar+Vector2.DOWN*2,"m")
		pixel(bar,"p")
	else:
		stroke(n+Vector2(-2,0),n+Vector2(2,0),"s")
		pixel(n+Vector2(ease_light_x(),0),"t")

func head() -> void:
	# In exact profile the wing roots sit behind the head's median plane.
	# Place the thin edge of the disc with the head, not behind the entire
	# near-wing projection (which formerly erased the halo when extended).
	if AngelArt.active(look) and absf(j.fore.x)>.95:draw_angel_halo(false)
	var staff_front:Dictionary=profile_visible_item.duplicate() if profile_item=="crozier" else {}
	# Deep forward flexion presents the crown and nape to an elevated
	# viewer. In frontal quarters the actual face points at the floor,
	# so it must not be visible as an upright face looking at the camera.
	if j.get("death",false):
		var old_fore:Vector2=j.fore
		var old_flip:int=j.flip
		j.fore=j.death_head_fore
		j.flip=1 if j.fore.x>=-.001 else -1
		paint_head()
		j.fore=old_fore
		j.flip=old_flip
	elif j.has("bow") and j.bow.bend>.65 and j.fore.y>.3:
		var old_fore:Vector2=j.fore
		var old_flip:int=j.flip
		j.fore=Vector2.UP
		j.flip=1
		paint_head()
		j.fore=old_fore
		j.flip=old_flip
	else:paint_head()
	# The upright far-side crook is held forward of the face in the
	# western profile (and the reflected eastern profile). Restore only
	# the already-visible shaft pixels obscured by the newly painted head;
	# never bring a staff through the torso, hand, or a later shield.
	for at:Vector2i in staff_front:
		if profile_visible_item.has(at):continue
		var cell:Array=staff_front[at]
		pixels.set_pixelv(at,cell[0])
		relief.set_pixelv(at,cell[1])
		visible_stamps.erase(at)
		profile_visible_item[at]=cell
	draw_angel_halo(true)

func paint_head() -> void:
	# Snap only the raster head, never the solved anatomy. The halo
	# uses this same rounded neck pivot and preserves the exact +5 lift.
	var continuous_neck:Vector2=j.neck
	if AngelArt.active(look):j.neck=continuous_neck.round()
	# The raised cloak and wicker screen are one native head layer.
	# Suppress its full cylinder before painting the closed wool shell.
	if not (CloakArt.raised(look) and top_head()=="beekeeper_hat"):paint_head_base()
	if CloakArt.raised(look):
		part("hood opening cloak "+str(top_head())+str(has_coif()),func():CloakArt.hood(sheet,surface,origin,j.neck,j.fore,look,false,mirror))
	j.neck=continuous_neck

func paint_head_base() -> void:
	if CynocephalusArt.active(look):
		var action_key:=CynocephalusArt.idle_pose_key(cyn_idle_clip,cyn_idle_frame)
		var head_key:="cynocephalus head" if action_key.is_empty() else "cynocephalus head:"+action_key
		part(head_key,func():CynocephalusArt.paint(sheet,surface,origin,j.neck,j.fore,mirror,cyn_idle_clip,cyn_idle_frame))
		return
	var n: Vector2=j.neck
	var flip: int=j.flip
	var rear: bool=j.fore.y<-.5
	var profile: bool=absf(j.fore.x)>.95
	var kind:=top_head()
	var coif:=has_coif()
	var cap:=has_cap() and not coif and kind==""
	# Only an unarmored head shows the raised cloth shell. Its independent
	# cape is drawn at the shoulder even under coif/helmet; no rim or void
	# may project around an armored head.
	var raised_hood:bool=has_hood_cape() and look.hood=="hood_up" and not coif and kind in ["","beekeeper_hat"]
	# Wicker covers the head completely: leave no skin, hair or beard
	# under its mesh. A raised cowl closes the head beneath the
	# flush wicker aperture screen, which is edge-on in profile.
	if kind=="beekeeper_hat":
		if raised_hood:
			part("beekeeper hood "+look.hood_color.to_html(),func():GarmentArt.hood_head(sheet,surface,origin,j,look.hood_color,true))
		part("beekeeper wicker "+str(raised_hood),func():preload("res://beekeeper_art.gd").paint(sheet,surface,origin,n,j.fore,raised_hood))
		return
	if kind in BascinetArt.IDS:
		if coif:draw_coif(n,flip,rear,profile)
		part("bascinet "+kind+str(CloakArt.raised(look)),func():BascinetArt.paint(sheet,surface,origin,n,j.fore,kind,look.crest,mirror,CloakArt.raised(look),BascinetArt.selected_finish(look)))
		return
	if kind in ["helmet","reinforced_helm"]:
		# The mail collar can protrude below the bucket's lower rim.
		if coif: draw_coif(n,flip,rear,profile)
		var helm:=BACK if rear else PROFILE if profile else QUARTER if absf(j.fore.x)>.2 else HELM
		part("bucket",func():
			if j.clip=="AtEase":ease_stamp(n,helm,flip)
			else:stamp(n,helm,flip))
		return
	if coif: kind="coif" if kind=="" else kind
	elif cap: kind="cap"
	var face_pos: Vector2=n+Vector2(roundf(j.fore.x),0)
	part("face",func():
		if skeletal():
			bone_skull(n)
			return
		stamp(n,NAPE if rear else FACE,flip)
		if profile:
			stroke(n+Vector2(-2*flip,-1),n+Vector2(-2*flip,1),"t",2)
			pixel(n+Vector2(3*flip,1),"p")
		,SKIN[look.skin],true)
	var exposed_long:bool=look.hair and bool(look.get("very_long_hair",false)) and not look.get("tonsure",false) and not skeletal() and not coif and not raised_hood and not CloakArt.raised(look) and kind in ["","cap","nasal"]+DecorativeHat.IDS
	if not coif and kind in ["","cap","nasal","mitre"]+DecorativeHat.IDS and look.hair and not skeletal() and not (exposed_long and kind==""):
		var tonsure:bool=look.get("tonsure",false)
		part("hair"+kind+(" tonsure" if tonsure else ""),func():
			# Capped hair starts at the first scanline below the brow band.
			if kind!="":
				var ends:=["1222111",".21111.","..1.1.."] if rear else ["12.....","11.....",".1....."] if profile else ["1.....1","1.....1","......."]
				stamp(n+Vector2.DOWN,ends,flip)
				return
			if tonsure:
				# Rounded ring of cropped hair around the bare crown. The
				# scalp is the underlying face plate, not a transparent hole.
				# Keep the rear fringe full and foreshorten the ring in profile.
				var fringe:=[".23321.","23...21","21...11","1.....1"]
				if profile:fringe=[".23321.","23..221","21..111","11....."]
				stamp(n+Vector2(0,-2),fringe,flip)
				if rear:stamp(n+Vector2(0,1),["2322211","1222111",".21111.","..1.1.."],flip)
				elif profile:stroke(n+Vector2(-2*flip,-1),n+Vector2(-2*flip,1),"s",2)
				else:
					for x in [-3,3]:stroke(n+Vector2(x,-1),n+Vector2(x,1),"s")
				return
			stamp(n+Vector2(0,-2),HAIR,flip)
			if rear: stamp(n+Vector2(0,1),["2322211","1222111",".21111.","..1.1.."],flip)
			elif profile: stroke(n+Vector2(-2*flip,-1),n+Vector2(-2*flip,1),"s",2)
			else:
				for x in [-3,3]:
					stroke(n+Vector2(x,-1),n+Vector2(x,1),"s")
			,look.hair_color,true)
	if look.beard and not rear and not skeletal():
		var diagonal: bool=absf(j.fore.x)>.2 and not profile
		var rows:=["1....","12121","12211",".211.",".11.."] if diagonal else BEARD
		part("beard",func():stamp(face_pos+Vector2(0,3),rows,flip,.65 if profile else 1.),look.beard_color,true)
	# Studio-only long hair respects opaque helmets/coifs and raised cowls.
	if exposed_long:
		part("hair very long "+kind,func():preload("res://studio_hair_beard_art.gd").male_hair(sheet,surface,origin,n,j.fore,look.hair_color,kind!="",mirror),look.hair_color,true)
	if kind=="cap": part(kind,func():stamp(n+Vector2(0,-2),CAP,flip),Color("855338"),true)
	if coif: draw_coif(n,flip,rear,profile)
	if kind=="nasal":
		part(kind,func():
			if j.clip=="AtEase":
				ease_nasal(n,flip,rear,profile)
				return
			stamp(n+Vector2(0,-3),NASAL,flip)
			if not rear:
				var bar:=n+Vector2(roundf(j.fore.x*3.),0)
				stroke(bar+Vector2.UP,bar+Vector2.DOWN*2,"m")
				pixel(bar,"p")
			)
	# A mitre has its own head slot and can be worn with any clothing.
	if kind=="mitre":
		part("mitre",func():GarmentArt.headcover(sheet,surface,origin,j,"mitre"))
	if kind in DecorativeHat.IDS:
		var dye:Color=look.get("decorative_hat_color",DecorativeHat.DEFAULT_DYE)
		part("decorative hat "+kind+dye.to_html(),func():DecorativeHat.paint(sheet,surface,origin,n,j.fore,kind,dye,mirror))
	if raised_hood:
		part("hood opening "+kind+look.hood_color.to_html(),func():GarmentArt.hood_head(sheet,surface,origin,j,look.hood_color))

# Resolve a dyed base garment only for pixel-generation/cache identity;
# persisted and selector-facing garment IDs remain canonical.
func garment_id()->String:
	return GarmentArt.resolved_habit(str(look.garment),look.get("habit_color","brown"))

func neckwear_exposed()->bool:
	if j.has("bow") and j.bow.bend>.65 and j.fore.y>.3:return false
	# All exposed base layers accept jewelry. Armor and the surcoat retain
	# their existing occlusion; headgear uses the established cross rule.
	return visible_chest()=="" and not look.surcoat and not has_coif() and not has_cap() and top_head() not in ["helmet","reinforced_helm","nasal"]+BascinetArt.IDS and j.fore.y>=-.3

func cross_visible()->bool:
	return not str(look.get("cross_pendant","")).is_empty() and neckwear_exposed()

func gem_visible()->bool:
	return JewelryArt.is_gem_pendant(str(look.get("gem_pendant",""))) and neckwear_exposed()

func neckwear_visible()->bool:
	return cross_visible() or gem_visible()

func draw_worn_neckwear()->void:
	if cross_visible():
		var cross:=str(look.cross_pendant)
		# The ragged robe's wider near sleeve reaches one texel farther
		# across its chest in the southwest projection.
		var southwest_bias:=2. if garment_id()=="tattered_robes" and look.tunic else 1.
		part("worn cross "+cross,func():JewelryArt.draw_cross(sheet,surface,origin,j,cross,southwest_bias))
	elif gem_visible():
		var gem:=str(look.gem_pendant)
		part("worn gem "+gem,func():
			JewelryArt.draw_gem(sheet,surface,origin,j,gem,mirror)
			# During a fall or a compressed throw pose the neckline can
			# collapse toward the torso. Do not let a cached jewel plate
			# produce detached pixels outside the already drawn figure.
			# Skeletons may naturally suspend a chain across rib gaps;
			# their reanimation uses the same canonical idle part before
			# scattering it. Never clip that shared part against the heap.
			if not skeletal() and not j.get("death",false):
				var box:=sheet.get_used_rect()
				for y in range(box.position.y,box.end.y):
					for x in range(box.position.x,box.end.x):
						if sheet.get_pixel(x,y).a>0. and pixels.get_pixel(x,y).a==0.:
							sheet.set_pixel(x,y,Color.TRANSPARENT)
							surface.set_pixel(x,y,Color.TRANSPARENT))

func garment_limb(a:Vector2,b:Vector2,far:bool,plate:bool,lower:bool)->void:
	if bare_bones():
		bone_segment(a,b,far,lower)
		return
	if not plate and visible_chest() not in ["gambeson","mail"] and GarmentArt.special(garment_id()):
		GarmentArt.sleeve(sheet,surface,origin,a,b,garment_id(),far,lower,j.torso.x)
	else:
		if j.clip=="AtEase":ease_limb(a,b,far)
		else:limb(a,b,far)
		if lower and not plate and visible_chest() not in ["gambeson","mail"] and garment_id()==FineArt.TUNIC:
			FineArt.cuff(sheet,surface,origin,a,b,far,mirror,2.2)

func garment_hem()->void:
	if GarmentArt.special(garment_id()):
		part("garment hem "+garment_id(),func():GarmentArt.body(sheet,surface,origin,j,garment_id(),true))
	else:
		part("hem"+(" fine" if garment_id()==FineArt.TUNIC else ""),func():coat("hem"),tunic_dye(),true)

const REST_FLAME:=Vector2(1,-12)

func weapon_offset(item: String, axis: Vector2) -> Vector2:
	match item:
		"torch": return axis.normalized()*14.
		"mace": return axis*MACE_HAFT_SCALE
		"battle_axe": return axis*AXE_HAFT_SCALE
		# Jab already projects farther than a sweep. A slightly shorter
		# extension factor keeps even the straight north thrust inside the
		# existing 144×162 native canvas without resizing the visible sprite.
		"spear","halberd": return axis.normalized()*maxf(1.,axis.length()*(1.33 if j.get("clip","")=="Jab" else 1.42)-POLE_GRIP_SHIFT)
	return axis

# Fill a tapered thrust from the actual grip to seven art pixels past
# the head. The triangle follows the retracting weapon as it fades.
func _paint_thrust() -> void:
	spark.fill(Color.TRANSPARENT)
	if j.frame<4 or (primary in AIMED_WEAPONS and j.frame>=13): return
	var axis:=strike_grip.direction_to(strike_tip)
	var base:=strike_grip+axis*3.
	var apex:=strike_tip+axis*7.
	# The extended spear uses the same native thrust triangle, but a
	# narrow channel running straight along the shaft. Fit the faint
	# point extension into the existing fixed actor canvas.
	if primary in POLE_WEAPONS:
		var room:=7.
		var low:Vector2=-Vector2(origin)+Vector2.ONE
		var high:Vector2=Vector2(spark.get_size()-origin)-Vector2.ONE*2.
		if axis.x>.0001: room=minf(room,(high.x-strike_tip.x)/axis.x)
		elif axis.x<-.0001: room=minf(room,(low.x-strike_tip.x)/axis.x)
		if axis.y>.0001: room=minf(room,(high.y-strike_tip.y)/axis.y)
		elif axis.y<-.0001: room=minf(room,(low.y-strike_tip.y)/axis.y)
		apex=strike_tip+axis*maxf(0.,room)
	var length:=base.distance_to(apex)
	var side:=axis.orthogonal()
	trail=true
	for i in ceili(length*2.)+1:
		var t:=minf(1.,i/(length*2.))
		var p:=base.lerp(apex,t)
		var edge:=side*(1.-t)*(2. if primary in POLE_WEAPONS else 3.5)
		stroke(p-edge,p+edge,"j")
		pixel(p-edge,"i")
		pixel(p+edge,"i")
	stroke(strike_tip,apex,"a")
	trail=false

# Resample only the part of the arc already traversed. Frames 3..9 are
# the rig's extended stroke. Recovery leaves the last arc in place to fade.
func _paint_sweep() -> void:
	spark.fill(Color.TRANSPARENT)
	const SAMPLES_PER_FRAME := 32
	var frames:=clampi(j.frame-3,0,6)
	var steps:=frames*SAMPLES_PER_FRAME
	if steps==0: return
	trail=true
	var stage:=1+int(frames>2)+int(frames>4)
	for i in steps+1:
		var v:=path(j.clip,float(i)/(6*SAMPLES_PER_FRAME),j.fore)
		var grip:=stroke_grip(j.clip,v,j.fore)
		var tip:=grip+weapon_offset(primary,v*26.)
		var t:=float(i)/steps
		var width: float=(1.+stage)*sin(t*PI*.85)
		if primary!="sword": width*=.72
		stroke(tip,tip-v*width,"i" if t<.33 else "a")
		if i%8==0: pixel(tip-v*(width+1.),"j")
	trail=false

# Native one-hand spearhead: seven narrow stepped steel rows from sharp tip
# to socket, with a bright spine and dull asymmetric blade lip. Each
# projection samples the leaf on the original integer sprite grid.
func spear_head_cells(tip:Vector2,dir:Vector2) -> Dictionary:
	var result:Dictionary={}
	var normal:=dir.orthogonal()
	var rows := ["l","m","plm","slp","tmp","m","s"]
	for y in rows.size():
		var row:String=rows[y]
		for x in row.length():
			var p:=Vector2i((tip-dir*float(y)+normal*float(x-row.length()/2)).round())
			result[p]=row[x]
	return result

# The single cutting edge follows the actual tangent, including the
# alternating six cuts, recovery and reflected anatomical hand. At rest
# the edge points down (gravity), never forward along the facing direction.
func axe_edge_side(dir:Vector2,t:float=-1.) -> float:
	if j.cut and j.clip in Blade.CLIPS and not (primary=="battle_axe" and t<0. and int(j.frame) in [0,13]):
		var time:=clampf((float(j.frame)-3.)/6.,0.,1.) if t<0. else t
		var tangent:=path(j.clip,minf(1.,time+.04),j.fore)-path(j.clip,maxf(0.,time-.04),j.fore)
		var dot:=dir.orthogonal().dot(tangent)
		if absf(dot)>.0001:return signf(dot)
		return 1. if Blade.CLIPS.find(j.clip)%2==0 else -1.
	if j.clip=="AtEase" and primary=="battle_axe":
		var ground:=ease_default_plant("battle_axe")
		return ease_axe_ground_side(ground)
	var down:=dir.orthogonal().dot(Vector2.DOWN)
	if absf(down)>.01:return signf(down)
	# A vertical projected shaft cannot show a vertical side face.
	# Keep its broad cutting edge away from the torso in that end-on view.
	var outward:=dir.orthogonal().dot(j.right)
	return -1. if outward<0. else 1.

func weapon_head_pixels(item:String,tip:Vector2,dir:Vector2,t:float=-1.) -> Dictionary:
	if item=="spear": return spear_head_cells(tip,dir)
	if item in AXE_WEAPONS:
		# During gameplay slashes the physical plate follows the tangent
		# and shares the same head cells with chronological damage masks.
		# Ordinary carries project the vertical cutting plane in 3D instead.
		var active_cut:bool=j.cut and j.clip in Blade.CLIPS and (t>=0. or int(j.frame) not in [0,13])
		if active_cut or j.clip=="AtEase" or j.get("fallen",0.)>.0:
			return PoleWeaponArt.head_cells(item,tip,dir,axe_edge_side(dir,t))
		var heading:Vector2=j.fore
		var along:=dir
		var down:=Vector2.DOWN
		if item=="battle_axe" and dir.dot(axe_carry_axis(heading).normalized())>.999:
			along=axe_carry_axis(heading)/26.
			down=heading*Vector2(1.,.51)*sin(AXE_CARRY_PITCH)+Vector2.DOWN*cos(AXE_CARRY_PITCH)
		return PoleWeaponArt.projected_head_cells(item,tip,along,down)
	if item=="torch":
		# The physical head, not its trailing flame tongues, is hittable.
		var result:Dictionary={}
		for y in TorchFlame.STRIKE_HEAD.size():
			for x in TorchFlame.STRIKE_HEAD[y].length():
				if TorchFlame.STRIKE_HEAD[y][x]!=".":result[Vector2i(tip.round())+Vector2i(x-3,y-4)]="p"
		return result
	var result:Dictionary={}
	for y in MACE.size():
		for x in MACE[y].length():
			if MACE[y][x]==".": continue
			result[Vector2i((tip+Vector2(x-MACE[y].length()/2,y-MACE.size()/2)).round())]=MACE[y][x]
	return result

# Each sample's cells are the actual painted head (never the shaft).
# Cache on item + canonical clip + heading, equally for ground/air and
# mirrored handedness. The occupied native cells themselves stay exact.
func _head_geometry(index:int)->Array:
	var trajectory:=Vector3i(HEAD_WEAPONS.find(primary),Blade.CLIPS.find(j.clip),int(j.side))
	if not head_geometry_cache.has(trajectory): head_geometry_cache[trajectory]={}
	var samples:Dictionary=head_geometry_cache[trajectory]
	if not samples.has(index):
		var v:=path(j.clip,float(index)/(6*HEAD_SAMPLES_PER_FRAME),j.fore)
		var head:=stroke_grip(j.clip,v,j.fore)+weapon_offset(primary,v*26.)
		samples[index]=[head,v.normalized()]
	return samples[index]

func _head_sample(index:int) -> PackedInt32Array:
	var trajectory:Vector3i=Vector3i(HEAD_WEAPONS.find(primary),Blade.CLIPS.find(j.clip),int(j.side))
	if not head_path_cache.has(trajectory): head_path_cache[trajectory]={}
	var samples:Dictionary=head_path_cache[trajectory]
	if not samples.has(index):
		var geometry:=_head_geometry(index)
		var pixels:=PackedInt32Array()
		var size:=spark.get_size()
		for p:Vector2i in weapon_head_pixels(primary,geometry[0],geometry[1],float(index)/(6*HEAD_SAMPLES_PER_FRAME)):
			var at:=ANCHOR+p
			if Rect2i(Vector2i.ZERO,size).has_point(at): pixels.append(at.y*size.x+at.x)
		samples[index]=pixels
	return samples[index]

# A leaf-shaped sweep carries only the tip/head as it passes. Its
# visible old tail narrows and tears just like the aged sword and mace,
# retaining the youngest full head. Physical motion is undamaged.
func _head_base(maximum_sample:=-1)->Array:
	var base_key:=Vector4i(HEAD_WEAPONS.find(primary),Blade.CLIPS.find(j.clip),int(j.side),int(j.frame))
	if maximum_sample<0 and head_base_cache.has(base_key):return head_base_cache[base_key]
	var shape:=Dictionary()
	var steps:=clampi(j.frame-3,0,6)*HEAD_SAMPLES_PER_FRAME if maximum_sample<0 else clampi(maximum_sample,0,6*HEAD_SAMPLES_PER_FRAME)
	if steps==0 and maximum_sample<0: return [PackedInt32Array(),Vector2i(-1,-1),0,0]
	var tail:=roundi(steps*.42*smoothstep(9.,13.,j.frame)) if maximum_sample<0 else 0
	var size:=spark.get_size()
	var old_tip:=Vector2i(-1,-1)
	for i in range(tail,steps+1):
		var progress:=1. if steps==0 else float(i-tail)/maxi(1,steps-tail)
		var geometry:=_head_geometry(i)
		var head:Vector2=geometry[0]
		var unit:Vector2=geometry[1]
		var point:=head if primary in ["mace","battle_axe","torch"] else head-unit*.5
		# The new blade's broad cutting edge remains fully visible in the
		# freshest wake, then tattering progressively removes the older ink.
		var head_width:=15. if primary=="halberd" else 10. if primary=="battle_axe" else 8. if primary=="spear" else 5. if primary=="torch" else 4.
		var width:=lerpf(.8,head_width,smoothstep(0.,.70,progress))
		for index:int in _head_sample(i):
			var p:=Vector2i(index%size.x,index/size.x)
			if (Vector2(p-ANCHOR)-point).length()>width: continue
			if i==tail: old_tip=p
			shape[p]=i
	# Native canvas fits a 15-bit index. Pack each original insertion-order
	# entry with its latest sample; avoid thousands of per-frame dictionaries
	# in the offline resource and the initial resource decode.
	var packed:=PackedInt32Array()
	for p:Vector2i in shape:
		packed.append((p.y*size.x+p.x)|(int(shape[p])<<15))
	var base:=[packed,old_tip,tail,steps]
	if maximum_sample<0:head_base_cache[base_key]=base
	return base

func _paint_head_sweep(maximum_sample:=-1) -> void:
	spark.fill(Color.TRANSPARENT)
	var base:=_head_base(maximum_sample)
	mace_samples={}
	var old_tip:Vector2i=base[1]
	var tail:int=base[2]
	var steps:int=base[3]
	var width:=spark.get_width()
	for entry:int in base[0]:
		var index:=entry&32767
		var sample:=entry>>15
		var p:=Vector2i(index%width,index/width)
		var age:=255 if steps==0 else roundi(255.*float(sample-tail)/maxi(1,steps-tail))
		if p!=old_tip and not trail_tatter_keeps(p,age,true):continue
		mace_samples[p]=sample
		spark.set_pixelv(p,colors["a" if age>=210 else ("i" if age>=70 else "j")])

# Canonical frame art is independent of outfit and handedness. Keep only
# a bounded number of exact durability variants, including charged wakes.
func _head_frame_key()->Vector4i:
	return Vector4i(HEAD_WEAPONS.find(primary),Blade.CLIPS.find(j.clip)*16+int(j.side),int(j.frame),sword_tatter_percent*2+int(charged_mace and primary in CHARGED_HEAD_WEAPONS))

func _remember_head_frame()->void:
	var frame_key:=_head_frame_key()
	if head_frame_cache.size()>=HEAD_FRAME_CACHE_LIMIT:head_frame_cache.erase(head_frame_cache.keys()[0])
	head_frame_cache[frame_key]=[spark.duplicate(),mace_samples.duplicate(),sweep_pigments.duplicate()]

func _prepare_head_sweep(build_charge_wake:bool)->void:
	var frame_key:=_head_frame_key()
	if head_frame_cache.has(frame_key):
		var cell:Array=head_frame_cache[frame_key]
		head_frame_cache.erase(frame_key)
		head_frame_cache[frame_key]=cell
		spark=cell[0].duplicate()
		mace_samples=cell[1].duplicate()
		sweep_pigments=cell[2].duplicate()
		return
	_paint_head_sweep()
	if primary in CHARGED_HEAD_WEAPONS and charged_mace:
		if build_charge_wake:_paint_charged_mace_wake()
		else:charge_wake_deferred=true
	else:sweep_pigments=spark
	if not charge_wake_deferred:_remember_head_frame()

# The charged blow has a broader, brighter visual pressure/wake trail,
# following the exact same authored head trajectory. Its softer outer
# fringe is not steel: never add those texels to spark or motion ranks.
# The bright core still corresponds to the original physical mace head.
# Bake the sparse pressure fringe's candidate pixels, not its wear-dependent
# appearance. For each native cell rank candidates by quantized opacity;
# preserve the original later-overwrites-earlier convention at equal opacity.
func _charge_base_key()->Vector4i:
	return Vector4i(HEAD_WEAPONS.find(primary),Blade.CLIPS.find(j.clip),int(j.side),int(j.frame))

func _build_charge_base()->PackedInt32Array:
	var steps:=clampi(j.frame-3,0,6)*HEAD_SAMPLES_PER_FRAME
	var packed:=PackedInt32Array()
	if steps==0:return packed
	var tail:=roundi(steps*.42*smoothstep(9.,13.,j.frame))
	var size:=spark.get_size()
	var candidates:Dictionary={}
	var quantizer:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	for i in range(tail,steps+1,3):
		var progress:=float(i-tail)/maxi(1,steps-tail)
		var center:=ANCHOR+Vector2i(Vector2(_head_geometry(i)[0]).round())
		var width:=lerpf(1.,9.,smoothstep(0.,.78,progress))
		var age:=roundi(255.*progress)
		var strength:=lerpf(.45,1.,smoothstep(0.,.55,progress))
		var radius_sq:=width*width
		var radius:=ceili(width)
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var distance_sq:=float(x*x+y*y)
				if distance_sq>radius_sq:continue
				var p:=center+Vector2i(x,y)
				if not Rect2i(Vector2i.ZERO,size).has_point(p):continue
				var distance:=sqrt(distance_sq)/width
				var alpha:=lerpf(.18,.68,1.-distance)*strength
				quantizer.set_pixel(0,0,Color(1.,1.,1.,alpha))
				var q:=int(quantizer.get_pixel(0,0).a8)
				# Use the precise decoded byte alpha for the original comparison.
				var replace_equal:bool=alpha>quantizer.get_pixel(0,0).a
				var order:=i+256 if replace_equal else 255-i
				var priority:=q*512+order
				var index:=p.y*size.x+p.x
				if not candidates.has(index):candidates[index]=[]
				candidates[index].append((priority<<9)|(age<<1)|int(distance<.68))
	for index:int in candidates:
		var options:Array=candidates[index]
		options.sort()
		options.reverse()
		packed.append(index)
		packed.append(options.size())
		for option:int in options:packed.append(option)
	return packed

func _paint_cached_charge_wake(base:PackedInt32Array)->void:
	var size:=spark.get_size()
	var raw:=spark.get_data()
	var cursor:=0
	while cursor<base.size():
		var index:=base[cursor]
		var count:=base[cursor+1]
		cursor+=2
		if raw[index*4+3]/255.<=.13:
			var p:=Vector2i(index%size.x,index/size.x)
			for k in range(cursor,cursor+count):
				var option:=base[k]
				var age:=(option>>1)&255
				if not trail_tatter_keeps(p,age,true):continue
				var light:=bool(option&1)
				var at:=index*4
				raw[at]=233 if light else 188
				raw[at+1]=216 if light else 162
				raw[at+2]=183 if light else 123
				raw[at+3]=(option>>18)&255
				break
		cursor+=count
	sweep_pigments=Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw)

func _paint_charged_mace_wake(maximum_sample:=-1) -> void:
	if maximum_sample<0 and charge_wake_bases.has(_charge_base_key()):
		_paint_cached_charge_wake(charge_wake_bases[_charge_base_key()])
		return
	sweep_pigments=spark.duplicate()
	var steps:=clampi(j.frame-3,0,6)*HEAD_SAMPLES_PER_FRAME if maximum_sample<0 else clampi(maximum_sample,0,6*HEAD_SAMPLES_PER_FRAME)
	if steps==0 and maximum_sample<0: return
	var tail:=roundi(steps*.42*smoothstep(9.,13.,j.frame)) if maximum_sample<0 else 0
	var size:=spark.get_size()
	var core_bytes:=spark.get_data()
	# Fractional impacts may not coincide with a baked display frame.
	# Compose the exact same colors into one RGBA buffer, avoiding a GPU
	# image upload or get/set_pixel for every overlapping fringe stamp.
	var raw:=core_bytes.duplicate()
	var decoded:=PackedFloat64Array()
	decoded.resize(256)
	for i in range(256):decoded[i]=Color8(0,0,0,i).a
	var quantizer:=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	var path_samples:=range(tail,steps+1,3)
	# Exact fractional-frame impact need not fall on an ordinary wake stamp.
	if maximum_sample>=0 and path_samples[-1]!=steps: path_samples.append(steps)
	for i in path_samples:
		var progress:=1. if steps==0 else float(i-tail)/maxi(1,steps-tail)
		var head:Vector2=_head_geometry(i)[0]
		var center:=ANCHOR+Vector2i(head.round())
		var width:=lerpf(1.,9.,smoothstep(0.,.78,progress))
		var age:=roundi(255.*progress)
		var strength:=lerpf(.45,1.,smoothstep(0.,.55,progress))
		var radius_sq:=width*width
		var radius:=ceili(width)
		# Multiples of x²+y² repeat through the radial stamp; quantize each
		# radius once using the same actual Godot RGBA8 conversion.
		var rings:Dictionary={}
		for y in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				var distance_sq:=x*x+y*y
				if float(distance_sq)>radius_sq:continue
				var p:=center+Vector2i(x,y)
				if not Rect2i(Vector2i.ZERO,size).has_point(p):continue
				var at:=(p.y*size.x+p.x)*4
				if core_bytes[at+3]/255.>.13:continue
				if not rings.has(distance_sq):
					var distance:=sqrt(float(distance_sq))/width
					var alpha:=lerpf(.18,.68,1.-distance)*strength
					quantizer.set_pixel(0,0,Color(1.,1.,1.,alpha))
					rings[distance_sq]=[alpha,quantizer.get_pixel(0,0).a8,distance<.68]
				var ring:Array=rings[distance_sq]
				if float(ring[0])<=decoded[raw[at+3]] or not trail_tatter_keeps(p,age,true):continue
				var light:bool=ring[2]
				raw[at]=233 if light else 188
				raw[at+1]=216 if light else 162
				raw[at+2]=183 if light else 123
				raw[at+3]=ring[1]
	sweep_pigments=Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw)

# A physics-only sample may be presented unchanged after contact testing.
# Build its deferred visual fringe once, in canonical pose coordinates.
func _finish_charge_wake()->void:
	if mirror: spark.flip_x()
	_paint_charged_mace_wake()
	_remember_head_frame()
	if mirror:
		spark.flip_x()
		sweep_pigments.flip_x()
	sweep_texture.update(sweep_pigments)
	charge_wake_deferred=false

# Freeze the visual ribbon at an exact head sample, including sub-frame
# impacts. This is separate world-space afterimage ink, never an active
# motion/contact mask. The current rig may immediately animate backward.
func mace_impact_ink(sample:int) -> Image:
	if not tip_only_sweep or primary not in ["mace","torch"]: return null
	var old_mask:=spark
	var old_samples:=mace_samples
	var old_pigments:=sweep_pigments
	spark=Image.create_empty(old_mask.get_width(),old_mask.get_height(),false,Image.FORMAT_RGBA8)
	mace_samples={}
	_paint_head_sweep(sample)
	if charged_mace: _paint_charged_mace_wake(sample)
	var result:Image=sweep_pigments if charged_mace else spark
	if mirror: result.flip_x()
	spark=old_mask
	mace_samples=old_samples
	sweep_pigments=old_pigments
	return result

# One-shot swept head motion. The first chronological sample in the
# skipped interval is encoded as sample+1: zero means outside. This
# lets a mace resolve whichever enemy was encountered first, not the
# first in the scene's arbitrary enemy list.
func tip_motion_regions(previous_frame:int,current_frame:int) -> Image:
	tip_motion_cells.clear()
	motion_bounds=Rect2i()
	if not tip_only_sweep: return null
	var start:=clampi(previous_frame-3,0,6)*HEAD_SAMPLES_PER_FRAME
	var end:=clampi(current_frame-3,0,6)*HEAD_SAMPLES_PER_FRAME
	if end<=start: return null
	var size:=spark.get_size()
	var raw:=PackedByteArray()
	raw.resize(size.x*size.y)
	for i in range(start,end+1):
		for index:int in _head_sample(i):
			var target:=index
			if mirror: target=index/size.x*size.x+(size.x-1-index%size.x)
			if raw[target]==0:
				raw[target]=i+1
				tip_motion_cells.append(target)
				_extend_motion_bounds(target,size.x)
	return Image.create_from_data(size.x,size.y,false,Image.FORMAT_L8,raw)

# Existing regression/debug entry point retains its name.
func mace_motion_regions(previous_frame:int,current_frame:int) -> Image:
	return tip_motion_regions(previous_frame,current_frame)

func tip_lingering_order(p:Vector2i) -> int:
	if not tip_only_sweep: return -1
	if mirror: p.x=spark.get_width()-1-p.x
	return int(mace_samples.get(p,-1))

# The blade and its contact geometry share the exact same projected grip,
# direction, crossguard and tip as the active poses (frames 3..9, action=1).
# Interpolate their analytic path between the authored animation frames;
# the second steel stroke in held() is a one-pixel taper on one side.
func sword_segment(t:float) -> PackedVector2Array:
	var v:=path(j.clip,t,j.fore)
	var grip:=stroke_grip(j.clip,v,j.fore)
	var direction:=v.normalized()
	return PackedVector2Array([grip+direction*3.,grip+v*26.,direction.orthogonal()])

func sword_zone_at(p:Vector2i) -> int:
	if not split_sword_sweep or not Rect2i(Vector2i.ZERO,sword_regions.get_size()).has_point(p):
		return SwordZone.NONE
	return roundi(sword_regions.get_pixelv(p).r*3.)

func _prepare_sword_sweep() -> void:
	var frame_key:=Vector4i(Blade.CLIPS.find(j.clip),int(j.side),int(j.frame),sword_tatter_percent)
	if sword_frame_cache.has(frame_key):
		var cell:Array=sword_frame_cache[frame_key]
		# Touch this frame in the small LRU as a held/recurring strike.
		sword_frame_cache.erase(frame_key)
		sword_frame_cache[frame_key]=cell
		spark=cell[0].duplicate()
		sword_regions=cell[1].duplicate()
		sweep_pigments=cell[2].duplicate()
		return
	_paint_full_sword_sweep()
	sweep_pigments=sword_sweep_art()
	if sword_frame_cache.size()>=SWORD_FRAME_CACHE_LIMIT:
		sword_frame_cache.erase(sword_frame_cache.keys()[0])
	sword_frame_cache[frame_key]=[spark.duplicate(),sword_regions.duplicate(),sweep_pigments.duplicate()]

# V1's silhouette grows from a single tip texel at the old end into a
# broad, flat leading blade. The last 28% remains full-width. The taper
# clips only the lingering arc; the actual advancing steel is separately
# swept over newly traversed animation intervals for physical contacts.
func sword_claw_width(progress:float) -> float:
	return pow(clampf(progress/.72,0.,1.),.92)

# Stable native pixel grain: irregular clusters and ink streaks, not an
# animated noise filter. The exact same coordinate can only lose coverage
# as it ages, and the selected fresh band is left entirely solid.
func sword_ink_grain(x:int,y:int,salt:int) -> float:
	var n: int=(x*73856093)^(y*19349663)^(salt*83492791)
	n=(n^(n>>13))*1274126177
	return float((n^(n>>16))&1023)/1024.

func set_sword_tattering(strength:float) -> void:
	sword_tatter_percent=roundi(clampf(strength,0.,1.)*100.)

func sword_tatter_fresh() -> int:
	# 0% reproduces the existing trail exactly; each increment consumes
	# that fraction of the former solid band. Even at 100% the actual
	# steel at age 255 is completely intact.
	return 196+roundi(59.*float(sword_tatter_percent)/100.)

func sword_tatter_keeps(p:Vector2i,age:int,radial:int) -> bool:
	var progress:=float(age)/255.
	var u:=float(radial)/255.
	var edge:=u>.91 or u-(1.-sword_claw_width(progress))<.09
	return trail_tatter_keeps(p,age,edge)

# Same deterministic noise and exact age falloff, memoized separately
# from attack frames. Durability changes never rerasterize or rehash grain.
static var tatter_wear_cache:Dictionary={}
static var tatter_grain_cache:Dictionary={}

func _tatter_wear(age:int,fresh:int)->float:
	if not tatter_wear_cache.has(sword_tatter_percent):
		var curve:=PackedFloat64Array()
		curve.resize(256)
		for i in range(fresh):
			curve[i]=pow(1.-smoothstep(.02,float(fresh)/255.,float(i)/255.),.64/(1.+float(sword_tatter_percent)/100.))
		tatter_wear_cache[sword_tatter_percent]=curve
	return tatter_wear_cache[sword_tatter_percent][age]

func trail_tatter_keeps(p:Vector2i,age:int,edge:bool) -> bool:
	var fresh:=sword_tatter_fresh()
	if age>=fresh:return true
	var wear:=_tatter_wear(age,fresh)
	if not tatter_grain_cache.has(p):
		tatter_grain_cache[p]=Vector4(sword_ink_grain(p.x,p.y,31),sword_ink_grain((p.x+p.y%3)/4,p.y/3,17),sword_ink_grain((p.x+2*p.y)/5,p.y/3,53),sword_ink_grain((p.x-p.y)/3,p.y/4,97))
	var noise:Vector4=tatter_grain_cache[p]
	var fine:=noise.x
	var cluster:=noise.y
	var grain:=noise.z
	var notch:=noise.w
	if cluster<wear*(.48 if edge else .41) and fine<.94: return false
	if grain<wear*.39 and posmod(p.x+p.y,5)!=4: return false
	if notch<wear*(.26 if edge else .16) and fine<.80: return false
	if fine<wear*(.23 if edge else .13): return false
	return true

# Rasterize the visible and still-damaging tapered afterimage. A short
# outer section is the tip hurtbox; all retained inner steel is body.
# Retire old contact pixels together with the taper and recovery fade.
func _sword_base()->Array:
	var base_key:=Vector3i(Blade.CLIPS.find(j.clip),int(j.side),int(j.frame))
	if sword_base_cache.has(base_key):return sword_base_cache[base_key]
	var size:=spark.get_size()
	var count:=size.x*size.y
	var zones:=PackedByteArray()
	zones.resize(count)
	sword_pixels=PackedInt32Array()
	sword_age=PackedByteArray()
	sword_age.resize(count)
	sword_radial=PackedByteArray()
	sword_radial.resize(count)
	var steps:=clampi(j.frame-3,0,6)*SWORD_SAMPLES_PER_FRAME
	var old_tip:=Vector2i(-1,-1)
	if steps>0:
		var tail:=roundi(steps*.42*smoothstep(9.,13.,j.frame))
		old_tip=ANCHOR+Vector2i(sword_segment(float(tail)/(6*SWORD_SAMPLES_PER_FRAME))[1].round())
		var trajectory:=Vector2i(Blade.CLIPS.find(j.clip),int(j.side))
		if not sword_path_cache.has(trajectory): sword_path_cache[trajectory]={}
		var samples:Dictionary=sword_path_cache[trajectory]
		for i in range(tail,steps+1):
			if not samples.has(i):
				samples[i]=_raster_sword_sample(float(i)/(6*SWORD_SAMPLES_PER_FRAME),size)
			var progress:=float(i-tail)/maxi(1,steps-tail)
			var age:=roundi(255.*progress)
			var inner:=roundi(255.*(1.-sword_claw_width(progress)))
			for entry:int in samples[i]:
				# Retire the inner part of the oldest blade samples, leaving
				# a clean pointed tail and a flat, full-length strike edge.
				if ((entry>>17)&255)<inner: continue
				var idx:=entry&32767
				var zone: int=(entry>>15)&3
				if zones[idx]==SwordZone.BODY*85 and zone==SwordZone.TIP:
					# A fresh tip may pass across an old body pixel. Keep body
					# contact precedence but refresh the ink at the actual blade.
					sword_age[idx]=age
					continue
				if zones[idx]==0: sword_pixels.append(idx)
				zones[idx]=zone*85
				sword_age[idx]=age
				sword_radial[idx]=(entry>>17)&255
	var base_ages:=PackedByteArray()
	var base_radial:=PackedByteArray()
	var base_zones:=PackedByteArray()
	for idx in sword_pixels:
		base_ages.append(sword_age[idx])
		base_radial.append(sword_radial[idx])
		base_zones.append(zones[idx])
	var base:=[sword_pixels,base_ages,base_radial,base_zones,old_tip]
	sword_base_cache[base_key]=base
	return base

func _paint_full_sword_sweep() -> void:
	var size:=spark.get_size()
	var count:=size.x*size.y
	var base:=_sword_base()
	var zones:=PackedByteArray()
	zones.resize(count)
	sword_age=PackedByteArray()
	sword_age.resize(count)
	sword_radial=PackedByteArray()
	sword_radial.resize(count)
	sword_pixels=base[0]
	var ages:PackedByteArray=base[1]
	var radial:PackedByteArray=base[2]
	var kinds:PackedByteArray=base[3]
	var old_tip:Vector2i=base[4]
	for i in sword_pixels.size():
		var idx:=sword_pixels[i]
		sword_age[idx]=ages[i]
		sword_radial[idx]=radial[i]
		zones[idx]=kinds[i]
	# Weathering removes coverage from both the visual and the persistent
	# hurtbox. The real moving steel plane is built separately and is never
	# eroded; the pointed beginning retains its one exact endpoint texel.
	var retained:=PackedInt32Array()
	for idx in sword_pixels:
		var p:=Vector2i(idx%size.x,idx/size.x)
		if p==old_tip or sword_tatter_keeps(p,sword_age[idx],sword_radial[idx]):
			retained.append(idx)
		else:
			zones[idx]=0
	sword_pixels=retained
	sword_regions=Image.create_from_data(size.x,size.y,false,Image.FORMAT_L8,zones)
	var raw:=PackedByteArray()
	raw.resize(count*4)
	for idx in sword_pixels:
		# Collision union is binary. Pigment is authored separately from
		# this classification, without adding or removing contact pixels.
		var at:=idx*4
		raw[at]=255
		raw[at+1]=255
		raw[at+2]=255
		raw[at+3]=255
	spark=Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw)

# Physical movement between displayed attack poses. Even if a fast swing
# skips an animation index, sweep the *whole actual blade* once through
# each newly crossed interval. This is not a persistent invisible trail:
# after this interval is consumed, only the visible claw contacts remain.
func sword_motion_regions(previous_frame:int,current_frame:int) -> Image:
	motion_bounds=Rect2i()
	if not split_sword_sweep: return null
	var start:=clampi(previous_frame-3,0,6)*SWORD_SAMPLES_PER_FRAME
	var end:=clampi(current_frame-3,0,6)*SWORD_SAMPLES_PER_FRAME
	if end<=start: return null
	var size:=spark.get_size()
	var zones:=PackedByteArray()
	zones.resize(size.x*size.y)
	var trajectory:=Vector2i(Blade.CLIPS.find(j.clip),int(j.side))
	if not sword_path_cache.has(trajectory): sword_path_cache[trajectory]={}
	var samples:Dictionary=sword_path_cache[trajectory]
	for i in range(start,end+1):
		if not samples.has(i):
			samples[i]=_raster_sword_sample(float(i)/(6*SWORD_SAMPLES_PER_FRAME),size)
		for entry:int in samples[i]:
			var idx:=entry&32767
			var zone:int=(entry>>15)&3
			if zones[idx]==SwordZone.BODY*85 and zone==SwordZone.TIP: continue
			if zones[idx]==0:
				var target:=idx/size.x*size.x+(size.x-1-idx%size.x) if mirror else idx
				_extend_motion_bounds(target,size.x)
			zones[idx]=zone*85
	var motion:=Image.create_from_data(size.x,size.y,false,Image.FORMAT_L8,zones)
	if mirror: motion.flip_x()
	return motion

# Traverse the exact pixel-cell crossings for all three sub-lines of the
# tapered steel. Fixed-distance samples can miss a cell when a line passes
# arbitrarily close to its corner. The cached set includes the center line
# and the one-pixel taper used by the held sword, not arbitrary padding.
func _raster_sword_sample(t:float,size:Vector2i) -> PackedInt32Array:
	var segment:=sword_segment(t)
	var root:Vector2=segment[0]
	var tip:Vector2=segment[1]
	var normal:Vector2=segment[2]
	var covered:Dictionary={}
	for side in [0.,.5,1.]:
		var from:Vector2=root+normal*side
		var delta:=tip-from
		var step_x:=1./absf(delta.x) if absf(delta.x)>.00001 else INF
		var step_y:=1./absf(delta.y) if absf(delta.y)>.00001 else INF
		var next_x:float=((floorf(from.x+.5)+.5-from.x)/delta.x if delta.x>0. else (ceilf(from.x-.5)-.5-from.x)/delta.x) if step_x<INF else INF
		var next_y:float=((floorf(from.y+.5)+.5-from.y)/delta.y if delta.y>0. else (ceilf(from.y-.5)-.5-from.y)/delta.y) if step_y<INF else INF
		var u0:=0.
		while u0<1.:
			var u1:=minf(1.,minf(next_x,next_y))
			if u0<SWORD_TIP_START: u1=minf(u1,SWORD_TIP_START)
			# Every interval contains just one rounded cell. Include the
			# exact boundaries too, respecting the native rounding ties.
			for u in [u0,(u0+u1)*.5,u1]:
				var p:=ANCHOR+Vector2i((from+delta*u).round())
				if p.x<0 or p.x>=size.x or p.y<0 or p.y>=size.y: continue
				var zone:=SwordZone.TIP if u>=SWORD_TIP_START else SwordZone.BODY
				var idx:=p.y*size.x+p.x
				if ((int(covered.get(idx,0))>>15)&3)==SwordZone.BODY and zone==SwordZone.TIP: continue
				covered[idx]=idx|(zone<<15)|(roundi(u*255.)<<17)
			if next_x<=u1: next_x+=step_x
			if next_y<=u1: next_y+=step_y
			u0=u1
	return PackedInt32Array(covered.values())

# V1's pointed claw, warm ivory outer lip and shaded leading blade, rebuilt
# from the actual full-blade contact plane. The bright rim identifies the
# high-knockback tip. Interior steel is a softer field with a leading flash
# and a restrained, crisp native-texel stipple, never detached spark pixels.
func sword_sweep_art() -> Image:
	var size:=spark.get_size()
	var count:=size.x*size.y
	var raw:=PackedByteArray()
	raw.resize(count*4)
	var zones:=sword_regions.get_data()
	const BODY_TONES := [Color("988b70"),Color("b0a387"),Color("c8bb9c"),Color("e1d5b6"),Color("f4e8cc")]
	const TIP_TONES := [Color("b2a183"),Color("cdbd9a"),Color("e8dabb"),Color("fff1d2"),Color("fff5dd")]
	for idx in sword_pixels:
		# Ordered two-color transitions soften the angular bands on the
		# existing native grid without blurring the actual contact boundary.
		var level:=float(sword_age[idx])*4./255.
		var stage:=floori(level)
		const ORDER := [0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
		var rank:float=(float(ORDER[(idx%size.x)%4+4*((idx/size.x)%4)])+.5)/16.
		if stage<4 and level-stage>rank: stage+=1
		var fresh:=sword_age[idx]>=sword_tatter_fresh()
		if fresh: stage=4
		var is_tip:=zones[idx]==SwordZone.TIP*85
		var color:Color=TIP_TONES[stage] if is_tip else BODY_TONES[stage]
		if not fresh:
			# Broken ink and irregular fine speckling toward the old trail.
			if sword_age[idx]<155 and sword_ink_grain(idx%size.x,idx/size.x,71)<.20:
				color=color.darkened(.13)
		if not is_tip and not fresh:
			# The old inner wash is darker; the fresh blade is uniform.
			if sword_radial[idx]<65 and stage<4: color=color.darkened(.10)
			if stage in [1,2] and posmod(idx%size.x+2*(idx/size.x),7)==0: color=color.darkened(.10)
		var at:=idx*4
		raw[at]=roundi(color.r*255.)
		raw[at+1]=roundi(color.g*255.)
		raw[at+2]=roundi(color.b*255.)
		raw[at+3]=255 if fresh else (218+stage*9)
	return Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw)

func flame_center(item: String,p: Vector2,axis: Vector2) -> Vector2:
	if item=="lantern": return p+Vector2(0,7)
	if attack_light and item==primary:
		return p+REST_FLAME.slerp(weapon_offset(item,axis),torch_angle)
	return p+REST_FLAME

# The wall atlas has a stable bright core at (5,12) within every frame.
# Anchor that core to the existing held light position, retaining the shaft,
# native texel grid, and the rig's ordinary part-depth/occlusion ordering.
func stamp_torch_flame(center: Vector2) -> void:
	var source:=TorchFlame.pigments()
	var top:=origin+Vector2i(center.round())-TorchFlame.CORE
	for y in TorchFlame.CELL.y:
		for x in TorchFlame.CELL.x:
			# The final actor reflection must not reverse the world-space
			# left/right motion of the rising flame.
			var sx:=TorchFlame.CELL.x-1-x if mirror else x
			var c:=source.get_pixel(flame_frame*TorchFlame.CELL.x+sx,y)
			if c.a<.5: continue
			var at:=top+Vector2i(x,y)
			if not Rect2i(Vector2i.ZERO,sheet.get_size()).has_point(at): continue
			sheet.set_pixelv(at,c)
			# Visible flame is independently emissive in every pose, while
			# the pale core remains identifiable by the spark emitter.
			var core:=c.r>.93 and c.g>.8 and c.b>.55
			surface.set_pixelv(at,TorchFlame.HOT_MATERIAL if core else TorchFlame.TONGUE_MATERIAL)

# Sample the tangent of the same native strike path as the hit mask.
# Jab heads trail behind the thrust, not along the white thrust triangle.
func strike_motion() -> Vector2:
	if j.clip=="Jab":
		return j.fore
	var t:=clampf((float(j.frame)-3.)/6.,0.,1.)
	var before:=path(j.clip,maxf(0.,t-.09),j.fore)
	var after:=path(j.clip,minf(1.,t+.09),j.fore)
	var velocity:=after-before
	return velocity.normalized() if velocity.length_squared()>.0001 else Vector2(j.fore)

func stamp_strike_flame(center: Vector2) -> void:
	var shape:=TorchFlame.strike_pixels(strike_motion(),j.frame,flame_frame)
	for offset:Vector2i in shape:
		var at:=origin+Vector2i(center.round())+offset
		if not Rect2i(Vector2i.ZERO,sheet.get_size()).has_point(at): continue
		var tone:String=shape[offset]
		sheet.set_pixelv(at,TorchFlame.STRIKE_PALETTE[tone])
		# The moving and standing flame share the independent emissive tag.
		surface.set_pixelv(at,TorchFlame.HOT_MATERIAL if tone=="W" else TorchFlame.TONGUE_MATERIAL)

# The accessory-slot lantern hangs from a short forward bend in its
# back-mounted post. It is the same item, and handheld art is unchanged.
# Project the offset from the canonical anatomical forward vector; the
# normal actor reflection preserves it for either handedness.
func mounted_fixture() -> Dictionary:
	var fore:Vector2=j.fore*Vector2(1.,.51)
	var lateral:Vector2=j.right*Vector2(2.4,.9)*(-1. if mirror else 1.)
	var back:Vector2=j.torso-fore*4.5+lateral
	var base:=Vector2(back.x,j.hip.y-fore.y*4.5+lateral.y-2.).round()
	var collar:=Vector2(base.x,back.y-1.).round()
	var center:=Vector2(base.x,j.neck.y-11.).round()
	var angle:float=j.fallen*1.35*j.flip
	if j.fallen>0.:
		center.y=minf(center.y,base.y-25.)
		collar.y=minf(collar.y,base.y-8.)
	center+=Vector2(roundf(fore.x*4.),roundf(fore.y*2.))
	var pole:=Vector2(base.x,center.y-2.)
	var bracket:=Vector2(center.x,center.y-5.)
	# One rigid fixture falls with the back, rather than staying vertical
	# or dropping the lamp; all nodes use one rotation.
	var ends:=[base,collar,pole,bracket,center]
	for i in range(1,ends.size()): ends[i]=(base+(ends[i]-base).rotated(angle)).round()
	if j.has("bow"):
		# Base is attached to the bending back. A rigid post tilts as
		# one object in 3D; the suspended cage hangs upright rather
		# than being resampled/stretched with the torso. Stop tilting
		# when the cage would meet the floor in a deep bow.
		var b:float=j.bow.bend
		var bow_base:=Devotion.bow_point(ends[0],j.bow)
		var pitch:=b*1.18
		var axis:=Vector2(j.fore.x*sin(pitch),j.fore.y*.51*sin(pitch)-cos(pitch))
		var hook:Vector2=ends[3]-ends[2]
		var lantern_center:Vector2=bow_base+axis*(ends[0].y-ends[2].y)+hook+Vector2.DOWN*5.
		var clearance:=minf(-6.,Vector2(j.bow.dst_torso).y-8.)
		while lantern_center.y>clearance and pitch>.025:
			pitch=maxf(0.,pitch-.04)
			axis=Vector2(j.fore.x*sin(pitch),j.fore.y*.51*sin(pitch)-cos(pitch))
			lantern_center=bow_base+axis*(ends[0].y-ends[2].y)+hook+Vector2.DOWN*5.
		var bow_pole:Vector2=bow_base+axis*(ends[0].y-ends[2].y)
		var bow_collar:Vector2=bow_base+axis*(ends[0].y-ends[1].y)
		var bow_bracket:Vector2=bow_pole+hook
		return {"base":bow_base.round(),"collar":bow_collar.round(),"pole":bow_pole.round(),"bracket":bow_bracket.round(),"center":(bow_bracket+Vector2.DOWN*5.).round(),"angle":0.}
	return {"base":ends[0],"collar":ends[1],"pole":ends[2],"bracket":ends[3],"center":ends[4],"angle":angle}

const MOUNTED_LAMP := ["...r...","..oro..",".ogoro.","rbnnnbr","roghgor","rghwgrr","roghror",".orrro.","..rnr.."]
const MOUNTED_LAMP_EMPTY := ["...r...","..oro..",".ogoro.","rbnnnbr","rnbvbor","rbvubrr","rnbvbr.",".orrro.","..rnr.."]

func draw_mounted_lantern() -> void:
	var f:=mounted_fixture()
	var base:Vector2=f.base
	var collar:Vector2=f.collar
	var pole:Vector2=f.pole
	var bracket:Vector2=f.bracket
	var center:Vector2=f.center
	var angle:float=f.angle
	if lantern_lit:
		mounted_wick=center+Vector2(.5,.5)
		self_light_cores[0]=mounted_wick
	part("backpost"+str(mirror)+str(lantern_lit),func():
		var lip:=Vector2.LEFT.rotated(angle)
		# Worn buckled iron and leather base fits the old back socket.
		stroke(base,collar,"b",2)
		stroke(base+lip,collar+lip,"r")
		stroke(base,pole,"s",2)
		stroke(collar,pole,"t")
		pixel(base,"o")
		pixel(collar,"o")
		pixel(collar.lerp(pole,.58),"m")
		# Forward bend and short drop suspend the pierced brass cage.
		var neck:=pole.lerp(bracket,.48)+Vector2.UP.rotated(angle)
		stroke(pole,neck,"s",2)
		stroke(neck,bracket,"t")
		pixel(neck,"m")
		pixel(bracket,"o")
		stroke(bracket,center+Vector2(0,-4).rotated(angle),"r")
		var rows:=MOUNTED_LAMP if lantern_lit else MOUNTED_LAMP_EMPTY
		if absf(angle)<.001: stamp(center,rows)
		else:
			for y in range(-6,7):
				for x in range(-6,7):
					var local:=Vector2i(Vector2(x,y).rotated(-angle).round())
					if absi(local.x)>3 or absi(local.y)>4: continue
					var code:String=rows[local.y+4][local.x+3]
					if code!=".": pixel(center+Vector2(x,y),code)
		if lantern_lit:
			for offset in [Vector2.ZERO,Vector2.UP,Vector2.DOWN]:
				var at:=origin+Vector2i((center+offset.rotated(angle)).round())
				sheet.set_pixelv(at,Color("ffe5a0"))
				surface.set_pixelv(at,TorchFlame.HOT_MATERIAL)
		)

# The rear carry is deliberately not the sword's down-sloping rest
# vector: that projection foreshortened the spear into a stub. Keep a
# long narrow shaft in all three northern views. Canonical right-hand
# north tips slightly right; render() mirrors the entire left-hand pose.
const SWORD_STAB_LENGTH:=25. # grip to point; pommel extends 3 additional texels
const POLE_GRIP_SHIFT:=8.
const POLE_BUTT_LENGTH:=16.
const SPEAR_STAB_LENGTH:=40.0928 # grip to point; 16 more to butt, unchanged total 56.0928
const POLE_PREV_GRIP_LENGTH:=SPEAR_STAB_LENGTH+POLE_GRIP_SHIFT
const MACE_HAFT_SCALE:=.56
const MACE_BUTT_LENGTH:=6.
# The relaxed axe carry is almost level in world space, held nine degrees
# above the floor rather than pitched steeply down like a sword. Project
# its constant-length haft through the same .51 ground-depth factor: side
# views stay nearly horizontal, north/south naturally foreshorten.
const AXE_CARRY_PITCH:=PI/20.
# Total haft-to-head reach is now 22.6 native texels, down from 29.88.
# Retain the native steel head; shorten only its wooden haft.
const AXE_HAFT_SCALE:=.48
const AXE_BUTT_LENGTH:=6.
func axe_carry_axis(fore:Vector2)->Vector2:
	return (fore*Vector2(1.,.51)*cos(AXE_CARRY_PITCH)+Vector2.UP*sin(AXE_CARRY_PITCH))*26.

func fixed_carry_axis(item:String,fore:Vector2,sword_axis:Vector2) -> Vector2:
	var direction:=sword_axis.normalized()
	if item in AIMED_WEAPONS and fore.y<-.99:
		# Slight tilt to the weapon hand; reflection supplies the opposite
		# anatomical hand without altering the precise blade length.
		direction=Vector2(.10,-1.).normalized()
	elif item in POLE_WEAPONS and fore.y<-.3:
		direction=fore.normalized()
	elif item in POLE_WEAPONS and absf(fore.x)>.95:
		# Both profile spear poses now interpolate smoothly between the
		# adjacent southern/northern diagonals, in either weapon hand.
		direction=Vector2(signf(fore.x),.18).normalized()
	# held() applies the existing weapon multiplier. Keep the actual
	# grip-to-tip and grip-to-butt lengths constant, not just the atlas
	# vector before that multiplier.
	return direction*(POLE_PREV_GRIP_LENGTH/1.42 if item in POLE_WEAPONS else SWORD_STAB_LENGTH)

# Keep the shoulder anchored to the ribcage and articulate the two arm
# segments independently. The elbow moves backwards first, then the
# forearm and upper arm unfold into one low forward line. The y
# foreshortening affects the arm only, not the actual facing of the tip.
# No overhead windup and no knife-like swing through the helmet.
func low_thrust_pose(item:String,start:Vector2,rest_grip:Vector2,rest_axis:Vector2) -> Dictionary:
	var f:float=j.frame
	var fore:Vector2=j.fore
	var plan:=Vector2(fore.x,fore.y*.42)
	var bend:=smoothstep(0.,3.,f)
	var extension:=smoothstep(3.,6.,f)
	var recovery:=smoothstep(9.,13.,f)
	var rest_elbow:=start.lerp(rest_grip,.52)+Vector2(0,2.)
	if northwest_heater() and not mirror: rest_elbow=j.torso+Vector2(1.,3.)
	var drawn_elbow:=start-plan*6.+Vector2(0,4.5)
	var drawn_grip:=start+plan*1.4+Vector2(0,5.)
	var extended_grip:=start+plan*12.5+Vector2(0,3.8+maxf(0.,-fore.y)*1.6)
	var extended_elbow:=start.lerp(extended_grip,.52)+Vector2(0,.35)
	var elbow:=rest_elbow.lerp(drawn_elbow,bend).lerp(extended_elbow,extension).lerp(rest_elbow,recovery)
	var grip:=rest_grip.lerp(drawn_grip,bend).lerp(extended_grip,extension).lerp(rest_grip,recovery)
	var aim:=thrust_aim if thrust_aim.length_squared()>.01 else fore
	# A sword has the same projected length it had in the carry pose.
	# The spear retains the prior long thrust length and damage balance.
	var pointed:=aim*(SWORD_STAB_LENGTH if item=="sword" else POLE_PREV_GRIP_LENGTH/1.33)
	# Rotate towards the facing rather than blending opposing vectors to
	# zero. Once pointed forward at frame 3, the weapon retains this
	# exact projected length through extension: only the grip advances.
	# Keep the entire registered contact window (through frame 12)
	# aimed exactly; the inactive final frame uses continuous time to
	# rotate back to carry without changing the existing physics clock.
	var turn:=bend if f<13. else 1.-smoothstep(0.,1.,thrust_settle)
	var axis:=Vector2.from_angle(lerp_angle(rest_axis.angle(),pointed.angle(),turn))*pointed.length()
	return {"elbow":elbow,"grip":grip,"axis":axis}

# Native, planted weapon plates. The sword edge is contiguous and tapers
# into one tip; guard width is projected by the actual heading.
func draw_axe_weapon(item:String,p:Vector2,axis:Vector2,far:bool)->void:
	var dir:=axis.normalized()
	var tip:=p+weapon_offset(item,axis)
	var heel:=p-dir*(POLE_BUTT_LENGTH if item=="halberd" else AXE_BUTT_LENGTH)
	var socket:=tip-dir*(6. if item=="halberd" else 0.)
	stroke(heel,socket,"r" if far else "o")
	stroke(heel,p+dir*2.,"b")
	if item=="battle_axe":stroke(heel,tip,"r",2)
	else:
		# Small steel butt cap, seated exactly on the same shaft endpoint.
		pixel(heel,"m")
		pixel(heel+dir,"t")
	for k in range(5,roundi(p.distance_to(socket)),7):pixel(p+dir*k,"r")
	var cells:=weapon_head_pixels(item,tip,dir)
	var lit:=Vector2.RIGHT if mirror else Vector2.LEFT
	for at:Vector2i in cells:
		var code:String=cells[at]
		# The bevel's selective light comes from the fixed screen-left
		# edge even if the actor is reflected into the other hand.
		if not cells.has(at+Vector2i(lit)) and code in ["t","m","p"]:code={"t":"m","m":"p","p":"l"}[code]
		if far:code={"h":"p","l":"p","p":"m","m":"t"}.get(code,code)
		pixel(Vector2(at),code)

func ease_held(item:String,p:Vector2,axis:Vector2,far:bool)->void:
	var dir:=axis.normalized()
	var tip:=p+weapon_offset(item,axis)
	var light:=Vector2(ease_light_x(),0.)
	match item:
		"halberd","battle_axe":draw_axe_weapon(item,p,axis,far)
		"sword":
			var cross:=p+dir*3.
			var pommel:=p-dir*3.
			stroke(pommel,cross,"b")
			pixel(pommel,"m")
			pixel(pommel+light,"p")
			pixel(pommel+Vector2.UP,"t")
			var guard_width:=maxf(1.,roundf(absf(j.fore.y)*2.))
			stroke(cross-Vector2(guard_width,0),cross+Vector2(guard_width,0),"m")
			pixel(cross+Vector2(ease_light_x()*guard_width,0),"p")
			var shoulder:Vector2=(cross+dir).round()
			var end:=tip.round()
			for y in range(roundi(shoulder.y),roundi(end.y)+1):
				var q:=Vector2(end.x,y)
				var terminal:=roundi(end.y)-y
				# Exactly two contiguous native columns until the tip.
				# No diagonally stepped side stripe or widening near the point.
				pixel(q,"p" if terminal>0 else "m")
				if terminal>2:pixel(q+light,"l" if y<shoulder.y+4 and not far else "m")
			pixel(end,"m")
		"mace":
			var center:=tip.round()
			stroke(p-dir*MACE_BUTT_LENGTH,center-Vector2.DOWN,"b",2)
			stroke(p-dir*(MACE_BUTT_LENGTH-1.)+light,center-Vector2.DOWN+light,"r")
			pixel(p-dir*MACE_BUTT_LENGTH,"m")
			# Flanged metal striking head, bright top/left faces and
			# dark socket, with the exact last texel above the contact.
			var rows:=[".tmt.","tstst","tstst",".tmt."]
			ease_stamp(center,rows,1,1.,far)
			pixel(center+light,"p" if not far else "m")
		"spear":
			var heel:=p-dir*POLE_BUTT_LENGTH
			var socket:=tip-dir*6.
			stroke(heel,socket,"r")
			for k in range(3,roundi(heel.distance_to(socket)),7):pixel(heel+dir*k,"o")
			# A narrow triangular point, not a bulky circular head.
			for k in range(6):
				var q:=tip-dir*k
				pixel(q,"p" if k<4 else "m")
				if k in [3,4]:
					pixel(q+light,"l" if not far else "m")
					pixel(q-light,"t")
			pixel(tip,"p")

func held(item: String,p: Vector2,axis: Vector2,far: bool, striking:=false) -> void:
	if item=="rocket":
		preload("res://rocket_art.gd").paint(sheet,surface,origin,p,j.fore,far)
		return
	if item in ClericalArt.ITEMS:
		ClericalArt.paint(sheet,surface,origin,item,p,j.fore,p.y+axis.y,censer_sway,far,mirror)
		return
	var dir:=axis.normalized()
	if j.clip=="AtEase" and item in WEAPONS:
		ease_held(item,p,axis,far)
		return
	match item:
		"torch","lantern":
			var center:=flame_center(item,p,axis)
			if item=="torch":
				var shaft:=p.direction_to(center)
				stroke(p-shaft*3.,center,"b",2)
				stroke(p,center,"o")
				if striking and j.frame>=2 and j.frame<=11:
					stamp_strike_flame(center)
				else:
					stamp_torch_flame(center)
			else:
				stroke(p,p+Vector2(0,4),"o")
				stamp(center,LAMP if lantern_lit else ["..o..",".r.r.","rbvbr","rbvbr","rbvbr","roror","ororo"])
				# Empty lantern retains its housing, with no luminous wick.
				if lantern_lit:
					for offset in [Vector2.ZERO,Vector2.UP,Vector2.DOWN]:
						var at:=origin+Vector2i((center+offset).round())
						sheet.set_pixelv(at,Color("ffe5a0"))
						surface.set_pixelv(at,TorchFlame.HOT_MATERIAL)
		"shield","wooden_shield","plain_shield","plain_wooden_shield":
			paint_shield(p.round(),item,far)
		"round_wooden_shield": paint_round_wooden_shield(p.round(),far)
		"buckler": stamp(p.round(),BUCKLER)
		"halberd","battle_axe":draw_axe_weapon(item,p,axis,far)
		"mace":
			var end:=p+weapon_offset(item,axis)
			stroke(p-dir*MACE_BUTT_LENGTH,end,"r",2)
			stamp(end,MACE)
		"spear":
			var tip:=p+weapon_offset(item,axis)
			var socket:=tip-dir*6.
			var heel:=p-dir*POLE_BUTT_LENGTH
			# One native texel of oak all the way from butt to iron socket;
			# only the small bound socket/wooden grip get a second texel.
			stroke(heel,socket,"r" if far else "o")
			stroke(heel,p-dir*3.,"r")
			for k in range(5,roundi(p.distance_to(socket)),7):
				pixel(p+dir*k,"r")
			stroke(p-dir*2.,p+dir*2.,"b")
			var leaf:=spear_head_cells(tip,dir)
			for at:Vector2i in leaf:
				var code:String=leaf[at]
				pixel(Vector2(at),code if not far else {"l":"p","p":"m","m":"t"}.get(code,code))
		"sword":
			var normal:=Vector2(-dir.y,dir.x)
			var tip:=p+weapon_offset(item,axis)
			var crossbar:=p+dir*3.
			stroke(p-dir*3.,crossbar,"r")
			stroke(crossbar+normal,tip,"s")
			stroke(crossbar,tip,"m" if far else "p")
			stroke(crossbar,crossbar.lerp(tip,.38),"m" if far else "l")
			stroke(crossbar-normal*2.,crossbar+normal*2.,"o")
			pixel(p-dir*3.,"g")

# Project each scanline of the heater before assigning material. In the
# canonical left-hand pose the east edge turns toward us, while the west
# pose exposes almost the full face. Handedness reflects the whole pose.
# In reflected pose space canonical east is the actual right-hand west
# view. At rest the right arm carries the heater with the lining toward
# the camera; the actual chest-height Guard clip turns the face outward.
func right_hand_heater() -> bool:
	return mirror and look.right_arm in HEATERS

func shield_back() -> bool:
	if j.clip==Devotion.TAUNT:return j.fore.y>=-.2
	return j.fore.y<-.3 if j.clip=="AtEase" else j.fore.y<-.3 or (right_hand_heater() and j.fore.x>.99 and not j.get("guard",false))

# Future bandits can opt into this regardless of the character's crest.
# Blank or unknown designs automatically use the same plain wood face.
func plain_wooden_shield() -> bool:
	return bool(look.get("plain_wooden_shield",false)) or look.crest=="" or Heraldry.resolve(look.crest)!=look.crest

func wooden_front_ink(x:int,y:int,width:int) -> String:
	var column:=clampi(floori((float(x+width-1)+.5)*11./float(2*width-1)),0,10)
	return WOOD_FRONT[clampi(y-1,0,WOOD_FRONT.size()-1)][column]

# Native steel rim follows the complete stepped silhouette, not merely
# the first/last cell of each scanline. A colored face pixel must have
# a full 3x3 neighbourhood inside the projected shield body. Otherwise
# its diagonal corner would touch the background through a taper step.
# The stepped steel boundary is also the outer silhouette: no extra
# dark strip exists beyond the visible rim.
static func shield_inset(halves:Array,row:int,x:int)->bool:
	if row<=0 or row>=halves.size()-1:return false
	return absi(x)+1<=mini(int(halves[row-1]),mini(int(halves[row]),int(halves[row+1])))

# Independently placed native 15-row round shield, foreshortened
# horizontally for the eight headings. Uses shared wood and iron relief.
const ROUND_EXTENTS:=[2,4,5,6,6,7,7,7,7,7,6,6,5,4,2]
func paint_round_wooden_shield(p:Vector2,far:bool)->void:
	var back:=shield_back()
	var turned:bool=absf(j.fore.x)>.6
	var width:=4 if absf(j.fore.x)>.99 else (6 if turned or back else 7)
	if j.clip in ["AtEase",Devotion.TAUNT]:width=2 if absf(j.fore.x)>.95 else 5 if absf(j.fore.x)>.3 else 7
	var near_lip:bool=j.fore.x>.6 and j.fore.y>=-.01
	var halves:Array=[]
	for extent:int in ROUND_EXTENTS:halves.append(roundi(extent*width/7.))
	for row in ROUND_EXTENTS.size():
		var y:=row-7
		var half:int=halves[row]
		for x in range(-half,half+1):
			var q:=p+Vector2(x,y)
			var u:=float(x)*7./float(width)
			var code:="A"
			if not shield_inset(halves,row,x):
				code="m" if x<0 or y<0 else "s"
				if (x<=0 and y in [-5,-4,-1]) or (y==-7 and x<1): code="p"
				if not back and y>2 and x>=0: code="t"
				pixel(q,code)
				continue
			# Oak boards, fine splits and clusters of age-darkened grain.
			var plank:=roundi(u+7.)
			code=["U","A","B","A","U"][clampi(plank/3,0,4)]
			if plank in [3,7,11]: code="Z"
			if (y>3 and x>0) or (far and x>1):
				code="A" if code=="U" else ("B" if code=="A" else code)
			if not back and (plank in [1,5,9,13] and posmod(y+plank,7)==1):
				code="c" if x<1 else "B"
			if back:
				# Two rivets and a dark leather strap/vertical grab handle.
				if y in [-3,3] and abs(x)<half-1: code="b"
				if y in [-4,4] and abs(x)==mini(half-1,2): code="t"
				if x==0 and abs(y)<4: code="r"
			else:
				# Raised boss has a dark steel socket and small bright dome.
				var boss:=Vector2(u,y)
				if absf(boss.x)<=2.5 and abs(y)<=2 and boss.length_squared()<=8.:
					code="t"
					if absf(boss.x)<=1.5 and abs(y)<=1: code="p" if x<1 and y<1 else "m"
					if y==-1 and x<=0 and absf(boss.x)<1.5: code="l"
				elif (y in [-4,4] and abs(x)==mini(half-1,maxi(1,width-2))) or (y==0 and abs(x)==half-1):
					code="t" if y>0 else "p"
			pixel(q,code)
		# Lit near rim stays on the actual outermost silhouette texel.
		if near_lip and row>1 and row<13:
			pixel(p+Vector2(-half,y),"p" if row in [3,4,8] else "m")

func paint_shield(p:Vector2,item:String,far:bool) -> void:
	var plain:=item in ["plain_shield","plain_wooden_shield"]
	item=item.trim_prefix("plain_") if plain else item
	var back:=shield_back()
	var turned:bool=j.fore.x>.6 and not back
	# The torso-side (actual right) rim must remain visible for both the
	# right-hand west and southwest views, regardless of exposed face.
	var right_lip:bool=right_hand_heater() and j.fore.x>.6 and j.fore.y>=-.01
	var east_left_lip:bool=not mirror and j.fore.x>.6 and j.fore.y>=-.01
	var width:=4 if j.fore.x>.99 or (mirror and j.fore.x<-.99) else (5 if turned or back else 6)
	if j.clip in ["AtEase",Devotion.TAUNT]:
		width=2 if absf(j.fore.x)>.95 else 4 if absf(j.fore.x)>.3 else 6
		turned=false
		right_lip=false
		east_left_lip=false
	var badge:Image
	if not back and not plain and look.crest!="" and Heraldry.resolve(look.crest)==look.crest and not (item=="wooden_shield" and plain_wooden_shield()): badge=Heraldry.design(look.crest).shield
	var halves:Array=[]
	for y in SHIELD.size():
		var extent:int=(SHIELD[y].length()-1-SHIELD[y].count("."))/2
		halves.append(width-1 if y==0 else roundi(extent*width/6.))
	for y in SHIELD.size():
		var half:int=halves[y]
		var row:=p+Vector2(0,y-9)
		for x in range(-half,half+1):
			var q:=row+Vector2(x,0)
			# Every face pigment remains inside a closed native rim,
			# even where the tapered side steps diagonally inward.
			if not shield_inset(halves,y,x):
				var edge:="m" if x<0 else ("t" if back else "m")
				if y==0: edge="l" if x<0 else "m"
				elif turned and x>0: edge="l" if y in [2,3,10] else "p"
				elif j.fore.x<-.5 and j.fore.y>.3: edge="p" if y<12 else "m"
				elif x>0 and y in [1,8,13]: edge="p"
				elif x<0 and y in [2,3,10,14]: edge="p"
				elif y>=17: edge="t"
				if j.clip=="AtEase":edge="p" if x*ease_light_x()>0 and y<5 else "m" if x*ease_light_x()>=0 else "t"
				pixel(q,edge)
				continue
			if back:
				var code:="u" if x<0 else "d"
				if y==1 or abs(x)==half-1: code="v"
				if y in [2,14] and abs(x)==half-2: code="t"
				if item=="wooden_shield": code="b" if x%3==0 else "r"
				if y in [5,12] and abs(x)<4: code="b"
				if y in [5,12] and abs(x)==3: code="t"
				if abs(x)==2 and y>5 and y<12: code="r"
				if x==0 and y>5 and y<12: code="o"
				if y in [4,13] and x==0: code="m"
				pixel(q,code)
				continue
			if item=="wooden_shield" and not badge:
				var lit_x:= -x if j.clip=="AtEase" and mirror else x
				var grain:=wooden_front_ink(lit_x,y,width)
				# Darken the far edge and bottom in broad stepped planes
				# without sacrificing the authored plank seams or boss.
				if grain in ["A","U"] and (far or lit_x>1 and y>=10):
					grain="A" if grain=="U" else "B"
				if (y in [3,12] and abs(x)==mini(half-1,width-2) and half>=3):
					grain="t"
				pixel(q,grain)
				continue
			var light_x:float=-x if j.clip=="AtEase" and mirror else x
			var light:float=(1.03 if light_x<0 else .89)-.12*float(y>=12)-.08*float(abs(x)==half-1)
			if far: light*=.81
			pixel(q,"v" if x<0 and y<10 else ("u" if y<12 else "d"))
			if badge:
				# Sample the full inset at monotonically advancing native texel centres.
				var u:float=(x+width-1+.5)*badge.get_width()/float(2*width-1)
				var v:float=(y-1+.5)*badge.get_height()/float(SHIELD.size()-2)
				_native_crest(origin+Vector2i(q),badge,u,v,light,Heraldry.design(look.crest).dye)
		# Light the near steel lip itself, not another dark external row.
		if j.clip!="AtEase" and (east_left_lip or right_lip or ((j.fore.x<-.6 or (mirror and turned)) and j.fore.y>.3)) and y>0 and y<18:
			var lip:=-1 if east_left_lip or right_lip or (mirror and turned) else 1
			pixel(row+Vector2(lip*half,0),"l" if y in [2,3,9,13] else "p")

# The rig is reflected for right-hand shields; this identifies the actual
# screen-facing northwest heading independent of the equipment hand.
func northwest_view() -> bool:
	return int(j.get("side",-1))==(14 if mirror else 10)

func northwest_heater() -> bool:
	return northwest_view() and secondary in HEATERS and j.clip!="Fall"


func clip_hood_upper()->void:
	var area:=sheet.get_used_rect().intersection(hood_overlap.get_used_rect())
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if hood_overlap.get_pixel(x,y).a>0.:
				sheet.set_pixel(x,y,Color.TRANSPARENT)
				surface.set_pixel(x,y,Color.TRANSPARENT)

func clip_cape_upper()->void:
	if not CapeArt.active(look) and not CloakArt.active(look):return
	if not cape_overlap_ready:
		cape_overlap.fill(Color.TRANSPARENT)
		if CloakArt.active(look):
			if j.fore.y<=.3:CloakArt.back(cape_overlap,null,origin,j,look,false,mounted_heading>=0,mirror)
			CloakArt.front(cape_overlap,null,origin,j,look,false,mounted_heading>=0,mirror)
		else:
			if j.fore.y<=.3:CapeArt.drape(cape_overlap,null,origin,j,look,false,mounted_heading>=0,mirror)
			CapeArt.collar(cape_overlap,null,origin,j,look,false,mirror)
		cape_overlap_ready=true
	var area:=sheet.get_used_rect().intersection(cape_overlap.get_used_rect())
	for y in range(area.position.y,mini(area.end.y,origin.y+roundi(j.torso.y)+(8 if CloakArt.active(look) else 2))):
		for x in range(area.position.x,area.end.x):
			if cape_overlap.get_pixel(x,y).a>0.:
				sheet.set_pixel(x,y,Color.TRANSPARENT)
				surface.set_pixel(x,y,Color.TRANSPARENT)

# Stand with the planted weapon outside the ribs. The weapon's normal
# native geometry is reused at its unscaled length; only its orientation
# and the anatomical contact point change. The spear butt rests on the
# floor while the wrist grips higher on the continuous shaft.
# The sword remains a 25-native-texel grip-to-point weapon in physical
# space; planted slightly forward in depth it projects 20 vertical texels.
# This allows the palm to rest lower without resizing the authored sprite.
const EASE_SWORD_PROJECTION:=20.
func ease_far_rear_diagonal()->bool:
	return j.clip=="AtEase" and j.fore.y<-.3 and j.right.y<-.25 and absf(j.fore.x)<.95

func ease_far_plant(item:String)->Vector2:
	# Reuse the actual foot used by ease_legs, not a separate drawing pivot.
	# In the rear diagonal the right foot is behind the near foot. Plant
	# just at its visible heel's front edge (toward the screen plane), with
	# the upright shaft inside the outline, in front of the foot line but
	# anatomically behind the ribs. The reflected NE uses the same rule.
	var foot:=ease_foot_contact(1)
	if item in POLE_WEAPONS:
		# Ground polearms just ahead of that foot in the true facing plane.
		return (foot+Vector2(j.fore.x,j.fore.y)*1.5).round()
	return Vector2(foot.x+signf(j.right.x),foot.y+1.6).round()

func ease_default_plant(item:String)->Vector2:
	if ease_far_rear_diagonal():return ease_far_plant(item)
	var lateral:=signf(j.right.x*10.+j.fore.x*4.)
	if lateral==0.:lateral=signf(j.fore.x)
	if item in POLE_WEAPONS:
		# Plant relative to the visible foot line, not a hardcoded screen y.
		# Any lateral clearance is in the ground plane; the front component
		# follows heading, including the rear and diagonal views.
		var foot:=ease_foot_contact(1)
		return (foot+Vector2(j.right.x*3.4,0.)+Vector2(j.fore.x*6.2,j.fore.y*1.6)).round()
	return Vector2(lateral*11.+j.fore.x*1.4,clampf(roundf(.5+j.fore.y*.55),0.,1.)).round()

func ease_axe_ground_side(ground:Vector2)->float:
	var edge:=signf(ground.x*Vector2.DOWN.orthogonal().x)
	return edge if edge!=0. else 1.

func at_ease_arm(item:String,shoulder:Vector2)->Dictionary:
	var ground:=ease_default_plant(item)
	var grip:=Vector2.ZERO
	var elbow:=Vector2.ZERO
	var anchor:=Vector2.ZERO
	var axis:=Vector2.ZERO
	match item:
		"sword":
			# A straight blade in screen space, angled only in depth.
			# Palm sits directly above the little exposed pommel.
			axis=Vector2.DOWN*EASE_SWORD_PROJECTION
			anchor=ground-axis
			grip=anchor-Vector2.DOWN*4.
			elbow=shoulder.lerp(grip,.44)+Vector2(0,5.)
		"mace":
			axis=Vector2.DOWN*26.
			anchor=ground-Vector2.DOWN-weapon_offset(item,axis)
			grip=anchor-axis.normalized()*3.
			elbow=shoulder.lerp(grip,.48)+Vector2(0,3.)
		"battle_axe":
			axis=Vector2.DOWN*26.
			# The single cutting corner, not the middle of the socket,
			# touches the ground; the planted haft sits slightly inward.
			anchor=ground-Vector2.DOWN*4.-Vector2.DOWN.orthogonal()*ease_axe_ground_side(ground)*5.-weapon_offset(item,axis)
			grip=anchor-axis.normalized()*3.
			elbow=shoulder.lerp(grip,.48)+Vector2(0,3.)
		"spear","halberd":
			axis=Vector2.UP*(POLE_PREV_GRIP_LENGTH/1.42)
			anchor=ground+Vector2.UP*POLE_BUTT_LENGTH
			grip=Vector2(ground.x,shoulder.y+1.)
			elbow=shoulder.lerp(grip,.42)+Vector2(0,5.)
	return {"grip":grip,"elbow":elbow,"axis":axis,"anchor":anchor,"ground":ground}

# Directly south the shoulder plates turn anatomically about the ribcage.
# Mirror the shape, not its light: the existing stamp/ease_stamp routines
# re-author material shading toward the same upper-left light direction.
func pauldron_at(shoulder:Vector2,side:int,far:bool)->void:
	var south:bool=j.fore.y>.999
	var turn:int=side if south else int(j.flip)
	var shaded:=far and not south
	if j.clip=="AtEase":ease_stamp(shoulder,PAULDRON,turn,1.,shaded)
	else:stamp(shoulder,PAULDRON,turn,1.,shaded)

func south_surcoat_seam(plate:bool)->bool:
	return plate and look.surcoat and j.fore.y>.999

func censer_swing_hand(side:int)->bool:
	return j.clip in CenserSwingArt.CLIPS and side==CenserSwingArt.side_for(j.clip)*(-1 if mirror else 1)

func throwing_hand(side:int)->bool:
	return j.clip in THROW_CLIPS and side==((-1 if j.clip=="ThrowLeft" else 1)*(-1 if mirror else 1))

# The shoulder's anatomical depth dominates the two profile views.
# As the forearm winds back and casts, the grip approaches/recedes from
# the camera in the facing plane; southern gestures remain foreground,
# and the northern rear arm is naturally obscured by the ribs.
func throwing_front(side:int)->bool:
	var phase:=float(j.frame)/7.
	var wind:=smoothstep(0.,.29,phase)*(1.-smoothstep(.29,.57,phase))
	var cast:=smoothstep(.29,.57,phase)*(1.-smoothstep(.68,1.,phase))
	return float(j.right.y)*side+float(j.fore.y)*(.72-.42*wind+.30*cast)>.01

func unarmed_far_walk(side:int)->bool:
	return j.clip=="Walk" and primary.is_empty() and secondary.is_empty() and raised_mask==0 and absf(j.fore.x)>.6 and j.fore.y>.3 and j.right.y*side<-.3

func arm(side: int,front: bool,plate: bool,undercoat := false) -> void:
	var item:=primary if side==1 else secondary
	depth_layer=STRIKE_LAYER if side==1 else (SHIELD_LAYER if secondary in SHIELDS else BODY_LAYER)
	var start: Vector2=j.hand if side==1 else j.off
	var grip: Vector2=j.grip if side==1 else j.shield
	var blade: Vector2=j.blade
	# The studio's manual arm-raise is an overhead equipment pose, not
	# shielding. Heaters use the established Guard clip for the block.
	# Keep manual raise for weapons, lights and all other equipment.
	var raised: bool=item in LIGHTS or (item not in HEATERS and (raised_mask&(1 if side==1 else 2))!=0)
	var outward: Vector2=j.right*side
	var carry:=Vector2(outward.x*7.+j.fore.x*6.,-6.+outward.y*2.)
	if item=="torch" and absf(j.fore.x)>.99: carry.x+=j.fore.x*3.
	var elbow: Vector2
	var planted:bool=side==1 and j.clip=="AtEase" and item in WEAPONS and not raised
	var held_anchor:=Vector2.INF
	var swing_censer:=Vector2.INF
	var planted_ground:=Vector2.INF
	var low_jab:bool=side==1 and j.clip=="Jab" and item in AIMED_WEAPONS
	if side==1 and item in AIMED_WEAPONS and not j.cut and not raised and not cover_pose and j.clip!="Fall":
		blade=fixed_carry_axis(item,j.fore,blade)
	# Preserve real sweep samples 3..9, but transition from/to the same
	# near-horizontal carry at the start and end of all ordinary cuts.
	if item in ["battle_axe","mace"] and not raised and not cover_pose:
		if j.clip in ["Idle","Walk","Jump","Guard","JumpBrace","JumpBraceGuard"]+CenserSwingArt.CLIPS:
			blade=axe_carry_axis(j.fore)
		elif side==1 and j.cut and j.clip in Blade.CLIPS:
			var action:=smoothstep(0.,3.,j.frame)*(1.-smoothstep(9.,13.,j.frame))
			if action<1.:
				var resting:=axe_carry_axis(j.fore)
				var t:=clampf((j.frame-3.)/6.,0.,1.)
				var strike:=path(j.clip,t,j.fore)*26.
				blade=Vector2.from_angle(lerp_angle(resting.angle(),strike.angle(),action))*lerpf(resting.length(),strike.length(),action)
	# Long polearms also rotate and interpolate their projected length in
	# transitions rather than linearly blending opposing vectors to a stub.
	# The exact active strike samples retain their existing path.
	if side==1 and item in POLE_WEAPONS and j.cut and j.clip in Blade.CLIPS and not raised and not cover_pose:
		var action:=smoothstep(0.,3.,j.frame)*(1.-smoothstep(9.,13.,j.frame))
		if action<1.:
			var carry_axis:Vector2=(j.fore*Vector2(1.,.51)+Vector2(0.,.86))*(26./sqrt(2.))
			if j.side==12:carry_axis=Vector2(10.,7.5)
			var resting:=fixed_carry_axis(item,j.fore,carry_axis)
			var t:=clampf((j.frame-3.)/6.,0.,1.)
			var strike:=path(j.clip,t,j.fore)*26.
			blade=Vector2.from_angle(lerp_angle(resting.angle(),strike.angle(),action))*lerpf(resting.length(),strike.length(),action)
	if planted:
		var pose_:=at_ease_arm(item,start)
		grip=pose_.grip
		elbow=pose_.elbow
		blade=pose_.axis
		held_anchor=pose_.anchor
		planted_ground=pose_.ground
	elif low_jab:
		# Undo only the generic strike shoulder displacement. The body,
		# feet, opposing shield, and existing attack timing are unchanged.
		start=j.hand-j.fore*(4.5*smoothstep(3.,6.,j.frame)*(1.-smoothstep(9.,13.,j.frame)))
		var rest_grip:Vector2=start+Vector2(j.right.x*4.1,7.3+j.fore.y*1.1)+j.fore*1.4
		if northwest_heater() and not mirror: rest_grip.x=minf(rest_grip.x,j.torso.x+3.)
		var rest_axis:Vector2=(j.fore*Vector2(1.,.51)+Vector2(0.,.86))*(26./sqrt(2.))
		if j.side==12: rest_axis=Vector2(10.,7.5)
		rest_axis=fixed_carry_axis(item,j.fore,rest_axis)
		if item in POLE_WEAPONS: rest_axis*=1.42/1.33
		var jab:=low_thrust_pose(item,start,rest_grip,rest_axis)
		grip=jab.grip
		elbow=jab.elbow
		blade=jab.axis
	elif cover_pose:
		# High guard. Fists at cheek height, elbows tucked over the ribs.
		grip=j.neck+j.fore*3.5+j.right*side*3.7+Vector2(0,2.5)
		elbow=j.torso+j.right*side*4.+j.fore*2.+Vector2(0,5)
		blade=-j.right*side*Vector2(16.,3.)+j.fore*4.+Vector2(0,-6.)
	else:
		if side==1 and attack_light:
			grip=(j.rest_hand+carry).lerp(grip,torch_angle)
		elif raised and not (side==1 and j.cut and item in WEAPONS):
			grip=start+carry
		elif item=="":
			grip=start+Vector2(outward.x*3.6,9.)+j.fore*(1.4+side*j.gait*2.)
		if item=="battle_axe" and not raised:
			# Keep the gravity-facing head clear of the floor at maximum walk bob;
			# fade back to the original hand coordinate before physical contact.
			var carry_weight:=1. if j.clip in ["Idle","Walk","Jump","Guard","JumpBrace","JumpBraceGuard"] else 1.-smoothstep(0.,3.,j.frame)*(1.-smoothstep(9.,13.,j.frame)) if side==1 and j.cut and j.clip in Blade.CLIPS else 0.
			grip.y-=1.5*carry_weight
		elbow=start.lerp(grip,.52)+Vector2(0,4 if raised or j.guard else 2)
		if item=="" and not raised: elbow+=outward*1.35
		if unarmed_far_walk(side):
			# The far upper arm is mostly held in the torso's projected
			# thickness, not projected sideways like the near shoulder.
			# Keep a short hand swing at the contour as its depth changes.
			start=j.torso+Vector2(j.fore.x*3.3,-1.3)
			grip=start+Vector2(j.fore.x*(.7+side*j.gait*1.7),9.8)
			elbow=start.lerp(grip,.50)+Vector2(j.fore.x*.35,1.8)
		if item in HEATERS and j.fore.y<-.3:
			elbow=j.torso+Vector2(-7. if j.guard else -8.,4. if j.guard else 7.)
		# The anatomical right elbow is on the far side in NW.
		# Tuck it into the chest silhouette so the rear layer hides
		# it in the carry and Guard instead of projecting a second elbow.
		if northwest_heater() and not j.cut and side==(-1 if mirror else 1):
			elbow=j.torso+Vector2(-1. if mirror else 1.,3.)
			# Keep the far weapon wrist close enough to the ribs that
			# the lower arm does not create a second protruding elbow.
			if not mirror and not raised and (item in WEAPONS or item==""):
				grip.x=minf(grip.x,j.torso.x+3.)
	# A ceremonial object uses a dedicated relaxed, right-angle grip.
	# During normal locomotion the same fixed pose follows the moving
	# shoulder; a weapon in the other hand retains all existing attacks.
	if item in ClericalArt.ITEMS:
		if j.clip=="Fall":
			item=""
		else:
			var clergy:=ClericalArt.arm_pose(item,start,j,side)
			if item=="censer" and censer_swing_hand(side):
				clergy=CenserSwingArt.arm_pose(start,j,side)
				swing_censer=clergy.center
			grip=clergy.grip
			elbow=clergy.elbow
			blade=Vector2(0.,float(clergy.ground.y)-grip.y)
			raised=false
			if not undercoat:
				clerical_arm_poses[side*(-1 if mirror else 1)]={"item":item,"shoulder":start,"elbow":elbow,"grip":grip,"ground":clergy.ground,"front":front}
	var throws:bool=throwing_hand(side)
	if throws:
		# Stationary torso and lower body. Wind the elbow back, lift the
		# wrist alongside the head, throw forward and return to normal carry.
		var k:=float(j.frame)/7.
		var wind:=smoothstep(0.,.29,k)*(1.-smoothstep(.29,.57,k))
		var cast:=smoothstep(.29,.57,k)*(1.-smoothstep(.68,1.,k))
		var ready:Vector2=start+Vector2(outward.x*3.,9.)+j.fore*1.6
		var back:Vector2=start-j.fore*Vector2(4.,2.)+Vector2(outward.x*2.,-7.)
		var forward:Vector2=start+j.fore*Vector2(11.,5.)+Vector2(outward.x*1.5,-1.)
		grip=ready.lerp(back,wind).lerp(forward,cast)
		elbow=start.lerp(grip,.50)+Vector2(outward.x*2.,2.-3.*wind)
		item=""
		raised=false
	if item=="censer" and not undercoat:
		var hand:=side*(-1 if mirror else 1)
		var lid:Vector2=(swing_censer if swing_censer.is_finite() else ClericalArt.censer_center(grip,grip.y+blade.y,censer_sway))+Vector2.UP*3.+Vector2(.5,.5)
		censer_cores[hand]={"position":lid,"front":front}
	if side==1 and not undercoat:
		primary_arm_pose={"shoulder":start,"elbow":elbow,"grip":grip,"axis":weapon_offset(item,blade)}
		if planted:
			primary_arm_pose.held_anchor=held_anchor
			primary_arm_pose.ground=planted_ground
			primary_arm_pose.far_rear=ease_far_rear_diagonal()
			primary_arm_pose.physical_length=SWORD_STAB_LENGTH if item=="sword" else weapon_offset(item,blade).length()
	if side==1 and j.cut and not undercoat:
		strike_grip=grip
		strike_tip=flame_center(item,grip,blade) if item=="torch" else grip+weapon_offset(item,blade)
	if not undercoat and item in LIGHTS:
		var light: Vector2=j.rest_hand+carry+REST_FLAME if side==1 and attack_light else flame_center(item,grip,blade)
		var wick:=light.round()+Vector2(.5,.5)
		var hand:=side*(-1 if mirror else 1)
		if item=="torch" or lantern_lit:
			self_light_cores[hand]=flame_center(item,grip,blade).round()+Vector2(.5,.5)
		if item=="torch":
			wicks.insert(0,wick)
			torch_cores[hand]=self_light_cores[hand]
		elif lantern_lit: wicks.append(wick)
	var skin: Color=SKIN[look.skin]
	var sleeve: Color=tunic_dye() if look.tunic else AngelRobe.DYE if AngelArt.active(look) else skin
	if visible_chest()=="gambeson": sleeve=look.padding
	elif visible_chest()=="mail": sleeve=look.steel.darkened(.28)
	var name:="arm%s%s%s%s%s" % [side,raised,cover_pose,item,front]+str(garment_id())+visible_chest()+str(look.hood)
	if throws:name+=j.clip+throw_flask
	# Reflected NE shares canonical indices with ordinary NW. Keep the
	# adjusted NW elbow/grip parts separate when handedness is swapped.
	if northwest_heater(): name+="nw"
	var steel: Color=look.steel/Color("969692")
	# A sleeveless surcoat overlaps the sleeve seam. Only a lifted
	# forearm or an active strike crosses back over the fabric.
	var split: bool=front and look.surcoat and ((not plate and not primary_sleeve_front(side)) or south_surcoat_seam(plate))
	var lifted: bool=raised or j.guard or j.cut or planted or throws or item in ClericalArt.ITEMS
	# The near sleeve is wholly in front of the sleeveless garment in
	# profile and rear-diagonal canonical east; don't paint it twice.
	if undercoat and not split:
		depth_layer=BODY_LAYER
		return
	if not split or undercoat:
		part("upper"+name+str(plate)+("undercoat" if split and plate else ""),func():
			garment_limb(start,elbow,not front,plate,false)
			if plate and not has_hood_cape() and not CloakArt.active(look):
				pauldron_at(start,side,side!=j.near)
			if hood_blocks_upper and front and not undercoat and (plate or (not raised and not lifted)):
				clip_hood_upper()
			if front and not undercoat:clip_cape_upper()
			,steel if plate else sleeve,not plate)
	if not split or undercoat!=lifted:
		part("lower"+name+str(plate),func():garment_limb(elbow,grip,not front,plate,true),steel if plate else sleeve,not plate)
	if undercoat:
		depth_layer=BODY_LAYER
		return
	if throws and j.frame<4:
		part("throw flask"+name,func():
			var bottle:=FlaskArt.item_pixels(throw_flask)
			# The same native flask as the airborne sprite, anchored into the grip.
			var corner:=origin+Vector2i(grip.round())-Vector2i(3,8)
			for y in bottle.get_height():
				for x in bottle.get_width():
					var color:=bottle.get_pixel(x,y)
					if color.a>.5:
						var at:=corner+Vector2i(x,y)
						sheet.set_pixelv(at,color);surface.set_pixelv(at,Color(.42,.38,0.))
		)
	if item!="":
		var crest: String=look.crest if item in ["shield","wooden_shield"] and not (item=="wooden_shield" and plain_wooden_shield()) else ""
		# Only the torch part needs separate cached flame frames of a body pose.
		var flame_key: String="f%d"%flame_frame if item=="torch" else ("lit"+str(lantern_lit) if item=="lantern" else "c%d"%censer_sway if item=="censer" else "")
		if swing_censer.is_finite():
			part("censer swinging "+name+str(mirror),func():ClericalArt.paint_censer_at(sheet,surface,origin,grip,swing_censer,not front,mirror))
		else:part("held"+name+str(mirror)+crest+flame_key,func():held(item,held_anchor if planted else grip,blade,not front,side==1 and attack_light),Color.WHITE,false,item in SHIELDS)
	if item in HEATERS and shield_back():
		# Look into the bowl. The forearm crosses the lining and the
		# fingers wrap the vertical grip, behind the knight's shoulder.
		part("grasp"+name+str(plate),func():
			var handle:=grip.round()
			if skeletal() and not plate:
				garment_limb(elbow,handle,false,false,true)
				bone_hand(handle)
				return
			limb(elbow,handle,false)
			stamp(handle,[".pts","lmtn","pttn",".nsn"],1)
			,steel if plate else skin,not plate)
	if item not in SHIELDS:
		part("fist"+name+str(plate),func():
			if skeletal() and not plate:
				bone_hand(grip,not front)
				return
			if j.clip=="AtEase" and plate:ease_stamp(grip,FIST,1,1.,not front)
			else:stamp(grip,FIST,1,1.,not front),steel if plate else skin,not plate)
	depth_layer=BODY_LAYER

# Canonical E/NE are the anatomical right shoulder on the visible side.
# Reflection applies the identical rule to the left weapon hand in W/NW.
func primary_sleeve_front(side:int) -> bool:
	return side==1 and look.surcoat and visible_chest() in ["mail","gambeson"] and j.clip!="Fall" and int(j.side) in [0,14] and (primary in WEAPONS or primary in LIGHTS)

# Explicit rest joints, separately occluded arms and legs, and the same
# pigment/material routines as the moving wardrobe. There is no held item; worn lantern harness stays attached.
func rest_leg(side:int,lower_only:=false)->void:
	var leg_:Dictionary=j.rest_legs[side]
	var root:Vector2=leg_.hip
	var knee:Vector2=leg_.knee
	var ankle:Vector2=leg_.ankle
	var toe:Vector2=leg_.toe
	var far:bool=side!=j.near
	if bare_bone_legs():
		bone_leg(root,knee,ankle,toe,far,lower_only)
		return
	if not lower_only:
		stroke(root,knee,"n",3)
		stroke(root+Vector2.LEFT,knee+Vector2.LEFT,"s")
		stroke(root+Vector2.LEFT,root.lerp(knee,.45)+Vector2.LEFT,"t")
	if j.seated or j.fore.y<.45 or not lower_only or j.get("death",false):
		limb(knee,ankle,far)
		stroke(ankle,toe,"n",2)
		stroke(ankle+Vector2.LEFT,toe,"s")
		stroke(ankle+Vector2.UP,ankle.lerp(toe,.65)+Vector2.UP,"s" if far else "t")
	if visible_chest() in ["chestplate","reinforced_cuirass"]: stamp(knee,KNEE,j.flip,1.,far)
	else:
		if not j.seated:
			stroke(knee-Vector2(1,0),knee+Vector2(1,0),"n",3)
			stroke(knee-Vector2(1,1),knee+Vector2(1,-1),"t" if not far else "s")
		pixel(knee+Vector2.LEFT,"m" if not far else "t")
		pixel(knee,"s" if far else "t")

func taunt_shield(side:int,front:bool,elbow:Vector2,wrist:Vector2)->void:
	var item:=primary if side==1 else secondary
	if item not in SHIELDS:return
	var center:=elbow.lerp(wrist,.58)+Vector2(0,1.5)
	part("taunt shield "+item+str(side),func():
		if item=="buckler" and shield_back():
			stamp(center,["..mtt..",".tstst.","msbbbsm","msbrbsm","msbbbsm",".tstst.","..sss.."])
		else:held(item,center,Vector2.UP*26.,not front),Color.WHITE,false,true)

# Shield bowl is scheduled separately from the arm where perspective
# requires it. This keeps the extended wrist and forearm connected while
# the body occludes the strapped shield in the southern views.
func draw_taunt_shields(front:bool)->void:
	for side in [-1,1]:
		var a:Dictionary=j.rest_arms[side]
		taunt_shield(side,front,a.elbow,a.wrist)

func rest_arm(side:int,front:bool,plate:bool,steel:Color,skin:Color,undercoat:=false)->void:
	var a:Dictionary=j.rest_arms[side]
	var shoulder:Vector2=a.shoulder
	var elbow:Vector2=a.elbow
	var wrist:Vector2=a.wrist
	var sleeve:Color=tunic_dye() if look.tunic else AngelRobe.DYE if AngelArt.active(look) else skin
	if visible_chest()=="gambeson": sleeve=look.padding
	elif visible_chest()=="mail": sleeve=look.steel.darkened(.28)
	var split:=front and south_surcoat_seam(plate)
	if undercoat and not split:return
	var name:="rest arm"+str(side)+str(garment_id())+visible_chest()+str(look.hood)+str(split)+str(undercoat)
	if j.clip==Devotion.TAUNT and not undercoat and shield_back() and Devotion.taunt_shield_plane(j.fore)==0:taunt_shield(side,front,elbow,wrist)
	part(name,func():
		if not split or undercoat:
			garment_limb(shoulder,elbow,not front,plate,false)
			if plate and not has_hood_cape() and not CloakArt.active(look): pauldron_at(shoulder,side,not front)
			if hood_blocks_upper and front and not j.has("bow"): clip_hood_upper()
			if front and not undercoat and not j.has("bow"):clip_cape_upper()
		if not split or not undercoat:
			garment_limb(elbow,wrist,not front,plate,true)
		,steel if plate else sleeve,not plate)
	if undercoat:return
	if j.has("gesture"):
		if j.clip==Devotion.TAUNT:
			var item:=primary if side==1 else secondary
			if item in SHIELDS and not shield_back() and Devotion.taunt_shield_plane(j.fore)==0:taunt_shield(side,front,elbow,wrist)
			elif item not in SHIELDS and item!="":
				if item in LIGHTS:
					var light:=flame_center(item,wrist,Vector2.UP*26.).round()+Vector2(.5,.5)
					if item=="torch" or lantern_lit:
						self_light_cores[side]=light
						wicks.append(light)
					if item=="torch":torch_cores[side]=light
				part("taunt held "+item+str(side)+str(flame_frame),func():held(item,wrist,Vector2.UP*26.,not front))
		part("gesture hand "+str(side)+str(plate),func():
			if skeletal() and not plate:bone_hand(wrist,not front)
			else:
				var tip:=wrist+Vector2(j.fore)*Vector2(1.,.51)*1.25
				if j.clip in [Devotion.SIGN,Devotion.KNEEL_SIGN] and side==1:
					tip=wrist+Vector2.UP*1.6
				stroke(wrist,tip,"n",2)
				stroke(wrist+Vector2.LEFT,tip+Vector2.LEFT,"t")
			,steel if plate else skin,not plate)
		return
	if not j.seated: return # Joined hands use one anatomically connected plate.
	part("rest hand"+str(side)+str(plate),func():
		if skeletal() and not plate:
			bone_hand(wrist,not front)
			return
		if float(j.rest_t)>.5 and side==-1:
			# Palm flat onto the floor, fingers fan away behind the hip.
			var tip:Vector2=wrist-Vector2(j.ground_fore)*1.8-Vector2(j.right)*.6
			stroke(wrist,tip,"n",3)
			stroke(wrist+Vector2.LEFT,tip+Vector2.LEFT,"t")
		else:
			# Relaxed, open hand lies over the top of the raised knee.
			var tip:Vector2=wrist+Vector2.DOWN*2.+Vector2(j.ground_fore)*.8
			stroke(wrist,tip,"n",3)
			stroke(wrist+Vector2.LEFT,tip+Vector2.LEFT,"t")
		,steel if plate else skin,not plate)

func prayer_palms(plate:bool,steel:Color,skin:Color)->void:
	part("prayer palms"+str(plate),func():
		var p:Vector2=j.palms
		if skeletal() and not plate:
			bone_line(Vector2(j.rest_arms[-1].wrist),p,2)
			bone_line(Vector2(j.rest_arms[1].wrist),p,3)
			bone_hand(p)
			return
		# Two resting wrists converge under two upright joined palms.
		# The tips form a single narrow steeple, not a held object.
		stroke(Vector2(j.rest_arms[-1].wrist),p+Vector2.DOWN,"s",2)
		stroke(Vector2(j.rest_arms[1].wrist),p+Vector2.DOWN,"t",2)
		stroke(p+Vector2.DOWN,p+Vector2.UP*3.,"n",3)
		stroke(p+Vector2.LEFT,p+Vector2(-1,-2),"t")
		stroke(p,p+Vector2.UP*3.,"m")
		pixel(p+Vector2(1,-1),"s")
		,steel if plate else skin,not plate)

# The cape's back plane and collar are ordinary cached body parts; using
# the part compositor preserves heraldic stamps, shield masks and materials.
func angel_root()->Vector2:
	var root:Vector2=j.torso+Vector2.UP*2.
	if j.has("bow") and j.bow.bend>.001:root=Devotion.bow_point(root,j.bow)
	return root

func draw_angel_wings(front:bool)->void:
	if not AngelArt.active(look):return
	if j.get("death",false):
		for side:int in [-int(j.near),int(j.near)]:
			if AngelArt.front_side(j.fore,j.right,side)==front:
				part("angel death wing "+str(side),func():AngelArt.paint_death_wing(sheet,surface,origin,j.fore,side,j.frame,angel_wing_phase))
		return
	var root:=angel_root()
	if angel_wing_phase==AngelArt.PROTECT_PHASE:
		# Protect wraps in front of and behind the actor in one actual
		# pair; a scalar side order cannot describe chest crossings.
		part("angel protect "+str(front),func():AngelArt.paint_protect_pair(sheet,surface,origin,root,j.fore,front,mirror))
		return
	# Wing-specific page key; the ordinary male body stays in its native
	# animation bank even while the wings spread, flap or fold.
	var previous:=key
	key=Vector3i(previous.x,previous.y+20*(roundi(angel_wing_phase.x*64.)+128*(roundi(angel_wing_phase.y*64.)+64)),previous.z)
	for side:int in [-int(j.near),int(j.near)]:
		if AngelArt.front_side(j.fore,j.right,side)!=front:continue
		var name:="angel wing %d"%side
		if mounted_heading>=0:name+="#ride"+str(mounted_heading)+str(mount_stirrups)
		part(name,func():AngelArt.paint_wing(sheet,surface,origin,root,j.fore,side,angel_wing_phase,mirror))
	key=previous

func draw_angel_halo(front:bool)->void:
	if not AngelArt.active(look) or AngelArt.halo_front(j.fore)!=front:return
	# The head stamps and disc share the same snapped rigid pivot.
	# During a prostration, apply exactly the head's inverse native
	# transform rather than repositioning an upright disc independently.
	if j.has("bow") and j.bow.bend>.001:
		sheet.fill(Color.TRANSPARENT);surface.fill(Color.TRANSPARENT)
		AngelArt.paint_halo(sheet,surface,origin,j.neck,j.fore,mirror)
		Devotion.warp(sheet,surface,origin,j.bow,true)
		var box:=sheet.get_used_rect()
		pixels.blit_rect_mask(sheet,sheet,box,box.position)
		relief.blit_rect_mask(surface,sheet,box,box.position)
	else:
		AngelArt.paint_halo(pixels,relief,origin,j.neck,j.fore,mirror)

func draw_cape(front:bool)->void:
	if CloakArt.active(look):
		if j.has("bow") and j.bow.bend>.001:
			if (front and (j.fore.y<=.3 or j.bow.bend>.15)) or (not front and j.fore.y>.3):
				part("cape back cloak bow "+str(front),func():CloakArt.back(sheet,surface,origin,j,look,false,false,mirror,1 if front else -1))
		elif (front and j.fore.y<=.3) or (not front and j.fore.y>.3):
			part("cape back cloak "+str(mounted_heading>=0),func():CloakArt.back(sheet,surface,origin,j,look,false,mounted_heading>=0,mirror))
		if front:part("cape collar cloak",func():CloakArt.front(sheet,surface,origin,j,look,false,mounted_heading>=0,mirror))
		return
	if not CapeArt.active(look):return
	if j.has("bow") and j.bow.bend>.001:
		# Each bow layer samples the same cloth surface, exposing only
		# the part whose projected depth lies on that side of the ribs.
		if (front and (j.fore.y<=.3 or j.bow.bend>.15)) or (not front and j.fore.y>.3):
			part("cape back bow "+str(front),func():CapeArt.drape(sheet,surface,origin,j,look,false,false,mirror,1 if front else -1))
		if front:part("cape collar",func():CapeArt.collar(sheet,surface,origin,j,look,false,mirror))
		return
	if front:
		if j.fore.y<=.3:part("cape back"+str(mounted_heading>=0),func():CapeArt.drape(sheet,surface,origin,j,look,false,mounted_heading>=0,mirror))
		part("cape collar",func():CapeArt.collar(sheet,surface,origin,j,look,false,mirror))
	elif j.fore.y>.3:
		part("cape back"+str(mounted_heading>=0),func():CapeArt.drape(sheet,surface,origin,j,look,false,mounted_heading>=0,mirror))

func lute_dress(clip:String,frame:int,heading:int)->void:
	var sitting:=clip=="SitLute"
	var joints:=rest_joints("SitDown",8 if sitting else 0,heading)
	joints.clip=clip
	joints.frame=posmod(frame,LuteArt.CLIPS[clip])
	joints.seated=sitting
	joints.gesture=true
	joints.lute=LuteArt.pose(joints)
	joints.rest_arms=joints.lute.arms
	rest_dress(joints)

func draw_lute()->void:
	if not j.has("lute"):return
	part("lute instrument",func():LuteArt.paint(sheet,surface,origin,j.lute))

func lute_fingers(plate:bool,steel:Color,skin:Color)->void:
	# The instrument rests in front of the sleeves. Only the hands
	# cross its soundboard/fretboard: this keeps the full pear/neck
	# silhouette legible without a floating wrist in the profile.
	for side in [-1,1]:
		var grip:Vector2=j.rest_arms[side].wrist
		part("lute fingers "+str(side)+str(plate),func():
			var tip:=grip+Vector2(j.lute.v)*(.85 if side==1 else -.85)
			stroke(grip,tip,"n",2)
			pixel(grip+Vector2.LEFT,"t")
			,steel if plate else skin,not plate)

func devotional_dress(clip:String,frame:int,heading:int)->void:
	var kneel:=clip in [Devotion.KNEEL_SIGN,Devotion.PROSTRATION]
	var joints:=rest_joints("Pray" if kneel else "SitDown",0,heading)
	joints.clip=clip
	joints.frame=frame
	joints.gesture=true
	joints.seated=false
	if clip==Devotion.PROSTRATION and frame in [0,16] or clip==Devotion.KNEEL_SIGN and frame in [0,19]:
		joints.erase("gesture")
		rest_dress(joints)
		return
	if not kneel:joints.rest_t=0.
	if clip==Devotion.TAUNT:joints.rest_arms=Devotion.taunt_arms(joints)
	elif clip==Devotion.PROSTRATION:
		joints.bow=Devotion.bow_geometry(joints,joints.torso,joints.neck)
		joints.rest_arms=joints.bow.arms
		for side in [-1,1]:
			joints.rest_legs[side].hip+=Vector2(joints.bow.dst_hip)-Vector2(joints.bow.hip)
	else:joints.rest_arms=Devotion.sign_arm(joints,joints.torso,joints.neck)
	rest_dress(joints)

func rest_dress(joints:Dictionary)->void:
	_cynocephalus_landmarks(joints)
	# Taller Angel shoulders must lift the instrument as well as both hands.
	if AngelArt.active(look) and joints.has("lute"):
		joints.lute=LuteArt.pose(joints)
		joints.rest_arms=joints.lute.arms
	j=joints
	if mounted_heading>=0:
		j.mount_cape_frame=mount_cape_frame
		j.mount_axis=_mounted_axis()
	cape_overlap_ready=false
	strike_depth=false
	torch_angle=0.
	var plate:bool=visible_chest() in ["chestplate","reinforced_cuirass"]
	hood_blocks_upper=has_hood_cape()
	if hood_blocks_upper:
		hood_overlap.fill(Color.TRANSPARENT)
		GarmentArt.hood_cape(hood_overlap,null,origin,j,look.hood_color,look.hood=="hood_down",plate)
	var steel:Color=look.steel/Color("969692")
	var skin:Color=SKIN[look.skin]
	var rear:bool=j.fore.y<-.3
	var front_r:bool=j.right.y>.3 or j.fore.y>.3
	var front_l:bool=j.right.y<-.3 or (absf(j.fore.y)>.6 and j.seated) or (not j.seated and j.fore.y>.3)
	if j.has("gesture"):
		front_r=Devotion.sign_arm_front(j,1)
		front_l=Devotion.sign_arm_front(j,-1)
	var bow_lantern_front:bool=j.has("bow") and j.bow.bend>.55
	if lantern_mounted and not rear and not bow_lantern_front: draw_mounted_lantern()
	draw_cape(false)
	draw_angel_wings(false)
	if not AngelArt.active(look) or absf(j.fore.x)<=.95:draw_angel_halo(false)
	var taunt_plane:=Devotion.taunt_shield_plane(j.fore) if j.clip==Devotion.TAUNT else 0
	if taunt_plane<0:draw_taunt_shields(false)
	if not front_r: rest_arm(1,false,plate,steel,skin)
	if not front_l: rest_arm(-1,false,plate,steel,skin)
	if rear:draw_lute()
	if not j.has("gesture") and not j.seated and rear: prayer_palms(plate,steel,skin)
	var leg_color:Color=steel if plate else Color("754e36") if look.tunic or AngelArt.active(look) else skin
	for side:int in [-int(j.near),int(j.near)]:
		part("rest leg"+str(side)+str(plate),func():rest_leg(side),leg_color,not plate)
	var bare:bool=not plate and not look.tunic and not AngelArt.active(look) and visible_chest()=="" and not look.surcoat
	if bare: part("rest body",body,skin,true)
	part("rest neck",func():
		if skeletal():bone_neck()
		else:stroke(j.torso,j.neck,"s",4),skin,true)
	if AngelArt.active(look):
		if j.get("death",false) and int(j.frame)>=3:part("death angel skirt",func():AngelRobe.fallen_skirt(sheet,surface,origin,j))
		part("angel white robe"+("#ride"+str(mounted_heading) if mounted_heading>=0 else ""),func():AngelRobe.body(sheet,surface,origin,j,mounted_heading>=0))
	if look.tunic:
		if GarmentArt.special(garment_id()):
			part("rest garment "+garment_id()+str(garment_id()=="cassock" and neckwear_visible()),func():GarmentArt.body(sheet,surface,origin,j,garment_id(),false,not neckwear_visible()))
		else: part("rest tunic"+(" fine" if garment_id()==FineArt.TUNIC else ""),func():coat("tunic"),tunic_dye(),true)
	if has_padding(): part("rest quilt"+str(has_mail()),func():coat("gambeson"),look.padding,true)
	if has_mail(): part("rest mail"+str(plate),func():coat("mail"))
	if plate:
		part("rest plate",func():
			stamp(j.torso+Vector2(0,4),PLATE,j.flip)
			stroke(j.torso+Vector2(0,-2),j.neck,"n",4),steel)
	if look.surcoat:
		if south_surcoat_seam(plate):
			if front_r:rest_arm(1,true,plate,steel,skin,true)
			if front_l:rest_arm(-1,true,plate,steel,skin,true)
		part("rest surcoat"+str(look.get("plain_surcoat",false))+look.crest+("#simple" if SurcoatArt.type_for(look)==SurcoatArt.SIMPLE else ""),func():coat("surcoat"),surcoat_dye(),true)
	if not bare and (not plate or look.surcoat) and (not AngelArt.active(look) or look.tunic or look.surcoat or visible_chest()!="") and (not GarmentArt.special(garment_id()) or look.surcoat or visible_chest()!=""):
		part("rest belt"+(" fine" if garment_id()==FineArt.TUNIC and visible_chest()=="" and not look.surcoat else ""),belt)
	draw_worn_neckwear()
	draw_cape(true)
	if has_hood_cape(): part("rest cowl"+look.hood+look.hood_color.to_html()+str(plate),func():GarmentArt.hood_cape(sheet,surface,origin,j,look.hood_color,look.hood=="hood_down",plate))
	var angel_head_drawn:=AngelArt.active(look) and AngelArt.halo_front(j.fore)
	var angel_profile:=AngelArt.active(look) and absf(j.fore.x)>.95 and angel_wing_phase!=AngelArt.PROTECT_PHASE
	if angel_head_drawn:head()
	if lantern_mounted and (rear or bow_lantern_front):
		if not angel_head_drawn and not angel_profile:head()
		draw_mounted_lantern()
	# Near/front bent knee and shins cross the draped hem. Only repaint
	# below the knee, never cut the torso or replace its heraldry.
	if float(j.rest_t)>.25 and (not AngelArt.active(look) or plate) and not (j.get("death",false) and int(j.frame)>=10):
		if j.fore.y>.25:
			for side:int in [-int(j.near),int(j.near)]:
				part("rest front leg"+str(side)+str(plate),func():rest_leg(side,true),leg_color,not plate)
		elif absf(j.fore.x)>.6:
			var side:int=j.near
			part("rest front leg"+str(side)+str(plate),func():rest_leg(side,true),leg_color,not plate)
	if not angel_head_drawn and not angel_profile and not (lantern_mounted and (rear or bow_lantern_front)): head()
	if front_r: rest_arm(1,true,plate,steel,skin)
	if front_l: rest_arm(-1,true,plate,steel,skin)
	if j.has("lute") and not rear:
		draw_lute()
		lute_fingers(plate,steel,skin)
	if taunt_plane>0:draw_taunt_shields(true)
	if not j.has("gesture") and not j.seated and not rear: prayer_palms(plate,steel,skin)
	# Near/rear flight feathers cover arms, hands and held objects at
	# their intersections. Preserve the profile head/halo plane above
	# the wing roots, just as in the standing rig.
	draw_angel_wings(true)
	if angel_profile:head()

# Lengthen the leg skeleton, not any painted plate: planted feet retain
# their authored ground contacts. The upper body moves as one connected
# native-grid figure. During a horizontal cut the wrist still traverses
# precisely the existing canonical blade path, keeping its motion mask
# and its steel contact at the exact same height; only shoulder elevation
# changes. Jabs derive their own mask from the actual projected wrist.
func _cynocephalus_landmarks(pose_joints:Dictionary)->void:
	if pose_joints.get("death",false):return # Already physically solved tall/short leg lengths.
	if not CynocephalusArt.active(look) and not AngelArt.active(look):return
	var rest:bool=pose_joints.get("rest",false)
	var height:=5. if AngelArt.active(look) else CYN_BODY_LIFT
	var lift:=height*(1.-float(pose_joints.get("rest_t",0.)) if rest else 1.-float(pose_joints.get("fallen",0.)))
	var offset:=Vector2.UP*roundf(lift)
	for name in ["hip","torso","neck","hand","off","shield","rest_hand"]:
		pose_joints[name]=Vector2(pose_joints[name])+offset
	var action:=smoothstep(0.,3.,float(pose_joints.frame))*(1.-smoothstep(9.,13.,float(pose_joints.frame))) if pose_joints.cut and pose_joints.clip!="Jab" else 0.
	pose_joints.grip=Vector2(pose_joints.grip)+offset*(1.-action)
	if rest:
		for side in [-1,1]:
			pose_joints.rest_legs[side].hip=Vector2(pose_joints.rest_legs[side].hip)+offset
			for joint in ["shoulder","elbow","wrist"]:
				pose_joints.rest_arms[side][joint]=Vector2(pose_joints.rest_arms[side][joint])+offset
		pose_joints.palms=Vector2(pose_joints.palms)+offset

func dress(joints: Dictionary) -> void:
	_cynocephalus_landmarks(joints)
	cape_overlap_ready=false
	var plate:bool=visible_chest() in ["chestplate","reinforced_cuirass"]
	hood_blocks_upper=has_hood_cape() and (plate or (not joints.cut and not joints.guard))
	if hood_blocks_upper:
		hood_overlap.fill(Color.TRANSPARENT)
		GarmentArt.hood_cape(hood_overlap,null,origin,joints,look.hood_color,look.hood=="hood_down",plate)
	j=joints
	if mounted_heading>=0:
		j.mount_cape_frame=mount_cape_frame
		j.mount_axis=_mounted_axis()
	var steel: Color=look.steel/Color("969692")
	var skin: Color=SKIN[look.skin]
	cover_pose=j.guard and secondary not in SHIELDS
	attack_light=j.cut and primary=="torch"
	# All actual moving attack poses, including aerial clips and mirrored
	# weapons, use the same local depth rule. Rest and Guard are unchanged.
	# When the weapon is in the actual right hand and the shield in the
	# left, SW and W face away behind the near bowl; retain ordinary depth.
	var behind_left_shield:bool=not mirror and int(j.side) in [6,8]
	strike_depth=j.cut and j.frame>0 and j.frame<13 and not behind_left_shield and (primary in WEAPONS or primary=="torch") and secondary in SHIELDS
	# Resolve only visible shield overlap; ordinary torso/head and wing
	# occlusion stays intact. A physical side-to-side censer crosses the
	# shield in either handed rig, even on the ordinarily shield-first profile.
	if primary=="censer" and secondary in SHIELDS and censer_swing_hand(1) and j.frame>0 and j.frame<CenserSwingArt.FRAMES-1:strike_depth=true
	torch_angle=smoothstep(0.,3.,j.frame)*(1.-smoothstep(9.,13.,j.frame)) if attack_light else 0.
	# Equipment behind the shoulder plane must not cover the head.
	var rear: bool=j.fore.y<-.3
	var front_r: bool=j.front if j.cut else not rear and (j.front or (primary in LIGHTS and j.right.y>-.95) or cover_pose)
	if j.cut:
		# A far shoulder stays behind the ribs. The near shield keeps
		# its own depth throughout the wind-up, strike and recovery.
		if rear or j.right.y<-.95: front_r=false
		elif j.right.y>.95: front_r=true
		elif attack_light and torch_angle<.5: front_r=true
	# On the near-side profile/rear diagonal, a sleeveless surcoat cannot
	# occlude the whole anatomical right shoulder, weapon arm or shaft butt.
	# The shield-depth resolver below still enforces the established
	# shield occlusion exceptions independently.
	if primary_sleeve_front(1): front_r=true
	if throwing_hand(1):front_r=throwing_front(1)
	# Screen-left is canonical right when equipment reflects the rig.
	# Move the complete north-west bowl and connected grip, not just
	# the painted crest. Apply the same offset to Idle and Guard.
	var nw_variant:="nw" if northwest_heater() else ""
	if not nw_variant.is_empty():
		j.shield=Vector2(j.shield)+Vector2(5. if mirror else -5.,0.)
	# Right-hand southwest/west are solved in mirrored southeast/east
	# space. The west-facing non-blocking bowl rests two native pixels
	# toward the torso (screen-right after reflection), behind the chest.
	# Keep the connected arm/grip and the actual Guard pose unchanged.
	var west_rest:bool=right_hand_heater() and j.side==0 and not j.guard and j.clip!="Fall"
	if west_rest: j.shield=Vector2(j.shield)+Vector2(-2,0)
	var right_west:bool=right_hand_heater() and secondary in HEATERS and j.fore.x>.6 and j.fore.y>=-.01 and not west_rest
	var front_l: bool=not rear and (right_west or j.shield_front or secondary in LIGHTS or j.guard)
	if throwing_hand(-1):front_l=throwing_front(-1)
	var near_shield:bool=rear and j.fore.x<-.5 and secondary in SHIELDS and not throwing_hand(-1)
	# In canonical east AND southeast the shield face turns out in front
	# of the torso seam. Draw the far supporting arm behind the body, but
	# the complete bowl (paint and rim) above the body. The mirrored
	# southwest/east counterpart already follows its existing front-arm rule.
	# A weapon attack retains its independent strike-depth policy.
	var east_bowl:bool=(not mirror and j.fore.x>.99 or j.fore.x>.6 and j.fore.y>.3) and secondary in SHIELDS and not front_l and j.clip!="Fall" and not throwing_hand(-1)
	if j.clip=="AtEase":
		front_r=(j.right.y>.25 or j.fore.y>.85) and not ease_far_rear_diagonal()
		front_l=j.right.y<-.25 or j.fore.y>.85
		near_shield=false
		east_bowl=(not mirror and j.fore.x>.99 or j.fore.x>.6 and j.fore.y>.3) and secondary in SHIELDS and not front_l
		if secondary in SHIELDS:
			j.shield=j.off+Vector2(-j.right.x*2.7+j.fore.x*1.8,8.5+j.fore.y*.7)
			if absf(j.fore.x)>.95:j.shield.x+=j.fore.x*1.8
		# Held lights keep the existing forward hand visibility.
		if secondary in LIGHTS:front_l=not rear or j.right.y<-.25
	# Clerical arms use the real near-side shoulder plane, even in rear
	# quarter views. A far arm and its whole object remain behind the torso.
	if primary in ClericalArt.ITEMS and not throwing_hand(1):front_r=j.right.y>.25 or j.fore.y>.85
	if secondary in ClericalArt.ITEMS and not throwing_hand(-1):front_l=j.right.y<-.25 or j.fore.y>.85
	if unarmed_far_walk(1):front_r=false
	if unarmed_far_walk(-1):front_l=false
	if censer_swing_hand(1) and primary=="censer":front_r=CenserSwingArt.front(j,1)
	if censer_swing_hand(-1) and secondary=="censer":front_l=CenserSwingArt.front(j,-1)
	# The mount is on the actor's back. In south/profile views it sits
	# behind body and weapons; north-facing views reveal its lower socket.
	if lantern_mounted and not rear: draw_mounted_lantern()
	draw_cape(false)
	draw_angel_wings(false)
	if not AngelArt.active(look) or absf(j.fore.x)<=.95:draw_angel_halo(false)
	if not front_r: arm(1,false,plate)
	if near_shield:
		depth_layer=SHIELD_LAYER
		part("rear bowl"+secondary+nw_variant,func():held(secondary,j.shield,j.blade,true),Color.WHITE,false,true)
		depth_layer=BODY_LAYER
	elif not front_l: arm(-1,false,plate)
	if mounted_heading>=0:
		var mount_key:=str(mounted_heading)+str(mount_stirrups)
		if plate:part("ride greaves"+mount_key,legs,steel)
		elif look.tunic or AngelArt.active(look):part("ride boots"+mount_key,legs,Color("754e36"),true)
		else:part("ride bare"+mount_key,legs,skin,true)
	elif plate: part("greaves",legs,steel)
	elif look.tunic or AngelArt.active(look): part("boots",legs,Color("754e36"),true)
	else: part("legs",legs,skin,true)
	var bare: bool=not plate and not look.tunic and not AngelArt.active(look) and visible_chest()=="" and not look.surcoat
	if bare:
		part("body",body,skin,true)
	part("neck",func():
		if skeletal():bone_neck()
		else:stroke(j.torso,j.neck,"s",4),skin,true)
	# Paint the actual canonical body stack from skin outward. Full lower
	# garment pigment is safe here: armor replaces opaque covered pixels,
	# and the exposed skirt/hem naturally remains below a shorter cuirass.
	if AngelArt.active(look):
		part("angel white robe"+("#ride"+str(mounted_heading) if mounted_heading>=0 else ""),func():AngelRobe.body(sheet,surface,origin,j,mounted_heading>=0))
	if look.tunic:
		if GarmentArt.special(garment_id()):
			part("garment body "+garment_id()+str(garment_id()=="cassock" and neckwear_visible()),func():GarmentArt.body(sheet,surface,origin,j,garment_id(),false,not neckwear_visible()))
		else: part("tunic"+(" fine" if garment_id()==FineArt.TUNIC else "")+("#ride"+str(mounted_heading) if mounted_heading>=0 else ""),func():coat("tunic"),tunic_dye(),true)
	if has_padding():
		part("quilt stack "+str(has_mail())+("#ride"+str(mounted_heading) if mounted_heading>=0 else ""),func():coat("gambeson"),look.padding,true)
	if has_mail():
		part("mail stack "+str(plate)+("#ride"+str(mounted_heading) if mounted_heading>=0 else ""),func():coat("mail"))
	if plate:
		part("plate",func():
			if j.clip=="AtEase":ease_plate()
			else:
				stamp(j.torso+Vector2(0,4),PLATE,j.flip)
				stroke(j.torso+Vector2(0,-2),j.neck,"n",4)
			,steel)
	if look.surcoat:
		if not plate or south_surcoat_seam(plate):
			if front_r: arm(1,true,plate,true)
			if front_l: arm(-1,true,plate,true)
		part("surcoat"+("plain" if look.get("plain_surcoat",false) else look.crest)+str(mirror)+("#simple" if SurcoatArt.type_for(look)==SurcoatArt.SIMPLE else "")+("#ride"+str(mounted_heading) if mounted_heading>=0 else ""),func():coat("surcoat"),surcoat_dye(),true)
	if not bare and (not plate or look.surcoat) and (not AngelArt.active(look) or look.tunic or look.surcoat or visible_chest()!="") and (not GarmentArt.special(garment_id()) or look.surcoat or visible_chest()!=""): part("belt"+(" fine" if garment_id()==FineArt.TUNIC and visible_chest()=="" and not look.surcoat else ""),belt)
	if mounted_heading>=0:
		var outer_key:=str(mounted_heading)+str(mount_stirrups)
		if plate:part("ride outer greaves"+outer_key,func():ride_legs(true),steel)
		elif look.tunic or AngelArt.active(look):part("ride outer boots"+outer_key,func():ride_legs(true),Color("754e36"),true)
		else:part("ride outer bare"+outer_key,func():ride_legs(true),skin,true)
	draw_worn_neckwear()
	draw_cape(true)
	if has_hood_cape():
		part("hood cape "+look.hood+look.hood_color.to_html()+str(plate),func():GarmentArt.hood_cape(sheet,surface,origin,j,look.hood_color,look.hood=="hood_down",plate))
	var angel_head_drawn:=AngelArt.active(look) and AngelArt.halo_front(j.fore)
	var angel_profile:=AngelArt.active(look) and absf(j.fore.x)>.95 and angel_wing_phase!=AngelArt.PROTECT_PHASE
	if angel_head_drawn:head()
	if lantern_mounted and rear:
		if not angel_head_drawn and not angel_profile:head()
		draw_mounted_lantern()
	if front_r and j.clip=="AtEase":arm(1,true,plate)
	if east_bowl:
		depth_layer=SHIELD_LAYER
		var crest:String=look.crest if secondary in ["shield","wooden_shield"] and not (secondary=="wooden_shield" and plain_wooden_shield()) else ""
		part("east front bowl"+secondary+crest,func():held(secondary,j.shield,j.blade,true),Color.WHITE,false,true)
		depth_layer=BODY_LAYER
	if front_r and j.clip!="AtEase" and not throwing_hand(1): arm(1,true,plate)
	# A southward-facing shield carried in front of the chest is also in
	# front of the chin/helmet wherever their silhouettes meet. The opened
	# Cynocephalus jaw is longer than its ordinary silhouette: it also
	# sits behind the near western shield (reflected to eastern with the
	# opposite hand). Neutral endpoints and all other poses are unchanged.
	var near_yawn:bool=cyn_idle_clip=="IdleYawn" and j.fore.x<-.6 and not CynocephalusArt.idle_pose_key(cyn_idle_clip,cyn_idle_frame).is_empty()
	var head_behind_shield:bool=front_l and (j.fore.y>.3 or near_yawn) and secondary in SHIELDS and not throwing_hand(-1)
	if head_behind_shield and not angel_head_drawn and not angel_profile: head()
	if front_l and not throwing_hand(-1): arm(-1,true,plate)
	if near_shield:
		# The bowl is beyond the chest, but the left arm is nearest
		# the camera. Draw it separately so it wraps around the rim.
		var sleeve:Color=tunic_dye() if look.tunic else AngelRobe.DYE if AngelArt.active(look) else skin
		depth_layer=SHIELD_LAYER
		part("near shield arm"+str(plate)+nw_variant+str(garment_id())+visible_chest(),func():
			var shoulder:Vector2=j.torso+Vector2(-3,-1)
			var elbow:Vector2=j.torso+Vector2(-7. if j.guard else -8.,4. if j.guard else 7.)
			garment_limb(shoulder,elbow,false,plate,false)
			if plate and hood_blocks_upper:
				clip_hood_upper()
			garment_limb(elbow,j.shield.round(),false,plate,true)
			if plate and not has_hood_cape() and not CloakArt.active(look): stamp(shoulder,PAULDRON,j.flip)
			clip_cape_upper()
			,steel if plate else sleeve,not plate)
		part("near grip"+str(plate)+nw_variant,func():
			if skeletal() and not plate:bone_hand(j.shield.round())
			else:stamp(j.shield.round(),FIST),steel if plate else skin,not plate)
		depth_layer=BODY_LAYER
	if not angel_head_drawn and not angel_profile and not head_behind_shield and not (lantern_mounted and rear): head()
	if front_r and throwing_hand(1):arm(1,true,plate)
	if front_l and throwing_hand(-1):arm(-1,true,plate)
	resolve_strike_depth()
	# Resolve all physical arm, shield and strike overlap first. A near
	# wing then owns every opaque covered pixel (pigment and material),
	# including the heraldic shield mask. No strike resolver can redraw
	# steel through the feathers afterward.
	draw_angel_wings(true)
	if angel_profile:head()

static func random_look(rng: RandomNumberGenerator, mounted := false) -> Dictionary:
	var result:=DEFAULT.duplicate()
	var choices: Dictionary={
		"skin":[0,1,2],"hair":[true,false],"beard":[true,false],"tunic":[true,false],
		"head":["","cap","nasal","coif","helmet","reinforced_helm"],
		"chest":["","gambeson","mail","chestplate","reinforced_cuirass"],
		# Only the weapon hand may pair with a shield or a carried light.
		"right_arm":preload("res://equipment_data.gd").HANDS.filter(func(id):return id in ["sword","mace","spear"]),
		"left_arm":["shield","wooden_shield","plain_shield","plain_wooden_shield","round_wooden_shield","buckler",""] if mounted else ["shield","wooden_shield","plain_shield","plain_wooden_shield","round_wooden_shield","buckler","torch","lantern",""]
	}
	for field in choices:
		var list: Array=choices[field]
		result[field]=list[rng.randi_range(0,list.size()-1)]
	if result.head=="cap":
		result.hood="cap"
		result.head=""
	elif result.head=="coif":
		result.coif_layer="coif"
		result.head=""
	if result.chest=="gambeson":
		result.padding_layer="gambeson"
		result.chest=""
	elif result.chest=="mail":
		result.mail_layer="mail"
		result.chest=""
	result.surcoat=rng.randf()<.35
	result.plain_surcoat=rng.randf()<.4
	if rng.randf()<.5:
		var hand: String=result.right_arm
		result.right_arm=result.left_arm
		result.left_arm=hand
	for field in BASIC_SWATCHES:
		# The Cape is optional; do not perturb the established seeded NPC rolls.
		if field in ["cape_color","cloak_color"]:continue
		var swatches: Array=BASIC_SWATCHES[field]
		result[field]=Color(swatches[rng.randi_range(0,swatches.size()-1)])
	return result
