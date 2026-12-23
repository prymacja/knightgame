extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Pole=preload("res://pole_weapon_art.gd")
const Gear=preload("res://equipment_data.gd")
const Blade=preload("res://blade.gd")
const Icons=preload("res://item_icons.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
func _initialize()->void:run.call_deferred()
func solid_count(image:Image)->int:
	var n:=0
	var bb:=image.get_used_rect()
	for y in range(bb.position.y,bb.end.y):
		for x in range(bb.position.x,bb.end.x):
			if image.get_pixel(x,y).a>.0:n+=1
	return n
func head_count(image:Image)->int:
	var n:=0
	for b in image.get_data():
		if b!=0:n+=1
	return n
func aligned(r:Rig)->bool:
	var bounds:=r.pixels.get_used_rect()
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if (r.pixels.get_pixel(x,y).a>0.)!=(r.relief.get_pixel(x,y).a>0.):return false
	return bounds.position.x>0 and bounds.position.y>0 and bounds.end.x<r.pixels.get_width() and bounds.end.y<r.pixels.get_height()
func crop_at(r:Rig,target:Image,row:int,heading:int,show_trail:=false)->void:
	var a:=r.pixels
	if show_trail:
		a=r.sweep_pigments.duplicate() as Image
		a.blend_rect(r.pixels,Rect2i(Vector2i.ZERO,r.pixels.get_size()),Vector2i.ZERO)
	var rect:=Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(68,85),Vector2i(136,150))
	target.blit_rect_mask(a,a,rect,Vector2i(heading*136,row*150))
func snap(path:String,filename:String)->void:
	if DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(path.path_join(filename+".png"))==OK,"Actual Studio frame capture")
func run()->void:
	var r:=Rig.new()
	var icons:=Icons.new()
	var contact:=Image.create_empty(8*136,8*150,false,Image.FORMAT_RGBA8)
	contact.fill(Color("242420"))
	var timing:=Time.get_ticks_msec()
	for item in ["halberd","battle_axe"]:
		var idx:int=["halberd","battle_axe"].find(item)
		var icon:=Pole.icon_image(item)
		var rect:=icon.get_used_rect()
		check(rect.position.x>=1 and rect.position.y>=1 and rect.end.x<=31 and rect.end.y<=31,"EQ native icon no clipping "+item)
		check(rect.size.x>=(23 if item=="halberd" else 20) and rect.size.y>=(23 if item=="halberd" else 19) and solid_count(icon)>65,"EQ icon fills slot "+item)
		check(item in Gear.HANDS,"Registered hand selector "+item)
		var tex:=icons.icon(item)
		check(tex!=null and tex.get_image().get_data()==icon.get_data(),"Actual EQ icon is identical to authored native pixels "+item)
		for hand in [false,true]:
			for heading in 8:
				r.look=Rig.DEFAULT.duplicate()
				r.look.tunic=true
				r.look.right_arm="plain_wooden_shield" if hand else item
				r.look.left_arm=item if hand else "plain_wooden_shield"
				for clip in ["Idle","Walk","Guard","AtEase","Jump","Fall","Across","Reverse","Rise","RiseReverse","FallCut","FallReverse","AirAcross","AirReverse","AirRise","AirRiseReverse","AirFallCut","AirFallReverse"]:
					var frame:=6 if clip.trim_prefix("Air") in Blade.CLIPS else 0
					r.render(clip,frame,heading)
					check(r.primary==item and r.mirror==hand,"Correct weapon hand %s %s %s %s"%[item,hand,heading,clip])
					check(aligned(r),"Pigment/material native alignment %s %s %s %s"%[item,hand,heading,clip])
					if clip=="AtEase":
						var pose:Dictionary=r.primary_arm_pose
						check(pose.has("ground") and pose.grip.distance_to(pose.elbow)<16. and pose.elbow.distance_to(pose.shoulder)<16.,"Planted rested pose "+item)
						var ground:Vector2=pose.ground
						if item=="halberd":
							check(absf(pose.axis.length()-Rig.SPEAR_STAB_LENGTH)<.001 and pose.held_anchor+Vector2.DOWN*8.==pose.ground,"Halberd shaft has the same length and its butt sits on the floor")
						if hand:ground.x=-ground.x-1.
						check(r.pixels.get_pixelv(Rig.ANCHOR+Vector2i(ground.round())).a>0.,"Native ground contact "+item)
						var axis:Vector2=pose.axis/(1.42 if item=="halberd" else .88)
						r.sheet.fill(Color.TRANSPARENT);r.surface.fill(Color.TRANSPARENT)
						r.held(item,pose.held_anchor,axis,false)
						check(r.sheet.get_used_rect().end.y<=Rig.ANCHOR.y+roundi(ground.y)+1,"Cutting corner or shaft butt stops exactly on ground plane")
						if not hand:crop_at(r,contact,idx*4+1,heading)
					if clip in ["Idle","Walk","Guard","Jump"]:
						var carried:Vector2=r.primary_arm_pose.axis.normalized()
						check(carried.orthogonal().y*r.axe_edge_side(carried)>=-.01,"Resting cutting edge points down across both hands and all orientations")
					if clip=="Idle" and not hand:crop_at(r,contact,idx*4,heading)
					if clip.trim_prefix("Air") in Blade.CLIPS:
						var pose:Dictionary=r.primary_arm_pose
						var cells:=r.weapon_head_pixels(item,pose.grip+pose.axis,pose.axis.normalized())
						var side:=r.axe_edge_side(pose.axis.normalized())
						var dominant:=0
						var wrong:=0
						for pos:Vector2i in cells:
							var projection:float=(Vector2(pos)-Vector2(pose.grip)-Vector2(pose.axis)).dot(Vector2(pose.axis).normalized().orthogonal())*side
							if projection>2.:dominant+=1
							if projection< -2.:wrong+=1
						check(dominant>(12 if item=="halberd" else 18) and wrong<=3,"Single cutting edge aligned toward motion "+item)
						check(r.tip_only_sweep and not r.split_sword_sweep and solid_count(r.sweep_pigments)>0,"Head-only native sweep "+item)
						var motion:=r.tip_motion_regions(5,6)
						check(motion!=null and head_count(motion)>30,"Large exact motion mask "+item)
						var matches:=0
						for pos:Vector2i in cells:
							var at:=Rig.ANCHOR+pos
							if hand:at.x=r.spark.get_width()-1-at.x
							if motion.get_pixelv(at).r>0.:matches+=1
						check(matches>=cells.size()*.8,"Held head matches final chronological sample %s %s %s %s (%d/%d)"%[item,hand,heading,clip,matches,cells.size()])
						if clip=="Across" and not hand:crop_at(r,contact,idx*4+2,heading,true)
				if item=="halberd":
					var aim:=Vector2.from_angle(heading*TAU/8.+.11)
					r.render("Jab",7,heading,0.,aim)
					var actual:Vector2=r.primary_arm_pose.axis.normalized()
					if hand:actual.x=-actual.x
					check(actual.dot(aim)>.999 and absf(r.primary_arm_pose.axis.length()-Rig.SPEAR_STAB_LENGTH)<.01,"Continuous halberd thrust, fixed length")
					check(aligned(r) and solid_count(r.spark)>0,"Jab pigment and contact")
					if not hand:crop_at(r,contact,idx*4+3,heading,true)
				else:
					r.charged_mace=true
					r.render("FallCut",9,heading)
					check(r.tip_only_sweep and solid_count(r.sweep_pigments)>solid_count(r.spark),"Charged axe uses broader wake only")
					if not hand:crop_at(r,contact,idx*4+3,heading,true)
					r.charged_mace=false
	# The complete head-only slash collision area and visible pigment
	# must both exceed the ordinary narrow spear-head sweep.
	for heading in 8:
		var areas:Dictionary={}
		var inks:Dictionary={}
		for weapon in ["spear","halberd","battle_axe"]:
			r.look=Rig.DEFAULT.duplicate();r.look.right_arm=weapon;r.look.left_arm="shield"
			r.render("Across",9,heading)
			areas[weapon]=head_count(r.tip_motion_regions(3,9))
			inks[weapon]=solid_count(r.sweep_pigments)
		for weapon in ["halberd","battle_axe"]:
			check(areas[weapon]>areas.spear,"Slash contact area larger than spear %s %s: %s"%[weapon,heading,areas])
			check(inks[weapon]>inks.spear,"Slash trail larger than spear %s %s: %s"%[weapon,heading,inks])
	# Torch masks follow the same head, not trailing tongues.
	r.look=Rig.DEFAULT.duplicate();r.look.right_arm="torch";r.look.left_arm="shield"
	r.render("Across",7,0)
	check(r.tip_only_sweep and r.tip_motion_regions(6,7)!=null,"Torch slash chronological head contact")
	check(r.mace_impact_ink(100)!=null,"Torch supports frozen first-contact ink")
	var path:=OS.get_temp_dir().path_join("knightgame-pole-weapons")
	DirAccess.make_dir_recursive_absolute(path)
	contact.save_png(path.path_join("native-turnarounds.png"))
	var sheet:=Image.create_empty(64,32,false,Image.FORMAT_RGBA8)
	for item in ["halberd","battle_axe"]:sheet.blit_rect(Pole.icon_image(item),Rect2i(0,0,32,32),Vector2i(32*["halberd","battle_axe"].find(item),0))
	sheet.resize(512,256,Image.INTERPOLATE_NEAREST)
	sheet.save_png(path.path_join("eq-icons.png"))
	if DisplayServer.get_name()!="headless":
		var studio=preload("res://sprite_studio.gd").new()
		studio.model.look=Rig.DEFAULT.duplicate()
		studio.model.look.tunic=true
		root.add_child(studio)
		await process_frame
		await process_frame
		studio.playing=false
		for item in ["halberd","battle_axe"]:
			var weapon_index:int=studio.option_values.right_arm.find(item)
			check(weapon_index>=0,"Actual Studio selector has "+item)
			studio.options.right_arm.select(weapon_index)
			studio.options.right_arm.item_selected.emit(weapon_index)
			var shield_index:int=studio.option_values.left_arm.find("plain_wooden_shield")
			studio.options.left_arm.select(shield_index)
			studio.options.left_arm.item_selected.emit(shield_index)
			studio.heading=0;studio.direction.select(0)
			for motion in ["Idle","Across","AtEase"]:
				var motion_index:int=studio.motion_values.find(motion)
				studio.motion_picker.select(motion_index)
				studio.motion_picker.item_selected.emit(motion_index)
				studio.clock=6. if motion=="Across" else 0.
				studio._process(0.)
				check(studio.model.primary==item and studio.model.j.clip==motion,"Actual Studio "+item+" "+motion)
				await snap(path,"studio-"+item+"-"+motion)
		studio.queue_free()
	print("Pole weapon native audit %d checks; failures %d; time %d ms; %s"%[checks,failures,Time.get_ticks_msec()-timing,path])
	quit(failures)