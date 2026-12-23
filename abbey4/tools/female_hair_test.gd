extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
const Studio=preload("res://sprite_studio.gd")
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,what:String)->void:
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func is_hair(c:Color)->bool:
	return c.a>.99 and absf(c.r-Hair.MATERIAL.r)<.006 and absf(c.g-Hair.MATERIAL.g)<.006 and c.b<.006
func is_skin(c:Color)->bool:
	return c.a>.99 and absf(c.r-Female.SKIN_MAT.r)<.006 and absf(c.g-Female.SKIN_MAT.g)<.006 and c.b<.006
func connected(points:Dictionary)->bool:
	if points.is_empty(): return false
	var seen:Dictionary={}
	var pending:Array=[points.keys()[0]]
	seen[pending[0]]=true
	while not pending.is_empty():
		var p:Vector2i=pending.pop_back()
		for y in range(-1,2):
			for x in range(-1,2):
				var q:=p+Vector2i(x,y)
				if points.has(q) and not seen.has(q):
					seen[q]=true
					pending.append(q)
	return seen.size()==points.size()

func capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Studio render: "+name)
func arms(f:Female,heading:int,frame:int)->Dictionary:
	f.last=[]
	f.render("Walk",frame,heading)
	f.pixels.fill(Color.TRANSPARENT)
	f.relief.fill(Color.TRANSPARENT)
	var torso:=Vector2(f.j.torso)+Vector2.DOWN
	for side in [-1,1]:
		f.dress_arm(side,torso,Vector2(f.j.fore),Vector2(f.j.right),false,side!=f.j.near)
	var points:Dictionary={}
	var box:=f.pixels.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var p:=Vector2i(x,y)
			if f.pixels.get_pixelv(p).a>0.: points[p-Female.ANCHOR]=true
	return points

func run()->void:
	var f:=Female.new()
	f.look.hair_color=Color(Hair.SWATCHES[4])
	var styles:Array=Hair.STYLES.keys()
	var sheet:=Image.create_empty(8*34,6*42,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("21231f"))
	var prayer:=sheet.duplicate() as Image
	var headroom:=Vector2i(17,37)
	var count:=0
	var matched:=true
	var face_visible:=true
	var attached:=true
	var lengths:Dictionary={}
	var native_rows:Dictionary={}
	for i in styles.size():
		var style:String=styles[i]
		f.look.hairstyle=style
		var heights:Array=[]
		var style_mask_hashes:=[]
		for heading in range(8):
			for clip in ["Walk","Pray"]:
				f.render(clip,0,heading)
				var box:=f.pixels.get_used_rect()
				var hair_pixels:Dictionary={}
				var face_pixels:=0
				var bottom:=-1000
				for y in range(box.position.y,box.end.y):
					for x in range(box.position.x,box.end.x):
						var p:=Vector2i(x,y)
						var c:=f.pixels.get_pixelv(p)
						var m:=f.relief.get_pixelv(p)
						matched=matched and c.a==m.a and (c.a==0. or c.a==1.)
						if is_hair(m):
							hair_pixels[p]=true
							bottom=maxi(bottom,y)
						if is_skin(m) and absf(float(x)-Female.ANCHOR.x-f.j.neck.x)<2. and absf(float(y)-Female.ANCHOR.y-f.j.neck.y)<3.:
							face_pixels+=1
				matched=matched and hair_pixels.size()>12
				if heading in [0,1,2,3,4]: face_visible=face_visible and face_pixels>=2
				count+=1
				if clip=="Walk":
					# Front/side hair can be visually interrupted by the
					# overlying shoulder; test actual unoccluded rear cap
					# attachment and the complete hidden drape separately.
					if heading in [5,6,7]: attached=attached and connected(hair_pixels)
					heights.append(bottom)
					style_mask_hashes.append(hash(hair_pixels.keys()))
				var src:=Rect2i(Female.ANCHOR-headroom,Vector2i(34,42))
				var dst:=Vector2i(heading*34,i*42)
				if clip=="Walk": sheet.blit_rect_mask(f.pixels,f.pixels,src,dst)
				else: prayer.blit_rect_mask(f.pixels,f.pixels,src,dst)
		lengths[style]=heights
		native_rows[style]=style_mask_hashes
	check(count==96 and matched,"All 6 hairstyles in 8 directions and both motions use exact native opaque art/material coverage")
	check(face_visible,"Front, profiles and front diagonals preserve visible face skin beneath all six hair styles")
	# Inspect the painter by itself through both extremes of walking sway,
	# before prayer palms or other legitimate foreground objects occlude it.
	var isolated_lengths:Dictionary={}
	for style in styles:
		var depth_rows:=[]
		for heading in range(8):
			for gait in [-1.,0.,1.]:
				f.look.hairstyle=style
				f.j={"gait":gait}
				f.pixels.fill(Color.TRANSPARENT)
				f.relief.fill(Color.TRANSPARENT)
				var fore:=Vector2.from_angle(heading*TAU/8.)
				f.paint_female_hair_back(Vector2(0.,-25.),fore)
				Hair.cap(f.pixels,f.relief,Female.ANCHOR,Vector2(0.,-25.),fore,f.look.hair_color)
				var mask:Dictionary={}
				var area:=f.pixels.get_used_rect()
				for y in range(area.position.y,area.end.y):
					for x in range(area.position.x,area.end.x):
						if f.pixels.get_pixel(x,y).a>0.: mask[Vector2i(x,y)]=true
				if not connected(mask):
					print("Detached lock: ",style," heading ",heading," gait ",gait)
					attached=false
				if gait==0.: depth_rows.append(area.end.y)
		isolated_lengths[style]=depth_rows
	f.last=[]
	check(attached,"All loose and braided female hair texels connect to the cap before shoulder occlusion in every heading and gait extreme")
	var ordered:=true
	var braided_distinct:=true
	for heading in range(8):
		for suffix in ["","_braided"]:
			ordered=ordered and isolated_lengths["shoulder"+suffix][heading]<isolated_lengths["mid_torso"+suffix][heading] and isolated_lengths["mid_torso"+suffix][heading]<isolated_lengths["waist"+suffix][heading]
			if heading in [5,6,7]: ordered=ordered and lengths["shoulder"+suffix][heading]<lengths["mid_torso"+suffix][heading] and lengths["mid_torso"+suffix][heading]<lengths["waist"+suffix][heading]
		if heading not in [5,6,7]: continue
		for prefix in ["shoulder","mid_torso","waist"]:
			# Some side plaits can occupy a similar silhouette; their authored
			# material/color links are further confirmed by a full-art check.
			f.look.hairstyle=prefix
			f.render("Walk",0,heading)
			var loose:=hash(f.pixels.get_data())
			f.look.hairstyle=prefix+"_braided"
			f.render("Walk",0,heading)
			braided_distinct=braided_distinct and loose!=hash(f.pixels.get_data())
	check(ordered,"All directional hair lengths differ before body occlusion; rear views show all three loose and braided lengths")
	check(braided_distinct,"Braided and loose pairs are visibly distinct on rear-facing views")
	var paired:=true
	for heading in [2,6]:
		for frame in range(8):
			var a:=arms(f,heading,frame)
			var b:=arms(f,heading,(frame+4)%8)
			for p:Vector2i in a:
				paired=paired and b.has(Vector2i(-p.x,p.y))
			paired=paired and a.size()==b.size()
	check(paired,"N/S arm silhouette mirrors the opposite gait phase across all 8 frames")
	var no_front_buckle:=true
	for heading in [5,6,7]:
		f.last=[]
		f.render("Walk",0,heading)
		for y in range(f.pixels.get_used_rect().position.y,f.pixels.get_used_rect().end.y):
			for x in range(f.pixels.get_used_rect().position.x,f.pixels.get_used_rect().end.x):
				var m:=f.relief.get_pixel(x,y)
				no_front_buckle=no_front_buckle and not(m.a>.99 and absf(m.r-Female.BUCKLE_MAT.r)<.006 and absf(m.g-Female.BUCKLE_MAT.g)<.006)
	check(no_front_buckle,"NW, N, NE share rear bodice treatment with no exposed front buckle")
	for pair in [[sheet,"female-hair-styles-walk.png"],[prayer,"female-hair-styles-pray.png"]]:
		var display:=pair[0] as Image
		display.resize(display.get_width()*3,display.get_height()*3,Image.INTERPOLATE_NEAREST)
		check(display.save_png(OS.get_temp_dir().path_join(pair[1]))==OK,"Export actual native rig contact sheet: "+pair[1])
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("female")
	studio.playing=false
	var dye_row:HBoxContainer=studio.female_figure.get_child(2)
	var redhead:Button=dye_row.get_child(5)
	var dye_picker:ColorPickerButton=dye_row.get_child(-1)
	redhead.pressed.emit()
	check(studio.female_model.look.hair_color==Color(Hair.SWATCHES[4]) and dye_picker.color==Color(Hair.SWATCHES[4]),"Actual orange swatch changes both rig pigment and visible color picker")
	var picker:OptionButton=studio.female_figure.get_child(1).get_child(1)
	var labels:Array=[]
	for i in picker.item_count: labels.append(picker.get_item_text(i))
	check(labels==Hair.STYLES.values(),"Actual female selector exposes six renamed hairstyles without a shaved option")
	for i in styles.size():
		picker.select(i)
		picker.item_selected.emit(i)
		studio.heading=7
		studio.direction.select(7)
		studio.clock=0.
		studio.clip="Walk"
		studio._process(0.)
		await capture("female-hair-"+str(styles[i])+"-studio.png")
	studio.heading=2
	studio.direction.select(2)
	studio._process(0.)
	await capture("female-hair-south-studio.png")
	studio.heading=6
	studio.direction.select(6)
	studio._process(0.)
	await capture("female-hair-north-studio.png")
	print("Female hair audit failures ",failures)
	studio.queue_free()
	await process_frame
	quit(failures)
