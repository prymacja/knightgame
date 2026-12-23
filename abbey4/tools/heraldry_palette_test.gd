extends SceneTree
const Studio=preload("res://heraldry_studio.gd")
const Arms=preload("res://heraldry.gd")
const Menu=preload("res://menu_theme.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func _initialize()->void:
	run.call_deferred()
func capture(name:String)->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))
func run()->void:
	var studio:=Studio.new()
	root.add_child(studio)
	studio.open(Arms.starter("cross"),false)
	studio.tabs.current_tab=2
	await process_frame
	await process_frame
	var aligned:=true
	var visible_count:=0
	var picker_x:float=-1.
	var no_bronze:=true
	for slot in Studio.SLOTS:
		var row:HBoxContainer=studio.color_rows[slot]
		var picker:ColorPickerButton=studio.pickers[slot]
		aligned=aligned and row.get_child(0).custom_minimum_size.x==124 and row.get_child_count()==13
		for i in range(2,row.get_child_count()):
			no_bronze=no_bronze and row.get_child(i).tooltip_text!="Bronze"
		if row.is_visible_in_tree():
			visible_count+=1
			if picker_x<0.:picker_x=picker.global_position.x
			aligned=aligned and absf(picker.global_position.x-picker_x)<1.
	check(no_bronze and studio.catalog.colors.size()==12,"Bronze swatch removed, existing stored catalog indices preserved")
	check(visible_count>=4 and aligned,"Every visible picker aligned at the same x coordinate")
	var no_tools:=true
	var palette_count:=0
	var chip_ok:=true
	for b in studio.find_children("*","Button",true,false):
		no_tools=no_tools and b.text not in ["48px preview","Credits"]
		for palette in Studio.PALETTES:
			if b.text!=palette[0]:continue
			palette_count+=1
			var im:Image=b.icon.get_image()
			chip_ok=chip_ok and im.get_size()==Vector2i(108,20)
			for i in 3:
				var origin:=Vector2i(i*36,0)
				chip_ok=chip_ok and im.get_pixelv(origin).a==0. and im.get_pixelv(origin+Vector2i(33,0)).a==0. and im.get_pixelv(origin+Vector2i(34,10)).a==0.
				chip_ok=chip_ok and im.get_pixelv(origin+Vector2i(18,10)).to_rgba32()==Color(studio.catalog.colors[palette[i+1]][1]).to_rgba32()
			for y in range(0,20,2):
				for x in range(0,108,2):
					var c:=im.get_pixel(x,y)
					for d in [Vector2i(1,0),Vector2i(0,1),Vector2i.ONE]:chip_ok=chip_ok and c==im.get_pixelv(Vector2i(x,y)+d)
	check(no_tools,"48px preview and Credits buttons absent")
	check(palette_count==Studio.PALETTES.size() and chip_ok,"Every template has three native pointed color chips with correct pigments and gaps")
	studio.draft.colors.field=studio.catalog.colors[11][1]
	studio._edit()
	await process_frame
	await process_frame
	check(studio.pickers.field.color.to_html(false)==Color(studio.catalog.colors[11][1]).to_html(false),"Existing Bronze projects remain editable with full color picker")
	for b in studio.find_children("*","Button",true,false):
		if b.text=="Royal":b.pressed.emit();break
	check(studio.draft.colors.field==studio.catalog.colors[3][1] and studio.draft.colors.pattern==studio.catalog.colors[0][1] and studio.draft.colors.charge==studio.catalog.colors[5][1],"Palette template still changes the correct three tinctures")
	studio.draft.colors.field="#913b31"
	studio.draft.colors.charge="#e2d5ad"
	studio._edit()
	await capture("heraldry-aligned-palettes.png")
	studio.queue_free()
	await process_frame
	var player_crest:PackedByteArray=Arms.design("cross").shield.get_data()
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	var designs:Dictionary={}
	for i in 3:
		var id:=Arms.town_crest(i,rng,["cross","keep","moon"][i])
		designs[id]=Arms.design(id).shield.get_data()
	var cache_count:=Arms._cache.size()
	rng.seed=5678
	var changed:=0
	for i in 3:
		var id:=Arms.town_crest(i,rng,["cross","keep","moon"][i])
		if Arms.design(id).shield.get_data()!=designs[id]:changed+=1
	check(designs.size()==3 and changed>=2,"Town knights get real randomized crest pigments at each entry")
	check(Arms._cache.size()==cache_count and Arms.design("cross").shield.get_data()==player_crest,"Town crest slots stay bounded and never mutate player crests")
	print("Heraldry palette audit: ",checks," checks; ",failures," failures")
	quit(failures)