extends SceneTree

# Actual fresh-expedition Creator. Compare the three visible sprite strips
# with an independent, ordinary gameplay Wardrobe using the shared mapping.
const Creator=preload("res://character_creator.gd")
const Rig=preload("res://wardrobe.gd")
const Menu=preload("res://menu_theme.gd")
var checks:=0
var failures:=0
var confirmed:Dictionary={}
func check(ok:bool,description:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",description)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func frame()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func capture(path:String)->void:
	if DisplayServer.get_name()!="headless":
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(path))==OK,"Saved actual view "+path)
func valid_geometry(creator:Control)->bool:
	var visible:=creator.get_global_rect()
	var portrait:Rect2=creator._portrait.get_global_rect()
	var sprites:Rect2=creator._sprite_preview.get_global_rect()
	var title:Rect2=creator._identity_title.get_global_rect()
	var save:Rect2=creator._continue.get_global_rect()
	var native_size:=Vector2(Creator.PREVIEW_CELL.x*3,Creator.PREVIEW_CELL.y)*2.
	var fits:bool=visible.encloses(title) and visible.encloses(portrait) and visible.encloses(sprites) and visible.encloses(save) and sprites.position.y>=portrait.end.y and sprites.end.y<save.position.y and sprites.size==native_size and is_equal_approx(sprites.get_center().x,portrait.get_center().x)
	for key in creator._choices:
		var selection:Rect2=creator._choices[key].get_global_rect()
		fits=fits and visible.encloses(selection) and not selection.intersects(sprites) and not selection.intersects(portrait)
	return fits and visible.encloses(creator._seed_field.get_global_rect())
func exact_gameplay_sprites(creator:Control)->bool:
	var actual:Image=creator._sprite_preview.texture.get_image()
	var model:=Rig.new()
	Creator.apply_features(model.look,creator._appearance())
	model.equip({"under":"tunic"})
	var clip:=Rect2i(Rig.ANCHOR-Creator.PREVIEW_FOOT,Creator.PREVIEW_CELL)
	var raw:Array=[]
	for i in [0,1,2]:
		model.render("Idle",0,[6,2,7][i])
		if not clip.encloses(model.pixels.get_used_rect()):return false
		var bytes:=model.pixels.get_region(clip).get_data()
		if bytes!=actual.get_region(Rect2i(Vector2i(i*Creator.PREVIEW_CELL.x,0),Creator.PREVIEW_CELL)).get_data():return false
		raw.append(bytes)
	return raw[0]!=raw[1] and raw[1]!=raw[2] and raw[2]!=raw[0]
func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await frame()
	var flow=current_scene
	flow.open_destination("expedition")
	await frame()
	var demo=flow.active
	demo.store.directory="user://creator-live-preview-audit-"+str(Time.get_ticks_usec())
	demo.selected_profile={"name":"John","cognomen":"The Brave","appearance":{"skinTone":"lightest","hairstyle":"short","hairColor":"brown","beard":"none"}}
	demo._choose_knight(1)
	await frame()
	var creator:Control=demo.stage
	check(creator._identity_title.text=="Sir John the Brave" and creator._identity_title.get_theme_font("font")==Menu.HEADER and creator._identity_title.get_theme_color("font_color")==Creator.GOLD,"Golden title is the live Sir John the Brave header")
	check(creator.find_children("*","Label",true,false).all(func(label):return label.text!="Character Creator"),"Literal menu title removed")
	check(valid_geometry(creator),"Native header, fields, portrait, sprites and Save fit without overlap")
	check(exact_gameplay_sprites(creator),"Initial N, S and NE sprites are exact plain-tunic native gameplay pigment")
	await capture("creator-live-preview-john.png")
	var preceding:PackedByteArray=creator._sprite_preview.texture.get_image().get_data()
	for choice:Array in [["skinTone",2],["hairColor",5],["beard",2],["hairstyle",2]]:
		var input:OptionButton=creator._choices[choice[0]]
		input.select(choice[1]);input.item_selected.emit(choice[1])
		await frame()
		var current:PackedByteArray=creator._sprite_preview.texture.get_image().get_data()
		check(preceding!=current and exact_gameplay_sprites(creator),"Actual "+choice[0]+" selection updates the three exact sprite poses")
		preceding=current
	creator._choices.hairstyle.select(1);creator._choices.hairstyle.item_selected.emit(1)
	await frame()
	check(exact_gameplay_sprites(creator),"Portrait-only Long maps to real current game hair without fabricated sprite")
	creator._name_edit.text="Alfred";creator._name_edit.text_changed.emit("Alfred")
	creator._cognomen.text="The Brave";creator._refresh_identity_title()
	check(creator._identity_title.text=="Sir Alfred the Brave" and creator._name_edit.text=="Alfred" and creator._cognomen.text=="The Brave","Live name changes without altering the editable data")
	creator._roll_cognomen()
	check(creator._identity_title.text.begins_with("Sir Alfred ") and creator._identity_title.text.to_lower().ends_with(creator._cognomen.text.to_lower()),"Actual cognomen dice updates displayed title")
	if DisplayServer.get_name()!="headless":
		root.size=Vector2i(1024,576)
		await create_timer(.12).timeout
		await frame()
		check(valid_geometry(creator),"Small window preserves logical native pose strip and available controls")
		await capture("creator-live-preview-small.png")
		root.size=Vector2i(1280,720)
		await frame()
	await capture("creator-live-preview-alfred.png")
	creator.character_confirmed.connect(func(profile:Dictionary):confirmed=profile)
	creator.seed_override="42"
	creator._submit()
	check(confirmed.get("name","")=="Alfred" and not confirmed.get("cognomen","").begins_with("Sir") and confirmed.get("appearance",{}).get("skinTone")=="darkest","Confirmation keeps unprefixed actual profile and selected appearance")
	await frame()
	check(demo.run.get("profile",{}).get("name")=="Alfred" and demo.run.get("seed",0)==42,"Fresh actual expedition saves exact name and seed, never honorific")
	print("Creator live preview audit: ",checks," checks, ",failures," failures")
	quit(failures)
