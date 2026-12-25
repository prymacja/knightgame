extends SceneTree
const Pixel=preload("res://arms_pixel_art.gd")
const Pixels=preload("res://arms_pixel_catalog.gd")
const Studio=preload("res://heraldry_studio.gd")
const Arms=preload("res://heraldry.gd")
var failures:=0
func check(ok:bool,message:String)->void:
	if not ok:
		failures+=1
		push_error(message)
func _initialize()->void:
	run.call_deferred()

func run()->void:
	var catalog:=Pixels.catalog()
	check(not ResourceLoader.has_cached("res://arms_catalog.res"),"Runtime metadata must not load the offline high-resolution atlas")
	var original:Image=load("res://arms_catalog.res")
	check(original!=null and catalog==original.get_meta("catalog"),"Runtime snapshot must preserve the entire typed historical catalog without changing any geometry, indices, credits or options")
	var atlas:=Pixels.atlas()
	var shield:=Pixel.stencil()
	var safe:=Pixel.clearance(shield)
	var bounds:=Rect2i(0,0,128,128)
	var total:=0
	for row in catalog.patterns+catalog.charges:
		var plate:=atlas.get_region(Pixel.rect(int(row.index)))
		check(plate.get_size()==Vector2i(128,128) and plate.get_used_rect().has_area(),"Missing native plate "+row.id)
		var is_pattern:bool=int(row.index)<catalog.patterns.size()
		var occupied:=0
		var valid:=true
		for y in 128:
			for x in 128:
				var p:=plate.get_pixel(x,y)
				if p.a<=0.: continue
				occupied+=1
				if p.a!=1.: valid=false
				if is_pattern:
					if shield.get_pixel(x,y).a<.5: valid=false
				else:
					if safe.get_pixel(x,y).a<.5 or safe.get_pixel(127-x,y).a<.5: valid=false
		check(valid and occupied>4,"Transparent/unsafe native plate "+row.id)
		total+=1
	var sheet:=Image.create_empty(128*6,128*5,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("191711"))
	var samples:=[["plain","lion-1"],["plain","eagle-1"],["plain","coverage-paschal-lamb"],["plain","dragon-1"],
		["plain","cross-formee"],["plain","tower-1"],["plain","extra-linden-leaf-1"],["plain","rose-1"],
		["plain","site-moon-in-plenitude"],["plain","coverage-lymphad-1"],["plain","reference-lion-courant"],["plain","latin-cross"],
		["plain","site-church"],["plain","coverage-crozier-3"],["plain","reference-griffin-passant"],["plain","coverage-garb-of-wheat-3"],["plain","reference-cross-of-jerusalem"],["plain","reference-pelican-in-its-piety"],
		["quarterly",""],["lozengy",""],["vair",""],["ih-pattern-per-fess-wavy",""],["ih-pattern-tierced-pall",""],["ih-pattern-ordinary-chevron-engrailed",""],
		["ih-pattern-semy-fleur-de-lis",""],["ermine",""],["ih-pattern-tapisse-wheat",""],["ih-pattern-double-tressure",""],["pale","crescent-1"],["perpale","wolf-rampant-1"]]
	var colors:=[["#733827","#b7a56c","#cfbf8a","#241c15","#52634a"],["#414f36","#b58c40","#cfbd96","#1c1c13","#583d38"],["#354a58","#987a48","#d4c7a6","#201f1d","#6c3e33"]]
	for i in samples.size():
		var pair:Array=samples[i]
		var tones:Array=colors[i%colors.size()]
		var project:={"version":2,"name":"Native pixel test","pattern":pair[0],"charge":pair[1],
			"colors":{"field":tones[0],"pattern":tones[1],"charge":tones[2],"outline":tones[3],"third":tones[4]}}
		var data:=Studio.render_arms(project)
		var art:=Image.new()
		var flat:=Image.new()
		check(art.load_png_from_buffer(Marshalls.base64_to_raw(data.png))==OK and art.get_size()==Vector2i(128,128),"Invalid rendered PNG")
		check(flat.load_png_from_buffer(Marshalls.base64_to_raw(data.pigment_png))==OK and flat.get_size()==Vector2i(128,128),"Invalid pigment PNG")
		check(data.project.pixelArtVersion==1,"Missing version marker")
		sheet.blend_rect(art,bounds,Vector2i(i%6,i/6)*128)
		if i<4:
			var id:=Arms.register(data)
			check(not id.is_empty() and Arms.design(id).shield.get_size()==Vector2i(9,13),"Registration failed")
			check(Arms.register({"project":data.project,"png":data.png})!="","Legacy PNG registration failed")
	sheet.save_png(OS.get_temp_dir().path_join("heraldry-pixel-preview.png"))
	print("Native plates checked: ",total," (",catalog.patterns.size()," patterns, ",catalog.charges.size()," charges). Failures: ",failures)
	quit(1 if failures else 0)
