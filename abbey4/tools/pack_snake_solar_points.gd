extends SceneTree
# blender -b --python asset_sources/snakes/bake_solar_points.py -- /tmp/serpent-solar
# godot --headless --path abbey4 --script res://tools/pack_snake_solar_points.gd -- /tmp/serpent-solar
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	var directory:=args[0]
	var preserve_live:bool="--fall-only" in args
	var old:Dictionary={}
	if preserve_live:old=(load("res://art/snake_solar_points.res") as Resource).get_meta("families")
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
		if preserve_live:
			assert(old.has(id) and old[id].size()==50)
			for i in range(42):
				assert(old[id][i]==frames[i],"Live solar geometry changed for "+id)
				frames[i]=old[id][i]
		families[id]=frames
	resource.set_meta("families",families)
	assert(ResourceSaver.save(resource,"res://art/snake_solar_points.res",ResourceSaver.FLAG_COMPRESS)==OK)
	print("Packed native physical serpent shadows")
	quit()
