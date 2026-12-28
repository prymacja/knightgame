extends SceneTree

# Bake the exact gameplay contact threshold from imported source sheets;
# avoid reading giant GPU textures back and rebuilding these on every floor.
const Kind=preload("res://enemy_kind.gd")
const NAMES := ["penitent_turn", "cantor_turn", "amphisbaena", "drake_turn", "small_demon_turn","skeleton_turn"]
func _initialize() -> void:
	var names:Array=["drake_turn","small_demon_turn"] if "--recovered-only" in OS.get_cmdline_user_args() else NAMES
	if "--skeleton-only" in OS.get_cmdline_user_args():names=["skeleton_turn"]
	if "--bestiary-only" in OS.get_cmdline_user_args():names=Kind.NEW_IDS.map(func(id):return str(id)+"_turn")
	if "--dragons-only" in OS.get_cmdline_user_args():names=["amphisbaena","drake_turn"]
	if "--boar-only" in OS.get_cmdline_user_args():names=["boar_turn"]
	if "--killer-hare-only" in OS.get_cmdline_user_args():names=["killer_hare_turn"]
	if "--tranes-only" in OS.get_cmdline_user_args():names=["tranes_turn"]
	if "--toad-only" in OS.get_cmdline_user_args():names=["giant_toad_turn"]
	if "--woodland-fall-only" in OS.get_cmdline_user_args():names=["bear_turn","boar_turn","giant_toad_turn"]
	if "--canine-only" in OS.get_cmdline_user_args():names=Kind.NEW_IDS.filter(func(id):return Kind.family(id) in ["wolf","dog"]).map(func(id):return str(id)+"_turn")
	if "--animal-idles-only" in OS.get_cmdline_user_args():names=Kind.NEW_IDS.filter(func(id):return (Kind.family(id) in ["wolf","dog","bear","boar"] or id=="giant_rat")).map(func(id):return str(id)+"_turn")
	for name: String in names:
		var tex: Texture2D = load("res://art/%s.png" % name)
		var pixels := tex.get_image()
		if pixels.is_compressed(): pixels.decompress()
		var bits := BitMap.new()
		bits.create_from_image_alpha(pixels, .13)
		var result := ResourceSaver.save(bits, "res://art/%s_hit_mask.res" % name, ResourceSaver.FLAG_COMPRESS)
		if result != OK:
			push_error("Unable to bake mask %s" % name)
			quit(1)
			return
		print(name, " ", bits.get_size())
	quit()
