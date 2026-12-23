extends SceneTree
# Pack raw linear RGBA occupancy bytes and pose bounds as an exportable
# native resource. No PNG importer, gamma conversion or alpha bleeding.
func _initialize()->void:
	var args=OS.get_cmdline_user_args()
	if args.size()!=1:
		quit(1)
		return
	var dir=args[0]
	var meta=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("enemy_shadow_voxels.json")))
	var bytes=FileAccess.get_file_as_bytes(dir.path_join("enemy_shadow_voxels.bin"))
	assert(bytes.size()==int(meta.width)*int(meta.height)*4)
	var image=Image.create_from_data(int(meta.width),int(meta.height),false,Image.FORMAT_RGBA8,bytes)
	var resource=Resource.new()
	resource.set_meta("texture",ImageTexture.create_from_image(image))
	resource.set_meta("models",meta.models)
	resource.set_meta("grid",meta.grid)
	resource.set_meta("cell",meta.cell)
	resource.set_meta("zmin",meta.zmin)
	var err=ResourceSaver.save(resource,"res://art/enemy_shadow_voxels.res",ResourceSaver.FLAG_COMPRESS)
	print("Packed ",bytes.size()," bytes; result ",err)
	quit(err)
