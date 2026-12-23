extends SceneTree

const Rig=preload("res://wardrobe.gd")
const TestArea=preload("res://sprite_test_area.gd")
const Cut=preload("res://blade.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void: run.call_deferred()
func run()->void:
	for weapon in ["halberd","battle_axe"]:
		for left in [false,true]:
			var rig=Rig.new()
			rig.look.right_arm="plain_wooden_shield" if left else weapon
			rig.look.left_arm=weapon if left else "plain_wooden_shield"
			var area=TestArea.new()
			area.configure_preview(rig,"male",{})
			root.add_child(area)
			area.set_physics_process(false)
			await process_frame
			check(area.active_weapon==weapon and area.preview_model!=rig and area.inventory==null,"%s %s detached active weapon"%[weapon,left])
			area._attack_press()
			area.advance_preview(1./60.,Vector2.ZERO,false,false)
			check(area.attack_cut!=Cut.THRUST and area.pose_clip in Cut.CLIPS,"Both new weapons slash on first click")
			area._attack_press()
			area.advance_preview(1./60.,Vector2.ZERO,false,false)
			check(area.attack_alternate and area.pose_clip==( "Jab" if weapon=="halberd" else "FallCut"),"Correct new special action")
			check(is_equal_approx(area.attack_duration,Cut.attack_duration(weapon,true)),"Preview matches live timing")
			for i in 180: area.advance_preview(1./60.,Vector2.ZERO,false,false)
			area.advance_preview(1./60.,Vector2.ZERO,true,false)
			check(area.pose_clip=="Guard","Shield remains independently usable")
			area.advance_preview(10.03,Vector2.ZERO,false,false)
			check(area.pose_clip=="AtEase","New weapon obtains native rest pose")
			area.advance_preview(.016,Vector2.RIGHT,false,false)
			check(area.pose_clip=="Walk","Input immediately cancels resting pose")
			check(rig.look.right_arm==("plain_wooden_shield" if left else weapon) and rig.look.left_arm==(weapon if left else "plain_wooden_shield"),"Original assembled model unchanged")
			area.queue_free()
			await process_frame
	var studio=preload("res://sprite_studio.gd").new()
	root.add_child(studio)
	await process_frame
	await process_frame
	studio.set_process(false)
	for button in studio.find_children("*","Button",true,false):
		if button.text=="Pause":
			button.pressed.emit()
			break
	var consistent:=true
	for weapon in ["sword","mace","spear","halberd","battle_axe"]:
		for left in [false,true]:
			for hand in ["right_arm","left_arm"]:
				var item:String=weapon if (hand=="left_arm")==left else "shield"
				var option:OptionButton=studio.options[hand]
				var index:int=studio.option_values[hand].find(item)
				option.select(index)
				option.item_selected.emit(index)
			for clip in ["Idle","AtEase"]:
				for heading in range(8):
					var motion_index:int=studio.motion_values.find(clip)
					studio.motion_picker.select(motion_index)
					studio.motion_picker.item_selected.emit(motion_index)
					studio.direction.select(heading)
					studio.direction.item_selected.emit(heading)
					studio._process(0.)
					var rendered:Image=studio.model.fine_pixels() if DisplayServer.get_name()=="headless" else studio.image.texture.get_image()
					var used:Rect2i=rendered.get_used_rect()
					var rect:=Rect2(Vector2(used.position)*studio.image.scale+studio.image.position,Vector2(used.size)*studio.image.scale)
					var visible:=Rect2(Vector2.ZERO,studio.preview_stage.size)
					consistent=consistent and used.has_area() and studio.image.scale==Vector2(2.,2.) and visible.encloses(rect)
					if not visible.encloses(rect):print("Clipped Studio artwork ",weapon," ",left," ",clip," ",heading," ",rect," vs ",visible)
					if DisplayServer.get_name()!="headless" and not left and heading==0 and clip=="Idle" and weapon in ["halberd","battle_axe"]:
						await process_frame
						await RenderingServer.frame_post_draw
						root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("studio-native-"+weapon+".png"))
	check(consistent,"All five weapons, both hands and eight resting headings fit one fixed native pitch")
	studio.queue_free()
	print("New weapon Studio audit: ",checks," checks, failures ",failures)
	quit(failures)
