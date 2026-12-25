extends SceneTree
const Rig=preload("res://wardrobe.gd")
const Female=preload("res://female_studio_rig.gd")
const Art=preload("res://cloak_art.gd")
const Cape=preload("res://cape_art.gd")
const Studio=preload("res://sprite_studio.gd")
const Area=preload("res://sprite_test_area.gd")
const Bee=preload("res://beekeeper_art.gd")
const Gear=preload("res://equipment_data.gd")
const Garment=preload("res://garment_art.gd")
var checks:=0
var failures:=0
var out:=OS.get_temp_dir().path_join("knightgame-cloak")
func _initialize()->void:run.call_deferred()
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:failures+=1;printerr("FAIL ",msg)
func matching(r)->bool:
	var rect:Rect2i=r.pixels.get_used_rect().merge(r.relief.get_used_rect())
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if r.pixels.get_pixel(x,y).a!=r.relief.get_pixel(x,y).a:return false
	return true
func count(r,tag:Color)->int:
	var total:=0
	var rect:Rect2i=r.relief.get_used_rect()
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var m:Color=r.relief.get_pixel(x,y)
			if m.a>.5 and absf(m.r-tag.r)<.004 and absf(m.g-tag.g)<.004 and absf(m.b-tag.b)<.004:total+=1
	return total
func snap(name:String)->void:
	if DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK,"Actual visible "+name)
func copy_frame(sheet:Image,r,column:int,row:int)->void:
	var rect:=Rect2i(Rig.ANCHOR-Vector2i(28,52),Vector2i(56,60))
	sheet.blit_rect_mask(r.pixels,r.pixels,rect,Vector2i(column*56,row*60))
# Independently render only the approved fitted-round wicker screen.
# Exactly its native pigment must survive—neither leaked rear cylinder
# nor missing diagonal/profile face. This is stronger than counting the
# total hood pixels, because the two materials have distinct ownership.
func screen_exact(model,neck:Vector2,fore:Vector2,female:bool)->bool:
	var expected:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
	var ramp:Array=Bee.RAMP.map(func(c):return Color(c))
	Bee.paint(expected,null,Rig.ANCHOR,neck,fore,true,female)
	var center:=Rig.ANCHOR+Vector2i(neck.round())
	for y in range(center.y-8,center.y+7):
		for x in range(center.x-10,center.x+11):
			var act:Color=model.pixels.get_pixel(x,y)
			var wanted:=expected.get_pixel(x,y)
			if wanted.a>.5:
				if not act.is_equal_approx(wanted):return false
			# Wicker pigment is deliberately distinct from wool and cloth.
			elif ramp.any(func(c):return act.is_equal_approx(c)):return false
	return true

func shoulder_audit(r,f)->void:
	r.look.merge({"cape":"cloak_up","cloak_color":Color("393735"),"head":"beekeeper_hat","right_arm":"","left_arm":"","cloth":Color("d4c8ae"),"padding":Color("d4c8ae"),"steel":Color("c5c6c1")},true)
	for garment in ["bishop_vestments","cassock","tattered_robes","habit",""]:
		r.look.garment=garment
		r.look.chest="chestplate" if garment=="" else ""
		for clip in ["Idle","Walk"]:
			for heading in 8:
				r.render(clip,3 if clip=="Walk" else 0,heading,1.)
				check(screen_exact(r,r.j.neck,r.j.fore,false) and matching(r),"Male fitted wicker only "+garment+clip+str(heading))
				# Independent actual robe/garment collar envelope. The
				# cloak cloth must cover every base texel on these upper
				# four rows, including the red alb edge on diagonals.
				var under:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
				var cover:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
				if Garment.special(garment):Garment.body(under,null,Rig.ANCHOR,r.j,garment)
				Art.front(cover,null,Rig.ANCHOR,r.j,r.look)
				var cy:=Rig.ANCHOR.y+roundi(r.j.torso.y)
				var covered:=true
				for y in range(cy-4,cy):
					for x in range(Rig.ANCHOR.x-8,Rig.ANCHOR.x+9):
						if under.get_pixel(x,y).a>.5 and cover.get_pixel(x,y).a<.5:covered=false
				check(covered,"Tailored upper collar stays under cloak "+garment+clip+str(heading))
	f.look.merge({"cape":"cloak_up","cloak_color":Color("393735"),"headwear":"beekeeper_hat","cloth":Color("d4c8ae"),"hair":true},true)
	for garment in ["medieval_dress","fine_dress","nun_habit"]:
		f.look.garment=garment
		for heading in 8:
			f.render("Walk",3,heading,1.)
			check(screen_exact(f,Vector2(f.j.neck)+Vector2.DOWN*1.25,f.j.fore,true) and matching(f),"Female exact fitted wicker, no stray rear or perimeter "+garment+str(heading))
func run()->void:
	DirAccess.make_dir_recursive_absolute(out)
	var r:=Rig.new()
	var f:=Female.new()
	r.look.merge({"tunic":true,"cloth":Color("793b46"),"head":"helmet","chest":"chestplate","right_arm":"sword","left_arm":"shield","cloak_color":Color("575e41")},true)
	f.look.merge({"cloth":Color("793b46"),"cloak_color":Color("575e41")},true)
	shoulder_audit(r,f)
	r.look.merge({"tunic":true,"garment":"","cloth":Color("793b46"),"head":"helmet","chest":"chestplate","right_arm":"sword","left_arm":"shield","cloak_color":Color("575e41")},true)
	f.look.merge({"garment":"medieval_dress","headwear":"","cloth":Color("793b46"),"cloak_color":Color("575e41")},true)
	var sheet:=Image.create_empty(8*56,12*60,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("20221e"))
	for model in [r,f]:
		var female:bool=model==f
		var motions:=["Idle","Walk","Pray"] if female else ["Idle","Walk","Across"]
		for up in [false,true]:
			model.look.cape="cloak_up" if up else "cloak_down"
			for h in 8:
				for i in motions.size():
					var clip:String=motions[i]
					model.render(clip,3 if clip in ["Walk","Across"] else 0,h,1.)
					check(matching(model) and count(model,Art.FABRIC)>20 and count(model,Cape.FABRIC)>35,"Native body/cloth material "+str(female)+clip+str(h)+str(up))
					copy_frame(sheet,model,h,(6 if female else 0)+(3 if up else 0)+i)
	# Every compatible male head layer, all eight headings.
	r.look.merge({"right_arm":"","left_arm":"","cape":"cloak_up","chest":""},true)
	for head in ["","helmet","reinforced_helm","nasal","beekeeper_hat","mitre"]:
		for heading in 8:
			r.look.head=head
			r.render("Idle",0,heading,0.)
			var mask:=Image.create_empty(144,162,false,Image.FORMAT_RGBA8)
			Art.hood(mask,null,Rig.ANCHOR,r.j.neck,r.j.fore,r.look,false,r.mirror)
			var covered:=0
			var region:=mask.get_used_rect()
			for y in range(region.position.y,region.end.y):
				for x in range(region.position.x,region.end.x):
					if mask.get_pixel(x,y).a>.5 and r.pixels.get_pixel(x,y).a>.5:covered+=1
			check(covered>40 and matching(r),"Hood surrounds actual headgear "+head+str(heading))
			if head=="mitre":check(r.top_head()=="","Raised cloak cannot reveal mitre")
	for head in ["","hennin","embroidered_cap","beekeeper_hat"]:
		f.look.headwear=head
		f.look.cape="cloak_up"
		for h in 8:
			f.render("Walk",3,h)
			check(matching(f) and count(f,Art.FABRIC)>20,"Female raised cloak covers headwear "+head+str(h))
	# Test all dyes for unique icon, transparent padding and separate state.
	var icons:Dictionary={}
	for color in Rig.BASIC_SWATCHES.cloak_color:
		for up in [false,true]:
			var icon:=Art.icon_image(Color(color),up)
			var rect:=icon.get_used_rect()
			check(icon.get_size()==Vector2i(32,32) and rect.position.x>0 and rect.position.y>0 and rect.end.x<32 and rect.end.y<32,"Native padded cloak icon")
			icons[hash(icon.get_data())]=true
	check(icons.size()==16,"All eight natural colors, both hood icon states")
	r.look.head="helmet";r.look.cape="cloak_up";r.mounted_heading=0
	var hashes:Dictionary={}
	for gait in [0,4,7,10]:
		r.mount_cape_frame=gait
		r.render("Idle",0,0,1.)
		hashes[hash(r.pixels.get_data())]=true
	check(hashes.size()>=2,"Mounted cloak varies with authored gait")
	r.mounted_heading=-1
	for clip in ["SignCross","KneelingCross","Prostration","Taunt","Fall"]:
		for h in 8:
			r.render(clip,6,h)
			check(matching(r),"Devotion/fall pigment and relief aligned "+clip+str(h))
	sheet.resize(sheet.get_width()*3,sheet.get_height()*3,Image.INTERPOLATE_NEAREST)
	check(sheet.save_png(out.path_join("native-cloak.png"))==OK,"Full native contact sheet")
	var studio:=Studio.new()
	root.add_child(studio)
	await process_frame
	studio.layer_selectors.male_head.select_layer("head","mitre")
	studio.layer_selectors.male_body.select_layer("cape","cloak_up")
	check(studio.model.look.cape=="cloak_up" and studio.model.look.head=="","Studio raised cloak removes mitre")
	studio.layer_selectors.male_head.select_layer("head","helmet")
	check(studio.model.look.head=="helmet" and studio.model.look.cape=="cloak_up","Studio helmet stays under cloak")
	studio.layer_selectors.male_head.select_layer("hood","hood_up")
	check(studio.model.look.cape=="" and studio.model.look.hood=="hood_up","Studio separate cowl excludes cloak")
	studio.layer_selectors.male_body.select_layer("cape","cloak_down")
	check(studio.model.look.hood=="" and studio.model.look.cape=="cloak_down","Studio cloak excludes separate cowl")
	studio.layer_selectors.male_body.select_layer("cape","cloak_up")
	studio.layer_selectors.male_body.select_dye("cloak_color",Color("445667"))
	check(studio.model.look.cloak_color==Color("445667"),"Studio male natural cloak dye")
	studio.layer_selectors.female_body.select_layer("cape","cloak_up")
	studio.layer_selectors.female_body.select_dye("cloak_color",Color("575e41"))
	check(studio.female_model.look.cloak_color==Color("575e41"),"Studio female natural cloak dye")
	studio.layer_selectors.male_head.select_layer("head","beekeeper_hat")
	studio.layer_selectors.female_head.select_layer("headwear","beekeeper_hat")
	check(studio.model.look.head=="beekeeper_hat" and studio.female_model.look.headwear=="beekeeper_hat" and studio.model.look.cape=="cloak_up" and studio.female_model.look.cape=="cloak_up","Both actual Studio selectors preserve fitted cloak/hat")
	studio.playing=false
	studio.heading=2
	studio._process(0.)
	await snap("studio-male-cloak-wicker")
	var area:=Area.new()
	area.configure_preview(studio.model,"male",{})
	root.add_child(area);area.set_physics_process(false)
	for i in 12:area.advance_preview(1./60.,Vector2.LEFT,false,false)
	check(area.preview_model.look.cape=="cloak_up" and area.pose_clip=="Walk","Actual detached Test walks wearing cloak")
	await snap("test-male-cloak-wicker")
	area.queue_free();await process_frame
	area=Area.new()
	area.configure_preview(studio.female_model,"female",{})
	root.add_child(area);area.set_physics_process(false)
	for i in 12:area.advance_preview(1./60.,Vector2.RIGHT,false,false)
	check(area.preview_model.look.cape=="cloak_up" and area.pose_clip=="Walk","Actual detached female Test walks wearing cloak")
	await snap("test-female-cloak-wicker")
	area.queue_free();studio.queue_free()
	await process_frame
	var gear:=Gear.new()
	gear.add_to_backpack("cloak_down");gear.add_to_backpack("beekeeper_hat")
	check(gear.quick_equip("cloak_down") and gear.toggle_cloak("cloak_down") and gear.quick_equip("beekeeper_hat") and gear.legal_loadout(),"Actual Equipment accepts raised cloak and wicker hat")
	var eq:=preload("res://equipment.gd").new()
	root.add_child(eq);eq.open(gear,false)
	await process_frame
	check(eq.body_cells.cape.item_id=="cloak_up" and eq.body_cells.head.item_id=="beekeeper_hat","Actual EQ shows both equipped items")
	await snap("equipment-cloak-wicker")
	eq.close();eq.queue_free();await process_frame
	if DisplayServer.get_name()!="headless":
		change_scene_to_file("res://abbey.tscn")
		await process_frame;await process_frame
		var game=current_scene
		game.set_process(false);game.set_physics_process(false)
		game.settings.global_light=.6;game.settings.godmode=true
		game.inventory.body.head="beekeeper_hat";game.inventory.body.cape="cloak_up"
		game.inventory.body.hood="";game.inventory.body.right_arm="sword";game.inventory.body.left_arm="shield"
		game.inventory.appearance.cloak_color=Color("575e41")
		game.player=Vector2(842,328);game.mouse_in_window=false
		game.enemies.clear()
		for h in [0,2,6]:
			game.direction=Vector2.from_angle(h*TAU/8.)
			game._process(0.);await process_frame
			check(game.painting.knight.look.cape=="cloak_up" and count(game.painting.knight,Art.FABRIC)>20,"Actual lit arena cloak "+str(h))
			await snap("game-cloak-"+str(h))
	print("Cloak art: ",checks," checks, ",failures," failures")
	quit(failures)
