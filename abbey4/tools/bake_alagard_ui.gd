extends SceneTree
# Rasterize the attached Alagard outlines onto the same two-logical-pixel
# grid as the inventory art. All size caches have a fixed oversampling of 1.
const SOURCE="res://art/menu_ui/alagard.ttf"
const TARGET="res://art/menu_ui/alagard_ui.res"
const FALLBACK=preload("res://art/menu_ui/menu_font.res")
func _initialize()->void:
	var source:=FontFile.new()
	if source.load_dynamic_font(SOURCE)!=OK:
		quit(1);return
	source.set_antialiasing(TextServer.FONT_ANTIALIASING_NONE)
	source.set_hinting(TextServer.HINTING_NONE)
	source.set_subpixel_positioning(TextServer.SUBPIXEL_POSITIONING_DISABLED)
	source.set_oversampling(1.)
	source.set_allow_system_fallback(false)
	var font:=FontFile.new()
	font.set_font_name("Alagard (native pixel UI)")
	font.set_font_style_name("Regular")
	font.set_antialiasing(TextServer.FONT_ANTIALIASING_NONE)
	font.set_subpixel_positioning(TextServer.SUBPIXEL_POSITIONING_DISABLED)
	font.set_generate_mipmaps(false)
	font.set_oversampling(1.)
	font.set_allow_system_fallback(false)
	font.set_keep_rounding_remainders(false)
	font.set_fallbacks([FALLBACK])
	var codes:Array[int]=[]
	for code in range(32,0x2200):
		if source.has_char(code):codes.append(code)
	var pages:Dictionary={}
	for size in range(8,65):
		var native:=maxi(8,roundi(size*.5))
		var skey:=Vector2i(native,0)
		var ascent:=roundi(source.get_ascent(native))*2
		var descent:=roundi(source.get_descent(native))*2
		font.set_cache_ascent(0,size,ascent)
		font.set_cache_descent(0,size,descent)
		font.set_cache_scale(0,size,1.)
		font.set_cache_underline_position(0,size,2.)
		font.set_cache_underline_thickness(0,size,2.)
		var glyphs:Array[Dictionary]=[]
		for code in codes:
			var gid:=source.get_glyph_index(native,code,0)
			source.render_glyph(0,skey,gid)
			var uv:=Rect2i(source.get_glyph_uv_rect(0,skey,gid))
			var offset:=Vector2i(source.get_glyph_offset(0,skey,gid).round())
			var adv:=maxi(1,roundi(source.get_glyph_advance(0,native,gid).x))*2
			font.set_glyph_advance(0,size,code,Vector2(adv,0))
			var mask:=Image.create_empty(maxi(1,uv.size.x),maxi(1,uv.size.y),false,Image.FORMAT_RGBA8)
			var ti:=source.get_glyph_texture_idx(0,skey,gid)
			if ti>=0 and uv.has_area():
				var tex:=source.get_texture_image(0,skey,ti)
				for y in uv.size.y:
					for x in uv.size.x:
						if tex.get_pixelv(uv.position+Vector2i(x,y)).a>.5:mask.set_pixel(x,y,Color.WHITE)
			glyphs.append({"code":code,"offset":offset,"mask":mask})
		for outline in [0,3,4]:
			var pad:=0 if outline==0 else 2
			var cache_id:=Vector2i(native,pad)
			var key:=Vector2i(size,outline)
			if not pages.has(cache_id):
				# Tight shelf-packed atlas. Same native size and outline thickness
				# share one immutable page across neighbouring logical sizes.
				var origins:Array[Vector2i]=[]
				var cursor:=Vector2i.ZERO
				var row_height:=0
				for g in glyphs:
					var extent:Vector2i=(g.mask.get_size()+Vector2i.ONE*pad*2)*2
					if cursor.x+extent.x>512:
						cursor=Vector2i(0,cursor.y+row_height)
						row_height=0
					origins.append(cursor)
					cursor.x+=extent.x+2
					row_height=maxi(row_height,extent.y+2)
				var page:=Image.create_empty(512,cursor.y+row_height,false,Image.FORMAT_LA8)
				for i in glyphs.size():
					var mask:Image=glyphs[i].mask
					for y in mask.get_height():
						for x in mask.get_width():
							if mask.get_pixel(x,y).a<.5:continue
							page.fill_rect(Rect2i(origins[i]+Vector2i(x,y)*2,Vector2i.ONE*(pad*4+2)),Color.WHITE)
				pages[cache_id]={"page":page,"origins":origins}
			var packed:Dictionary=pages[cache_id]
			for i in glyphs.size():
				var g:=glyphs[i]
				var extent:Vector2i=(g.mask.get_size()+Vector2i.ONE*pad*2)*2
				font.set_glyph_offset(0,key,g.code,Vector2((g.offset-Vector2i.ONE*pad)*2))
				font.set_glyph_size(0,key,g.code,Vector2(extent))
				font.set_glyph_uv_rect(0,key,g.code,Rect2(packed.origins[i],extent))
				font.set_glyph_texture_idx(0,key,g.code,0)
			font.set_texture_image(0,key,0,packed.page)
	print("Alagard ",codes.size()," glyphs; sample width ",font.get_string_size("Visuals",HORIZONTAL_ALIGNMENT_LEFT,-1,18))
	quit(ResourceSaver.save(font,TARGET,ResourceSaver.FLAG_COMPRESS))