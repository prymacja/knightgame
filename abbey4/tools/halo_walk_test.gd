extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Art=preload("res://angel_art.gd")
const Devotion=preload("res://devotional_pose.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
class Traced extends "res://wardrobe.gd":
	var head_img:Image
	var halo_img:Image
	var omit_far:=false
	var far_front:=false
	var far_calls:=0
	func paint_head()->void:
		var old:=pixels.duplicate();var old_mat:=relief.duplicate()
		pixels.fill(Color.TRANSPARENT);relief.fill(Color.TRANSPARENT)
		super()
		head_img=pixels.duplicate()
		pixels.copy_from(old);relief.copy_from(old_mat)
		super()
	func draw_angel_halo(front:bool)->void:
		if not Art.active(look) or Art.halo_front(j.fore)!=front:return
		var old:=pixels.duplicate();var old_mat:=relief.duplicate()
		pixels.fill(Color.TRANSPARENT);relief.fill(Color.TRANSPARENT)
		super(front)
		halo_img=pixels.duplicate()
		pixels.copy_from(old);relief.copy_from(old_mat)
		super(front)
	func arm(side:int,front:bool,plate:bool,undercoat:=false)->void:
		if j.clip=="Walk" and absf(j.fore.x)>.6 and j.fore.y>.3 and j.right.y*side<-.3 and primary=="" and secondary=="":
			far_calls+=1;far_front=far_front or front
			if omit_far:return
		super(side,front,plate,undercoat)

var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24:printerr("FAIL "+msg)
func setup(r,body:String,armor:bool)->void:
	r.look=Rig.DEFAULT.duplicate(true)
	r.look.merge({"angel":body=="angel","cynocephalus":body=="cynocephalus","skeleton":body=="skeleton","head":"helmet" if armor else "","chest":"chestplate" if armor else "","tunic":true,"right_arm":"","left_arm":"","hair":true,"beard":false},true)
func signature(img:Image,pivot:Vector2)->Array:
	var rect:=img.get_used_rect()
	return [rect.position-Vector2i(pivot),rect.size,img.get_region(rect).get_data()]
func diff(a:Image,b:Image)->int:
	var count:=0
	var box:=a.get_used_rect().merge(b.get_used_rect())
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			if a.get_pixel(x,y)!=b.get_pixel(x,y):count+=1
	return count
func run()->void:
	var r:=Traced.new()
	var sheet:=Image.create_empty(8*88,8*4*64,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("#302e27"))
	for type_index in 4:
		var body:String=["male","cynocephalus","skeleton","angel"][type_index]
		setup(r,body,false)
		var omitted:=Traced.new();setup(omitted,body,false);omitted.omit_far=true
		for h in 8:
			var head_sig:Array=[];var halo_sig:Array=[]
			for f in 8:
				r.far_calls=0;r.far_front=false
				r.render("Walk",f,h)
				check(r.pixels.get_used_rect()==r.relief.get_used_rect(),"Registered walking pigment/material")
				if h in [1,3]:
					omitted.render("Walk",f,h)
					var visible:=diff(r.pixels,omitted.pixels)
					check(r.far_calls==1 and not r.far_front and visible<25,"Far shoulder obscured in %s heading %d frame %d; %d visible pixels"%[body,h,f,visible])
				if body=="angel":
					var pivot:Vector2=Vector2(Rig.ANCHOR)+Vector2(r.j.neck).round()
					var hs:=signature(r.head_img,pivot);var ds:=signature(r.halo_img,pivot)
					if f==0:head_sig=hs;halo_sig=ds
					check(hs==head_sig and ds==halo_sig,"Exact rigid head and disc translation heading %d frame %d"%[h,f])
				sheet.blend_rect(r.pixels,Rect2i(Rig.ANCHOR-Vector2i(44,55),Vector2i(88,64)),Vector2i(h*88,(type_index*8+f)*64))
	for outfit in [false,true]:
		setup(r,"angel",outfit)
		for h in 8:
			for motion in ["Idle","Guard","Across","Jab","Jump","Fall","WingFlap","Sit","Pray","SignCross","KneelingCross","Prostration"]:
				var n:int=Devotion.CLIPS.get(motion,Art.CLIPS.get(motion,Rig.REST_CLIPS.get(motion,Rig.CLIPS.get(motion,1))))
				for f in [0,n/2,n-1] if motion!="Prostration" else range(n):
					r.render(motion,int(f),h)
					check(r.head_img!=null and r.halo_img!=null and r.pixels.get_used_rect()==r.relief.get_used_rect(),"Actual action head/halo coverage")
					# Verify the pre-occlusion halo is registered to precisely
					# the head's native local pivot and (for bow) rigid warp.
					var source:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
					source.fill(Color.TRANSPARENT)
					var material:=source.duplicate()
					Art.paint_halo(source,material,Rig.ANCHOR,r.j.neck,r.j.fore,r.mirror)
					if r.j.has("bow"):Devotion.warp(source,material,Rig.ANCHOR,r.j.bow,true)
					check(source.get_data()==r.halo_img.get_data(),"Exact native halo attachment "+motion)
	check(sheet.save_png(OS.get_temp_dir().path_join("halo-walk-final.png"))==OK,"Native halo contact sheet saved in platform temp")
	var studio:=Studio.new()
	root.add_child(studio);await process_frame
	var idx:int=studio.entity_values.find("angel")
	studio.body_picker.select(idx);studio.body_picker.item_selected.emit(idx)
	for hand:String in ["right_arm","left_arm"]:
		var picker:OptionButton=studio.options[hand]
		var item_index:int=studio.option_values[hand].find("")
		picker.select(item_index);picker.item_selected.emit(item_index)
	var area:=Area.new()
	area.configure_preview(studio.model,"angel",{})
	root.add_child(area);area.set_physics_process(false)
	for i in 12:area.advance_preview(1./60.,Vector2(1,1).normalized(),false,false)
	check(area.pose_clip=="Walk" and area.preview_model.look.angel,"Actual detached Angel walking")
	if DisplayServer.get_name()!="headless":
		area.queue_redraw()
		await process_frame;await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OS.get_temp_dir().path_join("halo-walk-actual.png"))==OK,"Actual detached test screenshot")
	area.queue_free();studio.queue_free()
	print("Halo walk: ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
