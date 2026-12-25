extends RefCounted

## Native headwear planes share the female rig's solved neck anchor and
## directional face. Screen-left highlights do not mirror with heading.
const Cloth=preload("res://natural_cloth.gd")
const GOLD=[Color("74603c"),Color("a58a55"),Color("c9ac72")]
const LINEN=[Color("817766"),Color("a69a85"),Color("c4b8a0"),Color("ded1b9")]

static func paint(rig:RefCounted,kind:String,neck:Vector2,torso:Vector2,fore:Vector2,dye:Color)->void:
	dye=Cloth.finish(dye,true)
	var n:=neck.round()
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)>.95
	# Both crowns carry their own fitted linen, rather than a second
	# selectable cowl. The forehead and chin frame share the same face
	# opening and the breast-cloth covers the actual dress neckline.
	wimple(rig,n,torso,fore)
	if kind=="hennin":
		hennin(rig,n,torso,fore,dye)
	else:
		# Flared embroidered crown, top plane compressed in projection.
		# A native 2-row rim and tiny stitched gold rosettes instead of an
		# outline; the face is uncovered below its bottom band.
		for y in range(-7,-2):
			var w:=2 if y==-7 or profile and y==-3 else 3
			for x in range(-w,w+1):
				if y==-7 and abs(x)==w and profile:continue
				var level:=3+int(x<0)-int(x>=2)-int(y==-3)
				var c:=Cloth.shade(dye,level)
				var mat:Color=rig.CLOTH_MAT
				if y in [-7,-3]:
					c=GOLD[clampi(1+int(x<0)-int(x>=2),0,2)]
					mat=rig.PENDANT_MAT
				elif not rear:
					# Central rosette foreshortens toward the nose side in
					# diagonal views. Profile retains only the side motif.
					var motif:=roundi(fore.x*1.5)
					if (not profile and ((y==-5 and abs(x-motif)<=1) or (y in [-6,-4] and x==motif))) or (y==-5 and x==-roundi(fore.x*2.) and absf(fore.x)>.35):
						c=GOLD[1 if x>=0 else 2]
						mat=rig.PENDANT_MAT
				elif y==-5 and x==roundi(-fore.x):
					# Sparse rear seam stitching, not a second front rosette.
					c=GOLD[0]
					mat=rig.PENDANT_MAT
				rig.dot(n+Vector2(x,y),c,mat)

static func wimple(rig:RefCounted,n:Vector2,torso:Vector2,fore:Vector2)->void:
	var rear:=fore.y<-.4
	var profile:=absf(fore.x)>.95
	var shift:=roundi(fore.x*1.35)
	# A narrow horizontal linen band under the crown covers the brow;
	# the face's eyes/nose and cheek plane remain open in each view.
	for y in range(-3,4):
		var w:=2 if y in [-3,3] else 3
		for x in range(-w,w+1):
			if not rear and y>=-1 and y<=2:
				if profile and x*fore.x>=0.:continue
				if not profile and abs(x-shift)<=2:continue
			var level:=2+int(x<0)-int(x>=w)-int(y==3)
			rig.dot(n+Vector2(x,y),LINEN[clampi(level,0,3)],rig.VEIL_LINING_MAT)
	# A fitted throat and small flared bib follow the solved neck and
	# chest rather than a loose hanging strip beside exposed bare skin.
	var start:=roundi(n.y)+4
	var finish:=maxi(start+2,roundi(torso.y)+1)
	var breast:=torso.x+(fore.x*(1.9 if profile else 1.25) if not rear else 0.)
	for py in range(start,finish+1):
		var t:=float(py-start)/float(finish-start)
		var center:=roundi(lerpf(n.x+fore.x*.7,breast,t))
		var w:=2+int(not profile and not rear and t>.46)
		if py==finish:w-=1
		for x in range(-w,w+1):
			var level:=2+int(x<0)-int(abs(x)==w)-int(py==finish)
			if x==0 and posmod(py-start,4)==2:level-=1
			rig.dot(Vector2(center+x,py),LINEN[clampi(level,0,3)],rig.VEIL_LINING_MAT)

static func hennin(rig:RefCounted,n:Vector2,torso:Vector2,fore:Vector2,dye:Color)->void:
	# Cone axis leans away from the face; the elevation makes the rear
	# view shorter, exposing more top plane than the front.
	var rear:=fore.y<-.4
	var tip_y:=-12+roundi(-fore.y)
	var base_y:=-3
	var tip_x:=roundi(-fore.x*3.)
	var base_x:=roundi(-fore.x)
	# Flowing linen trail behind the cone: folds are narrow at the tip
	# and broader at the shoulder; no disconnected veil pixels.
	for y in range(tip_y,5):
		var t:=float(y-tip_y)/float(5-tip_y)
		var center:=roundi(lerpf(tip_x,float(-fore.x*3.)+(torso.x-n.x)*.5,t))
		var w:=roundi(lerpf(0.,3. if absf(fore.x)<.4 else 2.,smoothstep(0.,.85,t)))
		if y>=3:w=maxi(1,w-int(y>=4))
		for x in range(-w,w+1):
			if not rear and y>=-3 and abs(center+x-roundi(fore.x*1.7))<=2:continue
			if not rear and y>=3 and absf(fore.x)<.4 and abs(x)<=2:continue
			if y==4 and x==w:continue
			if y==4 and x==-w:continue
			var tone:=2+int(x<0)-int(x==w)-int(posmod(x+floori(y*.3)+1,4)==0 and t>.4)
			rig.dot(n+Vector2(center+x,y),LINEN[clampi(tone,0,3)],rig.VEIL_LINING_MAT)
	for y in range(tip_y,base_y+1):
		var t:=float(y-tip_y)/float(base_y-tip_y)
		var cx:=roundi(lerpf(tip_x,base_x,t))
		var w:=roundi(lerpf(0.,2.8,t))
		if y==base_y:w=3
		for x in range(-w,w+1):
			var level:=3+int(x<0)-int(x>=1)-int(x==w and w>1)-int(y==base_y)
			if y==tip_y:level=4
			rig.dot(n+Vector2(cx+x,y),Cloth.shade(dye,level),rig.CLOTH_MAT)
	# One little linen knot at the apex. Rear views show the veil
	# trailing down over the back of the cone, not floating beside it.
	rig.dot(n+Vector2(tip_x,tip_y),LINEN[3],rig.VEIL_LINING_MAT)
	if rear:
		for y in range(tip_y+1,base_y+1):
			var t:=float(y-tip_y)/float(base_y-tip_y)
			var cx:=roundi(lerpf(tip_x,base_x-fore.x,t))
			rig.dot(n+Vector2(cx,y),LINEN[2 if y%4!=0 else 3],rig.VEIL_LINING_MAT)
			if t>.75:rig.dot(n+Vector2(cx+1,y),LINEN[1],rig.VEIL_LINING_MAT)
