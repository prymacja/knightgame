extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Art=preload("res://garment_art.gd")
var checks:=0
var failures:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize()->void: run.call_deferred()

func matching(ink:Image,mat:Image)->bool:
	var bounds:=ink.get_used_rect().merge(mat.get_used_rect())
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if (ink.get_pixel(x,y).a>.5)!=(mat.get_pixel(x,y).a>.5): return false
	return true

func solid_rows(ink:Image)->bool:
	# Every authored cassock row spans one connected run and intersects
	# its preceding row. This is stronger than alpha bounding-box checks.
	var bounds:=ink.get_used_rect()
	var prior:=Vector2i(-1,-1)
	for y in range(bounds.position.y,bounds.end.y):
		var first:=-1
		var last:=-1
		for x in range(bounds.position.x,bounds.end.x):
			if ink.get_pixel(x,y).a>.5:
				if first<0: first=x
				if last>=0 and x!=last+1: return false
				last=x
		if first<0 or (prior.x>=0 and (first>prior.y or last<prior.x)): return false
		prior=Vector2i(first,last)
	return true

func metallic_columns(ink:Image,mat:Image)->Dictionary:
	var bounds:=ink.get_used_rect()
	var columns:Dictionary={}
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var c:=ink.get_pixel(x,y)
			if c.a>.5 and c.to_rgba32() in [Art.GOLD.to_rgba32(),Art.GOLD_SHADOW.to_rgba32()] and mat.get_pixel(x,y).to_rgba32()==Art.METAL.to_rgba32():
				columns[x]=columns.get(x,0)+1
	return columns

func capture(path:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var file:=OS.get_temp_dir().path_join(path)
	root.get_texture().get_image().save_png(file)
	print("Cassock finished Studio frame: ",file)

func run()->void:
	var rig:=Rig.new()
	rig.look.merge({"tunic":true,"garment":"cassock","head":"","hood":"","coif_layer":"","chest":"","padding_layer":"","mail_layer":"","surcoat":false,"right_arm":"","left_arm":"","hair":true,"beard":false,"skin":0},true)
	var sheet:=Image.create_empty(8*50,8*62,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("35332e"))
	var profile_necks:Dictionary={}
	var hem_widths:Dictionary={}
	for h in 8:
		var minimum:=999
		var maximum:=0
		for f in 8:
			rig.render("Walk",f,h)
			var crop:=Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(25,49),Vector2i(50,62))
			sheet.blit_rect_mask(rig.pixels,rig.pixels,crop,Vector2i(f*50,h*62))
			var body:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
			var material:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
			Art.body(body,material,Rig.ANCHOR,rig.j,"cassock")
			check(solid_rows(body),"Connected full cassock row/hem direction %d frame %d"%[h,f])
			check(matching(body,material) and matching(rig.pixels,rig.relief),"Paired native clothing and full actor pigment/material d%d f%d"%[h,f])
			var bounds:=body.get_used_rect()
			var torso:=Vector2i(Rig.ANCHOR)+Vector2i(Vector2(rig.j.torso).round())
			var bottom:=bounds.end.y-1
			var width:=0
			for x in range(bounds.position.x,bounds.end.x):
				if body.get_pixel(x,bottom).a>.5: width+=1
			minimum=mini(minimum,width)
			maximum=maxi(maximum,width)
			var metal:=metallic_columns(body,material)
			if h in [0,4]:
				var side:=1 if h==0 else -1
				var front:=torso.x+side*Art.width_at("cassock",5,true)
				check(metal.size()==1 and int(metal.get(front,0))==5,"Edge-on five-texel pendant at front, d%d f%d"%[h,f])
				var actual:=metallic_columns(rig.pixels,rig.relief)
				check(actual.size()==1 and actual.has(front) and int(actual[front])>=2,"Visible full rig profile pendant remains single front column, d%d f%d"%[h,f])
				# Compare the actual assembled face/neck against the collar,
				# normalized by whole-body bob. Shoulder swing is below this.
				var neck:=rig.pixels.get_region(Rect2i(torso+Vector2i(-4,-7),Vector2i(9,5))).get_data()
				if f==0: profile_necks[h]=neck
				check(neck==profile_necks[h],"No profile neck flicker beyond intended whole-body bob, d%d f%d"%[h,f])
			elif h==2:
				check(metal.size()>=3,"South retains recognizable frontal cross")
			elif h in [5,6,7]: check(metal.is_empty(),"Rear surfaces don't expose frontal pendant")
		hem_widths[h]=Vector2i(minimum,maximum)
	for h in [0,4]: check(hem_widths[h].y>hem_widths[h].x,"Profile hem follows the projected extended stride")
	# Other authored poses still have aligned pigment/material and no clipping.
	for h in 8:
		for pair in [["Idle",0],["Idle",2],["Guard",3],["Jump",0],["AirGuard",0],["Across",7],["Jab",9],["Fall",3],["Pray",0],["Sit",0],["SitDown",4],["StandUp",4]]:
			rig.render(pair[0],pair[1],h)
			var bounds:=rig.pixels.get_used_rect()
			check(bounds.has_area() and bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<144 and bounds.end.y<162 and matching(rig.pixels,rig.relief),"Cassock non-walk pose aligned/not clipped, %s d%d"%[pair[0],h])
	sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
	var native:=OS.get_temp_dir().path_join("cassock-native-all-walk-final.png")
	sheet.save_png(native)
	print("Cassock finished native walk audit: ",native)
	# Actual user entry point: Expedition Navigation -> Sprite Studio -> body
	# layers dropdown, real directional selector, and native frame scrubber.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://cassock-walk-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	await process_frame
	demo.pause_stage()
	demo._open_settings(true)
	flow.tuning.open_studio()
	await process_frame
	var studio=flow.tuning.studio
	studio._set_body_type("male")
	var head=studio.layer_selectors["male_head"]
	var body_layer=studio.layer_selectors["male_body"]
	for key in ["head","hood","coif_layer"]: head.select_layer(key,"")
	for key in ["padding_layer","mail_layer","chest"]: body_layer.select_layer(key,"")
	body_layer.select_layer("surcoat",false)
	body_layer.select_layer("garment","cassock")
	for hand in ["right_arm","left_arm"]:
		var idx:int=studio.option_values[hand].find("")
		studio.options[hand].select(idx)
		studio.options[hand].item_selected.emit(idx)
	studio.options.beard.select(studio.option_values.beard.find(false))
	studio.options.beard.item_selected.emit(studio.option_values.beard.find(false))
	studio.motion_picker.item_selected.emit(studio.motion_values.find("Walk"))
	studio.playing=false
	for h:int in [0,4,2]:
		studio.direction.item_selected.emit(h)
		studio.direction.select(h)
		studio.clock=6.
		studio._process(0.)
		check(studio.model.look.garment=="cassock" and studio.model.j.clip=="Walk" and studio.model.j.frame==6,"Real layer dropdown and motion/frame controls render cassock d%d"%h)
		await capture("cassock-studio-"+(["east","south-east","south","south-west","west","north-west","north","north-east"][h])+".png")
	print("Cassock profile walk audit ",checks," checks; failures ",failures)
	quit(failures)