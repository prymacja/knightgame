extends SceneTree
# Real shop/equipment/catalogue and modular native held art, all headings,
# either hand, each sway state and actual Studio + detached Test area.
const Gear=preload("res://equipment_data.gd")
const Rig=preload("res://wardrobe.gd")
const Art=preload("res://clerical_hand_art.gd")
const Store=preload("res://expedition/run_store.gd")
const Icons=preload("res://item_icons.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const Ease=preload("res://at_ease.gd")
var checks:=0
var failures:=0
var out:=""
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24:push_error(msg)
func _initialize()->void:
	run.call_deferred()
func mat_eq(a:Color,b:Color)->bool:
	return absf(a.r-b.r)<.005 and absf(a.g-b.g)<.005 and absf(a.b-b.b)<.005 and a.a>.99
func connected(img:Image)->bool:
	var rect:=img.get_used_rect()
	var remaining:Dictionary={}
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var p:=Vector2i(x,y)
			if img.get_pixelv(p).a>.5:remaining[p]=true
	if remaining.is_empty():return false
	var todo:Array=[remaining.keys()[0]]
	remaining.erase(todo[0])
	while not todo.is_empty():
		var p:Vector2i=todo.pop_back()
		for y in range(-1,2):
			for x in range(-1,2):
				var q:=p+Vector2i(x,y)
				if remaining.has(q):
					remaining.erase(q);todo.append(q)
	return remaining.is_empty()
func registered(r:Rig)->bool:
	var rect:=r.pixels.get_used_rect()
	if rect.position.x<1 or rect.position.y<1 or rect.end.x>=144 or rect.end.y>=162 or rect!=r.relief.get_used_rect():return false
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var a:=r.pixels.get_pixel(x,y).a
			var b:float=r.relief.get_pixel(x,y).a
			if a!=b or (a!=0. and a!=1.):return false
	return true
func count(r:Rig,material:Color)->int:
	var total:=0
	var rect:Rect2i=r.relief.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if mat_eq(r.relief.get_pixel(x,y),material):total+=1
	return total
# Every authored object cell must be present in the final frame or be
# covered by some opaque body/garment/held layer. Far-side occlusion may
# legitimately conceal a whole vessel, unlike a missing or clipped part.
func audit_object(r:Rig,p:Dictionary)->bool:
	var source:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
	var material:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
	Art.paint(source,material,Rig.ANCHOR,p.item,p.grip,r.j.fore,p.ground.y,r.censer_sway,not p.front,r.mirror)
	var rect:=source.get_used_rect()
	if rect.size.x<=0 or rect.size.y<=0 or not connected(source):return false
	var ground:=Rig.ANCHOR.y+roundi(p.ground.y)
	if p.item=="crozier" and rect.end.y-1!=ground:return false
	if p.item=="censer" and (rect.end.y-1>ground-2 or rect.end.y-1<ground-4):return false
	var seen:=0
	var cells:=0
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var q:=Vector2i(x,y)
			var a:=source.get_pixelv(q).a
			var mat:=material.get_pixelv(q)
			if a!=mat.a:return false
			if a<=0.:continue
			cells+=1
			var at:=Vector2i(143-x,y) if r.mirror else q
			if r.pixels.get_pixelv(at).a<=0.:return false
			if mat_eq(r.relief.get_pixelv(at),mat):seen+=1
	return cells>12 and (not p.front or seen>=8)
func snap(name:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name))==OK,"Actual capture "+name)
func profile_staff_audit()->void:
	var r:=Rig.new()
	var complete:=true
	var tested:=0
	for hand in [1,-1]:
		var h:=4 if hand==1 else 0
		for hat in ["","mitre","helmet"]:
			r.look.merge({"tunic":true,"garment":"bishop_vestments","chest":"","head":hat,"right_arm":"crozier" if hand==1 else "","left_arm":"" if hand==1 else "crozier"},true)
			for clip in ["Idle","Walk","AtEase"]:
				for frame in range(8 if clip=="Walk" else 1):
					r.render(clip,frame,h)
					var pose:Dictionary=r.clerical_arm_poses[hand]
					var ink:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
					var mat:=ink.duplicate()
					Art.paint(ink,mat,Rig.ANCHOR,"crozier",pose.grip,r.j.fore,pose.ground.y,0,not pose.front,r.mirror)
					var bounds:=ink.get_used_rect()
					for y in range(bounds.position.y,mini(bounds.end.y,roundi(Rig.ANCHOR.y+Vector2(r.j.neck).y)+1)):
						for x in range(bounds.position.x,bounds.end.x):
							var raw:=Vector2i(x,y)
							if mat.get_pixelv(raw).a==0.:continue
							var at:=Vector2i(143-x,y) if r.mirror else raw
							complete=complete and mat.get_pixelv(raw)==r.relief.get_pixelv(at) and ink.get_pixelv(raw)==r.pixels.get_pixelv(at)
							tested+=1
	check(complete and tested>1000,"Exact upper crozier shaft remains in front of head in both handed profiles, all walking frames and three headwear choices")

func run()->void:
	profile_staff_audit()
	if "--preview" in OS.get_cmdline_user_args():
		out=OS.get_temp_dir().path_join("knightgame-clerical-hands")
		DirAccess.make_dir_recursive_absolute(out)
	# Direct authored cells: narrow body, exactly two supported chain
	# channels and an unchanged lid/smoke origin in every pendulum pose.
	for mirrored in [false,true]:
		for far in [false,true]:
			for pose in range(-2,3):
				var art:=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
				var material:=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
				var o:=Vector2i(20,35)
				var grip:=Vector2(0,-24)
				var center:=Art.censer_center(grip,0.,pose)
				Art.censer(art,material,o,grip,0.,pose,far,mirrored)
				var chain_gap:=false
				var valid:=true
				var bowl_count:=0
				for y in range(art.get_used_rect().position.y,art.get_used_rect().end.y):
					var runs:=0
					var previous:=false
					for x in 40:
						var m:=material.get_pixel(x,y)
						var chain:=mat_eq(m,Art.CHAIN_MAT)
						if chain and not previous:runs+=1
						previous=chain
						if mat_eq(m,Art.IRON_MAT):
							bowl_count+=1
							valid=valid and absf(x-o.x-center.x)<=2. and y-o.y-center.y>=-3.
					if runs>2:valid=false
					if runs==2:chain_gap=true
				check(connected(art) and valid and chain_gap and bowl_count==16 and mat_eq(material.get_pixelv(o+Vector2i(center+Vector2.UP*3.)),Art.IRON_MAT),"Compact steel bowl, two open chain paths and fixed smoke lid")
	var gear:=Gear.new()
	gear.gold=100
	gear.body.right_arm=""
	gear.body.left_arm=""
	var icons:=Icons.new()
	for item in Art.ITEMS:
		check(item in Gear.HANDS and item in Gear.SHOP_STOCK and item in Gear.registered_ids() and Gear.spawnable_id(item) and item not in Gear.WEAPON_HANDS and item not in Gear.HAND_LIGHTS,"Real unique ceremonial item "+item)
		check(gear.buy(item) and gear.owns(item),"Armorer purchase "+item)
		var tex:=icons.icon(item)
		var img:Image=tex.get_image()
		var rect:=img.get_used_rect()
		check(tex==icons.icon(item) and img.get_size()==Vector2i(32,32) and rect.position.x>0 and rect.position.y>0 and rect.end.x<32 and rect.end.y<32 and connected(img),"Native padded cached icon "+item)
		if not out.is_empty():
			img.resize(128,128,Image.INTERPOLATE_NEAREST)
			img.save_png(out.path_join("icon-"+item+".png"))
	check(gear.move("crozier","right_arm") and gear.move("censer","left_arm") and not gear.can_attack() and gear.weapon_item()=="" and gear.legal_loadout(),"Both distinct objects equip, no attack or weapon")
	check(Ease.supported(gear.body),"Ceremonial outfit can enter at ease")
	var restored:=Gear.new()
	Store.restore_inventory(restored,Store.export_inventory(gear))
	check(restored.body.right_arm=="crozier" and restored.body.left_arm=="censer" and not restored.can_attack(),"Both hands and nonweapon behavior survive save restore")
	check(Gear.legal_hands("crozier","sword") and Gear.legal_hands("shield","censer") and Gear.legal_hands("censer","lantern") and not Gear.legal_hands("crozier","crozier") and not Gear.legal_hands("censer","torch",true),"Other hand follows ordinary distinct item and mounted-light rules")
	var eq:=preload("res://equipment.gd").new()
	root.add_child(eq)
	eq.open(gear,false,{"food":2,"fuel":1,"potion":1})
	await process_frame
	check(eq.body_cells["right_arm"].item_id=="crozier" and eq.body_cells["left_arm"].item_id=="censer","Actual equipped arm cells")
	await snap("equipment-two-implements.png")
	eq.close();eq.queue_free()
	await process_frame
	var rig:=Rig.new()
	rig.look.merge({"head":"mitre","chest":"","garment":"bishop_vestments","tunic":true,"right_arm":"","left_arm":"","hair":false,"beard":false},true)
	var cases:=[["crozier",""],["","crozier"],["censer",""],["","censer"],["crozier","censer"],["censer","crozier"]]
	var sheet:=Image.create_empty(8*50,cases.size()*2*54,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("21231f"))
	for c in range(cases.size()):
		var pair:Array=cases[c]
		rig.look.right_arm=pair[0]
		rig.look.left_arm=pair[1]
		for h in range(8):
			for clip in ["Idle","AtEase","Walk"]:
				rig.render(clip,3 if clip=="Walk" else 0,h,.65)
				check(registered(rig), "Registered full pose case %d %d %s"%[c,h,clip])
				for hand in [1,-1]:
					var item:String=pair[0 if hand==1 else 1]
					if item=="":continue
					var p:Dictionary=rig.clerical_arm_poses.get(hand,{})
					check(not p.is_empty() and p.item==item and (Vector2(p.elbow)-Vector2(p.shoulder)).y>(5.6 if item=="censer" else 6.) and absf(p.ground.x-p.grip.x)<.001 and p.ground.y>p.grip.y and (item!="censer" or p.grip.y<Vector2(p.shoulder).y+7. and p.ground.y-p.grip.y>=15.),"Bent anatomical grip and ground plane %s %d %s"%[item,h,clip])
					check(audit_object(rig,p),"Native held object or correct opaque depth occlusion %s %d %d %s"%[item,c,h,clip])
					if p.front:
						if item=="crozier":check(count(rig,Art.WOOD_MAT)>12,"Near crozier shaft visible")
						else:check(count(rig,Art.IRON_MAT)>=7 and count(rig,Art.CHAIN_MAT)>=3,"Near censer and chains visible")
				if clip!="Walk":
					var rect:=Rect2i(Rig.ANCHOR-Vector2i(25,49),Vector2i(50,54))
					sheet.blit_rect_mask(rig.pixels,rig.pixels,rect,Vector2i(h*50,(c*2+int(clip=="AtEase"))*54))
			rig.render("Across",7,h,.65)
			check(rig.j.clip=="Idle" and not rig.j.cut,"No fabricated attack in ceremonial outfit")
	rig.look.right_arm="censer";rig.look.left_arm=""
	for heading in range(8):
		var hashes:Dictionary={}
		for clock in [0.,.65,1.3,1.95,2.6]:
			rig.render("AtEase",0,heading,clock)
			hashes[hash(rig.pixels.get_data())]=true
		check(hashes.size()>=2,"Actual censer swings in heading %d"%heading)
	rig.look.right_arm="sword";rig.look.left_arm="censer"
	rig.look.garment="";rig.look.head="helmet";rig.look.chest="chestplate"
	for heading in range(8):
		rig.render("Across",6,heading,.65)
		check(rig.j.cut and rig.primary=="sword" and registered(rig),"Ordinary weapon remains valid alongside ceremonial offhand")
	if not out.is_empty():
		sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
		check(sheet.save_png(out.path_join("ceremonial-native-poses.png"))==OK,"Finished native contact sheet")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio.playing=false
	studio.layer_selectors["male_body"].select_layer("garment","bishop_vestments")
	studio.layer_selectors["male_head"].select_layer("head","mitre")
	for pair in [["right_arm","crozier"],["left_arm","censer"]]:
		var picker:OptionButton=studio.options[pair[0]]
		var i:int=studio.option_values[pair[0]].find(pair[1])
		picker.select(i)
		picker.item_selected.emit(i)
	check(studio.model.look.right_arm=="crozier" and studio.model.look.left_arm=="censer" and "AtEase" in studio.motion_values and "Across" not in studio.motion_values,"Actual Studio choices disable unavailable combat motions")
	studio.motion_picker.select(studio.motion_values.find("AtEase"))
	studio.motion_picker.item_selected.emit(studio.motion_values.find("AtEase"))
	studio.flame_clock=.65
	for heading in [0,2,4,5,7]:
		studio.direction.select(heading)
		studio.heading=heading
		studio._process(0.)
		await snap("studio-ceremonial-"+str(heading)+".png")
	for pair in [["left_arm",""],["right_arm","censer"],["left_arm","crozier"]]:
		var picker:OptionButton=studio.options[pair[0]]
		var i:int=studio.option_values[pair[0]].find(pair[1])
		picker.select(i)
		picker.item_selected.emit(i)
	studio.heading=0;studio.direction.select(0)
	studio._process(0.)
	await snap("studio-ceremonial-mirrored-east.png")
	for pair in [["right_arm",""],["left_arm","censer"],["right_arm","crozier"]]:
		var picker:OptionButton=studio.options[pair[0]]
		var i:int=studio.option_values[pair[0]].find(pair[1])
		picker.select(i)
		picker.item_selected.emit(i)
	var area:=Area.new()
	area.configure_preview(studio.model,"male",{})
	root.add_child(area)
	area.set_physics_process(false)
	var before:=area.player
	for i in range(12):area.advance_preview(1./60.,Vector2.LEFT,false,false)
	check(area.active_weapon=="" and area.preview_model.look.right_arm=="crozier" and area.preview_model.look.left_arm=="censer" and area.player.x<before.x and area.pose_clip=="Walk","Detached Test carries both while walking")
	area._attack_press()
	check(area.attack_left<=0.,"Detached Test does not attack without weapon")
	await snap("test-ceremonial-walk.png")
	area.queue_free();studio.queue_free()
	await process_frame
	if DisplayServer.get_name()!="headless" and "--studio-only" not in OS.get_cmdline_user_args():
		change_scene_to_file("res://abbey.tscn")
		await process_frame
		await process_frame
		var game=current_scene
		game.set_process(false);game.set_physics_process(false)
		game.settings.global_light=.6
		game.settings.distance=16.
		game.zoom_distance=-1.
		game._set_distance(1.)
		game.settings.brightness=1.
		game.settings.godmode=true
		game.mouse_in_window=false
		game.phase=game.Phase.FIGHT
		game.enemies.clear()
		game.inventory.body.head="mitre"
		game.inventory.body.hood=""
		game.inventory.body.coif_layer=""
		game.inventory.body.chest=""
		game.inventory.body.outer=""
		game.inventory.body.padding=""
		game.inventory.body.mail_layer=""
		game.inventory.body.under="bishop_vestments"
		game.inventory.body.right_arm="crozier"
		game.inventory.body.left_arm="censer"
		game.player=Vector2(842,328)
		game.clock=.65
		for heading in [0,2,5]:
			game.direction=Vector2.from_angle(heading*TAU/8.)
			game._process(0.)
			await process_frame
			await RenderingServer.frame_post_draw
			check(game.painting.knight.look.right_arm=="crozier" and game.painting.knight.look.left_arm=="censer" and not game.inventory.can_attack(),"Live dungeon ceremonial gear")
			await snap("game-ceremonial-"+str(heading)+".png")
	print("Clerical hands: ",checks," checks, ",failures," failures")
	quit(failures)
