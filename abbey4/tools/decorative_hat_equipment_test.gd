extends SceneTree
# Real catalogue/Equipment/Studio wiring, distinct from native sprite audit.
const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Icons=preload("res://item_icons.gd")
const HAT=preload("res://decorative_hat_art.gd")
var checks:=0
var failures:=0
var out:=""
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func snap(name:String)->void:
	if out.is_empty():return
	await frames();await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func tap(code:int)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=code;e.pressed=down;root.push_input(e,true)
func click(c:Control,which:=MOUSE_BUTTON_LEFT,shift:=false)->void:
	if not is_instance_valid(c):return
	var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
	var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=which;e.pressed=down;e.shift_pressed=shift;root.push_input(e,true)
func eq_cell(eq,id:String)->Control:
	for cell:Control in eq.body_cells.values()+eq.grid_cells:
		if cell.item_id==id and cell.is_visible_in_tree():return cell
	return null
func audit_model()->void:
	check(Gear.DECORATIVE_HATS==HAT.IDS and Gear.DYEABLE_HATS==HAT.DYEABLE,"Art and equipment share all identities and dye eligibility")
	var art:=Icons.new();art.configure({})
	var blue:=Color("445667");var red:=Color("7a3731")
	for id:String in Gear.DECORATIVE_HATS:
		var g:=Gear.new();g.gold=100
		var dyeable:bool=id in Gear.DYEABLE_HATS
		check(id in Gear.SHOP_STOCK and Gear.spawnable_id(id) and g.buy(id) and not g.buy(id),"Registered unique shop/spawner "+id)
		check(art.icon(id)!=null and art.icon(id).get_size()==Vector2(32,32) and "Slot  Head" in g.item_tooltip(id),"Native icon and concise Head tooltip "+id)
		check(Gear.Dyes.choices(id).size()==(8 if dyeable else 0),"Exact natural/fixed dye options "+id)
		g.add_to_backpack("hood_up");g.add_to_backpack("coif");g.add_to_backpack("cap");g.add_to_backpack("mitre");g.add_to_backpack("cloak_down")
		check(g.move("hood_up","hood") and g.move("coif","coif_layer"),"Prepare raised cowl and mail "+id)
		check(g.quick_equip(id) and g.body.head==id and g.body.hood=="" and g.body.coif_layer=="" and g.owns("hood_up") and g.owns("coif") and g.owns("helmet") and g.legal_loadout(),"Equipping decorative hat stows all incompatible layers "+id)
		if id=="golden_crown":
			check(g.toggle_cowl("hood_up") and g.move("hood_down","hood") and g.body.head=="" and g.location(id)=="backpack","Folded cowl stows exclusive crown")
			check(g.quick_equip(id) and g.body.hood=="" and g.location("hood_down")=="backpack" and not g.column_can_expand("head"),"Exclusive crown stows even folded cowl; no extra Head layer")
			check(g.save_loadout(0) and g.move("hood_down","hood") and g.apply_loadout(0) and g.body.hood=="" and g.body.head==id,"Atomic loadout restores exclusive crown")
		else:
			check(g.toggle_cowl("hood_up") and g.move("hood_down","hood") and g.body.head==id and g.legal_loadout(),"Lowered cowl and decorative hat coexist "+id)
			check(g.save_loadout(0) and g.toggle_cowl("hood_down") and g.body.head=="" and g.location(id)=="backpack" and g.body.hood=="hood_up","Raising attached cowl stows hat safely "+id)
			check(g.apply_loadout(0) and g.body.hood=="hood_down" and g.body.head==id,"Atomic loadout restores exact hat and folded cowl "+id)
		check(g.move("coif","coif_layer") and g.body.head=="" and g.owns(id),"Coif equipped after hat stows hat "+id)
		check(g.quick_equip(id) and g.body.coif_layer=="","Re-equipping hat stows coif "+id)
		check(g.move("cap","hood") and g.body.head=="" and g.owns(id),"Leather cap replaces decorative hat "+id)
		check(g.quick_equip(id) and g.body.hood=="","Hat stows leather cap "+id)
		check(g.quick_equip("cloak_down") and g.body.head==id,"Lowered cloak remains compatible "+id)
		check(g.toggle_cloak("cloak_down") and g.body.cape=="cloak_up" and g.body.head=="" and g.owns(id),"Raising cloak stows decorative hat "+id)
		check(g.quick_equip(id) and g.body.head==id and g.body.cape=="" and g.owns("cloak_up"),"New hat stows already-raised cloak "+id)
		check(g.damage_multiplier()>=1. and g.legal_loadout(),"Hat is decorative, not armor "+id)
		if dyeable:
			check(g.set_item_dye(id,blue) and g.appearance.decorative_hat_color==blue and g.add_gear_copy(id,1,1.,true,{},red),"Physical blue hat and red spare "+id)
			var alias:String=g.gear_reserves.keys()[0]
			check(g.item_color(id)==blue and g.item_color(alias)==red and g.quick_equip(alias) and g.appearance.decorative_hat_color==red and g.item_color(alias)==blue,"Spare swap preserves independent pigment "+id)
			var saved:=Store.export_inventory(g)
			var restored:=Gear.new();Store.restore_inventory(restored,saved)
			check(restored.item_color(id)==red and restored.item_color(alias)==blue and restored.body.head==id,"Saved physical hat and both dyes "+id)
		else:
			check(not g.set_item_dye(id,blue) and art.icon_variant(id,blue)==art.icon(id),"Fixed decorative headwear rejects arbitrary dye "+id)
		var malformed:=Store.export_inventory(g)
		malformed.body.hood="hood_down" if id=="golden_crown" else "hood_up";malformed.body.coif_layer="coif"
		var repaired:=Gear.new();Store.restore_inventory(repaired,malformed)
		check(repaired.body.head==id and repaired.body.hood=="" and repaired.body.coif_layer=="" and repaired.owns("hood_down" if id=="golden_crown" else "hood_up") and repaired.owns("coif"),"Malformed old slot stacks normalize without losing gear "+id)
func crown_exclusivity()->void:
	var crown:="golden_crown"
	# Every actual top/under-head item replaces the crown and is stowed
	# in turn by equipping it. A lowered cloak is clothing, not headwear.
	for id:String in Gear.HEAD_TOP+Gear.HEAD_BASE+["coif"]:
		if id==crown:continue
		var g:=Gear.new()
		g.add_to_backpack(crown)
		if not g.owns(id):g.add_to_backpack(id)
		check(g.quick_equip(crown) and g.quick_equip(id) and g.location(crown)=="backpack" and g.owns(crown),"Every conflicting Head item can stow crown: "+id)
		check(g.quick_equip(crown) and g.location(id)=="backpack" and g.body.head==crown and g.body.hood=="" and g.body.coif_layer=="" and g.legal_loadout(),"Crown stows incompatible Head item: "+id)
	var g:=Gear.new()
	g.add_to_backpack(crown)
	g.quick_equip(crown)
	var with_crown:=g.damage_multiplier()
	check(g.move_to(crown,"backpack",g.backpack.size()) and is_equal_approx(g.damage_multiplier(),with_crown),"Crown provides no armor or wear effect")

func run()->void:
	audit_model()
	crown_exclusivity()
	if "--preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		out=OS.get_temp_dir().path_join("knight-hat-equipment")
		DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://decorative-hats-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	var g=demo.inventory
	demo.pause_stage();demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_item_spawner();await frames()
	for id:String in Gear.DECORATIVE_HATS:
		var cell:Button=tuning.spawn_cells[id]
		cell.get_parent().get_parent().ensure_control_visible(cell);await frames()
		click(cell,MOUSE_BUTTON_RIGHT);await frames()
		if id in Gear.DYEABLE_HATS:
			check(tuning.spawn_dye_panel.visible and tuning.spawn_dye_grid.get_child_count()==8 and not g.owns(id),"Actual color chooser "+id)
			click(tuning.spawn_dye_grid.get_child(6));await frames()
			click(tuning.spawn_dye_add);await frames()
			check(g.owns(id) and g.item_color(id)==Color("445667"),"Actual Add grants selected blue "+id)
		else:
			check(not tuning.spawn_dye_panel.visible and not g.owns(id),"Fixed headwear has no color chooser "+id)
			click(cell);await frames()
			check(g.owns(id),"Ordinary click grants fixed headwear "+id)
	demo.spawn_item("hood_up")
	tuning.hide();demo.resume_stage();tap(KEY_E);await frames()
	var eq=flow.equipment
	check(eq.visible,"Actual Equipment opens")
	click(eq_cell(eq,"bycocket"),MOUSE_BUTTON_RIGHT);await frames()
	check(g.body.head=="bycocket" and eq_cell(eq,"bycocket").icon!=null and eq_cell(eq,"bycocket").details.contains("Bycocket"),"Ordinary right-click equips Blue bycocket")
	click(eq_cell(eq,"bycocket"),MOUSE_BUTTON_RIGHT,true);await frames()
	check(eq.cape_palette.visible and eq.dye_target=="decorative_hat","Shift-right opens per-item dye picker")
	click(eq.cape_palette.get_child(0).get_child(4));await frames()
	check(g.appearance.decorative_hat_color==Color("7a3731"),"EQ dye actually changes worn hat")
	await snap("equipped-bycocket")
	click(eq_cell(eq,"golden_crown"),MOUSE_BUTTON_RIGHT);await frames()
	check(g.body.head=="golden_crown" and g.body.hood=="" and eq_cell(eq,"golden_crown").icon!=null and eq_cell(eq,"golden_crown").details.contains("Golden crown"),"Actual fixed crown equips with its native icon")
	await snap("equipped-golden-crown")
	tap(KEY_E);await frames()
	await snap("town-golden-crown")
	tap(KEY_E);await frames()
	click(eq_cell(eq,"bycocket"),MOUSE_BUTTON_RIGHT);await frames()
	g.toggle_cowl("hood_up");g.move("hood_down","hood");await frames()
	click(eq_cell(eq,"hood_down"),MOUSE_BUTTON_RIGHT);await create_timer(eq.RIGHT_ACTION_WINDOW+.08,true).timeout;await frames()
	check(g.body.hood=="hood_up" and g.body.head=="" and g.location("bycocket")=="backpack" and demo.run.inventory.body.head=="","Actual right-click conflict stows hat and checkpoints")
	tap(KEY_E);await frames()
	var inventory_before:=Store.export_inventory(g)
	demo.pause_stage();demo._open_settings(true);tuning.open_studio();await frames()
	var studio=tuning.studio
	for body_type:String in ["male","female","elderly","skeleton","bandit","angel"]:
		studio._set_body_type(body_type);await frames()
		var key:="headwear" if body_type=="female" else "head"
		var selector=studio.layer_selectors["female_head" if body_type=="female" else "elderly_head" if body_type=="elderly" else "male_head"]
		var rig=studio.active_preview_model()
		for id:String in Gear.DECORATIVE_HATS:
			check(selector.values_for(key).count(id)==1,body_type+" has one selector "+id)
			selector.select_layer("hood","hood_down")
			selector.controls[key][id].button_pressed=true
			check(rig.look[key]==id and rig.look.hood==("" if id=="golden_crown" else "hood_down"),body_type+" actual selector enforces folded cowl compatibility "+id)
			check(selector.dyers.decorative_hat_color.get_parent().visible==(id in Gear.DYEABLE_HATS) and selector.quick_dyers.decorative_hat_color.visible==(id in Gear.DYEABLE_HATS),body_type+" correct fixed/dyeable control visibility "+id)
			if id in Gear.DYEABLE_HATS:
				selector.select_dye("decorative_hat_color",Color("445667"));check(rig.look.decorative_hat_color==Color("445667"),body_type+" actual color target "+id)
			selector.select_layer("hood","hood_up")
			check(rig.look[key]=="" and rig.look.hood=="hood_up",body_type+" raised cowl clears decorative hat "+id)
		selector.select_layer("hood","hood_down")
		selector.select_layer(key,"golden_crown")
		check(rig.look[key]=="golden_crown" and rig.look.hood=="",body_type+" exclusive crown replaces folded cowl")
		studio.motion_picker.select(studio.motion_values.find("Idle"));studio.motion_picker.item_selected.emit(studio.motion_values.find("Idle"));studio.playing=false;studio.turning=false;studio.heading=2;studio.direction.select(2);studio._process(0.)
		await snap(body_type+"-crown-studio")
		tuning.open_studio_test();await frames()
		check(is_instance_valid(tuning.studio_test) and tuning.studio_test.preview_model.look[key]=="golden_crown" and tuning.studio_test.preview_model.look.hood=="",body_type+" detached Test carries exclusive crown")
		tuning.close_studio_test();await frames()
		selector.select_layer("hood","hood_down")
		check(rig.look[key]=="",body_type+" folded cowl stows exclusive crown")
		selector.select_layer(key,"pileus_cornutus")
		if body_type in ["female","elderly"]:
			selector.select_layer("veil",true)
			check(rig.look[key]=="" and rig.look.veil,body_type+" veil replaces decorative hat")
			selector.select_layer(key,"pileus_cornutus")
			check(not rig.look.veil and rig.look[key]=="pileus_cornutus",body_type+" decorative hat replaces veil")
		if body_type!="elderly":
			var body_selector=studio.layer_selectors["female_body" if body_type=="female" else "male_body"]
			body_selector.select_layer("cape","cloak_up")
			check(rig.look[key]=="" and rig.look.cape=="cloak_up",body_type+" raised cloak replaces hat")
			selector.select_layer(key,"pileus_cornutus")
			check(rig.look[key]=="pileus_cornutus" and rig.look.cape=="",body_type+" hat replaces raised cloak")
			selector.select_layer("hood","hood_down")
		studio.motion_picker.select(studio.motion_values.find("Idle"));studio.motion_picker.item_selected.emit(studio.motion_values.find("Idle"));studio.playing=false;studio.turning=false;studio.heading=2;studio.direction.select(2);studio._process(0.)
		await snap(body_type+"-studio")
		tuning.open_studio_test();await frames()
		check(is_instance_valid(tuning.studio_test) and tuning.studio_test.preview_model.look[key]=="pileus_cornutus" and tuning.studio_test.preview_model.look.hood=="hood_down",body_type+" detached Test carries hat")
		tuning.close_studio_test();await frames()
	studio._set_body_type("cynocephalus");await frames()
	check(not studio.layer_selectors.male_head.visible,"Canine body keeps incompatible human hats hidden")
	check(Store.export_inventory(g)==inventory_before,"All Studio changes remain detached from active campaign inventory")
	print("Decorative hat equipment audit: ",checks," checks, failures ",failures)
	quit(failures)
