extends RefCounted

# Distinct recovered monsters. All distances are native world units;
# the shared arena locomotion, physical guard, armor and hit-stun rules
# remain the same for every enemy.
const PROFILES := {
	"skeleton":{"label":"Skeleton Warrior","radius":11.,"hp":3.25,"speed":55.,"stride":4.1,"alignment":.66,"wind":.62,"recover":.55,"cooldown":1.25,"trigger":58.,"contact":48.,"attack_step":75.,"contact_phase":.5,"damage":16.,"gold":5,"guard":.52,"reanimate":1.4},
	"bandit":{"label":"Bandit","radius":11.,"hp":100.,"speed":72.,"damage":12.,"gold":3},
	"drake":{"label":"Drake","radius":20.,"hp":8.,"speed":56.,"stride":3.1,"alignment":.72,"wind":.62,"recover":.64,"cooldown":1.46,"trigger":82.,"contact":70.,"attack_step":96.,"contact_phase":.552,"damage":26.,"gold":13},
	"small_demon":{"label":"Small Demon","radius":10.,"hp":2.5,"speed":83.,"stride":5.5,"alignment":.78,"wind":.28,"recover":.36,"cooldown":.82,"trigger":47.0,"contact":35.0,"attack_step":118.,"contact_phase":.5,"damage":12.,"gold":4},
}

static func profile(id:String)->Dictionary:
	return PROFILES.get(id,{})

static func known(id:String)->bool:
	return PROFILES.has(id)

static func clearance(id:String)->float:
	match id:
		"drake": return 28.
		"small_demon": return 15.
		"bandit": return 18.
		"dragon": return 26.
	return 18.
