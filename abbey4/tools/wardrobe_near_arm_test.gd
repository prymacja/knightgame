extends SceneTree
# Native pose/pigment regression for rear walk, profile spear and sleeve depth.
# Optional --preview captures the actual Abbey4 framebuffer in the same poses.
const Rig=preload("res://wardrobe.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void:
	run.call_deferred()

func local_cell(r:Rig,p:Vector2)->Vector2i:
	var at:=r.ANCHOR+Vector2i(p.round())
	if r.mirror: at.x=r.pixels.get_width()-1-at.x
	return at

# Compare the actual composed body to the authored sleeve layer in the
# overlap of arm and outer surcoat, not just an opacity or bounding box.
func visible_overlaps(r:Rig,prefix:String,require_coat:=true)->int:
	var count:=0
	var coat:Variant=null
	for id:String in r.sheets:
		if id.begins_with("surcoat") and r.sheets[id].frames.has(r.key): coat=r.sheets[id]
	if coat==null: return 0
	var c:Array=coat.frames[r.key]
	for id:String in r.sheets:
		if not id.begins_with(prefix) or not r.sheets[id].frames.has(r.key): continue
		var page:Variant=r.sheets[id]
		var part:Array=page.frames[r.key]
		for y in part[0].size.y:
			for x in part[0].size.x:
				var p:=Vector2i(x,y)
				var ink:Color=page.ink.get_pixelv(part[0].position+p)
				if ink.a==0.: continue
				var at:Vector2i=part[1]+p
				var over:=at-Vector2i(c[1])
				if require_coat:
					if not Rect2i(Vector2i.ZERO,c[0].size).has_point(over): continue
					var cloth:Color=coat.ink.get_pixelv(c[0].position+over)
					if cloth.a==0. or cloth==ink: continue
				if r.mirror: at.x=r.pixels.get_width()-1-at.x
				if r.pixels.get_pixelv(at)==ink: count+=1
	return count

func run()->void:
	# Character asset checks independent of a save or renderer.
	var r:=Rig.new()
	r.look=Rig.DEFAULT.duplicate()
	r.look.tunic=true
	r.look.chest=""
	r.look.right_arm=""
	r.look.left_arm=""
	r.look.cloth=Color("ad9160")
	var tunic_min:=1.
	for h in 8:
		r.render("Idle",0,h)
		for id:String in r.sheets:
			if not id.begins_with("tunic@") or not r.sheets[id].frames.has(r.key): continue
			var page:Variant=r.sheets[id]
			var box:Rect2i=page.frames[r.key][0]
			for y in range(box.position.y,box.end.y):
				for x in range(box.position.x,box.end.x):
					var c:Color=page.ink.get_pixel(x,y)
					if c.a>0.: tunic_min=minf(tunic_min,c.v)
		check(tunic_min>r.look.cloth.v*.62,"Tunic retains near-black panel in heading %d" % h)
	# Exact authored helmet raster needs to move one native pixel with the
	# walking body when viewed from due north, not only change its float joint.
	r.look.head="helmet"
	var north_positions:Dictionary={}
	for i in 8:
		r.render("Walk",i,6)
		var page:Variant=r.sheets["bucket@ffffffff"]
		north_positions[page.frames[r.key][1].y]=true
	check(north_positions.size()>=2,"North-facing walk helmet stays in one native row")
	var sheet:=Image.create_empty(8*88,4*84,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("27241f"))
	for armor in ["gambeson","mail"]:
		for reflected in [false,true]:
			for weapon in ["spear","sword","mace","torch"]:
				for h in ([5,4] if reflected else [7,0]):
					r=Rig.new()
					r.look=Rig.DEFAULT.duplicate()
					r.look.tunic=true
					r.look.chest=armor
					r.look.surcoat=true
					r.look.plain_surcoat=true
					r.look.cloth=Color("944e41")
					r.look.padding=Color("b8a37e")
					r.look.right_arm="plain_shield" if reflected else weapon
					r.look.left_arm=weapon if reflected else "plain_shield"
					r.render("Idle",0,h)
					check(r.primary_sleeve_front(1),"%s %s %d uses far-side sleeve ordering"%[armor,weapon,h])
					var upper:=visible_overlaps(r,"upperarm1")
					var lower:=visible_overlaps(r,"lowerarm1",weapon!="torch")
					check(upper>1 and lower>1,"%s %s %d near sleeve must visibly overlap surcoat (%d/%d)"%[armor,weapon,h,upper,lower])
					if weapon=="spear":
						var tip:Vector2=r.primary_arm_pose.grip+r.primary_arm_pose.axis
						check(r.pixels.get_pixelv(local_cell(r,tip)).a>.1,"Near-side spear tip missing")
						var butt:Vector2=r.primary_arm_pose.grip-r.primary_arm_pose.axis.normalized()*Rig.POLE_BUTT_LENGTH
						check(r.pixels.get_pixelv(local_cell(r,butt)).is_equal_approx(r.colors["r"]),"Near-side spear butt hidden under body")
					# Every active phase uses the same canonical near-side rule.
					for pose in [["Walk",2],["Guard",0],["Across",6],["Rise",3]]:
						r.render(pose[0],pose[1],h)
						check(r.primary_sleeve_front(1),"Near arm switched to far ordering during %s"%pose[0])
						var visible_upper:=visible_overlaps(r,"upperarm1",false)
						var visible_lower:=visible_overlaps(r,"lowerarm1",false)
						check(visible_upper+visible_lower>=5,"%s %s %d near arm disappears in %s"%[armor,weapon,h,pose[0]])
					r.render("Idle",0,h)
					var col:int=(0 if h in [0,4] else 4)+["spear","sword","mace","torch"].find(weapon)
					var row:int=["gambeson","mail"].find(armor)*2+int(reflected)
					sheet.blit_rect_mask(r.pixels,r.pixels,Rect2i(28,27,88,84),Vector2i(col*88,row*84))
	for left in [false,true]:
		r.look.right_arm="plain_shield" if left else "spear"
		r.look.left_arm="spear" if left else "plain_shield"
		for clip in ["Idle","Walk","Guard","Jab"]:
			for frame in ([0,13] if clip=="Jab" else [0]):
				r.render(clip,frame,0 if left else 4)
				var axis:Vector2=r.primary_arm_pose.axis
				if left: axis.x=-axis.x
				check(absf(axis.length()-r.SPEAR_STAB_LENGTH)<.01 and absf(axis.normalized().y)<.2 and axis.x*(1 if left else -1)>0.,"Profile spear is foreshortened or tilted vertically")
	var preview:bool="--preview" in OS.get_cmdline_user_args()
	var out:=OS.get_environment("TEMP").path_join("knightgame-rig-finished")
	if preview:
		DirAccess.make_dir_recursive_absolute(out)
		sheet.resize(sheet.get_width()*2,sheet.get_height()*2,Image.INTERPOLATE_NEAREST)
		sheet.save_png(out.path_join("native-sleeve-poses.png"))
	if preview and DisplayServer.get_name()!="headless":
		await live(out)
	print("Wardrobe near-arm audit checks ",checks,"; failures ",failures)
	quit(failures)

func live(out:String)->void:
	change_scene_to_file("res://abbey.tscn")
	await process_frame
	await process_frame
	var game=current_scene
	game.set_process(false)
	game.set_physics_process(false)
	game.paused=false
	game.settings.global_light=.32
	game.settings.distance=16.
	game.zoom_distance=-1.
	game._set_distance(1.)
	game.settings.brightness=1.
	game.settings.godmode=true
	game.settings.highlight_enemies=false
	game.mouse_in_window=false
	game.phase=game.Phase.FIGHT
	game.enemies.clear()
	game.player=Vector2(842,328)
	game.inventory.body.head="helmet"
	game.inventory.body.under="tunic"
	game.inventory.body.outer="plain_surcoat"
	game.inventory.body.mail_layer=""
	game.inventory.body.padding=""
	game.inventory.appearance={"cloth":Color("445667"),"padding":Color("b8a37e")}
	for row in [["gambeson",false,7,"spear"],["mail",true,5,"spear"],["gambeson",false,0,"sword"],["mail",true,4,"mace"],["",false,4,"spear"]]:
		game.inventory.body.chest=row[0]
		game.inventory.body.outer="plain_surcoat" if row[0]!="" else ""
		game.inventory.body.right_arm="torch" if row[1] else row[3]
		game.inventory.body.left_arm=row[3] if row[1] else "torch"
		game.inventory.set_condition("torch",1.)
		game.inventory.set_condition(row[3],1.)
		game.direction=Vector2.from_angle(row[2]*TAU/8.)
		game._process(0.)
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		var r:Rig=game.painting.knight
		check(r.primary==row[3],"Actual game selected wrong weapon")
		check(r.pixels.get_used_rect().has_area(),"Actual game empty native actor")
		root.get_texture().get_image().save_png(out.path_join("%s-%s-%d.png"%[row[0] if row[0]!="" else "tunic",row[3],row[2]]))
