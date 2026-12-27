extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Arms=preload("res://heraldry.gd")
var failures:=0

func check(ok:bool, words:String)->void:
	print("PASS " if ok else "FAIL ",words)
	if not ok: failures+=1

func basic_appearance(look:Dictionary)->bool:
	if look.get("skin",-1) not in [0,1,2]: return false
	if not look.get("hair") is bool or not look.get("beard") is bool: return false
	for field in Rig.BASIC_SWATCHES:
		# The randomizer intentionally leaves its optional unworn cloak and
		# cape at their exact defaults to preserve the established RNG draw
		# order. Do not silently accept arbitrary out-of-palette pigments.
		if field in ["cape_color","cloak_color"]:
			if look.get(field)!=Rig.DEFAULT[field]:return false
			continue
		var choices:Array=Rig.BASIC_SWATCHES[field].map(func(value):return Color(value))
		if look.get(field) not in choices: return false
	return true

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	var varied:={}
	for i in 64:
		var look:=Rig.random_look(rng)
		check(basic_appearance(look),"basic swatches roll %d"%i)
		varied[[look.skin,look.hair,look.beard,look.hair_color,look.beard_color,look.cloth,look.padding,look.steel]]=true
	check(varied.size()>16,"facial and clothing choices vary")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://randomizer-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var game=demo.stage
	game.set_physics_process(false)
	game.set_process(false)
	game.paused=false
	game.settings.guy_randomizer=false
	check(not game._admin_key(KEY_R),"disabled R not intercepted")
	game.settings.guy_randomizer=true
	game.studio_rng.seed=1234
	seed(42)
	var original_name: String=demo.run.profile.name
	var original_cognomen: String=demo.run.profile.cognomen
	var previous_id: String=demo.inventory.appearance.get("crest","")
	var previous_arms: Dictionary={}
	for i in 3:
		check(game._admin_key(KEY_R),"admin R intercepted")
		var profile: Dictionary=demo.run.profile
		var appearance: Dictionary=demo.inventory.appearance
		check(basic_appearance(appearance),"live rolled appearance uses basic swatches")
		check(profile.name==original_name and profile.cognomen==original_cognomen,"R preserves character name and cognomen")
		check(profile.has("arms") and profile.arms.has("project") and profile.arms.has("png"),"editable rolled arms stored")
		check(appearance.crest!=previous_id and appearance.crest==Arms.profile_id(profile),"live crest changed and matches profile")
		previous_id=appearance.crest
		previous_arms=profile.arms.duplicate(true)
		var saved: Dictionary=demo.store.load_slot(demo.run.slot)
		check(saved.inventory.body==demo.inventory.body and saved.inventory.appearance.crest==previous_id,"rolled gear and crest checkpointed")
		check(saved.profile.arms==previous_arms and saved.profile.crest==previous_id,"rolled editable arms checkpointed")
	var normal_look:=Rig.random_look(rng)
	check(demo.apply_admin_loadout(normal_look) and demo.inventory.appearance.crest==previous_id and demo.run.profile.arms==previous_arms,"admin equip without reroll preserves rolled crest")
	var previous_body: Dictionary=demo.inventory.body.duplicate(true)
	check(not demo.apply_admin_loadout(normal_look,{"png":"","project":{}}),"invalid rolled arms rejected")
	check(demo.inventory.body==previous_body and demo.run.profile.arms==previous_arms,"invalid crest leaves run unchanged")
	var slot: int=demo.run.slot
	Arms._cache.erase(previous_id)
	demo._resume_slot(slot)
	await process_frame
	check(demo.inventory.appearance.crest==previous_id and Arms.profile_id(demo.run.profile)==previous_id and demo.run.profile.arms==previous_arms,"rolled crest restored from saved project after reload")
	# The independent Dungeon Demo has no run profile to update, but
	# uses the same admin key and should still display the new crest.
	flow.open_destination("dungeon")
	await process_frame
	var arena=flow.active
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.paused=false
	arena.settings.guy_randomizer=true
	var before: String=arena.inventory.appearance.get("crest","")
	check(arena._admin_key(KEY_R),"arena admin R intercepted")
	var after: String=arena.inventory.appearance.get("crest","")
	check(not after.is_empty() and after!=before and Arms.design(after).has("icon"),"arena crest rolls without run profile")
	check(basic_appearance(arena.inventory.appearance),"arena palette stays in basic choices")
	print("R randomizer failures: ",failures)
	quit(failures)
