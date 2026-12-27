extends SceneTree
# Contact masks use exactly the native pigment alpha.
const Kind=preload("res://enemy_kind.gd")
func _initialize()->void:
	var failed:=false
	for kind:String in (["crow"] if "--crow-only" in OS.get_cmdline_user_args() else Kind.WILDLIFE_IDS):
		var stem:="res://art/%s_turn"%kind
		var art:Texture2D=load(stem+".png")
		if art==null:
			failed=true
			continue
		var pixels:=art.get_image()
		if pixels.is_compressed():pixels.decompress()
		var mask:=BitMap.new()
		mask.create_from_image_alpha(pixels,.13)
		var status:=ResourceSaver.save(mask,stem+"_hit_mask.res",ResourceSaver.FLAG_COMPRESS)
		print(kind," contact mask: ",error_string(status))
		failed=failed or status!=OK
	quit(1 if failed else 0)
