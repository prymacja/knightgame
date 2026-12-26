extends SceneTree
# Source-only QA. Read the actual imported arena textures and invoke the
# production painter rather than inferring a reference from the new compiler.
const Art=preload("res://expedition/wilderness_art.gd")
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Pass an absolute temporary export directory after --")
		quit(2)
		return
	var out:String=args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var extent:=Rect2(Vector2.ZERO,Vector2(1280,720))
	var sources:=Art.ground_sources()
	for terrain:String in ["road","plains"]:
		var img:=Art.ground_image({"seed":1449,"terrain":terrain,"axis":Vector2.RIGHT,"bounds":extent},extent,sources)
		if img.save_png(out.path_join("native-arena-"+terrain+".png"))!=OK:
			quit(1)
			return
	for i:int in sources.size():
		if sources[i].save_png(out.path_join("native-arena-source-"+str(i)+".png"))!=OK:
			quit(1)
			return
	print("Saved actual roadside and plains terrain through production WildernessArt.ground_image")
	quit()
