extends SceneTree
const Rules=preload("res://expedition/camp_rules.gd")
const Gear=preload("res://equipment_data.gd")
const Icons=preload("res://item_icons.gd")
const Bindings=preload("res://input_bindings.gd")
const Roster=preload("res://expedition/follower_roster.gd")
const EquipmentView=preload("res://equipment.gd")
const Store=preload("res://expedition/run_store.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,words:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",words)
	if not ok:failures+=1
func frames(n:=3)->void:
	for i in n:await process_frame
func settled(camp)->bool:
	for i in 300:
		if not is_instance_valid(camp) or not camp.transitioning:return true
		await process_frame
	return false
func tap(code:Key)->void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.keycode=code
		event.pressed=down
		root.push_input(event,true)
func click(at:Vector2,mouse_button:=MOUSE_BUTTON_LEFT)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=mouse_button
		event.position=at
		event.global_position=at
		event.pressed=down
		root.push_input(event,true)
func button(node:Node,words:String)->Button:
	for child in node.find_children("*","Button",true,false):
		if child.text==words and child.is_visible_in_tree():return child
	return null
func hover(at:Vector2)->void:
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion,true)
func player_grid_ok(camp,expected:Array)->bool:
	var grid:GridContainer=camp.player_actions_grid
	var visible:Array=grid.get_children().filter(func(node):return node.visible)
	if visible.size()!=expected.size():return false
	var origin:Vector2=visible[0].position
	var dimensions:Vector2=visible[0].size
	for i in visible.size():
		var slot:Button=visible[i]
		var expected_pos:=origin+Vector2((i%3)*(dimensions.x+8),floori(i/3.)*(dimensions.y+8))
		if slot.text!=expected[i] or slot.size!=dimensions or slot.position.distance_to(expected_pos)>.5:return false
	return true
func press_skill(camp,owner:String,action:String)->bool:
	var target:Button=camp.follower_skill_buttons.get(owner,{}).get(action)
	if not is_instance_valid(target) or target.disabled:return false
	camp.follower_scroll.ensure_control_visible(target)
	await frames(3)
	click(target.get_global_rect().get_center())
	return true
func press_heal(camp,id:String)->bool:
	var target:Button=camp.heal_cards.get(id)
	if not is_instance_valid(target) or target.disabled:return false
	camp.heal_scroll.ensure_control_visible(target)
	await frames(3)
	click(target.get_global_rect().get_center())
	return true
func press(node:Node,words:String)->bool:
	var target:=button(node,words)
	if not is_instance_valid(target) or target.disabled:return false
	click(target.get_global_rect().get_center())
	return true
func pick(view,id:String,mouse_button:=MOUSE_BUTTON_LEFT)->bool:
	var cells:Array=view.grid_cells.duplicate()
	if view is EquipmentView:cells.append_array(view.body_cells.values())
	for cell in cells:
		if cell.item_id==id and cell.is_visible_in_tree():
			click(cell.get_global_rect().get_center(),mouse_button)
			return true
	return false
func shot(words:String,reticle_at:=Vector2(-1,-1))->void:
	if DisplayServer.get_name()=="headless":return
	# The synthetic mouse event does not physically warp the hidden OS
	# cursor. Capture the game's reticle at the exact dispatched event.
	if reticle_at.x>=0.:root.get_node("GamePointer").pointer_position=reticle_at
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("gauntlet-"+words+".png"))
func run()->void:
	check(Rules.morale_of({})==.5 and Rules.morale_of({"morale":"bad"})==.5 and Rules.morale_of({"morale":-1.})==0. and Rules.morale_of({"morale":2.})==1. and Rules.music_morale({"morale":.97})==1.,"Legacy, malformed and saturated party morale remain bounded")
	check(is_equal_approx(Rules.hunger({"minutes":720.,"last_meal":360.}),.25) and Rules.hunger({"minutes":360.,"last_meal":360.})==0.,"Daily hunger is a bounded time-derived stat")
	check(Rules.sleep_plan(21.*60.,100.,100.,360.).wake==1800.,"Ordinary evening sleep wakes next morning at 6")
	check(not Rules.sleep_plan(12.*60.,100.,100.,360.).allowed,"Healthy daytime sleep is refused")
	check(Rules.sleep_plan(3.*60.,100.,100.,0.).wake==420.,"03:00 healthy sleep lasts minimum four hours, until 07:00")
	check(Rules.sleep_plan(4.*60.,64.,100.,0.).wake>12.*60.,"Early wounded sleeper recovers into afternoon")
	check(Rules.sleep_plan(9.*60.,1.,0.,0.).allowed and Rules.sleep_plan(9.*60.,1.,0.,0.).wake>1800.,"Grave injury allows daytime sleep and can continue into next morning")
	var icon_art:=Icons.new()
	var flask:=icon_art.icon("flame_flask")
	check(flask!=null and flask.get_size()==Vector2(32,32) and flask.get_image().get_data()!=icon_art.icon("fuel").get_image().get_data(),"Fire Flash has distinctive full native item art")
	check(Rules.sleep_plan(20.*60.,40.,80.,360.,1.6).recovery<Rules.sleep_plan(20.*60.,40.,80.,360.).recovery,"Medicine accelerates recovery without reducing minimum")
	change_scene_to_file("res://game_flow.tscn")
	await frames()
	var flow=current_scene
	var original_bindings:Dictionary=Bindings.bindings().duplicate(true)
	Bindings.reset()
	flow.open_destination("expedition")
	await frames()
	var demo=flow.active
	demo.store.directory="user://camp-actions-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await frames()
	demo.teleport("world")
	await frames()
	demo.run.minutes=720.
	demo.run.last_rest=360.
	demo.run.hp=100
	demo.run.stamina=100.
	demo.run.food=3
	demo.run.fuel=2
	demo.inventory.add_to_backpack("raw_meat",2)
	demo.inventory.add_to_backpack("cooked_meat")
	demo.inventory.add_to_backpack("bandage",2)
	demo.inventory.add_to_backpack("ruby")
	demo.inventory.add_to_backpack("yarrow")
	demo.inventory.set_condition("sword",.4,false)
	demo.inventory.add_to_backpack("spear")
	demo.inventory.set_condition("spear",.3,false)
	demo.inventory.add_to_backpack("chestplate")
	demo.inventory.move("chestplate","chest")
	demo.inventory.set_condition("chestplate",.2,false)
	var offers:=Roster.make_offers(13)
	var woman:Dictionary=offers.filter(func(record):return record.role=="woman")[0]
	woman.skills=["Cooking","Healing","Mending","Bard"]
	woman.hp=40.
	var woman_id:String=Roster.recruit(demo.run,woman).id
	var priest:Dictionary=offers.filter(func(record):return record.role=="priest")[0]
	priest.skills=["Healing"]
	var priest_id:String=Roster.recruit(demo.run,priest).id
	check(demo.run.followers.all(func(record):return record.affinity==.5) and Roster.affinity_of({})==.5,"Recruitment and old save fallback use neutral affinity")
	check([0.,.25,.5,.75,1.].map(Roster.affinity_label)==["Hates you","Dislikes you","Neutral","Likes you","Loves you"],"The five affinity descriptions map exactly to the five marks")
	demo._start_surface_camp()
	var camp=demo.surface_camp
	check(is_instance_valid(camp) and await settled(camp),"Actual world camp enters and renders")
	var panel_rect:Rect2=camp.menu.get_child(0).get_global_rect()
	var pitch:Vector2=camp.size/Vector2(camp.NATIVE*2)
	check(camp.party_layers.size()==2 and camp.party_layers.all(func(actor):return not panel_rect.intersects(Rect2(camp.global_position+Vector2(actor.at)*pitch,Vector2(actor.image.get_size())*pitch))),"All visible seated followers clear the actual player camp menu")
	await frames(3)
	var default_panel:Control=camp.follower_overlay.find_child("FollowerSkills",true,false)
	check(camp.menu.visible and is_instance_valid(default_panel) and default_panel.is_visible_in_tree() and not panel_rect.intersects(default_panel.get_global_rect()),"Eligible followers automatically display left skills alongside the clear normal action panel")
	check(player_grid_ok(camp,["Leave","Sleep","Pray","Sharpen","Eat","Cook","Craft"]) and not is_instance_valid(button(camp.menu,"Follower actions")),"Seven concurrently available actions use uniform three-column grid with a single left-aligned overflow action, no follower toggle")
	check(camp.follower_tab=="Skills" and camp.follower_cards.size()==2 and camp.follower_cards[woman_id].caption.text==Roster.label(demo.run.followers[0]) and camp.follower_cards[woman_id].portrait.texture!=null and camp.follower_skill_buttons[woman_id].has("mend") and not camp.follower_skill_buttons[priest_id].has("mend") and camp.follower_cards.values().all(func(card):return card.size.y<=210. and card.get_global_rect().encloses(card.caption.get_global_rect())) ,"Each exact roster portrait and name has only its own usable skills")
	await shot("camp-actions-clean")
	check(press(camp,"Sleep") and not camp.transitioning and camp.message.text=="You're not tired yet","Daytime refusal is local, with no blackout or clock jump")
	await frames()
	await shot("camp-actions")
	var start:float=demo.run.minutes
	check(press(camp,"Pray") and camp.praying and camp.transitioning and not is_instance_valid(camp.follower_overlay) and demo.run.minutes==start,"Prayer starts actual kneeling pose before blackout")
	tap(KEY_ESCAPE)
	check(camp.transitioning and camp.praying,"Escape cannot bypass an active prayer blackout")
	await frames(8)
	await shot("camp-prayer")
	check(await settled(camp) and not camp.praying and demo.run.minutes==start+60.,"Prayer returns seated after exactly one hour on same camp")
	check(press(camp,"Sharpen") and is_instance_valid(camp.picker),"Multiple damaged weapons open real EQ selector")
	await frames(5)
	check(camp.picker.selection_ids.size()==2 and camp.picker.selection_shade.holes.size()==2 and camp.picker.heading_label.text=="Choose item to Sharpen","Only two edged item squares are unshaded under the action-specific heading")
	var sword_cell:Control
	for cell in camp.picker.body_cells.values()+camp.picker.grid_cells:
		if cell.item_id=="sword":sword_cell=cell;break
	hover(sword_cell.get_global_rect().get_center())
	await frames(3)
	check(camp.picker.tooltip.visible and camp.picker.tooltip.z_index>camp.picker.selection_shade.z_index and camp.picker.tooltip_label.text==demo.inventory.item_label("sword"),"Actual player selector hover displays the item name only")
	await shot("camp-sharpen",sword_cell.get_global_rect().get_center())
	tap(KEY_ESCAPE)
	await frames()
	check(not is_instance_valid(camp.picker) and camp.menu.visible and not camp.transitioning and demo.run.minutes==start+60.,"Actual Escape cancels only the item picker, without leaving camp or consuming time")
	check(press(camp,"Sharpen"),"Reopen picker after Escape")
	await frames()
	tap(KEY_E)
	await frames()
	check(not is_instance_valid(camp.picker) and not flow.equipment.visible and not camp.transitioning,"Inventory hotkey cancels camp-local EQ, never opens a second Equipment window")
	check(Bindings.set_slot("pause",0,[KEY_P,0]).is_empty(),"Legal pause-key remap for camp back audit")
	check(press(camp,"Sharpen"),"Open picker with remapped pause")
	await frames()
	tap(KEY_ESCAPE)
	await frames()
	check(not is_instance_valid(camp.picker) and camp.menu.visible and not camp.transitioning,"Physical Escape remains a safe camp menu-back with remapped pause")
	check(press(camp,"Sharpen"),"Reopen to check new pause binding")
	await frames()
	tap(KEY_P)
	await frames()
	check(not is_instance_valid(camp.picker) and camp.menu.visible and not camp.transitioning,"Remapped pause key closes the topmost camp picker")
	Bindings.reset()
	check(press(camp,"Sharpen"),"Final valid item selection")
	await frames()
	check(pick(camp.picker,"chestplate") and is_instance_valid(camp.picker),"Non-eligible item click cannot escape selection or alter gear")
	var old_dir:String=demo.store.directory
	demo.store.directory=old_dir.path_join("run_1.cfg")
	check(pick(camp.picker,"spear") and await settled(camp) and demo.inventory.condition_of("spear")==.3 and demo.run.minutes==start+60.,"Failed sharpen checkpoint returns to camp with unchanged gear and clock")
	demo.store.directory=old_dir
	check(press(camp,"Sharpen") and is_instance_valid(camp.picker),"Retry damaged weapon selection")
	await frames(3)
	check(pick(camp.picker,"spear") and await settled(camp) and demo.inventory.condition_of("spear")==1. and demo.inventory.condition_of("sword")==.4 and demo.run.minutes==start+120.,"Single spear restored and hour charged, sword remains dull")
	check(press(camp,"Sharpen") and await settled(camp) and demo.inventory.condition_of("sword")==1. and not camp.dungeon_buttons.sharpen.visible,"Last edged weapon restored directly; Sharpen disappears")
	check(press(camp,"Eat") and is_instance_valid(camp.picker),"Rations and cooked meat open filtered food picker")
	await frames(3)
	var before_eat:float=demo.run.minutes
	check(pick(camp.picker,"cooked_meat") and demo.inventory.material_count("cooked_meat")==0 and demo.run.last_meal==before_eat and demo.run.minutes==before_eat,"Food consumes one unit, records hunger and does not invent time/health effects")
	check(press(camp,"Cook") and await settled(camp) and demo.inventory.material_count("raw_meat")==1 and demo.inventory.material_count("cooked_meat")==1,"Cook transforms exactly one raw meat in one hour")
	check(press(camp,"Craft"),"Craft opens a separate menu")
	await frames(3)
	await shot("camp-crafting")
	tap(KEY_ESCAPE)
	await frames()
	check(not is_instance_valid(camp.action_modal) and camp.menu.visible and not camp.transitioning,"Escape closes crafting only, preserving camp")
	check(press(camp,"Craft"),"Reopen craft menu after Escape")
	await frames()
	check(press(camp,"Fire Flash") and await settled(camp) and demo.run.fuel==1 and demo.inventory.material_count("bandage")==1 and demo.inventory.material_count("flame_flask")==1,"Craft consumes oil and bandage, creates throwable flask")
	check(press(camp,"Craft"),"Craft repeat")
	await frames(3)
	check(press(camp,"Ruby cord pendant") and await settled(camp) and demo.inventory.material_count("ruby")==0 and demo.inventory.owns("pendant_rope_ruby"),"Gem becomes correct physical cord pendant")
	check(press(camp,"Craft"),"Craft herbal remedy")
	await frames(3)
	check(press(camp,Rules.recipes(demo.inventory,demo.run).filter(func(recipe):return recipe.id=="ointment")[0].label) and await settled(camp) and demo.inventory.material_count("yarrow")==0 and demo.inventory.material_count("ointment")==1,"Herb converts into medicinal ointment in one hour")
	# No raw meat left: player Cook disappears, while separate overnight
	# Cook stays available in the left follower skills sidebar.
	demo.inventory.materials.erase("raw_meat")
	demo.inventory.sync_materials()
	camp.refresh_dungeon_buttons()
	await frames(3)
	check(not camp.dungeon_buttons.cook.visible and not camp.dungeon_buttons.sharpen.visible and player_grid_ok(camp,["Leave","Sleep","Pray","Eat","Craft"]),"Unavailable player Cook/Sharpen vanish and the remaining grid packs left")
	check(await press_skill(camp,woman_id,"follower_cook") and is_instance_valid(camp.follower_picker),"Overnight Cook remains separately active with female follower but no raw meat")
	tap(KEY_ESCAPE)
	await frames(3)
	check(not is_instance_valid(camp.follower_picker) and camp.follower_heading=="Follower actions" and camp.follow_actions.follower_cook.is_empty(),"Escape from follower item picker returns to follower menu without assignment")
	check(not is_instance_valid(button(camp.menu,"Follower actions")) and is_instance_valid(camp.follower_overlay),"Follower skills stay visible without a redundant player-menu toggle")
	await frames(3)
	var gear_before:Dictionary=Store.export_inventory(demo.inventory).duplicate(true)
	check(await press_skill(camp,woman_id,"follower_cook") and is_instance_valid(camp.follower_picker),"Female follower meal selection opens flattened right-side inventory")
	await frames(3)
	var skills_panel:Control=camp.follower_overlay.find_child("FollowerSkills",true,false)
	var flat=camp.follower_picker
	check(flat.row_heading.text=="Choose item to Cook","Follower Cook selector has the requested heading")
	var left_rect:Rect2=skills_panel.get_global_rect()
	var right_rect:Rect2=flat.get_global_rect()
	panel_rect=camp.menu.get_child(0).get_global_rect()
	check(left_rect.get_center().x<camp.size.x*.3 and right_rect.get_center().x>camp.size.x*.6 and left_rect.end.x<right_rect.position.x and not left_rect.intersects(panel_rect) and not right_rect.intersects(panel_rect),"Skills remain aligned left beside the separate right inventory without overlapping the bottom actions")
	click(camp.rest_button.get_global_rect().get_center())
	check(is_instance_valid(camp.follower_picker) and not camp.transitioning,"The right chooser prevents click-through to other camp actions")
	var scroll_rect:Rect2=flat.scroll.get_global_rect()
	var outer_rect:Rect2=flat.get_global_rect()
	var left_margin:float=flat.grid_cells[0].get_global_rect().position.x-outer_rect.position.x
	var right_margin:float=outer_rect.end.x-flat.grid_cells[9].get_global_rect().end.x
	check(absf(left_margin-right_margin)<=1.,"Grid outer margins match: left %.1f, right %.1f"%[left_margin,right_margin])
	check(flat.grid_cells[49].get_global_rect().end.y<=scroll_rect.end.y+.1 and flat.grid_cells[50].get_global_rect().position.y>=scroll_rect.end.y-.1,"Default-size right grid shows exactly five complete native slot rows before scrolling")
	check(flat.grid_cells.size()>=80 and flat.grid_cells.all(func(cell):return cell.get_parent()==flat.grid),"One scrollable grid contains more slots than the regular backpack, with no anatomical columns")
	check(flat.grid_cells.any(func(cell):return cell.item_id=="food" and cell.quantity==3 and cell.self_modulate==Color.WHITE) and flat.grid_cells.any(func(cell):return cell.item_id=="sword" and cell.self_modulate.r<.75),"Eligible food is gold-lit and counted; equipped but ineligible sword is visibly dim")
	check(pick(flat,"sword") and pick(flat,"food",MOUSE_BUTTON_RIGHT) and is_instance_valid(camp.follower_picker) and camp.follow_actions.follower_cook.is_empty() and Store.export_inventory(demo.inventory)==gear_before,"Noneligible and right-click inputs cannot mutate or schedule inventory")
	var food_cell:Control
	for cell in flat.grid_cells:
		if cell.item_id=="food":food_cell=cell;break
	hover(food_cell.get_global_rect().get_center())
	await frames(3)
	check(flat.hover_tooltip.visible and flat.hover_label.text==demo.inventory.item_label("food"),"Actual flat gear selector hover displays the item name only")
	await shot("camp-follower-flat-cook",food_cell.get_global_rect().get_center())
	hover(Vector2(640,16))
	await frames(3)
	check(not flat.hover_tooltip.visible,"Item hover tooltip disappears outside its slot")
	tap(KEY_E)
	await frames()
	check(not is_instance_valid(camp.follower_picker) and camp.follower_heading=="Follower actions" and not flow.equipment.visible,"Inventory key closes only the flattened chooser")
	check(await press_skill(camp,woman_id,"follower_cook") and is_instance_valid(camp.follower_picker),"Reopen right-side chooser while left skills remain")
	await frames()
	check(pick(camp.follower_picker,"food") and camp.follow_actions.follower_cook==["food"] and demo.run.food==3,"Meal only scheduled, food untouched before sleep")
	await frames(4)
	demo.inventory.move_to("pendant_rope_ruby","accessories",0)
	demo.inventory.add_gear_copy("chestplate",1,.45)
	var spare:String=demo.inventory.gear_reserves.keys()[0]
	check(await press_skill(camp,woman_id,"mend") and is_instance_valid(camp.follower_picker),"Mending opens flattened damage-item selector")
	await frames(3)
	flat=camp.follower_picker
	check(flat.grid_cells.any(func(cell):return cell.item_id=="pendant_rope_ruby" and cell.destination=="accessories") and flat.grid_cells.any(func(cell):return cell.item_id==spare and cell.condition_fraction==.45 and cell.item_id in flat.selection_ids) and flat.grid_cells.any(func(cell):return cell.item_id=="chestplate" and cell.destination=="chest" and cell.condition_fraction==.2),"The flat inventory includes accessories, equipped layers, and distinct physical spares with exact condition")
	check(flat.row_heading.text=="Choose item to Mend","Follower Mend selector has the requested heading")
	await shot("camp-follower-flat-mend")
	check(pick(flat,"chestplate") and camp.follow_actions.mend==["chestplate"] and demo.inventory.condition_of("chestplate")==.2,"Mend selected but not repaired before sleep")
	await frames(4)
	check(await press_skill(camp,woman_id,"heal"),"Healing opens the specific follower's party target menu")
	await frames(4)
	check(camp.follower_right.find_children("*","Label",true,false).any(func(label):return label.text=="Choose person to Heal"),"Heal party selector has the requested person heading")
	check(camp.heal_cards.size()==3 and camp.heal_cards.player.portrait.texture!=null and camp.heal_cards[woman_id].portrait.texture!=null and camp.heal_cards[priest_id].caption.text==Roster.label(demo.run.followers[1]) and camp.heal_cards.values().all(func(card):return card.size.y<=210. and card.get_global_rect().encloses(card.caption.get_global_rect())),"Heal shows thumbnails and names of the player and both living followers")
	var healthy_card:Button=camp.heal_cards[priest_id]
	check(healthy_card.disabled and healthy_card.modulate.r<.8 and not camp.heal_cards[woman_id].disabled and not camp.heal_cards.player.disabled,"Fully healthy follower remains dim and unselectable, wounded follower and player selectable")
	hover(healthy_card.get_global_rect().get_center())
	await frames(3)
	check(camp.follower_hover_tooltip.visible and camp.follower_hover_label.text=="Fully healthy","Actual hover on disabled full-health follower shows the exact two-word tooltip")
	click(healthy_card.get_global_rect().get_center())
	check(camp.follow_actions.heal.is_empty() and demo.inventory.material_count("bandage")==1 and demo.inventory.material_count("ointment")==1,"Clicking a fully healthy follower cannot assign care or consume medicine")
	await shot("camp-follower-heal",healthy_card.get_global_rect().get_center())
	tap(KEY_ESCAPE)
	await frames()
	check(camp.follower_heading=="Follower actions" and camp.follow_actions.heal.is_empty() and not camp.transitioning,"Escape from Heal target submenu returns to follower options")
	check(await press_skill(camp,woman_id,"heal"),"Reopen the woman's party target submenu")
	await frames()
	check(await press_heal(camp,"player") and camp.follow_assignments.heal.get(woman_id)=="player","Woman assigns her Healing skill to the player")
	await frames(4)
	check(await press_skill(camp,priest_id,"heal"),"Second healer opens his own recipient chooser")
	await frames(3)
	check(camp.heal_cards.player.disabled and camp.follow_assignments.heal.get(woman_id)=="player","One target cannot be assigned twice by different healers")
	check(await press_heal(camp,woman_id) and camp.follow_actions.heal==["player",woman_id] and camp.follow_assignments.heal.get(priest_id)==woman_id,"Second healer assigns the wounded woman independently")
	await frames(3)
	check(await press_skill(camp,priest_id,"heal") and camp.follow_assignments.heal.size()==1 and camp.follow_assignments.heal.get(woman_id)=="player","Toggling the priest's assigned skill removes only his recipient")
	await frames(3)
	check(await press_skill(camp,priest_id,"heal"),"Reopen second healer after cancelling only his skill")
	await frames(3)
	check(await press_heal(camp,woman_id) and camp.follow_actions.heal.size()==2,"Restore second assigned recipient")
	await frames(3)
	check(press(camp,"Back"),"Heal menu returns to follower actions")
	await frames(4)
	check(await press_skill(camp,woman_id,"sing"),"Music request toggled")
	await frames(4)
	check(await press_skill(camp,priest_id,"confess"),"Priest request toggled as future stub")
	await frames(4)
	await shot("camp-follower-actions")
	check(camp.menu.visible and is_instance_valid(camp.follower_overlay) and camp.follower_skill_buttons[woman_id].follower_cook.button_pressed,"The assigned skill stays highlighted while ordinary camp actions remain available")
	await frames(3)
	var tabs_position:Vector2=button(camp.follower_overlay,"Skills").get_global_rect().position
	check(press(camp.follower_overlay,"Affinity"),"Affinity tab opens beside existing camp controls")
	await frames(3)
	check(button(camp.follower_overlay,"Skills").get_global_rect().position.is_equal_approx(tabs_position),"Skills/Affinity tabs remain anchored at the same top-left point when switching")
	check(camp.follower_tab=="Affinity" and camp.follower_cards.size()==2 and camp.follower_cards.values().all(func(card):return card.meter.value==.5 and card.meter.position_at(.5).is_equal_approx(card.meter.track_rect().get_center())),"Both affinity cards show midpoint neutral markers on their tracks")
	var affinity_meter:Control=camp.follower_cards[woman_id].meter
	hover(affinity_meter.get_global_rect().get_center())
	await frames(3)
	check(camp.follower_hover_tooltip.visible and camp.follower_hover_label.text=="Neutral","Actual affinity hover reports Neutral with no invented effect")
	await shot("camp-follower-affinity",affinity_meter.get_global_rect().get_center())
	check(press(camp.follower_overlay,"Skills"),"Skills tab returns without a redundant action button")
	await frames(3)
	check(camp.follower_skill_buttons[woman_id].follower_cook.button_pressed and camp.follower_skill_buttons[priest_id].heal.button_pressed and camp.follow_actions.heal.size()==2,"Changing tabs retains each selected skill and recipient")
	var prior_hp:float=demo.run.followers[1].hp
	demo.run.followers[1].hp=0.
	check(camp.validated_follow_actions().heal==["player"] and not camp.validated_follow_actions().confess and demo._camp_heal_plan().keys()==["player"],"Overnight plan revalidates the exact living skill owner rather than reassignment by spare capacity")
	demo.run.followers[1].hp=prior_hp
	demo.run.minutes=21.*60.
	demo.run.hp=60
	demo.run.stamina=70.
	var wake:float=demo.camp_sleep_plan().wake
	demo.store.directory=old_dir.path_join("run_1.cfg")
	var before_failed:Dictionary=demo.run.duplicate(true)
	check(press(camp,"Sleep") and await settled(camp) and is_instance_valid(camp) and demo.run.minutes==before_failed.minutes and demo.run.food==3 and demo.inventory.material_count("bandage")==1 and demo.inventory.material_count("ointment")==1 and demo.inventory.condition_of("chestplate")==.2 and demo.run.followers[0].hp==40. and Rules.morale_of(demo.run)==Rules.morale_of(before_failed),"Failed overnight checkpoint restores meal, medicine, mending, followers and clock")
	demo.store.directory=old_dir
	check(press(camp,"Sleep") and await settled(camp),"Actual overnight sleep completes")
	var saved:Dictionary=demo.store.load_slot(1)
	check(saved.minutes==wake and saved.hp==100 and saved.stamina==100.,"Exact recovery wake time and restored physiology persisted")
	check(saved.food==2 and saved.last_meal==wake and saved.last_camp_effects.meal_fraction==1./3.,"Overnight meal consumed and split fraction persisted")
	check(demo.inventory.condition_of("chestplate")==1. and demo.inventory.condition_of(spare)==.45 and demo.inventory.material_count("bandage")==0 and demo.inventory.material_count("ointment")==0 and saved.followers[0].hp>40.,"Selected mending and healer supplies committed")
	check(saved.last_camp_effects.sing and saved.last_camp_effects.confess and is_equal_approx(Rules.morale_of(saved),.6) and saved.followers.all(func(record):return record.affinity==.5),"Selected Music raises saved party morale once, with affinity unaffected")
	var old_map:Vector2=demo.stage.player
	demo._start_surface_camp()
	camp=demo.surface_camp
	check(await settled(camp) and camp.menu.visible,"Camp opens after overnight recovery")
	await frames(3)
	check(camp.dungeon_buttons.craft.visible==not Rules.recipes(demo.inventory,demo.run).is_empty(),"Craft visibility follows actual available recipes after recovery")
	# Heavy legitimate inventory: enough independent gear copies to exceed
	# even the 80-slot baseline. Scroll the actual pane to an exact alias.
	demo.inventory.add_gear_copy("chestplate",85,.42)
	var overflow:String=demo.inventory.gear_reserves.keys().back()
	check(is_instance_valid(camp.follower_overlay),"Left skills appear by default after reopening camp with a full inventory")
	await frames()
	check(await press_skill(camp,woman_id,"mend") and is_instance_valid(camp.follower_picker),"Open large flat inventory")
	await frames(5)
	flat=camp.follower_picker
	check(flat.grid_cells.size()>80 and flat.scroll.get_v_scroll_bar().max_value>flat.scroll.size.y,"Additional rows remain in the scrollable single grid")
	var target:Control
	for cell in flat.grid_cells:
		if cell.item_id==overflow:target=cell;break
	if is_instance_valid(target):flat.scroll.ensure_control_visible(target)
	await frames(4)
	check(is_instance_valid(target) and flat.scroll.scroll_vertical>0 and flat.scroll.get_global_rect().has_point(target.get_global_rect().get_center()) and pick(flat,overflow) and camp.follow_actions.mend==[overflow] and demo.inventory.condition_of(overflow)==.42,"Scrolled physical spare selection schedules the exact copy, with no immediate repair")
	check(camp.menu.visible and not camp.transitioning and is_instance_valid(camp.follower_overlay),"Assignment returns to the ordinary camp and persistent left panel")
	tap(KEY_ESCAPE)
	check(await settled(camp) and not is_instance_valid(demo.surface_camp) and demo.stage.player==old_map and not demo.suspended,"Only plain camp Escape exits to the exact previous world point")
	# Full party retains the persistent skill list; no extra menu toggle.
	demo.run.followers=[]
	for offer in Roster.make_offers(203213,true).slice(0,1)+Roster.make_offers(203214,true).slice(0,1)+Roster.make_offers(203212,true).slice(0,6):Roster.recruit(demo.run,offer)
	demo._start_surface_camp()
	camp=demo.surface_camp
	check(await settled(camp) and camp.party_layers.size()==8 and is_instance_valid(camp.follower_overlay),"Full eight-person following enters with the default skills sidebar")
	await frames(3)
	check(camp.follower_cards.size()==8 and camp.follower_scroll.get_v_scroll_bar().max_value>camp.follower_scroll.size.y and camp.follower_tab=="Skills","Full party including combat-only knights appears in the scrollable default Skills tab")
	check(camp.follower_cards.values().all(func(card):return card.get_global_rect().encloses(card.caption.get_global_rect())),"Long knight cognomens remain inside their actual Skills portrait windows")
	await shot("camp-follower-full-party")
	check(press(camp.follower_overlay,"Affinity"),"Full party can switch to Affinity")
	await frames(3)
	check(camp.follower_cards.size()==8 and camp.follower_cards.values().all(func(card):return card.meter.value==.5 and card.portrait.texture!=null and card.caption.text!=""),"All eight actual portraits and names have separate neutral affinity meters")
	check(camp.follower_cards.values().all(func(card):return card.get_global_rect().encloses(card.caption.get_global_rect()) and card.get_global_rect().encloses(card.meter.get_global_rect())),"Even long knight cognomens and their meters remain inside each portrait card")
	await shot("camp-follower-full-party-affinity")
	check(press(camp.follower_overlay,"Skills"),"Return to full-party Skills default layout")
	await frames(3)
	check(not is_instance_valid(button(camp.menu,"Follower actions")) and camp.party_layers.size()==8 and camp.menu.visible,"Full-party sidebar needs no redundant action button")
	await frames(3)
	check(is_instance_valid(camp.follower_overlay) and camp.party_layers.size()==8,"Full-party skills list remains visible without changing actors")
	var cooks:Array=demo.run.followers.filter(func(record):return Rules.follower_can(record,"follower_cook"))
	check(cooks.size()>=2,"Full-party test includes two independently eligible cooks")
	if cooks.size()>=2:
		var cook_one:String=cooks[0].id
		var cook_two:String=cooks[1].id
		check(await press_skill(camp,cook_one,"follower_cook") and is_instance_valid(camp.follower_picker),"First cook opens personal meal selector after scrolling")
		await frames(3)
		check(pick(camp.follower_picker,"food") and camp.follow_assignments.follower_cook.get(cook_one)=="food","First cook reserves one ration without spending it")
		await frames(4)
		check(await press_skill(camp,cook_two,"follower_cook") and is_instance_valid(camp.follower_picker),"Second cook opens independent selector from lower roster row")
		await frames(3)
		check(pick(camp.follower_picker,"food") and camp.follow_actions.follower_cook==["food","food"] and demo.run.food==2,"Two cooks independently reserve the two available rations")
		await frames(4)
		check(await press_skill(camp,cook_one,"follower_cook") and camp.follow_actions.follower_cook==["food"] and camp.follow_assignments.follower_cook.has(cook_two),"Cancelling first cook cannot clear second cook's task")
		await frames(3)
	camp.request_exit()
	check(await settled(camp) and not is_instance_valid(demo.surface_camp),"Full-party camp exits normally")
	Bindings.load_saved(original_bindings)
	print("Camp actions audit: ",checks," checks; ",failures," failures")
	quit(failures)
