extends SceneTree
# blender -b --python asset_sources/snakes/bake_solar_points.py -- /tmp/serpent-solar
# godot --headless --path abbey4 --script res://tools/pack_snake_solar_points.gd -- /tmp/serpent-solar
func _initialize()->void:
	var directory:=OS.get_cmdline_user_args()[0]
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("manifest.json")))
	var resource:=Resource.new()
	var families:Dictionary={}
	for id:String in manifest:
		var data:=FileAccess.get_file_as_bytes(directory.path_join(id+".bin"))
		var frames:Array[PackedByteArray]=[]
		var offset:=0
		for length:int in manifest[id]:
			assert(length>0 and length%3==0)
			frames.append(data.slice(offset,offset+length))
			offset+=length
		assert(offset==data.size() and frames.size()==50)
		families[id]=frames
	resource.set_meta("families",families)
	assert(ResourceSaver.save(resource,"res://art/snake_solar_points.res",ResourceSaver.FLAG_COMPRESS)==OK)
	print("Packed native physical serpent shadows")
	quit()
