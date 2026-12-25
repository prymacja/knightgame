extends RefCounted

## Native (one texel per game sprite pixel) authored ecclesiastical and
## mendicant clothes. Planes are softly broken by sparse stitches/dither.
const NaturalCloth=preload("res://natural_cloth.gd")
const IDS := ["habit","cassock","habit_black","habit_brown","habit_white","bishop_vestments","tattered_robes","habit_black_down","habit_brown_down","habit_white_down"]
const PALETTES := {
	"cassock": ["262423","383530","49453f","605b50","7b7160"],
	"habit_black": ["211f1e","32302d","45423d","5b564b","716959"],
	"habit_brown": ["33281e","503a28","69503a","887050","aa8a63"],
	"habit_white": ["514b40","7b705d","a49980","c8bba0","e4d7ba"],
	"bishop_vestments": ["392125","592a2c","7b3938","a45443","c17555"],
	"tattered_robes": ["3c3628","57523a","716b49","92815a","ada174"],
}
const ROPE := Color("b6a27a")
const ROPE_DARK := Color("766744")
const GOLD := Color("d3b273")
const GOLD_SHADOW := Color("927247")
const ALB := Color("c2b49a")
const ALB_SHADOW := Color("80715b")
const METAL := Color(.16,.51,.08,1.)
const CLOTH := Color(.018,.28,0.,1.)
const MITRE := ["...g...","..lgl..","..LgL..",".lLgLl.",".lLgLl.","glLgLlg","gllgllg","ggggggg"]
const MITRE_RAMP := {"g":"a98853","l":"d0bb92","L":"e7d5ad"}

static func special(id:String)->bool:
	return id in IDS

static func habit(id:String)->bool:
	return id=="habit" or id.begins_with("habit_")

static func hood_down(id:String)->bool:
	return habit(id) and id.ends_with("_down")

static func base_id(id:String)->String:
	return "habit_brown" if id=="habit" else id.trim_suffix("_down")

static func habit_color(id:String,stored:Variant="brown")->String:
	var choice:=str(stored)
	for dye in ["black","brown","white"]:
		if id.contains("habit_"+dye):return dye
	return choice if choice in ["black","brown","white"] else "brown"

static func resolved_habit(id:String,stored:Variant="brown")->String:
	return "habit_"+habit_color(id,stored) if id=="habit" else id

static func shade(id:String,t:int)->Color:
	return Color(PALETTES[base_id(id)][clampi(t,0,4)])

static func dot(ink:Image,mat:Image,o:Vector2i,p:Vector2,c:Color,metallic:=false)->void:
	var q:=o+Vector2i(p.round())
	if not Rect2i(Vector2i.ZERO,ink.get_size()).has_point(q): return
	ink.set_pixelv(q,c)
	if mat!=null: mat.set_pixelv(q,METAL if metallic else CLOTH)

static func line(ink:Image,mat:Image,o:Vector2i,a:Vector2,b:Vector2,c:Color,width:=1,metallic:=false)->void:
	var steps:=maxi(1,ceili(a.distance_to(b)*1.5))
	for i in range(steps+1):
		var p:=a.lerp(b,float(i)/steps)
		for y in range(-width/2,(width+1)/2):
			for x in range(-width/2,(width+1)/2):
				if x*x+y*y<=float(width*width)*.25+.1:
					dot(ink,mat,o,p+Vector2(x,y),c,metallic)

static func width_at(id:String,row:int,profile:bool)->int:
	var w:=4
	if row<2: w=2+row
	elif row<6: w=4
	elif row<11: w=4
	elif row<15: w=4
	elif row<23: w=5
	else: w=5 if id=="cassock" else 6
	# Clerical robes share the tunic unpadded shoulder and ribcage cut.
	if (habit(id) or id=="bishop_vestments") and row<15: w=[2,3,4,4,4,4,3,3,3,3,3,3,4,4,4][row]
	if habit(id) and row>20: w+=1
	if id=="tattered_robes" and row>=11: w=maxi(3,w-1)
	if profile and w>2: w-=1
	return w

static func body(ink:Image,mat:Image,o:Vector2i,j:Dictionary,id:String,hem_only:=false,builtin_cross:=true)->void:
	var torso:Vector2=j.torso
	var fore:Vector2=j.fore
	var profile:=absf(fore.x)>.95
	var fall:float=j.get("fallen",0.)
	var height:=25 if id!="tattered_robes" else 21
	# A floor-length frock exposes a toe; the damaged tunic hem is jagged.
	for y in range(15 if hem_only else 0,height):
		var w:=width_at(id,y,profile)
		var drift:=fore.x*float(j.get("gait",0.))*smoothstep(10.,24.,float(y))*.65 + fore.x*fall*y*.33
		var cassock_origin:=torso+Vector2(drift,(y-4)*lerpf(1.,.52,fall))
		if id=="cassock":
			# Project the high closed collar toward the neck, not onto the
			# side of the bare stroke. Snap each entire row as one unit so
			# a fractional half-pixel can never divide neighboring cloth cells.
			if profile and y<2:
				cassock_origin.x=lerpf(torso.x,Vector2(j.neck).x,.7 if y==0 else .4)
			if j.get("walk",false) and y>=13:
				# The heavy hem loosely follows the two projected feet. Its
				# lower flare opens on the extended stride, not as floating
				# isolated texture pixels or bare legs through a narrow skirt.
				var stance:Vector2=j.get("stance",Vector2.ZERO)
				var travel:=fore*float(j.get("gait",0.))*(.62 if int(j.side)==12 else 1.)*5.2
				var spread:=absf(stance.x+travel.x)
				var flare:=smoothstep(12.,24.,float(y))
				w+=roundi(clampf(spread-float(w),0.,4.)*flare*.85)
				cassock_origin.x+=fore.x*float(j.gait)*flare*.75
		var seam:=roundi(fore.x*minf(2.5,w*.55)) if fore.y>-.5 else 0
		# Keep the tailored red panel and its embroidered lines, while
		# exposing the alb along the waist where a monk's habit narrows.
		# The shoulders and cuffs remain their existing unpadded width.
		var alb_extra:=int(id=="bishop_vestments" and y>=6 and y<=11)
		for x in range(-w-alb_extra,w+alb_extra+1):
			if id=="tattered_robes" and y>=height-3 and posmod(x*3+y*5,7)<y-(height-4): continue
			if id=="tattered_robes" and posmod(x*17+y*5,41)<2 and y>12: continue
			var p:=torso+Vector2(x+drift,(y-4)*lerpf(1.,.52,fall))
			if j.get("rest",false) and y>=10:
				p+=(Vector2(0.,-(y-10)*(.75 if j.seated else .5))+Vector2(j.ground_fore)*(y-10)*.43)*float(j.rest_t)
			if id=="cassock":
				# Reuse the rest offset from the same analytic pose, then
				# quantize only the row center before adding integer x.
				var rest_offset:=p-(torso+Vector2(x+drift,(y-4)*lerpf(1.,.52,fall)))
				p=(cassock_origin+rest_offset).round()+Vector2(x,0)
			var level:=2-int(abs(x)==w and (y<2 or y>=11))+int(x==-1 and y<12)-int(y>=20)
			if y>=12 and posmod(x+roundi(fore.x*2.),4)==0: level-=1
			if y>=12 and posmod(x+roundi(fore.x*2.),4)==1 and (y%4!=3): level+=1
			if posmod(x*13+y*7,19)==0 and not (y>=2 and y<=10 and abs(x)>=w-1): level-=1
			var c:=shade(id,level)
			if id=="cassock":
				# Closed front, central button/placket; no dark slab.
				if y>=12:
					# Broad longitudinal folds travel with the widening hem;
					# not fixed high-contrast alternating columns or stray dots.
					var u:=float(x)/maxf(1.,float(w))
					var fold:=2-int(absf(u)>.78)
					if absf(u+.42)<.18: fold=1
					elif absf(u-.18)<.2: fold=3
					if y>=22: fold=maxi(1,fold-1)
					if y==24: fold=mini(fold,2)
					c=shade(id,fold)
				if fore.y>-.35 and x==seam: c=shade(id,1 if y%3!=1 else 4)
				if y==1 and (x==seam if profile else absi(x-seam)<=1): c=shade(id,4)
				if profile and y==0: c=shade(id,1 if x!=int(signf(fore.x))*w else 3)
			elif habit(id):
				# A hoodless ankle-length robe. The separate Hood slot owns
				# every cowl, raised or lowered.
				if y>=10 and absi(x-seam)<=1: c=shade(id,level+1)
			elif id=="tattered_robes":
				if (x in [-2,-1] and y in [4,5,6]) or (x in [2,3] and y in [14,15,16]):
					c=Color("85806a") if (x+y)%3!=0 else Color("4a4937")
				if posmod(x*5+y*11,23)<3: c=Color("514534")
			elif id=="bishop_vestments":
				# Full embroidered chasuble floating on a white alb. The
				# gold apparels are discontinuous dots, not oversized trim.
				if y>=21 or (abs(x)==w+alb_extra and y>=4):
					c=ALB if x<1 else ALB_SHADOW
					if y==23: c=GOLD_SHADOW
				elif y>=1 and (x==seam or abs(x)==w-1 and y<17):
					c=GOLD if y%3==1 or y==2 else GOLD_SHADOW
				if y==5 and absi(x-seam)<=2: c=GOLD
			dot(ink,mat,o,p,c,id=="bishop_vestments" and (c==GOLD or c==GOLD_SHADOW))
	if hem_only: return
	if habit(id) or id=="tattered_robes":
		var w:=width_at(id,10,profile)
		var belt_pos:=torso+Vector2(0,6.*lerpf(1.,.52,fall))
		line(ink,mat,o,belt_pos-Vector2(w,0),belt_pos+Vector2(w,0),ROPE_DARK)
		for x in range(-w,w+1):
			if posmod(x,3)!=1: dot(ink,mat,o,belt_pos+Vector2(x,0),ROPE)
		if fore.y>-.35:
			var knot:=belt_pos+Vector2(roundf(fore.x*w*.7),0)
			line(ink,mat,o,knot,knot+Vector2(1,5),ROPE_DARK)
			line(ink,mat,o,knot,knot+Vector2(-1,4),ROPE)
			dot(ink,mat,o,knot+Vector2(1,3),ROPE)
			dot(ink,mat,o,knot+Vector2(1,5),ROPE)
	elif id=="cassock" and fore.y>-.35 and builtin_cross:
		var base:=torso.round()
		if profile:
			# Only the forward edge of the pendant is visible in profile.
			# A single chain emerges from the closed front of the collar,
			# attached at the actual front chest edge. No frontal crossbar.
			var sign_x:=signf(fore.x)
			var front:=base+Vector2(sign_x*width_at(id,5,true),1.)
			line(ink,mat,o,base+Vector2(sign_x*2.,-3.),front,GOLD_SHADOW)
			for k in range(5):
				dot(ink,mat,o,front+Vector2(0,k),GOLD if k in [1,2,3] else GOLD_SHADOW,true)
		else:
			# Match the worn cross's projected southwest chest plane.
			# The ordinary near sleeve still owns its natural depth, but
			# no longer clips the tiny pendant's screen-right cross arm.
			var chest_x:=roundf(fore.x*2.)
			if fore.x<-.5 and fore.y>.3:chest_x-=1.
			var p:=base+Vector2(chest_x,1.)
			line(ink,mat,o,base+Vector2(-2,-3),p,GOLD_SHADOW)
			line(ink,mat,o,base+Vector2(2,-3),p,GOLD_SHADOW)
			line(ink,mat,o,p,p+Vector2(0,4),GOLD,1,true)
			line(ink,mat,o,p+Vector2(-1,1),p+Vector2(1,1),GOLD,1,true)

static func sleeve(ink:Image,mat:Image,o:Vector2i,a:Vector2,b:Vector2,id:String,far:bool,lower:bool,body_x:float)->void:
	var count:=maxi(1,ceili(a.distance_to(b)*2.))
	var flare:bool=habit(id) or id=="bishop_vestments"
	# Flaring cloth follows the elbow/wrist exactly (not a static pose).
	# The shoulder keeps its slim seam; relaxed lower sleeves bell out.
	for i in range(count+1):
		var t:=float(i)/count
		var at:=a.lerp(b,t)
		var inward:=signf(body_x-at.x)
		if not lower: at.x+=inward*(1.15 if id=="cassock" else .85)*(1.-t)
		var r:=lerpf(1.7,1.35,t) if id=="cassock" else (lerpf(2.2,1.8,t) if not flare and not lower else (1.7 if not flare else lerpf(2.3 if not lower else 2.1,2.15 if not lower else 2.9,t)))
		if flare:
			# Same unpadded 3-pixel upper sleeve as the tunic; only the cuff flares.
			if not lower:
				at=a.lerp(b,t)
				r=1.5
			else: r=lerpf(1.5,2.65,smoothstep(.15,1.,t))
		for y in range(-ceili(r),ceili(r)+1):
			for x in range(-ceili(r),ceili(r)+1):
				if x*x+y*y>r*r: continue
				var tone:=2+int(x<0)-int(x>=r-1.)-int(far)
				if not lower and inward*x>=0.: tone=2
				if not lower and t<.65: tone=2+int(x<0 and inward*x<0.)
				if id=="tattered_robes" and posmod(x*7+y*5+i,19)==0: tone-=1
				var c:=shade(id,tone)
				if id=="bishop_vestments": c=ALB if tone>=2 else ALB_SHADOW
				dot(ink,mat,o,at+Vector2(x,y),c)
	if id=="bishop_vestments" and lower:
		var normal:=a.direction_to(b).orthogonal()
		line(ink,mat,o,b-normal*1.5,b+normal*1.5,GOLD_SHADOW)

static func headcover(ink:Image,mat:Image,o:Vector2i,j:Dictionary,id:String)->void:
	var n:Vector2=j.neck
	var fore:Vector2=j.fore
	if id=="mitre":
		# White mitra simplex with gold band and median orphrey; lappets
		# on posterior aspects. This disappears beneath separately worn headgear.
		if fore.y<-.3:
			if absf(fore.x)<.35:
				for side in [-1,1]:
					line(ink,mat,o,n+Vector2(side*2,-1),n+Vector2(side*2,8),ALB_SHADOW,2)
					line(ink,mat,o,n+Vector2(side*2,-1),n+Vector2(side*2,7),ALB)
			else:
				# The two infulae emerge from the posterior rim, not the
				# lateral edges of a screen-facing hat. In the rear
				# quarters the far band foreshortens and ends higher.
				# Both follow the projected back of the neck/shoulder
				# before hanging straight down the shoulder-blades.
				var back:float=-signf(fore.x)
				var shoulder:Vector2=j.get("shoulder",n+Vector2.DOWN*5.)
				var stoop:=clampf((shoulder.x-n.x)*back,0.,2.)
				var drape:=2 if j.has("shoulder") else 0
				for y in range(-1,9+drape):
					var sweep:=roundf(smoothstep(-1.,5.,float(y))*(1.+stoop))
					if y<=6+drape:
						dot(ink,mat,o,n+Vector2(back*(sweep-1.),y),ALB if y<6+drape else ALB_SHADOW)
					var near_x:=back*(sweep+1.)
					dot(ink,mat,o,n+Vector2(near_x,y),ALB if y<8+drape else ALB_SHADOW)
					dot(ink,mat,o,n+Vector2(near_x+back,y),ALB_SHADOW)
		for y in MITRE.size():
			var row:String=MITRE[y]
			for x in row.length():
				var glyph:=row[x]
				if glyph==".": continue
				dot(ink,mat,o,n+Vector2(x-3+roundf(fore.x),y-8),Color(MITRE_RAMP[glyph]))

# Re-use the exact existing tunic cell as the silhouette/engraved light map.
# Each garment retains the original item's viewing angle, pitch and dimensions;
# the palette, seams, rope knots, collar, embroidery and patches are its own.
const TUNIC_ATLAS:Texture2D=preload("res://art/item_icons/items.png")
const TUNIC_CELL:=Rect2i(0,64,32,32)
const SOURCE_LUMA:=[17.,40.,70.,112.,153.,197.]
const ICON_PALETTES:={
	"cassock":["171713","2f302a","494a41","66665a","91917e","beb8a3"],
	"habit_black":["151511","2b2a25","414039","5d5a4f","827d69","ada590"],
	"habit_brown":["21150d","3d281b","674931","956f46","c79d67","ead0a3"],
	"habit_white":["2f2922","5d5140","97886a","c5b799","e3d6b6","f7e8ce"],
	"bishop_vestments":["241314","4b2429","77383a","ad5650","d48664","efb98c"],
	"tattered_robes":["231e13","423923","665e3e","8a7b50","ab9b68","d1c291"],
}
const ICON_ALB:=["30281e","604d36","947c58","c6af82","ddcaa1","f0e2bf"]

static func source_level(c:Color)->int:
	var luma:=float(c.r8)*.3+float(c.g8)*.6+float(c.b8)*.1
	var best:=0
	var dist:=INF
	for i in SOURCE_LUMA.size():
		var d:=absf(luma-SOURCE_LUMA[i])
		if d<dist:
			best=i
			dist=d
	return best

static func icon_image(id:String)->Image:
	if id=="fine_tunic":return preload("res://fine_cloth_art.gd").icon_image(Color("68735b"))
	if id=="mitre": return mitre_icon()
	var native:=TUNIC_ATLAS.get_image().get_region(TUNIC_CELL)
	var art:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var o:=Vector2i.ZERO
	for y in range(32):
		for x in range(32):
			var source:=native.get_pixel(x,y)
			if source.a==0.: continue
			var level:=maxi(1,source_level(source))
			# The original belt has its own amber leather/gilt pixel values.
			# Restore the underlying drapery here before adding each new belt.
			if y in [16,17,18] and x>=9 and x<=22 and source.r>source.g:
				var upper:=source_level(native.get_pixel(x,15))
				var lower:=source_level(native.get_pixel(x,19))
				level=clampi(roundi(lerpf(float(upper),float(lower),float(y-15)/4.)),1,4)
			var c:=Color(ICON_PALETTES[base_id(id)][level])
			if id=="bishop_vestments":
				# Sleeveless ample chasuble over a full-length white alb.
				# The sleeves/cuffs and a strip of alb at the hem read
				# distinctly beneath the red ceremonial outer fabric.
				var sleeve_ink:=y>=9 and y<=20 and (x<=10 or x>=23)
				if sleeve_ink or y>=25:
					c=Color(ICON_ALB[level])
				elif y>=9 and x>=11 and x<=21:
					if abs(x-16)<=1 or x in [11,21] and y<24:
						c=GOLD if posmod(y,4)<=1 else GOLD_SHADOW
			elif id=="tattered_robes":
				if (x in [11,12,13] and y in [11,12,13]) or (x in [18,19,20] and y in [21,22,23]):
					c=Color("85806a") if (x+y)%3!=0 else Color("4a4937")
				if posmod(x*11+y*17,37)<=2: c=Color(ICON_PALETTES[base_id(id)][maxi(0,level-1)])
				if y>=21 and x in [10,14,20] and posmod(x+y*3,5)==0: c=Color("211d15")
			art.set_pixel(x,y,c)
	if id=="cassock":
		# Distressed but legible button seam and suspended Latin cross.
		line(art,null,o,Vector2(16,9),Vector2(16,26),Color(ICON_PALETTES[base_id(id)][1]))
		for y in range(16,27,3): dot(art,null,o,Vector2(16,y),Color(ICON_PALETTES[base_id(id)][4]))
		line(art,null,o,Vector2(12,8),Vector2(16,12),GOLD_SHADOW)
		line(art,null,o,Vector2(20,8),Vector2(16,12),GOLD_SHADOW)
		line(art,null,o,Vector2(16,12),Vector2(16,16),GOLD,1,true)
		line(art,null,o,Vector2(14,13),Vector2(18,13),GOLD)
	elif habit(id) or id=="tattered_robes":
		# Century-style simple cord and dangling ends; no metal buckle.
		line(art,null,o,Vector2(10,17),Vector2(22,17),ROPE_DARK,2)
		for x in range(10,22):
			if x%3!=1: dot(art,null,o,Vector2(x,17),ROPE)
		line(art,null,o,Vector2(17,17),Vector2(16,23),ROPE_DARK)
		line(art,null,o,Vector2(17,17),Vector2(19,22),ROPE)
		dot(art,null,o,Vector2(16,20),ROPE)
		dot(art,null,o,Vector2(16,23),ROPE)
		dot(art,null,o,Vector2(18,20),ROPE_DARK)
	elif id=="bishop_vestments":
		# Ornamental Y-shaped orphrey framing the pectoral cross.
		line(art,null,o,Vector2(11,7),Vector2(16,12),GOLD_SHADOW,2)
		line(art,null,o,Vector2(21,7),Vector2(16,12),GOLD_SHADOW,2)
		line(art,null,o,Vector2(12,7),Vector2(16,11),GOLD)
		line(art,null,o,Vector2(20,7),Vector2(16,11),GOLD)
		line(art,null,o,Vector2(16,12),Vector2(16,24),GOLD)
		for y in [14,19,23]:
			line(art,null,o,Vector2(14,y),Vector2(18,y),GOLD)
		line(art,null,o,Vector2(11,24),Vector2(21,24),GOLD_SHADOW)
	# Exact alpha mask, no enlargement/rotation, no accidental paint in the
	# gaps which separate the original sleeves and hem silhouette.
	for y in range(32):
		for x in range(32):
			if native.get_pixel(x,y).a==0.: art.set_pixel(x,y,Color.TRANSPARENT)
	return art

# Standalone liturgical headwear uses the same native 32px item pitch.
static func mitre_icon()->Image:
	var art:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var o:=Vector2i.ZERO
	var ramp:=["473728","7c6745","ad9670","d3bd90","ece0be","fff0cf"]
	# Two hanging lappets behind the hat, drawn first.
	for y in range(20,30):
		for x in [9,10,11,20,21,22]:
			var tone:=2 if x in [10,21] else 1
			if y>=27: tone=3 if x%2==0 else 2
			dot(art,null,o,Vector2(x,y),Color(ramp[tone]))
	# Tall mitra simplex silhouette: sloping top, curved broad lower band.
	for y in range(3,25):
		var w:=maxi(1,mini(10,roundi((y-2)*.57)))
		var center:=15 if y<11 else 16
		for x in range(-w,w+1):
			if y==24 and abs(x)>w-2: continue
			var tone:=4-int(x>1)-int(x>=w-2)-int(abs(x)==w)
			if posmod(x*13+y*7,19)==0: tone-=1
			var c:=Color(ramp[clampi(tone,0,5)])
			if y>=20 and y<=23 or abs(x)<=1:
				c=GOLD if posmod(x+y,4)<=2 else GOLD_SHADOW
			dot(art,null,o,Vector2(center+x,y),c)
	line(art,null,o,Vector2(14,12),Vector2(18,12),GOLD)
	line(art,null,o,Vector2(16,9),Vector2(16,15),GOLD_SHADOW)
	line(art,null,o,Vector2(8,21),Vector2(24,21),Color("e7c68b"))
	return art
# Reusable cloth dye ramps for arbitrary commoner/knight hoods; preserve
# muted chroma and modest warm highlights even for near-black wool.
static func hood_shade(dye:Color,t:int,muted:=true)->Color:
	if muted:dye=NaturalCloth.finish(dye)
	var k:=clampi(t,0,4)
	var pigment:=dye.lerp(Color("181714"),[.65,.32,.05,0.,0.][k])
	if k>=3: pigment=pigment.lerp(Color("e5d7b6"),.10 if k==3 else .25)
	pigment.a=1.
	return pigment

# The cape is attached to the chest and neck, not to the moving hands.
# Paint as one continuous garment over other torso layers but behind
# foreground weapons and shields. Its tapered hem ends at mid-chest.
static func hood_cape(ink:Image,mat:Image,o:Vector2i,j:Dictionary,dye:Color,folded:bool,plate:=false)->void:
	var torso:Vector2=j.torso
	var neck:Vector2=j.neck
	var fore:Vector2=j.fore
	var fallen:float=j.get("fallen",0.)
	# Keep the already-approved unarmored cape exactly the same.
	# Its wool flares out by two texels over the broad steel shoulder
	# silhouette only when rigid pauldrons are underneath.
	var span:=[2,3,4,6,7,8,8,8,7,5,3,2,1] if plate else [2,3,4,5,5,6,6,6,5,4,3,2,1]
	for row in span.size():
		var y:=row-6
		var width:int=span[row]
		if absf(fore.x)>.95 and width>3: width-=1
		var anchor:=neck.lerp(torso,clampf(float(row+1)/7.,0.,1.))
		# Neck-to-shoulder position is projected from the real moving rig.
		var cy:=lerpf(neck.y+4.,torso.y+5.,float(row)/float(span.size()-1))
		for x in range(-width,width+1):
			var side_edge:bool=abs(x)==width
			var tone:=2+int(x<0)-int(side_edge and row>=8)
			if row>=5 and (x==roundi(fore.x*2.)-2 or x==roundi(fore.x*2.)+2): tone-=1
			if row in [2,3,9] and posmod(x*11+row*7,13)<3: tone+=1
			if row==span.size()-1: tone=1
			# The folded hood lies as a visible triangular panel on the
			# back; its front is a soft shoulder collar over the cape.
			if folded and fore.y<-.3 and row<11:
				var bag_width:=maxi(1,4-row/3)
				if abs(x-roundi(fore.x))<=bag_width:
					tone=3 if row<7 else 2
					if abs(x-roundi(fore.x))==bag_width: tone=1
			elif folded and row in [2,3,4] and abs(x-roundi(fore.x))>=2:
				tone=3 if row!=4 else 2
			elif not folded and row<4:
				tone=2+int(x<1)
			dot(ink,mat,o,Vector2(anchor.x+x,lerpf(cy,torso.y+y*.5,fallen)),hood_shade(dye,tone))
	# Deliberately subtle crosswise folded crease, not a black outline.
	if folded and fore.y>-.35:
		line(ink,mat,o,neck+Vector2(-3,4),neck+Vector2(0,6),hood_shade(dye,3))
		line(ink,mat,o,neck+Vector2(0,6),neck+Vector2(3,4),hood_shade(dye,2))

# A short medieval hood point, behind and below the crown rather than a
# rigid spike or a long liripipe. Row spans are native texels, projected
# toward the rear of the head. Front view hides it; the rear-quarter turn
# foreshortens it by a texel. The point descends toward the nape.
static func hood_point_extension(fore:Vector2,y:int,small:=false)->int:
	if y<-4 or y>2 or absf(fore.x)<.2: return 0
	var breadth:int=([0,0,1,1,2,1,0] if small else [0,1,2,2,3,2,1])[y+4]
	return maxi(0,breadth-int(absf(fore.x)<.95 and breadth>0))

# Use the same subdued dye ramp and upper-left light as the hood shell.
# A small diagonal fold describes the triangular cloth on the rear; it
# need not introduce a second silhouette in the north/south headings.
static func hood_point_tone(fore:Vector2,x:int,y:int,w:int,tone:int)->int:
	if absf(fore.x)<.2:
		if fore.y<-.5 and y in [-3,-2,-1,0,1,2]:
			var edge:=2 if y in [-2,-1,0] else 1
			if x==-edge: return 3
			if x==edge or (y==2 and x>=0): return 1
		return tone
	var rear_x:float=-float(x)*signf(fore.x)
	if rear_x>=w:
		return 2+int(x<0)-int(y>=1 or rear_x>w+1)
	if rear_x==w-1 and y in [-3,-2,-1]: return 3 if x<0 else 2
	return tone

# Roomy hood, pointed crown, shoulder-continuous sides and generous front
# opening. Paint over hair/coif, under rigid helmet/mitre. A rear heading
# shows the fabric rather than a face aperture.
static func hood_head(ink:Image,mat:Image,o:Vector2i,j:Dictionary,dye:Color,closed:=false)->void:
	var n:Vector2=j.neck
	var fore:Vector2=j.fore
	var rear:=fore.y<-.5
	var center:=roundi(fore.x*1.35)
	for y in range(-5,5):
		var w:=2 if y==-5 else 3 if y==-4 else 4
		if absf(fore.x)>.95 and y<-2: w=3
		var tip:=hood_point_extension(fore,y)
		var left:=tip if fore.x>0. else 0
		var right:=tip if fore.x<0. else 0
		for x in range(-w-left,w+right+1):
			# Broad real opening framed by the raised cloth, no artificial
			# dark square on top of the face or mail. Leave surrounding
			# face pigment/material from the existing rig.
			var aperture:=2 if y>=-2 and y<=2 else 1
			if not closed and not rear and y>=-3 and y<=3 and abs(x-center)<=aperture: continue
			var tone:=2-int(abs(x)==w and y<5)+int(x<0)
			if not closed and not rear and y>=-3 and y<=3 and abs(x-center)==aperture+1: tone=2
			if rear and y>=0 and x==0: tone=1
			tone=hood_point_tone(fore,x,y,w,tone)
			dot(ink,mat,o,n+Vector2(x,y),hood_shade(dye,tone))

# Independent headwear icons use the exact same dye ramp, with the larger
# shoulder cape opening visible and no humanoid/equipment underneath.
static func hood_icon(dye:Color,folded:bool)->Image:
	var art:=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	var o:=Vector2i.ZERO
	# A 3/4-view wool cowl, asymmetric folds from the neck aperture
	# to the hand-sewn hem. Coarse interwoven pixels at native icon pitch.
	var span:=[3,4,5,6,7,8,9,10,11,12,13,13,12,12,11,10,9,7,5]
	var start:=9 if not folded else 8
	for row in span.size():
		var y:=start+row
		var w:int=span[row]
		var mid:=15+int(row>=11)
		for x in range(-w,w+1):
			var fold:=posmod(x+roundi(row*.35)+4,7)
			var tone:=2+int(x<0)-int(fold==0)-int(x>=w-1)
			if fold in [1,2] and row>4: tone+=1
			if abs(x)==w and row>3: tone=maxi(1,tone-1)
			if row>=15: tone-=int(row==18 or posmod(x+row,4)==1)
			if posmod(x*13+row*17,23)<3: tone+=1
			if posmod(x*7-row*11,29)<3: tone-=1
			dot(art,null,o,Vector2(mid+x,y),hood_shade(dye,tone))
	# Lower hem has interrupted highlighting, no uniform black contour.
	for x in range(-9,10):
		var y:int=start+16-absi(x)/4
		if posmod(x,3)!=0: dot(art,null,o,Vector2(16+x,y),hood_shade(dye,3 if x<0 else 2))
	if not folded:
		var hood_span:=[1,2,4,5,6,7,7,8,8,8,8,7,6,5,4]
		for row in hood_span.size():
			var y:=2+row
			var w:int=hood_span[row]
			var center:=14+int(row>=6)
			for x in range(-w,w+1):
				var opening:bool=row>=4 and row<=12 and x>=-3 and x<=4 and not (row in [4,12] and abs(x)>2)
				var tone:=3-int(x>1)-int(abs(x)==w)
				if x==-4 and row>=4 and row<=11: tone=4
				if x==5 and row>=5 and row<=11: tone=2
				if posmod(x*9+row*13,17)<2: tone-=1
				if opening:
					tone=0 if x<=2 else 1
				dot(art,null,o,Vector2(center+x,y),hood_shade(dye,tone))
		line(art,null,o,Vector2(10,13),Vector2(13,17),hood_shade(dye,3))
		line(art,null,o,Vector2(20,13),Vector2(18,18),hood_shade(dye,1))
		line(art,null,o,Vector2(9,17),Vector2(5,22),hood_shade(dye,3))
	else:
		# Folded hood is an actual collapsed double-edged ring of cloth.
		for y in range(5,17):
			var row:=y-5
			var w:=maxi(4,8-abs(row-4)/2)
			for x in range(-w,w+1):
				var central:bool=abs(x)<=4 and row>=2 and row<=7
				var tone:=3-int(x>0)-int(abs(x)==w)
				if central: tone=1 if row>=5 else 0
				if not central and (abs(x)==5 or row==1): tone=4 if x<2 else 3
				if posmod(x*11+row*17,19)==0: tone-=1
				dot(art,null,o,Vector2(15+x,y),hood_shade(dye,tone))
		line(art,null,o,Vector2(12,13),Vector2(15,18),hood_shade(dye,3))
		line(art,null,o,Vector2(20,13),Vector2(15,18),hood_shade(dye,1))
		line(art,null,o,Vector2(10,15),Vector2(8,21),hood_shade(dye,2))
	return art
