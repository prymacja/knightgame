extends SceneTree
const Studio=preload("res://sprite_studio.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
const Kind=preload("res://enemy_kind.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",what)
func _initialize()->void:
	call_deferred("audit")
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,name)
func audit()->void:
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	check(studio.body_picker.get_item_text(studio.entity_values.find("penitent"))=="Leaping Demon" and studio.body_picker.get_item_text(studio.entity_values.find("cantor"))=="Sorcerer Demon","Renamed demon labels use the original stable entity IDs")
	check(not studio.entity_values.has("warden"),"Archived Warden is excluded from Sprite Studio")
	studio._set_body_type("penitent")
	studio.playing=false
	await capture("entity-studio-leaping-demon.png")
	studio._set_body_type("cantor")
	await capture("entity-studio-sorcerer-demon.png")
	for id in ["male","female","elderly","horse","cynocephalus","bandit"]+Rig.ids():
		var idx:int=studio.entity_values.find(Rig.species(id))
		check(idx>=0,"Entity available "+id)
		studio.body_picker.select(idx)
		studio.body_picker.item_selected.emit(idx)
		if studio.variant_row.visible:
			var variant_idx:int=studio.variant_values.find(id)
			studio.variant_picker.select(variant_idx)
			studio.variant_picker.item_selected.emit(variant_idx)
		check(studio.body_type==id and not studio.motion_values.is_empty(),"Entity and real motions "+id)
		if not studio.is_enemy_sheet():
			var area:=Area.new()
			area.configure_preview(studio.active_preview_model(),id,{})
			root.add_child(area)
			await process_frame
			area.set_physics_process(false)
			var start:Vector2=area.player
			area.advance_preview(.2,Vector2.RIGHT,false,false)
			check(area.player.x>start.x and area.pose_clip==("Run" if id=="horse" else "Walk"),"Detached body movement "+id)
			if id in ["male","cynocephalus","bandit"]:
				area._attack_press()
				area.advance_preview(.15,Vector2.ZERO,false,false)
				check(area.pose_clip in ["Across","Reverse","Rise","RiseReverse","FallCut","FallReverse","Jab"],"Body attack "+id)
				if id=="bandit":area.request_enemy_action("Idle")
				else:area.attack_left=0.;area.attack_hold=0.
				area.advance_preview(.2,Vector2.ZERO,true,false)
				if area.preview_model.look.right_arm in preload("res://equipment_data.gd").SHIELDS or area.preview_model.look.left_arm in preload("res://equipment_data.gd").SHIELDS:
					check(area.pose_clip=="Guard","Body shield guard "+id)
			if id=="female":
				area._trigger_pose_button("Pray")
				area.advance_preview(.2,Vector2.ZERO,false,false)
				check(area.pose_clip=="Pray","Female prayer")
			elif id=="elderly":
				area._trigger_pose_button("Sit")
				area.advance_preview(.2,Vector2.ZERO,false,false)
				check(area.pose_clip=="Sit","Elderly sit")
			elif id=="horse":
				area._trigger_pose_button("Graze")
				area.advance_preview(.2,Vector2.ZERO,false,false)
				check(area.pose_clip=="Graze","Horse grazing")
			area.queue_free()
			await process_frame
			continue
		var rig=studio.enemy_model
		var native:=true
		for clip in rig.motions():
			for d in range(8):
				for f in [0,int(rig.motions()[clip])-1]:
					rig.render(clip,f,d)
					native=native and rig.native_pixels.get_data()==rig.sheet.get_region(rig.region).get_data() and rig.native_material.get_data()==rig.relief.get_region(rig.region).get_data() and rig.native_pixels.get_used_rect().has_area()
		check(native,"Exact native atlas cells and material for every clip and direction "+id)
		var area:=Area.new()
		area.configure_preview(rig,id,{})
		root.add_child(area)
		await process_frame
		area.set_physics_process(false)
		var start:Vector2=area.player
		area.advance_preview(.2,Vector2.RIGHT,false,false)
		var locomotion:="Fly" if id=="crow" else ("Run" if rig.motions().has("Run") else "Walk")
		check(area.pose_clip==locomotion and area.player.x>start.x,"Detached movement "+id)
		area.request_enemy_action(rig.action())
		area.advance_preview(.12,Vector2.ZERO,false,false)
		if id=="giant_toad":
			check(area.pose_clip=="Walk" and area.enemy_pending_action==rig.action(),"Detached toad lands before queued attack")
			for tick in 60:
				if area.pose_clip==rig.action():break
				area.advance_preview(1./60.,Vector2.ZERO,false,false)
		if Kind.passive(id):
			if id=="crow":
				# Releasing movement must land through the native flight
				# frames, not snap abruptly from airborne to idle. Neither
				# attack nor guard may interrupt its passive landing.
				var clean_flight:bool=area.pose_clip=="Fly" and area.enemy_action.is_empty()
				var landing_frames:Dictionary={}
				for tick in 60:
					if area.pose_clip=="Idle":break
					area.advance_preview(1./60.,Vector2.ZERO,true,true)
					clean_flight=clean_flight and area.pose_clip in ["Fly","Idle"] and area.enemy_action.is_empty() and not area.guard_held
					if area.pose_clip=="Fly" and area.pose_frame>=12:landing_frames[area.pose_frame]=true
				check(clean_flight and landing_frames.size()==4 and area.pose_clip=="Idle","Crow lands through all four native approach frames despite held attack and guard")
				var planted:Vector2=area.player
				area.advance_preview(.2,Vector2.ZERO,true,true)
				check(area.player==planted and area.enemy_action.is_empty() and not area.guard_held,"Crow remains planted and non-attacking after landing")
			check(area.pose_clip=="Idle" and not rig.motions().has("Attack") and not rig.motions().has("Strike") and not rig.motions().has("Guard") and rig.action()=="","Passive detached area remains non-attacking "+id)
		else:
			check(area.pose_clip==rig.action(),"Detached attack "+id)
		if rig.motions().has("Guard"):
			area.request_enemy_action("Idle")
			area.advance_preview(.2,Vector2.ZERO,true,false)
			check(area.pose_clip=="Guard","Detached guard "+id)
		area.queue_free()
		await process_frame
	studio._set_body_type("drake")
	var drake=studio.enemy_model
	drake.render("Idle",0,1)
	var mask:Image=drake.material_ids
	check(mask!=null and mask.get_size()==drake.sheet.get_size(),"Geometry masks registered")
	if mask!=null:
		# The newly fully tucked wings intentionally expose no membrane
		# texels during idle; the material palette must affect only the
		# correct pixels on the fully flared attack instead.
		for pose in [["Idle",0],["Strike",16]]:
			drake.look.palette=Rig.default_palette("drake")
			drake.render(pose[0],pose[1],1)
			var before:Image=drake.native_pixels.duplicate()
			var spec:PackedByteArray=drake.native_material.get_data()
			var changed:Dictionary={}
			var separate:=true
			for key in ["Scales","Horns and talons","Wing membranes"]:
				drake.look.palette=Rig.default_palette("drake")
				drake.look.palette[key]="da374a"
				drake.render(pose[0],pose[1],1)
				var n:=0
				for y in before.get_height():
					for x in before.get_width():
						var p:=Vector2i(x,y)
						var a:=before.get_pixelv(p)
						var b:Color=drake.native_pixels.get_pixelv(p)
						separate=separate and a.a==b.a
						if a!=b:
							n+=1
							separate=separate and drake._group_at(a,drake.region.position+p)==key
				changed[key]=n
				separate=separate and drake.native_material.get_data()==spec
			check(separate and changed["Scales"]>0 and changed["Horns and talons"]>0 and (changed["Wing membranes"]==0 if pose[0]=="Idle" else changed["Wing membranes"]>0),"Distinct geometry ID edits preserve all other pixels and relief, "+pose[0])
		studio.palette_pickers["Scales"].color_changed.emit(Color("cf402e"))
		studio.palette_pickers["Wing membranes"].color_changed.emit(Color("324cbb"))
		studio.palette_name.text="Regression palette"
		for button in studio.enemy_palette.find_children("*","Button",true,false):
			if button.text=="Save palette":button.pressed.emit();break
		check(Rig.presets("drake").has("Regression palette") and not Rig.presets("cantor").has("Regression palette"),"Named palette persisted per entity")
		studio._load_palette(0)
		studio._load_palette(studio.palette_names.find("Regression palette")+1)
		check(drake.look.palette.Scales=="cf402e" and drake.look.palette["Wing membranes"]=="324cbb","Named palette reload")
		await capture("entity-studio-drake.png")
		var area:=Area.new()
		area.configure_preview(drake,"drake",{})
		root.add_child(area)
		await process_frame
		area.set_physics_process(false)
		area.request_enemy_action("Strike")
		area.advance_preview(.4,Vector2.ZERO,false,false)
		await capture("entity-studio-drake-test.png")
		area.queue_free()
		await process_frame
	studio._set_body_type("small_demon")
	check(studio.palette_pickers.is_empty(),"No shadow demon palette")
	studio._set_body_type("cynocephalus")
	studio.motion_picker.select(studio.motion_values.find("Idle"));studio.motion_picker.item_selected.emit(studio.motion_values.find("Idle"))
	studio.direction.select(1);studio.direction.item_selected.emit(1);studio.clock=0.;studio.playing=false;studio._process(0.)
	await capture("entity-studio-cynocephalus.png")
	# The real Entity picker has one row per species; exact authored coats
	# are still selected inside the species, and each variant retains edits.
	var grouped:=true
	for family in Rig.COLOR_VARIANTS:
		var variants:Dictionary=Rig.COLOR_VARIANTS[family]
		var family_index:int=studio.entity_values.find(family)
		grouped=grouped and family_index>=0 and studio.entity_values.count(family)==1
		for id in variants:
			if id!=family:grouped=grouped and not studio.entity_values.has(id)
		studio.body_picker.select(family_index)
		studio.body_picker.item_selected.emit(family_index)
		grouped=grouped and studio.variant_row.visible and studio.variant_values==variants.keys()
		for id in variants:
			var variant_index:int=studio.variant_values.find(id)
			studio.variant_picker.select(variant_index);studio.variant_picker.item_selected.emit(variant_index)
			grouped=grouped and studio.enemy_model.look.entity==id and studio.body_picker.selected==family_index and studio.variant_picker.get_item_text(variant_index)==variants[id]
			studio.enemy_model.render("Idle",0,2)
			grouped=grouped and studio.enemy_model.native_pixels.get_data()==studio.enemy_model.sheet.get_region(studio.enemy_model.region).get_data()
		studio.motion_picker.select(studio.motion_values.find("Idle"));studio.motion_picker.item_selected.emit(studio.motion_values.find("Idle"))
		studio.direction.select(1);studio.direction.item_selected.emit(1);studio.clock=0.;studio._process(0.)
		await capture("entity-studio-group-"+family+".png")
	check(grouped,"Single Entity entry per colour family, exact built-in variant selector and production art")
	studio._set_body_type("wolf_black")
	var black_key:String=Rig.default_palette("wolf_black").keys()[0]
	studio.palette_pickers[black_key].color_changed.emit(Color("6e352f"))
	studio.palette_name.text="Regression wolf coat"
	for button in studio.enemy_palette.find_children("*","Button",true,false):
		if button.text=="Save palette":button.pressed.emit();break
	check(Rig.presets("wolf_black").has("Regression wolf coat"),"Custom palette still saves against exact authored coat")
	studio.variant_picker.item_selected.emit(studio.variant_values.find("wolf_white"))
	check(studio.enemy_model.look.palette==Rig.default_palette("wolf_white"),"Switching coat restores matching original colors without cross-contamination")
	studio.variant_picker.item_selected.emit(studio.variant_values.find("wolf_black"))
	check(studio.enemy_model.look.palette[black_key]=="6e352f","Switching back restores custom edits")
	studio._load_palette(0)
	studio._load_palette(studio.palette_names.find("Regression wolf coat")+1)
	check(studio.enemy_model.look.palette[black_key]=="6e352f","Existing per-variant saved palette remains independently reloadable")
	studio._set_body_type("drake")
	check(not studio.variant_row.visible,"Single-appearance species has no redundant selector")
	studio.body_picker.item_selected.emit(studio.entity_values.find("wolf"))
	check(studio.body_type=="wolf_black" and studio.enemy_model.look.palette[black_key]=="6e352f","Entity navigation retains exact selected coat and palette")
	studio.queue_free()
	await process_frame
	# Verify the real Flow -> Studio -> Test signal bridge, not just a
	# standalone Sandbox instance.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.tuning.open_studio()
	await process_frame
	var editor=flow.tuning.studio
	editor.body_picker.item_selected.emit(editor.entity_values.find("wolf"))
	editor.variant_picker.item_selected.emit(editor.variant_values.find("wolf_brown"))
	editor.playing=false
	editor.motion_picker.select(editor.motion_values.find("Idle"));editor.motion_picker.item_selected.emit(editor.motion_values.find("Idle"))
	editor.direction.select(1);editor.direction.item_selected.emit(1);editor.clock=0.;editor._process(0.)
	var appearance:Dictionary=editor.enemy_model.look.duplicate(true)
	await capture("entity-studio-wolf-brown.png")
	editor.test_requested.emit()
	await process_frame
	var detached=flow.tuning.studio_test
	detached.set_physics_process(false)
	check(detached.preview_model.look==appearance and detached.preview_model!=editor.enemy_model,"Actual Test copies exact selected variant and independent look")
	var start:Vector2=detached.player
	detached.advance_preview(.2,Vector2.RIGHT,false,false)
	check(detached.player.x>start.x and detached.pose_clip=="Walk","Actual selected coat walks in detached Test")
	detached.request_enemy_action(detached.preview_model.action())
	detached.advance_preview(.2,Vector2.ZERO,false,false)
	check(detached.pose_clip==detached.preview_model.action() and detached.preview_model.look.entity=="wolf_brown","Actual selected coat attacks correctly")
	detached.queue_redraw()
	await capture("entity-studio-wolf-brown-test.png")
	flow.tuning.close_studio_test()
	await process_frame
	check(editor.enemy_model.look==appearance and editor.variant_picker.selected==editor.variant_values.find("wolf_brown"),"Returning from Test retains selected variant and palette")
	print("Entity Studio audit ",checks," checks, ",failures," failures")
	quit(failures)
