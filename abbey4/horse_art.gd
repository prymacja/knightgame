extends RefCounted

const GearArt=preload("res://horse_gear_art.gd")

## Native 2-world-unit horse atlas and matching overlay/material pages.
## Each exact animation frame carries the saddle seat's rider offset.
const COLOR=preload("res://art/horse_turn.png")
const MATERIAL=preload("res://art/horse_turn_spec.png")
const FORE=preload("res://art/horse_turn_fore.png")
const FORE_MATERIAL=preload("res://art/horse_turn_fore_spec.png")
const META=preload("res://art/horse_turn.tres")
const GRAZING=preload("res://art/horse_grazing.png")
const GRAZING_MATERIAL=preload("res://art/horse_grazing_spec.png")
static var action_sheet:Texture2D
static var action_finish:Texture2D
static func action_texture()->Texture2D:
	if action_sheet==null:action_sheet=load("res://art/horse_idle_actions.png")
	return action_sheet
static func action_material()->Texture2D:
	if action_finish==null:action_finish=load("res://art/horse_idle_actions_spec.png")
	return action_finish
const ACTION_FRAMES:={"Paw":16,"Head shake":12,"Tail flick":10,"Raise":7}
const ACTION_ROWS:={"Paw":0,"Head shake":16,"Tail flick":28,"Raise":38}
const ACTION_FPS:={"Paw":12.,"Head shake":15.,"Tail flick":14.,"Raise":9.}
const CELL:=Vector2i(88,76)
const ANCHOR:=Vector2i(44,54)
const FALL_FRAMES:=12
static var fall_sheet:Texture2D
static var fall_finish:Texture2D
static func fall_texture()->Texture2D:
	if fall_sheet==null:fall_sheet=load("res://art/horse_fall.png")
	return fall_sheet
static func fall_material()->Texture2D:
	if fall_finish==null:fall_finish=load("res://art/horse_fall_spec.png")
	return fall_finish
const IDLE_FRAMES:=4
const RUN_FRAMES:=12
const GRAZE_FRAMES:=4
const WALK_FRAMES:=8
const SURFACE_SHADOW_SIZE:=Vector2i(62,42)
# Outdoor horse material uses an independent reserved tag (48-52/255)
# rather than the hero's wick/self-light code. The atlas B channel
# adds the original small metallic response inside this range.
const OUTDOOR_MATERIAL_TAG:=48./255.
const SURFACE_SHADOW_PIVOT:=SURFACE_SHADOW_SIZE/2
static var shadows:Dictionary={}
static var profile_depth:Image
static var profile_sources:Dictionary={}

# Stable coat identity uses named palette IDs, not generated random colors.
# Brown is the original art and the backward-compatible legacy default.
const COATS:=["brown","light_brown","white","grey","dark_grey"]
const COAT_NAMES:=["Brown","Light brown","White","Grey","Dark grey"]
const COAT_SWATCHES:=[Color("7d593d"),Color("9b744c"),Color("b2ae9d"),Color("797e76"),Color("4f5453")]
static var coat_atlases:Dictionary={}

static func normalize_coat(coat:Variant)->String:
	return str(coat) if str(coat) in COATS else "brown"

static func texture_for(coat:Variant,page:String)->Texture2D:
	var id:=normalize_coat(coat)
	var baseline:Texture2D=FORE if page=="horse_turn_fore" else GRAZING if page=="horse_grazing" else action_texture() if page=="horse_idle_actions" else fall_texture() if page=="horse_fall" else COLOR
	if id=="brown":return baseline
	var key:=page+"_"+id
	if not coat_atlases.has(key):
		coat_atlases[key]=load("res://art/"+key+".png")
	return coat_atlases[key] if coat_atlases[key]!=null else baseline

static func heading(axis:Vector2)->int:
	return posmod(roundi(axis.angle()*8./TAU),8) if axis.length_squared()>.001 else 2

static func pose(axis:Vector2,running:bool,phase:float,clock:float,coat:Variant="brown")->Dictionary:
	var side:=heading(axis)
	var frame:=clampi(floori(fposmod(phase,1.)*RUN_FRAMES),0,RUN_FRAMES-1)+IDLE_FRAMES if running else posmod(floori(clock*2.),IDLE_FRAMES)
	var region:=Rect2(Vector2(side*CELL.x,frame*CELL.y),Vector2(CELL))
	var offsets:PackedVector2Array=META.get_meta("rider_offsets")
	var feet:PackedVector2Array=META.get_meta("stirrup_offsets",PackedVector2Array())
	var index:=(frame*8+side)*2
	var stirrups:=PackedVector2Array([feet[index],feet[index+1]]) if feet.size()>index+1 else PackedVector2Array()
	return {"page":"horse_turn","side":side,"frame":frame,"region":region,"rider":offsets[frame*8+side]*2.,"stirrups":stirrups,"tall_neck":side in [1,2,3],"texture":texture_for(coat,"horse_turn"),"foreground":texture_for(coat,"horse_turn_fore"),"fore_material":FORE_MATERIAL,"material":MATERIAL,"shadow_sheet":COLOR}

## Native one-shot animation. Tail flick leaves all rider anchors and
## neck/foreground pixels identical to the accepted standing frame zero.
static func action_pose(axis:Vector2,clip:String,frame:int,coat:Variant="brown")->Dictionary:
	var standing:=pose(axis,false,0.,0.,coat)
	var row:=int(ACTION_ROWS[clip])+clampi(frame,0,int(ACTION_FRAMES[clip])-1)
	standing.page="horse_idle_actions"
	standing.fore_region=standing.region
	standing.region=Rect2(Vector2(standing.side*CELL.x,row*CELL.y),Vector2(CELL))
	standing.texture=texture_for(coat,"horse_idle_actions")
	standing.material=action_material()
	standing.shadow_sheet=action_texture()
	standing.tall_neck=standing.tall_neck and clip=="Tail flick"
	standing.action=clip
	standing.action_frame=frame
	return standing

## Pose-only collapse for the detached Studio horse. Mounts do not
## have health or death mechanics in the actual game.
static func fall_pose(axis:Vector2,frame:int,coat:Variant="brown")->Dictionary:
	var side:=heading(axis)
	var row:=clampi(frame,0,FALL_FRAMES-1)
	var region:=Rect2(Vector2(side*CELL.x,row*CELL.y),Vector2(CELL))
	return {"page":"horse_fall","side":side,"frame":row,"region":region,"texture":texture_for(coat,"horse_fall"),"material":fall_material(),"shadow_sheet":fall_texture(),"tall_neck":false}

## Parked horse has no rider or foreground occlusion pass. During the short
## strolls use the authored four-beat walking gait, not the mounted gallop.
static func unmounted_pose(axis:Vector2,walking:bool,phase:float,clock:float,coat:Variant="brown")->Dictionary:
	var side:=heading(axis)
	var frame:=clampi(floori(fposmod(phase,1.)*WALK_FRAMES),0,WALK_FRAMES-1)+GRAZE_FRAMES if walking else posmod(floori(clock*2.4),GRAZE_FRAMES)
	return {"page":"horse_grazing","side":side,"frame":frame,"region":Rect2(Vector2(side*CELL.x,frame*CELL.y),Vector2(CELL)),"texture":texture_for(coat,"horse_grazing"),"material":GRAZING_MATERIAL,"shadow_sheet":GRAZING,"tall_neck":false}

static func grazing_pose(axis:Vector2,clock:float,coat:Variant="brown")->Dictionary:
	return unmounted_pose(axis,false,0.,clock,coat)

static func equipped_pose(state:Dictionary,gear:Dictionary,appearance:Dictionary)->Dictionary:
	var equipped:=GearArt.compose(state,gear,appearance)
	var selection:=GearArt.selection(gear,appearance)
	if not equipped.has("profile_gear") and (selection.cloth or selection.armor):
		equipped.profile_gear=int(selection.cloth)+2*int(selection.armor)
	return equipped

static func inventory_pose(state:Dictionary,inventory)->Dictionary:
	if inventory==null:return state
	var gear=inventory.get("horse_gear")
	if not gear is Dictionary or gear.is_empty():return state
	var equipped:Dictionary={}
	for slot in ["caparison","armor"]:
		var item:=str(gear.get(slot,""))
		if not item.is_empty():equipped[slot]=inventory.catalog_id(item)
	return equipped_pose(state,equipped,inventory.appearance)

static func rect(at:Vector2)->Rect2:
	return Rect2(at.snapped(Vector2(2,2))-Vector2(ANCHOR)*2.,Vector2(CELL)*2.)

static func draw(canvas:CanvasItem,at:Vector2,state:Dictionary,foreground:=false)->void:
	if foreground and not state.tall_neck:return
	canvas.draw_texture_rect_region(state.get("foreground",FORE) if foreground else state.get("texture",COLOR),rect(at),state.get("fore_region",state.region) if foreground else state.region)

static func _profile_source(texture:Texture2D)->Image:
	# Leave the gear compositor's atlas cache alone. A moving barded
	# horse can cycle many small composed textures without evicting its
	# original full-resolution color and material pages.
	var id:=texture.get_instance_id()
	if not profile_sources.has(id):
		if profile_sources.size()>=4:profile_sources.erase(profile_sources.keys()[0])
		profile_sources[id]=texture.get_image()
	return profile_sources[id]

## Exact depth-baked profile head ownership, sampled only at visible
## far-side polearm pixels. This is a tiny late pass from the actual
## equipped horse pigment/material, never an approximate region or tint.
static func far_polearm_overlay(ground:Vector2,foot:Vector2,state:Dictionary,rig)->Dictionary:
	if rig.profile_item!="polearm" or rig.profile_visible_item.is_empty() or int(state.side) not in [0,4]:return {}
	var native_offset:=Vector2i((foot.snapped(Vector2(2,2))-ground.snapped(Vector2(2,2)))*.5)
	var variant:int=state.get("profile_gear",0)
	var key:=[rig.profile_pose_revision,state.texture.get_instance_id(),state.material.get_instance_id(),state.region,state.frame,state.side,variant,native_offset]
	if rig.profile_overlay_key==key:return rig.profile_overlay
	rig.profile_overlay_key=key
	rig.profile_overlay={}
	if profile_depth==null:
		var texture:Texture2D=load("res://art/horse_profile_depth.png")
		profile_depth=texture.get_image()
	var mask_origin:=Vector2i((variant*2+int(state.side==4))*CELL.x,int(state.frame)*CELL.y)
	var hood:Variant=state.get("profile_hood",[])
	var overlap:=PackedVector2Array()
	var box:=Rect2i()
	for raw:Vector2i in rig.profile_visible_item:
		var p:=Vector2i(rig.pixels.get_width()-1-raw.x,raw.y) if rig.mirror else raw
		var held:Array=rig.profile_visible_item[raw]
		if rig.pixels.get_pixelv(p)!=held[0] or rig.relief.get_pixelv(p)!=held[1]:continue
		var cell:Vector2i=p-rig.ANCHOR+ANCHOR+native_offset
		if not Rect2i(Vector2i.ZERO,CELL).has_point(cell):continue
		if profile_depth.get_pixelv(mask_origin+cell).a<.99 and not hood.has(cell):continue
		box=box.merge(Rect2i(cell,Vector2i.ONE)) if box.has_area() else Rect2i(cell,Vector2i.ONE)
		overlap.append(Vector2(cell))
	if overlap.is_empty():return {}
	var source:Image=_profile_source(state.texture)
	var finish:Image=_profile_source(state.material)
	var ink:=Image.create_empty(box.size.x,box.size.y,false,Image.FORMAT_RGBA8)
	var mat:=ink.duplicate()
	for point:Vector2 in overlap:
		var cell:=Vector2i(point)
		var src:=Vector2i(state.region.position)+cell
		var pigment:=source.get_pixelv(src)
		var response:=finish.get_pixelv(src)
		if pigment.a<.99 or response.a<.99:continue
		ink.set_pixelv(cell-box.position,pigment)
		mat.set_pixelv(cell-box.position,response)
	if not ink.get_used_rect().has_area():return {}
	rig.profile_overlay={"box":box,"ink":ImageTexture.create_from_image(ink),"material":ImageTexture.create_from_image(mat)}
	return rig.profile_overlay

static func far_polearm_rect(ground:Vector2,overlay:Dictionary)->Rect2:
	var box:Rect2i=overlay.box
	return Rect2(ground.snapped(Vector2(2,2))+(Vector2(box.position)-Vector2(ANCHOR))*2.,Vector2(box.size)*2.)

static func contact_shadow(axis:Vector2)->ImageTexture:
	var side:=heading(axis)
	if shadows.has(side):return shadows[side]
	var art:=Image.create_empty(SURFACE_SHADOW_SIZE.x,SURFACE_SHADOW_SIZE.y,false,Image.FORMAT_RGBA8)
	var fore:=Vector2.from_angle(side*TAU/8.)
	var across:=Vector2(-fore.y,fore.x)
	# One subdued ground-contact footprint, not stacked hoof shadows.
	# Stretch along the long barrel in world space, camera pitch included.
	for y in SURFACE_SHADOW_SIZE.y:
		for x in SURFACE_SHADOW_SIZE.x:
			var p:=Vector2(x-SURFACE_SHADOW_PIVOT.x,y-SURFACE_SHADOW_PIVOT.y)*Vector2(2.,4.)
			var q:=Vector2(p.dot(fore)/35.,p.dot(across)/13.)
			var d:=q.length()
			if d<1.17:art.set_pixel(x,y,Color(0,0,0,.19*(1.-smoothstep(.76,1.17,d))))
	var texture:=ImageTexture.create_from_image(art)
	shadows[side]=texture
	return texture

static func draw_surface_shadow(canvas:CanvasItem,at:Vector2,axis:Vector2)->void:
	canvas.draw_texture_rect(contact_shadow(axis),Rect2(at.snapped(Vector2(2,2))-Vector2(SURFACE_SHADOW_PIVOT)*2.,Vector2(SURFACE_SHADOW_SIZE)*2.),false)
