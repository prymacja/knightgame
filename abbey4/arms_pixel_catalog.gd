extends RefCounted
# Small losslessly compressed pages keep the editable 128px cells separate
# from the original high-resolution source atlas and its catalog metadata.
const Pixel=preload("res://arms_pixel_art.gd")
# Runtime needs only the catalogue metadata and native pages. The original
# source image contains a redundant 2560×4960 high-resolution pixel bank
# used by the offline bake, never by the native game renderer.
const METADATA_PATH:="res://art/heraldry/catalog_metadata.res"
static var _metadata:Resource
static var _atlas:Image
static var _gallery:ImageTexture
static var _small_gallery:ImageTexture

static func catalog() -> Dictionary:
	if _metadata==null:_metadata=load(METADATA_PATH)
	return _metadata.get_meta("catalog")

static func atlas() -> Image:
	if _atlas!=null: return _atlas
	var data:=catalog()
	var count:int=data.patterns.size()+data.charges.size()
	var pages:=ceili(float(count)/Pixel.PAGE_CELLS)
	_atlas=Image.create_empty(Pixel.COLUMNS*Pixel.CELL,pages*Pixel.PAGE_ROWS*Pixel.CELL,false,Image.FORMAT_RGBA8)
	for i in pages:
		var page:Image=load("res://art/heraldry/page_%02d.res"%i)
		assert(page!=null and page.get_size()==Vector2i(Pixel.COLUMNS*Pixel.CELL,Pixel.PAGE_ROWS*Pixel.CELL),"Missing native heraldic atlas page")
		_atlas.blit_rect(page,Rect2i(Vector2i.ZERO,page.get_size()),Vector2i(0,i*Pixel.PAGE_ROWS*Pixel.CELL))
	_correct_pattern_edges(data.patterns.size())
	_atlas.set_meta("catalog",data)
	return _atlas

# Existing atlas pages deliberately encoded a separate engraved field rim.
# A small lossless coordinate/value patch brings these pages to the new
# vector-backed, edge-to-edge pattern geometry without rebaking any charges.
# New full bakes already contain the corrected values; applying the same
# values a second time is harmless.
static func _correct_pattern_edges(count:int) -> void:
	var patch:Image=load("res://art/heraldry/pattern_edges.res")
	assert(patch!=null and patch.get_format()==Image.FORMAT_L8 and patch.get_height()==count+2)
	var pixels:=patch.get_data()
	var width:=patch.get_width()
	for i in count:
		var at:=Pixel.rect(i).position
		for j in width:
			var value:=int(pixels[(i+2)*width+j])
			if value==0: continue
			_atlas.set_pixel(at.x+pixels[j],at.y+pixels[width+j],Color8(value,value,value))

# The neutral native plates have an engraved, tonal appearance even before
# a user chooses tinctures. Keeping nearest sampling is essential.
static func gallery(small:bool=false) -> ImageTexture:
	if not small:
		if _gallery==null: _gallery=ImageTexture.create_from_image(atlas())
		return _gallery
	if _small_gallery==null:
		var source:=atlas()
		var result:=source.duplicate() as Image
		result.resize(source.get_width()/4,source.get_height()/4,Image.INTERPOLATE_NEAREST)
		_small_gallery=ImageTexture.create_from_image(result)
	return _small_gallery
