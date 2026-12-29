# Registered full/body contact BitMaps and low-cost native Idle preview.
# Run after the Blender source raster and texture import, from res://.
extends SceneTree
const STEM="res://art/dog_chieftain_turn"
func _initialize()->void:
	var native:Resource=load(STEM+".tres")
	var tex:Texture2D=load(STEM+".png")
	if native==null or tex==null:quit(1);return
	var source:=tex.get_image()
	if source.is_compressed():source.decompress()
	source.convert(Image.FORMAT_RGBA8)
	var body_file:=OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "../asset_sources/dog_chieftain/body_hit_mask.png"
	var body:=Image.load_from_file(body_file)
	if body==null or body.is_empty() or body.get_size()!=source.get_size():
		push_error("Missing or mismatched Chieftain body-only silhouette")
		quit(1);return
	for pair:Array in [[source,"_hit_mask.res"],[body,"_body_hit_mask.res"]]:
		var bitmap:=BitMap.new()
		bitmap.create_from_image_alpha(pair[0],.13)
		if ResourceSaver.save(bitmap,STEM+pair[1],ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
	var span:Vector2i=native.get_meta("clips").Idle
	var cells:Array=native.get_meta("cells")
	var anchors:PackedVector2Array=native.get_meta("anchors")
	var size:=Vector2i.ONE
	for i in span.y*8:
		var rect:Rect2i=cells[span.x*8+i]
		size=size.max(rect.size)
	var atlas:=Image.create_empty(size.x*8,size.y*span.y,false,Image.FORMAT_RGBA8)
	var rects:Array[Rect2i]=[]
	var pivots:=PackedVector2Array()
	for i in span.y*8:
		var index:=span.x*8+i
		var rect:Rect2i=cells[index]
		var dest:=Vector2i(i%8,i/8)*size
		atlas.blit_rect(source,rect,dest)
		rects.append(Rect2i(dest,rect.size));pivots.append(anchors[index])
	var result:=Resource.new()
	result.set_meta("texture",ImageTexture.create_from_image(atlas))
	result.set_meta("directions",8)
	result.set_meta("clips",{"Idle":Vector2i(0,span.y)})
	result.set_meta("cells",rects)
	result.set_meta("anchors",pivots)
	var status:=ResourceSaver.save(result,STEM+"_preview.res",ResourceSaver.FLAG_COMPRESS)
	print("Chieftain full/body masks and preview: ",error_string(status))
	quit(status)
