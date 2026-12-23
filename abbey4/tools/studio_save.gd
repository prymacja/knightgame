extends SceneTree

func _initialize() -> void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://studio-save-test"
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	demo.pause_stage()
	demo._open_settings(true)
	var menu=flow.tuning
	menu.open_studio()
	await process_frame
	var editor=menu.studio
	var look: Dictionary=editor.model.look
	look.merge({"head":"coif","chest":"mail","tunic":true,"surcoat":true,"cloth":Color("783547"),
		"skin":2,"hair_color":Color("302118"),"right_arm":"mace","left_arm":"lantern"},true)
	var slot: int=demo.run.slot
	editor.save_and_equip()
	await process_frame
	var gear=demo.inventory
	var ok: bool=menu.studio==null and gear.can_attack() and gear.has_torch_equipped() and not gear.can_guard()
	for item in ["helmet","chestplate","sword","shield"]:
		ok=ok and gear.backpack.count(item)==1
	menu.hide()
	demo.resume_stage()
	demo._resume_slot(slot)
	await process_frame
	var game=demo.stage
	game._process(0.)
	await RenderingServer.frame_post_draw
	var actual: Dictionary=game.painting.knight.look
	for key in ["skin","cloth","hair_color","surcoat","tunic","right_arm","left_arm"]:
		ok=ok and actual[key]==look[key]
	ok=ok and actual.head=="" and actual.coif_layer=="coif" and actual.chest=="" and actual.mail_layer=="mail"
	demo.pause_stage()
	demo._open_settings(true)
	menu.open_studio()
	ok=ok and menu.studio.model.look==actual
	menu.studio.model.look.head=""
	menu.escape()
	ok=ok and demo.inventory.body.coif_layer=="coif" and demo.inventory.body.head==""
	print("PASS " if ok else "FAIL ","studio equipment, reload, rendered appearance and cancel")
	quit(0 if ok else 1)
