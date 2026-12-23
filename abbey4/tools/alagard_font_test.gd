extends SceneTree
const FontUI=preload("res://art/menu_ui/alagard_ui.res")
const Menu=preload("res://menu_theme.gd")
const FontSource="res://art/menu_ui/alagard.ttf"
var failures:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func _initialize()->void:
	run.call_deferred()
func run()->void:
	check(Menu.FONT==FontUI and FontUI.get_oversampling()==1.,"Shared menu font and fixed viewport oversampling")
	check(ProjectSettings.get_setting("gui/theme/custom_font")==FontUI.resource_path,"Unstyled controls inherit Alagard")
	var source:=FontFile.new()
	check(source.load_dynamic_font(FontSource)==OK and source.get_font_name().to_lower().contains("alagard"),"Original supplied Alagard TTF preserved")
	var all_present:=true
	var grid:=true
	var outlines:=true
	for size in [12,14,17,18,22,28,32,44,48,64]:
		var k:=Vector2i(size,0)
		var page:=FontUI.get_texture_image(0,k,0)
		for code in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789".to_ascii_buffer():
			var uv:=Rect2i(FontUI.get_glyph_uv_rect(0,k,code))
			var occupied:=false
			grid=grid and uv.size.x%2==0 and uv.size.y%2==0 and uv.position.x%2==0 and uv.position.y%2==0
			for y in range(0,uv.size.y,2):
				for x in range(0,uv.size.x,2):
					var at:=uv.position+Vector2i(x,y)
					var a:=page.get_pixelv(at).a
					occupied=occupied or a>.5
					grid=grid and (a==0. or a==1.) and a==page.get_pixelv(at+Vector2i(1,0)).a and a==page.get_pixelv(at+Vector2i(0,1)).a and a==page.get_pixelv(at+Vector2i.ONE).a
			all_present=all_present and occupied
			for outline in [3,4]:outlines=outlines and FontUI.get_glyph_uv_rect(0,Vector2i(size,outline),code).size.x>=uv.size.x+8
	check(all_present,"All 62 alphanumeric glyphs rasterize at ten sizes")
	check(grid,"Binary identical 2x2 logical pixel blocks at every sampled size")
	check(outlines,"HUD shadow/outline caches retained")
	check(FontUI.has_char(0x0142) and FontUI.has_char(0x00e9),"Fallback supports accents absent from the source")
	var label:=Label.new()
	label.text="Ctrl to Loot All"
	root.add_child(label)
	await process_frame
	print("Default label font: ",label.get_theme_font("font").get_font_name()," path=",label.get_theme_font("font").resource_path," default=",label.get_theme_default_font().get_font_name())
	check(label.get_theme_font("font").resource_path==FontUI.resource_path,"Actual unstyled Label uses the shared font")
	print("Alagard font audit: ",checks," checks; ",failures," failures")
	quit(failures)