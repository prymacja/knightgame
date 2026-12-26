extends SceneTree
const Art=preload("res://angel_art.gd")
const Rig=preload("res://wardrobe.gd")
const Store=preload("res://expedition/run_store.gd")
class BodyOnly extends "res://wardrobe.gd":
	func draw_angel_wings(_front:bool)->void:pass

var checks:=0
var failures:=0
var out:=OS.get_environment("ANGEL_PROTECT_CAPTURE_DIR") if OS.has_environment("ANGEL_PROTECT_CAPTURE_DIR") else OS.get_temp_dir().path_join("angel-protect-audit")
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await frames();await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
func blank()->Image:return Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
func paired(a:Image,b:Image)->bool:
	if a.get_used_rect()!=b.get_used_rect():return false
	var rect:=a.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if a.get_pixel(x,y).a!=b.get_pixel(x,y).a:return false
	return true

func native_audit()->void:
	var tips:=Art.protect_point(Vector3(27.4,8.5,4.2))
	var shoulder:=Art.protect_point(Vector3(1.6,-2.4,0.))
	var elbow:=Art.protect_point(Vector3(14.5,1.0,6.))
	check(shoulder.distance_to(Vector3(1.65,-2.4,0.))<.2 and elbow.x>20. and tips.x<1.5 and tips.y>30.,"Model roots attached, wide lateral elbow, almost touching forward tips")
	var rig:=Rig.new()
	rig.look.merge({"angel":true,"tunic":true,"cloth":Color("d4c8ae"),"head":"","chest":"","right_arm":"","left_arm":"","hair_color":Color(Art.HAIR_SWATCHES[0])},true)
	var body:=BodyOnly.new()
	var sheet:=Image.create_empty(8*88,4*84,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("38362b"))
	for outfit in range(2):
		if outfit==1:rig.look.merge({"cape":"cloak_down","chest":"chestplate","head":"helmet","right_arm":"sword","left_arm":"shield"},true)
		body.look=rig.look.duplicate(true)
		for heading in range(8):
			rig.render("Idle",0,heading)
			var old:=rig.pixels.get_data()
			var oldmat:PackedByteArray=rig.relief.get_data()
			rig.render("Protect",0,heading);body.render("Protect",0,heading)
			var fore:=rig.j.fore as Vector2
			var back:=blank();var back_mat:=blank();var front:=blank();var front_mat:=blank()
			Art.paint_protect_pair(back,back_mat,Rig.ANCHOR,rig.angel_root(),fore,false,rig.mirror)
			Art.paint_protect_pair(front,front_mat,Rig.ANCHOR,rig.angel_root(),fore,true,rig.mirror)
			check(paired(rig.pixels,rig.relief) and paired(back,back_mat) and paired(front,front_mat),"All native pigment/material masks registered: %s/%s"%[outfit,heading])
			var visible_near:=0
			var occluded_far:=0
			var wrong_near:=0
			var combined:=blank()
			for y in range(rig.pixels.get_height()):
				for x in range(rig.pixels.get_width()):
					var f:=front.get_pixel(x,y)
					var b:=back.get_pixel(x,y)
					if f.a>0.:
						combined.set_pixel(x,y,f)
						if body.pixels.get_pixel(x,y).a>0.:
							visible_near+=1
							if rig.pixels.get_pixel(x,y)!=f:wrong_near+=1
					elif b.a>0.:
						combined.set_pixel(x,y,b)
						if body.pixels.get_pixel(x,y).a>0. and rig.pixels.get_pixel(x,y)==body.pixels.get_pixel(x,y):occluded_far+=1
			var box:=combined.get_used_rect()
			check(box.position.x>0 and box.position.y>0 and box.end.x<144 and box.end.y<=Rig.ANCHOR.y+2 and wrong_near==0 and visible_near>0 and occluded_far>0,"Wrap fits canvas; near/far occlusion: %s/%s (near %d far %d wrong %d)"%[outfit,heading,visible_near,occluded_far,wrong_near])
			for i in range(2):
				sheet.blend_rect(combined if i==0 else rig.pixels,Rect2i(Rig.ANCHOR-Vector2i(44,78),Vector2i(88,84)),Vector2i(heading*88,(outfit*2+i)*84))
			rig.render("Idle",0,heading)
			check(rig.pixels.get_data()==old and rig.relief.get_data()==oldmat,"Leaving Protect restores exact existing Idle: %s/%s"%[outfit,heading])
	sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
	sheet.save_png(out.path_join("native-protect-turnaround.png"))
	check(Art._protected.size()<=24,"Bounded native geometry cache")
func choose(picker:OptionButton,index:int)->void:
	picker.select(index)
	picker.item_selected.emit(index)
func button(node:Node,words:String)->Button:
	if node is Button and node.text==words and node.is_visible_in_tree():return node
	for child in node.get_children():
		var found:=button(child,words)
		if found!=null:return found
	return null
func click(c:Control)->void:
	if not is_instance_valid(c):return
	var at:Vector2=c.get_global_transform_with_canvas()*(c.size*.5)
	var m:=InputEventMouseMotion.new();m.position=at;m.global_position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func actual()->void:
	change_scene_to_file("res://game_flow.tscn");await frames()
	var flow=current_scene
	flow.open_destination("expedition");await frames()
	var demo=flow.active
	demo.store.directory="user://angel-protect-"+str(Time.get_ticks_usec());demo.seed_text="42";demo._start_run();await frames()
	var before:=Store.export_inventory(demo.inventory)
	demo.pause_stage();demo._open_settings(true)
	var tuning=flow.tuning
	tuning.open_studio();await frames()
	var studio=tuning.studio
	check(not studio.motion_values.has("Protect"),"Protect is Angel-only")
	choose(studio.body_picker,studio.entity_values.find("angel"));await frames()
	check(studio.motion_values.has("Protect") and studio.motion_picker.get_item_text(studio.motion_values.find("Protect"))=="Protect","Actual Angel motion selector exposes Protect")
	choose(studio.motion_picker,studio.motion_values.find("Protect"))
	studio.playing=false;studio.turning=false
	for heading in range(8):
		studio.heading=heading;studio.model.last=[];studio._process(0.)
		check(studio.model.angel_wing_phase==Art.PROTECT_PHASE and studio.model.j.clip=="Idle","Studio uses distinct protective wing geometry %d"%heading)
		if heading in [0,2,5,6]:await snap("studio-protect-"+str(heading))
	click(button(studio,"Test"));await frames()
	var area=tuning.studio_test
	if area==null:
		check(false,"Actual Test opens")
		return
	var protect:=button(area,"Protect")
	check(protect!=null,"Actual Test has Protect action")
	click(protect)
	for i in 120:area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.pose_clip=="Protect" and area.posed_rest=="Protect" and area.pose_frame==0,"Protect holds instead of returning to open or folded")
	await snap("test-protect")
	area.advance_preview(1./60.,Vector2.RIGHT,false,false)
	check(area.pose_clip!="Protect" and area.posed_rest.is_empty(),"Ordinary movement interrupts the cosmetic protect hold")
	check(Store.export_inventory(demo.inventory)==before,"Detached preview never mutates active inventory")
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	native_audit()
	await actual()
	print("Angel Protect audit: ",checks," checks, ",failures," failures")
	quit(failures)
