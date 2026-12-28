extends RefCounted
# Original pixel plates, stitched together on the final scene grid.
# Frames are packed with a shared foot origin before cropping.
const ANCHOR := Vector2i(72,90)
const Blade = preload("res://blade.gd")
const CLIPS := {"Idle":4,"Walk":8,"Guard":8,"Fall":8,
	"Rise":14,"RiseReverse":14,"FallCut":14,"FallReverse":14,"Across":14,"Reverse":14,"Jab":14,
	"Jump":1,"AirGuard":1,"AirRise":14,"AirRiseReverse":14,"AirFallCut":14,"AirFallReverse":14,"AirAcross":14,"AirReverse":14,"AirJab":14}
# Wardrobe-only authored rest clips; the archival fixed combat atlas keeps
# its original frame registry. All five use the same foot origin.
const REST_CLIPS := {"Pray":1,"Sit":1,"SitDown":9,"StandUp":9,"AtEase":1}
# Grounded modular jump braces retain weapons, materials, and the foot pivot.
const GROUND_CLIPS:={"JumpBrace":5,"JumpBraceGuard":5}
const PALETTE := {
	"k":"25242a","n":"333336","s":"454747","t":"656668",
	"m":"86847d","p":"aaa596","l":"d1c9b2","h":"eee4c6",
	"b":"453932","r":"72573c","o":"a08355","g":"c8ac73",
	"d":"272934","u":"343942","v":"464d54","w":"cfc2a1","a":"fff6dd","j":"f3edc779","i":"fffbedd1","q":"e5dfae49"
}
# The visor slit, chain gaps and inside of the shield carry the darkest
# values. All outside edges are made of the actual plate or mail color.
const HELM := [
	".lppmm.",
	"hpmmtts",
	"mmtstss",
	"tkkokkk",
	"stnosnn",
	"ntstnsn",
	".ssrns.",
	".nnrn.."]
const PROFILE := [
	".lpppmt",
	"hpmmtts",
	"mmtssss",
	"ttsnnkk",
	"stsnsss",
	"stnsstn",
	".snsrn.",
	"..nnn.."]
const QUARTER := [
	".lpppmt",
	"hpmmtts",
	"mtmtsss",
	"stnkkok",
	"sttsnrs",
	"ntnsnrs",
	".ssstr.",
	"..nnn.."]
const BACK := [
	".lppmm.",
	"hpmttts",
	"mmtssss",
	"ttsnsnn",
	"stsnssn",
	"stnssnn",
	".nsnsn.",
	".nnnn.."]
const PAULDRON := [
	"...p.",
	".mptn",
	"lptss",
	"ptnsn",
	"tsnn.",
	"mssn.",
	"nnn.."]
const PLATE := [
	"...stss...",
	"..tsnnts..",
	".snssnnsn.",
	"nsttmttssn",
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
const KNEE := [".mt","ptn","tsn","sn."]
const FIST := [".ms","mts","nsn"]
const SHIELD := [
	".plppmmmmmmt.",
	"pmmmmmtttttts",
	"mmmmmtvttttts",
	"mmmtuvuvstttn",
	"tmtuvdduvsstn",
	"tmuvuddduvsnn",
	"ttvuddddduvsn",
	"tvudddddddusn",
	"svuddddddddsn",
	"svuddddddddsn",
	".vudddddddsn.",
	".tudddddddsn.",
	".sudddddddsn.",
	"..vudddddsn..",
	"..sudddddsn..",
	"...tudddsn...",
	"....sudsn....",
	".....tsn.....",
	"......s......"]
var colors := {}
var metal := {}
var sheet: Image
var surface: Image
var spark: Image
var origin := Vector2i.ZERO
var trail := false

func _init():
	for key in PALETTE:
		colors[key]=Color(PALETTE[key])
		var iron := "stmplha".contains(key)
		var gold := "rog".contains(key)
		metal[key]=Color(.29 if iron else (.19 if gold else .025),.83 if iron else .39,.72 if gold else .04,1.)
func pixel(p: Vector2, c: String) -> void:
	var point := origin+Vector2i(p.round())
	if trail:
		spark.set_pixelv(point,colors[c])
	else:
		sheet.set_pixelv(point,colors[c])
		surface.set_pixelv(point,metal[c])

func stroke(p: Vector2,q: Vector2,c: String,w:=1) -> void:
	var count := maxi(1,ceili(p.distance_to(q)*1.5))
	for i in count+1:
		var at := p.lerp(q,i/float(count))
		for y in range(-w/2,(w+1)/2):
			for x in range(-w/2,(w+1)/2):
				if x*x+y*y<=w*w*.25+.1:
					pixel(at+Vector2(x,y),c)

func stamp(p: Vector2, rows: Array, flip:=1, width:=1., shade:=false) -> void:
	var h := rows.size()
	var w: int = rows[0].length()
	var target := roundi(w*width)
	for j in h:
		for i in target:
			var c: String = rows[j][floori((i+.5)*w/target)]
			if c==".":
				continue
			if shade:
				c = {"h":"p","l":"m","p":"t","m":"s","t":"n","g":"o","w":"m"}.get(c,c)
			pixel(p+Vector2((i-target/2)*flip,j-h/2),c)

func limb(a: Vector2,b: Vector2,far: bool) -> void:
	stroke(a,b,"n",3)
	stroke(a+Vector2.RIGHT,b+Vector2.RIGHT,"s" if far else "n")
	stroke(a,b,"s" if far else "t")
	stroke(a+Vector2.LEFT,b+Vector2.LEFT,"t" if far else "m")
	stroke(a+Vector2.LEFT,a.lerp(b,.43)+Vector2.LEFT,"m" if far else "p")
	pixel(a.lerp(b,.64)+Vector2.LEFT,"s")

func leg(hip: Vector2,foot: Vector2,fore: Vector2,far: bool,crouch: float) -> void:
	var knee := hip.lerp(foot,.5)+Vector2(fore.x*(1.3+2.6*crouch),fore.y-crouch)
	stroke(hip,knee,"n",3)
	stroke(hip+Vector2.LEFT,knee+Vector2.LEFT,"s")
	stroke(hip+Vector2.LEFT,hip.lerp(knee,.43)+Vector2.LEFT,"t")
	var ankle := foot+Vector2.UP
	limb(knee,ankle,far)
	var tip := foot+Vector2(fore.x*3.,fore.y)
	stroke(ankle,tip,"n",2)
	stroke(ankle+Vector2.LEFT,tip,"s")
	stroke(ankle+Vector2.UP,foot.lerp(tip,.68)+Vector2.UP,"s" if far else "t")
	if fore.y<-.999:
		stroke(foot+Vector2(-1,0),foot+Vector2(1,0),"n",2)
		stroke(ankle+Vector2.LEFT,ankle+Vector2.RIGHT,"t")
		stroke(knee+Vector2.LEFT,knee+Vector2.RIGHT,"s")
	else:
		stamp(knee,KNEE,1,1.,far)

func path(clip: String,t: float,fore: Vector2) -> Vector2:
	if clip=="Jab":
		return fore*lerpf(.52,1.13,smoothstep(.04,.55,t))
	# In profile a vertical stroke projects through the visor. Keep
	# both endpoints forward of the face, including mirrored swings.
	if modular and absf(fore.x)>.99 and clip in ["Rise","RiseReverse"]:
		t=.5+(t-.5)*.68
	return Blade.projected(Blade.CLIPS.find(clip),t,fore)

func stroke_grip(clip:String,v:Vector2,fore:Vector2) -> Vector2:
	var grip:=Vector2(0,-18.)+v*10.5
	if modular and absf(fore.x)>.99 and clip in ["Rise","RiseReverse"]:
		# Extend the wrist as the raised shoulder turns toward the visor.
		grip+=fore*4.5*smoothstep(.15,.83,-v.y)
	return grip

func flourish(clip: String, phase: float,center: Vector2,fore: Vector2) -> void:
	trail=true
	var tail := clampf((phase-1.)*.22,0.,1.)
	var lead := minf(1.,phase)
	if clip=="Jab":
		var across := Vector2(-fore.y,fore.x)
		for s in [-1,1]:
			var p: Vector2 = center+fore*(6.+tail*36.)+across*4.*s
			var q := center+fore*lerpf(16.,Blade.STAB_REACH*.5,lead)
			stroke(p,q,"l")
			stroke(p.lerp(q,.47),q,"a")
			pixel(p-fore*2.,"p")
		trail=false
		return
	# Sweep the blade from the crossguard to the tip. Leave a thin,
	# broken second edge as the last fragments of the stroke fade.
	var length := minf(1.,(lead-tail)*3.3)
	for i in 84:
		var ratio := i/83.
		var v := path(clip,lerpf(tail,lead,ratio),fore)
		var tip := center+v*Blade.REACH*.5
		var root := center+v*10.
		var taper := pow(maxf(0.,sin(PI*ratio)),.65)*length
		if ratio>.06:
			stroke(tip.lerp(root,.25+.75*ratio),tip,"j" if ratio>.4 else "q")
		if ratio>.65:
			stroke(root,tip,"i" if ratio<.9 else "a")
		if i>7 or i%3==0:
			stroke(tip-v*7.5*taper,tip,"a" if ratio>.31 else "i")
		if i in [3,6,12,14,22,25] or (i>48 and i<70):
			pixel(tip+v*2.,"l")
		if ratio>.18 and ratio<.58:
			pixel(tip-v*(7.5*taper+2.),"a")
		if i in [4,16,24,34,55]:
			pixel(tip+v*4.,"h")
	trail=false

func sword(shoulder: Vector2,grip: Vector2,blade: Vector2,far: bool) -> void:
	var elbow := shoulder.lerp(grip,.55)+Vector2(0,1.8)
	stroke(shoulder,elbow,"n",3)
	stroke(shoulder+Vector2.LEFT,elbow+Vector2.LEFT,"t")
	limb(elbow,grip,far)
	var point := grip+blade
	var axis := blade.normalized()
	var normal := Vector2(-axis.y,axis.x)
	var crossbar := grip+axis*3.
	stroke(grip-axis*3.,crossbar,"r")
	stroke(crossbar+normal,point,"s")
	stroke(crossbar,point,"m" if far else "p")
	stroke(crossbar,crossbar.lerp(point,.38),"m" if far else "l")
	stroke(crossbar-normal*2.,crossbar+normal*2.,"o")
	pixel(crossbar-normal*2.,"g")
	pixel(grip-axis*3.,"o")
	stamp(grip,FIST,1,1.,far)

func buckler(shoulder: Vector2,p: Vector2,fore: Vector2,raised: bool,far: bool, shoulder_behind := false) -> void:
	limb(shoulder,p,far)
	if shoulder_behind:
		stamp(shoulder,PAULDRON,1,1.,true)
	var width := .76+.24*absf(fore.y)
	if raised:
		width = .89+.11*absf(fore.y)
	stamp(p,SHIELD,1,width,far and not raised)

# A suspended stride. The forward knee is lifted to the belt and
# the other boot trails just below the skirt, even during a cut.
func air_legs(hip: Vector2, fore: Vector2, right: Vector2) -> void:
	var flank := Vector2(right.x,right.y*.38)
	# Open the silhouette on both diagonals instead of overlapping the boots.
	var side := signf(fore.x) if absf(fore.x)>.1 else -signf(right.x)
	var lead := hip+Vector2(side*(6.+2.*absf(fore.x)),fore.y-1.5)
	var heel := hip+Vector2(side*(4.-3.*absf(fore.x)),7.)
	var back := hip+Vector2(-side*(3.+2.*absf(fore.x)),13.)
	var raised_near := fore.y-right.y*.55>=0.
	for raised in [not raised_near,raised_near]:
		var far: bool = raised!=raised_near
		if not raised:
			leg(hip+Vector2(-side*2.,flank.y),back,fore,far,.1)
			continue
		var root := hip+Vector2(side*2.,-flank.y)
		limb(root,lead,far)
		stroke(root+Vector2.UP,lead+Vector2.UP,"s" if far else "m")
		limb(lead,heel,far)
		stamp(lead,KNEE,1,1.4,false)
		stroke(lead+Vector2.UP,lead+Vector2.UP+Vector2.LEFT,"l" if not far else "m")
		var toe := heel+Vector2(fore.x*3.,2.+fore.y)
		stroke(heel,toe,"n",3)
		stroke(heel+Vector2.LEFT,toe,"t")
		pixel(heel+Vector2.LEFT,"m")

var modular := false
func dress(_j: Dictionary) -> void:
	pass

# Orthographic resting skeleton. Ground-plane movement is foreshortened
# independently of vertical elevation; feet and bend points remain rooted
# to the same player ground anchor rather than resizing the actor.
func rest_joints(clip:String,f:int,side:int)->Dictionary:
	var fore:=Vector2.from_angle(side*TAU/16.)
	var right:=Vector2(-fore.y,fore.x)
	var gf:=fore*Vector2(1.,.51)
	var gr:=right*Vector2(1.,.51)
	var flip:=1 if fore.x>=-.001 else -1
	var near:=1 if right.y>=0. else -1
	var sit:=clip!="Pray"
	var progress:=1.
	if clip=="SitDown": progress=smoothstep(0.,8.,float(f))
	elif clip=="StandUp": progress=1.-smoothstep(0.,8.,float(f))
	var hip_st:=Vector2(0,-16.)
	var torso_st:=Vector2(0,-25.)
	var neck_st:=torso_st+Vector2(0,-7)+fore*1.4
	var hip_end:=Vector2(0,-4.) if sit else Vector2(0,-3.9)-gf*2.3
	var torso_end:=hip_end+Vector2(0,-9.)+gf*(-2.2 if sit else 1.6)
	# A seated person's weight tilts slightly toward the bracing palm;
	# lowering that shoulder shortens the reach without floating the hand.
	if sit: torso_end+=Vector2(0,1.)-gr*1.2-gf*.5
	var neck_end:=torso_end+Vector2(0,-7.)+gf*(.7 if sit else 2.)+Vector2.DOWN*(0. if sit else 1.4)
	var hip:=hip_st.lerp(hip_end,progress)
	var torso:=torso_st.lerp(torso_end,progress)
	var neck:=neck_st.lerp(neck_end,progress)
	var offset:=Vector2(right.x*5.25-fore.x*1.95,right.y*1.55)
	var palm_center:=torso_end+gf*5.7+Vector2(0,-2.5)
	var stance:=Vector2(-flip*4.,right.y*1.2-fore.y*1.4)
	if side==12: stance=Vector2(3.2,.55)
	var legs:Dictionary={}
	var arms:Dictionary={}
	for k:int in [-1,1]:
		var root:=hip+right*k*2.2
		var foot_st:=Vector2(0,-2)+stance*k
		var knee_st:Vector2=(hip_st+right*k*2.2).lerp(foot_st,.5)+Vector2(fore.x*1.3,fore.y)
		var ankle_st:=foot_st+Vector2.UP
		var toe_st:=foot_st+Vector2(fore.x*3.,fore.y)
		var knee_end:Vector2
		var ankle_end:Vector2
		var toe_end:Vector2
		if not sit:
			# Kneel on both knees, heel and pointed toes tucked back.
			knee_end=gf*4.8+gr*k*4.1+Vector2(0,.1)
			ankle_end=-gf*5.2+gr*k*3.1+Vector2(0,-1.)
			toe_end=-gf*8.2+gr*k*3.1
		elif k==1:
			# Anatomical right leg: raised knee, planted foot ahead.
			knee_end=gf*5.7+gr*5.4+Vector2(0,-10.)
			ankle_end=gf*10.4+gr*7.1+Vector2(0,-1.)
			toe_end=gf*13.+gr*7.3+Vector2(0,.3)
		else:
			# Anatomical left leg is folded along the ground, toes
			# tucked toward the upright leg rather than both legs mirrored.
			knee_end=gf*3.8-gr*8.2+Vector2(0,-2.1)
			ankle_end=gf*8.5-gr*1.6+Vector2(0,-.8)
			toe_end=gf*10.3-gr*.5+Vector2(0,.1)
		legs[k]={"hip":root,"knee":knee_st.lerp(knee_end,progress),
			"ankle":ankle_st.lerp(ankle_end,progress),"toe":toe_st.lerp(toe_end,progress)}
		var shoulder:=torso+offset*k
		if sit and k==-1: shoulder+=Vector2.DOWN*1.5*progress
		var wrist_st:=torso_st+offset*k+Vector2(0,9.)+gr*k*2.
		var elbow_st:Vector2=(torso_st+offset*k).lerp(wrist_st,.54)+gr*k*.8
		var elbow_end:Vector2
		var wrist_end:Vector2
		if not sit:
			wrist_end=palm_center+gr*k*.75+Vector2(0,1.3)
			elbow_end=torso_end+gr*k*4.6+gf*2.+Vector2(0,5.1)
		elif k==1:
			wrist_end=knee_end+Vector2(0,-1.3)+gf*.35
			elbow_end=torso_end+gr*4.4+gf*2.7+Vector2(0,5.2)
		else:
			wrist_end=-gf*3.8-gr*5.8+Vector2(0,.15)
			var shoulder_end:=torso_end-offset+Vector2.DOWN*1.5
			# Nearly straight compression-loaded arm, split into two
			# comparable bone lengths. No long kinked forearm.
			var axis:=shoulder_end.direction_to(wrist_end)
			elbow_end=shoulder_end.lerp(wrist_end,.51)+axis.orthogonal()*.28
		arms[k]={"shoulder":shoulder,"elbow":elbow_st.lerp(elbow_end,progress),
			"wrist":wrist_st.lerp(wrist_end,progress)}
	return {"clip":clip,"frame":f,"side":side,"fore":fore,"right":right,"flip":flip,"near":near,
		"hip":hip,"torso":torso,"neck":neck,"hand":arms[1].shoulder,"off":arms[-1].shoulder,
		"grip":arms[1].wrist,"shield":arms[-1].wrist,"rest_hand":arms[1].wrist,"blade":Vector2.ZERO,
		"guard":false,"jump":false,"walk":false,"cut":false,"gait":0.,
		"stance":stance,"crouch":progress,"fallen":0.,"front":false,"shield_front":false,
		"rest":true,"rest_t":progress,"seated":sit,"ground_fore":gf,"rest_arms":arms,"rest_legs":legs,
		"palms":palm_center}

# Eight authored death keyframes. This one-shot clock is shared by the
# actor and detached Test area; the held final pose never loops.
const FALL_BEATS:=[0.,.14,.36,.63,.79,1.07,1.29,1.56]
const FALL_DURATION:=1.80

static func fall_frame(elapsed:float)->int:
	var frame:=0
	for i:int in range(1,FALL_BEATS.size()):
		if elapsed>=FALL_BEATS[i]:frame=i
	return frame

# A planted knee drop, chest clutch, two short contractions and a forward
# collapse. Joints are projected in the same eight-heading native space as
# prayer, rather than turning a standing sprite ninety degrees.
func fall_joints(f:int,side:int,shorter:=false,stooped:=false)->Dictionary:
	f=clampi(f,0,7)
	var upright:=rest_joints("SitDown",0,side)
	var kneeling:=rest_joints("Pray",0,side)
	var fore:Vector2=upright.fore
	var right:Vector2=upright.right
	var gf:=fore*Vector2(1.,.51)
	var gr:=right*Vector2(1.,.51)
	var k:float=[0.,.57,1.,1.,1.,1.,1.,1.][f]
	var bend:float=[0.,0.,0.,0.,0.,.35,.76,1.][f]
	# At the two knee-level contractions the pelvis stays planted; only
	# the breathing cage, bowed head and tightened elbows move.
	var recoil:float=[-1.6,1.0,1.6,.2,2.1,1.7,1.7,1.7][f]
	var dip:float=[.1,.5,1.0,-.8,1.9,1.6,1.5,1.5][f]
	var j:=upright.duplicate(true)
	j.clip="Fall";j.frame=f;j.gesture=true;j.death=true;j.rest_t=k;j.seated=false
	var short_lift:=Vector2.DOWN*4.*(1.-k) if shorter else Vector2.ZERO
	var hip:Vector2=Vector2(upright.hip).lerp(kneeling.hip,k)+short_lift
	var torso:Vector2=Vector2(upright.torso).lerp(kneeling.torso,k)+short_lift+gf*recoil+Vector2.DOWN*dip
	var neck:Vector2=Vector2(upright.neck).lerp(kneeling.neck,k)+short_lift+gf*(recoil*1.35)+Vector2.DOWN*(dip*1.5)
	if stooped:
		torso+=gf*2.7
		neck+=gf*4.6+Vector2.DOWN*1.1
	j.hip=hip;j.torso=torso;j.neck=neck
	var fall_axis:=fore.rotated(.38)
	var df:=fall_axis*Vector2(1.,.51)
	var dr:=fall_axis.orthogonal()*Vector2(1.,.51)
	var dst_hip:=hip.lerp(df*3.5+Vector2.UP*3.2,bend)
	var dst_torso:=torso.lerp(dst_hip+df*9.2+Vector2.UP*.8,bend)
	var dst_neck:=neck.lerp(dst_hip+df*16.1+Vector2.UP*.2,bend)
	if shorter:dst_neck=neck.lerp(dst_hip+df*14.6+Vector2.UP*.2,bend)
	# Wrist of the right arm presses across the sternum; the other hand
	# steadies the abdomen. During impact the free forearm opens and the
	# near hand ends beside the shoulder, not under its neck.
	var arms:Dictionary={}
	for arm:int in [-1,1]:
		var shoulder:=torso+Vector2(right.x*(3.85 if shorter else 5.25)-fore.x*(1.35 if shorter else 1.95),right.y*(1.18 if shorter else 1.55))*arm
		var clutch:=torso+gf*(3.4 if arm==1 else 2.8)+gr*(-.45 if arm==1 else -1.6)+Vector2.DOWN*(1. if arm==1 else 5.1)
		var elbow:=shoulder+gr*arm*(1.8 if shorter else 2.1)+gf*1.7+Vector2.DOWN*(4.7 if arm==1 else 5.7)
		var impact_shoulder:=dst_torso+dr*arm*(3.5 if shorter else 4.8)
		var impact_elbow:=dst_torso+dr*arm*(6.1 if shorter else 7.)+df*(1.5 if arm==1 else -2.0)+Vector2.DOWN*1.8
		var impact_wrist:=dst_torso+dr*arm*(4.1 if arm==1 else 7.5)+df*(6.5 if arm==1 else -6.)+Vector2.DOWN*2.2
		arms[arm]={"shoulder":shoulder.lerp(impact_shoulder,bend),"elbow":elbow.lerp(impact_elbow,bend),"wrist":clutch.lerp(impact_wrist,bend)}
		var stand:Dictionary=upright.rest_legs[arm]
		var kneel:Dictionary=kneeling.rest_legs[arm]
		# The shins slide away as the hips move forward. The weight
		# settles on the thighs/side instead of retaining a praying pose.
		var leg_hip:=hip+gr*arm*2.3
		var knee:=Vector2(stand.knee).lerp(kneel.knee,k)+short_lift*(1.-k)*.5
		var ankle:=Vector2(stand.ankle).lerp(kneel.ankle,k)
		var toe:=Vector2(stand.toe).lerp(kneel.toe,k)
		knee=knee.lerp(dst_hip-df*(7.1 if shorter else 8.6)+dr*arm*2.9+Vector2.DOWN*.8,bend)
		ankle=ankle.lerp(dst_hip-df*(12.6 if shorter else 15.)+dr*arm*3.4+Vector2.DOWN*1.5,bend)
		toe=toe.lerp(dst_hip-df*(15.6 if shorter else 18.)+dr*arm*3.6+Vector2.DOWN*2.0,bend)
		j.rest_legs[arm]={"hip":leg_hip+dst_hip-hip,"knee":knee,"ankle":ankle,"toe":toe}
	j.rest_arms=arms
	j.hand=arms[1].shoulder;j.off=arms[-1].shoulder
	j.grip=arms[1].wrist;j.shield=arms[-1].wrist
	j.palms=torso+gf*3.2+Vector2(0,3.)
	j.crouch=k
	if bend>0.:
		j.bow={"bend":bend,"death":true,"hip":hip,"dst_hip":dst_hip,"torso":torso,"dst_torso":dst_torso,"neck":neck,"dst_neck":dst_neck,"fore":fore,"fall_axis":fall_axis,"arms":arms}
	return j

func pose(clip: String,f: int,side: int) -> void:
	var jump := clip=="Jump" or clip.begins_with("Air")
	clip=clip.trim_prefix("Air")
	var fore := Vector2.from_angle(side*TAU/16.)
	var right := Vector2(-fore.y,fore.x)
	var flip := 1 if fore.x>=-.001 else -1
	var brace:=smoothstep(0.,4.,float(f)) if clip in GROUND_CLIPS else 0.
	var guard := clip=="Guard" or clip=="JumpBraceGuard"
	var walk := clip=="Walk"
	var cut := clip in Blade.CLIPS or clip=="Jab"
	var gait := sin(f*TAU/8.) if walk or (guard and not clip in GROUND_CLIPS) else 0.
	var fallen := smoothstep(0.,7.,f) if clip=="Fall" else 0.
	if clip=="Fall":
		fore = fore.lerp(Vector2(flip,0.),fallen).normalized()
	var wind := smoothstep(0.,3.,f)*(1.-smoothstep(3.,6.,f)) if cut else 0.
	var reach := smoothstep(3.,6.,f)*(1.-smoothstep(9.,13.,f)) if cut else 0.
	var t := clampf((f-3.)/6.,0.,1.)
	var crouch := (.65 if guard else 0.)+reach*.86+brace*.9
	var rise := 3.*crouch+absf(gait)*.85+fallen*12.
	# The rear head sits at a fractional y offset; the ordinary .85-pixel
	# rise never crosses a native pixel boundary there. A small additional
	# whole-body rise makes the walking bob visible without detaching the head.
	if modular and walk and side==12: rise+=absf(gait)*.7
	var weight := -wind*1.6+reach*(4. if clip=="Jab" else 2.)+brace*.65
	var hip := Vector2(0,-16.+rise)+fore*weight*.46
	var torso := hip+Vector2(0,-9.)+fore*(weight+(.9 if guard else 0.)-fallen*12.)
	var breath := 1. if clip=="Idle" and f==2 else 0.
	var neck := torso+Vector2(0,-7.+breath)+fore*(1.4-fallen*7.)
	var planted_crouch:=crouch-brace*.9
	var stance := Vector2(-flip*(4.+planted_crouch*1.6+reach),right.y*1.2-fore.y*1.4)
	# Looking north, keep each foot on its own side of the hip.
	if side==12:
		stance=Vector2(3.2+planted_crouch,.55)
	if cut:
		var twist := sin(PI*t)*reach
		var swing_type := Blade.CLIPS.find(clip)
		var drop := (t if swing_type>=4 else 1.-t)*maxf(wind,reach)
		if swing_type>=2:
			torso+=right*(1. if swing_type%2==0 else -1.)*(t-.5)*reach*4.
			hip.y+=drop*1.8
			torso.y+=drop*3.-1.
			neck.y+=drop*3.-1.
			neck+=fore*(drop+twist*1.5)
		elif clip=="Jab":
			neck+=fore*reach*2.5
			stance.x-=flip*reach*2.
			torso+=fore*reach
		else:
			var arc := 1. if clip=="Across" else -1.
			torso+=right*arc*(t-.5)*reach*4.
			neck+=fore*twist*2.
			stance.x-=flip*twist
	var near := 1 if right.y>=0. else -1
	# Project the anatomical right shoulder. A slight torso twist brings
	# the shield forward in profile without swapping hands on diagonals.
	var arm_offset := Vector2(right.x*5.25-fore.x*1.95,right.y*1.55)
	var hand := torso+arm_offset+fore*reach*3.
	if clip=="Jab":
		hand+=fore*reach*1.5
	var off := torso-arm_offset
	var grip := hand+Vector2(right.x*1.7,9.+breath)+fore*(1.4+gait*1.35)
	var shield := off+Vector2(-right.x,7.+breath)+fore*3.4
	if guard:
		shield=torso+fore*8.+Vector2(-right.x*3.5,3.)
		grip-=fore*2.
	# Hold the point outside the right knee. Rear views carry the point
	# farther into the scene instead of crossing the gap between the boots.
	var rear := fore.y<-.3
	# Project a forward blade inclined 45 degrees down. The ground
	# component follows the facing, the vertical drop projects downscreen.
	grip+=Vector2(right.x*2.4,-1.7+fore.y*1.1)
	if not guard:
		shield.x-=right.x*1.7
	var blade := (fore*Vector2(1.,.51)+Vector2(0.,.86))*(26./sqrt(2.))
	if side==12:
		# Open the foreshortened blade out from the right gauntlet.
		blade=Vector2(10.,7.5)
	if cut:
		var v := path(clip,t,fore)
		var action := smoothstep(0.,3.,f)*(1.-smoothstep(9.,13.,f))
		var aim := stroke_grip(clip,v,fore)
		if clip=="Jab":
			aim=torso+fore*lerpf(-3.,11.,smoothstep(.0,.45,t))
		grip=grip.lerp(aim,action)
		if modular and absf(fore.x)>.99 and clip in ["Rise","RiseReverse"]:
			# Recover around the face instead of folding through it.
			grip+=fore*5.*sin(PI*action)
		blade=blade.lerp(v*(32. if clip=="Jab" else 26.),action)
		shield-=fore*2.*action
		if f>=4 and not modular:
			flourish(clip,(f-3.)/6.,Vector2(0,-18.),fore)
	if modular:
		# The far arm carries the shield ahead of the ribs in profile.
		# Turn the shield across the chest when guarding. The rear
		# views show its inside, with the torso occluding the far half.
		if rear:
			var carry:=Vector2(-6.,3.5+breath)
			var block:=Vector2(-2.,-2.)
			if fore.x<-.5:
				carry=Vector2(-5.,3.+breath)
				block=Vector2(-4.,-1.)
			elif fore.x>.5:
				carry=Vector2(-3.,3.+breath)
				block=Vector2(2.,-1.)
			shield=torso+(block if guard else carry)
		elif fore.x<-.6 and fore.y>.3:
			shield.x=torso.x+(-4. if guard else -3.)
		elif fore.x>.99:
			shield.x=torso.x+(10. if guard else 8.5)
		elif fore.x>.6:
			shield.x=maxf(shield.x,torso.x+9.)
	if fallen>.0:
		grip=grip.lerp(Vector2(0,-4),fallen)
		blade=blade.lerp(Vector2(flip*17.,1.),fallen)
		shield.y=lerpf(shield.y,-6.,fallen)
		neck.y=lerpf(neck.y,-5.,fallen)
		torso.y=lerpf(torso.y,-5.,fallen)
	var sword_front := right.y>.3 or (not rear and right.y>-.2)
	if cut and f>=3 and f<=10:
		sword_front=path(clip,t,fore).y>.05
	var shield_front := (-right.y+fore.y*(1.5 if guard else .65)>.1) and (modular or not cut)
	var over_boot:=fore.x<-.2 and fore.y>.2
	if modular:
		dress({"clip":clip,"frame":f,"side":side,"fore":fore,"right":right,"flip":flip,"near":near,
			"hip":hip,"torso":torso,"neck":neck,"hand":hand,"off":off,"grip":grip,"shield":shield,
			"rest_hand":Vector2(0,-25)+arm_offset,
			"blade":blade,"guard":guard,"jump":jump,"walk":walk,"cut":cut,"gait":gait,
			"stance":stance,"crouch":crouch,"fallen":fallen,"front":sword_front,"shield_front":shield_front})
		return
	if not sword_front and not over_boot:
		sword(hand,grip,blade,true)
	if jump:
		air_legs(Vector2(0,-16.),fore,right)
	else:
		var travel := fore*gait*(5.2 if walk else 2.4)
		if side==12:
			travel*=.62
		for s in [-near,near]:
			var toe: Vector2 = Vector2(0,-2)+s*(stance+travel)
			if walk or (guard and not clip in GROUND_CLIPS):
				toe+=Vector2.UP*maxf(0.,s*cos(f*TAU/8.))*(3. if walk else 1.5)
			leg(hip+right*s*2.2,toe+fore*fallen*6.,fore,s!=near,crouch)
	if over_boot and not sword_front:
		sword(hand,grip,blade,true)
	# Southeast poses keep the far shoulder behind the shield rim.
	var shoulder_behind := side in [1,2,3] and not shield_front
	if not shield_front:
		buckler(off,shield,fore,guard,fore.y<-.1,shoulder_behind)
	stamp(torso+Vector2(0,4.),PLATE,flip,.95)
	stroke(torso+Vector2(0,-2),neck,"n",4)
	for s in [-near,near]:
		if s==-1 and shoulder_behind: continue
		stamp(hand if s==1 else off,PAULDRON,flip,1.,s!=near)
	if sword_front:
		sword(hand+Vector2.DOWN*2.,grip,blade,false)
		stamp(hand,PAULDRON,flip)
	var helm := HELM
	if fore.y<-.5:
		helm=BACK
	elif absf(fore.x)>.95:
		helm=PROFILE
	elif absf(fore.x)>.2:
		helm=QUARTER
	stamp(neck,helm,flip)
	if shield_front:
		buckler(off,shield,fore,guard,false)
