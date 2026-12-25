extends RefCounted

## Native shoulder-length male hair and elder beard planes. Both pigments
## follow the original light ramp and are attached to the solved head.
const Hair=preload("res://long_hair_art.gd")
const Cloth=preload("res://natural_cloth.gd")
const BEARD_MAT:=Color(.022,.36,0.,1.)

static func male_hair(ink:Image,mat:Image,o:Vector2i,n:Vector2,fore:Vector2,dye:Color,covered:bool,mirrored:bool)->void:
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)>.95
	var lean:=roundi(fore.x)
	var lit:=1 if mirrored else -1
	n=n.round()
	# Rear hair has true breadth at the nape, follows shoulder plane,
	# and tapers into uneven ends. From the front it is only visible
	# around the sides; in profile it falls behind the face and neck.
	for y in range(-1,8):
		var mid:=roundi(-fore.x*(1.5+maxf(y,0.)*.16))
		var w:=3 if y<6 else 2
		for x in range(-w,w+1):
			if not rear and abs(mid+x-lean)<(2 if profile else 3):continue
			if not rear and profile and (mid+x)*fore.x>0:continue
			if not rear and y<-0 and x==w:continue
			if y==7 and (abs(x)!=1):continue
			var ridge:=posmod(x+floori(y*.4),4)
			var level:=2+int(ridge==1)-int(ridge==0)-int(x*lit<0)-int(y>=6)
			Hair.dot(ink,mat,o,n+Vector2(mid+x,y),Cloth.shade(dye,level))
	# Two independent face-framing strands. One at profile, both at
	# frontal/quarter views. Match the upper head and avoid the eyes.
	if not rear:
		for side in [-1,1]:
			if profile and side!=lean:continue
			var sx:float=3.*side if not profile else -fore.x*1.5
			if not profile and absf(fore.x)>.35: sx+=fore.x*.65
			for y in range(-1,7):
				var t:=float(y+1)/7.
				var cx:=roundi(sx+side*sin(t*PI)*.5)
				var level:=2+int(side==lit)-int(y>=5)
				if y in [2,3] and not profile:
					Hair.dot(ink,mat,o,n+Vector2(cx-side,y),Cloth.shade(dye,level-1))
				Hair.dot(ink,mat,o,n+Vector2(cx,y),Cloth.shade(dye,level))
	# For bare heads, part the crown rather than using a short blunt fringe.
	# Top headgear is composed afterward and hides this area.
	if not covered:
		var rows:=["..233..",".233221","233.221"] if not profile else ["..233..",".233221","233222."]
		for y in rows.size():
			var row:String=rows[y]
			for i in row.length():
				if row[i]==".":continue
				var x:=i-3
				var level:=int(row[i])+int(x*lit>0)-int(x*lit<0)
				Hair.dot(ink,mat,o,n+Vector2(x,y-4),Cloth.shade(dye,level))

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
