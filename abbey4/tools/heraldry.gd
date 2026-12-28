extends SceneTree

const Arms = preload("res://heraldry.gd")
const Rig = preload("res://wardrobe.gd")
var errors := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	current_scene.open_destination("expedition")
	await process_frame
	var demo = current_scene.active
	demo.store.directory = "user://heraldry-test"
	demo._choose_knight(1)
	var creator = demo.stage
	await process_frame
	check(Arms.profile_id({"crest":""})=="" and creator._crest=="" and creator._studio_button.visible,"Studio without preset choices")
	creator._crest="moon"
	creator._refresh_arms()
	creator._portrait.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var folder := OS.get_environment("TEMP")
	root.get_texture().get_image().save_png(folder.path_join("knight-creator.png"))
	var before: Dictionary=creator._appearance()
	creator._roll_appearance()
	check(before!=creator._appearance(),"Rolled appearance")
	check(creator.get_child(1).get_combined_minimum_size().y <= 720, "Creator fits screen")
	creator.seed_override = "42"
	creator._confirm({})
	await process_frame
	await process_frame
	demo.stage.skip_button.pressed.emit()
	await process_frame
	await process_frame
	check(demo.run.profile.crest == "moon" and demo.inventory.appearance.crest == "moon", "New run")
	demo.teleport("creator")
	await process_frame
	check(demo.stage._crest=="moon", "Reopen creator")
	demo.stage._crest="keep"
	demo.stage._confirm({})
	await process_frame
	await process_frame
	demo._resume_slot(1)
	await process_frame
	await RenderingServer.frame_post_draw
	check(demo.run.profile.crest == "keep" and demo.stage.knight.look.crest == "keep", "Resumed town")
	var rig := Rig.new()
	var look:=Rig.DEFAULT.duplicate()
	look.surcoat=true
	look.left_arm="wooden_shield"
	check(demo.inventory.equip_studio(look) and demo.checkpoint(), "Equip surcoat through inventory")
	demo._enter_floor(0)
	await process_frame
	var game=demo.stage
	game.paused=false
	game.direction=Vector2.DOWN
	game.mouse_in_window=false
	game.settings.distance=10.
	game.zoom_distance=-1.
	game.settings.brightness=1.
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	check(game.painting.knight.look.crest=="keep", "Crest survives Sprite Studio and dungeon entry")
	root.get_texture().get_image().save_png(folder.path_join("knight-crest-floor.png"))
	for id in demo.inventory.ITEMS:
		if not demo.inventory.owns(id): demo.inventory.add_to_backpack(id)
	current_scene.equipment.open(demo.inventory,false,{"food":2,"fuel":1})
	await process_frame
	await RenderingServer.frame_post_draw
	var art=current_scene.equipment.item_art
	check(current_scene.equipment.body_cells.left_arm.icon==art.icon("wooden_shield"),"Equipment icon")
	for id in demo.inventory.ITEMS.keys()+["food","fuel"]:
		check(art.icon(id)!=null,"Inventory image "+id)
	root.get_texture().get_image().save_png(folder.path_join("knight-crest-gear.png"))
	current_scene.equipment.close()
	var proof := Image.create_empty(570,318,false,Image.FORMAT_RGBA8)
	proof.fill(Color("1d1b19"))
	var row := 0
	for id in Arms.HOUSES:
		var icon: Image = Arms.design(id).icon.get_image()
		proof.blit_rect_mask(icon,icon,icon.get_used_rect(),Vector2i(10,row*106+12))
		var padded:=Image.create_empty(64,64,false,Image.FORMAT_RGBA8)
		padded.blit_rect(icon,icon.get_used_rect(),Vector2i(13,11))
		check(Arms.from_image(padded).shield.get_data()==Arms.from_image(icon).shield.get_data(),"Transparent padding")
		rig.look.surcoat = true
		rig.look.crest = id
		check(rig.surcoat_dye()==Arms.design(id).dye,"Match cloth to field")
		var col:=0
		for heading in [2,1,0,4,5,6]:
			rig.render("Idle",0,heading)
			var fine:=rig.fine_pixels()
			proof.blit_rect_mask(fine,fine,Rect2i(104,86,80,104),Vector2i(84+80*col,106*row))
			col+=1
		row+=1
	proof.resize(1140,636,Image.INTERPOLATE_NEAREST)
	proof.save_png(folder.path_join("knight-heraldry.png"))
	for hand in ["left_arm","right_arm"]:
		for item in ["shield","wooden_shield","buckler",""]:
			rig.look = Rig.DEFAULT.duplicate()
			if hand=="right_arm": rig.look.left_arm="sword"
			rig.look[hand]=item
			rig.look.surcoat=item==""
			for clip in ["Walk","Guard","Across"]:
				for heading in 8:
					rig.look.crest="cross"
					rig.render(clip,3,heading)
					var a:=rig.pixels.get_data()
					var spec: PackedByteArray=rig.relief.get_data()
					rig.look.crest="keep"
					rig.render(clip,3,heading)
					check(spec==rig.relief.get_data(),"Surface changed")
					var visible: bool=item=="" or (item!="buckler" and heading<=4)
					check((a!=rig.pixels.get_data())==visible,"%s %s %s %d" % [hand,item,clip,heading])
	# Compare the painted panel against an unmarked surcoat of the same dye.
	rig.look=Rig.DEFAULT.duplicate()
	rig.look.merge({"surcoat":true,"right_arm":"","left_arm":"","head":""},true)
	for heading in 8:
		rig.look.crest=""
		rig.render("Idle",0,heading)
		var plain:=rig.pixels.duplicate() as Image
		rig.look.crest="cross"
		rig.render("Idle",0,heading)
		var center:=rig.ANCHOR+Vector2i(rig.j.torso.round())
		var count:=0
		for x in range(-6,7):
			for y in range(-4,5):
				var p:=center+Vector2i(x,y)
				if plain.get_pixelv(p)==rig.pixels.get_pixelv(p): continue
				if heading<=4: check(y>=-2,"Front crest clears visor")
				count+=1
				if heading in [0,4]: check(x*rig.j.fore.x>0,"Paint crossed the side seam")
		check(count>0,"Front or back panel at heading %d" % heading)
	print("Heraldry errors: ", errors)
	quit(1 if errors else 0)
