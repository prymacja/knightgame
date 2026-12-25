extends SceneTree
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Icons=preload("res://item_icons.gd")
const Art=preload("res://garment_art.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
func _initialize()->void:run.call_deferred()
func snap(name:String,window:Window=null)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_temp_dir().path_join("knightgame-habits")
	DirAccess.make_dir_recursive_absolute(path)
	(root if window==null else window).get_texture().get_image().save_png(path.path_join(name+".png"))
func run()->void:
	var gear=Gear.new()
	var studio=preload("res://sprite_studio.gd").new()
	studio.model.look.head=""
	studio.model.look.chest=""
	studio.model.look.right_arm=""
	studio.model.look.left_arm=""
	root.add_child(studio)
	await process_frame
	await process_frame
	studio.clip="Idle"
	studio.heading=2
	studio.playing=false
	var male=studio.layer_selectors["male_body"]
	check(male.values_for("garment").filter(func(id):return str(id).begins_with("habit"))==["habit"],"One monk habit visible")
	check(Gear.SHOP_STOCK.filter(func(id):return str(id).begins_with("habit"))==["habit"] and Gear.registered_ids().filter(func(id):return str(id).begins_with("habit"))==["habit"],"Only one new shop/spawn habit")
	male.select_layer("garment","habit")
	var legacy=Rig.new()
	var legacy_f=Female.new()
	var canonical_f=Female.new()
	var icons=Icons.new()
	for dye in Gear.HABIT_COLORS:
		male.select_layer("habit_color",dye)
		check(studio.model.look.garment=="habit" and studio.model.look.habit_color==dye,"Canonical monk dye selection "+dye)
		check(gear.equip_studio(studio.model.look) and gear.body.under=="habit" and gear.appearance.habit_color==dye,"EQ stores one garment and dye "+dye)
		var restored=Gear.new()
		Store.restore_inventory(restored,Store.export_inventory(gear))
		check(restored.body.under=="habit" and restored.appearance.habit_color==dye,"Run save round trip "+dye)
		icons.configure(studio.model.look)
		check(icons.icon("habit").get_image().get_data()==Art.icon_image("habit_"+dye).get_data(),"Native EQ icon is identical "+dye)
		legacy.look=studio.model.look.duplicate(true)
		legacy.look.garment="habit_"+dye
		canonical_f.look.garment="nun_habit"
		canonical_f.look.habit_color=dye
		legacy_f.look=canonical_f.look.duplicate(true)
		legacy_f.look.garment="nun_habit_"+dye
		for heading in 8:
			for pose in [["Idle",0],["Walk",3],["Pray",0]]:
				studio.model.render(pose[0],pose[1],heading)
				legacy.render(pose[0],pose[1],heading)
				check(studio.model.pixels.get_data()==legacy.pixels.get_data() and studio.model.relief.get_data()==legacy.relief.get_data(),"Exact male art %s %s %s"%[dye,pose[0],heading])
				canonical_f.render(pose[0],pose[1],heading)
				legacy_f.render(pose[0],pose[1],heading)
				check(canonical_f.pixels.get_data()==legacy_f.pixels.get_data() and canonical_f.relief.get_data()==legacy_f.relief.get_data(),"Exact nun art %s %s %s"%[dye,pose[0],heading])
		await snap("monk-"+dye)
	icons.configure({"garment":"habit_black","habit_color":"brown"})
	check(icons.icon("habit").get_image().get_data()==Art.icon_image("habit_brown").get_data() and icons.icon("habit_black").get_image().get_data()==Art.icon_image("habit_black").get_data(),"Legacy worn robe never recolors separate canonical backpack item")
	var old=Gear.new()
	old.body.under="habit_black"
	old.add_to_backpack("habit_brown")
	old.add_to_backpack("habit_white")
	var old_restored=Gear.new()
	Store.restore_inventory(old_restored,Store.export_inventory(old))
	check(old_restored.body.under=="habit_black" and old_restored.owns("habit_brown") and old_restored.owns("habit_white"),"All three old owned robes preserved independently")
	studio.model.look.garment="habit_black"
	check(male.current_value("garment")=="habit" and male.current_value("habit_color")=="black","Legacy Studio look selects one garment and its original dye")
	male.open()
	await process_frame
	check(male.palettes.habit_color.row.visible and male.palettes.habit_color.quick.visible and not male.quick_dyers.cloth.visible and not male.dyers.cloth.get_parent().visible,"Popup and quick swatches replace generic clothing dye on habit")
	check(male.palettes.habit_color.row.get_index()==male.controls.garment.habit.get_index()+1,"Monk dye directly beneath monk habit")
	await snap("monk-dye-picker",male.popup)
	male.popup.hide()
	studio._set_body_type("female")
	var female=studio.layer_selectors["female_body"]
	check(female.values_for("garment")==["medieval_dress","fine_dress","nun_habit"],"One nun habit visible")
	female.select_layer("garment","nun_habit")
	for dye in Gear.HABIT_COLORS:
		female.select_layer("habit_color",dye)
		check(studio.female_model.look.garment=="nun_habit" and studio.female_model.look.habit_color==dye,"Canonical nun dye selection "+dye)
		await snap("nun-"+dye)
	female.open()
	await process_frame
	check(female.palettes.habit_color.row.get_index()==female.controls.garment.nun_habit.get_index()+1,"Nun dye directly beneath nun habit")
	await snap("nun-dye-picker",female.popup)
	female.popup.hide()
	studio.queue_free()
	await process_frame
	var eq=preload("res://equipment.gd").new()
	root.add_child(eq)
	eq.open(gear,false,{"food":2,"fuel":1,"potion":1})
	await process_frame
	await snap("monk-habit-eq")
	print("Habit palette audit: ",checks," checks, failures ",failures)
	quit(failures)
