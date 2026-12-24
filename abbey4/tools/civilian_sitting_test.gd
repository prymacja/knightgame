extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Elder=preload("res://elderly_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Party=preload("res://surface_party.gd")
var checks:=0
var failures:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func registered(r)->bool:
	var box:Rect2i=r.pixels.get_used_rect().merge(r.relief.get_used_rect())
	if box.size.x>30 or box.size.y>32 or box.end.y>r.ANCHOR.y+7:return false
	var covered:Dictionary={}
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var p:=Vector2i(x,y)
			var a:float=r.pixels.get_pixelv(p).a
			if a!=r.relief.get_pixelv(p).a or (a!=0. and a!=1.):return false
			if a>0.:covered[p]=true
	if covered.is_empty():return false
	var todo:Array=[covered.keys()[0]]
	covered.erase(todo[0])
	while not todo.is_empty():
		var p:Vector2i=todo.pop_back()
		for dy in range(-1,2):
			for dx in range(-1,2):
				var q:=p+Vector2i(dx,dy)
				if not covered.has(q):continue
				covered.erase(q)
				todo.append(q)
	return covered.is_empty()
func skin_at(r,p:Vector2,material:Color)->bool:
	var m:Color=r.relief.get_pixelv(r.ANCHOR+Vector2i(p.round()))
	return m.a>.9 and absf(m.g-material.g)<.006 and absf(m.r-material.r)<.006
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Studio: "+name)
func run()->void:
	var f:=Female.new()
	var e:=Elder.new()
	var sheet:=Image.create_empty(8*40,6*37,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("252820"))
	var valid:=true
	var folded:=true
	var min_drop:=100
	var distinct:=[{},{}]
	var no_cane:=true
	for heading in range(8):
		for i in [0,1,2,3,4,5]:
			var model=f if i<3 else e
			if i<3:
				f.look.garment="medieval_dress" if i<2 else "nun_habit_black"
				f.look.apron=i>0
				f.look.hood="hood_up" if i==2 else ""
				f.look.veil=i==2
				f.look.hairstyle="waist_braided" if i==1 else "shoulder"
			else:
				e.look.hairstyle=["thinning","waist_braided","short"][i-3]
			model.render("Idle",0,heading)
			var standing:Rect2i=model.pixels.get_used_rect()
			model.render("Sit",0,heading)
			if not registered(model):
				print("Disconnected or unregistered silhouette: row ",i," heading ",heading)
				valid=false
			min_drop=mini(min_drop,model.pixels.get_used_rect().position.y-standing.position.y)
			if i==0:distinct[0][hash(model.pixels.get_data())]=true
			if i==3:distinct[1][hash(model.pixels.get_data())]=true
			if i<3:
				folded=folded and f.j.seated and f.j.clip=="Sit"
				if heading in [0,1,2,3,4]:folded=folded and skin_at(f,Vector2(f.j.palms),Female.SKIN_MAT)
			else:
				if heading in [0,1,2,3,4]:folded=folded and skin_at(e,Vector2(e.joints.lap),Elder.FLESH)
				no_cane=no_cane and not e.joints.cane_planted
				var area:Rect2i=model.relief.get_used_rect()
				for y in range(area.position.y,area.end.y):
					for x in range(area.position.x,area.end.x):
						var mat:Color=model.relief.get_pixel(x,y)
						if mat.a>.9 and absf(mat.g-Elder.CANE_MAT.g)<.006 and absf(mat.r-Elder.CANE_MAT.r)<.006:no_cane=false
			sheet.blit_rect_mask(model.pixels,model.pixels,Rect2i(model.ANCHOR-Vector2i(20,31),Vector2i(40,37)),Vector2i(heading*40,i*37))
	check(valid,"All 48 seated garment/hair/heading variants have connected native silhouettes and exact material support")
	check(min_drop>=6,"Folded heel-sit reduces stature by at least six native texels, measured minimum %d, unscaled"%min_drop)
	check(distinct[0].size()==8 and distinct[1].size()==8,"Women and elders each turn through all eight distinct seated headings")
	check(folded,"Both seated civilian rigs have skin-colored folded hands on the lap in front/profile views")
	check(no_cane,"Elder's cane is visually stowed while resting, never a floating held prop")
	sheet.resize(sheet.get_width()*4,sheet.get_height()*4,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(OS.get_temp_dir().path_join("civilian-sitting-sheet.png"))==OK,"Save finished seated comparison sheet")
	var painter:=Party.new()
	for data in [{"body":"female","look":f.look},{"body":"elder","look":e.look}]:
		var sitting:=painter.pixels_for(data,"Sit",0,2,true)
		var standing:=painter.pixels_for(data,"Idle",0,2,true)
		check(sitting.used.position.y>standing.used.position.y and sitting.anchor==standing.anchor,"Surface party renders actual seated "+data.body+" without moving pivot")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	for body in ["female","elderly"]:
		studio._set_body_type(body)
		studio.playing=false
		studio.motion_picker.select(studio.motion_values.find("Sit"))
		studio.motion_picker.item_selected.emit(studio.motion_values.find("Sit"))
		studio.heading=2
		studio.direction.select(2)
		studio.clock=0.
		studio._process(0.)
		check(studio.clip=="Sit" and studio.active_preview_model().last[0]=="Sit","Actual Studio selects seated "+body)
		await capture("civilian-sit-"+body+".png")
		if body=="female":
			studio.layer_selectors["female_head"].select_layer("hood","hood_up")
			studio.heading=1
			studio.direction.select(1)
			studio._process(0.)
			await capture("civilian-sit-cowl-se.png")
	print("Civilian sitting audit ",checks," checks, ",failures," failures")
	studio.queue_free()
	await process_frame
	quit(failures)