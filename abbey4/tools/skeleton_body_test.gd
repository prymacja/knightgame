extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",what)
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,name)
func coverage(model:Rig)->bool:
	var p:=model.pixels.get_used_rect()
	if not p.has_area() or p.position.x<1 or p.position.y<1 or p.end.x>=model.pixels.get_width() or p.end.y>=model.pixels.get_height():return false
	for y in range(p.position.y,p.end.y):
		for x in range(p.position.x,p.end.x):
			if model.pixels.get_pixel(x,y).a!=model.relief.get_pixel(x,y).a:return false
	return true

func run()->void:
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.tuning.open_studio()
	await process_frame
	var studio=flow.tuning.studio
	var human:Dictionary=studio.model.look.duplicate(true)
	var index:int=studio.entity_values.find("skeleton")
	check(index>=0 and studio.entity_values.count("skeleton")==1,"One modular Skeleton Warrior body selector")
	studio.body_picker.select(index);studio.body_picker.item_selected.emit(index)
	check(studio.model.skeletal() and not studio.is_enemy_sheet() and not studio.enemy_palette.visible and not studio.male_figure.visible,"No enemy palette or human flesh/hair controls")
	check(studio.layer_selectors["male_head"].visible and studio.male_clothes.visible,"All actual independent equipment controls")
	var model:Rig=studio.model
	var bare:=model.look.duplicate(true)
	var sheet:=Image.create_empty(8*56,6*56,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("24231e"))
	var valid:=true
	var distinct:={}
	for h in 8:
		for clip in ["Idle","Walk"]:
			for frame in Rig.CLIPS[clip]:
				model.render(clip,frame,h)
				valid=valid and coverage(model)
				if frame==0 and clip=="Idle":distinct[hash(model.pixels.get_data())]=true
				if frame==0:
					sheet.blit_rect(model.pixels,Rect2i(Rig.ANCHOR-Vector2i(28,48),Vector2i(56,56)),Vector2i(h*56,int(clip=="Walk")*56))
	check(valid and distinct.size()==8,"All 96 native bare idle/walk frames matched to relief and distinct directional skulls")
	studio.motion_picker.select(studio.motion_values.find("Idle"));studio.motion_picker.item_selected.emit(studio.motion_values.find("Idle"))
	studio.direction.select(2);studio.direction.item_selected.emit(2);studio.playing=false;studio._process(0.)
	await capture("skeleton-body-bare-studio.png")
	model.look.right_arm="sword";model.look.left_arm="round_wooden_shield"
	studio._refresh_wardrobe_controls()
	var gear_bare:=model.look.duplicate(true)
	var armed_ok:=true
	for h in 8:
		for clip in ["Idle","Guard","Across","Jab"]:
			model.render(clip,0 if clip=="Idle" else 4,h)
			armed_ok=armed_ok and coverage(model)
			if clip=="Idle" or clip=="Across":
				sheet.blit_rect(model.pixels,Rect2i(Rig.ANCHOR-Vector2i(28,48),Vector2i(56,56)),Vector2i(h*56,(2+int(clip=="Across"))*56))
	check(armed_ok,"Bare skeleton uses equipped sword and shield across all motion directions")
	studio._process(0.)
	await capture("skeleton-body-armed-studio.png")
	var reanimate_ok:=true
	for h in 8:
		model.render("Idle",0,h)
		var upright:=model.pixels.get_data()
		model.render("Reanimate",0,h)
		var pile:=model.pixels.get_used_rect()
		reanimate_ok=reanimate_ok and coverage(model) and pile.size.y<28
		sheet.blit_rect(model.pixels,Rect2i(Rig.ANCHOR-Vector2i(28,48),Vector2i(56,56)),Vector2i(h*56,4*56))
		model.render("Reanimate",13,h)
		reanimate_ok=reanimate_ok and model.pixels.get_data()==upright
	check(reanimate_ok,"Eight grounded bone and selected-equipment heaps assemble into exact modular idle")
	# Equip actual layer and hand choices instead of loading the enemy's baked sword.
	model.look.merge({"tunic":true,"chest":"chestplate","padding_layer":"gambeson","mail_layer":"mail","head":"nasal","surcoat":true,"right_arm":"halberd","left_arm":"buckler"},true)
	studio._refresh_wardrobe_controls()
	var full:=model.look.duplicate(true)
	var armor_ok:=true
	for h in 8:
		for clip in ["Idle","Walk","Guard","Across","Jab"]:
			model.render(clip,0,h)
			armor_ok=armor_ok and coverage(model)
		model.render("Idle",0,h)
		sheet.blit_rect(model.pixels,Rect2i(Rig.ANCHOR-Vector2i(28,48),Vector2i(56,56)),Vector2i(h*56,5*56))
	check(armor_ok,"Full outfit follows same joint and native material pipeline")
	sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(OS.get_temp_dir().path_join("skeleton-body-directional.png"))==OK,"Actual modular directional contact sheet")
	studio.direction.select(1);studio.direction.item_selected.emit(1);studio._process(0.)
	await capture("skeleton-body-armour-studio.png")
	model.look=gear_bare.duplicate(true)
	studio.test_requested.emit()
	await process_frame
	var area=flow.tuning.studio_test
	area.set_physics_process(false)
	var before:Vector2=area.player
	area.advance_preview(.2,Vector2.RIGHT,false,false)
	check(area.preview_model!=model and area.preview_model.skeletal() and not area.enemy_preview and area.pose_clip=="Walk" and area.player.x>before.x,"Detached real Test uses modular skeleton locomotion")
	area._attack_press()
	area.advance_preview(.15,Vector2.ZERO,false,false)
	check(area.pose_clip in ["Across","Reverse","Rise","RiseReverse","FallCut","FallReverse","Jab"],"Selected sword attacks in Test")
	area.attack_left=0.;area.attack_hold=0.
	area.advance_preview(.2,Vector2.ZERO,true,false)
	check(area.pose_clip=="Guard","Selected shield blocks in Test")
	await capture("skeleton-body-guard-test.png")
	area._trigger_pose_button("Fall")
	area.advance_preview(.8,Vector2.ZERO,false,false)
	check(area.pose_clip=="Fall" and area.pose_frame==7,"Collapse to equipped bone heap")
	await capture("skeleton-body-pile-test.png")
	area._trigger_pose_button("Reanimate")
	area.advance_preview(.7,Vector2.ZERO,false,false)
	check(area.pose_clip=="Reanimate" and area.pose_frame==7,"Reanimate retained in Test")
	await capture("skeleton-body-assembly-test.png")
	area.advance_preview(.7,Vector2.ZERO,false,false)
	area.advance_preview(.1,Vector2.ZERO,false,false)
	check(area.pose_clip=="Idle","Reanimation restores idle")
	area.return_to_studio.emit()
	await process_frame
	model.look=full.duplicate(true)
	studio._set_body_type("male")
	check(not studio.model.skeletal() and studio.model.look.skin==human.skin,"Human appearance unmodified")
	studio._set_body_type("skeleton")
	check(studio.model.skeletal() and studio.model.look.right_arm=="halberd" and studio.model.look.head=="nasal","Selected skeleton gear persists independently")
	flow.tuning.close_studio()
	await process_frame
	print("Skeleton modular body audit ",checks," checks, ",failures," failures")
	quit(failures)
