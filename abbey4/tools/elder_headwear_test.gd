extends SceneTree
# Elder headwear uses the actual native model underneath the Studio and
# detached Test. Validate every current style and compatible stack in
# all headings, Idle/Walk/Sit frames, dye changes and exact material alpha.
const Elder=preload("res://elderly_studio_rig.gd")
const Art=preload("res://elder_headwear_art.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const CASES=[
	{},
	{"hood":"cap"},{"hood":"hood_up"},{"hood":"hood_down"},
	{"coif_layer":"coif"},{"head":"helmet"},{"head":"nasal"},{"head":"reinforced_helm"},{"head":"mitre"},{"head":"beekeeper_hat"},
	{"hood":"hood_up","head":"beekeeper_hat"},{"hood":"hood_down","head":"beekeeper_hat"},
	{"hood":"hood_up","coif_layer":"coif","head":"helmet"},{"veil":true},{"hood":"hood_up","veil":true},
	{"headwear":"hennin"},{"headwear":"embroidered_cap"}
]
const HAT_KEYS=["hood","coif_layer","head","headwear","veil"]
var checks:=0
var failures:=0
var out:=""
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24:push_error(msg)
func _initialize()->void:
	run.call_deferred()
func aligned(r:Elder)->bool:
	var rect:=r.pixels.get_used_rect()
	if rect.position.x<1 or rect.position.y<1 or rect.end.x>=144 or rect.end.y>=162:return false
	if rect!=r.relief.get_used_rect():return false
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var a:=r.pixels.get_pixel(x,y).a
			var b:=r.relief.get_pixel(x,y).a
			if a!=b or (a!=0. and a!=1.):return false
	return true
func native()->void:
	var r:=Elder.new()
	var default_look:=r.look.duplicate(true)
	var sheet:=Image.create_empty(8*44,CASES.size()*50,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("21231f"))
	var compare:Dictionary={}
	for h in range(8):
		var hashes:Dictionary={}
		for i in CASES.size():
			r.look=default_look.duplicate(true)
			r.look.merge(CASES[i],true)
			for pose in [["Idle",0],["Idle",2],["Walk",1],["Walk",6],["Sit",0]]:
				r.render(pose[0],pose[1],h)
				if i==0:compare[[h,pose[0],pose[1]]]=r.joints.duplicate(true)
				check(aligned(r) and r.joints==compare[[h,pose[0],pose[1]]],"Native registered, unchanged body/cane joints, style %d direction %d %s %d"%[i,h,pose[0],pose[1]])
				if pose==["Idle",0]:
					hashes[i]=hash(r.pixels.get_data())
					var rect:=Rect2i(Elder.ANCHOR-Vector2i(22,42),Vector2i(44,50))
					sheet.blit_rect_mask(r.pixels,r.pixels,rect,Vector2i(h*44,i*50))
					if Art.covers_hair(r.look):
						var old_hash:int=hashes[i]
						var previous:String=r.look.hairstyle
						r.look.hairstyle="waist_braided"
						r.render("Idle",0,h)
						check(hash(r.pixels.get_data())==old_hash,"Hair fully concealed by %d, heading %d"%[i,h])
						r.look.hairstyle=previous
		if h in [0,2,4,6]:
			# Reinforced bucket uses the existing bucket silhouette.
			for i in range(1,CASES.size()):
				check(hashes[i]!=hashes[0],"Distinct visible headwear style %d direction %d"%[i,h])
	for key in ["hood_color","veil_color","headwear_color"]:
		r.look=default_look.duplicate(true)
		r.look.merge({"hood":"hood_up"} if key=="hood_color" else {"veil":true} if key=="veil_color" else {"headwear":"hennin"},true)
		var unique:Dictionary={}
		for swatch in Elder.CLOTH_SWATCHES:
			r.look[key]=Color(swatch)
			r.render("Idle",0,2)
			unique[hash(r.pixels.get_data())]=true
		check(unique.size()==8,"All eight natural dye choices affect "+key)
	var fine_differs:=true
	for h in 8:
		r.look=default_look.duplicate(true)
		r.look.head="helmet"
		r.render("Idle",0,h)
		var ordinary:=r.pixels.duplicate()
		r.look.head="reinforced_helm"
		r.render("Idle",0,h)
		var gilt:=false
		var rect:=r.relief.get_used_rect()
		for y in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				gilt=gilt or Art.FineArmor.is_inlay(r.relief.get_pixel(x,y))
		fine_differs=fine_differs and gilt and ordinary.get_used_rect()==r.pixels.get_used_rect() and ordinary.get_data()!=r.pixels.get_data() and aligned(r)
	check(fine_differs,"Fine Helmet retains standard helmet coverage and visibly gilds each Elder heading")
	if not out.is_empty():
		sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
		check(sheet.save_png(out.path_join("elder-headwear-poses.png"))==OK,"Actual native rig contact sheet")
func apply(head:Control,choice:Dictionary)->void:
	for key in HAT_KEYS:head.select_layer(key,false if key=="veil" else "")
	for key in choice:head.select_layer(key,choice[key])
func snap(name:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name))==OK,"Actual renderer "+name)
func run()->void:
	if "--preview" in OS.get_cmdline_user_args():
		out=OS.get_temp_dir().path_join("knightgame-elder-headwear")
		DirAccess.make_dir_recursive_absolute(out)
	native()
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("elderly")
	studio.playing=false
	var head:Control=studio.layer_selectors["elderly_head"]
	check(head.visible and head.values_for("hood")==Art.BASES and head.values_for("head")==Art.OUTER and head.values_for("headwear")==Art.CROWNS and head.values_for("veil")==[false,true] and head.values_for("coif_layer")==["","coif"],"Actual Elder Head dropdown exposes all adult choices")
	head.select_layer("hood","hood_up")
	head.select_layer("head","beekeeper_hat")
	check(studio.elderly_model.look.hood=="hood_up" and studio.elderly_model.look.head=="beekeeper_hat","Cowl and woven mask stack")
	head.select_layer("headwear","hennin")
	check(studio.elderly_model.look.head=="" and studio.elderly_model.look.hood=="" and studio.elderly_model.look.headwear=="hennin","Crown clears conflicting layers")
	head.select_layer("veil",true)
	check(studio.elderly_model.look.headwear=="" and studio.elderly_model.look.veil,"Veil replaces crown")
	head.select_layer("hood","hood_up")
	check(studio.elderly_model.look.veil and studio.elderly_model.look.hood=="hood_up","Veil can cover raised cowl")
	head.select_layer("coif_layer","coif")
	check(not studio.elderly_model.look.veil and studio.elderly_model.look.coif_layer=="coif","Coif wins over veil")
	head.select_layer("head","mitre")
	check(studio.elderly_model.look.hood=="" and studio.elderly_model.look.coif_layer=="","Mitre clears alternate base layers")
	studio.motion_picker.select(studio.motion_values.find("Idle"))
	studio.motion_picker.item_selected.emit(studio.motion_values.find("Idle"))
	studio.heading=0
	studio.direction.select(0)
	for i in [1,2,4,5,6,7,8,9,10,13,15,16]:
		apply(head,CASES[i])
		studio._process(0.)
		await snap("studio-elder-%02d.png"%i)
	apply(head,{"head":"mitre"})
	for h:int in [5,7]:
		studio.heading=h
		studio.direction.select(h)
		studio._process(0.)
		await snap("studio-elder-mitre-%d.png"%h)
	apply(head,{"headwear":"embroidered_cap"})
	head.select_dye("headwear_color",Color("575e41"))
	var detached_look:=studio.elderly_model.look.duplicate(true)
	var area:=Area.new()
	area.configure_preview(studio.active_preview_model(),studio.body_type,{})
	root.add_child(area)
	area.set_physics_process(false)
	var before:=area.player
	for i in range(12):area.advance_preview(1./60.,Vector2.LEFT,false,false)
	check(area.elderly and area.preview_model!=studio.elderly_model and area.preview_model.look==detached_look and area.player.x<before.x and area.pose_clip=="Walk","Detached Test moves while carrying entire hat/dye look")
	for heading in range(8):
		area.preview_model.render("Walk",3,heading)
		check(aligned(area.preview_model),"Detached all-direction hatted walking %d"%heading)
	await snap("test-elder-embroidered-walk.png")
	for b in area.test_return_buttons:
		if b.text=="Sit":b.pressed.emit()
	area.facing=Vector2.DOWN
	area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.pose_clip=="Sit","Actual detached Sit control enters sitting pose")
	area.preview_model.render("Sit",0,2)
	# Reset native model frame registration so the real draw refreshes its
	# cached preview texture; an earlier direct pose audit is not proof.
	area.preview_model.last=[]
	area.queue_redraw()
	check(aligned(area.preview_model),"Detached sitting hat pose")
	await snap("test-elder-embroidered-sit.png")
	area.queue_free()
	studio.queue_free()
	await process_frame
	print("Elder headwear: ",checks," checks, ",failures," failures")
	quit(failures)
