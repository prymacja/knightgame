extends SceneTree
# Original lute icon, anatomically placed plectrum/fret grip, rear depth,
# complete 8-heading animation and actual native Studio/Test entry points.
const Rig=preload("res://wardrobe.gd")
const Lute=preload("res://lute_art.gd")
const Icons=preload("res://item_icons.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("knightgame-lute")
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",msg)
func matching(r)->bool:
	var rect:Rect2i=r.pixels.get_used_rect().merge(r.relief.get_used_rect())
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if r.pixels.get_pixel(x,y).a!=r.relief.get_pixel(x,y).a:return false
	return true
func connected(im:Image)->bool:
	var remaining:Dictionary={}
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x,y).a>.5:remaining[Vector2i(x,y)]=true
	if remaining.is_empty():return false
	var todo:Array=[remaining.keys()[0]]
	remaining.erase(todo[0])
	while not todo.is_empty():
		var p:Vector2i=todo.pop_back()
		for y in range(-1,2):
			for x in range(-1,2):
				var q:=p+Vector2i(x,y)
				if remaining.has(q):remaining.erase(q);todo.append(q)
	return remaining.is_empty()
func mat_eq(a:Color,b:Color)->bool:return a.a>.5 and absf(a.r-b.r)<.004 and absf(a.g-b.g)<.004 and absf(a.b-b.b)<.004
func count_surface(r)->int:
	var total:=0
	var rect:Rect2i=r.relief.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var m:Color=r.relief.get_pixel(x,y)
			if mat_eq(m,Lute.WOOD_MAT) or mat_eq(m,Lute.STRING_MAT):total+=1
	return total
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"Actual visible "+name)
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	var icons:=Icons.new()
	var icon:=icons.icon("lute")
	var im:=icon.get_image();var rect:=im.get_used_rect()
	check(icon==icons.icon("lute") and im.get_size()==Vector2i(32,32) and rect.position.x>0 and rect.position.y>0 and rect.end.x<32 and rect.end.y<32 and connected(im),"Native cached padded single lute EQ icon")
	im.resize(128,128,Image.INTERPOLATE_NEAREST);im.save_png(out.path_join("lute-icon.png"))
	var r:=Rig.new()
	r.look.merge({"tunic":true,"cloth":Color("575e41"),"head":"","chest":"","right_arm":"sword","left_arm":"shield","beard":false},true)
	var sheet:=Image.create_empty(8*54,16*50,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("242620"))
	for clip in Lute.CLIPS:
		var frame_hash:Dictionary={}
		var front_count:=0;var rear_count:=0
		for heading in 8:
			var grip_hash:Dictionary={}
			for frame in 8:
				r.render(clip,frame,heading,float(frame)/Lute.FPS)
				var p:Dictionary=r.j.lute
				var raw:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
				var mat:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
				Lute.paint(raw,mat,Rig.ANCHOR,p)
				var joint_ok:bool=r.j.rest_arms[1].wrist==p.right_hand and r.j.rest_arms[-1].wrist==p.left_hand
				var hand_near:=Vector2(p.right_hand).distance_to(p.center)<4. and Vector2(p.left_hand).distance_to(p.center)<9.
				check(matching(r) and connected(raw) and joint_ok and hand_near and r.primary=="" and r.secondary=="" and r.wicks.is_empty() and not r.j.cut,"Native paired art, both playing wrists, no combat/light "+clip+str(heading)+str(frame))
				var visible:=count_surface(r)
				if heading==2 and frame==0:front_count=visible
				if heading==6 and frame==0:rear_count=visible
				grip_hash[Vector2(p.right_hand).round()]=true
				frame_hash[hash(r.pixels.get_data())]=true
				var crop:=Rect2i(Rig.ANCHOR-Vector2i(27,42),Vector2i(54,50))
				sheet.blit_rect_mask(r.pixels,r.pixels,crop,Vector2i(heading*54,(frame+(8 if clip=="SitLute" else 0))*50))
			check(grip_hash.size()>=3,"Continuous right plucking hand "+clip+str(heading))
		check(frame_hash.size()>=24 and front_count>rear_count and front_count>=18,"Front face and rear occlusion plus animated turn "+clip)
	check(sheet.save_png(out.path_join("lute-native-sheet.png"))==OK,"Full native animation compilation 128 cells")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	check("Lute" in studio.motion_values and "SitLute" in studio.motion_values,"Actual male Studio exposes both playing animations")
	studio.layer_selectors.male_body.select_layer("garment","tunic")
	studio.layer_selectors.male_body.select_layer("chest","")
	studio.layer_selectors.male_head.select_layer("head","")
	studio.playing=false
	for clip in Lute.CLIPS:
		var selection:int=studio.motion_values.find(clip)
		studio.motion_picker.select(selection);studio.motion_picker.item_selected.emit(selection)
		studio.direction.select(2);studio.direction.item_selected.emit(2);studio.clock=3.;studio._process(0.)
		check(studio.model.j.clip==clip and count_surface(studio.model)>18,"Actual Studio native "+clip)
		await snap("studio-"+clip)
	var area:=Area.new()
	area.configure_preview(studio.model,"male",{})
	root.add_child(area);area.set_physics_process(false)
	for clip in Lute.CLIPS:
		area._trigger_pose_button(clip)
		for i in 12:area.advance_preview(.05,Vector2.ZERO,false,false)
		check(area.pose_clip==clip and area.pose_frame>0,"Actual detached Test-area loop "+clip)
		await snap("test-"+clip)
		# Deliberate moving input cancels the musical action.
		area.advance_preview(.05,Vector2.RIGHT,false,false)
		check(area.pose_clip=="Walk","Movement cancels playing "+clip)
	area.queue_free();studio.queue_free()
	await process_frame
	print("Lute art: ",checks," checks, ",failures," failures")
	quit(failures)
