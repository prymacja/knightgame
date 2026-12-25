extends SceneTree
# Bake production contact masks from the actual registered imported atlases.
const KINDS=["giant_snake","two_legged_snake","winged_snake","king_cobra"]
func _initialize()->void:
	var failed:=false
	var targets:Array=["basilisk"] if "--basilisk-only" in OS.get_cmdline_user_args() else KINDS
	for kind:String in targets:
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
