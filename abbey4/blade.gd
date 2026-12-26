extends RefCounted

# A sweep always covers this sector. Only travel order and elevation change.
const REACH := 73.
const STAB_REACH := 124.
const HALF_ANGLE := 1.51
const CLIPS := ["Across","Reverse","Rise","RiseReverse","FallCut","FallReverse"]
const THRUST := 6

# Durations are seconds at attack_speed=1, before the shared configured
# full-extension pose hold. Ordinary sword/torch/mace windup adds .09s for the expanded double-tap; their actual release stays identical.
const SPEAR_THRUST_SECONDS := .60
const SPEAR_SWEEP_SECONDS := .56
const MACE_SWING_SECONDS := .545
const MACE_CHARGE_SECONDS := 1.12
const SPEAR_THRUST_DAMAGE := 2.2
const SPEAR_SWEEP_DAMAGE := .7
const MACE_DAMAGE := 1.4
const MACE_CHARGE_DAMAGE := MACE_DAMAGE * 3.
# Deliberate foot-thrust and sweep restraint: four percent of old force.
const SPEAR_THRUST_PUSH := 16.
const SPEAR_SWEEP_PUSH := 13.2
# The separate horse charge and halberd retain their proven impact.
const HALBERD_THRUST_PUSH := 400.
const MOUNTED_POLEARM_PUSH := 400.
const MACE_PUSH := 240.
const MACE_CHARGE_PUSH := 420.
const SPEAR_COST := 8.5
const MACE_NORMAL_COST := 5.
const MACE_CHARGE_COST := 10.
# Halberd's head uses the authored sword body damage for a sweep; the
# thrust retains spear damage. Axe trades impact for multi-target cuts.
const HALBERD_SWEEP_COST := 9.5
const HALBERD_THRUST_COST := 10.5
const AXE_DAMAGE := .95
const AXE_CHARGE_DAMAGE := 2.8
const AXE_PUSH := 190.
const AXE_CHARGE_PUSH := 300.

static func recoils(weapon:String) -> bool:
	return weapon in ["mace","torch"]

static func charged_weapon(weapon:String) -> bool:
	return weapon in ["mace","battle_axe"]

static func smashes(weapon:String) -> bool:
	return weapon in ["mace","halberd","battle_axe"]

static func attack_cost(weapon:String,alternate:bool) -> float:
	match weapon:
		"spear": return SPEAR_COST
		"mace","battle_axe": return MACE_CHARGE_COST if alternate else MACE_NORMAL_COST
		"halberd": return HALBERD_THRUST_COST if alternate else HALBERD_SWEEP_COST
	return 7.5 if alternate else 5.

static func attack_duration(weapon:String,alternate:bool) -> float:
	match weapon:
		"spear": return SPEAR_SWEEP_SECONDS if alternate else SPEAR_THRUST_SECONDS
		"mace","battle_axe": return MACE_CHARGE_SECONDS if alternate else MACE_SWING_SECONDS
		"halberd": return SPEAR_THRUST_SECONDS if alternate else SPEAR_SWEEP_SECONDS
	return .37 if alternate else .585

static func attack_cut(weapon:String,alternate:bool,slash:int) -> int:
	match weapon:
		"spear": return slash if alternate else THRUST
		"mace","battle_axe": return CLIPS.find("FallCut") if alternate else slash
		"halberd": return THRUST if alternate else slash
	return THRUST if alternate else slash

static func release_time(weapon:String) -> float:
	# Shorter release on the mace still keeps a full 0.30s double-tap
	# windup; a charged downstrike spends its extra time preparing.
	return .245 if charged_weapon(weapon) else .285

static func marker_reach(weapon:String) -> float:
	match weapon:
		"spear": return 116.
		"mace": return 50.3
		"battle_axe": return 51.2
		"halberd": return 116.
	return REACH

static func azimuth(cut:int, t:float) -> float:
	return lerpf(-HALF_ANGLE,HALF_ANGLE,t)*(1. if cut%2==0 else -1.)

static func lift(cut:int, t:float) -> float:
	if cut<2 or cut==THRUST:
		return 0.
	return (2.*t-1.)*(1. if cut<4 else -1.)

static func projected(cut:int, t:float, fore:Vector2) -> Vector2:
	# The weapon passes above or below the horizontal plane by five art pixels.
	return fore.rotated(azimuth(cut,t))+Vector2.UP*(lift(cut,t)*10./REACH)
