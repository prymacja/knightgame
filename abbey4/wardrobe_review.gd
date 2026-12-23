extends "res://wardrobe.gd"
# Optional native comparison rig. The production Wardrobe class, cache and
# all silhouettes/contact/crest projection remain the default. This is a
# separate instance so comparing styles cannot alias cached authored cells.
const RAMP:="nstmplh"
# Rear plate preserves the original stamp outline and belt; the spine
# seam and broad shoulder plates replace the frontal breastplate emboss.
const REAR_PLATE:=[
	"...stss...",
	"..tsnts...",
	".snstmtss.",
	"nstmpttssn",
	"sttmplmtsn",
	"ntmptmttsn",
	".tmpmttsn.",
	".stmptssn.",
	".nmtstnnn.",
	".nsstnnn..",
	"..nbrrob..",
	".mtstssnn.",
	".mmtstnnn.",
	"pmtssnsnnn",
	"mmttsnknnn",
	"ttsnnnknnn",
	"ssn.nk.nns",
	"n...n...nn"]
# The profile has a narrow raised front panel and a receding rear panel,
# without cutting away the outer silhouette or exposing skin.
const PROFILE_PLATE:=[
	"...stss...",
	"..tsnnts..",
	".snstttsn.",
	"nsttmpttsn",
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

var cached_reflection:=false

func render(clip:String,frame:int,heading:int,clock:float=0.,aim:=Vector2.ZERO,settle:=1.,build_charge_wake:=true)->bool:
	# Hand switching changes the native lighting convention of cached parts.
	# Flush only on handedness change; ordinary turns reuse canonical frames.
	var resting:=clip in REST_CLIPS and clip!="AtEase"
	var reflected:bool=not resting and (look.right_arm in SHIELDS or (look.left_arm in WEAPONS and look.right_arm not in WEAPONS) or (look.left_arm=="torch" and look.right_arm not in WEAPONS))
	if reflected!=cached_reflection:
		sheets.clear()
		cached_reflection=reflected
	return super(clip,frame,heading,clock,aim,settle,build_charge_wake)

func stamp(p:Vector2,rows:Array,flip:=1,width:=1.,shade:=false)->void:
	# Leave pose-specific planted artwork, heraldry, grip, visor apertures,
	# fine shield lips, wood and non-metal stamps exactly as authored.
	if j.get("clip","")=="AtEase" or rows not in [HELM,PROFILE,QUARTER,BACK,PLATE,PAULDRON,KNEE]:
		super(p,rows,flip,width,shade)
		return
	var source:=rows
	if rows==PLATE:
		if j.fore.y<-.3: source=REAR_PLATE
		elif absf(j.fore.x)>.95: source=PROFILE_PLATE
	# Anatomical shape turns with the rig; illumination does not. Repaint
	# native palette steps in local projected coordinates before composing,
	# preserving material tags, transparent cells and cavity/surcoat inks.
	var h:int=source.size()
	var w:int=source[0].length()
	var target:=roundi(w*width)
	for y in h:
		for x in target:
			var index:=floori((x+.5)*w/target)
			var original:String=rows[y][index]
			if original==".": continue
			var code:String=source[y][index]
			if code==".": code=original
			if code==".": continue
			var screen_x:=float(x+.5)/target
			if flip<0: screen_x=1.-screen_x
			if mirror: screen_x=1.-screen_x
			# Retain material edges and hard recessed apertures as drawn,
			# but derive highlight ridges from screen-space left.
			var rank:=RAMP.find(code)
			if rank>=1:
				var upper:=1.-float(y)/maxf(1.,h-1.)
				var old_left:=float(x+.5)/target
				# Correct the authored left-side ramp for mirrored panels;
				# a stronger upper shoulder glint provides curved volume.
				var direction:=roundi((old_left-screen_x)*2.8)
				var ridge:=1 if screen_x<.40 and upper>.48 and rank>=2 else 0
				var recess:=-1 if screen_x>.72 and upper<.62 and rank>=2 else 0
				rank=clampi(rank+direction+ridge+recess,1,6)
				code=RAMP[rank]
			if shade:
				code={"h":"p","l":"m","p":"t","m":"s","t":"n","g":"o","w":"m"}.get(code,code)
			var point:=p+Vector2((x-target/2)*flip,y-h/2)
			pixel(point,code)
			if not fabric:
				if shade: original={"h":"p","l":"m","p":"t","m":"s","t":"n","g":"o","w":"m"}.get(original,original)
				surface.set_pixelv(origin+Vector2i(point.round()),metal[original])

func limb(a:Vector2,b:Vector2,far:bool)->void:
	if j.get("clip","")=="AtEase":
		super(a,b,far)
		return
	# Full left/right stroke footprint remains unchanged. Place the metal
	# ridge (or dyed sleeve's brighter fabric thread) on screen left.
	var lit:=Vector2.RIGHT if mirror else Vector2.LEFT
	var dark:=-lit
	stroke(a,b,"n",3)
	stroke(a+dark,b+dark,"s" if far else "n")
	stroke(a,b,"s" if far else "t")
	stroke(a+lit,b+lit,"t" if far else "m")
	stroke(a+lit,a.lerp(b,.43)+lit,"m" if far else "p")
	pixel(a.lerp(b,.64)+lit,"s")
