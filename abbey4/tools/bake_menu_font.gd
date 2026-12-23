extends SceneTree
# Offline generator: original master glyphs -> exact binary two-logical-pixel
# bitmap caches for every menu font size. No OS font rendering/licensing.
const FIRST:=12
const LAST:=48
func _initialize()->void:
	var master:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://../asset_sources/menu_ui/menu_glyphs.json"))
	var font:=FontFile.new()
	font.set_font_name("Lord's Will Manuscript Serif")
	font.set_font_style_name("Regular")
	font.set_antialiasing(TextServer.FONT_ANTIALIASING_NONE)
	font.set_subpixel_positioning(TextServer.SUBPIXEL_POSITIONING_DISABLED)
	font.set_generate_mipmaps(false)
	# The authored bitmap caches exist only at design sizes, not arbitrary
	# viewport oversampling factors. Canvas scaling enlarges these texels.
	font.set_oversampling(1.0)
	font.set_allow_system_fallback(false)
	font.set_keep_rounding_remainders(false)
	font.set_fallbacks([preload("res://interface_font.tres")])
	var codes:Array=master.keys()
	codes.sort_custom(func(a,b):return int(a)<int(b))
	for logical_size in range(FIRST,LAST+1):
		var native_h:=maxi(9,roundi(float(logical_size)*.45))
		var ascent:=mini(native_h*2,roundi(float(native_h)*7./9.)*2)
		var descent:=native_h*2-ascent
		var cell_w:=2*(ceili(7.*float(native_h)/9.)+2)
		var cell_h:=native_h*2+4
		var cols:=16
		var page:=Image.create_empty(cell_w*cols,cell_h*ceili(float(codes.size())/cols),false,Image.FORMAT_RGBA8)
		var key:=Vector2i(logical_size,0)
		font.set_cache_ascent(0,logical_size,float(ascent))
		font.set_cache_descent(0,logical_size,float(descent))
		font.set_cache_scale(0,logical_size,1.)
		font.set_cache_underline_position(0,logical_size,2.)
		font.set_cache_underline_thickness(0,logical_size,2.)
		for i in codes.size():
			var code:=int(codes[i])
			var rows:Array=master[codes[i]]
			var old_w:int=str(rows[0]).length()
			var native_w:=maxi(1,roundi(float(old_w)*native_h/9.))
			var origin:=Vector2i((i%cols)*cell_w+2,(i/cols)*cell_h+2)
			for y in native_h:
				var sy:=mini(8,floori((float(y)+.5)*9./native_h))
				var row:String=str(rows[sy])
				for x in native_w:
					var sx:=mini(old_w-1,floori((float(x)+.5)*old_w/native_w))
					if row[sx]=="#":
						page.fill_rect(Rect2i(origin+Vector2i(x*2,y*2),Vector2i(2,2)),Color.WHITE)
			font.set_glyph_advance(0,logical_size,code,Vector2((native_w+1)*2,0))
			font.set_glyph_offset(0,key,code,Vector2(0,-ascent))
			font.set_glyph_size(0,key,code,Vector2(native_w*2,native_h*2))
			font.set_glyph_uv_rect(0,key,code,Rect2(origin,Vector2i(native_w*2,native_h*2)))
			font.set_glyph_texture_idx(0,key,code,0)
		font.set_texture_image(0,key,0,page)
	var destination:=OS.get_environment("KG_MENU_FONT_OUTPUT")
	if destination.is_empty():destination="res://art/menu_ui/menu_font.res"
	var error:=ResourceSaver.save(font,destination,ResourceSaver.FLAG_COMPRESS)
	print("Bitmap font ",codes.size()," glyphs, ",LAST-FIRST+1," independent sizes, saved=",error)
	print("Font probe: ",font.has_char(65)," width ",font.get_string_size("Visuals",HORIZONTAL_ALIGNMENT_LEFT,-1,18))
	quit(error)
