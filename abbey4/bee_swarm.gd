extends RefCounted
## A finite-lived nuisance released by a broken hive, not a sword target.
## Persist the two gameplay quantities independently of ordinary actor HP:
## time available to pursue and the number of eligible sting opportunities.
const Burn=preload("res://burn_status.gd")
const Poison=preload("res://poison_status.gd")
const LIFETIME:=8.
const STINGS:=3
const FADE_SECONDS:=2.4
const LOOP_SECONDS:=1.6
const DISPERSE:="disperse"

static func untouchable(d)->bool:
	return d.creature=="bee_swarm"

static func dispersing(d)->bool:
	return untouchable(d) and d.mode==DISPERSE

# Earlier saves can contain the shared wounded-animal tactic. Bees now
# always use a finite sting/lifetime budget and committed fade; old state
# must neither steer them away prematurely nor accelerate their stings.
static func normalize_tactics(d)->void:
	if not untouchable(d) or d.tactic not in ["flee","enraged"]:return
	d.tactic=""
	d.tactic_goal=Vector2.INF
	d.tactic_rethink=0.
	d.repath=0.
	d.flee_failures=0
	d.flee_last=Vector2.INF
	d.flee_last_hp=-1.

static func opacity(d)->float:
	if not dispersing(d):return 1.
	return smoothstep(0.,FADE_SECONDS,d.timer)

static func begin(d,target:Vector2)->void:
	if d.mode=="dead":return
	# The old environmental fire/poison path can also end a cloud. Its
	# retained positive sentinel merely lets the fade finish and the
	# ordinary active-floor ledger keep it until that point.
	d.hp=maxf(d.hp,.001)
	if dispersing(d):return
	d.mode=DISPERSE
	d.timer=FADE_SECONDS
	d.bee_lifetime=0.
	d.hit_stun=0.
	d.hurt=0.
	d.velocity=Vector2.ZERO
	d.strike=target.direction_to(d.pos)
	if d.strike.length_squared()<.01:d.strike=Vector2.from_angle(d.stride)
	d.ally_target=null
	Burn.clear(d);Poison.clear(d)

static func spend_sting(d,target:Vector2)->void:
	if not untouchable(d) or dispersing(d):return
	d.bee_stings=maxi(0,d.bee_stings-1)
	if d.bee_stings==0:begin(d,target)

# The normal enemy clock has already decreased `timer` this tick.
# Retain the actual native flying loop and slowly drift out of reach;
# neither a falling/dead bee heap nor rescaled sprites is introduced.
static func advance_fade(d,dt:float)->Vector2:
	if d.timer<=0.:
		d.hp=0.
		d.mode="dead"
		d.velocity=Vector2.ZERO
		return Vector2.ZERO
	d.stride+=dt*TAU/(1.5*LOOP_SECONDS)
	return d.strike*lerpf(12.,36.,opacity(d))
