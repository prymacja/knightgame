extends RefCounted

# Screen-native anatomical medallions. One art texel is two logical
# viewport pixels; the frame and depletion cells share that same grid
# regardless of zoom, stretch scale or current visual preset.
const PITCH:=2.
const NATIVE:=32
const SIZE:=Vector2(64,64)
const SOURCE_NATIVE:=32
const ORGAN_NATIVE:=24
const HUDArt=preload("res://hud_art.gd")
const CREST_SIZE:=float(HUDArt.CREST_SIZE)
const CREST_AT:=HUDArt.CREST_AT
const NAME_SIZE:=19
const NAME_MAX_WIDTH:=380.
const NAME_LINE:=22.
const SPACING:=8.
const LABELS:=["Blood","Spirits","Reason"]
const RING_COLORS:=[Color("a53e39"),Color("779167"),Color("dedbd0")]
const SHEETS:=[preload("res://art/organ_hud/heart.png"),preload("res://art/organ_hud/lungs.png"),preload("res://art/organ_hud/brain.png")]
const BAYER:=[0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
static var ring_textures:Dictionary={}
static var organ_textures:Dictionary={}
static var source_poses:Dictionary={}

static func fraction(raw:Variant,fallback:float)->float:
	if typeof(raw) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(raw)):return fallback
	return clampf(float(raw),0.,1.)

static func full_name(profile:Dictionary)->String:
	var given:=str(profile.get("name","")).strip_edges()
	var cognomen:=str(profile.get("cognomen","")).strip_edges()
	if cognomen.begins_with("The "):cognomen="the "+cognomen.substr(4)
	return ("Sir "+given+" "+cognomen).strip_edges()

static func _text_width(font:Font,label:String)->float:
	return ceilf(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,NAME_SIZE).x)

static func _name_lines(font:Font,label:String)->PackedStringArray:
	# Character Creator's ordinary names normally fit one line. Preserve
	# even long imported multi-part names rather than truncating the title.
	var lines:=PackedStringArray()
	var line:=""
	for word in label.split(" ",false):
		var candidate:=word if line.is_empty() else line+" "+word
		if _text_width(font,candidate)<=NAME_MAX_WIDTH:
			line=candidate
			continue
		if not line.is_empty():lines.append(line)
		line=""
		for ch in word:
			if not line.is_empty() and _text_width(font,line+ch)>NAME_MAX_WIDTH:
				lines.append(line)
				line=""
			line+=ch
	if not line.is_empty():lines.append(line)
	return lines

static func layout(font:Font,label:String,camp:=false)->Dictionary:
	var lines:=_name_lines(font,label)
	var text_width:=0.
	for line in lines:text_width=maxf(text_width,_text_width(font,line))
	# The original crest anchor stays fixed. Smaller medallions center
	# beneath its footprint on the two-logical-pixel native grid.
	var crest:=Rect2(CREST_AT,Vector2.ONE*CREST_SIZE)
	# The identity clears both the wider crest and the narrower column.
	var name_x:=CREST_SIZE+12.
	var name_at:=crest.position+Vector2(name_x,maxf(0.,(CREST_SIZE-lines.size()*NAME_LINE)*.5))
	var name_rect:=Rect2(name_at,Vector2(text_width,lines.size()*NAME_LINE))
	var rings:Array[Rect2]=[]
	var top:=crest.position+Vector2((CREST_SIZE-SIZE.x)*.5,CREST_SIZE+SPACING)
	# Dungeon camp's left follower panel needs the rest of the vertical
	# space. Keep the same three native rings readable in a compact row
	# during that modal view, restoring the combat stack on leaving.
	if camp:top.y=ceilf(maxf(top.y,name_rect.end.y+SPACING)/PITCH)*PITCH
	for i in 3:
		rings.append(Rect2(top+(Vector2(i*(SIZE.x+SPACING),0.) if camp else Vector2(0.,i*(SIZE.y+SPACING))),SIZE))
	var status:=Vector2(rings[2].end.x+SPACING,top.y+20.) if camp else Vector2(top.x+SIZE.x+12.,maxf(top.y+66.,name_rect.end.y+SPACING))
	return {"crest":crest,"name_at":name_at,"lines":lines,"name_rect":name_rect,"rings":rings,"status":status.snapped(Vector2.ONE*PITCH)}

static func ring_level(fill:float)->int:
	if fill<=0.:return 0
	if fill>=1.:return 100
	return clampi(roundi(fill*100.),1,99)

static func ring_pixel(kind:int,at:Vector2i,level:int)->Color:
	var p:=(Vector2(at)-Vector2.ONE*(float(NATIVE)-1.)*.5)*(40./float(NATIVE))
	var radius:=p.length()
	if radius>19.65:return Color.TRANSPARENT
	var threshold:int=BAYER[(at.x&3)+(at.y&3)*4]
	var tint:Color=RING_COLORS[kind]
	# Tarnished stepped bronze outer edge; dark pigmented recess.
	if radius>18.6:return Color("64533c") if p.x+p.y<1. and threshold<11 else Color("42372b")
	if radius<15.15:
		if radius>14.45:return Color("3c332b") if threshold<11 else Color("2d2721")
		return Color("25201c") if threshold<7 else Color("211d1a")
	var a:=fposmod(atan2(p.x,-p.y),TAU)
	var filled:=level>0 and (level==100 or a<=TAU*float(level)/100.)
	if not filled:return Color("332925") if threshold<8 else Color("2a2420")
	# Upper lit stepped rim, lower dark rim and some irregular foil wear.
	if radius>17.55:return tint.lightened(.20) if threshold<11 else tint
	if radius<16.15:return tint.darkened(.29) if threshold<12 else tint.darkened(.11)
	return tint if threshold<13 else tint.darkened(.10)

static func ring(kind:int,level:int)->Texture2D:
	var key:=Vector2i(kind,level)
	if ring_textures.has(key):return ring_textures[key]
	var image:=Image.create_empty(NATIVE,NATIVE,false,Image.FORMAT_RGBA8)
	for y in NATIVE:
		for x in NATIVE:image.set_pixel(x,y,ring_pixel(kind,Vector2i(x,y),level))
	var texture:=ImageTexture.create_from_image(image)
	ring_textures[key]=texture
	return texture

static func pose_image(kind:int,frame:int)->Image:
	var key:=Vector2i(kind,frame)
	if not source_poses.has(key):
		# Reduce each original pose independently to a compact native
		# cell, never resize its shared source or magnify with fractional pitch.
		var image:Image=SHEETS[kind].get_image().get_region(Rect2i(frame*SOURCE_NATIVE,0,SOURCE_NATIVE,SOURCE_NATIVE))
		image.resize(ORGAN_NATIVE,ORGAN_NATIVE,Image.INTERPOLATE_NEAREST)
		source_poses[key]=image
	return source_poses[key]

static func organ(kind:int,frame:int,condition:float)->Texture2D:
	# Bounded, quantized tints. Only the heart's sinfulness darkens it;
	# only Reason desaturates the static brain. The rings ignore both.
	var shade:=roundi(clampf(condition,0.,1.)*16.)
	if kind==1:shade=0
	var key:=Vector3i(kind,frame,shade)
	if organ_textures.has(key):return organ_textures[key]
	var source:=pose_image(kind,frame)
	var image:=source.duplicate() as Image
	if kind!=1:
		var t:=float(shade)/16.
		for y in ORGAN_NATIVE:
			for x in ORGAN_NATIVE:
				var p:=Vector2i(x,y)
				var ink:=source.get_pixelv(p)
				if ink.a==0.:continue
				if kind==0:
					# Near-black red pigment, not an unreadable black cutout.
					# Keep a dim warm red silhouette boundary when fully sinful.
					var rim:=false
					for q in [p+Vector2i.LEFT,p+Vector2i.RIGHT,p+Vector2i.UP,p+Vector2i.DOWN]:
						if not Rect2i(0,0,ORGAN_NATIVE,ORGAN_NATIVE).has_point(q) or source.get_pixelv(q).a==0.:
							rim=true
							break
					var lum:=ink.get_luminance()
					var dark:=Color(.07+lum*.17,.019+lum*.045,.017+lum*.035)
					if rim:dark=Color("50271f").lerp(dark,.25)
					ink=ink.lerp(dark,t)
				else:
					var lum:=ink.get_luminance()
					ink=ink.lerp(Color(lum,lum,lum),1.-t)
				image.set_pixelv(p,ink)
	var texture:=ImageTexture.create_from_image(image)
	organ_textures[key]=texture
	return texture

static func draw_reticle(target:CanvasItem,box:Rect2,kind:int,fill:float,frame:int,condition:float)->void:
	target.draw_texture_rect(ring(kind,ring_level(fill)),box,false)
	var offset:=Vector2.ONE*(NATIVE-ORGAN_NATIVE)*PITCH*.5
	target.draw_texture_rect(organ(kind,frame,condition),Rect2(box.position+offset,Vector2.ONE*ORGAN_NATIVE*PITCH),false)

static func hover_index(boxes:Array,point:Vector2)->int:
	for i in boxes.size():
		if boxes[i].get_center().distance_to(point)<SIZE.x*.5:return i
	return -1
