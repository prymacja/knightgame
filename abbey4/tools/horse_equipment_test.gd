extends SceneTree

const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Natural=preload("res://natural_cloth.gd")
const HorseArt=preload("res://horse_gear_art.gd")
var checks:=0
var failures:=0

func check(ok:bool,words:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(words)

func _initialize()->void:
	run.call_deferred()

func frames(n:=2)->void:
	for i in n:await process_frame

func tap(code:int,ctrl:=false)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.ctrl_pressed=ctrl
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)

func point(c:Control)->Vector2:
	return c.get_global_transform_with_canvas()*(c.size*.5)

func mouse(at:Vector2,button:int,pressed:bool,ctrl:=false)->void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=button
	e.pressed=pressed
	e.ctrl_pressed=ctrl
	root.push_input(e,true)

func click(c:Control,button:=MOUSE_BUTTON_LEFT,ctrl:=false)->void:
	mouse(point(c),button,true,ctrl)
	mouse(point(c),button,false,ctrl)

func drag(a:Control,b:Control)->void:
	var from:=point(a)
	var to:=point(b)
	mouse(from,MOUSE_BUTTON_LEFT,true)
	var e:=InputEventMouseMotion.new()
	e.position=to
	e.global_position=to
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
	mouse(to,MOUSE_BUTTON_LEFT,false)

func bag_cell(eq,id:String)->Control:
	for cell:Control in eq.grid_cells:
		if cell.destination=="backpack" and cell.item_id==id:return cell
	return null

func model_audit()->void:
	var g:=Gear.new()
	var saved_hero:=g.body.duplicate()
	g.gold=80
	for id:String in Gear.HORSE_ITEMS:
		check(id in Gear.spawn_ids() and id in Gear.SHOP_STOCK and g.buy(id),"Registered, purchasable, unique "+id)
	check(g.gold==15 and not g.buy("horse_armor"),"Correct prices and no duplicate purchase")
	check(g.quick_equip("horse_caparison") and g.location("horse_caparison")=="caparison","Caparison quick-equips in top slot")
	check(g.move("horse_armor","armor") and g.horse_armored(),"Armor is a separately equipped predicate")
	check(not g.move("horse_armor","accessories") and not g.move("horse_caparison","armor") and not g.move("sword","caparison"),"Refuse mismatched gear and player slots")
	check(g.body==saved_hero and is_equal_approx(g.damage_multiplier(),1.),"Horse gear leaves human body and damage protection unchanged")
	check(g.save_loadout(0),"Save both horse slots")
	check(g.move("heraldic_caparison","caparison") and g.location("horse_caparison")=="backpack" and g.horse_armored(),"Heraldic swaps normal and retains armor")
	check(g.move("horse_armor","backpack") and not g.horse_armored() and g.save_loadout(1),"Save heraldic/empty armor alternative")
	check(g.apply_loadout(0) and g.horse_armored() and g.item_at("caparison")=="horse_caparison","Atomic full horse and human gear loadout")
	g.appearance.horse_caparison_color=Color(Natural.SWATCHES[6])
	var snapshot:=Store.export_inventory(g)
	var r:=Gear.new()
	Store.restore_inventory(r,snapshot)
	check(Store.export_inventory(r)==snapshot,"Exact horse gear/dye/full preset save round-trip")
	check(r.apply_loadout(1) and not r.horse_armored() and r.item_at("caparison")=="heraldic_caparison","Restored second loadout applies")
	var taken:=r.take_for_ground("heraldic_caparison","caparison")
	check(not taken.is_empty() and not r.owns("heraldic_caparison") and not r.can_apply_loadout(1),"Equipped caparison can drop; preset cannot restore missing item")
	r.add_to_backpack("heraldic_caparison")
	check(r.apply_loadout(1),"Reacquired physical item restores valid preset")
	check(r.add_gear_copy("horse_armor",2) and r.gear_copy_count("horse_armor")==3,"Spawner supports unique armor copies")
	var alias:=""
	for id:String in r.backpack:
		if id.begins_with("reserve:horse_armor"):alias=id;break
	check(not alias.is_empty() and r.move(alias,"armor") and r.horse_armored() and r.gear_copy_count("horse_armor")==3,"Reserve copy can equip without loss")
	var old:=snapshot.duplicate(true)
	old.erase("horse_gear")
	old.loadouts[0].erase("horse_gear")
	Store.restore_inventory(r,old)
	check(not r.horse_armored() and r.item_at("caparison").is_empty() and r.loadouts.has(0),"Old saves acquire two empty horse slots and retain legacy presets")
	var invalid:=snapshot.duplicate(true)
	invalid.horse_gear={"armor":"horse_caparison","caparison":"horse_armor"}
	Store.restore_inventory(r,invalid)
	check(not r.horse_armored() and r.item_at("caparison").is_empty() and r.owns("horse_armor") and r.owns("horse_caparison"),"Malformed slot data safely stows real gear")
	var duplicated:=snapshot.duplicate(true)
	duplicated.backpack.append("horse_armor")
	Store.restore_inventory(r,duplicated)
	check(r.horse_armored() and r.location("horse_armor")=="armor" and r.gear_copy_count("horse_armor")==1,"Duplicate legacy item cells normalize to matching horse slot")

func run()->void:
	model_audit()
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://horse-equipment-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames(5)
	var g:Gear=demo.inventory
	tap(KEY_E)
	await frames()
	var eq=flow.equipment
	check(eq.visible and not eq.horse_panel.visible,"Actual unmounted Town Equipment hides horse box")
	tap(KEY_E)
	await frames()
	demo.run.horse_owned=true
	demo.stage.set_horse_owned(true)
	g.gold=100
	demo._show_shop("saddler")
	await frames()
	for id:String in Gear.HORSE_ITEMS:
		var button:Button=demo.armorer_buttons[id]
		var scroll:ScrollContainer=button.get_parent().get_parent().get_parent()
		scroll.ensure_control_visible(button)
		await frames()
		check(button.text=="%d gold"%Gear.ITEMS[id].price and not button.disabled,"Actual Saddler stock and price "+id)
		click(button)
		await frames()
		check(g.owns(id) and button.text=="Owned","Actual Saddler purchase "+id)
	demo._leave_supplies()
	await frames()
	tap(KEY_E)
	await frames()
	check(eq.visible and eq.horse_panel.visible and eq.horse_cells.size()==2,"Owned mount reveals two actual attached slots")
	var top:Control=eq.horse_cells.caparison
	var lower:Control=eq.horse_cells.armor
	check(top.size==lower.size and top.position.x==lower.position.x and is_equal_approx(lower.position.y-top.position.y,top.size.y),"Exactly two equal contiguous stacked slots")
	check(eq.horse_panel.get_global_rect().end.x==eq.window.get_global_rect().position.x,"Horse box attaches flush to main menu left")
	drag(bag_cell(eq,"horse_caparison"),lower)
	await frames()
	check(g.item_at("caparison")=="horse_caparison" and top.item_id=="horse_caparison","Real drag onto either Horse square snaps caparison to top")
	drag(bag_cell(eq,"horse_armor"),top)
	await frames()
	check(g.horse_armored() and lower.item_id=="horse_armor","Real drag onto either Horse square snaps armor to bottom")
	drag(bag_cell(eq,"heraldic_caparison"),top)
	await frames()
	check(top.item_id=="heraldic_caparison" and g.location("horse_caparison")=="backpack","Actual replacement swaps cloth and retains displaced piece")
	click(top,MOUSE_BUTTON_RIGHT)
	await frames()
	check(g.item_at("caparison")=="" and g.location("heraldic_caparison")=="backpack","Right click stows heraldic caparison")
	click(bag_cell(eq,"horse_caparison"),MOUSE_BUTTON_RIGHT,true)
	await frames()
	check(top.item_id=="horse_caparison","Ctrl-right equips actionable plain caparison")
	click(top,MOUSE_BUTTON_RIGHT)
	# Context timer uses actual time; advance same function as process.
	eq._process(.31)
	await frames()
	check(eq.cape_palette.visible and eq.dye_target=="horse_caparison","Right click opens shared natural palette for caparison")
	var swatches:Node=eq.cape_palette.get_child(0)
	check(swatches.get_child_count()==8,"All eight shared natural colors displayed")
	click(swatches.get_child(3))
	await frames()
	check(g.appearance.get("horse_caparison_color")==Color(Natural.SWATCHES[3]) and not eq.cape_palette.visible,"Actual dye click sets saved color")
	tap(KEY_2,true)
	await frames()
	var saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(saved.inventory.horse_gear==g.horse_gear and saved.inventory.appearance.horse_caparison_color==Color(Natural.SWATCHES[3]) and saved.inventory.loadouts[2].horse_gear==g.horse_gear,"Actual Ctrl+2 checkpoint preserves gear and dye")
	if DisplayServer.get_name()!="headless":
		if "--preview" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			var shot:=root.get_texture().get_image()
			var folder:=OS.get_temp_dir()
			check(shot.save_png(folder.path_join("horse-equipment-verified.png"))==OK,"Horse Equipment preview saved in platform temp")
		check(top.icon!=null and lower.icon!=null,"Actual equipped horse icon textures")
		var barding:=HorseArt.icon_image("horse_armor")
		check(lower.icon.get_size()==Vector2(32,32) and lower.icon.get_image().get_data()==barding.get_data() and lower.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Actual equipped Barding uses the authored native dark steel illustration")
	tap(KEY_E)
	await frames()
	check(not eq.visible and demo.checkpoint(),"Close actual EQ and checkpoint")
	# Verify the other actual inventory presentation without granting another item.
	demo.pause_stage();demo._open_settings(true)
	await frames()
	var tuning=flow.tuning
	tuning.open_item_spawner()
	await frames()
	var barding_cell:Button=tuning.spawn_cells.get("horse_armor")
	check(is_instance_valid(barding_cell) and barding_cell.icon!=null and barding_cell.icon.get_size()==Vector2(32,32) and barding_cell.icon.get_image().get_data()==HorseArt.icon_image("horse_armor").get_data() and barding_cell.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"Actual Item Spawner Barding uses exact authored native pixels")
	if is_instance_valid(barding_cell):
		barding_cell.get_parent().get_parent().ensure_control_visible(barding_cell)
		await frames()
		if DisplayServer.get_name()!="headless" and "--preview" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			var folder:=OS.get_temp_dir()
			check(root.get_texture().get_image().save_png(folder.path_join("barding-spawner-verified.png"))==OK,"Barding Item Spawner preview saved in platform temp")
	print("Horse Equipment audit: %d checks, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
