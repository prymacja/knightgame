extends RefCounted
## Human mortality choreography in anatomical native-texel coordinates.
## The two legs, torso, neck, and hands have separate stage/impact paths.
## The posture is projected, not a rotated composite character bitmap.
const FRAMES:=16
const BEATS:=[0.,.09,.20,.31,.45,.58,.72,.83,.97,1.10,1.22,1.36,1.49,1.67,1.90,2.15]
const DURATION:=2.40

# Pelvic path moves through a stagger, first knee, second knee, weak
# contractions, hand arrest, shoulder impact and final asymmetrical rest.
const HIP:=[
	Vector3(0,0,15.8),Vector3(-.6,.8,15.1),Vector3(.5,1.8,12.4),Vector3(1.0,1.4,8.8),
	Vector3(.5,-.4,5.7),Vector3(.2,-.8,4.9),Vector3(.1,-.8,5.0),Vector3(.5,-.7,5.0),
	Vector3(.3,-.6,4.7),Vector3(-.4,.9,4.9),Vector3(-.8,2.8,5.1),Vector3(-1.6,4.1,4.2),
	Vector3(-2.2,5.5,2.8),Vector3(-2.4,5.9,2.5),Vector3(-2.5,5.8,2.5),Vector3(-2.5,5.8,2.5)]
const PITCH:=[-8.,12.,31.,20.,29.,47.,19.,42.,53.,61.,68.,78.,88.,88.,92.,92.]
const ROLL:=[6.,-7.,11.,8.,-3.,-8.,-12.,7.,-4.,-10.,-18.,-23.,-29.,-31.,-32.,-32.]
const HEAD_PITCH:=[-18.,5.,22.,37.,41.,48.,-9.,23.,50.,75.,39.,72.,95.,79.,96.,101.]
const HEAD_ROLL:=[4.,-6.,15.,-4.,-6.,10.,-24.,13.,5.,-12.,-28.,-22.,-18.,-31.,-37.,-37.]
const HIP_YAW:=[0.,3.,5.,6.,5.,4.,4.,4.,4.,0.,4.,9.,16.,20.,23.,23.]
const HEAD_YAW:=[0.,-8.,5.,-5.,0.,4.,-14.,13.,-6.,0.,8.,12.,20.,25.,29.,29.]
# Knee/heel contacts in world-local space. The first knee lands on frame
# three, the other at frame four. They stay planted while the ribcage
# contracts; the pelvis finally drags the shins when the support fails.
const RIGHT_KNEE:=[
	Vector3(2.6,.7,8.2),Vector3(3.0,3.8,7.8),Vector3(3.3,4.3,4.4),Vector3(3.4,4.6,1.6),
	Vector3(3.4,4.6,1.6),Vector3(3.4,4.6,1.6),Vector3(3.4,4.6,1.6),Vector3(3.4,4.6,1.6),
	Vector3(3.4,4.6,1.6),Vector3(3.3,4.5,1.6),Vector3(3.0,3.9,1.4),Vector3(1.9,-1.7,1.7),
	Vector3(1.2,-4.5,1.8),Vector3(1.1,-4.8,2.5),Vector3(1.1,-5.0,1.5),Vector3(1.1,-5.0,1.5)]
const LEFT_KNEE:=[
	Vector3(-2.6,.4,8.2),Vector3(-2.7,.1,8.3),Vector3(-3.1,2.8,7.4),Vector3(-3.5,4.1,6.0),
	Vector3(-3.8,4.3,1.6),Vector3(-3.8,4.3,1.6),Vector3(-3.8,4.3,1.6),Vector3(-3.8,4.3,1.6),
	Vector3(-3.8,4.3,1.6),Vector3(-3.9,4.2,1.6),Vector3(-4.3,3.5,1.6),Vector3(-5.1,-.4,1.7),
	Vector3(-5.8,-3.3,1.6),Vector3(-5.9,-3.8,1.6),Vector3(-6.0,-3.9,1.6),Vector3(-6.0,-3.9,1.6)]
const RIGHT_HEEL:=[
	Vector3(2.8,-.4,.9),Vector3(3.2,2.0,.9),Vector3(3.0,-1.4,1.2),Vector3(2.8,-4.8,1.3),
	Vector3(2.8,-5.5,1.0),Vector3(2.8,-5.5,1.0),Vector3(2.8,-5.5,1.0),Vector3(2.8,-5.5,1.0),
	Vector3(2.8,-5.5,1.0),Vector3(2.8,-5.5,1.0),Vector3(2.8,-6.0,1.0),Vector3(2.7,-8.0,1.1),
	Vector3(2.8,-12.1,1.1),Vector3(3.0,-11.6,2.3),Vector3(3.2,-12.4,.9),Vector3(3.2,-12.4,.9)]
const LEFT_HEEL:=[
	Vector3(-2.8,-.6,.9),Vector3(-2.9,-2.1,.9),Vector3(-3.5,3.8,.9),Vector3(-3.8,5.1,.9),
	Vector3(-3.0,-4.7,1.4),Vector3(-3.0,-5.6,1.0),Vector3(-3.0,-5.6,1.0),Vector3(-3.0,-5.6,1.0),
	Vector3(-3.0,-5.6,1.0),Vector3(-3.0,-5.7,1.0),Vector3(-3.1,-6.1,1.0),Vector3(-4.9,-7.2,1.0),
	Vector3(-7.3,-10.0,1.0),Vector3(-7.6,-10.1,1.0),Vector3(-7.6,-10.1,1.0),Vector3(-7.6,-10.1,1.0)]
const BLOOD_PALETTE:=[Color("4a1f22"),Color("692725"),Color("86312a"),Color("a14834")]

static func frame_at(age:float)->int:
	var frame:=0
	for i:int in range(1,FRAMES):
		if age>=float(BEATS[i]):frame=i
	return frame

static func projected(p:Vector3,fore:Vector2)->Vector2:
	var ground:=fore*p.y+fore.orthogonal()*p.x
	return Vector2(ground.x,ground.y*.51-p.z)

static func _angle(degrees:float)->float:return deg_to_rad(degrees)

static func _upright(pitch:float,roll:float)->Vector3:
	# Positive pitch folds the spine forward, positive roll toward the
	# anatomical right. Independent angles preserve the shoulder contact.
	return Vector3(sin(_angle(roll)),sin(_angle(pitch))*cos(_angle(roll)),cos(_angle(pitch))*cos(_angle(roll))).normalized()

static func _yaw(point:Vector3,degrees:float)->Vector3:
	var h:=Vector2(point.x,point.y).rotated(_angle(degrees))
	return Vector3(h.x,h.y,point.z)

static func _column_width(axis:Vector3,yaw:float,roll:float)->Vector3:
	var across:=_yaw(Vector3(cos(_angle(roll)),0.,-sin(_angle(roll))),yaw)
	return (across-axis*across.dot(axis)).normalized()

# Two bone elbow with genuine forearm overlap. The planted wrist remains
# fixed after arrival, while the elbow folds under the sinking shoulder.
static func _elbow(root:Vector3,end:Vector3,hint:Vector3,length_a:float,length_b:float)->Vector3:
	var path:=end-root
	var length:=clampf(path.length(),.1,length_a+length_b-.03)
	var axis:=path.normalized()
	if axis.length_squared()<.001:axis=Vector3.DOWN
	var u:float=(length_a*length_a-length_b*length_b+length*length)/(2.*length)
	var height:=sqrt(maxf(0.,length_a*length_a-u*u))
	var cross:=hint-root-axis*(hint-root).dot(axis)
	if cross.length_squared()<.001:cross=axis.cross(Vector3.FORWARD)
	return root+axis*u+cross.normalized()*height

static func _limit_reach(root:Vector3,end:Vector3,max_distance:float)->Vector3:
	var span:=end-root
	if span.length()>max_distance:return root+span.normalized()*max_distance
	return end

# 3D stage poses. The profiles are different performances, not random
# direction changes: old men catch with the hip, women sink and brace,
# Cynocephali throw the head back and thrash, Angels' tall legs stagger.
static func pose(frame:int,profile:="male")->Dictionary:
	var k:=clampi(frame,0,FRAMES-1)
	var hip:Vector3=HIP[k]
	var pitch:float=PITCH[k]
	var roll:float=ROLL[k]
	var head_pitch:float=HEAD_PITCH[k]
	var head_roll:float=HEAD_ROLL[k]
	var yaw:float=HIP_YAW[k]
	var head_yaw:float=HEAD_YAW[k]
	var short:=profile in ["female","elderly","leper"]
	var tall:=profile in ["angel","cynocephalus"]
	var crouch:=smoothstep(1.,4.,float(k))
	# Short/tall physiology changes the actual leg reach. Torso is not
	# scaled as an image. Elder's stoop persists into the bracing action.
	var leg_lift:=(-4. if short else 5. if tall else 0.)*(1.-crouch)
	hip.z+=leg_lift
	var arm_sign:=1
	var torso_len:=9. if not short else 8.6
	var head_len:=7.4 if profile=="cynocephalus" else 6.8 if short else 7.
	match profile:
		"female":
			arm_sign=-1
			hip.x*=-.75;hip.y*=.77
			pitch+=[0.,-5.,-13.,-2.,5.,-5.,-2.,7.,4.,-4.,-10.,-5.,-1.,1.,0.,0.][k]
			roll*=-.85;head_roll*=-.75;yaw*=-1.;head_yaw*=-1.
			hip.z-=.35*crouch
		"elderly":
			# He starts stooped, arms tuck in, hips sink sooner into the
			# supporting palm. The elbow rather than the neck takes weight.
			pitch+=lerpf(19.,2.,smoothstep(7.,12.,float(k)))
			head_pitch+=lerpf(15.,-2.,smoothstep(8.,12.,float(k)))
			hip.z-=1.1*sin(PI*clampf(float(k)/11.,0.,1.))
			hip.x-=1.6*smoothstep(9.,13.,float(k))
			hip.y*=.76;roll-=7.*smoothstep(8.,12.,float(k))
		"cynocephalus":
			# Canine muzzle snaps sharply back at the choke, then drops.
			head_pitch+=[-9.,-21.,7.,-2.,4.,13.,-29.,-12.,21.,-10.,18.,0.,-4.,-34.,-6.,-1.][k]
			head_roll+=[0.,10.,-12.,-3.,0.,-11.,26.,-27.,11.,-12.,9.,0.,18.,-12.,0.,0.][k]
			hip.x+=.7*sin(float(k)*1.6)*(1.-smoothstep(9.,13.,float(k)))
			pitch+=5.*sin(float(k)*2.)*(1.-smoothstep(10.,12.,float(k)))
		"angel":
			# A taller figure rocks back as flight muscles flare; the
			# right knee and both spread wings settle at different times.
			pitch+=[-10.,-10.,-14.,-8.,0.,-5.,-12.,-8.,5.,-7.,-4.,1.,-5.,4.,0.,0.][k]
			head_pitch-=5.*(1.-smoothstep(8.,12.,float(k)))
			hip.y*=1.08;hip.x*=.8
			roll*=.72;head_roll*=.72
		"leper":
			pitch+=12.*(1.-smoothstep(8.,12.,float(k)))
			hip.y*=.78
	hip.z=maxf(2.2,hip.z)
	var spine:=_yaw(_upright(pitch,roll),yaw)
	var across:=_column_width(spine,yaw,roll)
	var face_forward:=across.cross(spine).normalized()
	# Cross product points toward the back in this anatomical system.
	face_forward=-face_forward
	var torso:=hip+spine*torso_len
	var neck_axis:=_yaw(_upright(head_pitch,head_roll),head_yaw)
	var head:=torso+neck_axis*head_len
	head.z=maxf(3.2,head.z)
	var head_side:=_column_width(neck_axis,head_yaw,head_roll)
	var muzzle:Vector3=-head_side.cross(neck_axis).normalized()
	var mouth:=head+muzzle*(4.4 if profile=="cynocephalus" else 2.9)-neck_axis*1.6
	var arms:Dictionary={}
	var legs:Dictionary={}
	var width:=3.9 if short else 5.1
	var arm_l:=5.15 if short else 5.8
	var forearm_l:=4.85 if short else 5.4
	for side:int in [-1,1]:
		var shoulder:=torso+across*width*side-spine*.35
		var clutch:=torso+face_forward*2.7-across*.75*arm_sign-spine*2.8
		# The hand leaves the chest in two final beats, not in unison
		# with the legs. During coughing frame 6 it jerks upward.
		if k==6:clutch+=spine*2.1+face_forward*.35
		elif k==7:clutch-=spine*.8
		var wrist:Vector3
		var hint:Vector3
		if side==arm_sign:
			wrist=clutch
			if k>=10:wrist=clutch.lerp(torso+across*side*1.2+face_forward*1.5-spine*3.1,smoothstep(10.,14.,float(k)))
			if k>=12:wrist.z=maxf(1.15,wrist.z)
			hint=shoulder+across*side*3.6-spine*5.2-face_forward*.8
		else:
			var body_brace:=torso+across*side*4.2+face_forward*2.7-spine*(5. if k>=3 else 3.)
			var catch_point:=Vector3(-6.6*arm_sign,11.9,1.05)
			if profile=="elderly":catch_point=Vector3(-7.7*arm_sign,7.8,1.05)
			if profile=="female":catch_point=Vector3(7.0,8.8,1.05)
			if k<=2:
				wrist=shoulder+across*side*(5.3 if k==1 else 3.8)+face_forward*(2.5 if k==1 else 1.0)-spine*3.4
			elif k<9:
				wrist=body_brace
				if k in [6,7]:wrist+=across*side*1.5-spine*2.1
			elif k<=11:
				wrist=body_brace.lerp(catch_point,smoothstep(8.,10.,float(k)))
			else:
				wrist=catch_point.lerp(Vector3(-7.8*arm_sign,7.3,1.0),smoothstep(11.,14.,float(k)))
			hint=shoulder+across*side*4.8-face_forward*3.4-spine*2.6
		wrist=_limit_reach(shoulder,wrist,arm_l+forearm_l-.05)
		var elbow:=_elbow(shoulder,wrist,hint,arm_l,forearm_l)
		elbow.z=maxf(1.15,elbow.z)
		wrist.z=maxf(.85,wrist.z)
		arms[side]={"shoulder":shoulder,"elbow":elbow,"wrist":wrist}
		var source_side:=side*arm_sign
		var root:=hip+_yaw(Vector3(side*2.25,0.,0.),yaw)
		var knee:Vector3=RIGHT_KNEE[k] if source_side==1 else LEFT_KNEE[k]
		var heel:Vector3=RIGHT_HEEL[k] if source_side==1 else LEFT_HEEL[k]
		knee.x*=arm_sign;heel.x*=arm_sign
		knee.z+=leg_lift*.48
		knee.z=maxf(1.25,knee.z)
		if short:knee.y*=.84;heel.y*=.83
		if profile=="elderly" and k>=11:
			knee.y+=1.2;heel.y+=2.6;heel.x+=side*.55
		if profile=="female" and k>=10:
			knee.x*=.84;heel.x*=.74;heel.y+=1.5
		if profile=="cynocephalus" and k==13:heel.z+=1.0
		# The hips tip off the kneeling line; both shins are dragged on a
		# different arc from the body and settle into unequal flexion.
		var slide:=smoothstep(10.,14.,float(k))
		var slide_sign:=1. if profile!="female" else -1.
		knee.x+=slide*3.1*slide_sign
		heel.x+=slide*5.2*slide_sign
		if profile=="elderly":heel.x+=slide*1.1
		# The ankle remains planted except for the brief last contraction.
		# Feet turn back during kneeling, then naturally rest on their side.
		var toe:=heel+Vector3(side*.15,-2.6*smoothstep(2.,4.,float(k))+2.7*(1.-smoothstep(1.,4.,float(k))),-.3)
		if k>=11:toe=heel+Vector3(side*.62,-2.7,-.3)
		legs[side]={"hip":root,"knee":knee,"ankle":heel,"toe":toe}
	return {"hip":hip,"torso":torso,"head":head,"spine":spine,"across":across,"neck_axis":neck_axis,"muzzle":muzzle,"mouth":mouth,"arms":arms,"legs":legs,"fold":crouch,"pitch":pitch,"head_yaw":head_yaw,"yaw":yaw,"profile":profile,"clutch_side":arm_sign}

static func _mix3(a:Vector3,b:Vector3,t:float)->Vector3:return a.lerp(b,t)

# Leper native mesh has its own camera pitch and disability-specific
# neck path. These source values mirror its offline fall-only bake.
static func _leper_mouth(f:int,variant:int,missing:int)->Dictionary:
	var family:=variant/3
	var k:float=[0.,.08,.40,.73,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.,1.][f]
	var b:float=[0.,0.,0.,0.,0.,0.,0.,0.,0.,.12,.34,.58,.82,.92,1.,1.][f]
	var strain:float=[0.,-1.,1.9,-.9,1.3,3.8,-1.9,1.9,3.9,2.2,1.4,.7,0.,-.5,0.,0.][f]
	var lean:float=[0.,-.3,.5,1.4,1.5,1.2,-.8,1.7,2.0,2.8,4.2,5.6,6.6,6.8,6.9,6.9][f]
	var pitch:float=[.03,-.21,.18,.47,.35,.72,-.41,.2,.77,.95,.89,1.13,1.29,.96,1.4,1.4][f]
	var side:=missing if family<2 else (-1 if variant%3==1 else 1)
	var head:Vector3
	if family==2:
		b=[.0,.07,.08,.14,.12,.25,.02,.22,.38,.45,.57,.72,.90,.96,1.,1.][f]
		head=Vector3(side*lean*.51,8.2,17.1-strain*1.35).lerp(Vector3(side*3.1,13.,3.65),b)
	else:
		var start:=Vector3(0.,5.4,35.) if family==0 else Vector3(0.,1.1,36.3)
		head=start.lerp(Vector3(side*lean*.6,4.4+strain*.65,24.3-strain*1.6),k).lerp(Vector3(side*4.4,18.1,3.65),b)
	var a:=side*.17*sin(float(f)*1.8)*(1.-b)-side*.35*b
	var forward:=Vector3(-sin(a)*cos(pitch),cos(a)*cos(pitch),-sin(pitch))
	var chin:=Vector3(0.,2.55,-1.8).rotated(Vector3.RIGHT,-pitch).rotated(Vector3.UP,a)
	return {"mouth":head+chin,"muzzle":forward}

static func _mouth_offset(p:Dictionary,fore:Vector2,profile:String)->Vector2:
	if profile=="leper":return Vector2.ZERO
	var head:Vector2=projected(p.head,fore)
	var ribs:Vector2=projected(p.torso,fore)
	var muzzle:Vector3=p.muzzle
	var ground_dir:=fore*muzzle.y+fore.orthogonal()*muzzle.x
	var plate_dir:=Vector2.from_angle(roundf(ground_dir.angle()*8./TAU)*TAU/8.) if ground_dir.length_squared()>.001 else fore
	if muzzle.z<-.60 and fore.y>.25:plate_dir=Vector2.UP
	var head_axis:=head-ribs
	if head_axis.length()<.2:head_axis=Vector2.UP
	var side_length:=3.7 if profile=="cynocephalus" else 2.25
	# Face plates place the mouth on the lower forward edge. Apply the
	# same independent neck rotation to that exact local raster point.
	var painted_mouth:=head+Vector2(plate_dir.x*side_length,2.1).rotated(Vector2.UP.angle_to(head_axis))
	return painted_mouth-projected(p.mouth,fore)

# Actual native mouth position is sampled at time of expulsion; once a
# droplet leaves it has its own velocity/gravity and no longer follows
# the moving head. No effect remains on the final corpse's silhouette.
static func blood_particles(elapsed:float,heading:int,profile:="male",variant:=0,missing:=-1)->Array:
	var result:Array=[]
	if elapsed<.63 or elapsed>1.82 or profile not in ["male","female","elderly","cynocephalus","angel","leper"]:return result
	var fore:=Vector2.from_angle(posmod(heading,8)*TAU/8.)
	var starts:Array=[.66,.72,.79,.83,.97,1.04]
	for pulse:int in starts.size():
		var start:float=starts[pulse]
		var age:=elapsed-start
		if age<0. or age>.52:continue
		var f:=frame_at(start)
		var p:=_leper_mouth(f,variant,missing) if profile=="leper" else pose(f,profile)
		var mouth:Vector3=p.mouth
		var muzzle:Vector3=p.muzzle
		var mouth_offset:=_mouth_offset(p,fore,profile)
		# The first fraction of each cough is a short connected fluid
		# ribbon rather than decorative disconnected dots. It thins into
		# droplets as the pressure and trajectory dissipate.
		if age<.19:
			for n:int in range(8):
				var t:=float(n)/7.
				var q:=mouth+muzzle*(1.25+age*43.)*t+Vector3(0.,0.,-1.1*t*t)
				if profile=="leper":q.z*=.86
				var at:=(projected(q,fore)+mouth_offset).round()
				var world_dir:=fore*muzzle.y+fore.orthogonal()*muzzle.x
				result.append({"at":at,"color":BLOOD_PALETTE[3 if n in [1,2,4] else 2 if n<5 else 1],"size":2 if n<5 else 1,"behind":world_dir.y<-.3})
		# Wide fluid tongue near the throat, then irregular falling
		# native droplets. Near/rear sectors use the same local arc.
		for i:int in range(6):
			var seed:=float(pulse*11+i*17+2)
			var spread:=sin(seed*2.31)
			var speed:=lerpf(16.,30.,.5+.5*cos(seed*1.37))
			var lateral:=Vector3(muzzle.y,-muzzle.x,0.).normalized()
			var origin:=mouth+lateral*spread*.68
			var velocity:=muzzle*speed+lateral*spread*5.6+Vector3(0.,0.,lerpf(2.,8.,.5+.5*sin(seed*3.1)))
			var q:=origin+velocity*age+Vector3(0.,0.,-42.*age*age)
			if q.z<.5:continue
			if profile=="leper":q.z*=.86
			var at:=(projected(q,fore)+mouth_offset).round()
			var pigment:Color=BLOOD_PALETTE[posmod(pulse+i,4)]
			if age<.10 and i<2:pigment=BLOOD_PALETTE[3]
			if age>.35:pigment=pigment.darkened(.22)
			var world_dir:=fore*muzzle.y+fore.orthogonal()*muzzle.x
			result.append({"at":at,"color":pigment,"size":2 if age<.16 and i<2 else 1,"behind":world_dir.y<-.3 and age<.14})
	return result


static func age_for_frame(frame_clock:float)->float:
	var f:=clampi(floori(frame_clock),0,FRAMES-1)
	if f>=FRAMES-1:return DURATION
	return lerpf(float(BEATS[f]),float(BEATS[f+1]),clampf(frame_clock-float(f),0.,1.))
