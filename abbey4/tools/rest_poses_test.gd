extends SceneTree
# Native 8-direction resting skeleton, pose continuity and equipment audit.
const Rig=preload("res://wardrobe.gd")
const Gear=preload("res://equipment_data.gd")
var checks:=0
var failures:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)
func _initialize()->void:
	run.call_deferred()
func settle()->void:
	await process_frame
	await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
func used_match(a:Image,b:Image)->bool:
	var rect:=a.get_used_rect()
	if rect!=b.get_used_rect(): return false
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if (a.get_pixel(x,y).a>0.)!=(b.get_pixel(x,y).a>0.): return false
	return true

func run()->void:
	var rig:=Rig.new()
	var gear:=Gear.new()
	gear.body.under="tunic"
	var setups:Array=[
		["tunic","","","",false],["tunic","gambeson","coif","",false],
		["tunic","mail","nasal","surcoat",false],["tunic","chestplate","helmet","surcoat",false],
		["habit_brown","","","",""],["cassock","","","",""],
		["bishop_vestments","","mitre","",""],["tattered_robes","","","",""]
	]
	var out:=OS.get_environment("TEMP").path_join("knightgame-rest-poses")
	DirAccess.make_dir_recursive_absolute(out)
	var cell:=Vector2i(44,48)
	var crop:=Rect2i(Rig.ANCHOR-Vector2i(22,39),cell)
	var proof:=Image.create_empty(cell.x*8,cell.y*setups.size()*2,false,Image.FORMAT_RGBA8)
	proof.fill(Color("1d1b19"))
	var transitions:=Image.create_empty(cell.x*9,cell.y*8,false,Image.FORMAT_RGBA8)
	transitions.fill(Color("1d1b19"))
	for s:int in setups.size():
		var spec:Array=setups[s]
		gear.body.under=spec[0]
		gear.body.chest=spec[1] if spec[1]=="chestplate" else ""
		gear.body.padding=spec[1] if spec[1]=="gambeson" else ""
		gear.body.mail_layer=spec[1] if spec[1]=="mail" else ""
		gear.body.head=spec[2] if spec[2]!="coif" else ""
		gear.body.coif_layer=spec[2] if spec[2]=="coif" else ""
		gear.body.outer=spec[3]
		gear.body.right_arm="sword"
		gear.body.left_arm="shield"
		rig.equip(gear.body)
		for heading in range(8):
			for clip in ["Pray","Sit"]:
				rig.render(clip,0,heading)
				var rect:=rig.pixels.get_used_rect()
				check(rect.has_area() and crop.encloses(rect),clip+" "+str(spec)+" heading "+str(heading)+" native full coverage")
				check(used_match(rig.pixels,rig.relief),clip+" aligned pigment and materials")
				check(rig.primary=="" and rig.secondary=="" and rig.wicks.is_empty() and rig.torch_cores.is_empty() and rig.self_light_cores.is_empty(),clip+" no held gear/light")
				check(rig.look.right_arm=="sword" and rig.look.left_arm=="shield","Equipment not mutated")
				proof.blit_rect_mask(rig.pixels,rig.pixels,crop,Vector2i(heading*cell.x,(s*2+int(clip=="Sit"))*cell.y))
				if clip=="Pray":
					check(Vector2(rig.j.rest_arms[1].wrist).distance_to(rig.j.rest_arms[-1].wrist)<3.,"Praying wrists meet")
				else:
					var active:Dictionary=rig.j.rest_legs[1]
					var folded:Dictionary=rig.j.rest_legs[-1]
					check(Vector2(active.knee).y<Vector2(active.ankle).y-3. and Vector2(folded.knee).distance_to(folded.ankle)>3.,"Asymmetric raised and folded knees")
					var arm:Dictionary=rig.j.rest_arms[-1]
					var upper:Vector2=arm.elbow-arm.shoulder
					var lower:Vector2=arm.wrist-arm.elbow
					check(upper.length()<=6.3 and lower.length()<=6.3 and upper.normalized().dot(lower.normalized())>.98,"Short nearly straight, balanced left support arm")
					var fore:Vector2=rig.j.fore*Vector2(1.,.51)
					var right:Vector2=rig.j.right*Vector2(1.,.51)
					check(Vector2(arm.wrist).distance_to(-fore*3.8-right*5.8+Vector2(0,.15))<.01,"Left palm planted on the real ground plane")
			# Native transition endpoints are identical in both directions.
			rig.render("Sit",0,heading)
			var seated:=hash(rig.pixels.get_data())
			rig.render("SitDown",8,heading)
			check(seated==hash(rig.pixels.get_data()),"Sit matches transition endpoint")
			rig.render("StandUp",0,heading)
			check(seated==hash(rig.pixels.get_data()),"StandUp starts at same seated pose")
			var keys:Dictionary={}
			for f in range(9):
				rig.render("SitDown",f,heading)
				var digest:=hash(rig.pixels.get_data())
				if s==0: transitions.blit_rect_mask(rig.pixels,rig.pixels,crop,Vector2i(f*cell.x,heading*cell.y))
				keys[digest]=true
				check(used_match(rig.pixels,rig.relief),"Transition aligned materials")
				var arm:Dictionary=rig.j.rest_arms[-1]
				check(Vector2(arm.shoulder).distance_to(arm.elbow)<=6.4 and Vector2(arm.wrist).distance_to(arm.elbow)<=6.4,"No growing support-arm segment in transition")
				rig.render("StandUp",8-f,heading)
				check(digest==hash(rig.pixels.get_data()),"Exact reversible native transition")
			check(keys.size()>=7,"Readable transition contains actual distinct drawings")
	transitions.resize(transitions.get_width()*3,transitions.get_height()*3,Image.INTERPOLATE_NEAREST)
	transitions.save_png(out.path_join("native-seated-transition.png"))
	proof.resize(proof.get_width()*3,proof.get_height()*3,Image.INTERPOLATE_NEAREST)
	proof.save_png(out.path_join("native-rest-all-directions.png"))
	# Held gear/hand dominance may never change the anatomical resting pose.
	gear.body.under="tunic"
	gear.body.chest=""
	gear.body.padding=""
	gear.body.mail_layer=""
	gear.body.head=""
	gear.body.coif_layer=""
	gear.body.outer=""
	for heading in range(8):
		var hashes:Dictionary={}
		for pair:Array in [["",""],["torch","shield"],["spear","lantern"],["shield","sword"],["lantern","mace"]]:
			gear.body.right_arm=pair[0]
			gear.body.left_arm=pair[1]
			rig.equip(gear.body)
			for clip in ["Pray","Sit"]:
				rig.render(clip,0,heading)
				var h:=hash(rig.pixels.get_data())
				if hashes.has(clip): check(h==hashes[clip],"Hidden held gear leaves identical pixels")
				else: hashes[clip]=h
				check(rig.wicks.is_empty() and rig.torch_cores.is_empty() and rig.self_light_cores.is_empty(),"No hidden held-light emission")
	# A truly worn lantern remains attached to the ribcage in the pose.
	rig.equip(gear.body,["lantern"])
	rig.lantern_lit=true
	for heading in range(8):
		rig.render("Sit",0,heading)
		check(rig.mounted_wick.is_finite(),"Worn lantern remains attached when seated")
	if DisplayServer.get_name()!="headless":
		var studio:=preload("res://sprite_studio.gd").new()
		studio.model.equip(gear.body)
		studio.model.look.cloth=Color("685545")
		studio.heading=3
		root.add_child(studio)
		studio.playing=false
		studio.motion_picker.select(Rig.CLIPS.size())
		studio.motion_picker.item_selected.emit(Rig.CLIPS.size())
		await settle()
		root.get_texture().get_image().save_png(out.path_join("studio-prayer.png"))
		studio.motion_picker.select(Rig.CLIPS.size()+1)
		studio.motion_picker.item_selected.emit(Rig.CLIPS.size()+1)
		await settle()
		root.get_texture().get_image().save_png(out.path_join("studio-seated.png"))
		check(studio.model.j.clip=="Sit" and studio.model.primary=="","Studio displays actual rest renderer")
		studio.queue_free()
	print("Rest pose audit: ",checks," checks, failures ",failures)
	quit(failures)
