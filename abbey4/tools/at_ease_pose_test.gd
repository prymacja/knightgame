extends SceneTree
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(what)
func _initialize()->void:run.call_deferred()
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var path:=OS.get_temp_dir().path_join("knightgame-atease")
	DirAccess.make_dir_recursive_absolute(path)
	root.get_texture().get_image().save_png(path.path_join(name+".png"))
func run()->void:
	var r:=Rig.new()
	var sheet:=Image.create_empty(8*46,6*66,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("21231f"))
	for weapon in ["sword","mace","spear"]:
		for left in [false,true]:
			for heading in 8:
				for armor in [false,true]:
					r.look=Rig.DEFAULT.duplicate()
					r.look.head="nasal" if armor else ""
					r.look.chest="chestplate" if armor else ""
					r.look.tunic=true
					r.look.right_arm="plain_wooden_shield" if left else weapon
					r.look.left_arm=weapon if left else "plain_wooden_shield"
					r.render("AtEase",0,heading)
					var p:Dictionary=r.primary_arm_pose
					var actual:Vector2=p.ground
					if left:actual.x=-actual.x-1.
					var foot:=Vector2i(Rig.ANCHOR)+Vector2i(actual.round())
					check(r.j.clip=="AtEase" and not r.j.cut and not r.j.guard and not r.j.walk,"Standing noncombat pose")
					check(absf(p.axis.x)<.001 and (p.axis.y<0. if weapon=="spear" else p.axis.y>0.),"Straight vertical weapon geometry")
					var expected:=Rig.SPEAR_STAB_LENGTH if weapon=="spear" else Rig.EASE_SWORD_PROJECTION if weapon=="sword" else 26.*Rig.MACE_HAFT_SCALE
					check(absf(p.axis.length()-expected)<.01 and absf(p.physical_length-(Rig.SWORD_STAB_LENGTH if weapon=="sword" else expected))<.01,"Physical weapon length retained in depth projection")
					check(r.pixels.get_pixelv(foot).a>0.,"Visible planted contact %s hand=%s heading=%s armor=%s"%[weapon,left,heading,armor])
					check(p.grip.distance_to(p.elbow)<13. and p.elbow.distance_to(p.shoulder)<13.,"Bent anatomical arm segments")
					var same:=true
					var bounds:=r.pixels.get_used_rect()
					for y in range(bounds.position.y,bounds.end.y):
						for x in range(bounds.position.x,bounds.end.x):
							if (r.pixels.get_pixel(x,y).a>0.)!=(r.relief.get_pixel(x,y).a>0.):same=false
					check(same and bounds.position.y>0 and bounds.end.y<162,"Native pigment/material alignment and no clipping")
					var affected:bool=(not left and heading==5) or (left and heading==7)
					check(p.far_rear==affected,"Only the anatomically far rear diagonal uses tucked planting")
					if affected:
						var actual_foot:Vector2=r.ease_foot_contact(1)
						check(p.ground.distance_to(actual_foot)<=2.2 and ((Vector2(p.ground)-actual_foot).dot(r.j.fore)>0. if weapon=="spear" else p.ground.y>=actual_foot.y),"Far rear weapon planted at actual foot, not behind its heel")
						var axis:Vector2=p.axis
						if weapon=="spear":axis=(axis+axis.normalized()*Rig.POLE_GRIP_SHIFT)/1.42
						elif weapon=="mace":axis/=Rig.MACE_HAFT_SCALE
						r.sheet.fill(Color.TRANSPARENT)
						r.surface.fill(Color.TRANSPARENT)
						r.held(weapon,p.held_anchor,axis,true)
						var ink:=r.sheet.duplicate() as Image
						if left:ink.flip_x()
						var exposed:=0
						var total:=0
						var bb:=ink.get_used_rect()
						for y in range(bb.position.y,bb.end.y):
							for x in range(bb.position.x,bb.end.x):
								var pigment:=ink.get_pixel(x,y)
								if pigment.a<=0.:continue
								total+=1
								if pigment==r.pixels.get_pixel(x,y):exposed+=1
						check(exposed>0 and exposed<total*.64,"Far body occludes most but not every weapon pixel: %s %s/%s"%[weapon,exposed,total])
					if armor:
						var row:int=["sword","mace","spear"].find(weapon)*2+int(left)
						var crop:=Rect2i(Vector2i(Rig.ANCHOR)-Vector2i(23,60),Vector2i(46,66))
						sheet.blit_rect_mask(r.pixels,r.pixels,crop,Vector2i(heading*46,row*66))
					# Returning to guard and idle does not inherit the planted pose.
					r.render("Guard",1,heading)
					check(r.j.guard and not r.primary_arm_pose.has("ground"),"Guard remains ordinary active pose")
					r.render("Idle",0,heading)
					check(not r.primary_arm_pose.has("ground"),"Normal carry restored")
	# Verify the raw painted spear/halberd butt equals the actual ground point
	# and the pole is planted ahead of its right/left supporting foot.
	for weapon in ["spear","halberd"]:
		for left in [false,true]:
			for heading in 8:
				r.look=Rig.DEFAULT.duplicate()
				r.look.tunic=true
				r.look.right_arm="plain_wooden_shield" if left else weapon
				r.look.left_arm=weapon if left else "plain_wooden_shield"
				r.render("AtEase",0,heading)
				var pose:Dictionary=r.primary_arm_pose
				var front:Vector2=r.j.fore
				var foot:=r.ease_foot_contact(1)
				var offset:Vector2=pose.ground-foot
				check(offset.dot(front)>-.1,"Grounded polearm ahead of supporting foot %s hand %s heading %s"%[weapon,left,heading])
				check(absf(pose.axis.length()-Rig.SPEAR_STAB_LENGTH)<.001,"AtEase polearm fixed length")
				var shield_count:=r.shield_face_pixels.size()
				if not left and heading in [0,1]:
					r.sheet.fill(Color.TRANSPARENT);r.surface.fill(Color.TRANSPARENT)
					r.held("plain_wooden_shield",r.j.shield,r.j.blade,true)
					var raw:=0
					var rect:=r.sheet.get_used_rect()
					for y in range(rect.position.y,rect.end.y):
						for x in range(rect.position.x,rect.end.x):
							if r.sheet.get_pixel(x,y).a>0.:raw+=1
					check(shield_count>=raw*.9,"AtEase east or southeast shield is foreground (%d/%d)"%[shield_count,raw])
				r.sheet.fill(Color.TRANSPARENT);r.surface.fill(Color.TRANSPARENT)
				r.held(weapon,pose.held_anchor,(pose.axis+Vector2(pose.axis).normalized()*Rig.POLE_GRIP_SHIFT)/1.42,false)
				var endpoint:=Rig.ANCHOR+Vector2i(Vector2(pose.ground).round())
				check(r.sheet.get_pixelv(endpoint).a>0. and r.sheet.get_used_rect().end.y==endpoint.y+1,"Polearm actual butt reaches, but does not cross, ground")
	# Inspect held part raster itself (not just combined actor), so the
	# weapon's exact painted bounds cannot hide floor penetration in boots.
	for weapon in ["sword","mace","spear"]:
		for left in [false,true]:
			for heading in 8:
				for other in ["shield","buckler","wooden_shield","round_wooden_shield","torch","lantern","","mounted"]:
					r.look=Rig.DEFAULT.duplicate()
					r.look.tunic=true
					r.look.hood="hood_up"
					r.lantern_mounted=other=="mounted"
					var equipped:String="" if r.lantern_mounted else other
					r.look.right_arm=equipped if left else weapon
					r.look.left_arm=weapon if left else equipped
					r.render("AtEase",0,heading)
					check(r.primary==weapon and r.secondary==equipped,"Both weapon and opposite equipment retained")
					# Compose the same exact native held part directly in the
					# scratch page; normal bounded frame cache may evict it.
					var arm_pose:Dictionary=r.primary_arm_pose
					var axis:Vector2=arm_pose.axis
					if weapon=="spear":axis=(axis+axis.normalized()*Rig.POLE_GRIP_SHIFT)/1.42
					elif weapon=="mace":axis/=Rig.MACE_HAFT_SCALE
					r.sheet.fill(Color.TRANSPARENT)
					r.surface.fill(Color.TRANSPARENT)
					r.held(weapon,arm_pose.held_anchor,axis,false)
					var held_bounds:=r.sheet.get_used_rect()
					check(held_bounds.has_area() and held_bounds.end.y<=Rig.ANCHOR.y+roundi(arm_pose.ground.y)+1,"Exact resting weapon raster stops at ground plane %s %s %s %s %s"%[weapon,left,heading,other,held_bounds])
					if other in ["torch","lantern"]:check(r.self_light_cores.has(-1 if not left else 1),"Opposite hand retains illuminated equipment")
					if other=="mounted":check(r.mounted_wick.is_finite(),"Mounted lantern retains wick and pose")
	r.lantern_mounted=false
	for heading in 8:
		r.look.right_arm="torch"
		r.look.left_arm="plain_wooden_shield"
		r.render("Idle",0,heading,.2)
		var digest:=r.pixels.get_data()
		r.render("AtEase",0,heading,.2)
		check(r.pixels.get_data()==digest,"Unsupported weapon uses exact normal Idle")
	var studio=preload("res://sprite_studio.gd").new()
	studio.model.look=Rig.DEFAULT.duplicate()
	studio.model.look.head="nasal"
	root.add_child(studio)
	await process_frame
	await process_frame
	var index:int=studio.motion_values.find("AtEase")
	check(index>=0,"AtEase is available through actual Sprite Studio motion picker")
	studio.motion_picker.select(index)
	studio.motion_picker.item_selected.emit(index)
	studio.playing=false
	studio.direction.select(2)
	studio.direction.item_selected.emit(2)
	for weapon in ["sword","mace","spear"]:
		var right_index:int=studio.option_values.right_arm.find(weapon)
		studio.options.right_arm.select(right_index)
		studio.options.right_arm.item_selected.emit(right_index)
		var left_index:int=studio.option_values.left_arm.find("plain_wooden_shield")
		studio.options.left_arm.select(left_index)
		studio.options.left_arm.item_selected.emit(left_index)
		await process_frame
		await process_frame
		check(studio.model.j.clip=="AtEase" and studio.model.primary_arm_pose.has("ground"),"Actual Studio renders armed ease "+weapon)
		await snap("studio-"+weapon)
	# The two affected real Studio headings, using actual UI gear/direction
	# controls and their correct handedness, not a cropped mock-up.
	for left in [false,true]:
		var heading:=7 if left else 5
		studio.direction.select(heading)
		studio.direction.item_selected.emit(heading)
		for weapon in ["sword","mace","spear"]:
			var armed:String="left_arm" if left else "right_arm"
			var shield:String="right_arm" if left else "left_arm"
			var i:int=studio.option_values[armed].find(weapon)
			studio.options[armed].select(i)
			studio.options[armed].item_selected.emit(i)
			i=studio.option_values[shield].find("plain_wooden_shield")
			studio.options[shield].select(i)
			studio.options[shield].item_selected.emit(i)
			await process_frame
			await process_frame
			check(studio.model.primary_arm_pose.far_rear,"Actual Studio affected heading uses tuck")
			await snap(("studio-ne-left-" if left else "studio-nw-right-")+weapon)
	if DisplayServer.get_name()!="headless":
		var path:=OS.get_temp_dir().path_join("knightgame-atease")
		sheet.save_png(path.path_join("all-directions-native.png"))
		sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
		sheet.save_png(path.path_join("all-directions.png"))
	print("AtEase native pose audit: ",checks," checks, failures ",failures)
	quit(failures)
