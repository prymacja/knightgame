extends SceneTree

const Female=preload("res://female_studio_rig.gd")
const Hair=preload("res://long_hair_art.gd")
const Store=preload("res://expedition/run_store.gd")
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
			if mat_eq(r.relief.get_pixelv(p),material):
				result[p]=r.pixels.get_pixelv(p)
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
func press(node:Node,caption:String)->bool:
	if node is Button and node.text==caption:
		node.pressed.emit()
		return true
	for child in node.get_children():
		if press(child,caption): return true
	return false
func select_row(container:Control,row:int,index:int)->void:
	var picker:OptionButton=container.get_child(row).get_child(1)
	picker.select(index)
	picker.item_selected.emit(index)

func run()->void:
	var r:=Female.new()
	r.look.hairstyle="waist_braided"
	r.look.hair_color=Color("db7034")
	var four: Array=Female.GARMENTS.keys()
	var art:=Image.create_empty(8*36,four.size()*2*44,false,Image.FORMAT_RGBA8)
	art.fill(Color("21231f"))
	var variants:=Image.create_empty(8*36,6*44,false,Image.FORMAT_RGBA8)
	variants.fill(Color("21231f"))
	var valid:=true
	var hidden_hair:=true
	var aprons:=true
	var crosses:=true
	var linings:=true
	var covered_dye:=true
	var count:=0
	for i in four.size():
		r.look.garment=four[i]
		r.look.apron=true
		for heading in range(8):
			for clip in ["Walk","Pray"]:
				r.look.hood=""
				r.look.veil=false
				r.look.hairstyle="waist_braided"
				r.render(clip,0,heading)
				var front:=heading in [0,1,2,3,4]
				var apron_pixels:=mask(r,Female.APRON_MAT)
				aprons=aprons and apron_pixels.size()>0
				if front: aprons=aprons and apron_pixels.size()>10
				else:
					var rear_waist:=roundi(float(r.j.torso.y))+Female.ANCHOR.y+7
					for p:Vector2i in apron_pixels:
						aprons=aprons and p.y<=rear_waist+2 # straps and tied bow only, no skirt panel
				if str(four[i]).begins_with("nun_") and front and clip=="Walk": crosses=crosses and mask(r,Female.PENDANT_MAT).size()>=4
				valid=valid and valid_native(r)
				var src:=Rect2i(Female.ANCHOR-Vector2i(18,38),Vector2i(36,44))
				var dst:=Vector2i(heading*36,(i*2+int(clip=="Pray"))*44)
				art.blit_rect_mask(r.pixels,r.pixels,src,dst)
				# Raised cowl must entirely suppress all length variations.
				r.look.hood="hood_up"
				r.look.hood_color=Color("625040")
				r.render(clip,0,heading)
				var hood_only:=hash(r.pixels.get_data())
				hidden_hair=hidden_hair and mask(r,Hair.MATERIAL).is_empty()
				r.look.hairstyle="shoulder"
				r.render(clip,0,heading)
				hidden_hair=hidden_hair and hood_only==hash(r.pixels.get_data())
				valid=valid and valid_native(r)
				# Veil works independently and over a raised cowl, with the
				# same pale underside despite an outer dye change.
				r.look.veil=true
				r.look.veil_color=Color(Female.VEIL_SWATCHES[5])
				r.render(clip,0,heading)
				var black:=hash(r.pixels.get_data())
				var liner:=mask(r,Female.VEIL_LINING_MAT)
				var outer:=mask(r,Female.VEIL_MAT)
				linings=linings and liner.size()>=2 and outer.size()>=8 and mask(r,Hair.MATERIAL).is_empty()
				covered_dye=covered_dye and black!=hood_only
				if str(four[i]).begins_with("nun_") and front and clip=="Walk": crosses=crosses and mask(r,Female.PENDANT_MAT).size()>=4
				r.look.veil_color=Color(Female.VEIL_SWATCHES[0])
				r.render(clip,0,heading)
				covered_dye=covered_dye and black!=hash(r.pixels.get_data()) and liner==mask(r,Female.VEIL_LINING_MAT)
				valid=valid and valid_native(r)
				count+=1
	check(count==four.size()*16 and valid,"All outfits, apron, cowl and veil combinations preserve binary native material coverage in eight headings and both motions")
	check(aprons,"White apron has front bib and panel, with only thin straps and tied waist visible from rear")
	check(hidden_hair,"Raised cowl completely suppresses shoulder and waist braided hair in every heading and motion")
	check(linings and covered_dye,"Veil covers raised cowl and retains identical white underside while outer fabric dyes change")
	check(crosses,"Nun cross stays visible over apron and layered headwear in all frontal/profile standing headings")
	# Show all layers in a second directional sheet using the actual native
	# renderer: generic apron+veil, then black/brown/white habit variants.
	var looks:=[{"garment":"medieval_dress","apron":true,"hood":"","veil":false},{"garment":"medieval_dress","apron":true,"hood":"","veil":true},{"garment":"medieval_dress","apron":true,"hood":"hood_up","veil":true},{"garment":"nun_habit_black","apron":true,"hood":"hood_up","veil":true},{"garment":"nun_habit_brown","apron":true,"hood":"hood_up","veil":true},{"garment":"nun_habit_white","apron":true,"hood":"hood_up","veil":true}]
	r.look.veil_color=Color("393735")
	for i in looks.size():
		r.look.merge(looks[i],true)
		r.look.hood_color=Color("292824") if i>=3 else Color("625040")
		for heading in range(8):
			r.render("Walk",0,heading)
			var src:=Rect2i(Female.ANCHOR-Vector2i(18,38),Vector2i(36,44))
			variants.blit_rect_mask(r.pixels,r.pixels,src,Vector2i(heading*36,i*44))
	for pair in [[art,"female-apron-habits-contact.png"],[variants,"female-cowl-veil-contact.png"]]:
		var img:Image=pair[0]
		img.resize(img.get_width()*3,img.get_height()*3,Image.INTERPOLATE_NEAREST)
		check(img.save_png(OS.get_temp_dir().path_join(pair[1]))==OK,"Native directional sheet: "+pair[1])
	# Real application entry point and detached Test stage.
	change_scene_to_file("res://game_flow.tscn")
	await process_frame
	await process_frame
	var flow=current_scene
	flow.open_destination("expedition")
	await process_frame
	var demo=flow.active
	demo.store.directory="user://female-clothing-audit-"+str(Time.get_ticks_usec())
	demo.seed_text="42"
	demo._start_run()
	demo._enter_floor(0)
	await process_frame
	var live=demo.stage
	# Clean actual Studio screenshot in this temporary test process only.
	live.crt=false
	demo.pause_stage()
	var old_profile:Dictionary=Store.export_inventory(demo.inventory).duplicate(true)
	var old_player:Vector2=live.player
	demo._open_settings(true)
	var menu=flow.tuning
	menu.open_studio()
	await process_frame
	var studio=menu.studio
	studio._set_body_type("female")
	studio.playing=false
	studio.heading=2
	studio.direction.select(2)
	studio.clock=0.
	var body=studio.layer_selectors["female_body"]
	var head=studio.layer_selectors["female_head"]
	body.select_layer("garment","medieval_dress")
	body.select_layer("apron",true)
	studio.motion_picker.select(studio.motion_values.find("Idle"))
	studio.motion_picker.item_selected.emit(studio.motion_values.find("Idle"))
	studio._process(0.)
	await capture("female-apron-studio.png")
	body.select_layer("garment","nun_habit_black")
	head.select_layer("veil",true)
	studio._process(0.)
	await capture("female-nun-veil-studio.png")
	head.select_layer("hood","hood_up")
	head.select_dye("hood_color",Color("292824"))
	studio._process(0.)
	await capture("female-nun-studio.png")
	studio.heading=6
	studio.direction.select(6)
	studio._process(0.)
	await capture("female-nun-rear-studio.png")
	studio.heading=2
	studio.direction.select(2)
	studio._process(0.)
	check(studio.female_model.look.apron and studio.female_model.look.hood=="hood_up" and studio.female_model.look.veil and studio.female_model.look.garment=="nun_habit_black","Actual Studio selectors independently equip apron, raised cowl, veil and black habit")
	check(mask(studio.female_model,Female.PENDANT_MAT).size()>=4,"Visible pendant on actual selected apron and habit")
	var assembled:Dictionary=studio.female_model.look.duplicate(true)
	check(press(studio,"Test"),"Actual Studio Test button launches detached preview")
	await process_frame
	var area=menu.studio_test
	area.set_physics_process(false)
	check(area.female and area.preview_model!=studio.female_model and area.preview_model.look==assembled,"Detached stage copies exact female outfit")
	var idle_position:Vector2=area.player
	var first_idle_frame:int=area.pose_frame
	area.advance_preview(.4,Vector2.ZERO,false,false)
	check(area.pose_clip=="Idle" and area.player==idle_position and area.pose_frame!=first_idle_frame,"Detached Test starts actual stationary Idle and advances breathing without moving")
	await capture("female-nun-test-idle.png")
	for i in range(12): area.advance_preview(1./60.,Vector2(1.,1.),false,false)
	check(area.pose_clip=="Walk","Outfit walks in Test stage")
	await capture("female-nun-test-walk.png")
	var stopped:Vector2=area.player
	area.advance_preview(.2,Vector2.ZERO,false,false)
	check(area.pose_clip=="Idle" and area.player==stopped,"Stopping a female walk transitions to stationary Idle")
	area._unhandled_input(_key(KEY_C))
	area.advance_preview(1./60.,Vector2.ZERO,false,false)
	check(area.pose_clip=="Pray","Outfit kneels in Test stage")
	await capture("female-nun-test-pray.png")
	area._unhandled_input(_key(KEY_C))
	area.advance_preview(.2,Vector2.ZERO,false,false)
	check(area.pose_clip=="Idle" and area.player==stopped,"Finishing prayer resumes actual female Idle")
	check(Store.export_inventory(demo.inventory)==old_profile and live.player==old_player,"Actual detached preview leaves live player and inventory unchanged")
	check(press(area,"Return to Studio"),"Actual Return to Studio works")
	await process_frame
	check(menu.studio==studio and studio.female_model.look==assembled,"Studio retains assembled apron, veil, cowl and habit on return")
	print("Female clothing audit ",checks," checks, ",failures," failures")
	quit(failures)

func _key(code:int)->InputEventKey:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	return e
