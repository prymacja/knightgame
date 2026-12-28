extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
var failures:=0
var checks:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,what:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures+=1
func mat_eq(a:Color,b:Color)->bool:
	return a.a>.99 and absf(a.r-b.r)<.0045 and absf(a.g-b.g)<.0045 and absf(a.b-b.b)<.0045
func mask(r:Female,material:Color)->Dictionary:
	var result:Dictionary={}
	var box:=r.relief.get_used_rect()
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var p:=Vector2i(x,y)
			if mat_eq(r.relief.get_pixelv(p),material): result[p]=true
	return result
func valid_native(r:Female)->bool:
	var box:=r.pixels.get_used_rect().merge(r.relief.get_used_rect())
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var a:=r.pixels.get_pixel(x,y).a
			var b:=r.relief.get_pixel(x,y).a
			if a!=b or (a!=0. and a!=1.): return false
	return box.size.x<=34 and box.size.y<=44 and box.end.y<=Female.ANCHOR.y+7
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Studio render: "+name)
func run()->void:
	var r:=Female.new()
	r.look.apron=true
	# All idle frames render their own native material cells with no stepped
	# gait. Shoes are rendered alone to test their exact planted positions.
	var grounded:=true
	var distinct:=true
	var native:=true
	var art:=Image.create_empty(8*36,4*44,false,Image.FORMAT_RGBA8)
	art.fill(Color("21231f"))
	for heading in range(8):
		var digests:Dictionary={}
		var shoe_digest:=0
		var hems:Dictionary={}
		for i in range(4):
			r.last=[]
			r.render("Idle",i,heading)
			native=native and valid_native(r)
			grounded=grounded and not r.j.walk and is_zero_approx(float(r.j.gait))
			digests[hash(r.pixels.get_data())]=true
			hems[r.pixels.get_used_rect().end.y]=true
			var src:=Rect2i(Female.ANCHOR-Vector2i(18,38),Vector2i(36,44))
			art.blit_rect_mask(r.pixels,r.pixels,src,Vector2i(heading*36,i*44))
			r.pixels.fill(Color.TRANSPARENT)
			r.relief.fill(Color.TRANSPARENT)
			r.draw_shoes(true,r.j.fore,r.j.right,float(r.j.gait))
			var current_digest:=hash(r.pixels.get_data())
			if i==0: shoe_digest=current_digest
			else: grounded=grounded and shoe_digest==current_digest
		distinct=distinct and digests.size()==4
		grounded=grounded and hems.size()==1
	check(distinct,"All eight headings have four distinct authored native Idle breathing frames")
	check(grounded,"Idle has zero gait, unchanged planted shoe pixels and grounded skirt hem throughout")
	check(native,"All 32 Idle frames use matching binary native art/material coverage")
	art.resize(art.get_width()*3,art.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(art.save_png(OS.get_temp_dir().path_join("female-apron-idle-atlas.png"))==OK,"Export native 4-frame Idle contact sheet in all eight headings")
	# Inspect exact material coverage from the apron alone, excluding
	# naturally covering hair, veils, sleeves and pendant details.
	var straps:=true
	var narrowed:=true
	var rear_tie:=true
	var all_pose_native:=true
	var count:=0
	for garment in Female.GARMENTS.keys():
		r.look.garment=garment
		r.look.hair=false # Audit underlying fabric before optional hair drape.
		for heading in range(8):
			for clip in ["Idle","Walk","Pray"]:
				r.render(clip,0,heading)
				all_pose_native=all_pose_native and valid_native(r)
				count+=1
				var apron:=mask(r,Female.APRON_MAT)
				var row_counts:Dictionary={}
				for p:Vector2i in apron: row_counts[p.y]=row_counts.get(p.y,0)+1
				var torso_y:=roundi(float(r.j.torso.y))+Female.ANCHOR.y+1
				var torso_x:=roundi(float(r.j.torso.x))+Female.ANCHOR.x
				if heading in [1,2,3]:
					# Upper neckline still exposes at most two one-pixel
					# straps; the bib now covers the bust beneath it.
					for y in range(torso_y-2,torso_y+1):
						straps=straps and int(row_counts.get(y,0))<=2
					if not str(garment).begins_with("nun_") and heading==2 and clip!="Pray":
						straps=straps and not apron.has(Vector2i(torso_x,torso_y)) and mat_eq(r.relief.get_pixel(torso_x,torso_y),Female.SKIN_MAT)
						straps=straps and apron.has(Vector2i(torso_x,torso_y+1))
					# Rectangular panel is at most five native pixels wide.
					var rows_with_margins:=0
					for y in range(torso_y+9,torso_y+13 if clip=="Pray" else torso_y+16):
						var xs:=[]
						for p:Vector2i in apron:
							if p.y==y: xs.append(p.x)
						if xs.is_empty(): continue
						narrowed=narrowed and xs.size()<=5
						var left:=int(xs.min())-1
						var right:=int(xs.max())+1
						if mat_eq(r.relief.get_pixel(left,y),Female.CLOTH_MAT) and mat_eq(r.relief.get_pixel(right,y),Female.CLOTH_MAT): rows_with_margins+=1
					if clip!="Pray": narrowed=narrowed and rows_with_margins>=2
				elif heading in [5,6,7]:
					for p:Vector2i in apron: rear_tie=rear_tie and p.y<=torso_y+8
					for y in range(torso_y-2,torso_y+6):
						rear_tie=rear_tie and int(row_counts.get(y,0))<=2
	check(straps,"Front and diagonal upper chest is exposed, with no more than two one-pixel apron straps before the low bib")
	check(narrowed,"Five-pixel apron fall leaves visible underlying dress margins on both sides in front and diagonal views")
	check(rear_tie,"Rear apron is only thin shoulder straps and attached waist bow, never a front panel")
	check(count==Female.GARMENTS.size()*24 and all_pose_native,"All base garments across idle/walk/pray and eight directions retain matching material/alpha")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("female")
	studio.playing=false
	studio.layer_selectors["female_body"].select_layer("apron",true)
	check(studio.motion_values==["Idle","Walk","Pray","Sit","SignCross","KneelingCross","Prostration","Fall"],"Actual female selector exposes Idle and all implemented poses, including Fall")
	studio.motion_picker.select(0)
	studio.motion_picker.item_selected.emit(0)
	studio.heading=2
	studio.direction.select(2)
	studio.clock=1
	studio._process(0.)
	await capture("female-apron-idle-south.png")
	studio.heading=1
	studio.direction.select(1)
	studio._process(0.)
	await capture("female-apron-idle-diagonal.png")
	check(studio.clip=="Idle" and studio.scrub.max_value==3 and studio.female_model.j.clip=="Idle","Actual Studio selection and scrub drive native four-frame Idle, not Walk")
	print("Female apron/idle audit ",checks," checks, ",failures," failures")
	studio.queue_free()
	await process_frame
	quit(failures)
