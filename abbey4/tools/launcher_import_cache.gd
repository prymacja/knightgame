extends SceneTree
## Lightweight subprocess entry point; never opens the editor or game scene.
const Attestation=preload("res://tools/launcher_import_attestation.gd")

func _initialize()->void:
	var command:=OS.get_cmdline_user_args()
	var cache:=Attestation.new()
	if "--inputs" in command:
		print("ABBEY_RESOURCE_INPUTS="+cache.input_fingerprint())
	elif "--write" in command:
		var expected:=""
		for arg in command:
			if arg.begins_with("--expected-input="):expected=arg.trim_prefix("--expected-input=")
		print("ABBEY_RESOURCE_CACHE_WRITTEN" if expected.length()==64 and cache.stamp_current(expected) else "ABBEY_RESOURCE_CACHE_MISS")
	elif "--check" in command:
		print("ABBEY_RESOURCE_CACHE_HIT" if cache.matches() else "ABBEY_RESOURCE_CACHE_MISS")
	else:
		print("ABBEY_RESOURCE_CACHE_MISS")
	quit()
