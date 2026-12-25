extends SceneTree

const Store=preload("res://expedition/run_store.gd")
const Rig=preload("res://wardrobe.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const Preview=preload("res://studio_appearance.gd")
var checks:=0
var failures:=0
var graphical:=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",msg)
func frames()->void:
	await process_frame;await process_frame
func clean(rig:RefCounted)->bool:
	return not rig.lantern_mounted and Preview.ACCESSORY_KEYS.all(func(k):return not rig.look.has(k))
func choose(picker:OptionButton,index:int)->void:
	picker.select(index);picker.item_selected.emit(index)
func press(root_node:Node,caption:String)->bool:
	for button in root_node.find_children("*","Button",true,false):
		if button.text==caption and button.is_visible_in_tree():button.pressed.emit();return true
	return false
func snap(name:String)->void:
	if not graphical:return
	await frames();await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("studio-no-accessories-"+name+".png"))==OK,"actual visible "+name)
func test_pose(rig:RefCounted,reference:RefCounted)->bool:
	for h in range(8):
		for pose in [["Idle",0],["Walk",3],["AtEase",0]]:
			rig.render(pose[0],pose[1],h,0.);reference.render(pose[0],pose[1],h,0.)
			if rig.pixels.get_data()!=reference.pixels.get_data() or rig.relief.get_data()!=reference.relief.get_data() or rig.mounted_wick.is_finite() or rig.neckwear_visible():return false
	return true
func run()->void:
	graphical=DisplayServer.get_name()!="headless"
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://studio-accessories-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();demo._enter_floor(0);await frames()
	var live=demo.stage
	var inventory=demo.inventory
	var menu=flow.tuning
	for slot in inventory.body:inventory.body[slot]=""
	inventory.body.under="tunic";inventory.body.right_arm="sword"
	inventory.accessories.assign(["lantern","cross_gold","ring_gold"])
	inventory.set_condition("lantern",.74,false);inventory.lantern_enabled=true
	live.direction=Vector2.DOWN;live.mouse_in_window=false
	demo.pause_stage();check(demo.checkpoint(),"fixture checkpoint with mounted lantern and separate accessory cross/ring")
	var original_run:Dictionary=demo.run.duplicate(true)
	var original_inv:Dictionary=Store.export_inventory(inventory).duplicate(true)
	var saved_path:String=demo.store._path(demo.run.slot)
	var saved_bytes:=FileAccess.get_file_as_bytes(saved_path)
	var original_stage:int=live.get_instance_id()
	# Compare production art with its actual accessory inventory still intact.
	var gameplay:=Rig.new();gameplay.look.merge(inventory.appearance,true);gameplay.equip(inventory.body,inventory.accessories);gameplay.lantern_lit=true;gameplay.render("Idle",0,2)
	check(gameplay.mounted_wick.is_finite() and gameplay.cross_visible(),"production rig visibly wears accessories")
	var live_pigment:=gameplay.pixels.get_data();var live_material:PackedByteArray=gameplay.relief.get_data()
	demo._open_settings(true);menu.open_studio();await frames()
	var editor=menu.studio;editor.set_process(false);editor.playing=false;editor.turning=false
	check(clean(editor.model) and editor.model.look.right_arm=="sword" and editor.model.look.tunic,"First actual Studio opening excludes accessory items, retains body and held gear")
	check(not editor.options.left_arm.is_item_disabled(editor.option_values.left_arm.find("lantern")) and not editor.options.left_arm.is_item_disabled(editor.option_values.left_arm.find("torch")),"No disabled held-light selectors due to original mounted accessory")
	var expected:=Rig.new();expected.look.merge(inventory.appearance,true);expected.equip(inventory.body);expected.lantern_lit=true
	check(test_pose(editor.model,expected),"Every heading in Idle, Walk, AtEase matches independently rendered accessory-free body and hands")
	editor.clip="Idle";editor.heading=2;editor.direction.select(2);editor.clock=0.;editor._process(0.)
	await snap("studio")
	# Studio programmatic/remembered appearance cannot resurrect accessories.
	editor.model.look.cross_pendant="gold";editor.model.look.gem_pendant="pendant_gold_ruby";editor.model.lantern_mounted=true
	editor._process(0.)
	check(clean(editor.model) and not editor.model.mounted_wick.is_finite() and not editor.model.neckwear_visible(),"Stale rendered preview definitively clears all accessory fields")
	check(press(editor,"Test"),"Actual Test entry")
	await frames();var area=menu.studio_test;area.set_physics_process(false)
	check(clean(area.preview_model) and test_pose(area.preview_model,expected),"Detached Test copy has no accessories and exact original clothing/hand pigment and material")
	await snap("test")
	check(press(area,"Return to Studio"),"Return to original editor")
	await frames()
	choose(editor.options.left_arm,editor.option_values.left_arm.find("lantern"));editor._process(0.)
	check(editor.model.look.left_arm=="lantern" and editor.model.look.right_arm=="sword" and not editor.model.lantern_mounted and editor.model.lantern_lit and not editor.model.wicks.is_empty(),"Physically held lantern can be selected and visibly lights without accessory")
	await snap("handheld-lantern")
	check(press(editor,"Test"),"Held lamp Test entry")
	await frames();area=menu.studio_test;area.set_physics_process(false);area.preview_model.render("Idle",0,2,0.)
	check(clean(area.preview_model) and area.preview_model.look.left_arm=="lantern" and not area.preview_model.wicks.is_empty(),"Held lantern remains visible in actual detached Test")
	check(press(area,"Return to Studio"),"Return from held lamp test")
	await frames()
	# Intrinsic cassock decoration must remain part of the garment.
	editor.layer_selectors.male_body.select_layer("garment","cassock");editor._process(0.)
	var garment:=Rig.new();garment.look=editor.model.look.duplicate(true);garment.lantern_lit=editor.model.lantern_lit;garment.render("Idle",0,2,editor.flame_clock)
	check(editor.model.garment_id()=="cassock" and clean(editor.model) and editor.model.pixels.get_data()==garment.pixels.get_data(),"Integral cassock cross retained by unchanged garment painter")
	await snap("cassock")
	# Reopen keeps ordinary edited outfit without the discarded accessories.
	editor.model.look.gem_pendant="pendant_rope_ruby";editor.model.lantern_mounted=true
	editor.wardrobe_looks["angel"]={"cross_pendant":"silver","gem_pendant":"pendant_gold_sapphire"}
	menu.close_studio();await frames()
	check(not menu.studio_setup.has("lantern_mounted") and not menu.studio_setup.model_look.has("gem_pendant") and menu.studio_setup.wardrobe_looks.angel.is_empty(),"Detached setup stores no accessory appearance, even inactive body snapshots")
	menu.open_studio();await frames();editor=menu.studio
	check(clean(editor.model) and editor.model.look.garment=="cassock" and editor.model.look.left_arm=="lantern","Actual reopen recalls ordinary garment and held lantern only")
	check(press(editor,"Return to game"),"Actual return to live game")
	check(demo.stage.get_instance_id()==original_stage and Store.export_inventory(inventory)==original_inv and demo.run==original_run and FileAccess.get_file_as_bytes(saved_path)==saved_bytes,"Original stage, run, equipment, accessories, switch, fuel and save preserved byte-for-byte")
	gameplay.equip(inventory.body,inventory.accessories);gameplay.render("Idle",0,2,0.)
	check(gameplay.pixels.get_data()==live_pigment and gameplay.relief.get_data()==live_material,"Resumed actual inventory projects exact original accessory pigment and material")
	# Different necklace type, and detached copy called on a legacy source.
	demo.pause_stage();demo._open_settings(true);menu.studio_setup={}
	inventory.accessories.assign(["pendant_gold_ruby","lantern"]);menu.open_studio();await frames();editor=menu.studio
	check(clean(editor.model) and editor.model.look.right_arm=="sword","Real fresh Studio with gem pendant and lamp also removes both")
	var old:=Rig.new();old.equip(inventory.body,inventory.accessories)
	var direct:=Area.new();direct.configure_preview(old,"male",{})
	check(old.lantern_mounted and old.look.gem_pendant=="pendant_gold_ruby" and clean(direct.preview_model),"Direct Test factory copies rather than mutating legacy source model")
	direct.free();menu.close_studio();await frames()
	# Legacy detached setup migration keeps non-accessory state and the
	# real held lamp lit/off flag (the old mounted flag is disregarded).
	var legacy:Dictionary=menu.studio_setup.duplicate(true)
	legacy.model_look.cross_pendant="gold";legacy.model_look.gem_pendant="pendant_rope_onyx";legacy.lantern_mounted=true
	legacy.model_look.right_arm="lantern";legacy.lantern_lit=false
	var restored:=Studio.new();restored.restore_detached_setup(legacy);root.add_child(restored);await frames()
	check(clean(restored.model) and restored.model.look.right_arm=="lantern" and not restored.model.lantern_lit,"Legacy detached snapshot never revives accessory and keeps extinguished held lantern")
	restored.queue_free();await frames()
	print("Studio accessory audit: ",checks," checks, ",failures," failures")
	quit(failures)
