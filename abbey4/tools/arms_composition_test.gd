extends SceneTree

const Composer=preload("res://arms_composer.gd")
const Studio=preload("res://heraldry_studio.gd")
const Pixels=preload("res://arms_pixel_catalog.gd")
var failures:=0

func PixelFinish(design:Dictionary,catalog:Dictionary,atlas:Image)->Image:
	var art:=Image.new()
	art.load_png_from_buffer(Marshalls.base64_to_raw(Composer.png(design,catalog,atlas)))
	return art

func check(condition:bool, message:String) -> void:
	if not condition:
		failures+=1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var catalog:Dictionary=Pixels.catalog()
	var atlas:=Pixels.atlas()
	check(catalog.references.size()>300,"Reference catalog missing")
	var found:={}
	for row in catalog.charges:
		found[row.id]=row
		if row.id in ["yin-yang","ugandan-shield-emblem","roman-letters-spqr","reference-maple-leaf",
			"maple-leaves-conjoined","coverage-icicle","castle-3","crown-2"]:
			check(not row.selectable,"Out-of-scope charge is selectable: "+row.id)
	for id in ["latin-cross","reference-fasces","boreyko","extra-castle-14","coverage-crown-2"]:
		check(found.has(id) and found[id].selectable,"Missing charge: "+id)
	var patterns:={}
	for row in catalog.patterns: patterns[row.id]=row
	for id in ["ih-pattern-per-bend","ih-pattern-tierced-pall","ih-pattern-ordinary-pall"]:
		check(patterns.has(id),"Missing pattern: "+id)
	var divided:=Studio.random_project()
	divided.pattern="ih-pattern-tierced-pall"
	divided.charge=""
	divided.colors={"field":"#aa2222","pattern":"#eedd44","third":"#2266aa","outline":"#101010","charge":"#ffffff"}
	var divided_image:=Image.new()
	check(divided_image.load_png_from_buffer(Marshalls.base64_to_raw(Studio.render_arms(divided).pigment_png))==OK,
		"Could not decode tierced pattern")
	var pigments:={}
	for y in divided_image.get_height():
		for x in divided_image.get_width():
			var pixel:=divided_image.get_pixel(x,y)
			pigments[pixel]=pigments.get(pixel,0)+1
	for hex in ["#aa2222","#eedd44","#2266aa"]:
		check(pigments.get(Color(hex),0)>100,"Missing tincture in tierced pattern: "+hex)
	# Repeated historical main charges must remain entirely inside the
	# tapered heater, including the lowest figure in a vertical group.
	var group_sheet:=Composer.blank(Vector2i(128*2,128))
	var group_targets:=["ih-home-england","ih-study-healy3-jpg"]
	for i in group_targets.size():
		var matches:Array=catalog.references.filter(func(ref):return ref.id==group_targets[i])
		check(matches.size()==1,"Missing historical group "+group_targets[i])
		if matches.is_empty(): continue
		var design:Dictionary=matches[0].design
		var layer:Dictionary=design.layers[0]
		var group:=Composer.charge(layer,Color("d4bd7c"),Color("211d18"),catalog,atlas)
		var spans:=Composer.safe_spans(catalog)
		check(Composer.group_fits(Composer.occupied_spans(group),Vector2i.ZERO,spans),
			"Clipped historical repeated charge: "+group_targets[i])
		var segments:=0
		var occupied:=false
		for row in Composer.occupied_spans(group):
			if row.x<=row.y and not occupied: segments+=1
			occupied=row.x<=row.y
		check(segments==3,"Missing or merged figures in "+group_targets[i])
		var art:=PixelFinish(design,catalog,atlas)
		group_sheet.blit_rect(art,Rect2i(0,0,128,128),Vector2i(i*128,0))
	group_sheet.save_png(OS.get_temp_dir().path_join("heraldry-fitted-groups.png"))
	var sheet:=Composer.blank(Vector2i(128*6,128*5))
	var samples:=["John de Vaux","John de Beauchamp","France ancienne","England",
		"Scrope and Grosvenor dispute","Per fess wavy (study)","Lion rampant guardant (study)",
		"Tierced in pall (study)","Vavassor","Papellony alternate (study)",
		"Lion couchant (study)","Cross flory (study)","Quarterly (study)",
		"William Marshal","Dauphin of France","Masoned (study)",
		"Cross patonce (study)","Fretty (study)","Gyronny of eight (study)",
		"Three boar heads (study)","Griffin segreant (study)","Bordure (study)",
		"Barry bendy (study)","Per pale (study)","Inescutcheon (study)",
		"England","Cross (study)","Lion sejant (study)","Vair","Scotland"]
	var tile:=0
	for ref in catalog.references:
		var png:=Composer.png(ref.design,catalog,atlas)
		var image:=Image.new()
		check(image.load_png_from_buffer(Marshalls.base64_to_raw(png))==OK,"Bad PNG "+str(ref.id))
		check(image.get_used_rect().has_area(),"Empty render "+str(ref.id))
		if tile<30 and str(ref.name) in samples:
			sheet.blit_rect(image,Rect2i(0,0,128,128),Vector2i(tile%6,tile/6)*128)
			tile+=1
	sheet.save_png(OS.get_temp_dir().path_join("knight-arms-contact.png"))
	var editor=Studio.new()
	root.add_child(editor)
	editor.open(Studio.random_project(),false)
	await process_frame
	check(editor.tabs.get_tab_count()==3,"Unexpected studio tabs")
	for i in 3:
		check(editor.tabs.get_tab_title(i)==["Pattern","Charge","Colors"][i],"Unexpected tab title")
	for pair in [["christian","latin-cross"],["latin cross","latin-cross"],
		["fasces","reference-fasces"],["borejko","boreyko"]]:
		editor.searches.charge.text=pair[0]
		editor._populate_gallery("charge",editor.charge_rows)
		check(editor.visible_rows.charge.size()==1 and editor.visible_rows.charge[0].id==pair[1],
			"Charge search failed: "+pair[0])
	editor.searches.charge.text=""
	editor._populate_gallery("charge",editor.charge_rows)
	editor._set_pixel_mode(true)
	check(editor.pixel_mode and editor.pixel_atlas!=null,"Pixel preview failed")
	editor._set_pixel_mode(false)
	var legacy:=Studio.random_project()
	legacy.advanced=catalog.references[0].design.duplicate(true)
	var saved:=Studio.render_arms(legacy)
	editor.close()
	await process_frame
	var restored=Studio.new()
	root.add_child(restored)
	restored.open(saved.project,false,saved)
	await process_frame
	check(restored.payload.png==saved.png,"Saved composition changed on opening")
	restored.lists.pattern.item_selected.emit(1)
	await process_frame
	await process_frame
	check(not restored.payload.project.has("advanced"),"Basic edits must replace old compositions")
	restored.close()
	await process_frame
	await process_frame
	print("Rendered ",catalog.references.size()," reference designs. Contact sheet saved. Failures ",failures)
	quit(0 if failures==0 else 1)
