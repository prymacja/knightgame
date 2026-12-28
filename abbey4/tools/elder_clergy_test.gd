extends SceneTree
const Old=preload("res://elderly_studio_rig.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const Clergy=preload("res://clerical_hand_art.gd")
const Garment=preload("res://garment_art.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("elder-clergy")
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",msg)
func mat_eq(a:Color,b:Color)->bool:
	return absf(a.r-b.r)<.005 and absf(a.g-b.g)<.005 and absf(a.b-b.b)<.005 and a.a>.99
func capture(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"Actual capture "+name)
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	var old:=Old.new()
	# Synthetic centered torso makes the native extra alb column
	# directly measurable, independent of overlaid arms/staff.
	for h in range(8):
		var f:=Vector2.from_angle(h*TAU/8.)*Vector2(1.,.51)
		old.pixels.fill(Color.TRANSPARENT);old.relief.fill(Color.TRANSPARENT)
		old.joints={"foot_1":Vector2.ZERO,"foot_-1":Vector2.ZERO}
		old.bishop_body(Vector2(0,-12),Vector2(0,-22),Vector2(0,-24),f,0.)
		var w:=maxi(2,roundi(3.8-absf(f.x)*.65))+1
		var left:=Old.ANCHOR+Vector2i(-w,-16)
		var right:=Old.ANCHOR+Vector2i(w,-16)
		check(old.pixels.get_pixelv(left).to_html()==Garment.ALB.to_html() and old.pixels.get_pixelv(right).to_html()==Garment.ALB_SHADOW.to_html() and old.relief.get_pixelv(left).a==1. and old.relief.get_pixelv(right).a==1.,"Elder alb widens both waist edges in heading %d"%h)
	var sheet:=Image.create_empty(8*56,12*58,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("242620"))
	for staff in Old.STAFF_OPTIONS:
		for garment in ["coat","bishop_vestments"]:
			old.look.merge({"staff":staff,"garment":garment,"head":"mitre" if garment=="bishop_vestments" else "","beard_length":"medium"},true)
			var row:=int(staff=="crozier")+int(staff=="crozier_left")*2
			for h in range(8):
				for sample in range(13):
					var clip:="Walk" if sample<8 else "Idle" if sample<12 else "Sit"
					var frame:=sample if sample<8 else sample-8 if sample<12 else 0
					old.render(clip,frame,h)
					var box:=old.pixels.get_used_rect()
					var registered:=box.has_area() and box==old.relief.get_used_rect() and box.position.x>0 and box.position.y>0 and box.end.x<144 and box.end.y<162
					var cane:=0
					var crozier:=0
					var gold:=0
					var alb:=0
					for y in range(box.position.y,box.end.y):
						for x in range(box.position.x,box.end.x):
							var c:=old.pixels.get_pixel(x,y)
							var m:=old.relief.get_pixel(x,y)
							registered=registered and c.a==m.a and (c.a==0. or c.a==1.)
							if mat_eq(m,Old.CANE_MAT):cane+=1
							if mat_eq(m,Clergy.WOOD_MAT):crozier+=1
							if mat_eq(m,Garment.METAL):gold+=1
							if c.to_html()==Garment.ALB.to_html() or c.to_html()==Garment.ALB_SHADOW.to_html():alb+=1
					check(registered,"Native pigment/material coverage "+staff+garment+str(h)+clip+str(frame))
					if clip=="Sit":
						check(cane==0 and crozier==0 and not old.joints.cane_planted,"Staff safely set aside in sitting")
					elif staff=="cane":
						check(cane>=4 and crozier==0 and old.joints.staff_side==1,"Default cane alone remains visible %s %d %s %d count %d"%[garment,h,clip,frame,cane])
					else:
						var p:Vector2=old.joints.staff_grip
						var tip:Vector2=old.joints.cane_tip
						var elbow:Vector2=old.joints.staff_elbow
						var shoulder:Vector2=old.joints.staff_shoulder
						check(cane==0 and crozier>=12 and old.joints.staff_side==(-1 if staff=="crozier_left" else 1),"Only selected crozier visible "+str(h)+clip+str(frame))
						check(is_equal_approx(tip.x,p.x) and (elbow-shoulder).y>3.6 and (elbow-p).length()>1. and old.joints.cane_planted==(clip=="Idle" or frame<5),"Upright shaft and bent arm with correct contact/lift")
					if garment=="bishop_vestments":
						check(gold>=4 and alb>=10,"Gold orphreys and white alb remain readable "+staff+str(h)+clip+str(frame))
					if sample in [0,3,6,8] and garment=="bishop_vestments":
						sheet.blit_rect_mask(old.pixels,old.pixels,Rect2i(Old.ANCHOR-Vector2i(28,48),Vector2i(56,58)),Vector2i(h*56,(row*4+[0,3,6,8].find(sample))*58))
	sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(out.path_join("elder-bishop-all-headings.png"))==OK,"Finished native contact sheet")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio._set_body_type("elderly")
	studio.playing=false
	studio.layer_selectors.elderly_body.select_layer("garment","bishop_vestments")
	studio.layer_selectors.elderly_head.select_layer("head","mitre")
	var picker:OptionButton
	for node in studio.elderly_clothes.find_children("*","OptionButton",true,false):
		if node.item_count==3 and node.get_item_text(0)==Old.STAFF_OPTIONS.cane:picker=node
	check(is_instance_valid(picker),"Actual Elder staff selector")
	if is_instance_valid(picker):
		picker.select(1);picker.item_selected.emit(1)
	check(studio.elderly_model.look.garment=="bishop_vestments" and studio.elderly_model.look.staff=="crozier" and studio.motion_values==["Walk","Idle","Sit","Fall"],"Actual clothing and staff are independent of combat")
	check(not studio.layer_selectors.elderly_body.quick_dyers.cloth.visible,"Fixed bishop palette hides coat-only dye")
	for h in [0,2,5,6,7]:
		studio.heading=h
		studio.direction.select(h)
		studio._process(0.)
		await capture("elder-bishop-studio-"+str(h))
	var preserved:Dictionary=studio.detached_setup()
	var reopened:=Studio.new()
	reopened.restore_detached_setup(preserved)
	root.add_child(reopened)
	await process_frame
	check(reopened.elderly_model.look==studio.elderly_model.look and reopened.layer_selectors.elderly_body.current_value("garment")=="bishop_vestments","Bishop look survives reopening Studio")
	reopened.queue_free()
	await process_frame
	var area:=Area.new()
	area.configure_preview(studio.elderly_model,"elderly",{})
	root.add_child(area)
	area.set_physics_process(false)
	await process_frame
	var before:=area.player
	for i in 12:area.advance_preview(1./60.,Vector2.RIGHT,false,false)
	check(area.preview_model.look==studio.elderly_model.look and area.pose_clip=="Walk" and area.player.x>before.x,"Test copies clothing and crozier while walking")
	await capture("elder-bishop-test-walk")
	area._attack_press()
	area.advance_preview(.05,Vector2.ZERO,true,true)
	check(area.pose_clip=="Idle" and area.attack_left==0. and not area.guard_held,"No invented crozier attack or guard")
	await capture("elder-bishop-test-idle")
	area._trigger_pose_button("Sit")
	area.advance_preview(.1,Vector2.ZERO,false,false)
	check(area.pose_clip=="Sit","Known sitting motion remains supported")
	await capture("elder-bishop-test-sit")
	area.queue_free();studio.queue_free()
	await process_frame
	print("Elder clergy: ",checks," checks, ",failures," failures")
	quit(failures)
