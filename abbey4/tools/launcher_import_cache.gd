extends SceneTree
## Lightweight subprocess entry point; never opens the editor or game scene.

func _initialize()->void:
	var command:=OS.get_cmdline_user_args()
	var project_root:="res://"
	for arg in command:
		if arg.begins_with("--project-root="):project_root=arg.trim_prefix("--project-root=").replace("\\","/").trim_suffix("/")
	var attestation=load(get_script().resource_path.get_base_dir().path_join("launcher_import_attestation.gd"))
	var cache=attestation.new(project_root)
	if "--inputs" in command:
		print("ABBEY_RESOURCE_INPUTS="+cache.input_fingerprint())
	elif "--write" in command:
		var expected:=""
		for arg in command:
			if arg.begins_with("--expected-input="):expected=arg.trim_prefix("--expected-input=")
		print("ABBEY_RESOURCE_CACHE_WRITTEN" if expected.length()==64 and cache.stamp_current(expected) else "ABBEY_RESOURCE_CACHE_MISS")
	elif "--check" in command:
		if cache.matches():
			print("ABBEY_RESOURCE_CACHE_HIT")
		else:
			print("ABBEY_RESOURCE_CACHE_MISS")
			if "--snapshot-on-miss" in command:
				var snapshot:String=cache.last_input_fingerprint
				if snapshot.is_empty():snapshot=cache.input_fingerprint()
				print("ABBEY_RESOURCE_INPUTS="+snapshot)
	else:
		print("ABBEY_RESOURCE_CACHE_MISS")
	quit()
