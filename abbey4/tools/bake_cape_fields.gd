extends SceneTree
## Run node heraldry-studio/tools/game-catalog.cjs from root first.
## Preserve full rectangular field geometry (the shield atlas clips it).
const Pixel=preload("res://arms_pixel_art.gd")
const CELL:=Vector2i(32,40)
func _initialize()->void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_temp_dir().path_join("abbey-catalog.json")))
	var atlas:=Image.create_empty(CELL.x*16,CELL.y*ceili(float(data.patterns.size())/16.),false,Image.FORMAT_L8)
	var index:Dictionary={}
	for i in data.patterns.size():
		var row:Dictionary=data.patterns[i]
		var img:=Image.new()
		var svg:String='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="40" viewBox="0 0 100 130">'+row.svg+'</svg>'
		assert(img.load_svg_from_string(svg,4.)==OK)
		img.resize(CELL.x,CELL.y,Image.INTERPOLATE_NEAREST)
		var at:=Vector2i(i%16,i/16)*CELL
		for y in CELL.y:
			for x in CELL.x:
				var region:=Pixel.pattern_region(img.get_pixel(x,y),row.get("third",false))
				atlas.set_pixelv(at+Vector2i(x,y),Color8(region*85,region*85,region*85))
		index[row.id]=i
	atlas.set_meta("index",index)
	print("Cape fields baked: ",index.size())
	quit(ResourceSaver.save(atlas,"res://art/heraldry/cape_fields.res",ResourceSaver.FLAG_COMPRESS))
