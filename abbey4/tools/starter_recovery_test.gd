extends SceneTree

const Store=preload("res://expedition/run_store.gd")
const Gear=preload("res://equipment_data.gd")
const Recovery=preload("res://health_recovery.gd")
const Cloth=preload("res://natural_cloth.gd")
const Arms=preload("res://heraldry.gd")
const Studio=preload("res://heraldry_studio.gd")
const Rig=preload("res://wardrobe.gd")
const Icons=preload("res://item_icons.gd")
const KIT={"under":"tunic","outer":"plain_surcoat","cape":"","padding":"","mail_layer":"mail","hood":"","coif_layer":"coif","head":"nasal","chest":"","right_arm":"sword","left_arm":"wooden_shield"}
const RED=Color("#b93232")
const BLUE=Color("#335ab8")
const WHITE=Color("#e2d5ad")

var failures:=0

func check(ok:bool, description:String)->void:
	print("PASS " if ok else "FAIL ",description)
	if not ok: failures+=1

func _initialize()->void:
	run.call_deferred()

func project(pattern:String,charge:="latin-cross")->Dictionary:
	return {"name":"Starter audit","pattern":pattern,"charge":charge,
		"colors":{"field":"#"+RED.to_html(false),"pattern":"#"+BLUE.to_html(false),"third":"#68a04b","charge":"#"+WHITE.to_html(false),"outline":"#251f1b"}}

func kit_matches(gear:Gear)->bool:
	return gear.body==KIT and gear.backpack==["torch","food"] and gear.torch_count()==1 and gear.condition_of("torch")==1. and gear.gold==10 and gear.accessories.is_empty() and gear.materials.is_empty() and gear.gear_reserves.is_empty() and gear.legal_loadout()

func capture(words:String)->void:
	if DisplayServer.get_name()=="headless":return
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("starter-kit-"+words+".png"))

func run()->void:
	var store:=Store.new()
	var data:=store.new_run(1,42,{"name":"Martin"})
	var gear:=Gear.new()
	Store.restore_inventory(gear,data.inventory)
	check(kit_matches(gear) and data.food==1 and data.fuel==0 and data.potion==0 and data.barrier==65.,"Fresh run owns exactly the new seven equipped items, torch, ration and ten gold")
	check(Gear.new().body.head=="helmet" and Gear.new().body.chest=="chestplate" and Gear.new().body.left_arm=="shield","Standalone Dungeon Demo defaults remain independent")
	var starter_colors:Dictionary={}
	for i in 128:
		var candidate:Dictionary=store.new_run(1,42,{})
		starter_colors[candidate.inventory.appearance.cloth.to_html(false)]=true
	check(starter_colors.size()==Cloth.SWATCHES.size() and Cloth.SWATCHES.all(func(c):return starter_colors.has(c)),"Fresh tunic chooses among all and only the natural cloth colours")
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	var correct:=true
	for pattern in ["plain","pale","fess"]:
		for i in 32:
			var c:=Arms.starter_surcoat_color({"arms":{"project":project(pattern)}},rng,Color.WHITE)
			correct=correct and c==Arms._subdued(RED)
	check(correct,"Solid and narrow-band backgrounds use the dominant field, not the charge or its ink")
	var ties_correct:=true
	for pattern in ["perpale","perfess","chequy"]:
		var seen:Dictionary={}
		for i in 64:
			var c:=Arms.starter_surcoat_color({"arms":{"project":project(pattern)}},rng,Color.WHITE)
			seen[c]=true
		ties_correct=ties_correct and seen.size()==2 and seen.has(Arms._subdued(RED)) and seen.has(Arms._subdued(BLUE))
	check(ties_correct,"Balanced vertical, horizontal and checker fields choose both of their tinctures over repeated fresh rolls")
	var preset:=Arms.starter_surcoat_color({"crest":"moon"},rng,Color.WHITE)
	check(preset==Arms.FIELDS.moon,"Legacy preset fields use their own actual base pigment")
	var advanced:=project("plain")
	advanced.advanced={"field":{"kind":"solid","colors":["#335ab8"]},"layers":[{"type":"ordinary","kind":"chief","color":"#b93232"}]}
	check(Arms.starter_surcoat_color({"arms":{"project":advanced}},rng,Color.WHITE).is_equal_approx(Arms._subdued(BLUE)),"Imported design excludes the overlaid ordinary and chooses the actual field")
	gear.appearance.cloth=Color("69503a")
	gear.appearance.surcoat_color=Arms._subdued(BLUE)
	var rig:=Rig.new()
	rig.look.merge(gear.appearance,true)
	rig.equip(gear.body)
	check(rig.surcoat_dye()==gear.appearance.surcoat_color and rig.look.cloth==Color("69503a") and rig.look.plain_surcoat and rig.has_coif() and rig.has_mail(),"Wardrobe retains separate tunic and plain surcoat colors with both armor layers")
	var icons:=Icons.new()
	icons.configure(rig.look)
	var blue_icon:=icons.icon("plain_surcoat").get_image().get_data()
	rig.look.cloth=Color("7a3731")
	icons.configure(rig.look)
	check(icons.icon("plain_surcoat").get_image().get_data()==blue_icon,"Tunic hue change cannot recolor the separate plain surcoat icon")
	rig.look.surcoat_color=Arms._subdued(RED)
	icons.configure(rig.look)
	check(icons.icon("plain_surcoat").get_image().get_data()!=blue_icon,"Surcoat hue participates in icon invalidation")
	rig.look.erase("surcoat_color")
	check(rig.surcoat_dye()==rig.look.cloth,"Legacy plain-surcoat appearance still falls back to cloth dye")

	var legacy:=Gear.new()
	Store.restore_inventory(legacy,{"gold":20})
	check(not legacy.owns("torch") and not legacy.owns("surcoat"),"Earlier saves without the gifts stay untouched")
	gear.set_condition("torch",.42,false)
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(gear))
	check(restored.torch_count()==1 and restored.backpack.count("food")==1 and restored.body==KIT and restored.appearance==gear.appearance and is_equal_approx(restored.condition_of("torch"),.42),"Restoring a save neither rerolls dyes nor duplicates/refills starter items")
	var reroll:=Rig.DEFAULT.duplicate()
	reroll.cloth=Color("ad9160")
	check(restored.equip_studio(reroll) and restored.appearance.surcoat_color==reroll.cloth,"Explicit admin reroll updates both live cloth dyes rather than leaving a stale merged starter pigment")
	Store.restore_inventory(legacy,{"body":{"head":"helmet","chest":"chestplate","right_arm":"sword","left_arm":"shield"},"gold":20,"backpack":["torch","surcoat"]})
	check(legacy.body.head=="helmet" and legacy.body.chest=="chestplate" and legacy.body.left_arm=="shield" and legacy.gold==20 and legacy.backpack==["torch","surcoat"],"Legacy saved expedition survives without any kit replacement")

	var regen:=Recovery.new()
	var hp:=40
	for i in 99: hp=regen.advance(hp,.1)
	check(hp==40,"No recovery before ten seconds of active time")
	hp=regen.advance(hp,.1)
	check(hp==41,"Only one HP restored after ten seconds")
	for i in 70: hp=regen.advance(hp,.1)
	hp=30
	for i in 99: hp=regen.advance(hp,.1)
	check(hp==30,"Taking damage restarts the healing clock")
	hp=regen.advance(hp,.1)
	check(hp==31,"Recovery can resume after the damage-free interval")
	regen.reset()
	check(regen.advance(1,180.)==1,"Large render/loading delta does not accrue frozen time")
	for i in 200: hp=regen.advance(0,.1)
	check(hp==0,"Passive recovery cannot resurrect the player")
	for i in 200: hp=regen.advance(100,.1)
	check(hp==100 and regen.advance(99,.1)==99,"Full health cannot bank healing")
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	flow.tuning.values.godmode=false
	demo.store.directory="user://starter-recovery-regression"
	var payload:=Studio.render_arms(project("perpale"))
	demo.selected_profile={"name":"Martin","cognomen":"The Brave","arms":payload}
	demo._choose_knight(1)
	await process_frame
	demo.stage.seed_override="42"
	demo.stage._name_edit.text="Martin"
	demo.stage._confirm({})
	await process_frame
	await process_frame
	demo.stage.skip_button.pressed.emit()
	await process_frame
	await process_frame
	check(kit_matches(demo.inventory) and demo.run.profile.name=="Martin" and demo.run.food==1 and demo.inventory.appearance.crest==Arms.profile_id(demo.run.profile) and not demo.inventory.appearance.crest.is_empty(),"Live Creator confirmation supplies exact gear and carries chosen crest into heraldic wooden shield")
	var chosen:Color=demo.inventory.appearance.surcoat_color
	check(chosen in [Arms._subdued(RED),Arms._subdued(BLUE)],"Live kit takes one of the selected equal arms field colors")
	await capture("town")
	flow.equipment.open(demo.inventory,false,demo.supplies())
	await process_frame
	check(flow.equipment.visible and flow.equipment.body_cells.outer.item_id=="plain_surcoat" and flow.equipment.body_cells.left_arm.item_id=="wooden_shield" and flow.equipment.knight.surcoat_dye()==chosen,"Actual Equipment menu shows layered plain and heraldic starter items")
	await capture("equipment")
	flow.equipment.hide()
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.inventory.body==KIT and saved.inventory.appearance.surcoat_color==chosen and saved.food==1,"Actual saved run retains both cloth colors and one ration")
	demo._resume_slot(demo.run.slot)
	await process_frame
	check(kit_matches(demo.inventory) and demo.inventory.appearance.surcoat_color==chosen,"Actual resume preserves starter kit without regranting or rerolling")

	demo.set_process(false)
	demo.run.hp=67
	demo.surface_recovery.reset()
	for i in 100: demo._process(.1)
	check(demo.run.hp==68,"Live town play restores one HP in ten seconds")
	demo.pause_stage()
	for i in 200: demo._process(.1)
	check(demo.run.hp==68,"Paused expedition does not heal")
	demo.resume_stage()
	demo._show_armorer()
	for i in 200: demo._process(.1)
	check(demo.run.hp==68,"A paused town shop does not heal")
	demo._leave_supplies()
	demo._enter_floor(0)
	# Accommodate asynchronous floor transition implementations.
	for i in 240:
		if demo._in_floor(): break
		await process_frame
	check(demo._in_floor(),"Live descent enters a dungeon floor")
	if not demo._in_floor():
		quit(failures+1)
		return
	var dungeon=demo.stage
	dungeon.set_process(false)
	dungeon.set_physics_process(false)
	dungeon.hp=50
	dungeon.health_recovery.reset()
	# A stationary READY pose uses the same real physics path while avoiding
	# enemy strikes and their random timing during this regression.
	dungeon.phase=dungeon.Phase.READY
	dungeon.paused=false
	for i in 600: dungeon._physics_process(1./60.)
	check(dungeon.hp==51,"Live dungeon physics recovers one HP in ten seconds")
	dungeon.paused=true
	for i in 1200: dungeon._physics_process(1./60.)
	check(dungeon.hp==51,"Paused dungeon physics cannot heal")
	dungeon.paused=false
	dungeon.hp=0
	dungeon.phase=dungeon.Phase.DEAD
	for i in 100: dungeon._physics_process(.1)
	check(dungeon.hp==0,"Dungeon death cannot heal")
	dungeon.hp=51
	dungeon.phase=dungeon.Phase.READY
	check(demo.checkpoint() and demo.store.load_slot(demo.run.slot).hp==51,"Recovered HP persists in the normal checkpoint")
	print("Starter/recovery failures ",failures)
	quit(failures)
