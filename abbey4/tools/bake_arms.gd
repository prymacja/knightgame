extends SceneTree
# Run heraldry-studio/tools/game-catalog.cjs first. Preserve the source
# palette ramps, optical centering and the original heater silhouette.
func _initialize() -> void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_temp_dir().path_join("abbey-catalog.json")))
	var rows:=ceili(float(data.patterns.size()+data.charges.size())/16.)
	var atlas:=Image.create_empty(2560,rows*160,false,Image.FORMAT_RGBA8)
	var i:=0
	var mask:=Image.new()
	assert(mask.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="-2 -2 104 134"><path fill="white" d="M0 0H100V64Q98 98 50 130Q2 98 0 64Z"/></svg>',2.)==OK)
	mask.resize(160,160,Image.INTERPOLATE_LANCZOS)
	for row in data.patterns+data.charges:
		var at:=Vector2i(i%16,i/16)*160
		row.index=i
		var art:=Image.new()
		if row.has("svg"):
			var svg:String='<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="-2 -2 104 134">'+row.svg+'</svg>'
			if art.load_svg_from_string(svg,2.)!=OK: quit(1);return
			art.resize(160,160,Image.INTERPOLATE_LANCZOS)
			atlas.blit_rect_mask(art,mask,Rect2i(0,0,160,160),at)
			row.erase("svg")
		else:
			var path:=ProjectSettings.globalize_path("res://").path_join("../heraldry-studio/assets/art/"+row.id+".png")
			if art.load(path)!=OK: quit(1);return
			art.convert(Image.FORMAT_RGBA8)
			var box:Array=row.box
			art.resize(roundi(box[2]),roundi(box[3]),Image.INTERPOLATE_LANCZOS)
			atlas.blit_rect(art,Rect2i(Vector2i.ZERO,art.get_size()),at+Vector2i(roundi(box[0]),roundi(box[1])))
			row.erase("box")
		i+=1
	atlas.set_meta("catalog",data)
	print("Baked ",i," designs")
	var result:=ResourceSaver.save(atlas,"res://arms_catalog.res",ResourceSaver.FLAG_COMPRESS)
	if result!=OK:quit(result);return
	# The exact same typed metadata, without retaining the high-resolution
	# source pixels in the ordinary runtime dependency graph.
	var metadata:=Resource.new()
	metadata.set_meta("catalog",data)
	quit(ResourceSaver.save(metadata,"res://art/heraldry/catalog_metadata.res",ResourceSaver.FLAG_COMPRESS))
