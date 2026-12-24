extends SceneTree
const Studio=preload("res://sprite_studio.gd")
const Rig=preload("res://enemy_studio_rig.gd")
const Area=preload("res://sprite_test_area.gd")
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
	for id in ["male","female","elderly","horse","cynocephalus","bandit"]+Rig.ids():
		var idx:int=studio.entity_values.find(id)
		check(idx>=0,"Entity available "+id)
		studio.body_picker.select(idx)
		studio.body_picker.item_selected.emit(idx)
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
		check(area.pose_clip=="Walk" and area.player.x>start.x,"Detached movement "+id)
		area.request_enemy_action(rig.action())
		area.advance_preview(.12,Vector2.ZERO,false,false)
		check(area.pose_clip==rig.action(),"Detached attack "+id)
		if rig.motions().has("Guard"):
			area.request_enemy_action("Idle")
			area.advance_preview(.2,Vector2.ZERO,true,false)
			check(area.pose_clip=="Guard","Detached guard "+id)
		if id=="skeleton":
			area.hide()
			studio.motion_picker.select(studio.motion_values.find("Guard"))
			studio.motion_picker.item_selected.emit(studio.motion_values.find("Guard"))
			studio.clock=3.
			studio.direction.select(1);studio.direction.item_selected.emit(1)
			studio.playing=false
			studio._process(0.)
			await capture("entity-studio-skeleton.png")
			area.show()
			area.facing=Vector2(1.,1.).normalized()
			area.aim_valid=false
			area.request_enemy_action("Idle")
			area.request_enemy_action("Fall")
			area.advance_preview(.75,Vector2.ZERO,false,false)
			check(area.pose_clip=="Fall" and area.enemy_down,"Skeleton collapses into bones")
			area.request_enemy_action("Reanimate")
			area.advance_preview(1.0,Vector2.ZERO,false,false)
			check(area.pose_clip=="Reanimate" and area.pose_frame>0 and not area.enemy_down,"Skeleton reassembles from bones")
			await capture("entity-studio-skeleton-reanimate.png")
			area.advance_preview(.8,Vector2.ZERO,false,false)
			area.advance_preview(.1,Vector2.ZERO,false,false)
			check(area.pose_clip=="Idle","Skeleton returns to idle after reanimation")
			area.request_enemy_action("Strike")
			area.advance_preview(.62,Vector2.ZERO,false,false)
			await capture("entity-studio-skeleton-strike.png")
			var palette_before:Image
			var selective:=true
			for key in ["Bone","Wood","Steel"]:
				rig.look.palette=Rig.default_palette(id)
				rig.render("Idle",0,1)
				palette_before=rig.native_pixels.duplicate()
				rig.look.palette[key]="a53398"
				rig.render("Idle",0,1)
				var changed:=0
				for y in palette_before.get_height():
					for x in palette_before.get_width():
						var p:=Vector2i(x,y)
						var c:=palette_before.get_pixelv(p)
						var b:Color=rig.native_pixels.get_pixelv(p)
						selective=selective and c.a==b.a
						if c!=b:
							changed+=1
							selective=selective and rig._group_at(c,rig.region.position+p)==key
				selective=selective and changed>0
			check(selective,"Skeleton independent bone, wood and steel recolors")
		area.queue_free()
		await process_frame
	studio._set_body_type("drake")
	var drake=studio.enemy_model
	drake.render("Idle",0,1)
	var before:Image=drake.native_pixels.duplicate()
	var spec:PackedByteArray=drake.native_material.get_data()
	var mask:Image=drake.material_ids
	check(mask!=null and mask.get_size()==drake.sheet.get_size(),"Geometry masks registered")
	if mask!=null:
		var changed:Dictionary={}
		var separate:=true
		for key in ["Scales","Horns and talons","Wing membranes"]:
			drake.look.palette=Rig.default_palette("drake")
			drake.look.palette[key]="da374a"
			drake.render("Idle",0,1)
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
		check(separate and changed.values().all(func(n):return n>0),"Distinct geometry ID edits preserve all other pixels and relief")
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
	studio.queue_free()
	await process_frame
	print("Entity Studio audit ",checks," checks, ",failures," failures")
	quit(failures)
