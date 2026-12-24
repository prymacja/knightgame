extends RefCounted

# Distinct recovered monsters. All distances are native world units;
# the shared arena locomotion, physical guard, armor and hit-stun rules
# remain the same for every enemy.
const PROFILES := {
	"skeleton":{"label":"Skeleton Warrior","radius":11.,"hp":3.25,"speed":55.,"stride":4.1,"alignment":.66,"wind":.62,"recover":.55,"cooldown":1.25,"trigger":58.,"contact":48.,"attack_step":75.,"contact_phase":.5,"damage":16.,"gold":5,"guard":.52,"reanimate":1.4},
	"bandit":{"label":"Bandit","radius":11.,"hp":100.,"speed":72.,"damage":12.,"gold":3},
	"drake":{"label":"Drake","radius":20.,"hp":8.,"speed":56.,"stride":3.1,"alignment":.72,"wind":.62,"recover":.64,"cooldown":1.46,"trigger":82.,"contact":70.,"attack_step":96.,"contact_phase":.552,"damage":26.,"gold":13},
	"small_demon":{"label":"Small Demon","radius":10.,"hp":2.5,"speed":83.,"stride":5.5,"alignment":.78,"wind":.28,"recover":.36,"cooldown":.82,"trigger":47.0,"contact":35.0,"attack_step":118.,"contact_phase":.5,"damage":12.,"gold":4},
	# New native wildlife and bestiary creatures. Contact phase matches the
	# authored forward bite/gore/swipe frame; all distances are world units.
	"wolf":{"label":"Wolf (Grey)","radius":13.,"hp":3.1,"speed":91.,"stride":6.8,"alignment":.57,"wind":.37,"recover":.43,"cooldown":1.02,"trigger":58.,"contact":52.,"attack_step":86.,"contact_phase":.55,"damage":14.,"gold":0,"gore":.90},
	"dog":{"label":"Dog (Grey)","radius":10.,"hp":2.2,"speed":84.,"stride":6.9,"alignment":.60,"wind":.32,"recover":.35,"cooldown":.87,"trigger":46.,"contact":38.,"attack_step":88.,"contact_phase":.55,"damage":9.,"gold":0,"gore":.65},
	"giant_snake":{"label":"Giant Snake","radius":12.,"hp":3.6,"speed":61.,"stride":4.8,"alignment":.65,"wind":.61,"recover":.54,"cooldown":1.21,"trigger":60.,"contact":54.,"attack_step":45.,"contact_phase":.5,"damage":17.,"gold":0,"gore":.86},
	"two_legged_snake":{"label":"Two-Legged Snake","radius":13.,"hp":4.1,"speed":64.,"stride":5.0,"alignment":.64,"wind":.60,"recover":.56,"cooldown":1.23,"trigger":62.,"contact":55.,"attack_step":50.,"contact_phase":.5,"damage":19.,"gold":0,"gore":.94},
	"winged_snake":{"label":"Winged Snake","radius":14.,"hp":4.4,"speed":64.,"stride":5.0,"alignment":.64,"wind":.68,"recover":.61,"cooldown":1.34,"trigger":65.,"contact":57.,"attack_step":50.,"contact_phase":.5,"damage":20.,"gold":0,"gore":1.},
	"bear":{"label":"Bear","radius":22.,"hp":8.5,"speed":54.,"stride":3.9,"alignment":.49,"wind":.70,"recover":.67,"cooldown":1.60,"trigger":80.,"contact":65.,"attack_step":57.,"contact_phase":.5,"damage":28.,"gold":0,"gore":1.55},
	"boar":{"label":"Boar","radius":17.,"hp":5.5,"speed":78.,"stride":5.8,"alignment":.69,"wind":.52,"recover":.59,"cooldown":1.28,"trigger":72.,"contact":62.,"attack_step":130.,"contact_phase":.5,"damage":22.,"gold":0,"gore":1.15},
	"giant_rat":{"label":"Giant Rat","radius":10.,"hp":2.4,"speed":98.,"stride":7.6,"alignment":.58,"wind":.30,"recover":.34,"cooldown":.82,"trigger":44.,"contact":37.,"attack_step":94.,"contact_phase":.5,"damage":10.,"gold":0,"gore":.65},
	"giant_toad":{"label":"Giant Toad","radius":11.,"hp":3.3,"speed":65.,"stride":5.5,"alignment":.60,"wind":.43,"recover":.51,"cooldown":1.06,"trigger":48.,"contact":42.,"attack_step":90.,"contact_phase":.5,"damage":12.,"gold":0,"gore":.75,"hop":true},
	"bat_swarm":{"label":"Swarm of Bats","radius":12.,"hp":2.3,"speed":94.,"stride":9.,"alignment":.0,"wind":.48,"recover":.36,"cooldown":.48,"trigger":34.,"contact":32.,"attack_step":0.,"contact_phase":.5,"damage":3.,"gold":0,"gore":.42},
}

const LEGACY_IDS:=["penitent","cantor","dragon","drake","small_demon","skeleton","bandit"]
const NEW_IDS:=["wolf","wolf_brown","wolf_black","wolf_white","dog","dog_brown","dog_black","dog_white","dog_blond","giant_snake","two_legged_snake","winged_snake","bear","boar","giant_rat","bat_swarm","giant_toad"]
const VARIANTS:={
	"wolf_brown":["wolf","Wolf (Brown)"],"wolf_black":["wolf","Wolf (Black)"],"wolf_white":["wolf","Wolf (White)"],
	"dog_brown":["dog","Dog (Brown)"],"dog_black":["dog","Dog (Black)"],"dog_white":["dog","Dog (White)"],"dog_blond":["dog","Dog (Blond)"],
}
const LEGACY_LABELS:={"penitent":"Leaping Demon","cantor":"Sorcerer Demon","dragon":"Amphisbaena"}

static func family(id:String)->String:
	return str(VARIANTS[id][0]) if VARIANTS.has(id) else id

static func profile(id:String)->Dictionary:
	return PROFILES.get(family(id),{})

static func label(id:String)->String:
	if VARIANTS.has(id):return VARIANTS[id][1]
	return str(PROFILES.get(id,{}).get("label",LEGACY_LABELS.get(id,id.capitalize())))

static func known(id:String)->bool:
	return PROFILES.has(id) or VARIANTS.has(id)

static func new_creature(id:String)->bool:return id in NEW_IDS

# Giant toad gait: frame 0 planted, 1 crouch, 2 takeoff, 3-5
# airborne, 6 landing and 7 rest. Horizontal motion peaks in flight;
# normalizing the half-sine preserves the mean ground movement speed.
static func hop_landing_pending(phase:float)->bool:
	var gait:=fposmod(phase,1.)
	return gait>.22 and gait<.94

static func hop_drive(phase:float)->float:
	return maxf(0.,sin(PI*clampf((fposmod(phase,1.)-.22)/.58,0.,1.))*PI/(2.*.58))

static func atlas_available(id:String)->bool:
	var path:="res://art/%s_turn"%id
	return ResourceLoader.exists(path+".png") and ResourceLoader.exists(path+"_spec.png") and ResourceLoader.exists(path+".tres")

static func spawn_ids()->Array:
	var ids:=LEGACY_IDS.duplicate()
	for id:String in NEW_IDS:
		if atlas_available(id):ids.append(id)
	return ids

static func clearance(id:String)->float:
	match id:
		"drake": return 28.
		"small_demon": return 15.
		"bandit": return 18.
		"dragon": return 26.
	if new_creature(id):return float(profile(id).radius)+8.
	return 18.
