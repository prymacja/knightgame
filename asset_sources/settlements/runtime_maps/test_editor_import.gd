extends SceneTree
# Diagnostic only: compare actual Godot imported lossless native atlas pixels
# with the decoded source PNG, and exercise every editor atlas region.
const CATALOG := "res://art/settlements/editor/catalog.json"
var checks := 0
var pages: Dictionary = {}
func _initialize() -> void:
	run.call_deferred()
func check(ok:bool, detail:String) -> bool:
	checks += 1
	if not ok:
		printerr("FAIL editor native import: ", detail)
	return ok
func run() -> void:
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	if not check(parsed is Dictionary,"catalogue readable"):
		quit(2)
		return
	var good:=true
	for item:Dictionary in parsed.assets:
		for pose:Dictionary in item.poses:
			for tag:Dictionary in [{"path":"texture","region":"texture_region"},{"path":"shadow","region":"shadow_region"}]:
				var path:String=pose.get(tag.path,"")
				if not path.begins_with("res://art/settlements/editor/"):
					continue # Pre-existing production import settings not changed.
				if not pages.has(path):
					var resource:=load(path) as Texture2D
					if not check(resource!=null,"real imported resource "+path):
						good=false
						continue
					var data:=resource.get_image()
					var png:=Image.load_from_file(ProjectSettings.globalize_path(path))
					if not check(data!=null and png!=null,"actual image decode "+path):
						good=false
						continue
					# Native shadow pages may decode as L8 rather than RGBA8;
					# normalize representation only, never rescale the image.
					data.convert(Image.FORMAT_RGBA8)
					png.convert(Image.FORMAT_RGBA8)
					good=check(data.get_size()==png.get_size() and data.get_data()==png.get_data(),"bit-exact imported pixels "+path) and good
					pages[path]=data
				var im:Image=pages[path]
				var r:Array=pose.get(tag.region,[])
				if r.size()!=4:
					good=check(false,"missing atlas crop "+path) and good
					continue
				var box:=Rect2i(int(r[0]),int(r[1]),int(r[2]),int(r[3]))
				good=check(Rect2i(Vector2i.ZERO,im.get_size()).encloses(box),"valid actual imported region "+path) and good
				if tag.path=="texture":
					good=check(Vector2i(int(pose.rect[2]),int(pose.rect[3]))==box.size*2,"native texel pitch "+path) and good
	print("Editor actual lossless Godot native import: ",checks," checks; ",pages.size()," atlas pages; ", "0 failures" if good else "FAILED")
	quit(0 if good else 1)
