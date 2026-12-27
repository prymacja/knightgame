extends RefCounted

## Native shoulder-length male hair and elder beard planes. Both pigments
## follow the original light ramp and are attached to the solved head.
const Hair=preload("res://long_hair_art.gd")
const Cloth=preload("res://natural_cloth.gd")
const BEARD_MAT:=Color(.022,.36,0.,1.)

# Five head-relative native plates share the very-long hairstyle between
# ordinary men and Angels. East-facing masters reflect anatomically;
# crown rows are solid hair, never a skin-colored part or tonsure. The
# rear drape reaches both shoulders, while separate frontal locks leave
# the eyes, nose and mouth exposed. Digits are discrete strand pigments.
const MALE_LONG_FRONT:=[
	"...233...", "..23322..", ".2332221.", ".2322321.",
	".23...21.", ".23...21.", ".23...21.", ".23...21.",
	".23...21.", ".23...21.", ".23...21.", "..23.21..",
	"..23.21..", "..2...1..", "..2...1..", "...2.....",
]
const MALE_LONG_QUARTER:=[
	"...233...", "..23322..", ".2332221.", "23323221.",
	"2332..21.", "232...21.", "232...21.", "232...21.",
	"232...21.", "232...21.", "232...21.", "232...21.",
	".232..21.", ".23....1.", "..2....1.", "..1......",
]
const MALE_LONG_PROFILE:=[
	"...233...", "..23322..", ".2332221.", "2332322..",
	"2332.....", "2322.....", "2322.....", "2332.....",
	"2322.....", "2322.....", "2332.....", "2322.....",
	".232.....", ".23......", "..21.....", "..1......",
]
const MALE_LONG_REAR_QUARTER:=[
	"...233...", "..23322..", ".2332221.", "23323221.",
	"23322221.", "23233221.", "23232321.", "23232321.",
	"23232321.", "23323221.", "23232321.", "23233221.",
	".233221..", ".23221...", "..21.1...", "..1......",
]
const MALE_LONG_REAR:=[
	"...233...", "..23322..", ".2332221.", ".2322321.",
	"233222321", "232332321", "232323221", "232323221",
	"232323221", "233232321", "232323221", "232332221",
	".2332321.", ".2323211.", "..21.21..", "..1...1..",
]

static func male_hair(ink:Image,mat:Image,o:Vector2i,n:Vector2,fore:Vector2,dye:Color,covered:bool,mirrored:bool)->void:
	var profile:=absf(fore.x)>.95
	var quarter:=absf(fore.x)>.35
	var rear:=fore.y<-.4
	var rows:Array=MALE_LONG_REAR_QUARTER if rear and quarter else MALE_LONG_REAR if rear else MALE_LONG_PROFILE if profile else MALE_LONG_QUARTER if quarter else MALE_LONG_FRONT
	var flip:=1 if fore.x>=0. else -1
	var lit:=1 if mirrored else -1
	var crown_y:=-4
	if not covered:
		# The old 7x7 face stamp solves at half-cell coordinates. Paint
		# its exact upper three scalp scanlines as hair first; the larger
		# directional crown then supplies the textured silhouette. This
		# closes one-pixel skin leaks on fractional Guard pivots without
		# inflating the crown or painting over the forehead/eyes.
		var scalp:Array=["..222..",".23332.","2433321" if rear else ".23222."]
		for y in scalp.size():
			var row:String=scalp[y]
			for i in row.length():
				if row[i]==".":continue
				var x:float=(float(i)-3.5)*flip
				Hair.dot(ink,mat,o,n+Vector2(x,float(y)-3.5),Cloth.shade(dye,2+int(x*lit>0)-int(x*lit<0)))
	n=n.round()
	for y in range(5 if covered else 0,rows.size()):
		var row:String=rows[y]
		for i in row.length():
			if row[i]==".":continue
			var x:=(i-4)*flip
			var level:=int(row[i])+int(x*lit>0)-int(x*lit<0)
			Hair.dot(ink,mat,o,n+Vector2(x,y+crown_y),Cloth.shade(dye,level))

static func elder_beard(rig:RefCounted,head:Vector2,fore:Vector2,length:String,dye:Color)->void:
	if length=="none":return
	if fore.y<-.4:
		_elder_rear_beard(rig,head.round(),fore,length,dye)
		return
	var profile:=absf(fore.x)>.95
	var front:=head.round()+Vector2(roundi(fore.x*1.6),2)
	# Beard hangs from the jaw under gravity even as the cane moves.
	# For the long beard, stop just above the planted feet; when seated
	# the lower portion lies on the lap rather than penetrating the floor.
	var finish:=roundi(front.y)+3 if length=="short" else roundi(front.y)+9 if length=="medium" else -2
	if finish<=front.y:return
	var span:=finish-roundi(front.y)
	for y in range(0,span+1):
		var t:=float(y)/maxf(1.,span)
		var drift:=sin(t*PI)*.5-float(1 if fore.x>=0 else -1)*sin(t*PI*.5)*(.35 if length=="short" else 1.15)
		var center:=roundi(front.x+drift)
		var w:=1 if profile else 2
		if length!="short" and y>=3 and t<.48 and not profile:w=2
		if length!="short" and profile and y in [2,3]:w=2
		if t>.63:w=1
		if t>.87:w=0 if y%2==0 else 1
		if y==span:w=0
		for x in range(-w,w+1):
			if y==0 and abs(x)==w and w>1:continue
			if y==span-1 and x==w and w>0:continue
			if w>1 and x==w and posmod(y,4)==2:continue
			if w>1 and x==-w and posmod(y,5)==3:continue
			var ridge:=posmod(x+floori(y*.4),4)
			var level:=2+int(x<0)+int(ridge==0)-int(x>0)-int(y==span)
			if y==0 or (w>1 and abs(x)==w):level-=1
			var p:=Vector2(center+x,front.y+y)
			var q:Vector2i=rig.ANCHOR+Vector2i(p.round())
			# Hands and cane remain in front of hanging facial hair.
			var m:Color=rig.relief.get_pixelv(q)
			if y>2 and (absf(m.r-rig.CANE_MAT.r)<.004 and absf(m.g-rig.CANE_MAT.g)<.004):continue
			if y>4 and m.a>.99 and absf(m.r-rig.FLESH.r)<.004 and absf(m.g-rig.FLESH.g)<.004:continue
			rig.dot(p,Cloth.shade(dye,level),BEARD_MAT)


# Viewed from behind, the front beard is foreshortened behind the torso.
# Only the small wisps curling around the sides of the jaw/collar are
# visible, never a long strip painted unrealistically down the back.
static func _elder_rear_beard(rig:RefCounted,head:Vector2,fore:Vector2,length:String,dye:Color)->void:
	var cardinal:=absf(fore.x)<.35
	var hood:=str(rig.look.get("hood",""))=="hood_up"
	var start:=5 if hood else 3
	var extra:=0 if length=="short" else 1 if length=="medium" else (2 if cardinal else 3)
	var sides:=[-1,1] if cardinal else [1 if fore.x>0. else -1]
	for side:int in sides:
		# A tucked-in jaw strand is smaller from the north, and appears
		# fuller at the visible front edge in rear-quarter views.
		var x:=3 if not cardinal and not hood else 2
		for y in range(start,start+2+extra):
			var dx:=side*(x-int(y>start+1)-int(not cardinal and y>start+3))
			var p:=head+Vector2(dx,y)
			var q:Vector2i=rig.ANCHOR+Vector2i(p.round())
			var m:Color=rig.relief.get_pixelv(q)
			# Keep farther beard tips within the existing neck/shoulder
			# silhouette, and let the cane remain in front.
			if cardinal and y>start and m.a<.99:continue
			if absf(m.r-rig.CANE_MAT.r)<.004 and absf(m.g-rig.CANE_MAT.g)<.004:continue
			var level:=2+int(side<0)-int(y==start+1+extra)
			rig.dot(p,Cloth.shade(dye,level),BEARD_MAT)
		if not cardinal and extra>0 and not hood:
			rig.dot(head+Vector2(side*(x-1),start+1),Cloth.shade(dye,2),BEARD_MAT)
