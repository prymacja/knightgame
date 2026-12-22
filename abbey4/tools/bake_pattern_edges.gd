extends SceneTree
# Regenerate only the pixels that changed when the old field outline was
# removed. The patch preserves the existing 128px historical-charge pages
# byte-for-byte, and follows the original vector pattern geometry at joins.
# Run heraldry-studio/tools/game-catalog.cjs first.
const Pixel=preload("res://arms_pixel_art.gd")
const Original:Image=preload("res://arms_catalog.res")
func _initialize() -> void:
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(OS.get_temp_dir().path_join("abbey-catalog.json")))
	var prior:Dictionary=Original.get_meta("catalog")
	assert(data.patterns.size()==prior.patterns.size())
	var stencil:=Pixel.stencil()
	var rows:Array=[]
	var positions:={}
	var total:=0
	var page:Image
	for i in data.patterns.size():
		var row:Dictionary=data.patterns[i]
		assert(row.id==prior.patterns[i].id and int(prior.patterns[i].index)==i)
		if i%Pixel.PAGE_CELLS==0:
			page=load("res://art/heraldry/page_%02d.res"%(i/Pixel.PAGE_CELLS))
		var old:=page.get_region(Pixel.rect(i%Pixel.PAGE_CELLS))
		var clean:=Pixel.pattern_plate(row.svg,row.get("third",false),i,stencil)
		var repair:={}
		for y in Pixel.CELL:
			for x in Pixel.CELL:
				var previous:=old.get_pixel(x,y)
				var current:=clean.get_pixel(x,y)
				if previous==current: continue
				assert(previous.a==1. and current.a==1.,"Unexpected silhouette difference")
				var at:=Vector2i(x,y)
				repair[at]=roundi(current.r*255.)
				positions[at]=true
		rows.append(repair)
		total+=repair.size()
	var coords:=positions.keys()
	var width:=maxi(1,coords.size())
	# Same border coordinates are shared by all patterns. The first two
	# rows give x/y, then each pattern stores its corrected native value;
	# zero means unchanged. This compresses common edge replacements.
	var packed:=PackedByteArray()
	packed.resize(width*(rows.size()+2))
	for j in coords.size():
		var at:Vector2i=coords[j]
		packed[j]=at.x
		packed[width+j]=at.y
		for i in rows.size(): packed[(i+2)*width+j]=rows[i].get(at,0)
	var patch:=Image.create_from_data(width,rows.size()+2,false,Image.FORMAT_L8,packed)
	assert(ResourceSaver.save(patch,"res://art/heraldry/pattern_edges.res",ResourceSaver.FLAG_COMPRESS)==OK)
	print("Pattern edge correction: ",total," pixels, ",width," shared positions")
	quit()
