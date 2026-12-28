extends SceneTree
const Art=preload("res://horse_art.gd")
const Rig=preload("res://horse_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const TestArea=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",label)
func paired(color:Image,material:Image)->bool:
	var a:=color.get_data();var b:=material.get_data()
	if a.size()!=b.size():return false
	for i in range(3,a.size(),4):
		if a[i]!=b[i]:return false
	return true
func connected(img:Image)->bool:
	var occupied:Dictionary={}
	var rect:=img.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if img.get_pixel(x,y).a>0.:occupied[Vector2i(x,y)]=true
	if occupied.is_empty():return false
	var first:Vector2i=occupied.keys()[0];occupied.erase(first)
	var todo:Array[Vector2i]=[first]
	while not todo.is_empty():
		var p:Vector2i=todo.pop_back()
		for y in range(-1,2):
			for x in range(-1,2):
				var q:=p+Vector2i(x,y)
				if occupied.erase(q):todo.append(q)
	return occupied.is_empty()
func run()->void:
	check(Art.fall_sheet==null and Art.fall_finish==null,"Horse death pages lazy-loaded only by Studio")
	var finish:Image=Art.fall_material().get_image()
	var source:Image=Art.fall_texture().get_image()
	check(source.get_size()==Vector2i(Art.CELL.x*8,Art.CELL.y*12) and paired(source,finish),"96 native color/material cells share registered coverage")
	for coat:String in Art.COATS:
		var rig:=Rig.new();rig.look.coat=coat
		var exact:=true;var varied:=true
		var standing:=Art.texture_for(coat,"horse_turn").get_image()
		for h in 8:
			var region:=Rect2i(h*Art.CELL.x,0,Art.CELL.x,Art.CELL.y)
			rig.render("Fall",0,h,0.)
			var initial:Image=rig.fine_pixels().duplicate()
			var accepted:=standing.get_region(region)
			var a:=initial.get_data();var b:=accepted.get_data()
			for i in range(0,a.size(),4):
				exact=exact and a[i+3]==b[i+3] and (a[i+3]==0 or (a[i]==b[i] and a[i+1]==b[i+1] and a[i+2]==b[i+2]))
			for f in Art.FALL_FRAMES:
				rig.render("Fall",f,h,0.)
				var pic:=rig.fine_pixels()
				region.position.y=f*Art.CELL.y
				exact=exact and pic.get_size()==Art.CELL and paired(pic,finish.get_region(region)) and connected(pic)
			varied=varied and initial.get_data()!=rig.fine_pixels().get_data()
		check(exact and varied,coat+" all eight native coat poses start standing exactly, collapse and stay connected")
	# Check separate physical gear maps, their final visible shadows and
	# registered material at every angle for each of the four layer sets.
	var case:=Rig.new()
	var options:=[{"caparison":"","armor":""},{"caparison":"horse_caparison","armor":""},{"caparison":"","armor":"horse_armor"},{"caparison":"heraldic_caparison","armor":"horse_armor"}]
	for gear:Dictionary in options:
		case.look.merge(gear,true)
		var valid:=true;var distinct:=true
		for h in 8:
			var axis:=Vector2.from_angle(h*TAU/8.)
			for f in Art.FALL_FRAMES:
				var state:=case.visual_pose(Art.fall_pose(axis,f,"brown"))
				var color:Image=state.texture.get_image().get_region(state.region)
				var material:Image=state.material.get_image().get_region(state.region)
				valid=valid and paired(color,material) and connected(color)
				if gear.caparison!="" or gear.armor!="":
					var naked:=source.get_region(Rect2i(h*Art.CELL.x,f*Art.CELL.y,Art.CELL.x,Art.CELL.y))
					distinct=distinct and naked.get_data()!=color.get_data()
					var shadow:Image=state.shadow_sheet.get_image().get_region(state.shadow_region)
					var shadow_data:=shadow.get_data();var ink:=color.get_data()
					for i in range(3,ink.size(),4):valid=valid and (ink[i]>0)==(shadow_data[i]>0)
		check(valid and distinct,"Native horse Fall gear has exact depth, material and shadow coverage: "+str(gear))
	var studio:=Studio.new();root.add_child(studio);await process_frame
	studio.set_process(false);studio._set_body_type("horse");studio.playing=false
	var index:int=studio.motion_values.find("Fall")
	check(index>=0,"Actual Horse Studio exposes Fall")
	if index>=0:
		studio.motion_picker.select(index);studio.motion_picker.item_selected.emit(index)
		studio.clock=11.;studio.heading=4;studio.horse_model.look.coat="grey";studio.horse_model.look.armor="horse_armor"
		studio._process(0.)
		check(studio.clip=="Fall" and studio.image.texture!=null,"Actual Studio paints final armored collapse")
		if DisplayServer.get_name()!="headless":
			await process_frame;await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("horse-fall-armored-studio.png"))
	var area:=TestArea.new();area.configure_preview(studio.horse_model,"horse",{});root.add_child(area);await process_frame
	area.set_physics_process(false)
	var at:Vector2=area.player
	check(area.test_return_buttons.any(func(b):return b.text=="Fall"),"Actual Horse Test exposes Fall action")
	area._trigger_pose_button("Fall")
	area.advance_preview(.7,Vector2.ZERO,false,false)
	check(area.pose_clip=="Fall" and area.pose_frame==5 and area.player==at,"Horse kneebuckle and side-collapse play through Test without sliding")
	area.advance_preview(1.0,Vector2.ZERO,false,false)
	check(area.pose_clip=="Fall" and area.pose_frame==11 and area.player==at,"Horse settles and holds last native frame")
	area._trigger_pose_button("Idle");area.advance_preview(.01,Vector2.ZERO,false,false)
	check(area.pose_clip=="Idle","Reset returns horse to ordinary pose without gameplay death")
	print("Horse native death art: ",checks," checks, ",failures," failures")
	quit(failures)
