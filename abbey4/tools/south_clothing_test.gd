extends SceneTree

const Rig=preload("res://wardrobe.gd")
const Gear=preload("res://equipment_data.gd")
const Studio=preload("res://sprite_studio.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	print("PASS " if ok else "FAIL ",msg)
	if not ok:failures+=1
func cloth(m:Color)->bool:return m.a>.9 and absf(m.r-.018)<.006 and absf(m.g-.28)<.006
func run()->void:
	var r:=Rig.new()
	var outfits:Array=[{"garment":"tunic","tunic":true},{"garment":"tunic","tunic":true,"hood":"cap"},{"garment":"tunic","tunic":true,"hood":"hood_down"},{"garment":"tunic","tunic":true,"hood":"hood_up"}]
	for id in Gear.GARMENTS:outfits.append({"garment":id,"tunic":true})
	outfits.append({"garment":"tunic","tunic":true,"padding_layer":"gambeson"})
	outfits.append({"garment":"tunic","tunic":true,"padding_layer":"gambeson","mail_layer":"mail"})
	outfits.append({"garment":"tunic","tunic":true,"chest":"chestplate"})
	outfits.append({"garment":"tunic","tunic":true,"chest":"reinforced_cuirass"})
	outfits.append({"garment":"tunic","tunic":true,"padding_layer":"gambeson","mail_layer":"mail","chest":"chestplate","surcoat":true,"plain_surcoat":true})
	outfits.append({"garment":"tunic","tunic":true,"padding_layer":"gambeson","mail_layer":"mail","chest":"reinforced_cuirass","surcoat":true,"plain_surcoat":true,"hood":"hood_up"})
	var base:Dictionary=Rig.DEFAULT.duplicate(true)
	base.merge({"chest":"","head":"","right_arm":"","left_arm":"","beard":false,"surcoat":false,"crest":"","hood":"","cloth":Color("793b46")},true)
	var sheet:=Image.create_empty(4*40,outfits.size()*45,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("252820"))
	var valid:=true
	var seam_ok:=true
	var direct_shape:=true
	var geometric_symmetry:=true
	for i in outfits.size():
		r.look=base.duplicate(true)
		r.look.merge(outfits[i],true)
		var mismatches:=0
		for k in range(4):
			var clip:String=["Idle","Walk","Pray","Sit"][k]
			var frame:=2 if clip=="Walk" else 0
			r.render(clip,frame,2)
			var bounds:=r.pixels.get_used_rect()
			for y in range(bounds.position.y,bounds.end.y):
				for x in range(bounds.position.x,bounds.end.x):valid=valid and r.pixels.get_pixel(x,y).a==r.relief.get_pixel(x,y).a
			var torso:=Rig.ANCHOR+Vector2i(Vector2(r.j.torso).round())
			if clip=="Idle":
				for y in range(-3,4):
					for x in range(1,9):
						var a:=r.pixels.get_pixelv(torso+Vector2i(-x,y)).a
						var b:=r.pixels.get_pixelv(torso+Vector2i(x,y)).a
						if a!=b:
							mismatches+=1
							print("Mismatch ",outfits[i]," upper relative ",Vector2i(x,y)," left ",a," right ",b)
				if bool(r.look.surcoat) and str(r.look.hood).is_empty():
					# Every inner shoulder sample on the opaque chest panel
					# must be fabric on both sides, never a plate edge.
					for y in range(-1,4):
						for x in [2,3]:seam_ok=seam_ok and cloth(r.relief.get_pixelv(torso+Vector2i(-x,y))) and cloth(r.relief.get_pixelv(torso+Vector2i(x,y)))
				if str(r.look.chest) in ["chestplate","reinforced_cuirass"] and not r.look.surcoat:
					# Standalone shoulder stamp shape mirrors around torso.
					r.sheet.fill(Color.TRANSPARENT)
					r.surface.fill(Color.TRANSPARENT)
					r.fabric=false
					r.pauldron_at(Vector2(-5.,-20.),1,false)
					r.pauldron_at(Vector2(5.,-20.),-1,false)
					for y in range(-25,-14):
						for x in range(1,10):direct_shape=direct_shape and r.sheet.get_pixelv(Rig.ANCHOR+Vector2i(-x,y)).a==r.sheet.get_pixelv(Rig.ANCHOR+Vector2i(x,y)).a
			sheet.blit_rect_mask(r.pixels,r.pixels,Rect2i(Rig.ANCHOR-Vector2i(20,40),Vector2i(40,45)),Vector2i(k*40,i*45))
		geometric_symmetry=geometric_symmetry and mismatches==0
		print("Front garment ",outfits[i]," upper silhouette differences ",mismatches)
	check(valid,"All southern clothing and layered armor states preserve native pigment/material registration")
	check(direct_shape,"Both directly southern shoulder stamps share mirrored geometry")
	check(geometric_symmetry,"All fourteen clothing/headwear/armor outfits have symmetric upper native geometry at south Idle")
	check(seam_ok,"Southern plate and surcoat share opaque fabric coverage at both inner shoulder seams")
	sheet.resize(sheet.get_width()*4,sheet.get_height()*4,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(OS.get_temp_dir().path_join("south-clothing-review.png"))==OK,"Save southern wardrobe contact sheet")
	var studio:=Studio.new()
	studio.model.look=base.duplicate(true)
	studio.model.look.merge(outfits[-2],true)
	root.add_child(studio)
	await process_frame
	studio.playing=false
	studio.clip="Idle"
	studio.motion_picker.select(studio.motion_values.find("Idle"))
	studio.heading=2
	studio.direction.select(2)
	studio.clock=0.
	studio._process(0.)
	check(studio.model.j.side==4 and studio.model.look.surcoat,"Actual Studio front-facing plate and surcoat")
	if DisplayServer.get_name()!="headless":
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("south-clothing-studio.png"))==OK,"Actual finished Studio screenshot")
	print("South clothing audit ",checks," checks, ",failures," failures")
	studio.queue_free()
	await process_frame
	quit(failures)