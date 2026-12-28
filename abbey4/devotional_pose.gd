extends RefCounted
## Shared native-joint motions, measured in existing rig texels. The four
## touch beats use anatomical right throughout (never handedness reflection).
const SIGN:="SignCross"
const KNEEL_SIGN:="KneelingCross"
const PROSTRATION:="Prostration"
const TAUNT:="Taunt"
const CLIPS:={SIGN:20,KNEEL_SIGN:20,PROSTRATION:17,TAUNT:17}
const FEMALE_CLIPS:={SIGN:20,KNEEL_SIGN:20,PROSTRATION:17}
const FPS:=10.
const TOUCH_FRAMES:=[3,7,11,15]

static func label(clip:String)->String:
	match clip:
		SIGN:return "Sign of the Cross"
		KNEEL_SIGN:return "Kneeling Cross"
		PROSTRATION:return "Prostration"
		TAUNT:return "Taunt"
	return clip

static func bend(frame:int)->float:
	return smoothstep(0.,6.,float(frame))*(1.-smoothstep(10.,16.,float(frame)))

static func sign_arm(j:Dictionary,torso:Vector2,neck:Vector2,female:=false)->Dictionary:
	var fore:Vector2=j.fore
	var right:Vector2=j.right
	var gr:=right*Vector2(1.,.51)
	var gf:=fore*Vector2(1.,.51)
	var spread:=Vector2(right.x*(3.9 if female else 5.25)-fore.x*(1.45 if female else 1.95),right.y*(1.15 if female else 1.55))
	var shoulder:=torso+spread
	var down:=shoulder+gr*2.+Vector2.DOWN*9.
	var kneeling:bool=j.get("rest_t",0.)>.5
	if kneeling:down=Vector2(j.palms)+gr*.75+Vector2.DOWN*1.3
	# Contacts are named in body space: right fingers rise to forehead,
	# descend to abdomen, cross to left shoulder, then right shoulder.
	var targets:=[down,neck+gf*2.7+Vector2.UP*1.3,torso+gf*3.1+Vector2.DOWN*6.6,torso-spread+gf*1.5+Vector2.DOWN*.8,torso+spread+gf*1.5+Vector2.DOWN*.5,down]
	var beats:=[0,3,7,11,15,19]
	var frame:int=j.frame
	var wrist:Vector2=down
	for i in range(5):
		if frame<=beats[i+1]:
			wrist=Vector2(targets[i]).lerp(targets[i+1],smoothstep(float(beats[i]),float(beats[i+1]),float(frame)))
			break
	var elbow:=shoulder.lerp(wrist,.46)+gr*3.+Vector2.DOWN*3.5
	if frame in [0,19]:elbow=Vector2(j.rest_arms[1].elbow) if kneeling else shoulder.lerp(wrist,.52)+gr*.9
	var left_shoulder:=torso-spread
	var left_wrist:=left_shoulder-gr*1.8+Vector2.DOWN*9.
	var left_elbow:=left_shoulder.lerp(left_wrist,.5)-gr*.8
	if kneeling:
		var activity:=smoothstep(0.,3.,float(frame))*(1.-smoothstep(16.,19.,float(frame)))
		var rest:=torso-gr*1.6+gf*3.2+Vector2.DOWN*7.
		left_wrist=Vector2(j.rest_arms[-1].wrist).lerp(rest,activity)
		left_elbow=Vector2(j.rest_arms[-1].elbow).lerp(left_shoulder.lerp(rest,.5)-gr*.8,activity)
	return {1:{"shoulder":shoulder,"elbow":elbow,"wrist":wrist},-1:{"shoulder":left_shoulder,"elbow":left_elbow,"wrist":left_wrist}}

# In the rear-right diagonal the anatomical right hand is reaching
# around the *front* of the chest, away from the viewer. Keep the whole
# moving limb behind the torso in both standing and kneeling gestures.
static func sign_arm_front(j:Dictionary,side:int)->bool:
	if j.get("death",false):return bool(j.death_arm_front[side])
	var front:bool=float(j.right.y)*side>.25 or j.fore.y>.3
	if j.clip in [SIGN,KNEEL_SIGN] and side==1 and j.fore.x>.5 and j.fore.y<-.3:
		return false
	return front

# Explicit shield depth in the three requested headings. The neutral
# value retains the established side/diagonal hand treatment.
static func taunt_shield_plane(fore:Vector2)->int:
	if fore.y>.85 or (fore.y>.3 and fore.x>.5):return -1
	if fore.y<-.85:return 1
	return 0

static func taunt_arms(j:Dictionary)->Dictionary:
	var torso:Vector2=j.torso
	var right:Vector2=j.right
	var gr:=right*Vector2(1.,.51)
	var fore:Vector2=j.fore
	var spread:=Vector2(right.x*5.25-fore.x*1.95,right.y*1.55)
	var t:=smoothstep(0.,5.,float(j.frame))*(1.-smoothstep(11.,16.,float(j.frame)))
	var arms:Dictionary={}
	for side:int in [-1,1]:
		var shoulder:=torso+spread*side
		var hanging:=shoulder+gr*side*2.8+Vector2.DOWN*8.5
		var out:=shoulder+gr*side*10.5+Vector2.DOWN*.5
		var wrist:=hanging.lerp(out,t)
		var elbow:=shoulder.lerp(wrist,.49)+Vector2.DOWN*lerpf(1.7,.9,t)
		arms[side]={"shoulder":shoulder,"elbow":elbow,"wrist":wrist}
	return arms

static func bow_geometry(j:Dictionary,torso:Vector2,neck:Vector2,female:=false)->Dictionary:
	var b:=bend(j.frame)
	var gf:=Vector2(j.fore)*Vector2(1.,.51)
	var gr:=Vector2(j.right)*Vector2(1.,.51)
	var hip:=Vector2(j.hip)
	var lift:=Vector2.UP*4.*b
	var dst_hip:=hip+lift
	var dst_torso:=torso.lerp(dst_hip+gf*9.+Vector2.DOWN*1.8,b)
	var dst_neck:=neck.lerp(dst_hip+gf*15.3+Vector2.DOWN*4.8,b)
	var arms:Dictionary={}
	for side:int in [-1,1]:
		var source:Dictionary=j.rest_arms[side]
		var shoulder:=Vector2(source.shoulder).lerp(dst_torso+gr*side*(3.8 if female else 4.7),b)
		var elbow:=Vector2(source.elbow).lerp(dst_torso+gr*side*6.4+gf*2.6+Vector2.DOWN*2.,b)
		var wrist:=Vector2(source.wrist).lerp(dst_hip+gf*15.8+gr*side*5.2+Vector2.DOWN*8.,b)
		arms[side]={"shoulder":shoulder,"elbow":elbow,"wrist":wrist}
	return {"bend":b,"hip":hip,"dst_hip":dst_hip,"torso":torso,"dst_torso":dst_torso,"neck":neck,"dst_neck":dst_neck,"fore":Vector2(j.fore),"arms":arms}

# Death uses the actual tilted spine as its source coordinates. The
# prostration's upright source approximation would detach the arms or hip
# from a leaning, fully horizontal corpse, especially in the rear quarters.
static func death_basis(g:Dictionary)->Dictionary:
	var source_hip:Vector2=g.hip
	var source_ribs:Vector2=g.torso
	var dst_hip:Vector2=g.dst_hip
	var dst_ribs:Vector2=g.dst_torso
	var fore:Vector2=g.fall_axis
	var span:=maxf(5.,source_hip.distance_to(source_ribs))
	var source_y:Vector2=(source_hip-source_ribs)/span
	var target_y:Vector2=(dst_hip-dst_ribs)/span
	var cross_axis:Vector2=g.get("target_across",fore.orthogonal()*Vector2(1.,.51))
	# Keep the torso cross section on the correct side. A nearly edge-on
	# ribcage still has physical thickness; preserve that projected plane
	# without shifting its shoulder, pelvic or head contact.
	if cross_axis.x<-.001:cross_axis=-cross_axis
	var x_axis:=Vector2.RIGHT.lerp(cross_axis,smoothstep(.22,.96,float(g.bend)))
	if x_axis.length()<.22:x_axis=Vector2.RIGHT*.32
	if target_y.length()<.24:
		target_y=target_y.normalized()*.24 if target_y.length()>.01 else Vector2.DOWN*.24
	var det:=x_axis.cross(target_y)
	if absf(det)<.24:
		var normal:=Vector2(target_y.y,-target_y.x).normalized()
		var direction:=signf(det) if absf(det)>.001 else 1.
		x_axis+=normal*(direction*.24-det)/maxf(target_y.length(),.1)
	return {"source":Transform2D(Vector2.RIGHT,source_y,source_hip),"target":Transform2D(x_axis,target_y,dst_hip),"head_angle":float(g.get("head_angle",0.))}

# Warp the already rasterized native material/pigment together. A local
# inverse map samples whole texels, not a rescaled display texture. A
# projected upper torso preserves its volume edge-on, while the head is
# moved rigidly and tilts into the ground in profile.
static func warp(ink:Image,mat:Image,o:Vector2i,g:Dictionary,head_only:=false,combined:=false)->void:
	var t:float=g.bend
	if t<=.001:return
	var death:bool=g.get("death",false)
	var src:Image=ink.duplicate()
	var sm:Image=mat.duplicate()
	var rect:Rect2i=src.get_used_rect()
	if not rect.has_area():return
	ink.fill(Color.TRANSPARENT)
	mat.fill(Color.TRANSPARENT)
	var fore:Vector2=g.fore
	var src_hip:Vector2=g.hip
	var dst_hip:Vector2=g.dst_hip
	var src_neck:Vector2=g.neck
	var dst_neck:Vector2=g.dst_neck
	var span:float=maxf(8.,src_hip.y-src_neck.y)
	var vy:Vector2=(dst_hip-dst_neck)/span
	var vx:=Vector2(1.,0.).lerp(Vector2(.35,-signf(fore.x)*.58),absf(fore.x)*t)
	if absf(vx.cross(vy))<.30:
		vy+=vx.orthogonal()*(.30 if vx.cross(vy)>=0. else -.30)
	var body_basis:=Transform2D(vx,vy,dst_hip)
	var head_basis:=Transform2D(signf(fore.x)*t*1.05, dst_neck)
	var source_basis:=Transform2D(Vector2.RIGHT,Vector2.DOWN,src_hip)
	if death:
		var physical:=death_basis(g)
		body_basis=physical.target
		source_basis=physical.source
		head_basis=Transform2D(float(physical.head_angle),dst_neck)
	var inv_body:=body_basis.affine_inverse()
	var inv_head:=head_basis.affine_inverse()
	# Bound the native resampling to moving figure rather than whole viewport.
	var bounds:Rect2i=rect.grow(25).intersection(Rect2i(Vector2i.ZERO,ink.get_size()))
	# Fabric below the hip drapes downward over the thighs instead of
	# rotating with the spine. This is especially important for the
	# long tunic hem: the bow must never produce a raised cloth spike.
	if not head_only and not death:
		var low_scale:=lerpf(1.,.72,t)
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				var at:=Vector2(x,y)-Vector2(o)
				var source_at:=src_hip+Vector2(at.x-dst_hip.x,(at.y-dst_hip.y)/low_scale)
				if source_at.y<=src_hip.y+1.:continue
				var sample:=o+Vector2i(source_at.round())
				if not Rect2i(Vector2i.ZERO,src.get_size()).has_point(sample) or src.get_pixelv(sample).a<=0.:continue
				ink.set_pixel(x,y,src.get_pixelv(sample))
				mat.set_pixelv(Vector2i(x,y),sm.get_pixelv(sample))
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var q:=Vector2(x,y)-Vector2(o)
			var body_at:=source_basis*(inv_body*q)
			# Preserve the hanging robe/skirt beneath the pelvis, compressed
			# toward the bent knees rather than extending it into thin air.
			var src_at:=src_neck+inv_head*q if head_only else body_at
			if not head_only and not death and src_at.y>src_hip.y+1.:continue
			var sample:=o+Vector2i(src_at.round())
			if not Rect2i(Vector2i.ZERO,src.get_size()).has_point(sample):continue
			if combined and src_at.y<src_neck.y+2.:
				continue
			var c:Color=src.get_pixelv(sample)
			if c.a<=0.:continue
			ink.set_pixel(x,y,c)
			mat.set_pixelv(Vector2i(x,y),sm.get_pixelv(sample))
	if combined:
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				var source_at:=src_neck+inv_head*(Vector2(x,y)-Vector2(o))
				if source_at.y>=src_neck.y+2.:continue
				var sample:=o+Vector2i(source_at.round())
				if not Rect2i(Vector2i.ZERO,src.get_size()).has_point(sample) or src.get_pixelv(sample).a<=0.:continue
				ink.set_pixel(x,y,src.get_pixelv(sample))
				mat.set_pixelv(Vector2i(x,y),sm.get_pixelv(sample))

static func bow_point(p:Vector2,g:Dictionary)->Vector2:
	if g.get("death",false):
		var physical:=death_basis(g)
		return physical.target*(physical.source.affine_inverse()*p)
	var t:float=g.bend
	var fore:Vector2=g.fore
	var span:=maxf(8.,Vector2(g.hip).y-Vector2(g.neck).y)
	var vy:Vector2=(Vector2(g.dst_hip)-Vector2(g.dst_neck))/span
	var vx:=Vector2(1.,0.).lerp(Vector2(.35,-signf(fore.x)*.58),absf(fore.x)*t)
	if absf(vx.cross(vy))<.30:vy+=vx.orthogonal()*(.30 if vx.cross(vy)>=0. else -.30)
	return Transform2D(vx,vy,g.dst_hip)*(p-Vector2(g.hip))

static func head_part(name:String)->bool:
	return name in ["face","bucket","coif","nasal","mitre","cap","beard","cynocephalus head"] or name.begins_with("hair") or name.begins_with("hood opening") or name.begins_with("beekeeper") or name.begins_with("bascinet") or name.begins_with("fine helmet") or name.begins_with("decorative hat")

static func upper_part(name:String)->bool:
	return head_part(name) or name.begins_with("rest garment") or name.begins_with("rest tunic") or name.begins_with("rest plate") or name.begins_with("rest belt") or name.begins_with("rest quilt") or name.begins_with("rest mail") or name.begins_with("rest surcoat") or name.begins_with("rest cowl") or name.begins_with("rest neck") or name.begins_with("rest body") or name.begins_with("cape collar") or name.begins_with("worn ") or name.begins_with("mounted")


# Inverse projection can leave a one-texel fleck at a rotated cuff or
# scalloped cloth edge. Remove only fully isolated texels from death
# poses, on the matched material plane as well. Connected anatomy,
# armor, wings and the existing separate resting poses are unaffected.
static func clean_death_fragments(ink:Image,mat:Image)->void:
	var area:=ink.get_used_rect()
	var remaining:Dictionary={}
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var p:=Vector2i(x,y)
			if ink.get_pixelv(p).a>0.:remaining[p]=true
	while not remaining.is_empty():
		var queue:Array=[remaining.keys()[0]]
		remaining.erase(queue[0])
		var at:=0
		while at<queue.size():
			var p:Vector2i=queue[at]
			at+=1
			for dx in [-1,0,1]:
				for dy in [-1,0,1]:
					var q:=p+Vector2i(dx,dy)
					if remaining.has(q):
						queue.append(q)
						remaining.erase(q)
		# Only raster flecks (not entire head/arm components or weapons)
		# may disappear. Intentional blood is composited separately.
		if queue.size()<=3:
			for p:Vector2i in queue:
				ink.set_pixelv(p,Color.TRANSPARENT)
				mat.set_pixelv(p,Color.TRANSPARENT)
