extends SceneTree
# Source atlas metadata is intentionally unchanged. Rebuild the historical
# library with game-catalog.cjs and bake_arms.gd, then run this native bake.
const Pixel=preload("res://arms_pixel_art.gd")
const Original:Image=preload("res://arms_catalog.res")
func _initialize() -> void:
	var path:=OS.get_temp_dir().path_join("abbey-catalog.json")
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	var old:Dictionary=Original.get_meta("catalog")
	var rows:Array=data.patterns+data.charges
	var prior:Array=old.patterns+old.charges
	assert(rows.size()==prior.size())
	var folder:=ProjectSettings.globalize_path("res://art/heraldry/")
	DirAccess.make_dir_recursive_absolute(folder)
	# Optional individual 128px PNG export for art review, without forcing
	# hundreds of separate imports on the running Godot game.
	var export_dir:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--export-plates="):
			export_dir=arg.trim_prefix("--export-plates=")
			DirAccess.make_dir_recursive_absolute(export_dir.path_join("patterns"))
			DirAccess.make_dir_recursive_absolute(export_dir.path_join("charges"))
	var shield:=Pixel.stencil()
	var safe:=Pixel.clearance(shield)
	var pages:=ceili(float(rows.size())/Pixel.PAGE_CELLS)
	var report:=[]
	var page:Image
	var positions:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../heraldry-studio/assets/art-placement.json")))
	for i in rows.size():
		var row:Dictionary=rows[i]
		assert(row.id==prior[i].id and int(prior[i].index)==i,"Catalog order changed: rebuild original atlas first")
		if i%Pixel.PAGE_CELLS==0:
			page=Image.create_empty(Pixel.COLUMNS*Pixel.CELL,Pixel.PAGE_ROWS*Pixel.CELL,false,Image.FORMAT_RGBA8)
		var plate:Image
		if row.has("svg"):
			plate=Pixel.pattern_plate(row.svg,row.get("third",false),i,shield)
		else:
			var source:=Image.new()
			assert(source.load(ProjectSettings.globalize_path("res://").path_join("../heraldry-studio/assets/art/"+row.id+".png"))==OK)
			var place:Dictionary=positions.get(row.id,{})
			plate=Pixel.charge_plate(source,safe,Vector2(place.get("centerX",.5),place.get("centerY",.5)),i)
		if not export_dir.is_empty():
			var kind:="patterns" if row.has("svg") else "charges"
			assert(plate.save_png(export_dir.path_join(kind).path_join(row.id+".png"))==OK)
		var r:=Pixel.rect(i%Pixel.PAGE_CELLS)
		page.blit_rect(plate,Rect2i(Vector2i.ZERO,plate.get_size()),r.position)
		report.append({"id":row.id,"index":i,"page":i/Pixel.PAGE_CELLS,"rect":[r.position.x,r.position.y,Pixel.CELL,Pixel.CELL],"kind":"pattern" if row.has("svg") else "charge"})
		if i%Pixel.PAGE_CELLS==Pixel.PAGE_CELLS-1 or i==rows.size()-1:
			var number:=i/Pixel.PAGE_CELLS
			assert(ResourceSaver.save(page,"res://art/heraldry/page_%02d.res"%number,ResourceSaver.FLAG_COMPRESS)==OK)
			print("Baked page ",number+1,"/",pages)
	var manifest:={"cell":Pixel.CELL,"columns":Pixel.COLUMNS,"rows_per_page":Pixel.PAGE_ROWS,"patterns":data.patterns.size(),"charges":data.charges.size(),"plates":report,"version":1}
	var file:=FileAccess.open(folder.path_join("manifest.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(manifest,"  ")+"\n")
	print("Baked ",data.patterns.size()," patterns and ",data.charges.size()," charges.")
	quit()
