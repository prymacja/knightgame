extends RefCounted
## Original native cynocephalus head plates. The visual references are the
## dog-headed men in medieval Wonders of the East and Mandeville manuscripts:
## long forward hound muzzle, upright ears, sparse mane. Five anatomical
## masters retain coherent skull/muzzle proportions in the eight headings.
## Each row records [native x of first texel, palette run], starting at y=-7.
const COAT:=[Color("352f28"),Color("4d4135"),Color("64513f"),Color("827057"),Color("a08d70")]
const MANE:=[Color("282724"),Color("3a342c"),Color("524638")]
const NOSE:=Color("2a2925")
const MOUTH:=Color("392b26")
const EYE:=Color("ed4847")
const EYE_NEAR:=Color("ce403e")
const FANG:=Color("c1b292")
const FUR_MAT:=Color(.025,.35,.01,1.)
const EYE_MAT:=Color(.13,.62,.03,1.)
const TOOTH_MAT:=Color(.038,.48,.02,1.)
# Side: a distinct ear, broad occiput and narrow, elongated taper of the
# upper muzzle. Closed jaw line with a single lower ivory fang.
const SIDE:=[
	[-3,"2"],
	[-4,"23.1"],
	[-4,"m32t"],
	[-4,"m3332"],
	[-4,"M33221"],
	[-4,"M332Re22"],
	[-4,"M322223332n"],
	[-4,"m322211222nn"],
	[-3,"M221111gggn"],
	[-3,"M221222F2"],
	[-3,"mM211"],
	[-2,"mM1"],
]
# Three-quarter south: one near eye, one partially occluded far eye;
# the jaw descends in screen space as the muzzle turns toward the camera.
const FRONT_QUARTER:=[
	[-4,"2.....1"],
	[-4,"23...12"],
	[-5,"m323.322"],
	[-5,"m33333222"],
	[-5,"M333322E22"],
	[-5,"M322Re32322"],
	[-4,"M322223332nn"],
	[-4,"mM2222332ggn"],
	[-3,"mM221222F2"],
	[-3,"mMM11221"],
	[-2,"mMM11"],
	[-1,"mM"],
]
# South: the muzzle points toward the viewer rather than jutting sideways.
# Pair of eyes shoulder the bridge; dark nose and broken jaw are foreshortened.
const FRONT:=[
	[-4,"2.......1"],
	[-4,"23.....12"],
	[-4,"m3232322m"],
	[-4,"M3333322M"],
	[-4,"M3e222e2M"],
	[-4,"m2213121m"],
	[-3,"3223322"],
	[-3,"2233322"],
	[-3,"12nnn21"],
	[-2,"g2g2g"],
	[-2,"F121F"],
	[-1,"M1m"],
]
# North-east: the muzzle projects into the distance. The brow is barely
# visible beyond the cheek; the sparse mane closes over the back of skull.
const REAR_QUARTER:=[
	[-3,"2....1"],
	[-4,"23..12"],
	[-5,"m323.3233"],
	[-5,"m333333222nn"],
	[-5,"M333322222nn"],
	[-5,"mM3222e21"],
	[-4,"mMM32221"],
	[-4,"mMM3221"],
	[-3,"mMM221"],
	[-3,"mMm11"],
	[-2,"mMm1"],
	[-1,"mM"],
]
# North: seen from behind. Ears frame the ridge of the away-facing muzzle;
# eyes and teeth are completely occluded by the occiput, not mirrored decals.
const REAR:=[
	[-3,"2..n..1"],
	[-4,"23.233.12"],
	[-4,"m3232322m"],
	[-4,"M3333222M"],
	[-4,"mM32222Mm"],
	[-4,"mMM321MMm"],
	[-3,"mMM21Mm"],
	[-3,"mMM21Mm"],
	[-3,"mMM11Mm"],
	[-2,"mM1Mm"],
	[-2,"mMm1m"],
	[-1,"mMm"],
]

# Head-only idle actions share the ordinary standing body pose. Their
# finite clip durations are also the public game/Studio scheduling contract.
const IDLE_CLIPS:={"IdleYawn":12,"IdleShake":8}
const YAWN_LEVELS:=[0,0,1,1,2,2,2,2,1,1,0,0]
const SHAKE_TURNS:=[0,-1,-1,0,1,1,0,0]
const TONGUE:=Color("8b5849")
const TONGUE_MAT:=Color(.028,.43,.01,1.)

# Only the lower muzzle changes during yawning. The ear roots, eyes,
# upper cranium and nose remain registered to the existing plates.
# Each profile has a distinct hinged mandible, intervening dark oral
# cavity, restrained upper/lower ivory fangs and one recessed tongue.
const YAWN_SIDE_MID:=[
	[-3,"M2211FggFgn"],[-3,"M221ggg"],[-3,"mM211ggF"],
	[-2,"mM11T22"],[-1,"11221"],
]
const YAWN_SIDE_WIDE:=[
	[-3,"M2211FggFgn"],[-3,"M221ggFg"],[-3,"mM211ggg"],
	[-2,"mM11gTg"],[-1,"211TgF"],[0,"12221"],[1,"12"],
]
const YAWN_QUARTER_MID:=[
	[-3,"mM221FggFn"],[-3,"mMM11ggg"],[-2,"mMM1gTF"],
	[-1,"mM11221"],[0,"1221"],
]
const YAWN_QUARTER_WIDE:=[
	[-3,"mM221FggFn"],[-3,"mMM11gFg"],[-2,"mMM1gTg"],
	[-1,"mM1ggTF"],[0,"122221"],[1,"1221"],
]
const YAWN_FRONT_MID:=[
	[-3,"12FggF1"],[-3,"1ggTgg1"],[-2,"1FTF1"],
	[-2,"12221"],[-1,"mM1"],
]
const YAWN_FRONT_WIDE:=[
	[-3,"12FggF1"],[-3,"1Fggg21"],[-3,"1ggTgg1"],
	[-3,"1gTTgF1"],[-2,"12221"],[-1,"121"],
]
# In the rear quarters the occiput and mane occlude most of the opening;
# only the forward edge of the lower muzzle and a small tooth can show.
const YAWN_REAR_QUARTER_MID:=[
	[-5,"mM3222e21g"],[-4,"mMM32221g"],[-4,"mMM3221gF"],
	[-3,"mMM22112"],[-3,"mMm11"],[-2,"mMm1"],[-1,"mM"],
]
const YAWN_REAR_QUARTER_WIDE:=[
	[-5,"mM3222e21Fg"],[-4,"mMM32221gg"],[-4,"mMM3221ggF"],
	[-3,"mMM221112"],[-3,"mMm112"],[-2,"mMm1"],[-1,"mM"],
]
const YAWN_REAR_MID:=[
	[-3,"mMM11Mm"],[-2,"mM1Mm"],[-2,"mMm1m"],[-1,"mMm"],
]
const YAWN_REAR_WIDE:=[
	[-3,"mMM11Mm"],[-3,"1mM1Mm1"],[-2,"mMm1m"],[-1,"mMm"],
]

static func idle_fps(clip:String)->float:
	return 8. if clip=="IdleYawn" else 12.

static func idle_label(clip:String)->String:
	return "Idle Yawn" if clip=="IdleYawn" else "Idle Shake"

# Hold frames deliberately share identical native paint/cache entries.
# Neutral endpoints use the existing ordinary Idle head page.
static func idle_pose_key(clip:String,frame:int)->String:
	if clip=="IdleYawn":
		var level:int=YAWN_LEVELS[clampi(frame,0,YAWN_LEVELS.size()-1)]
		return "yawn:%d"%level if level!=0 else ""
	if clip=="IdleShake":
		var turn:int=SHAKE_TURNS[clampi(frame,0,SHAKE_TURNS.size()-1)]
		return "shake:%d"%turn if turn!=0 else ""
	return ""

static func _yawning_rows(fore:Vector2,level:int)->Array:
	var base:=_rows(fore)
	if level<=0:return base
	if absf(fore.x)>.95:return base.slice(0,8)+(YAWN_SIDE_WIDE if level==2 else YAWN_SIDE_MID)
	if fore.y<-.4:
		return base.slice(0,8)+(YAWN_REAR_WIDE if level==2 else YAWN_REAR_MID) if absf(fore.x)<.35 else base.slice(0,5)+(YAWN_REAR_QUARTER_WIDE if level==2 else YAWN_REAR_QUARTER_MID)
	return base.slice(0,9)+(YAWN_FRONT_WIDE if level==2 else YAWN_FRONT_MID) if absf(fore.x)<.35 else base.slice(0,8)+(YAWN_QUARTER_WIDE if level==2 else YAWN_QUARTER_MID)

static func active(look:Dictionary)->bool:
	return bool(look.get("cynocephalus",false))

static func _rows(fore:Vector2)->Array:
	if absf(fore.x)>.95:return SIDE
	if fore.y<-.4:return REAR if absf(fore.x)<.35 else REAR_QUARTER
	return FRONT if absf(fore.x)<.35 else FRONT_QUARTER

static func pixel(c:String,screen_x:int,y:int)->Color:
	if c.is_valid_int():
		var level:=int(c)
		# Turn the anatomy, not the fixed upper-left light. A scant broken
		# highlight is painted into valid fur cells, never outside the shape.
		if screen_x<=-2 and y<=0 and level>=2:level=mini(4,level+1)
		elif screen_x>=2 and level<=2:level=maxi(0,level-1)
		return COAT[level]
	match c:
		"m":return MANE[0]
		"M":return MANE[1] if screen_x<1 else MANE[0]
		"t":return MANE[2]
		"n":return NOSE
		"g":return MOUTH
		"E":return EYE.darkened(.48)
		"R":return EYE_NEAR
		"e":return EYE
		"F":return FANG
		"T":return TONGUE
	return COAT[0]

static func paint(ink:Image,material:Image,anchor:Vector2i,neck:Vector2,fore:Vector2,reflected:=false,idle_clip:="",idle_frame:=0)->void:
	var turn:=0
	if idle_clip=="IdleShake":
		# A small upper-skull roll around the planted nape, never a
		# jump to a different compass plate. Preserve the muzzle axis
		# while the brow/ear silhouette flicks by one native texel.
		turn=SHAKE_TURNS[clampi(idle_frame,0,SHAKE_TURNS.size()-1)]*(-1 if reflected else 1)
	var gape:int=YAWN_LEVELS[clampi(idle_frame,0,YAWN_LEVELS.size()-1)] if idle_clip=="IdleYawn" else 0
	var rows:=_yawning_rows(fore,gape)
	# From the rear the opened mouth itself is occluded. At maximum
	# gape, pitch the upper skull slightly upward while its nape stays
	# connected, so the yawn still reads in these three headings.
	var rear_lift:=gape==2 and fore.y<-.4
	var flip:=1 if fore.x>=0. else -1
	var center:=anchor+Vector2i(neck.round())
	for y in rows.size():
		var row:Array=rows[y]
		var run:String=row[1]
		for i in run.length():
			var c:=run[i]
			if c==".":continue
			var x:=(int(row[0])+i)*flip
			# Ears, brow and eyes sway one native cell; the lower muzzle,
			# jaw and neck retain the original compass plate and anchor.
			if turn!=0 and y<=5:x+=turn
			var row_y:=y-7
			var p:=center+Vector2i(x,row_y-int(rear_lift and y<=4))
			var pigment:=pixel(c,-x if reflected else x,row_y)
			var response:=EYE_MAT if c in ["e","E","R"] else TOOTH_MAT if c=="F" else TONGUE_MAT if c=="T" else FUR_MAT
			if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(p):continue
			ink.set_pixelv(p,pigment)
			if material!=null:material.set_pixelv(p,response)
			# Duplicate only the seam row, avoiding an artificial one-cell
			# gap between the pitched cranium and the stable lower jaw.
			if rear_lift and y==4:
				var seam:=p+Vector2i.DOWN
				if Rect2i(Vector2i.ZERO,ink.get_size()).has_point(seam):
					ink.set_pixelv(seam,pigment)
					if material!=null:material.set_pixelv(seam,response)
