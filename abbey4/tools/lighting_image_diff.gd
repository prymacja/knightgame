extends SceneTree
# Compare the exact decoded RGBA pixels of two audit capture directories.
# Usage: godot --headless --path abbey4 --script res://tools/lighting_image_diff.gd -- BEFORE AFTER
var before:String
var after:String
var files:=0
var exact:=0
var pixels:=0
var changed_pixels:=0
func scan(relative:String)->void:
	for sub in DirAccess.get_directories_at(before.path_join(relative)):
		scan(relative.path_join(sub))
	for filename in DirAccess.get_files_at(before.path_join(relative)):
		if not filename.ends_with(".png"):continue
		files+=1
		var path:=relative.path_join(filename)
		var a:=Image.load_from_file(before.path_join(path))
		var b:=Image.load_from_file(after.path_join(path))
		if a==null or b==null or a.get_size()!=b.get_size():
			print("MISMATCH ",path," (missing image or dimensions)")
			continue
		a.convert(Image.FORMAT_RGBA8)
		b.convert(Image.FORMAT_RGBA8)
		pixels+=a.get_width()*a.get_height()
		var bytes_a:=a.get_data()
		var bytes_b:=b.get_data()
		if bytes_a==bytes_b:
			exact+=1
			print("EXACT ",path," ",a.get_width(),"x",a.get_height())
			continue
		var altered:=0
		var largest:=0
		var total:=0
		var low:=Vector2i(a.get_size())
		var high:=Vector2i.ZERO
		for i in range(0,bytes_a.size(),4):
			var changed:=false
			for channel in 4:
				var d:=absi(int(bytes_a[i+channel])-int(bytes_b[i+channel]))
				changed=changed or d>0
				largest=maxi(largest,d)
				total+=d
			if changed:
				altered+=1
				var cell:=Vector2i((i/4)%a.get_width(),(i/4)/a.get_width())
				low=low.min(cell)
				high=high.max(cell)
		print("MISMATCH ",path," changed_pixels ",altered," max_channel_delta ",largest," total_delta ",total," bounds ",Rect2i(low,high-low+Vector2i.ONE))
		changed_pixels+=altered
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or not DirAccess.dir_exists_absolute(args[0]) or not DirAccess.dir_exists_absolute(args[1]):
		push_error("Pass existing baseline and candidate capture directories")
		quit(1)
		return
	before=args[0]
	after=args[1]
	scan("")
	print("Lighting image audit: ",exact,"/",files," exact RGBA images; ",pixels," compared pixels, ",changed_pixels," changed")
	quit(0 if files>0 and files==exact else 1)
