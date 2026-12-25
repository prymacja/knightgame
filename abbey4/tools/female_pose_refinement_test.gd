extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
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
func material_at(r:Female,at:Vector2)->Color:
	return r.relief.get_pixelv(Female.ANCHOR+Vector2i(at.round()))
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join(name))==OK,"Actual Studio render: "+name)
func torso_at(r:Female)->Vector2:
	var t:=Vector2(r.j.torso)+Vector2.DOWN
	if r.j.clip=="Idle" and r.j.frame in [2,3]: t.y-=1.
	return t
func row_count(points:Dictionary,y:int)->Array:
	var xs:=[]
	for p:Vector2i in points:
		if p.y==y: xs.append(p.x)
	xs.sort()
	return xs
func contiguous(xs:Array)->bool:
	if xs.is_empty(): return false
	return int(xs[-1])-int(xs[0])+1==xs.size()
func frame_box(r:Female,frame_area:Rect2i,target:Image,dest:Vector2i)->void:
	target.blit_rect_mask(r.pixels,r.pixels,frame_area,dest)

func run()->void:
	var r:=Female.new()
	var valid:=true
	var all_apron:=true
	var side_bulge:=true
	var straps:=true
	var hood_cover:=true
	var slim:=true
	var hidden_hair:=true
	var back_hair:=true
	var edge_cross:=true
	var count:=0
	var apron_frames:=0
	var hair_frames:=0
	var hood_frames:=0
	var area:=Rect2i(Female.ANCHOR-Vector2i(18,39),Vector2i(36,45))
	var sheet:=Image.create_empty(8*36,9*45,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("21231f"))
	var hood_sheet:=Image.create_empty(8*36,4*45,false,Image.FORMAT_RGBA8)
	hood_sheet.fill(Color("21231f"))
	for heading in range(8):
		for clip in ["Idle","Walk","Pray","Sit"]:
			for fr in range(Female.MOTIONS[clip]):
				r.look.merge({"garment":"medieval_dress","apron":true,"hood":"","veil":false,"hair":false},true)
				r.render(clip,fr,heading)
				count+=1
				valid=valid and valid_native(r)
				var torso:=torso_at(r)
				var fore:=Vector2(r.j.fore)
				var right:=Vector2(r.j.right)
				var resting:bool=clip in ["Pray","Sit"]
				var profile:bool=absf(fore.x)>.95
				var rear:bool=fore.y<-.4
				var apron:=mask(r,Female.APRON_MAT)
				var pos_y:=roundi(torso.y)+Female.ANCHOR.y
				if heading in [1,2,3] and not resting:
					for y in range(pos_y+9,pos_y+16):
						var xs:=row_count(apron,y)
						if not (xs.size()>=3 and xs.size()<=5 and contiguous(xs)):
							print("Apron lower row: heading ",heading," clip ",clip," frame ",fr," y ",y-pos_y," xs ",xs)
							all_apron=false
						apron_frames+=1
				# Isolate apron on the exact bodice and skirt to verify projected
				# bust contact independently of lawful near-arm occlusion.
				r.pixels.fill(Color.TRANSPARENT)
				r.relief.fill(Color.TRANSPARENT)
				if resting: r.kneeling_skirt(torso,fore,right)
				else: r.standing_skirt(torso,fore,float(r.j.gait))
				r.bodice(torso,Vector2.UP if rear else fore)
				r.paint_apron(torso,fore,resting)
				if profile:
					for y in [1,2,3]:
						var span:=r.bodice_span(fore,y)
						var edge:=span.y if fore.x>0 else span.x
						side_bulge=side_bulge and mat_eq(material_at(r,torso+Vector2(edge,y)),Female.APRON_MAT)
				if not rear:
					var bib:=mask(r,Female.APRON_MAT)
					for y in range(pos_y-2,pos_y+1): straps=straps and row_count(bib,y).size()<=2
				# Rearward hair must not overwrite frontal torso/sleeve
				# pigment in any of the six styles, even while walking.
				r.look.apron=false
				r.look.hair=false
				r.last=[]
				r.render(clip,fr,heading)
				var base:=r.relief.duplicate() as Image
				for style in Hair.STYLES.keys():
					r.look.hair=true
					r.look.hairstyle=style
					r.render(clip,fr,heading)
					valid=valid and valid_native(r)
					if not rear:
						for p:Vector2i in mask(r,Hair.MATERIAL):
							if p.y>=pos_y and base.get_pixelv(p).a>0.:
								if back_hair: print("Unexpected frontal hair: ",heading," ",clip," ",fr," ",style," at ",p," torso y ",pos_y)
								back_hair=false
					hair_frames+=1
				# Test actual slim raised cowl, cowl+veil, and standalone veil
				# while the exact shoulder/arm landmarks move with the rig.
				r.look.hair=true
				r.look.hairstyle="waist_braided"
				for combo in [["hood_up",false],["hood_up",true],["",true],["hood_down",false]]:
					r.look.hood=combo[0]
					r.look.veil=combo[1]
					r.render(clip,fr,heading)
					valid=valid and valid_native(r)
					var cowl:=mask(r,Female.COWL_MAT)
					var veil:=mask(r,Female.VEIL_MAT)
					var lining:=mask(r,Female.VEIL_LINING_MAT)
					if combo[0]=="hood_up" or combo[1]: hidden_hair=hidden_hair and mask(r,Hair.MATERIAL).is_empty()
					if not cowl.is_empty():
						var xs:=[]
						for p:Vector2i in cowl: xs.append(p.x)
						var width:int=int(xs.max())-int(xs.min())+1
						if slim and width>11: print("Cowl width ",width," heading ",heading," ",clip," ",fr," ",combo)
						slim=slim and width<=11
					if not veil.is_empty():
						var xs:=[]
						for p:Vector2i in veil: xs.append(p.x)
						for p:Vector2i in lining: xs.append(p.x)
						var width:int=int(xs.max())-int(xs.min())+1
						if slim and width>13: print("Veil width ",width," heading ",heading," ",clip," ",fr," ",combo)
						slim=slim and width<=13
					if combo[0]!="" and not resting:
						for p:Vector2 in r.female_shoulders(torso,fore,right,resting):
							var m:=material_at(r,p)
							var covered:bool=mat_eq(m,Female.COWL_MAT) or mat_eq(m,Female.VEIL_MAT) or mat_eq(m,Female.VEIL_LINING_MAT) or (combo[0]=="hood_down" and not combo[1] and mat_eq(m,Hair.MATERIAL))
							if hood_cover and not covered: print("Uncovered shoulder ",p," material ",m," heading ",heading," ",clip," ",fr," ",combo)
							hood_cover=hood_cover and covered
					hood_frames+=1
				# Profile pendant stays on forward x and presents a strip.
				if profile and not resting:
					r.look.merge({"garment":"nun_habit_black","apron":true,"hood":"hood_up","veil":true},true)
					r.render(clip,fr,heading)
					var cross:=mask(r,Female.PENDANT_MAT)
					for y in range(pos_y+1,pos_y+5):
						var xs:=row_count(cross,y)
						edge_cross=edge_cross and xs.size()==1
						if xs.size()==1:
							edge_cross=edge_cross and (float(xs[0])-Female.ANCHOR.x-torso.x)*signf(fore.x)>=2.
				if clip=="Walk":
					r.look.merge({"garment":"medieval_dress","apron":true,"hood":"","veil":false,"hair":true,"hairstyle":"waist"},true)
					r.render(clip,fr,heading)
					frame_box(r,area,sheet,Vector2i(heading*36,fr*45))
				elif clip=="Pray":
					r.look.merge({"garment":"medieval_dress","apron":true,"hood":"","veil":false,"hair":true,"hairstyle":"waist"},true)
					r.render(clip,fr,heading)
					frame_box(r,area,sheet,Vector2i(heading*36,8*45))
		for i in range(4):
			r.look.merge({"garment":"nun_habit_black","apron":true,"hood":"hood_up" if i<2 else "hood_down" if i==3 else "","veil":i in [1,2],"hood_color":Color("292824"),"veil_color":Color("393735"),"hair":true},true)
			r.render("Walk",2,heading)
			frame_box(r,area,hood_sheet,Vector2i(heading*36,i*45))
	check(count==112 and valid,"All 112 directional motion frames and their hair/headwear variants retain binary native art/material coverage")
	check(apron_frames>200 and all_apron,"Every front/diagonal standing or walking apron row is connected with no missing lower pixels")
	check(side_bulge and straps,"E/W bib touches actual projected bust contour while upper apron remains no more than two one-pixel straps")
	check(hair_frames==672 and back_hair,"All six styles stay behind front/profile torso and arms in every motion frame")
	print("Headwear checks: shoulder=",hood_cover," slim=",slim," hidden_hair=",hidden_hair)
	check(hood_frames==448 and hood_cover and slim and hidden_hair,"Slim cowl/veil cover moving upper shoulders, hide all long hair and preserve 11/13-pixel maximum widths")
	check(edge_cross,"E/W nun pendant is exactly a one-pixel forward strip at each visible pendant row")
	for pair in [[sheet,"female-refinement-apron-contact.png"],[hood_sheet,"female-refinement-cowl-contact.png"]]:
		var img:Image=pair[0]
		img.resize(img.get_width()*3,img.get_height()*3,Image.INTERPOLATE_NEAREST)
		check(img.save_png(OS.get_temp_dir().path_join(pair[1]))==OK,"Native finished contact sheet "+pair[1])
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("female")
	studio.playing=false
	var body=studio.layer_selectors["female_body"]
	var head=studio.layer_selectors["female_head"]
	body.select_layer("apron",true)
	studio.motion_picker.select(studio.motion_values.find("Walk"))
	studio.motion_picker.item_selected.emit(studio.motion_values.find("Walk"))
	studio.heading=1
	studio.direction.select(1)
	studio.clock=2.
	studio._process(0.)
	await capture("female-refined-apron-SE-studio.png")
	studio.heading=0
	studio.direction.select(0)
	studio._process(0.)
	await capture("female-refined-apron-E-studio.png")
	body.select_layer("garment","nun_habit_black")
	head.select_layer("hood","hood_up")
	head.select_dye("hood_color",Color("292824"))
	head.select_layer("veil",true)
	studio._process(0.)
	await capture("female-refined-nun-E-studio.png")
	studio.heading=2
	studio.direction.select(2)
	studio._process(0.)
	await capture("female-refined-nun-S-studio.png")
	studio.heading=7
	studio.direction.select(7)
	studio._process(0.)
	await capture("female-refined-nun-NE-studio.png")
	print("Female pose refinement audit ",checks," checks, ",failures," failures")
	studio.queue_free()
	await process_frame
	quit(failures)
