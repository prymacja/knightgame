extends SceneTree

# Bake the exact gameplay contact threshold from imported source sheets;
# avoid reading giant GPU textures back and rebuilding these on every floor.
const NAMES := ["penitent_turn", "cantor_turn", "amphisbaena"]
func _initialize() -> void:
	for name: String in NAMES:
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
