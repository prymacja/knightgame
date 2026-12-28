extends SceneTree
# The bird's true surface cells share the authored mesh and caster frame.
func _initialize()->void:
	var directory:=OS.get_cmdline_user_args()[0]
	var lengths:Array=JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("crow-solar.json")))
	var source:=FileAccess.get_file_as_bytes(directory.path_join("crow-solar.bin"))
	var poses:Array[PackedByteArray]=[]
	var offset:=0
	for length:int in lengths:
		assert(length>0 and length%3==0)
		poses.append(source.slice(offset,offset+length));offset+=length
	assert(poses.size()==46 and offset==source.size())
	var data:=Resource.new();data.set_meta("poses",poses)
	var result:=ResourceSaver.save(data,"res://art/crow_solar_points.res",ResourceSaver.FLAG_COMPRESS)
	print("Packed ",poses.size()," native crow surface poses")
	quit(result)
