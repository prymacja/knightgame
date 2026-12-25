extends SceneTree
const PickerInput=preload("res://tools/encounter_picker_input.gd")

const Gear=preload("res://equipment_data.gd")
const Store=preload("res://expedition/run_store.gd")
const Layout=preload("res://expedition/layout.gd")
const HUD=preload("res://overlay.gd")
var checks:=0
var failures:=0
var demo
var stage
var flow
var cursor
var out:String

func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func freeze()->void:
	stage=demo.stage
	stage.set_process(false)
	stage.set_physics_process(false)
	stage.hud.set_process(false)
	stage.resume_game()
func refresh()->void:
	stage._process(0.)
	stage.hud._process(.20)
func motion(at:Vector2,down:=true)->void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e,true)
func button(at:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)
func key(code:int)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	root.push_input(e,true)
	e=e.duplicate();e.pressed=false
	root.push_input(e,true)
func point(id:String)->Vector2:
	for i in stage.hud.loot_preview_items.size():
		if stage.hud.loot_preview_items[i].id==id:return stage.hud.loot_preview_cell(stage.hud._loot_preview_layout(),i).get_center()
	return Vector2.INF
func find_empty_ground()->Vector2:
	for room:Vector2 in stage.plan.rooms:
		for offset:Vector2 in [Vector2(45,28),Vector2(-45,28),Vector2(45,-28),Vector2(-45,-28),Vector2.ZERO]:
			var p:=room+offset
			if stage._resolve_player(p).distance_to(p)>1.:continue
			stage.player=p
			if demo.interaction_prompt().is_empty():return p
	return Vector2.INF
func record(id:String,at:Vector2,items:Dictionary)->Dictionary:
	var body:Dictionary={"id":id,"kind":"bandit","source_enemy":"debug_foe_drag_fixture","sprite":"penitent","heading":2,"position":at,"loot":items,"condition":{}}
	stage.floor_state.corpses[id]=body
	stage.hud._clear_loot_preview();refresh()
	return body
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames();await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"Actual game capture: "+name)
func drag(id:String,to:Vector2)->bool:
	var eq=flow.equipment
	var cell:Control=null
	for c in eq.body_cells.values()+eq.grid_cells:
		if c.item_id==id and c.is_visible_in_tree() and eq._contains(c,c.get_global_transform_with_canvas()*(c.size*.5)):
			cell=c;break
	if cell==null:return false
	var p:Vector2=cell.get_global_transform_with_canvas()*(cell.size*.5)
	motion(p,false);button(p,true);motion(to)
	var started:bool=is_instance_valid(eq.preview)
	button(to,false)
	return started
func open_eq()->void:
	key(KEY_E);await frames()
	cursor._set_relative_mode(false,false)
func close_eq()->void:
	key(KEY_E);await frames()
	cursor._set_relative_mode(false,false)
	refresh()
func run()->void:
	out=OS.get_environment("TEMP").path_join("loot-sweep-drop")
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://game_flow.tscn")
	await frames();flow=current_scene
	flow.tuning.values.godmode=false
	flow.open_destination("expedition")
	await frames();demo=flow.active
	demo.store.directory="user://loot-sweep-drop-"+str(Time.get_ticks_usec())
	demo.seed_text="42";demo._start_run();demo._enter_floor(0)
	await frames();freeze();stage.enemies.clear()
	cursor=root.get_node("GamePointer");cursor.set_process(false);cursor._set_relative_mode(false,false)
	var at:=find_empty_ground()
	check(at!=Vector2.INF,"Find unoccupied reachable dungeon ground")
	if at==Vector2.INF:quit(failures+1);return
	demo.inventory.move("torch","left_arm")
	var original_gold:int=demo.inventory.gold
	var body:=record("corpse_debug_foe_drag_sweep",at,{"ruby":1,"raw_meat":3,"gold":7,"fuel":2,"food":1})
	var layout:Dictionary=stage.hud._loot_preview_layout()
	var initial:Array=stage.hud.loot_preview_items.duplicate()
	check(initial.size()==5,"Actual HUD exposes five known stacks at the player's feet")
	if initial.size()!=5:quit(failures+1);return
	await snap("loot-before-sweep")
	var p:Vector2=point("ruby");var end:Vector2=point("food")
	button(p,true)
	check(stage.hud._loot_preview_layout()==layout and stage.hud.loot_sweep_taken.has("ruby") and stage.hud.loot_preview_items.size()==5,"First press consumes only hit stack without shifting cells")
	motion(end)
	check(stage.hud.loot_sweep_taken.size()==5 and stage.hud.loot_preview_items.size()==5,"Single fast motion crosses every intervening frozen cell")
	await snap("loot-after-sweep-held")
	button(end,false);refresh()
	check(demo.cache_rewards(body).is_empty() and demo.inventory.material_count("ruby")==1 and demo.inventory.material_count("raw_meat")==3 and demo.inventory.gold==original_gold+7 and demo.run.fuel>=2,"Sweep preserves full quantities and clears original marker exactly once")
	check(not stage.attack_held and not stage.released_after_tap and stage.attack_queue<=0. and not stage.loot_click_held,"Sweep release never reaches attack or special input")
	var mixed:=record("corpse_debug_foe_drag_merge",at,{"ruby":2,"gold":4,"potion":1})
	var ruby_at:Vector2=point("ruby");var gold_at:Vector2=point("gold")
	button(ruby_at,true);button(ruby_at,false);refresh()
	check(demo.cache_rewards(mixed)=={"gold":4,"potion":1} and demo.inventory.material_count("ruby")==3,"Ordinary click still compacts one collected slot on release")
	# Reintroducing an already-taken ID must not be hidden by loot_taken.
	await open_eq()
	check(flow.equipment.visible,"Actual E opens Equipment")
	check(drag("ruby",Vector2(14,14)),"Actual equipped-grid drag leaves the window")
	await frames()
	check(demo.inventory.material_count("ruby")==0 and demo.cache_rewards(mixed).get("ruby",0)==3 and stage.floor_state.player_drops.has(mixed.id),"Dropped stack merges into same marker even after its original ruby is claimed")
	check(stage.loot_marker_records().filter(func(c):return c.id==mixed.id).size()==1,"Merge never duplicates marker")
	await close_eq()
	var loaded:Dictionary=demo.store.load_slot(demo.run.slot)
	check(loaded.floors[0].player_drops[mixed.id].items.ruby[0].count==3 and loaded.inventory.materials.get("ruby",0)==0,"Merged stack and ownership committed in the same save")
	p=point("ruby");button(p,true);button(p,false);refresh()
	check(demo.inventory.material_count("ruby")==3 and not stage.floor_state.player_drops.has(mixed.id),"Re-loot exact merged stack and leave other stacks untouched")
	# Leaving the original marker cancels the gesture even if re-entered
	# before release; a release after leaving the OS window is consumed.
	stage.floor_state.opened[mixed.id]=true
	var cancel:=record("corpse_debug_foe_drag_cancel",at,{"food":1,"fuel":1,"gold":1})
	var start:Vector2=point("food");var last:Vector2=point("gold")
	button(start,true)
	stage.player=at+Vector2(2000,0);refresh()
	stage.player=at;refresh();motion(last);button(last,false);refresh()
	check(demo.cache_rewards(cancel)=={"fuel":1,"gold":1},"Leaving and re-entering the marker cancels the active sweep")
	button(point("fuel"),true)
	stage._notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	button(last,false)
	stage._notification(Node.NOTIFICATION_WM_MOUSE_ENTER)
	check(demo.cache_rewards(cancel)=={"gold":1} and not stage.attack_held and not stage.released_after_tap and not stage.loot_click_held,"Leaving the window cancels sweep and consumes its release")
	stage.floor_state.opened[cancel.id]=true
	# Capacity rejection leaves the item offered, not silently truncated.
	demo.inventory.materials["ruby"]=Gear.MAX_STACK
	var cap:=record("corpse_debug_foe_drag_capacity",at,{"ruby":1})
	stage.floor_state.opened[mixed.id]=true;refresh()
	p=point("ruby");button(p,true);button(p,false);refresh()
	check(demo.inventory.material_count("ruby")==Gear.MAX_STACK and demo.cache_rewards(cap)=={"ruby":1},"Full stack leaves source marker unchanged")
	# A capped physical stack may merge with generated loot. Claim only
	# what's available, keeping both sources and exact persisted residuals.
	await open_eq()
	check(drag("ruby",Vector2(14,14)) and demo.cache_rewards(cap)=={"ruby":Gear.MAX_STACK+1},"MAX_STACK material merges onto existing one-unit marker")
	await close_eq();p=point("ruby");button(p,true);button(p,false);refresh()
	check(demo.inventory.material_count("ruby")==Gear.MAX_STACK and demo.cache_rewards(cap)=={"ruby":1},"Oversized merged pile fills inventory and preserves remaining unit")
	demo.inventory.materials["ruby"]-=1 # fixture models consuming a single material
	p=point("ruby");button(p,true);button(p,false);refresh()
	check(demo.inventory.material_count("ruby")==Gear.MAX_STACK and demo.cache_rewards(cap).is_empty(),"Freed stack space permits exact residual pickup")
	demo.inventory.materials["ruby"]=Gear.MAX_STACK-1
	var partial:=record("corpse_debug_foe_drag_partial",at,{"ruby":3})
	await open_eq();check(drag("ruby",Vector2(14,14)),"Merge loose MAX_STACK-1 with three generated units");await close_eq()
	var partial_dir:String=demo.store.directory
	var partial_block:="user://blocked-partial-pickup-"+str(Time.get_ticks_usec())
	var partial_file:=FileAccess.open(partial_block,FileAccess.WRITE);partial_file.store_string("fixture");partial_file.close()
	demo.store.directory=partial_block
	p=point("ruby");button(p,true);button(p,false);refresh()
	check(demo.inventory.material_count("ruby")==0 and demo.cache_rewards(partial)=={"ruby":Gear.MAX_STACK+2} and not stage.floor_state.get("loot_taken",{}).has(partial.id),"Failed partial pickup rolls back loose and generated quantities")
	demo.store.directory=partial_dir
	p=point("ruby");button(p,true);button(p,false);refresh()
	check(demo.inventory.material_count("ruby")==Gear.MAX_STACK and demo.cache_rewards(partial)=={"ruby":2} and stage.floor_state.loot_taken[partial.id].ruby==1,"Partial generated claim counted exactly")
	var partial_saved:Dictionary=demo.store.load_slot(demo.run.slot)
	check(partial_saved.floors[0].loot_taken[partial.id].ruby==1,"Partial generated ledger recorded durably")
	demo.inventory.materials["ruby"]-=2
	p=point("ruby");button(p,true);button(p,false);refresh()
	check(demo.inventory.material_count("ruby")==Gear.MAX_STACK and demo.cache_rewards(partial).is_empty(),"Partial generated remainder collected exactly once")
	demo.inventory.materials["ruby"]=3;refresh()
	# Dropping a worn item preserves its exact condition and missing preset.
	demo.inventory.move("sword","right_arm");demo.inventory.set_condition("sword",.41)
	demo.inventory.save_loadout(0)
	await open_eq()
	var eq=flow.equipment
	var inside:Vector2=eq.window.get_global_transform_with_canvas()*Vector2(570,670)
	check(drag("sword",inside) and demo.inventory.owns("sword"),"Interior gap cannot drop equipped sword")
	# The legal gutter snap may relocate the item; let the authoritative
	# deferred cell refresh finish before starting a separate gesture.
	await frames()
	check(drag("sword",Vector2(14,14)),"Actual worn sword drags outside EQ")
	await frames()
	var new_id:=""
	for id:String in stage.floor_state.player_drops:
		if id.begins_with("player_drop_"):new_id=id
	check(not new_id.is_empty() and not demo.inventory.owns("sword") and not demo.inventory.can_apply_loadout(0),"Fresh marker owns worn sword and unavailable preset cannot clone it (marker=%s, owns=%s, applicable=%s, drops=%s)"%[new_id,demo.inventory.owns("sword"),demo.inventory.can_apply_loadout(0),stage.floor_state.player_drops.keys()])
	if new_id.is_empty():quit(failures+1);return
	check(is_equal_approx(float(stage.floor_state.player_drops[new_id].items.sword[0].condition),.41),"Dropped gear records the actual worn condition")
	await close_eq()
	# Show the actual raised shaft beside the knight rather than hidden
	# behind his body when he stands exactly on its ground contact.
	var standing:Vector2=stage.player
	for heading in 8:
		var nearby:=standing+Vector2.from_angle(heading*TAU/8.)*30.
		if stage._resolve_player(nearby).distance_to(nearby)>1.:continue
		stage.player=nearby
		if demo.interaction_prompt().get("loot_id","")==new_id:break
		stage.player=standing
	refresh();await snap("dropped-sword-marker")
	stage.player=standing;refresh()
	check(demo.checkpoint(),"Dropped equipment checkpoints")
	demo._resume_slot(demo.run.slot);await frames();freeze();stage.enemies.clear();cursor._set_relative_mode(false,false);refresh()
	check(not demo.inventory.owns("sword") and demo.interaction_prompt().get("loot_id","")==new_id,"Reload retains new drop at same position")
	p=point("sword");button(p,true);button(p,false);refresh()
	check(demo.inventory.owns("sword") and is_equal_approx(demo.inventory.condition_of("sword"),.41) and demo.inventory.can_apply_loadout(0),"Reacquired same condition and preset becomes usable again")
	# Admin-created spare gear is a distinct physical copy. A user-dropped
	# spare must be reacquired as a spare, not converted into gold.
	check(demo.inventory.add_gear_copy("sword",1,.23),"Create physical spare for cross-system regression")
	var spare:=""
	for alias:String in demo.inventory.gear_reserves:
		if Gear.catalog_id(alias)=="sword":spare=alias
	check(not spare.is_empty(),"Spare has independent physical identity")
	await open_eq()
	check(drag(spare,Vector2(14,14)) and not demo.inventory.gear_reserves.has(spare),"Drop actual spare cell without affecting canonical sword")
	await close_eq()
	var gold_before:int=demo.inventory.gold
	p=point("sword");button(p,true);button(p,false);refresh()
	var restored_spares:int=0
	for alias:String in demo.inventory.gear_reserves:
		if Gear.catalog_id(alias)=="sword" and is_equal_approx(float(demo.inventory.gear_reserves[alias].condition),.23):restored_spares+=1
	check(restored_spares==1 and demo.inventory.gold==gold_before and is_equal_approx(demo.inventory.condition_of("sword"),.41),"Spare recovery preserves exact condition rather than selling or altering active weapon")
	# Drop and retrieve torch active fuel plus all full reserves.
	demo.inventory.add_to_backpack("torch",2);demo.inventory.set_condition("torch",.37)
	var torch_total:int=demo.inventory.torch_count()
	await open_eq()
	check(drag("torch",Vector2(14,14)) and demo.inventory.torch_count()==0,"Dropping torch slot transfers active and reserves together")
	await close_eq();p=point("torch");button(p,true);button(p,false);refresh()
	check(demo.inventory.torch_count()==torch_total and is_equal_approx(demo.inventory.condition_of("torch"),.37),"Torch stack restores exact remaining fuel and reserve quantity")
	# Clear the created spare only through a real drop/recovery or this
	# isolated test fixture; the subsequent sword-absence test needs one.
	for alias:String in demo.inventory.gear_reserves.keys():
		if Gear.catalog_id(alias)=="sword":
			var slot:int=demo.inventory.backpack.find(alias)
			demo.inventory.take_for_ground(alias,"backpack",slot)
	# Real failure rollback without replacing durable save.
	var before:=Store.export_inventory(demo.inventory)
	var prior_dir:String=demo.store.directory
	var blocker:="user://blocked-loot-dir-"+str(Time.get_ticks_usec())
	var f:=FileAccess.open(blocker,FileAccess.WRITE);f.store_string("fixture");f.close()
	await open_eq();demo.store.directory=blocker
	check(drag("sword",Vector2(14,14)),"Actual drop attempted with save directory blocked")
	await frames()
	check(Store.export_inventory(demo.inventory)==before and stage.floor_state.player_drops.is_empty(),"Failed drop save rolls back ownership and marker")
	demo.store.directory=prior_dir;await close_eq()
	# Ordinary World Map uses intentional, saved discard (no ground markers).
	demo._open_surface("world");await frames();key(KEY_E);await frames();cursor._set_relative_mode(false,false)
	check(drag("sword",Vector2(14,14)) and not demo.inventory.owns("sword"),"Outside EQ on World Map discards the item through the combined callback")
	var surface_saved:Dictionary=demo.store.load_slot(demo.run.slot)
	var saved_gear:=Gear.new()
	Store.restore_inventory(saved_gear,surface_saved.inventory)
	check(not saved_gear.owns("sword"),"World Map discard is saved")
	key(KEY_E);await frames()
	# Regrant the worn sword for the separate outdoor encounter transfer.
	demo.spawn_item("sword");demo.inventory.set_condition("sword",.41)
	key(KEY_V);await frames(3)
	PickerInput.click(root,demo);await frames(5)
	await PickerInput.wait_for_encounter(demo)
	check(demo._in_encounter(),"Actual encounter opens from World Map")
	if demo._in_encounter():
		freeze();stage.enemies.clear();cursor._set_relative_mode(false,false)
		await open_eq()
		check(drag("sword",Vector2(14,14)) and not demo.inventory.owns("sword"),"Outdoor combat accepts same physical ground-drop gesture")
		await close_eq()
		var encounter_saved:Dictionary=demo.store.load_slot(demo.run.slot)
		check(encounter_saved.encounter.state.player_drops.size()==1,"Outdoor drop persists in encounter state")
		p=point("sword");button(p,true);button(p,false);refresh()
		check(demo.inventory.owns("sword") and is_equal_approx(demo.inventory.condition_of("sword"),.41),"Outdoor pickup restores condition via same HUD")
	print("Loot sweep and ground drop audit: ",checks," checks, failures ",failures)
	quit(failures)
