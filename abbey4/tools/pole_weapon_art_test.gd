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
	var carry_contact:=Image.create_empty(8*96,8*100,false,Image.FORMAT_RGBA8)
	carry_contact.fill(Color("242420"))
	var timing:=Time.get_ticks_msec()
	for item in ["halberd","battle_axe"]:
		var idx:int=["halberd","battle_axe"].find(item)
		var icon:=Pole.icon_image(item)
		var rect:=icon.get_used_rect()
		check(rect.position.x>=1 and rect.position.y>=1 and rect.end.x<=31 and rect.end.y<=31,"EQ native icon no clipping "+item)
		check(rect.size.x>=(23 if item=="halberd" else 16) and rect.size.y>=(23 if item=="halberd" else 14) and solid_count(icon)>(65 if item=="halberd" else 50),"EQ icon fills slot "+item)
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
					if clip=="Fall":
						var armed_fall:=r.pixels.get_data()
						var equipped:=r.look.duplicate(true)
						check(r.primary.is_empty() and r.secondary.is_empty() and not r.mirror,"Death releases both hands without reflecting the body")
						r.look.right_arm=""
						r.look.left_arm=""
						r.render(clip,frame,heading)
						check(armed_fall==r.pixels.get_data(),"Released equipment cannot appear on death pose")
						r.look=equipped
						r.render("Idle",0,heading)
						check(r.primary==item and r.mirror==hand,"Original weapon hand returns on Idle")
						r.render(clip,frame,heading)
					else:check(r.primary==item and r.mirror==hand,"Correct weapon hand %s %s %s %s"%[item,hand,heading,clip])
					check(aligned(r),"Pigment/material native alignment %s %s %s %s"%[item,hand,heading,clip])
					if clip=="AtEase":
						var pose:Dictionary=r.primary_arm_pose
						check(pose.has("ground") and pose.grip.distance_to(pose.elbow)<16. and pose.elbow.distance_to(pose.shoulder)<16.,"Planted rested pose "+item)
						var ground:Vector2=pose.ground
						if item=="halberd":
							check(absf(pose.axis.length()-Rig.SPEAR_STAB_LENGTH)<.001 and pose.held_anchor+Vector2.DOWN*Rig.POLE_BUTT_LENGTH==pose.ground,"Halberd shaft has the same length and its butt sits on the floor")
						if hand:ground.x=-ground.x-1.
						check(r.pixels.get_pixelv(Rig.ANCHOR+Vector2i(ground.round())).a>0.,"Native ground contact "+item)
						var offset:Vector2=pose.axis
						var axis:Vector2=(offset+offset.normalized()*Rig.POLE_GRIP_SHIFT)/1.42 if item=="halberd" else offset/Rig.AXE_HAFT_SCALE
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
	check(absf((26.*Rig.AXE_HAFT_SCALE+Rig.AXE_BUTT_LENGTH+float(Pole.AXE_FORWARD))/(26.*.88+7.)-.75)<.02,"Axe shortened by one quarter with unchanged steel head")
	check(Rig.AXE_BUTT_LENGTH>=6. and Rig.AXE_BUTT_LENGTH>26.*Rig.AXE_HAFT_SCALE*.4,"Balanced grip leaves roughly one third of wooden haft behind the hand")
	# The relaxed carry comes from one physical pitch, not a tilted sword
	# frame. Audit every walk/idle frame and both transitions into each cut.
	for hand in [false,true]:
		for heading in 8:
			r.look=Rig.DEFAULT.duplicate()
			r.look.tunic=true
			r.look.right_arm="plain_wooden_shield" if hand else "battle_axe"
			r.look.left_arm="battle_axe" if hand else "plain_wooden_shield"
			for clip in ["Idle","Walk","Jump"]:
				for frame in Rig.CLIPS[clip]:
					r.render(clip,frame,heading)
					var pose:Dictionary=r.primary_arm_pose
					var axis:Vector2=pose.axis
					var fore:Vector2=r.j.fore
					var expected:=Vector2(fore.x*cos(Rig.AXE_CARRY_PITCH),fore.y*.51*cos(Rig.AXE_CARRY_PITCH)-sin(Rig.AXE_CARRY_PITCH))*26.*Rig.AXE_HAFT_SCALE
					check(axis.is_equal_approx(expected),"Fixed pitch and true directional projection of axe carry")
					if heading in [0,4]:check(absf(axis.y/axis.x)<.2,"Side-view weapon is almost horizontal")
					r.sheet.fill(Color.TRANSPARENT);r.surface.fill(Color.TRANSPARENT)
					r.held("battle_axe",pose.grip,axis/Rig.AXE_HAFT_SCALE,false)
					check(r.sheet.get_used_rect().end.y<=Rig.ANCHOR.y,"Entire carried axe clear of ground in %s hand %s heading %s frame %s"%[clip,hand,heading,frame])
					var heel:=Rig.ANCHOR+Vector2i((Vector2(pose.grip)-axis.normalized()*Rig.AXE_BUTT_LENGTH).round())
					check(r.sheet.get_pixelv(heel).a>0.,"Six native pixels of shaft behind grip")
			for clip in Blade.CLIPS:
				for frame in [0,13]:
					r.render(clip,frame,heading)
					var carry:Vector2=r.axe_carry_axis(r.j.fore)*Rig.AXE_HAFT_SCALE
					check(r.primary_arm_pose.axis.is_equal_approx(carry),"Cut returns to matching carry, no visual snap")
					check(carry.normalized().orthogonal().y*r.axe_edge_side(carry.normalized())>=-.01,"Blade remains down at start/end of swing")
	# End-on axes collapse to steel thickness; the lower cutting edge cannot
	# become a wide lateral wing. Audit the actual authored head cell map.
	for left in [false,true]:
		for heading in 8:
			for item in ["battle_axe","mace","spear","halberd"]:
				r.look=Rig.DEFAULT.duplicate()
				r.look.tunic=true
				r.look.right_arm="plain_wooden_shield" if left else item
				r.look.left_arm=item if left else "plain_wooden_shield"
				for clip in ["Idle","Walk","Guard"]:
					r.render(clip,0,heading)
					var pose:Dictionary=r.primary_arm_pose
					if clip=="Idle":
						var crop:=Rect2i(Rig.ANCHOR-Vector2i(48,76),Vector2i(96,100))
						var row: int=["battle_axe","mace","spear","halberd"].find(item)*2+int(left)
						carry_contact.blit_rect_mask(r.pixels,r.pixels,crop,Vector2i(heading*96,row*100))
					var offset:Vector2=pose.axis
					var tip:Vector2=pose.grip+offset
					var dir:=offset.normalized()
					var axis:=offset/Rig.AXE_HAFT_SCALE if item=="battle_axe" else offset/Rig.MACE_HAFT_SCALE if item=="mace" else (offset+dir*Rig.POLE_GRIP_SHIFT)/1.42
					var tail:=Rig.AXE_BUTT_LENGTH if item=="battle_axe" else Rig.MACE_BUTT_LENGTH if item=="mace" else Rig.POLE_BUTT_LENGTH
					r.sheet.fill(Color.TRANSPARENT);r.surface.fill(Color.TRANSPARENT)
					r.held(item,pose.grip,axis,false)
					var heel:=Rig.ANCHOR+Vector2i((Vector2(pose.grip)-dir*tail).round())
					check(r.sheet.get_pixelv(heel).a>0.,"Visible raw shaft endpoint behind hand")
					if item in ["spear","halberd"]:check(absf(offset.length()+tail-56.0928)<.01,"Pole reach plus aft shaft preserves original total length")
					if item in ["battle_axe","mace"]:
						var profile:=heading in [0,4]
						if profile:check(absf(dir.y)<.2,"Profile axe/mace carry nearly horizontal")
						if heading in [2,6]:check(absf(dir.x)<.001,"North/south blunt carry points nearly straight")
					if item=="battle_axe":
						var cells:=r.weapon_head_pixels(item,tip,dir)
						var min_x:=1000;var max_x:=-1000;var max_y:=-1000
						for pos:Vector2i in cells:
							min_x=mini(min_x,pos.x);max_x=maxi(max_x,pos.x);max_y=maxi(max_y,pos.y)
						check(float(max_y)-tip.y>=2.,"Cutting edge always appears below projected socket")
						if heading in [2,6]:check(max_x-min_x<=2,"Axial axe plate foreshortens to native edge thickness, no lateral blade")
	# Long polearms must no longer fold to a stub while rotating from the
	# shifted-hand carry. These are real rendered startup/recovery frames.
	for left in [false,true]:
		for heading in 8:
			for item in ["spear","halberd"]:
				r.look=Rig.DEFAULT.duplicate()
				r.look.right_arm="plain_wooden_shield" if left else item
				r.look.left_arm=item if left else "plain_wooden_shield"
				for clip in ["Across","FallReverse"]:
					for frame in [0,1,2,10,12,13]:
						r.render(clip,frame,heading)
						var length:float=r.primary_arm_pose.axis.length()+Rig.POLE_BUTT_LENGTH
						check(length>35. and (frame not in [0,13] or absf(length-56.0928)<.01),"Projected polearm remains coherent from carry through windup/recovery")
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
		# The shorter axe has a tighter arc; its head itself is wider than
		# the spear and all chronological contacts remain its exact pixels.
		check(areas.halberd>areas.spear and inks.halberd>inks.spear,"Halberd broad slash remains larger than spear")
		check(areas.battle_axe>300 and inks.battle_axe>180,"Short axe retains a substantial real sweep and matching visible trail")
		var unit:=Vector2.from_angle(heading*TAU/8.)
		var spear_cells:=r.spear_head_cells(Vector2.ZERO,unit)
		var axe_cells:=Pole.head_cells("battle_axe",Vector2.ZERO,unit,1.)
		check(axe_cells.size()>spear_cells.size()*2,"Short axe retains a much broader physical striking head than spear")
	# Torch masks follow the same head, not trailing tongues.
	r.look=Rig.DEFAULT.duplicate();r.look.right_arm="torch";r.look.left_arm="shield"
	r.render("Across",7,0)
	check(r.tip_only_sweep and r.tip_motion_regions(6,7)!=null,"Torch slash chronological head contact")
	check(r.mace_impact_ink(100)!=null,"Torch supports frozen first-contact ink")
	var path:=OS.get_temp_dir().path_join("knightgame-pole-weapons")
	DirAccess.make_dir_recursive_absolute(path)
	contact.save_png(path.path_join("native-turnarounds.png"))
	carry_contact.save_png(path.path_join("carry-turnarounds-all-native.png"))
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
		# Actual menu screenshots of the user-highlighted axial and diagonal views.
		var cases:=[ ["battle_axe",false,2,"south"], ["battle_axe",false,6,"north"], ["battle_axe",false,7,"northeast"], ["battle_axe",true,5,"northwest"], ["mace",false,6,"north"], ["mace",false,0,"east"], ["spear",false,0,"east"], ["halberd",false,0,"east"] ]
		for sample in cases:
			var hand:bool=sample[1]
			var right:String="plain_wooden_shield" if hand else sample[0]
			var left:String=sample[0] if hand else "plain_wooden_shield"
			for pair in [["right_arm",right],["left_arm",left]]:
				var index:int=studio.option_values[pair[0]].find(pair[1])
				studio.options[pair[0]].select(index)
				studio.options[pair[0]].item_selected.emit(index)
			var idle:int=studio.motion_values.find("Idle")
			studio.motion_picker.select(idle)
			studio.motion_picker.item_selected.emit(idle)
			studio.heading=int(sample[2]);studio.direction.select(int(sample[2]))
			studio.clock=0.
			studio._process(0.)
			check(studio.model.primary==sample[0] and studio.model.mirror==hand,"Final Studio perspective case")
			await snap(path,"carry-%s-%s-%s"%[sample[0],"left" if hand else "right",sample[3]])
		studio.queue_free()
	print("Pole weapon native audit %d checks; failures %d; time %d ms; %s"%[checks,failures,Time.get_ticks_msec()-timing,path])
	quit(failures)