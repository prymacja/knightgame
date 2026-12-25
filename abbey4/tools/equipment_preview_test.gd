extends SceneTree
# Stable pixel-pitch paper doll and Navigation-only spawner regression.
const Gear=preload("res://equipment_data.gd")
const Equipment=preload("res://equipment.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void:
	run.call_deferred()
func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
func tabs_audit(tuning)->void:
	var bar:TabBar=tuning.tabs.get_tab_bar()
	check(not bar.clip_tabs,"All navigation tabs fit without overflow arrows")
	var labels:Array[String]=[]
	for i in range(tuning.tabs.get_tab_count()):
		labels.append(tuning.tabs.get_tab_title(i))
		if tuning.tabs.is_tab_hidden(i): continue
		var r:=bar.get_tab_rect(i)
		check(r.position.x>=0. and r.end.x<=bar.size.x+1.,"Visible tab fully fits: "+tuning.tabs.get_tab_title(i))
	check(not labels.has("Item Spawner") and not labels.has("Enemy Spawner"),"No direct spawner tabs")
	if bar.has_method("get_offset_buttons_visible"):
		check(not bool(bar.call("get_offset_buttons_visible")),"Actual tab overflow arrows absent")
func run()->void:
	var gear:=Gear.new()
	gear.body.under="tunic"
	gear.body.head="helmet"
	gear.body.chest="chestplate"
	var panel:=Equipment.new()
	root.add_child(panel)
	await settle()
	var specs:Array=[
		["","",false],["sword","shield",false],["spear","shield",false],
		["shield","spear",false],["sword","wooden_shield",false],["wooden_shield","sword",false],
		["mace","buckler",false],["torch","shield",false],["shield","torch",false],
		["lantern","",false],["","lantern",false],["spear","",true],["","spear",true],
		["sword","plain_shield",true],["plain_wooden_shield","sword",true],
		["","",true],["halberd","shield",false],["shield","halberd",false],["battle_axe","shield",false],["shield","battle_axe",false]
	]
	var fixed_rect:=Rect2()
	var stable_foot:=Vector2.ZERO
	var native_foot_y:=0.
	var out:=OS.get_environment("TEMP").path_join("knightgame-fixed-preview")
	if DisplayServer.get_name()!="headless": DirAccess.make_dir_recursive_absolute(out)
	var proofs:Array[Image]=[]
	for i in specs.size():
		var pair:Array=specs[i]
		gear.body.right_arm=pair[0]
		gear.body.left_arm=pair[1]
		gear.accessories.clear()
		if pair[2]:
			gear.accessories.append("lantern")
		panel.open(gear,false,{"food":2,"fuel":1,"potion":1})
		await settle()
		var rect:=panel.figure.get_global_rect()
		var pitch:=rect.size/Vector2(panel.figure_mask.get_size())
		var foot:=rect.position+(Vector2(panel.knight.ANCHOR*2)-Vector2(panel.FIGURE_CROP.position))*pitch
		var native:=panel.knight.fine_pixels()
		var feet_y:float=panel.knight.j.hip.y
		if i==0:
			fixed_rect=rect
			stable_foot=foot
			native_foot_y=feet_y
		check(rect==fixed_rect and foot==stable_foot and pitch==Vector2(2,2),"Pixel pitch and ground pivot unchanged: "+str(pair))
		check(panel.FIGURE_CROP.encloses(native.get_used_rect()),"Full held/mounted silhouette stays in fixed crop: "+str(pair))
		check(panel.knight.j.clip=="Idle" and panel.knight.key.z==2,"Paper doll uses actual south ready/prone pose")
		check(panel.figure.modulate==Color.WHITE,"Paper doll retains the full authored opacity and pigments")
		check(is_equal_approx(feet_y,native_foot_y),"Knight rig hip height stable across gear choices: "+str(pair))
		check(not panel._figure_hit(rect.position+Vector2(2,2)),"Transparent margin still not a drop target")
		if DisplayServer.get_name()!="headless" and i in [0,1,2,11,16,18]:
			var shot:=root.get_texture().get_image()
			shot.save_png(out.path_join("equipment-case-%d.png"%i))
			var crop:=Rect2i(Vector2i(panel.window.global_position)+Vector2i(210,120),Vector2i(145,430))
			if i in [0,1,2,11]:proofs.append(shot.get_region(crop))
	if proofs.size()==4:
		var sheet:=Image.create_empty(proofs[0].get_width()*4,proofs[0].get_height(),false,Image.FORMAT_RGBA8)
		for i in range(4): sheet.blit_rect(proofs[i],Rect2i(Vector2i.ZERO,proofs[i].get_size()),Vector2i(i*proofs[i].get_width(),0))
		sheet.save_png(out.path_join("equipment-fixed-pivot-comparison.png"))
	panel.close()
	panel.queue_free()
	await settle()
	change_scene_to_file("res://game_flow.tscn")
	await settle()
	var flow=current_scene
	flow.open_destination("expedition")
	await settle()
	var demo=flow.active
	demo.store.directory="user://fixed-pivot-check"
	demo.seed_text="42"
	demo._start_run()
	demo.pause_stage()
	demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_navigation()
	await settle()
	tabs_audit(tuning)
	var heights:Dictionary={}
	for i in tuning.tabs.get_tab_count():
		if tuning.tabs.is_tab_hidden(i):continue
		tuning.tabs.current_tab=i
		await settle()
		heights[tuning.tabs.get_tab_title(i)]=tuning.panel.size.y
		if DisplayServer.get_name()!="headless":
			root.get_texture().get_image().save_png(out.path_join("settings-"+tuning.tabs.get_tab_title(i).to_lower().replace(" ","-")+".png"))
	var target_height:float=heights.values()[0]
	check(heights.values().all(func(h):return is_equal_approx(h,target_height)),"Settings window has identical height across all tabs: "+str(heights))
	tuning.tabs.current_tab=tuning.teleport_tab
	await settle()
	check(tuning.item_spawner_button.is_visible_in_tree(),"Spawner button on Navigation page")
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(out.path_join("navigation-without-arrows.png"))
	tuning.item_spawner_button.pressed.emit()
	await settle()
	check(tuning.item_spawner_page.is_visible_in_tree() and not tuning.tabs.visible,"Only Navigation opens stand-alone item catalog")
	check(tuning.spawn_cells.size()==Gear.spawn_ids().size(),"All item spawn thumbnails retained")
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(out.path_join("item-spawner-standalone.png"))
	tuning.escape()
	await settle()
	check(tuning.tabs.is_visible_in_tree() and tuning.tabs.current_tab==tuning.teleport_tab and not tuning.item_spawner_page.visible,"Escape returns from catalog to Navigation")
	flow.open_destination("dungeon")
	await settle()
	flow.active.pause_game()
	tuning.open_navigation()
	await settle()
	tabs_audit(tuning)
	check(not tuning.item_spawner_button.visible,"No catalog in Dungeon Demo")
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(out.path_join("dungeon-navigation-without-arrows.png"))
	check(tuning.enemy_spawner_button.is_visible_in_tree() and not tuning.enemy_spawner_button.disabled,"Dungeon Demo enemy spawner reachable only via Navigation")
	tuning.enemy_spawner_button.pressed.emit()
	await settle()
	check(tuning.enemy_spawner_page.is_visible_in_tree() and not tuning.tabs.visible and not tuning.settings_actions.visible,"Enemy spawner opens dedicated catalog without settings footer")
	check(tuning.enemy_spawn_cells.keys()==preload("res://enemy_kind.gd").LEGACY_IDS+preload("res://enemy_kind.gd").NEW_IDS+preload("res://enemy_kind.gd").WILDLIFE_IDS,"All existing and new bestiary thumbnails retained")
	if DisplayServer.get_name()!="headless":
		root.get_texture().get_image().save_png(out.path_join("enemy-spawner-standalone.png"))
	tuning.escape()
	await settle()
	check(tuning.tabs.is_visible_in_tree() and tuning.tabs.current_tab==tuning.teleport_tab and not tuning.enemy_spawner_page.visible,"Escape returns from enemy spawner to Navigation")
	print("Equipment preview audit: ",checks," checks, failures ",failures)
	quit(failures)
